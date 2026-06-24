open! Base
open Gtype
open Message
open Names

module IntSet = Stdlib.Set.Make (struct
  type t = int

  let compare = Int.compare
end)

module IntMap = Stdlib.Map.Make (struct
  type t = int

  let compare = Int.compare
end)

module LabelMap = Stdlib.Map.Make (struct
  type t = LabelName.t

  let compare = LabelName.compare
end)

module KnowledgeMap = Stdlib.Map.Make (struct
  type t = IntSet.t

  let compare = IntSet.compare
end)

module RoleSet = Stdlib.Set.Make (struct
  type t = RoleName.t

  let compare = RoleName.compare
end)

type local_action =
  | Send of message * RoleName.t
  | Receive of message * RoleName.t

type local_state =
  | Action of local_action * int option
  | Choice of RoleName.t * (local_action * int option) list

type local_graph = {initial_state: int option; states: local_state array}

type merge_mode = Plain | Full

(* The first graph pass keeps recursive jumps unresolved. A continuation may
   already be a graph state, may still be a recursion variable whose body has
   not produced a state yet, or may be termination. *)
type unresolved_continuation =
  | ContEnd
  | ContState of int
  | ContVariable of TypeVariableName.t * int
      (* The [int] is a unique identifier for the binding [rec] occurrence.
         Recursion variables that share a surface name in disjoint scopes
         (e.g. reused in sibling choice branches) get distinct identifiers, so
         a [continue] resolves to its own lexical binder instead of whichever
         binder happened to be registered last. *)

type raw_branch = message * unresolved_continuation ref

type raw_state =
  {sender: RoleName.t; receiver: RoleName.t; branches: raw_branch list}

(* A resolved continuation is the frontier after one global action. It
   carries both next possible states and whether the path can end, because
   projecting a merge of [end] with live behaviour must fail. *)
type continuation = {states: IntSet.t; reaches_end: bool}

type global_branch = message * continuation

type global_state =
  {sender: RoleName.t; receiver: RoleName.t; branches: global_branch list}

type global_graph = {initial_state: int option; states: global_state array}

type knowledge = IntSet.t

type closure = {knowledge: IntSet.t; reaches_end: bool}

type knowledge_step =
  | StepEnd
  | StepAction of local_action * knowledge option
  | StepChoice of RoleName.t * (local_action * knowledge option) list

let fail role msg = Err.uerr (Err.CoinductiveProjectionError (msg, Some role))

let fail_unsupported role feature =
  fail role (feature ^ " is not supported by coinductive projection")

let end_continuation : continuation =
  {states= IntSet.empty; reaches_end= true}

let state_continuation state_id : continuation =
  {states= IntSet.singleton state_id; reaches_end= false}

let continuation_of_initial_state = function
  | None -> end_continuation
  | Some state_id -> state_continuation state_id

let union_continuation (a : continuation) (b : continuation) : continuation =
  { states= IntSet.union a.states b.states
  ; reaches_end= a.reaches_end || b.reaches_end }

let message_summary {label; payload} =
  Printf.sprintf "%s(%s)" (LabelName.user label)
    (String.concat ~sep:", " (List.map ~f:show_payload payload))

let add_branch_by_label role msg incoming labelled_branches =
  match LabelMap.find_opt msg.label labelled_branches with
  | None -> LabelMap.add msg.label (msg, incoming) labelled_branches
  | Some (existing, existing_continuation) ->
      if equal_message existing msg then
        LabelMap.add msg.label
          (existing, union_continuation existing_continuation incoming)
          labelled_branches
      else
        fail role
          (Printf.sprintf
             "duplicate label %s has incompatible payloads (%s vs %s)"
             (LabelName.user msg.label)
             (message_summary existing)
             (message_summary msg) )

let branches_by_label role branches =
  List.fold branches ~init:LabelMap.empty ~f:(fun acc (msg, continuation) ->
      add_branch_by_label role msg continuation acc )

let merge_labelled_branches role accumulated incoming =
  LabelMap.fold
    (fun _label (msg, continuation) merged ->
      add_branch_by_label role msg continuation merged )
    incoming accumulated

let same_message_signature expected actual =
  let bindings map =
    LabelMap.bindings map
    |> List.map ~f:(fun (label, (msg, _)) -> (label, msg))
  in
  List.equal
    (fun (label1, msg1) (label2, msg2) ->
      LabelName.equal label1 label2 && equal_message msg1 msg2 )
    (bindings expected) (bindings actual)

