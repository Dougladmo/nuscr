# Arquitetura do Código (OCaml)

> Mapa do código-fonte do `νScr`/`nuscr`, ligando cada módulo à teoria. Use este
> documento como referência ao navegar `lib/` e `bin/`. As âncoras `arquivo:linha`
> são clicáveis e refletem o estado do repositório no momento da documentação.

---

## 1. Estrutura de diretórios

```
lib/
  nuscrlib.ml/.mli       API pública da biblioteca (orquestra o pipeline)
  syntaxtree/            Front-end: lexer, parser, AST, tabela de símbolos
    lexer.ml             Tokenizador (Sedlex)
    parser.mly           Gramática (Menhir, LR)
    syntax.ml/.mli       Definições do AST
    symtable.ml/.mli     Tabela de símbolos (declarações de protocolo)
  mpst/                  Núcleo de Multiparty Session Types
    gtype.ml/.mli        Tipos globais (Gtype.t) + validação + normalização
    ltype.ml/.mli        Tipos locais (Ltype.t) + AS QUATRO PROJEÇÕES + merge
    coinductiveProjection.ml/.mli   Projeção coindutiva via grafo + knowledge sets
    efsm.ml/.mli         Construção do CFSM/EFSM a partir do tipo local
    extraction.ml/.mli   expand_global_protocol (imports, do/calls, nested)
    message.ml/.mli      Tipo de mensagem (label + payload)
    expr.ml/.mli         Expressões e refinement types (interface com Z3)
    literatureSyntax.ml/.mli   Ponte para notação de artigo (MPSTK, TeX)
  utils/                 Utilitários transversais
    names.ml/.mli        Nomes tipados (RoleName, LabelName, ...)
    pragma.ml/.mli       Flags de feature (pragmas)
    err.ml/.mli          Erros e exceções
    loc.ml, namegen.ml, fsutil.ml, solver.ml
  codegen/               Geração de código
    codegen.ml/.mli      Despacho (re-exporta Ocaml/Go/Fstar)
    ocaml/               Geração OCaml (event-style e monádica)
    go/                  Geração Go
    fstar/               Geração F* (com refinements)
  protobuf/              Serialização protobuf (globaltype.proto, localtype.proto)
bin/
  main.ml                CLI (subcomandos project/check + modo legado)
web/                     IDE no navegador (js_of_ocaml)
examples/                Protocolos .nuscr de exemplo
test/                    Testes (test.ml + cram-tests/)
```

---

## 2. O pipeline em código (do `.nuscr` ao artefato)

```
.nuscr
  │  Lexer (Sedlex)  +  Parser (Menhir)
  ▼
Syntax.scr_module                         ← AST (lib/syntaxtree/syntax.ml)
  │  Nuscrlib.load_pragmas → Pragma.load_from_pragmas
  ▼
(estado de pragmas ativado)
  │  Extraction.expand_global_protocol     ← resolve do/calls, nested, recursão
  ▼
global_protocol expandido
  │  Gtype.of_protocol                      ← AST → tipo global interno
  ▼
Gtype.t
  │  Gtype.validate_choice_entries_exn / validate_refinements_exn / normalise
  ▼
Gtype.t validado
  │  Ltype.project ~mode  (as 4 projeções)
  ▼
Ltype.t  (um por papel)
  │  Efsm.of_local_type
  ▼
Efsm.t (CFSM)  ──►  Codegen (OCaml / Go / F*)  ou  visualização (DOT)
```

Pontos de entrada da API (`lib/nuscrlib.mli`):

| Função | Papel |
|--------|-------|
| `parse` / `parse_string` | `.nuscr` → `scr_module` |
| `load_pragmas` | ativa pragmas do módulo |
| `validate_exn` | pipeline completo (parse→…→projeção→EFSM) |
| `check_exn` | só bem-formação + balanceamento (sem projetar) |
| `validate_global_exn` | valida o global sem projetar |
| `validate_projectable_exn` | valida e garante projeção de **todos** os papéis no modo dado |
| `project_role` | projeta um papel → `Ltype.t` |
| `generate_fsm` | projeta + constrói EFSM |
| `generate_ocaml_code` / `generate_go_code` / `generate_fstar_code` | geração de código |
| `get_global_type_literature_syntax` / `..._protobuf` / `generate_sexp` | exportações |

---

## 3. Tipos centrais (teoria ↔ código)

