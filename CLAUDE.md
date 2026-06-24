# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Commands

```bash
# Build
dune build

# Run CLI
dune exec nuscr -- --help
dune exec nuscr -- project <file.nuscr> <role>@<protocol> --mode <mode>
dune exec nuscr -- check <file.nuscr> [protocol]

# Test
dune runtest

# Format code
utils/fmt.sh
# equivalent to:
dune build @fmt --auto-promote

# Generate docs
dune build @doc

# Run a single cram test
dune runtest test/cram-tests/<test-name>.t

# Install dependencies
opam install . --with-test
```

**Projection modes** (for `--mode`): `inductive-plain` (default), `inductive-full`, `coinductive-plain`, `coinductive-full`.

## Architecture

The pipeline is:

```
.nuscr file → Lexer (sedlex) → Parser (menhir) → AST (syntax.ml)
           → Extraction.expand_global_protocol   (handles imports)
           → Gtype.of_protocol                  (AST → global type)
           → Validation                          (choice, balance, refinements)
           → Ltype.project {mode}                (global → local type, 4 algorithms)
           → Efsm.of_local_type                  (local type → CFSM)
           → Codegen (ocaml/go/fstar)            (optional code generation)
```

### Key modules

| Module | Location | Role |
|--------|----------|------|
| `nuscrlib` | `lib/nuscrlib.ml` | Public API surface for the library |
| `Gtype` | `lib/mpst/gtype.ml` | Global type representation and validation |
| `Ltype` | `lib/mpst/ltype.ml` | Local types + four projection algorithms |
| `CoinductiveProjection` | `lib/mpst/coinductiveProjection.ml` | Coinductive projection via local graph construction |
| `Efsm` | `lib/mpst/efsm.ml` | Extended Finite State Machine (CFSM) from local types |
| `Syntax` | `lib/syntaxtree/syntax.ml` | AST definitions |
| `Names` | `lib/utils/names.ml` | Type-safe name wrappers (RoleName, ProtocolName, LabelName, etc.) |
| `Pragma` | `lib/utils/pragma.ml` | Feature flags (RefinementTypes, NestedProtocols, SilentVars) |

### Projection algorithms (core research area)

`Ltype` exposes four functions selected at runtime via the `--mode` flag:
- **`project_inductive_plain`** — standard merge (equal branches only)
- **`project_inductive_full`** — full merge (unifies different branches via minimal supertype)
- **`project_coinductive_plain`** — coinductive semantics, plain merge
- **`project_coinductive_full`** — coinductive semantics, full merge

`CoinductiveProjection.local_graph_of_global_type` converts a global type to a state-machine graph before projecting, allowing guardedness checks for infinite types.

### Design conventions

- **Type-safe names**: `RoleName`, `ProtocolName`, `LabelName`, etc. are distinct types in `utils/names.ml`—never use raw strings for identifiers.
- **Lazy recursive types**: `Gtype.TVarG` uses `Lazy.t` to represent recursive type variable references without immediate unfolding.
- **PPX annotations**: Types use `ppx_deriving` (`[@@deriving show, eq, sexp]`) for automatic pretty-printing, equality, and S-expression serialization.
- **Pragmas**: Optional extensions are enabled per-file via pragmas in the `.nuscr` source (e.g., `#pragma RefinementTypes`).

### Testing

- `test/test.ml` scans `examples/` for `.nuscr` files and validates them.
- `test/cram-tests/` holds textual regression tests comparing expected CLI output.
- When adding examples, check whether the file should be added to the avoid list in `test/test.ml` (used for known failures or WIP).

## Notes

- This is a **research** toolkit. The goals are lightness and correctness over usability.
- The project is **not** compatible with the original Java Scribble toolchain.
- Z3 is optional and only required when `RefinementTypes` pragma is active.
- The `web/` directory compiles the library to JavaScript via `js_of_ocaml`.
- Update `CHANGES.md` when making functional changes.
