# Glossário e Referências

> Glossário completo dos termos da tese e da implementação, mais a bibliografia
> (Capítulo de Bibliografia da tese) e notas sobre coindução (Apêndice B).

---

## 1. Glossário

### Conceitos de MPST / Scribble

- **MPST (Multiparty Session Types)**: disciplina de tipos para protocolos de
  comunicação com 2+ participantes. Metodologia **top-down**: um tipo global é
  projetado em tipos locais.
- **Scribble**: linguagem concreta de protocolos no estilo MPST. Aqui usa-se
  **Featherweight Scribble** (Neykova & Yoshida).
- **νScr / nuscr**: toolchain extensível para protocolos Scribble (Yoshida, Zhou,
  Ferreira). É a base prática desta tese.
- **Papel (role)**: um participante do protocolo (`p`, `q`, `r`, Buyer, Server…).
- **Tipo global (`G`)**: descrição da conversa **inteira**, com todos os papéis.
- **Tipo local (`T` / `L`)**: comportamento de **um** endpoint.
- **Sort (`S`)**: tipo do payload de uma mensagem (`int`, `string`, `unit`…).
- **Rótulo (label, `a`)**: nome da mensagem (`accept`, `cancel`, `tick`…).
- **Escolha (`choice at p`)**: ramificação controlada pelo papel `p`.
  - **Escolha interna**: o papel **envia** (seleciona o ramo).
  - **Escolha externa**: o papel **recebe** (a mensagem que chega revela o ramo).
- **Recursão (`rec t { ... continue t }`)**: descrição finita de comportamento
  potencialmente infinito.
- **Mixed / non-mixed choice**: escolha **mista** combina envio e recebimento nos
  ramos; o fragmento desta tese é **non-mixed** (direção única por escolha).

### Semântica e formas

- **Semântica síncrona**: um passo de comunicação é **uma** interação atômica
  emissor↔receptor (vs. assíncrona, com mensagens em trânsito).
- **Redução (`G → G'`, `T →β T'`)**: passo operacional do protocolo.
- **Rótulo de transição (`α`, `β`)**: `pq:a` (global), `pq!a` (envio local),
  `pq?a` (recebimento local). `subject` = `{p, q}`.
- **Forma normal (GSNF/LSNF)**: forma em que a **primeira ação de cada ramo**
  aparece no topo. Dá regras de redução mais limpas.
- **Normalização (`nfG`, `nfT`)**: tradução de Scribble padrão → forma normal.
  Usa **unfolding** (desdobrar recursão de topo) e **flattening** (achatar escolhas
  aninhadas).
- **Unfolding (`unfold`)**: `unfold(rec t{U}) = unfold(U[rec t{U}/continue t])`;
  expõe a primeira interação.
- **Regras de contexto (GNF-Ctx-*)**: permitem que uma comunicação independente
  (subject disjunto) comute à frente. Existem só no global em forma normal.
- **Correspondência operacional**: global é **uma via** (`G → G' ⟹ nfG(G) → nfG(G')`);
  local é **duas vias**.

### Projeção

- **Projeção indutiva (`G ↾ r = T`)**: derivação **estrutural** do tipo local de
  `r`, dirigida pela sintaxe.
- **Projeção coindutiva (`G ↓r T`)**: **maior relação** que casa as cabeças
  desdobradas de `G` e `T`; compara **comportamento**, não sintaxe.
- **Merge (`⊓`)**: combina projeções de ramos para um papel que **não observa** a
  escolha diretamente.
  - **Plain merge (`⊓ip` / `⊓cp`)**: só une comportamentos **idênticos**.
  - **Full merge (`⊓if` / `⊓cf`)**: para **escolhas externas** (recebimentos),
    **une rótulos** diferentes do mesmo peer; escolhas internas exigem acordo exato.
- **Bem-formação para projeção**: `G` projeta para **todo** papel (Def. 3.1.3) — é
  o que `nuscr project`/`validate_projectable_exn` verifica.