### 3.1 Tipo global — `Gtype.t` (`lib/mpst/gtype.mli`)
```ocaml
type t =
  | MessageG of message * RoleName.t * RoleName.t * t   (* a(S) from p to q; G *)
  | MuG      of TypeVariableName.t * rec_var list * t   (* rec t { G } *)
  | TVarG    of TypeVariableName.t * Expr.t list * t Lazy.t   (* continue t  (lazy!) *)
  | ChoiceG  of RoleName.t * t list                     (* choice at p { ... } *)
  | EndG                                                 (* end *)
  | CallG    of RoleName.t * ProtocolName.t * RoleName.t list * t  (* nested *)
```
- **`TVarG` usa `t Lazy.t`**: a continuação da variável de recursão é avaliada
  preguiçosamente — evita desdobrar infinitamente na construção (convenção citada
  no `CLAUDE.md`).
- `rec_var list` só é não-vazio com **RefinementTypes** (recursão parametrizada).
- `Gtype.of_protocol` faz a conversão AST→`Gtype.t`, rejeitando variáveis de
  recursão **não-guardadas** e removendo `MuG`/`ChoiceG` degenerados.
- `Gtype.normalise` colapsa escolhas aninhadas no mesmo participante e desdobra
  pontos fixos — corresponde à **normalização** do Capítulo 2 da tese.

### 3.2 Tipo local — `Ltype.t` (`lib/mpst/ltype.mli`)
```ocaml
type t =
  | RecvL   of message * RoleName.t * t        (* a(S) from p; T *)
  | SendL   of message * RoleName.t * t        (* a(S) to q; T *)
  | ChoiceL of RoleName.t * t list             (* choice (interna ou externa) *)
  | TVarL   of TypeVariableName.t * Expr.t list
  | MuL     of TypeVariableName.t * (bool * Gtype.rec_var) list * t
  | EndL
  | InviteCreateL ... | AcceptL ...            (* nested protocols *)
  | SilentL of VariableName.t * Expr.payload_type * t   (* refinement types *)
```
- `ChoiceL` representa **tanto** escolha interna (envios) quanto externa
  (recebimentos) — a distinção é o conteúdo dos ramos (`SendL` vs `RecvL`).
- `SilentL` carrega "conhecimento" obtido via protocolo global sem transmissão
  direta — só com RefinementTypes.

### 3.3 Mensagem — `Message.message` (`lib/mpst/message.mli`)
```ocaml
type payload =
  | PValue    of VariableName.t option * Expr.payload_type
  | PDelegate of ProtocolName.t * RoleName.t
type message = { label : LabelName.t; payload : payload list }
```

---

## 4. As quatro projeções, em código

### 4.1 Indutiva (`project'`, `ltype.ml:454-629`)
Descida recursiva sobre `Gtype.t`:
- `MessageG`: se o papel é emissor → `SendL`; receptor → `RecvL`; senão pula.
- `ChoiceG`: se o papel é o selecionador ou um receptor → `ChoiceL` com os ramos;
  senão → **merge** de todos os ramos (`merge_ltypes`, via `List.reduce`).
- `MuG` → `MuL` (só se a variável for usada); `TVarG` → `TVarL`.

**Merges** (`ltype.ml:254-397`):
```ocaml
type inductive_merge_mode = PlainMerge | FullMerge
(* PlainMerge: merge_plain — só se equal lty1 lty2 *)
(* FullMerge:  merge_full  — recursivo; une escolhas externas (recv) do mesmo peer *)
```
- `merge_plain` (`:280-281`): aceita só tipos **estruturalmente iguais**.
- `merge_full` (`:283-392`): aceita ramos diferentes se concordam em direção, peer
  e (para rótulos comuns) assinatura; **une** recebimentos compatíveis via
  `merge_recv` (agrupa por rótulo num `LabelMap`).

### 4.2 Coindutiva (`coinductiveProjection.ml`)
Três fases (ver `03-implementacao-nuscr.md` para o algoritmo completo):
1. `build_global_graph` (`:154-303`) — `Gtype.t` → grafo de estados global.
2. `compute_closure` (`:403-425`) / `knowledge_of_continuation` (`:427-432`) —
   fecho do participante (segue invisíveis, para nos visíveis).
3. `step_knowledge` (`:438-525`) — expande um knowledge set: exige direção/peer
   uniformes; plain exige assinaturas iguais, full une rótulos compatíveis.
4. `local_graph_of_global_type` (`:527-592`) — DFS com **memoização por
   `KnowledgeMap`** (fecha ciclos) → `local_graph`.

