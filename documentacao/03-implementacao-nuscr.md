# Implementação no νScr

> Corresponde ao **Capítulo 4 da tese** ("Implementation in νScr"), cruzado com o
> código real. Explica como a teoria do Capítulo 3 vira algoritmo executável: o
> pipeline, os modos de projeção, o grafo global, os *knowledge sets* e a
> reconstrução para a sintaxe de tipo local. Os estudos de caso fecham o capítulo.

---

## 1. Objetivos e o pipeline existente

O `νScr` (binário `nuscr`) já oferecia um pipeline de Scribble para artefatos de
endpoint:

```
Arquivo   →  Protocolo  →  Tipo global  →  Projeção   →  Tipo local  →  Artefatos
fonte        global        interno         indutiva       / EFSM          locais
(.nuscr)     (parseado)    (Gtype.t)                      (Ltype.t)       (código)
```

A extensão desta tese **troca o estágio de projeção** por uma variante coindutiva,
**preservando** as etapas anteriores (geram tipos globais internos) e posteriores
(consomem tipos locais comuns). Dois requisitos guiaram o desenho:

1. **Realizar o comportamento coindutivo** — recursão interpretada pelo
   comportamento observável, não pela posição dos `rec`.
2. **Preservar a representação de tipo local** esperada pelo resto do `νScr` —
   construção de EFSM e geração de código continuam iguais.

Solução: um **ponto de integração** que recebe um *modo* e devolve a sintaxe de
tipo local padrão. Para modos indutivos, chama o projetor recursivo existente.
Para coindutivos, constrói um **grafo local** para o papel e o traduz de volta
para `Ltype.t`.

---

## 2. Modos de projeção e pontos de integração

O enum (`lib/mpst/ltype.mli`):
```ocaml
type projection_mode =
  | InductivePlain
  | InductiveFull
  | CoinductivePlain
  | CoinductiveFull
```

Despacho (`lib/mpst/ltype.ml:701-706`):
```ocaml
let project ?(mode = InductiveFull) projected_role g =
  match mode with
  | InductivePlain    -> project_inductive_plain projected_role g
  | InductiveFull     -> project_inductive_full projected_role g
  | CoinductivePlain  -> project_coinductive_plain projected_role g
  | CoinductiveFull   -> project_coinductive_full projected_role g
```

As quatro entradas (`ltype.ml:685-699`):
```ocaml
let project_inductive_plain  r g = project' PlainMerge new_project_env r g
let project_inductive_full   r g = project' FullMerge  new_project_env r g
let project_coinductive_plain r g =
  CoinductiveProjection.local_graph_of_global_type ~merge_mode:Plain r g
  |> ltype_of_coinductive_graph
let project_coinductive_full  r g =
  CoinductiveProjection.local_graph_of_global_type ~merge_mode:Full  r g
  |> ltype_of_coinductive_graph
```

> **Modo padrão real:** `inductive-full` (tanto na biblioteca — `?(mode = InductiveFull)` —
> quanto na CLI). *Observação: o `CLAUDE.md` do repositório diz "inductive-plain
> (default)", o que está desatualizado em relação ao código.*

Na linha de comando:
```
nuscr project FILE ROLE@PROTOCOL --mode MODE
```
Antes de imprimir o tipo local de `ROLE`, o comando **verifica que a projeção
existe para TODOS os papéis declarados** sob o modo escolhido — espelhando a
Definição 3.1.3 (bem-formação para projeção). Na biblioteca isso é
`validate_projectable_exn`.

---

## 3. Construção do grafo global (`build_global_graph`)

A projeção coindutiva começa traduzindo o tipo global interno num **grafo finito**
que captura a estrutura de comunicação observável. Representação simplificada do
tipo global de entrada (Figura 4.2 da tese):
```
type global_type =
  | MessageG of message * RoleName.t * RoleName.t * global_type
  | ChoiceG  of RoleName.t * global_type list
  | MuG      of TypeVariableName.t * rec_var list * global_type
  | TVarG    of TypeVariableName.t * Expr.t list
  | EndG
```

O grafo (Figura 4.3 da tese; código em `coinductiveProjection.ml`):
```
type continuation  = { states : IntSet.t; reaches_end : bool }
type global_branch = message * continuation
type global_state  = { sender : RoleName.t; receiver : RoleName.t
                     ; branches : global_branch list }
type global_graph  = { initial_state : int option; states : global_state array }
```

**Ideia central:** a recursão é representada por **ciclos no grafo**, não por
desdobrar a sintaxe repetidamente. Cada nó é um ponto de comunicação (emissor,
receptor, ramos rotulados); cada ramo tem uma continuação (estados sucessores +
flag `reaches_end`).

