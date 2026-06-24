open Base
open Stdio
open Nuscrlib
open Names
open Cmdliner

(* Helpers *)

let is_debug =
  Option.is_some (Sys.getenv "DEBUG")
  || Option.is_some (Sys.getenv "NUSCRDEBUG")

let show_position pos =
  let open Lexing in
  Printf.sprintf "%s: line %d" pos.pos_fname pos.pos_lnum

(* Arguments and options *)

type args =
  { filename: string
  ; enumerate: bool
  ; go_path: string option
  ; out_dir: string option
  ; verbose: bool
  ; show_solver_queries: bool
  ; projection_mode: Ltype.projection_mode }

let mk_args filename enumerate go_path out_dir verbose show_solver_queries
    projection_mode =
  { filename
  ; enumerate
  ; go_path
  ; out_dir
  ; verbose
  ; show_solver_queries
  ; projection_mode }

let file = Arg.(required & pos 0 (some file) None & info [] ~docv:"FILE")

let go_path =
  let doc =
    "Path to the Go source directory (the parent directory of the project \
     root) [Only applicable for Go Codegen]"
  in
  Arg.(value & opt (some dir) None & info ["go-path"] ~doc ~docv:"DIR")

let out_dir =
  let doc =
    "Path to the project directory inside which the code is to be \
     generated, relative to Go source directory [Only applicable for Go \
     Codegen]"
  in
  Arg.(value & opt (some string) None & info ["out-dir"] ~doc ~docv:"DIR")

let verbose =
  let doc = "Print extra information" in
  Arg.(value & flag & info ["v"; "verbose"] ~doc)

let enumerate =
  let doc = "Enumerate the roles and protocols in the file" in
  Arg.(value & flag & info ["enum"] ~doc)

let show_solver_queries =
  let doc = "Print solver queries (With RefinementTypes pragma)" in
  Arg.(value & flag & info ["show-solver-queries"] ~doc)