Depois, `Ltype.ltype_of_coinductive_graph` (`ltype.ml:631-683`) traduz o grafo
local de volta para `Ltype.t`, gerando nomes de recursão `t<id>`.

Tipos-chave do módulo (`coinductiveProjection.mli`):
```ocaml
type local_action = Send of message * RoleName.t | Receive of message * RoleName.t
type local_state  = Action of local_action * int option
                  | Choice of RoleName.t * (local_action * int option) list
type local_graph  = { initial_state : int option; states : local_state array }
type merge_mode   = Plain | Full
val local_graph_of_global_type : merge_mode:merge_mode -> RoleName.t -> Gtype.t -> local_graph
val check_global_type_balanced : RoleName.t -> Gtype.t -> unit
```

---

## 5. EFSM — `Efsm` (`lib/mpst/efsm.mli`)
```ocaml
type action = SendA of RoleName.t * message * _ | RecvA of RoleName.t * message * _ | Epsilon
type state  = int
module G : Graph.Sig.P with type E.label = action and type E.t = state * action * state
type t = G.t * rec_var_info
val of_local_type : Ltype.t -> state * t
val show : t -> string   (* DOT para Graphviz *)
```
Usa **ocamlgraph** (dígrafo persistente). É o "CFSM" (Communicating Finite State
Machine) mencionado no `CLAUDE.md`, base da geração de código.

---

## 6. Front-end (`lib/syntaxtree/`)

- **Lexer** (`lexer.ml`, Sedlex): `token : Sedlexing.lexbuf -> Parser.token`.
- **Parser** (`parser.mly`, Menhir LR): start `scr_module`. Gramática:
  `scr_module := pragmas? nested_protocol_decl* protocol_decl* EOI`.
- **AST** (`syntax.mli`):
  ```ocaml
  type scr_module = { pragmas; nested_protocols : global_protocol list; protocols : global_protocol list }
  and raw_global_interaction =
    | MessageTransfer of { message; from_role; to_roles; ann }
    | Recursion of TypeVariableName.t * rec_var list * global_interaction list
    | Continue  of TypeVariableName.t * expr list
    | Choice    of RoleName.t * global_interaction list list
    | Do        of ProtocolName.t * RoleName.t list * annotation option
    | Calls     of RoleName.t * ProtocolName.t * RoleName.t list * annotation option
  ```
- **Symtable** (`symtable.mli`): resolve nomes de protocolo e valida aridade antes
  da expansão.

---

## 7. Extraction — `Extraction` (`lib/mpst/extraction.mli`)
```ocaml
val expand_global_protocol : scr_module -> global_protocol -> global_protocol
val ensure_no_nested_protocols : scr_module -> unit
val validate_calls_in_protocols : scr_module -> unit
val rename_nested_protocols : scr_module -> scr_module
```
Expande `Do`/`Calls` (chamadas de protocolo) inlineando corpos com papéis
substituídos; detecta chamadas recursivas (via `Map` de `(protocolo, papéis)`
visitados) e as envolve em `Recursion`. Erros: `UnboundRole`, `ArityMismatch`.

---

## 8. Utilitários (`lib/utils/`)

- **`names.ml`** — nomes **tipados** via *phantom types*. Módulos
  `ProtocolName`, `PayloadTypeName`, `LabelName`, `RoleName`, `VariableName`,
  `TypeVariableName`, `LocalProtocolName` (todos `TaggedName`). Cada nome carrega
  `Loc.t` e é comparável. **Nunca** se usa string crua para identificador (convenção
  do `CLAUDE.md`).
- **`pragma.ml`** — flags: `NestedProtocols`, `RefinementTypes`,
  `SenderValidateRefinements`, `ReceiverValidateRefinements`,
  `ValidateRefinementSatisfiability`, `ValidateRefinementProgress`, `ShowPragmas`,
  `PrintUsage`. Estado global consultado por todo o pipeline
  (`refinement_type_enabled ()`, `nested_protocol_enabled ()`, `verbose ()`).
  `load_from_pragmas` lê os `#pragma` do AST.
- **`err.ml`** — `UserError` (erro do usuário: `UnboundRole`, `ArityMismatch`,
  `UnableToMerge`, `CoinductiveProjectionError`, `BalanceCheckError`,
  `UnsatisfiableRefinement`, `UnguardedTypeVariable`, …), `Violation` (bug interno),
  `UnImplemented` (TODO). Atalhos `uerr`, `violation ~here`, `unimpl ~here`.