let check_distinct_choice_labels role branches =
  let _ =
    List.fold branches
      ~init:(Set.empty (module LabelName))
      ~f:(fun seen (msg, _) ->
        if Set.mem seen msg.label then
          fail role
            (Printf.sprintf "duplicate label %s in choice"
               (LabelName.user msg.label) )
        else Set.add seen msg.label )
  in
  ()

let build_global_graph role gtype : global_graph =
  let counter = ref 0 in
  let raw_states = ref IntMap.empty in
  (* [var_map] is keyed by the unique binder identifier, not by the surface
     recursion-variable name, so that distinct [rec] occurrences sharing a
     name never overwrite each other. *)
  let var_map = ref IntMap.empty in
  let binder_counter = ref 0 in
  let fresh_binder () =
    let id = !binder_counter in
    Stdlib.incr binder_counter ; id
  in
  let fresh_state () =
    let id = !counter in
    Stdlib.incr counter ; id
  in
  let bind_entry_vars entry_vars state_id =
    List.iter entry_vars ~f:(fun binder_id ->
        var_map := IntMap.add binder_id state_id !var_map )
  in
  let add_state entry_vars (state : raw_state) =
    let id = fresh_state () in
    raw_states := IntMap.add id state !raw_states ;
    bind_entry_vars entry_vars id ;
    ContState id
  in
  let set_receiver choice_role receiver_ref receiver =
    match !receiver_ref with
    | None -> receiver_ref := Some receiver
    | Some existing when RoleName.equal existing receiver -> ()
    | Some existing ->
        fail role
          (Printf.sprintf "choice at %s has branches to both %s and %s"
             (RoleName.user choice_role)
             (RoleName.user existing) (RoleName.user receiver) )
  in
  let rec build scope entry_vars = function
    | EndG -> ContEnd
    | TVarG (name, _, _) -> (
      match Map.find scope name with
      | Some binder_id -> ContVariable (name, binder_id)
      | None ->
          fail role
            (Printf.sprintf "unbound recursion variable %s"
               (TypeVariableName.user name) ) )
    | MuG (name, rec_vars, body) ->
        build_rec scope entry_vars name rec_vars body
    | MessageG (msg, sender, receiver, cont) ->
        let continuation = ref ContEnd in
        let state =
          add_state entry_vars
            {sender; receiver; branches= [(msg, continuation)]}
        in
        continuation := build scope [] cont ;
        state
    | ChoiceG (choice_role, choices) ->
        let receiver_ref = ref None in
        let branches =
          List.concat_map choices
            ~f:(collect_branch_heads scope choice_role receiver_ref)
        in
        check_distinct_choice_labels role branches ;
        let receiver =
          match !receiver_ref with
          | Some receiver -> receiver
          | None -> fail role "choice has no communication branches"
        in
        add_state entry_vars {sender= choice_role; receiver; branches}
    | CallG _ -> fail_unsupported role "nested protocol calls"
  and build_rec scope entry_vars name rec_vars body =
    if not (List.is_empty rec_vars) then
      fail_unsupported role "refinement recursion variables" ;
    let binder_id = fresh_binder () in
    let scope = Map.set scope ~key:name ~data:binder_id in
    build scope (binder_id :: entry_vars) body
  (* Choice branches are compared by their first selectable messages. Shared
     choice-entry validation has already rejected [continue] and [end] heads;
     the remaining checks here are defensive while building the graph. *)
  and collect_branch_heads scope choice_role receiver_ref = function
    | MessageG (msg, sender, receiver, cont) ->
        if not (RoleName.equal sender choice_role) then
          fail role
            (Printf.sprintf "choice at %s contains a first message from %s"
               (RoleName.user choice_role)
               (RoleName.user sender) ) ;
        set_receiver choice_role receiver_ref receiver ;
        [(msg, ref (build scope [] cont))]
    | ChoiceG (nested_choice_role, choices) ->
        if not (RoleName.equal choice_role nested_choice_role) then
          fail role
            (Printf.sprintf "choice at %s contains nested choice at %s"
               (RoleName.user choice_role)
               (RoleName.user nested_choice_role) ) ;
        List.concat_map choices
          ~f:(collect_branch_heads scope choice_role receiver_ref)
    | MuG (name, rec_vars, body) ->
        build_rec scope [] name rec_vars body
        |> branch_heads_of_unresolved_continuation choice_role receiver_ref
    | TVarG (name, _, _) ->
        Err.violationf ~here:[%here]
          "choice-entry validation should have rejected branch starting \
           with continue %s"
          (TypeVariableName.user name)
    | EndG ->
        Err.violation ~here:[%here]
          "choice-entry validation should have rejected branch starting \
           with end"
    | CallG _ -> fail_unsupported role "nested protocol calls"
  and branch_heads_of_unresolved_continuation choice_role receiver_ref =
    function
    | ContState state_id ->
        branch_heads_of_raw_state choice_role receiver_ref state_id
    | ContVariable (name, _) ->
        Err.violationf ~here:[%here]
          "choice-entry validation should have rejected branch starting \
           with continue %s"
          (TypeVariableName.user name)
    | ContEnd ->
        Err.violation ~here:[%here]
          "choice-entry validation should have rejected branch starting \
           with end"
  and branch_heads_of_raw_state choice_role receiver_ref state_id =
    let state =
      match IntMap.find_opt state_id !raw_states with
      | Some state -> state
      | None -> fail role "internal graph construction hole"
    in
    if not (RoleName.equal state.sender choice_role) then
      fail role
        (Printf.sprintf "choice at %s contains a first message from %s"
           (RoleName.user choice_role)
           (RoleName.user state.sender) ) ;
    set_receiver choice_role receiver_ref state.receiver ;
    state.branches
  in
  let unresolved_initial =
    build (Map.empty (module TypeVariableName)) [] gtype
  in
  let raw_states =
    Array.init !counter ~f:(fun id -> IntMap.find id !raw_states)
  in
  let resolve_variable name binder_id =
    match IntMap.find_opt binder_id !var_map with
    | Some state_id -> state_id
    | None ->
        fail role
          (Printf.sprintf "unbound recursion variable %s"
             (TypeVariableName.user name) )
  in
  let state_of_unresolved_continuation = function
    | ContEnd -> None
    | ContState state_id -> Some state_id
    | ContVariable (name, binder_id) -> Some (resolve_variable name binder_id)
  in
  let resolve_continuation continuation =
    match state_of_unresolved_continuation continuation with
    | None -> end_continuation
    | Some state_id -> state_continuation state_id
  in
  let initial_state = state_of_unresolved_continuation unresolved_initial in
  let states =
    Array.map raw_states ~f:(fun {sender; receiver; branches} ->
        let branches =
          List.map branches ~f:(fun (msg, continuation) ->
              (msg, resolve_continuation !continuation) )
        in
        ({sender; receiver; branches} : global_state) )
  in
  {initial_state; states}