- **Determinabilidade local**: num estado, o papel tem **uma** direção e **um** peer
  bem definidos para a próxima ação. É a **fronteira** do fragmento suportado (o que
  faz `HealthSystem` falhar).

### Subtipagem e associação

- **Subtipagem local (`T ⪯ U`)**: a interface `T` pode ser usada onde se espera `U`.
  Envio = contravariante; recebimento = covariante (interpretação baseada em canal,
  Gay & Hole).
- **Contexto de tipagem (`Γ`, `∆`, `Θ`)**: mapa papel → tipo local. `Γ` = forma
  normal; `∆` = padrão; `Θ` = qualquer um.
- **Associação (`G ⊑ Γ`)**: para todo papel `p`, existe `Tp` com `G ↓p Tp` e
  `Tp ⪯ Γ(p)`. Liga o tipo global ao contexto de interfaces locais disponíveis.
- **Soundness (Teorema 3.5.2)**: passo do global ⟹ passo casado do contexto (rótulo
  **mais fraco** por subtipagem).
- **Completeness (Teorema 3.5.3)**: passo do contexto ⟹ passo do global (rótulo
  **exato**).

### Implementação

- **Grafo global (`global_graph`)**: representação cíclica finita do tipo global;
  estados = pontos de comunicação, ciclos = recursão.
- **Grafo local (`local_graph`)**: estados de controle local de `r` (`Action` /
  `Choice`); arestas = continuações de ações locais.
- **Knowledge set (`knowledge = IntSet.t`)**: fronteira de estados globais visíveis
  ainda possíveis do ponto de vista de `r`, que ele **não consegue distinguir**.
  Cada knowledge set distinto = um nó do grafo local.
- **Fecho do participante (`compute_closure`)**: segue comunicações **invisíveis**
  até término ou estados visíveis (a fronteira).
- **Expansão (`step_knowledge`)**: avança um knowledge set por um passo local,
  exigindo direção/peer uniformes; aplica o merge (plain/full).
- **Memoização por knowledge set (`KnowledgeMap`)**: reusar o estado quando o mesmo
  knowledge set reaparece — é o que **fecha os ciclos** (a recursão coindutiva).
- **EFSM / CFSM**: Extended / Communicating Finite State Machine; autômato derivado
  do tipo local, base da geração de código.
- **Pragma**: flag de feature ativada no `.nuscr` (`RefinementTypes`,
  `NestedProtocols`, `SilentVars`…).
- **Refinement types**: payloads com predicados lógicos (`x:int{x>0}`), verificados
  via **Z3**. **Silent variable / `SilentL`**: conhecimento obtido do protocolo
  global sem transmissão direta.
- **Balanceamento (balance check)**: nenhum papel pode "sumir" opcionalmente
  (alcançável ⟹ inevitável). Rodado por `nuscr check`.

### Teoria de pontos fixos (Apêndice B da tese)

- **Operador monótono (`F`)**: `X ⊆ Y ⟹ F(X) ⊆ F(Y)`.
- **Indução = menor ponto fixo (`μF`)**: prova-se `F(P) ⊆ P` (P é `F`-fechado) para
  concluir `μF ⊆ P`. Generaliza a indução matemática usual.
- **Coindução = maior ponto fixo (`νF`)**: prova-se `R ⊆ F(R)` (R é `F`-consistente)
  para concluir `R ⊆ νF`. **Receita prática**: exiba uma **relação candidata** `R`
  contendo o par desejado e mostre que cada par passa **uma** verificação
  observacional, retornando a pares já em `R`.
- **Bisimilaridade de streams (`∼`)**: exemplo canônico de coindução — dois streams
  são iguais se as cabeças coincidem e as caudas são `∼`. As provas de `G ↓r T`,
  `⊓` e `⪯` desta tese seguem **exatamente** esse padrão.

---

## 2. Como ler uma prova coindutiva nesta tese (receita)

Para mostrar um julgamento como `G ↓r T` (ou `T1 ⊓ T2 = T`, ou `T ⪯ U`):

