open Names
open Message

type local_action =
  | Send of message * RoleName.t
  | Receive of message * RoleName.t

type local_state =
  | Action of local_action * int option
  | Choice of RoleName.t * (local_action * int option) list

type local_graph = {initial_state: int option; states: local_state array}

type merge_mode = Plain | Full

val local_graph_of_global_type :
  merge_mode:merge_mode -> RoleName.t -> Gtype.t -> local_graph

val check_global_type_balanced : RoleName.t -> Gtype.t -> unit