let participant_involved (g : global_graph) participant state_id =
  let state = g.states.(state_id) in
  RoleName.equal state.sender participant
  || RoleName.equal state.receiver participant

let roles_of_state (g : global_graph) state_id =
  let state = g.states.(state_id) in
  RoleSet.(add state.sender (singleton state.receiver))

let union_role_sets sets =
  List.fold sets ~init:RoleSet.empty ~f:RoleSet.union

let intersect_role_sets = function
  | [] -> RoleSet.empty
  | first :: rest -> List.fold rest ~init:first ~f:RoleSet.inter

let reachable_roles_of_continuation reachable (continuation : continuation) =
  IntSet.elements continuation.states
  |> List.map ~f:(fun state_id -> reachable.(state_id))
  |> union_role_sets

let unavoidable_roles_of_continuation unavoidable
    (continuation : continuation) =
  let alternatives =
    IntSet.elements continuation.states
    |> List.map ~f:(fun state_id -> unavoidable.(state_id))
  in
  let alternatives =
    if continuation.reaches_end then RoleSet.empty :: alternatives
    else alternatives
  in
  intersect_role_sets alternatives

let compute_balance_sets (g : global_graph) =
  let state_count = Array.length g.states in
  let reachable = Array.create ~len:state_count RoleSet.empty in
  let unavoidable = Array.create ~len:state_count RoleSet.empty in
  let changed = ref true in
  while !changed do
    changed := false ;
    for state_id = 0 to state_count - 1 do
      let state = g.states.(state_id) in
      let continuation_roles =
        List.map state.branches ~f:(fun (_, continuation) ->
            reachable_roles_of_continuation reachable continuation )
      in
      let next =
        RoleSet.union
          (roles_of_state g state_id)
          (union_role_sets continuation_roles)
      in
      if not (RoleSet.equal next reachable.(state_id)) then (
        reachable.(state_id) <- next ;
        changed := true )
    done
  done ;
  changed := true ;
  while !changed do
    changed := false ;
    for state_id = 0 to state_count - 1 do
      let state = g.states.(state_id) in
      let continuation_roles =
        List.map state.branches ~f:(fun (_, continuation) ->
            unavoidable_roles_of_continuation unavoidable continuation )
      in
      let next =
        RoleSet.union
          (roles_of_state g state_id)
          (intersect_role_sets continuation_roles)
      in
      if not (RoleSet.equal next unavoidable.(state_id)) then (
        unavoidable.(state_id) <- next ;
        changed := true )
    done
  done ;
  (reachable, unavoidable)

