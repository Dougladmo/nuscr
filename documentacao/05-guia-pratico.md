# Guia Prático: Compilar, Rodar e Experimentar

> Como construir o toolkit, usar a CLI, escrever `.nuscr`, testar e gerar código.
> Comandos verificados contra `Readme.md`, `CHANGES.md` e `bin/main.ml`.

---

## 1. Sobre este repositório

É uma **cópia independente** de [nuscr/nuscr](https://github.com/nuscr/nuscr)
para trabalho de projeto (não é o upstream oficial). Acrescenta os modos de
**projeção coindutiva**. Versão live oficial: https://nuscr.dev/nuscr/.

Metas declaradas: implementação **simples e leve** de MPST, fácil de estender por
pesquisadores. **Não** é para produção e **não** é compatível com o Scribble-Java.

---

## 2. Instalar / construir

### Via opam (release)
```bash
opam install nuscr
nuscr --help
```

### Desenvolvimento (a partir do clone)
```bash
opam pin . --with-version=dev      # fixa a versão como dev
opam install . --with-test         # instala dependências (inclui Z3 para testes)
dune build                         # compila
dune exec nuscr -- --help          # roda a CLI
```

Z3 é **opcional**, só necessário quando o pragma `RefinementTypes` está ativo.

---

## 3. A CLI

A interface preferida separa **projeção** de **checagem do protocolo inteiro**:

```bash
nuscr project FILE ROLE@PROTOCOL --mode MODE
nuscr check   FILE [PROTOCOL]
```

Via dune (sem instalar):
```bash
dune exec nuscr -- project FILE ROLE@PROTOCOL --mode MODE
dune exec nuscr -- check   FILE [PROTOCOL]
```

### `project` — projeta um papel
- `MODE` ∈ `inductive-plain` | `inductive-full` | `coinductive-plain` | `coinductive-full`.
- **Padrão**: `inductive-full` (se omitir `--mode`).
- Imprime o **tipo local normal** do papel pedido.
- Antes de imprimir, valida que a projeção existe para **todos** os papéis
  declarados sob o modo (espelha a Definição 3.1.3 da tese).

Exemplos:
```bash
# Projeta o papel Buyer do protocolo Wallet, modo coindutivo full
dune exec nuscr -- project wallet.nuscr Buyer@Wallet --mode coinductive-full

# Projeta o Agent do MonitoringStream (compare indutiva vs coindutiva!)
dune exec nuscr -- project monitoring.nuscr Agent@MonitoringStream --mode inductive-full
dune exec nuscr -- project monitoring.nuscr Agent@MonitoringStream --mode coinductive-full
```

### `check` — valida o global + balanceamento
```bash
dune exec nuscr -- check wallet.nuscr Wallet
dune exec nuscr -- check wallet.nuscr            # checa todos os protocolos do arquivo
```
Valida a boa-formação do protocolo global e roda o **balance check** (sem projetar).

### Flags úteis
- `--mode MODE` — algoritmo de projeção (só no `project`).
- `--verbose` — imprime valores intermediários.
- `--show-solver-queries` — mostra queries SMT (com RefinementTypes).

### Modo legado (uma linha)
`bin/main.ml` ainda aceita um modo legado com muitas opções num único comando
(ex.: `--fsm`, `--gencode-ocaml`, `--gencode-go`, `--show-global-type-tex`,
`--project-mpstk`, `--generate-sexp`, `--projection MODE`, `--enum`). O
`--project` **raiz foi removido** (BREAKING) — use o subcomando `project`.

Saídas do modo legado por papel: `--project-mpstk`, `--project-tex`,
`--project-protobuf`, `--fsm` (DOT do EFSM), `--gencode-ocaml`,
`--gencode-ocaml-monadic`, `--gencode-go` (precisa `--out-dir DIR`),
`--gencode-fstar`. Saídas globais: `--show-global-type[-mpstk|-tex|-protobuf]`,
`--generate-sexp`.

---

## 4. Escrevendo um `.nuscr`

### Protocolo global mínimo
```
global protocol Hello(role A, role B) {
  greeting(string) from A to B;
}
```

### Com escolha e recursão (Adder, de `examples/annot/Adder.nuscr`)
```
global protocol Adder(role C, role S) {
  rec Loop {
    HELLO(u:int) from C to S;
    choice at C {
      ADD(w:int) from C to S;
      ADD(v:int) from C to S;
      RES(f:int) from S to C;
      continue Loop;
    } or {
      BYE() from C to S;
      BYE() from S to C;
    }
  }
}
```

### Pontos de sintaxe
- Declaração: `global protocol Nome(role R1, role R2, ...) { ... }`.
- Mensagem: `label(payload) from P to Q;` — payload pode ser vazio `()`, um sort
  (`int`, `string`, `unit`), ou ligado a variável (`u:int`, usado com refinements).
- Escolha: `choice at P { ...ramo1... } or { ...ramo2... } or { ... }`.
- Recursão: `rec Nome { ... continue Nome; ... }`.
- Pragmas (extensões): `#pragma RefinementTypes`, `#pragma NestedProtocols`, no
  topo do arquivo.

### Lembre-se das restrições do fragmento (ver `01-fundamentos`)
- Escolhas **não-mistas**: todos os ramos começam com a mesma direção/peer e
  rótulos distintos.
- Recursão **fechada e guardada** (comunicação antes de `continue`).
- Nenhum ramo começa direto com `continue`.

> Protocolos como `HealthSystem` (peers diferentes após comunicações invisíveis)
> ficam **fora** do fragmento projetável mesmo no modo coindutivo.

---

## 5. Experimento sugerido (ver a teoria na prática)

Salve `monitoring.nuscr`:
```
global protocol MonitoringStream(role Agent, role Collector) {
  choice at Agent {
    rec Heartbeat { heartbeat(ts: int) from Agent to Collector; continue Heartbeat; }
  } or {
    rec Metrics   { sample(value: int) from Agent to Collector; continue Metrics; }
  }
}
```
Compare os dois modos:
```bash
dune exec nuscr -- project monitoring.nuscr Agent@MonitoringStream --mode inductive-full
dune exec nuscr -- project monitoring.nuscr Agent@MonitoringStream --mode coinductive-full
```
A indutiva preserva os binders `Heartbeat`/`Metrics`; a coindutiva reconstrói
laços gerados `t1`/`t2`. Depois teste `SupportTicket` (indutiva **falha**,
coindutiva **aceita**) e `HealthSystem` (**ambas falham**). Os quatro protocolos
estão no Capítulo 4 da tese / `03-implementacao-nuscr.md`.

---

## 6. Geração de código e visualização

```bash
# EFSM como DOT (renderize com Graphviz: ... | dot -Tpng -o fsm.png)
dune exec nuscr -- adder.nuscr --fsm C@Adder

# Código OCaml (event-style) / monádico
dune exec nuscr -- adder.nuscr --gencode-ocaml C@Adder
dune exec nuscr -- adder.nuscr --gencode-ocaml-monadic C@Adder

# Código Go (precisa de diretório de saída)
dune exec nuscr -- adder.nuscr --gencode-go C@Adder --out-dir ./out

# Código F* (com refinements)
dune exec nuscr -- adder.nuscr --gencode-fstar C@Adder
```
Alvos: **OCaml** (callbacks por estado ou monádico), **Go** (canais), **F***
(verificação formal com refinements). Há também export para **MPSTK** e **TeX**
(notação de artigo) e **protobuf**.

---

## 7. Testes

```bash
dune runtest                                  # roda toda a suíte
dune runtest test/cram-tests/<nome>.t         # um cram test específico
```
- `test/test.ml` varre `examples/` por `.nuscr` e valida. Arquivos com falhas
  conhecidas/WIP entram numa **avoid list** dentro de `test/test.ml`.
- `test/cram-tests/` são testes de regressão textual (comparam a saída da CLI com a
  esperada). Há cram tests para refinements e codegen (OCaml).
- Ao adicionar exemplos, verifique se devem entrar na avoid list.

---

## 8. Formatação e fluxo de contribuição

```bash
utils/fmt.sh                       # formata (equivale a: dune build @fmt --auto-promote)
dune build @doc                    # gera documentação (odoc)
```
- A CI compila, roda testes e checa formatação.
- **Atualize `CHANGES.md`** ao fazer mudanças funcionais (convenção do repositório,
  reforçada no `CLAUDE.md`).
- Regra de git do usuário: trabalhar em **feature branches**, nunca em
  `main`/`master`; e **não** adicionar `Co-Authored-By: Claude` em commits/PRs.

---

## 9. Versão web

`web/` compila a biblioteca para JavaScript (js_of_ocaml) e oferece uma IDE no
navegador: editor de protocolo, caixa de erros sincronizada e renderização do EFSM
via Viz.js (Graphviz em wasm). Útil para experimentar protocolos sem instalar nada.

---

## 10. Notas operacionais

- **Modo padrão = `inductive-full`** (não `inductive-plain`, como o `CLAUDE.md`
  desatualizado sugere).
- Projeção **não** trata mais `continue` como a primeira comunicação de um ramo de
  escolha; o balanceamento foi movido para o comando `check` separado (ver
  `CHANGES.md`, UNRELEASED).
- Modos **coindutivos não suportam** `RefinementTypes` nem `NestedProtocols` (falham
  cedo com erro "unsupported").
- Variável de ambiente `DEBUG`/`NUSCRDEBUG`: imprime stack de exceções não tratadas.