1. **Escolha uma relação candidata** `R` contendo o par/tripla alvo.
2. **Verifique cada elemento de `R`** contra as cláusulas da definição (compara as
   cabeças **desdobradas**).
3. **Toda continuação** exigida pela cláusula deve cair de novo **em `R`** (pode ser
   o mesmo par — é assim que fecha sem desdobrar infinitamente).
4. Por **maximalidade** (maior ponto fixo), `R` está contida na relação ⟹ o alvo
   vale.

Exemplos prontos na tese: monitor recursivo (Exemplo 3.2.6), streams `tick`
(Exemplo 3.2.7), subtipagem `Tproj ⪯ Tpay` (Exemplo 3.3.3).

---

## 3. Bibliografia (referências da tese)

1. Castro-Perez & Yoshida. *Dynamically updatable multiparty session protocols:
   Generating concurrent Go code from unbounded protocols*. ECOOP 2023.
2. Gay. *Subtyping supports safe session substitution*. LNCS 9600, 2016.
3. Gay & Hole. *Subtyping for session types in the pi calculus*. Acta Informatica
   42(2–3), 2005. — base da **subtipagem local** usada aqui.
4. Honda, Mukhamedov, Brown, Chen, Yoshida. *Scribbling interactions with a formal
   foundation*. ICDCIT 2011. — Scribble.
5. Honda, Yoshida, Carbone. *Multiparty asynchronous session types*. POPL 2008. —
   introduz a metodologia top-down / projeção.
6. Hu & Yoshida. *Hybrid session verification through endpoint API generation*.
   2016. — EFSM/CFSM.
7. Kozen & Silva. *Practical coinduction*. MSCS 27(7), 2017. — referência de coindução.
8. Neykova & Yoshida. *Featherweight Scribble*. LNCS 11665, 2019. — a linguagem e as
   **formas normais** usadas na tese.
9. Peters & Yoshida. *Mixed choice in session types*. Inf. & Comp. 298, 2024.
10. Peters & Yoshida. *Separation and encodability in mixed choice multiparty
    sessions*. LICS 2024. — base para o trabalho futuro de **mixed choice**.
11. Pierce. *Types and Programming Languages*, Cap. 21 (coindução). MIT Press, 2002.
12. Scalas & Yoshida. *Less is more: multiparty session types revisited*. POPL 2019.
    — projeção indutiva de referência.
13. Udomsrirungruang & Yoshida. *Top-down or bottom-up? Complexity analyses of
    synchronous MPST*. POPL 2025. — origem do **merge coindutivo** adaptado.
14. Yoshida & Hou. *Less is more revisited: Association with global protocols and
    multiparty sessions*. TCS 2026. — a relação de **associação**.
15. Yoshida, Hu, Neykova, Ng. *The Scribble protocol language*. TGC 2013.
16. Yoshida, Zhou, Ferreira. *Communicating finite state machines and an extensible
    toolchain for MPST*, 2021. — o **νScr**.
17. Zhou, Ferreira, Hu, Neykova, Yoshida. *(Refined MPST)* — base do pragma
    **RefinementTypes**.

---

## 4. Mapa rápido tese ↔ documentação

| Capítulo da tese | Documento |
|------------------|-----------|
| Abstract + Cap. 1 (Introdução) | `00-visao-geral.md` |
| Cap. 2 (Background on Scribble) | `01-fundamentos-scribble-mpst.md` |
| Cap. 3 (Projeção e Associação) | `02-projecao-e-associacao.md` |
| Cap. 4 (Implementação em νScr) | `03-implementacao-nuscr.md` + `04-arquitetura-codigo.md` |
| Cap. 5 (Conclusão / Trabalho Futuro) | `00-visao-geral.md` §5 + `03` §7 |
| Apêndice A (Provas) | `02-projecao-e-associacao.md` §8 (estrutura) |
| Apêndice B (Tutorial de Coindução) | `06` §1 (pontos fixos) e §2 (receita) |