- **`solver.ml`** — integração com **Z3** (`run_solver : string -> string`), só com
  RefinementTypes.
- `loc.ml` (localização), `namegen.ml` (nomes únicos), `fsutil.ml` (I/O de arquivo).

---

## 9. Geração de código (`lib/codegen/`)
- **`codegen.mli`** re-exporta `Fstar`, `Go`, `Ocaml`.
- **OCaml** (`ocaml/ocamlcodegen.mli`): `gen_code ?monad (proto, role) efsm : string`
  e `gen_ast` (devolve AST Ppxlib). Estilo *event* (callbacks por estado) ou
  monádico.
- **Go** (`go/gocodegen.mli`): `generate_go_code ... ~out_dir ~go_path` — gera um
  pacote Go com comunicação por canais. Submódulos `gonames`, `goenvs`, `goimpl`.
- **F*** (`fstar/fstarcodegen.mli`): `gen_code efsm : string` — código F* com
  anotações de refinement para verificação formal.

---

## 10. Outras saídas
- **LiteratureSyntax** (`lib/mpst/literatureSyntax.mli`): converte `Gtype.t`/`Ltype.t`
  para notação de artigo. `show_gtype_mpstk` / `show_gtype_tex` / `show_ltype_tex` /
  `show_ltype_mpstk`. Útil para gerar a notação `p → q : { lᵢ(Sᵢ).Gᵢ }` da tese.
- **Protobuf** (`lib/protobuf/protobufConvert.mli`): `of_gtype` / `of_ltype` +
  `string_of_*`. `.proto` gerados via `protoc` com plugin OCaml.
- **Web** (`web/`): `live.ml` (entrada js_of_ocaml), `interface.ml` (estado da UI),
  renderização do EFSM via Viz.js. Compila a biblioteca para JavaScript.

---

## 11. Build e dependências (`dune-project`, `lib/dune`, `nuscr.opam`)
- **OCaml** ≥ 5.1; biblioteca `nuscrlib` (público `nuscr.lib`).
- Principais deps: `base`, `stdio` (Jane Street), `ocamlgraph` (grafos/EFSM),
  `sedlex` (lexer), `menhir`/`menhirLib` (parser), `ppxlib` + `ppx_deriving`
  (`show`/`eq`/`ord`/`sexp`) + `ppx_here`, `ocaml-protoc-plugin` (protobuf),
  `cmdliner` (CLI), `process` (subprocessos p/ Go).
- **Z3** — só em testes / quando RefinementTypes ativo (`:with-test`).
- **js_of_ocaml** — para `web/`.

PPX usados na `lib/dune`: `sedlex.ppx`, `ppx_deriving.{show,eq,ord}`,
`ppx_sexp_conv`, `ppxlib.metaquot`, `ppx_here`. `(include_subdirs unqualified)`
inclui todos os `.ml` dos subdiretórios de `lib/`.

---

## 12. Tabela-resumo: teoria → arquivo

| Conceito da tese | Onde está no código |
|------------------|---------------------|
| Tipo global `G` | `Gtype.t` (`gtype.mli`) |
| Tipo local `T` | `Ltype.t` (`ltype.mli`) |
| Normalização `nfG`/`nfT` | `Gtype.normalise` (`gtype.ml`) |
| Projeção indutiva `G ↾ r` | `project'` (`ltype.ml:454`) |
| Plain merge `⊓ip` | `merge_plain` (`ltype.ml:280`) |
| Full merge `⊓if` | `merge_full` (`ltype.ml:283`) |
| Projeção coindutiva `G ↓r T` | `local_graph_of_global_type` (`coinductiveProjection.ml:527`) |
| Unfolding / grafo cíclico | `build_global_graph` (`:154`) |
| Knowledge set (fronteira) | `compute_closure` (`:403`), `type knowledge = IntSet.t` |
| Cláusulas de `Expand` | `step_knowledge` (`:438`) |
| Fechar ciclos por comportamento | memoização `KnowledgeMap` em `realise` (`:556`) |
| Reconstrução `Ltype` | `ltype_of_coinductive_graph` (`ltype.ml:631`) |
| Balanceamento | `check_global_type_balanced` (`coinductiveProjection.ml`) |
| Bem-formação p/ projeção (Def. 3.1.3) | `validate_projectable_exn` (`nuscrlib.ml`) |
| EFSM / CFSM | `Efsm.of_local_type` (`efsm.ml`) |