let projection_mode_conv =
  let parse = function
    | "inductive-plain" -> Ok Ltype.InductivePlain
    | "inductive-full" -> Ok Ltype.InductiveFull
    | "coinductive-plain" -> Ok Ltype.CoinductivePlain
    | "coinductive-full" -> Ok Ltype.CoinductiveFull
    | mode ->
        Error
          (`Msg
             (Printf.sprintf
                "Unknown projection mode %s. Expected inductive-plain, \
                 inductive-full, coinductive-plain, or coinductive-full"
                mode ) )
  in
  let print fmt = function
    | Ltype.InductivePlain ->
        Stdlib.Format.pp_print_string fmt "inductive-plain"
    | Ltype.InductiveFull ->
        Stdlib.Format.pp_print_string fmt "inductive-full"
    | Ltype.CoinductivePlain ->
        Stdlib.Format.pp_print_string fmt "coinductive-plain"
    | Ltype.CoinductiveFull ->
        Stdlib.Format.pp_print_string fmt "coinductive-full"
  in
  Arg.conv (parse, print)

let projection_mode_doc =
  "Projection algorithm. $(b,inductive-full) is the default inductive \
   projection with full merge. $(b,inductive-plain) only merges equal \
   branch projections. $(b,coinductive-full) uses knowledge-set coinductive \
   projection with full receive merge. $(b,coinductive-plain) uses \
   coinductive projection but requires the same observable receive labels \
   when merging."

let projection_mode =
  let doc = projection_mode_doc in
  Arg.(
    value
    & opt projection_mode_conv Ltype.InductiveFull
    & info ["projection"] ~doc ~docv:"MODE" )

let mode =
  Arg.(
    value
    & opt projection_mode_conv Ltype.InductiveFull
    & info ["mode"] ~doc:projection_mode_doc ~docv:"MODE" )

let process_file (fn : string) (proc : string -> In_channel.t -> 'a) : 'a =
  let input = In_channel.create fn in
  let res = proc fn input in
  In_channel.close input ; res

type global_action_verb =
  | ShowGlobalType
  | ShowGlobalTypeMpstk
  | ShowGlobalTypeTex
  | ShowGlobalTypeSexp
  | ShowGlobalTypeProtobuf

type local_action_verb =
  | ProjectMpstk
  | ProjectTex
  | ProjectProtobuf
  | Fsm
  | GencodeFstar
  | GencodeGo
  | GencodeOcaml
  | GencodeOcamlMonadic

type global_action = global_action_verb * string (* protocol *)

type local_action =
  local_action_verb * string * string (* protocol and role *)

let handle_errors f =
  try f () with
  | Err.UserError msg ->
      `Error (false, "User error: " ^ Err.show_user_error msg)
  | Err.Violation (msg, where) ->
      `Error
        ( false
        , Printf.sprintf "Internal Error: %s, raised at %s" msg
            (show_position where) )
  | Err.UnImplemented (desc, where) ->
      `Error
        ( false
        , Printf.sprintf
            "I'm sorry, it is unfortunate %s is not implemented (raised at \
             %s)"
            desc (show_position where) )
  | e when not is_debug ->
      `Error (false, "Reported problem:\n " ^ Exn.to_string e)

let main args global_actions local_actions =
  let file = args.filename in
  Pragma.set_solver_show_queries args.show_solver_queries ;
  Pragma.set_verbose args.verbose ;
  try
    let ast = process_file file Nuscrlib.parse in
    Nuscrlib.load_pragmas ast ;
    Nuscrlib.validate_exn ~projection_mode:args.projection_mode ast ;
    let () =
      List.iter
        ~f:(fun (verb, protocol) ->
          let protocol = ProtocolName.of_string protocol in
          match verb with
          | ShowGlobalType ->
              let gtype = Nuscrlib.get_global_type ~protocol ast in
              Nuscrlib.Gtype.show gtype |> print_endline
          | ShowGlobalTypeMpstk ->
              let gtype =
                Nuscrlib.get_global_type_literature_syntax ~protocol ast
              in
              Nuscrlib.LiteratureSyntax.show_gtype_mpstk gtype
              |> print_endline
          | ShowGlobalTypeTex ->
              let gtype =
                Nuscrlib.get_global_type_literature_syntax ~protocol ast
              in
              Nuscrlib.LiteratureSyntax.show_gtype_tex gtype |> print_endline
          | ShowGlobalTypeSexp ->
              Nuscrlib.generate_sexp ast ~protocol |> print_endline
          | ShowGlobalTypeProtobuf ->
              Nuscrlib.get_global_type_protobuf ~protocol ast |> print_string )
        global_actions
    in
    let () =
      List.iter
        ~f:(fun (verb, role, protocol) ->
          match verb with
          | ProjectMpstk ->
              Nuscrlib.project_role ~projection_mode:args.projection_mode ast
                ~protocol ~role
              |> Nuscrlib.LiteratureSyntax.from_ltype
              |> Nuscrlib.LiteratureSyntax.show_ltype_mpstk |> print_endline
          | ProjectTex ->
              Nuscrlib.project_role ~projection_mode:args.projection_mode ast
                ~protocol ~role
              |> Nuscrlib.LiteratureSyntax.from_ltype
              |> Nuscrlib.LiteratureSyntax.show_ltype_tex |> print_endline
          | ProjectProtobuf ->
              Nuscrlib.project_role ~projection_mode:args.projection_mode ast
                ~protocol ~role
              |> Nuscrlib.ProtobufConvert.string_of_ltype |> print_string
          | Fsm ->
              if Pragma.nested_protocol_enabled () then
                Err.uerr
                  (Err.IncompatibleFlag
                     ("fsm", Pragma.show Pragma.NestedProtocols) ) ;
              Nuscrlib.generate_fsm ~projection_mode:args.projection_mode ast
                ~protocol ~role
              |> snd |> Efsm.show |> print_endline
          | GencodeFstar ->
              Nuscrlib.generate_fstar_code
                ~projection_mode:args.projection_mode ast ~protocol ~role
              |> print_endline
          | GencodeGo -> (
            match args.out_dir with
            | Some out_dir ->
                let impl =
                  Nuscrlib.generate_go_code ast ~protocol ~out_dir
                    ~go_path:args.go_path
                    ~projection_mode:args.projection_mode
                in
                print_endline impl
            | None ->
                Err.UserError
                  (Err.MissingFlag
                     ( "out-dir"
                     , "This flag must be set in order to generate go \
                        implementation" ) )
                |> raise )
          | GencodeOcaml ->
              Nuscrlib.generate_ocaml_code ~monad:false
                ~projection_mode:args.projection_mode ast ~protocol ~role
              |> print_endline
          | GencodeOcamlMonadic ->
              Nuscrlib.generate_ocaml_code ~monad:true
                ~projection_mode:args.projection_mode ast ~protocol ~role
              |> print_endline )
        local_actions
    in
    let () =
      if args.enumerate then
        Nuscrlib.enumerate ast
        |> List.map ~f:(fun (n, r) ->
            RoleName.user r ^ "@" ^ ProtocolName.user n )
        |> String.concat ~sep:"\n" |> print_endline
    in
    `Ok ()
  with
  | Err.UserError msg ->
      `Error (false, "User error: " ^ Err.show_user_error msg)
  | Err.Violation (msg, where) ->
      `Error
        ( false
        , Printf.sprintf "Internal Error: %s, raised at %s" msg
            (show_position where) )
  | Err.UnImplemented (desc, where) ->
      `Error
        ( false
        , Printf.sprintf
            "I'm sorry, it is unfortunate %s is not implemented (raised at \
             %s)"
            desc (show_position where) )
  | e when not is_debug ->
      `Error (false, "Reported problem:\n " ^ Exn.to_string e)

let role_proto =
  let parse input =
    match String.split input ~on:'@' with
    | [role; protocol] ->
        Ok (RoleName.of_string role, ProtocolName.of_string protocol)
    | _ ->
        Error (`Msg "Role and protocol have to be for the form role@protocol")
  in
  let print fmt (r, p) =
    Stdlib.Format.pp_print_string fmt (RoleName.user r) ;
    Stdlib.Format.pp_print_char fmt '@' ;
    Stdlib.Format.pp_print_string fmt (ProtocolName.user p)
  in
  Arg.conv (parse, print)

let project_mpstk =
  let doc =
    "Project the local type for the specified protocol and role. \
     <role_name>@<protocol_name>, but output in MPSTK syntax"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["project-mpstk"] ~doc ~docv:"ROLE@PROTO" )

let project_tex =
  let doc =
    "Project the local type for the specified protocol and role. \
     <role_name>@<protocol_name>, but output in LaTeX format"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["project-tex"] ~doc ~docv:"ROLE@PROTO" )

let project_protobuf =
  let doc =
    "Project the local type for the specified protocol and role. \
     <role_name>@<protocol_name>, but output in protobuf format"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["project-protobuf"] ~doc ~docv:"ROLE@PROTO" )

let fsm =
  let doc =
    "Project the CFSM for the specified protocol and role. \
     <role_name>@<protocol_name>"
  in
  Arg.(value & opt_all role_proto [] & info ["fsm"] ~doc ~docv:"ROLE@PROTO")

let gencode_ocaml =
  let doc =
    "Generate OCaml code for specified protocol and role. \
     <role_name>@<protocol_name>"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["gencode-ocaml"] ~doc ~docv:"ROLE@PROTO" )

let gencode_fstar =
  let doc =
    "Generate OCaml code for specified protocol and role. \
     <role_name>@<protocol_name>"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["gencode-fstar"] ~doc ~docv:"ROLE@PROTO" )

let gencode_monadic_ocaml =
  let doc =
    "Generate monadic OCaml code for specified protocol and role. \
     <role_name>@<protocol_name>"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["gencode-ocaml-monadic"] ~doc ~docv:"ROLE@PROTO" )

let gencode_go =
  let doc =
    "Generate Go code for specified protocol and role. \
     <role_name>@<protocol_name>"
  in
  Arg.(
    value & opt_all role_proto []
    & info ["gencode-go"] ~doc ~docv:"ROLE@PROTO" )

let mk_local_actions project_mpstk project_tex project_protobuf fsm
    gencode_fstar gencode_go gencode_ocaml gencode_ocaml_monadic =
  let project_mpstk =
    List.map ~f:(fun (r, p) -> (ProjectMpstk, r, p)) project_mpstk
  in
  let project_tex =
    List.map ~f:(fun (r, p) -> (ProjectTex, r, p)) project_tex
  in
  let project_protobuf =
    List.map ~f:(fun (r, p) -> (ProjectProtobuf, r, p)) project_protobuf
  in
  let fsm = List.map ~f:(fun (r, p) -> (Fsm, r, p)) fsm in
  let gencode_fstar =
    List.map ~f:(fun (r, p) -> (GencodeFstar, r, p)) gencode_fstar
  in
  let gencode_go =
    List.map ~f:(fun (r, p) -> (GencodeGo, r, p)) gencode_go
  in
  let gencode_ocaml =
    List.map ~f:(fun (r, p) -> (GencodeOcaml, r, p)) gencode_ocaml
  in
  let gencode_ocaml_monadic =
    List.map
      ~f:(fun (r, p) -> (GencodeOcamlMonadic, r, p))
      gencode_ocaml_monadic
  in
  List.concat
    [ project_mpstk
    ; project_tex
    ; project_protobuf
    ; fsm
    ; gencode_fstar
    ; gencode_go
    ; gencode_ocaml
    ; gencode_ocaml_monadic ]

let sexp_global_type =
  let doc =
    "Generate the S-expression for the specified protocol. <protocol_name>"
  in
  Arg.(value & opt_all string [] & info ["generate-sexp"] ~doc ~docv:"PROTO")

let show_global_type =
  let doc =
    "Print the global type for the specified protocol. <protocol_name>"
  in
  Arg.(
    value & opt_all string [] & info ["show-global-type"] ~doc ~docv:"PROTO" )

let show_global_type_mpstk =
  let doc =
    "Print the global type for the specified protocol in MPSTK syntax. \
     <protocol_name>"
  in
  Arg.(
    value & opt_all string []
    & info ["show-global-type-mpstk"] ~doc ~docv:"PROTO" )

let show_global_type_tex =
  let doc =
    "Print the global type for the specified protocol in LaTeX format. \
     <protocol_name>"
  in
  Arg.(
    value & opt_all string []
    & info ["show-global-type-tex"] ~doc ~docv:"PROTO" )

let show_global_type_protobuf =
  let doc =
    "Print the global type for the specified protocol in protobuf format. \
     <protocol_name>"
  in
  Arg.(
    value & opt_all string []
    & info ["show-global-type-protobuf"] ~doc ~docv:"PROTO" )

let mk_global_actions show_global_type show_global_type_mpstk
    show_global_type_tex show_global_type_sexp show_global_type_protobuf =
  let show_global_type =
    List.map ~f:(fun p -> (ShowGlobalType, p)) show_global_type
  in
  let show_global_type_mpstk =
    List.map ~f:(fun p -> (ShowGlobalTypeMpstk, p)) show_global_type_mpstk
  in
  let show_global_type_tex =
    List.map ~f:(fun p -> (ShowGlobalTypeTex, p)) show_global_type_tex
  in
  let show_global_type_sexp =
    List.map ~f:(fun p -> (ShowGlobalTypeSexp, p)) show_global_type_sexp
  in
  let show_global_type_protobuf =
    List.map
      ~f:(fun p -> (ShowGlobalTypeProtobuf, p))
      show_global_type_protobuf
  in
  List.concat
    [ show_global_type
    ; show_global_type_mpstk
    ; show_global_type_tex
    ; show_global_type_sexp
    ; show_global_type_protobuf ]

let parse_module filename =
  let ast = process_file filename Nuscrlib.parse in
  Nuscrlib.load_pragmas ast ; ast

let project_command_main filename (role, protocol) projection_mode verbose
    show_solver_queries =
  handle_errors (fun () ->
      Pragma.set_verbose verbose ;
      Pragma.set_solver_show_queries show_solver_queries ;
      let ast = parse_module filename in
      Nuscrlib.validate_projectable_exn ~protocol ~projection_mode ast ;
      Nuscrlib.project_role ~projection_mode ast ~protocol ~role
      |> Ltype.show |> print_endline ;
      `Ok () )

let check_command_main filename protocol verbose show_solver_queries =
  handle_errors (fun () ->
      Pragma.set_verbose verbose ;
      Pragma.set_solver_show_queries show_solver_queries ;
      let ast = parse_module filename in
      let protocol = Option.map protocol ~f:ProtocolName.of_string in
      Nuscrlib.check_exn ?protocol ast ;
      print_endline "Well-formed: yes" ;
      print_endline "Balanced: yes" ;
      `Ok () )

let project_cmd =
  let doc = "Project one local type" in
  let file =
    Arg.(required & pos 0 (some file) None & info [] ~docv:"FILE")
  in
  let target =
    Arg.(required & pos 1 (some role_proto) None & info [] ~docv:"ROLE@PROTO")
  in
  let term =
    Term.(
      ret
        ( const project_command_main
        $ file $ target $ mode $ verbose $ show_solver_queries ) )
  in
  Cmd.v (Cmd.info "project" ~doc) term

let check_cmd =
  let doc = "Check global well-formedness and balance" in
  let file =
    Arg.(required & pos 0 (some file) None & info [] ~docv:"FILE")
  in
  let protocol =
    Arg.(value & pos 1 (some string) None & info [] ~docv:"PROTO")
  in
  let term =
    Term.(
      ret
        ( const check_command_main $ file $ protocol $ verbose
        $ show_solver_queries ) )
  in
  Cmd.v (Cmd.info "check" ~doc) term

let legacy_cmd, grouped_cmd =
  let doc =
    "A tool to manipulate and validate Scribble-style multiparty protocols"
  in
  let man =
    [ `S Manpage.s_description
    ; `P
        "$(tname) is a toolkit to manipulate Scribble-style multiparty \
         protocols, based on classical multiparty session type theory. The \
         toolkit provides means to define global protocols, project to \
         local protocols, convert local protocols to a CFSM representation, \
         and generate OCaml code for protocol implementations."
    ; `S Manpage.s_bugs
    ; `P "Please report bugs on GitHub at %%PKG_ISSUES%%" ]
  in
  let info = Cmd.info "nuscr" ~version:"%%VERSION%%" ~doc ~man in
  let args =
    Term.(
      const mk_args $ file $ enumerate $ go_path $ out_dir $ verbose
      $ show_solver_queries $ projection_mode )
  in
  let global_actions =
    Term.(
      const mk_global_actions $ show_global_type $ show_global_type_mpstk
      $ show_global_type_tex $ sexp_global_type $ show_global_type_protobuf )
  in
  let local_actions =
    Term.(
      const mk_local_actions $ project_mpstk $ project_tex $ project_protobuf
      $ fsm $ gencode_fstar $ gencode_go $ gencode_ocaml
      $ gencode_monadic_ocaml )
  in
  let term =
    Term.(ret (const main $ args $ global_actions $ local_actions))
  in
  (Cmd.v info term, Cmd.group ~default:term info [project_cmd; check_cmd])

let argv_without_subcommand argv =
  let len = Array.length argv in
  Array.init (len - 1) ~f:(fun i -> if i = 0 then argv.(0) else argv.(i + 1))

let is_root_help_or_version = function
  | "--help" | "-help" | "help" | "--version" -> true
  | arg when String.is_prefix arg ~prefix:"--help=" -> true
  | _ -> false

let () =
  let argv = Stdlib.Sys.argv in
  let exit_code =
    if Array.length argv > 1 && is_root_help_or_version argv.(1) then
      Cmd.eval grouped_cmd
    else if Array.length argv > 1 then
      match argv.(1) with
      | "project" ->
          Cmd.eval ~argv:(argv_without_subcommand argv) project_cmd
      | "check" -> Cmd.eval ~argv:(argv_without_subcommand argv) check_cmd
      | _ -> Cmd.eval legacy_cmd
    else Cmd.eval legacy_cmd
  in
  Stdlib.exit exit_code