let check_balanced role (g : global_graph) =
  let reachable, unavoidable = compute_balance_sets g in
  Array.iteri reachable ~f:(fun state_id reachable_roles ->
      let missing = RoleSet.diff reachable_roles unavoidable.(state_id) in
      if not (RoleSet.is_empty missing) then
        let missing_role = RoleSet.min_elt missing in
        fail role
          (Printf.sprintf
             "global type is not balanced: role %s is reachable but not \
              unavoidable from state %d"
             (RoleName.user missing_role)
             state_id ) )

let invisible_successors (g : global_graph) state_id =
  let state = g.states.(state_id) in
  List.fold state.branches ~init:{states= IntSet.empty; reaches_end= false}
    ~f:(fun acc (_, continuation) -> union_continuation acc continuation )

(* Participant closure traverses global actions invisible to [role] without
   producing local behaviour. It stops at visible states, which form the
   knowledge set for the next local graph state. *)
let compute_closure (g : global_graph) role (init : continuation) =
  let rec close pending visited knowledge reaches_end =
    match pending with
    | [] -> {knowledge; reaches_end}
    | state_id :: rest ->
        if IntSet.mem state_id visited then
          close rest visited knowledge reaches_end
        else
          let visited = IntSet.add state_id visited in
          if participant_involved g role state_id then
            close rest visited (IntSet.add state_id knowledge) reaches_end
          else
            let {states; reaches_end= succ_reaches_end} =
              invisible_successors g state_id
            in
            close
              (IntSet.elements states @ rest)
              visited knowledge
              (reaches_end || succ_reaches_end)
  in
  close
    (IntSet.elements init.states)
    IntSet.empty IntSet.empty init.reaches_end

let knowledge_of_continuation (g : global_graph) role continuation =
  let {knowledge; reaches_end} = compute_closure g role continuation in
  if reaches_end && not (IntSet.is_empty knowledge) then
    fail role "cannot merge end with a non-terminal continuation"
  else if IntSet.is_empty knowledge then None
  else Some knowledge

(* Expanding a knowledge set chooses one local action shape. All visible
   states must agree on direction and peer. For receives, plain merge also
   requires the same message signature; full merge unions compatible labels
   and lets same-label continuations meet again as knowledge sets. *)