A tradução segue a estrutura do tipo global: término vira continuação com
`reaches_end`; mensagem vira estado com um ramo; escolha vira estado com vários
ramos; o `rec` registra o estado de entrada do corpo, e a variável de recursão
vira **aresta de volta** para esse estado. Assim, comportamento recursivo
potencialmente infinito vira um **grafo cíclico finito**.

Exemplo:
```
rec X {
  choice at A {
    m1() from A to B; continue X;
  } or {
    m2() from A to B; continue X;
  }
}
```
→ um único estado de escolha (emissor A, receptor B), dois ramos `m1`/`m2`, ambas
as continuações **voltam ao mesmo estado**.

---

## 4. Comportamento local via *knowledge sets*

Depois do grafo global, calcula-se o comportamento local de um papel `r`, de modo
a realizar a Definição 3.2.3. O projetor **não** constrói o tipo local direto:
primeiro constrói um **grafo local** (Figura 4.4):
```
type local_action =
  | Send    of message * RoleName.t
  | Receive of message * RoleName.t
type local_state =
  | Action of local_action * int option
  | Choice of RoleName.t * (local_action * int option) list
type local_graph = { initial_state : int option; states : local_state array }
```
`int option`: `None` representa `end`; `Some i` aponta para o estado local `i`.

### Visibilidade e fronteira

Do ponto de vista de `r`, nem toda comunicação global é observável. Um estado
global é **visível** a `r` quando a próxima comunicação tem `r` como emissor ou
receptor. Caso contrário, é **invisível**: o protocolo passa por ele, mas `r` não
executa ação correspondente.

Dada uma continuação, o algoritmo **segue comunicações invisíveis** até chegar a
término ou a estados globais visíveis. Esses estados visíveis são a **fronteira**.

### Knowledge set (conjunto de conhecimento)

Um **knowledge set** é essa fronteira, vista como o estado local atual de `r`.
Contém todos os estados globais visíveis ainda possíveis do ponto de vista de `r`.
Esses estados podem diferir globalmente, mas `r` **não consegue distingui-los**,
porque as diferenças vêm só de comunicações que não o envolvem. Cada knowledge set
distinto vira **um nó** do grafo local.

> No código: `type knowledge = IntSet.t`. A memoização por knowledge set
> (`KnowledgeMap`) é o que **fecha os ciclos** — reencontrar o mesmo knowledge set
> reusa o estado, em vez de desdobrar infinitamente. Esse é o coração da semântica
> coindutiva na implementação.

### O algoritmo (Figura 4.5 da tese)

```
ProjectRole(G, r, mode):
    graph := BuildGlobalGraph(G)
    K0    := Close(graph.initial_state, r)
    return Realise(K0)

Close(c, r):                      # busca em largura, com `seen` para não divergir
    ... segue comunicações invisíveis, junta estados visíveis na `frontier` ...
    if reachesEnd and frontier ≠ ∅: reject     # não pode juntar `end` com comportamento vivo
    return frontier

Realise(K):
    if K vazio: return end
    if K já tem estado local: return esse estado     # fecha o ciclo (memoização)
    id := aloca estado para K
    localState := Expand(K, r, mode)
    realise cada knowledge set sucessor
    return id

Expand(K, r, mode):
    exige direção e peer uniformes      # todas as ações visíveis concordam em send/recv e peer
    exige rótulos de envio concordando  # se r envia
    merge dos ramos de recebimento conforme o modo  # plain: assinaturas iguais; full: une rótulos
    fecha cada continuação de ramo → knowledge sets sucessores
    return Action ou Choice
```

Mapeamento com as funções OCaml (`coinductiveProjection.ml`):
- `Close` ≈ `compute_closure` / `knowledge_of_continuation` (fecho do participante).
- `Expand` ≈ `step_knowledge` (verifica uniformidade de direção/peer, aplica merge).
- `Realise` ≈ `realise` dentro de `local_graph_of_global_type` (DFS + memoização
  por `KnowledgeMap`).

### As condições de uniformidade de `Expand` (= cláusulas de projeção)

- Todos os estados visíveis no knowledge set têm que concordar na **direção** (send
  ou recv) e no **peer**.
- Se `r` **envia**: os rótulos disponíveis também têm que concordar.
- Se `r` **recebe**: tratado conforme o merge:
  - **Plain coindutivo**: todos os estados de recebimento têm a **mesma assinatura**
    de mensagem.
  - **Full coindutivo**: estados de recebimento compatíveis do **mesmo peer** podem
    contribuir rótulos **diferentes**, combinados numa **escolha externa**.

Quando uma continuação de ramo já tem estado local alocado, `Realise` o reusa —
**é assim que a recursão é recuperada**: não há comparação sintática de fragmentos
recursivos; detecta-se que o **mesmo knowledge set finito reapareceu** e fecha-se o
ciclo no grafo local.

---

## 5. Reconstrução: grafo local → `Ltype.t`

Função `ltype_of_coinductive_graph` (`ltype.ml:631-683`). Faz um DFS que desdobra
o grafo de estados num `Ltype.t` em árvore:

- Mantém um conjunto de "recursões ativas" (caminho atual do DFS) como referência
  **mutável**.
- Ao revisitar um estado já no caminho ativo, emite `TVarL` (aresta de volta) e
  **marca** que a variável foi referenciada.
- Só envolve em `MuL` se a variável foi de fato referenciada (evita `rec` inúteis).
- `Action(Send/Receive, dst)` → `SendL/RecvL`; `Choice` → `ChoiceL`.
- A variável de recursão de um estado `i` é nomeada `t<i>`.

Isso explica por que a projeção coindutiva **reconstrói** os laços (com nomes
gerados `t1`, `t2`, …) em vez de preservar os `rec` da fonte — ver o estudo de
caso MonitoringStream abaixo.

---

## 6. Estudos de caso (Seção 4.5)

Resultados (IP=indutiva plain, IF=indutiva full, CP=coindutiva plain, CF=coindutiva full):

| Protocolo          | IP | IF | CP | CF |
|--------------------|----|----|----|----|
| CommitProtocol     | ✅ | ✅ | ✅ | ✅ |
| MonitoringStream   | ✅ | ✅ | ✅ | ✅ |
| SupportTicket      | ❌ | ❌ | ✅ | ✅ |
| HealthSystem       | ❌ | ❌ | ❌ | ❌ |

Nestes exemplos, plain e full **concordam**; a fronteira interessante é entre
**indutiva e coindutiva**.

### 6.1 CommitProtocol — aceito por todos
Laço de commit distribuído. Para o cliente, indutiva e coindutiva produzem o mesmo
comportamento: envia `update` ao manager, recebe `ok`, repete.
```
global protocol CommitProtocol(role client, role manager, role node1, role node2) {
  rec t {
    update() from client  to manager;
    update() from manager to node1;
    update() from manager to node2;
    ok()     from node1   to manager;
    ok()     from node2   to manager;
    ok()     from manager to client;
    continue t;
  }
}
```

### 6.2 MonitoringStream — aceito por todos, mas sintaxe local difere
```
global protocol MonitoringStream(role Agent, role Collector) {
  choice at Agent {
    rec Heartbeat { heartbeat(ts: int) from Agent to Collector; continue Heartbeat; }
  } or {
    rec Metrics   { sample(value: int) from Agent to Collector; continue Metrics; }
  }
}
```
A **indutiva** segue a estrutura da fonte (preserva os binders `Heartbeat`/`Metrics`).
A **coindutiva** reconstrói a recursão do grafo local — para `Agent`, cada ramo
primeiro envia a mensagem que seleciona o stream e então entra num laço **gerado**:
```
// Coindutiva full (para Agent):
choice at Agent {
  heartbeat(ts: int) to Collector;
  rec t1 { heartbeat(ts: int) to Collector; continue t1; }
} or {
  sample(value: int) to Collector;
  rec t2 { sample(value: int) to Collector; continue t2; }
}
```

### 6.3 SupportTicket — só coindutiva aceita
A fonte tem **três laços sintáticos** diferentes (ticket, follow-up do usuário,
closing do backend). A **indutiva rejeita** porque as continuações não casam
sintaticamente. A **coindutiva aceita** calculando o grafo local do comportamento
visível. Para `Agent`, o resultado é uma única escolha externa recursiva:
```
rec t0 {
  choice at BackendSystem {
    loop() from BackendSystem; continue t0;
  } or {
    stop() from BackendSystem; (end)
  }
}
```

### 6.4 HealthSystem — rejeitado por todos (a fronteira)
Comunicações invisíveis podem levar um papel a estados visíveis **com peers
diferentes**. O projetor coindutivo **rejeita** esse knowledge set: não há um
**próximo peer único** a partir do qual o papel possa determinar sua ação local.
Esse é o limite do fragmento suportado (a **determinabilidade local**).

---

## 7. Verificações de apoio no projetor coindutivo

Além da projeção em si, o módulo `CoinductiveProjection` faz **checagem de
balanceamento** (`check_global_type_balanced`, usado por `nuscr check`):
- Calcula, por estado, os papéis **alcançáveis** (*reachable*) e os **inevitáveis**
  (*unavoidable*).
- Um tipo é **balanceado** se nenhum papel pode "sumir" opcionalmente (i.e.,
  alcançável mas evitável). Caso contrário, erro `BalanceCheckError`.

Limitações atuais do projetor coindutivo (lança "unsupported"):
- **RefinementTypes** e **NestedProtocols** não são suportados nos modos
  coindutivos (ver `local_graph_of_global_type`, que falha cedo se esses pragmas
  estiverem ativos). Ver Trabalhos Futuros no `00`/tese.