let step_knowledge merge_mode (g : global_graph) role knowledge =
  let direction = ref None in
  let peer = ref None in
  let send_signature = ref None in
  let receive_signature = ref None in
  let send_branches = ref LabelMap.empty in
  let recv_branches = ref LabelMap.empty in
  let set_direction dir =
    match !direction with
    | None -> direction := Some dir
    | Some existing when Poly.equal existing dir -> ()
    | Some _ -> fail role "knowledge set mixes send and receive actions"
  in
  let set_peer next_peer =
    match !peer with
    | None -> peer := Some next_peer
    | Some existing when RoleName.equal existing next_peer -> ()
    | Some existing ->
        fail role
          (Printf.sprintf "knowledge set mixes peers %s and %s"
             (RoleName.user existing) (RoleName.user next_peer) )
  in
  let record_or_check_signature kind signature_ref branches =
    match !signature_ref with
    | None -> signature_ref := Some branches
    | Some existing when same_message_signature existing branches -> ()
    | Some _ ->
        let choice_kind =
          match kind with
          | `Send -> "internal-choice"
          | `Receive -> "external-choice"
        in
        fail role
          (Printf.sprintf
             "%s states in the same knowledge set have different message \
              sets"
             choice_kind )
  in
  IntSet.iter
    (fun state_id ->
      let state = g.states.(state_id) in
      let branches = branches_by_label role state.branches in
      if RoleName.equal state.sender role then (
        set_direction `Send ;
        set_peer state.receiver ;
        record_or_check_signature `Send send_signature branches ;
        send_branches := merge_labelled_branches role !send_branches branches
        )
      else (
        set_direction `Receive ;
        set_peer state.sender ;
        ( match merge_mode with
        | Plain ->
            record_or_check_signature `Receive receive_signature branches
        | Full -> () ) ;
        recv_branches := merge_labelled_branches role !recv_branches branches
        ) )
    knowledge ;
  match !direction with
  | None -> StepEnd
  | Some dir -> (
      let peer =
        match !peer with
        | Some peer -> peer
        | None -> fail role "cannot determine projection peer"
      in
      let labelled_branches =
        match dir with `Send -> !send_branches | `Receive -> !recv_branches
      in
      let local_transitions =
        LabelMap.bindings labelled_branches
        |> List.map ~f:(fun (_label, (msg, continuation)) ->
            let successor = knowledge_of_continuation g role continuation in
            let action =
              match dir with
              | `Send -> Send (msg, peer)
              | `Receive -> Receive (msg, peer)
            in
            (action, successor) )
      in
      match local_transitions with
      | [] -> StepEnd
      | [(action, successor)] -> StepAction (action, successor)
      | _ ->
          let choice_role =
            match dir with `Send -> role | `Receive -> peer
          in
          StepChoice (choice_role, local_transitions) )

let local_graph_of_global_type ~merge_mode participant gtype : local_graph =
  if Pragma.refinement_type_enabled () then
    fail_unsupported participant "RefinementTypes" ;
  if Pragma.nested_protocol_enabled () then
    fail_unsupported participant "NestedProtocols" ;
  let global_graph = build_global_graph participant gtype in
  let initial_knowledge =
    knowledge_of_continuation global_graph participant
      (continuation_of_initial_state global_graph.initial_state)
  in
  match initial_knowledge with
  | None -> {initial_state= None; states= [||]}
  | Some initial_knowledge ->
      (* Each distinct knowledge set is realised as one local graph state.
         Reusing an allocated knowledge set closes a coinductive cycle
         without unfolding the projection indefinitely. *)
      let counter = ref 0 in
      let state_id_by_knowledge = ref KnowledgeMap.empty in
      let local_state_by_id = ref IntMap.empty in
      let fresh_state_id () =
        let id = !counter in
        Stdlib.incr counter ; id
      in
      let allocate_local_state knowledge =
        let id = fresh_state_id () in
        state_id_by_knowledge :=
          KnowledgeMap.add knowledge id !state_id_by_knowledge ;
        id
      in
      let rec realise knowledge =
        if IntSet.is_empty knowledge then None
        else
          match KnowledgeMap.find_opt knowledge !state_id_by_knowledge with
          | Some id -> Some id
          | None -> (
            match
              step_knowledge merge_mode global_graph participant knowledge
            with
            | StepEnd -> None
            | StepAction (action, successor) ->
                let id = allocate_local_state knowledge in
                let dst = realise_successor successor in
                local_state_by_id :=
                  IntMap.add id (Action (action, dst)) !local_state_by_id ;
                Some id
            | StepChoice (choice_role, branches) ->
                let id = allocate_local_state knowledge in
                let branches =
                  List.map branches ~f:(fun (action, successor) ->
                      let dst = realise_successor successor in
                      (action, dst) )
                in
                local_state_by_id :=
                  IntMap.add id
                    (Choice (choice_role, branches))
                    !local_state_by_id ;
                Some id )
      and realise_successor = function
        | None -> None
        | Some knowledge -> realise knowledge
      in
      let initial_state = realise initial_knowledge in
      let states =
        Array.init !counter ~f:(fun id -> IntMap.find id !local_state_by_id)
      in
      {initial_state; states}

let check_global_type_balanced role gtype =
  if Pragma.refinement_type_enabled () then
    fail_unsupported role "RefinementTypes" ;
  if Pragma.nested_protocol_enabled () then
    fail_unsupported role "NestedProtocols" ;
  let global_graph = build_global_graph role gtype in
  check_balanced role global_graph
