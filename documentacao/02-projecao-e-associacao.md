# Projeção Coindutiva e Associação

> Corresponde ao **Capítulo 3 da tese** ("Coinductive Projection and
> Association") — o núcleo teórico. Vai da projeção indutiva clássica para a
> coindutiva, define merge, subtipagem local, contextos de tipagem, a relação de
> associação, e termina com soundness e completeness.

---

## 1. Projeção indutiva (o ponto de partida)

A projeção indutiva (`G ↾ r = T`) é definida **estruturalmente sobre a sintaxe**
do tipo global. É a definição padrão da literatura MPST.

### Papéis de um protocolo (Def. 3.1.1)
```
roles(end) = ∅
roles(continue t) = ∅
roles(rec t{G}) = roles(G)
roles(a(S) from p to q; G) = {p,q} ∪ roles(G)
roles(choice at p {ai from p to q; Gi}) = {p,q} ∪ ⋃ roles(Gi)
```

### Regras de projeção indutiva (Def. 3.1.2)
```
[IndProj-End]        end ↾ r = end
[IndProj-Var]        (continue t) ↾ r = continue t
[IndProj-Rec-In]     (rec t{G}) ↾ r = rec t{ G↾r }          se r ∈ roles(G)
[IndProj-Rec-Out]    (rec t{G}) ↾ r = end                   se r ∉ roles(G) e fv(G)⊆{t}
[IndProj-Msg-Send]   (a(S) from p to q; G) ↾ p = a(S) to q;   (G↾p)
[IndProj-Msg-Recv]   (a(S) from p to q; G) ↾ q = a(S) from p; (G↾q)
[IndProj-Msg-Other]  (a(S) from p to q; G) ↾ r = G↾r          se r ∉ {p,q}
[IndProj-Choice-Sel] (choice at p {...}) ↾ p = choice at p {ai to q;   Gi↾p}   // escolha interna
[IndProj-Choice-Recv](choice at p {...}) ↾ q = choice at p {ai from p; Gi↾q}   // escolha externa
[IndProj-Choice-Other](choice at p {...}) ↾ r = ⊓_{i∈I} (Gi↾r)   se r ∉ {p,q}  // PRECISA de MERGE
```
Se nenhuma cláusula aplica, a projeção é **indefinida**.

**Intuição:** projeção mantém só o que o papel `r` vê. Emissor vê output, receptor
vê input, terceiros pulam a mensagem. Numa escolha que `r` **não** controla nem
recebe, todos os ramos têm que ser **combinados** com a operação de merge `⊓`.

### Bem-formação para projeção (Def. 3.1.3)
`G` é bem-formado para projeção se `G ↾ r` é definida para **todo** `r ∈ roles(G)`.
(Esse "para todo papel" é exatamente o que a CLI verifica antes de imprimir.)

### As duas operações de merge indutivo

- **Plain merge (`⊓ip`)** (Def. 3.1.4): só une protocolos **sintaticamente
  idênticos**. `T ⊓ip U = T` sse `T = U`. Indefinido caso contrário.
- **Full merge (`⊓if`)** (Def. 3.1.5): definido por cláusulas estruturais
  (`end`, `continue`, `rec`, `send`, `recv`, escolha interna, escolha externa). O
  ponto-chave é a **escolha externa**: ramos com rótulos diferentes do **mesmo
  emissor** podem ser **unidos** (`I ∪ J`), exigindo que rótulos comuns tenham o
  mesmo sort e continuações mescláveis. Já a **escolha interna** (envio) exige
  acordo exato.

> **Full é menos restritivo que plain apenas para escolhas externas.** Um papel
> não-envolvido pode receber com segurança mais rótulos possíveis (o emissor
> revela o ramo). Mas **não** pode enviar rótulos diferentes — ele não observou a
> decisão.

**Exemplo 3.1.7** — `p` escolhe entre `a`/`b` para `q`, depois `q` manda `x(int)`
ou `y(bool)` para `r`. As projeções de `r` são `x(int) from q; end` e
`y(bool) from q; end`. **Plain rejeita** (não são iguais). **Full aceita** como
uma escolha externa de `q` com ambos os rótulos.

---

## 2. Por que ir além: projeção coindutiva

A indutiva é **rígida demais** com recursão. O exemplo do monitor recursivo
(Exemplo 3.2.1, detalhado em `00-visao-geral.md` §3) mostra um caso em que ambos
os merges indutivos falham, mas a visão local de `r` é claramente um laço de
`notify`. Solução: comparar protocolos pelo **comportamento observável após
desdobramento**, não pela estrutura sintática.

### Coindução em uma frase

Definições coindutivas caracterizam a **maior relação** fechada sob um conjunto de
regras observacionais. Aqui, protocolos são observados pelas suas **interações de
cabeça após desdobramento recursivo**. Isso permite comparar protocolos
recursivos pelo comportamento, não pela posição dos `rec`. (Ver Apêndice B da tese
e `06-glossario-e-referencias.md`.)

### Unfolding (Def. 3.2.2)
```
unfold(rec t{U}) = unfold(U[rec t{U}/continue t])
unfold(U) = U     caso contrário
```
A mesma função serve para formas normais globais e locais.

---

## 3. Relação de projeção coindutiva (Def. 3.2.3)

`G ↓r T` é a **maior relação** entre globais `G` e locais `T` tal que, sempre que
vale `G ↓r T`, as cláusulas abaixo são satisfeitas (cada uma compara a **cabeça
desdobrada** de `G` com a de `T`):

```
[CoProj-End]          r ∉ roles(G)  ⟹  unfold(T) = end
[CoProj-Msg-Recv]     unfold(G)=a(S) from p to r; G'  ⟹  unfold(T)=a(S) from p; T'  ∧  G'↓r T'
[CoProj-Msg-Send]     unfold(G)=a(S) from r to q; G'  ⟹  unfold(T)=a(S) to q;   T'  ∧  G'↓r T'
[CoProj-Msg-Other]    unfold(G)=a(S) from p to q; G', r∉{p,q}  ⟹  G'↓r T   // T inalterado
[CoProj-Choice-Recv]  unfold(G)=choice at p {ai from p to r; Gi}  ⟹  unfold(T)=choice at p {ai from p; Ti} ∧ ∀i. Gi↓r Ti
[CoProj-Choice-Sel]   unfold(G)=choice at r {ai from r to q; Gi}  ⟹  unfold(T)=choice at r {ai to q; Ti}   ∧ ∀i. Gi↓r Ti
[CoProj-Choice-Other] unfold(G)=choice at p {ai from p to q; Gi}, r∉{p,q}  ⟹  ∃{Ti}. (∀i. Gi↓r Ti) ∧ T = ⊓_{i∈I} Ti
```

- **CoProj-End**: quando `r` não ocorre mais, a visão local desdobra para `end`.
- **Cláusulas de mensagem**: consomem send/recv casados, ou pulam mensagem onde
  `r` não está (local inalterado).
- **Cláusulas de escolha ativa**: expõem a escolha interna/externa correspondente.
- **CoProj-Choice-Other**: escolha feita por **outros**; ramos têm que ser
  **mesclados** com `⊓`. Se o merge for indefinido, a projeção é indefinida.

A natureza coindutiva permite que casos recursivos **fechem** voltando a um par
`(G', T')` já presente na relação candidata — sem desdobrar infinitamente.

---

## 4. Merge coindutivo (Def. 3.2.4 e 3.2.5)

Adaptado de Udomsrirungruang et al. **O merge coindutivo é RELACIONAL**, não uma
função: `T1 ⊓ T2 = T` significa que a tripla `(T1, T2, T)` pertence à maior
relação ternária gerada pelas regras. Se nenhum `T` existe, o merge é indefinido.
`⊓_{i∈I} Ti` abrevia uma sequência finita de merges binários.

### Plain coindutivo (`⊓cp`)
Cláusulas para `end`, `send`, `recv`, escolha interna e escolha externa — todas
comparando `unfold(T1)` e `unfold(T2)`. Para escolha externa, **exige o mesmo
conjunto de rótulos** `I` (continuações mescladas recursivamente).

### Full coindutivo (`⊓cf`)
Igual, **exceto a escolha externa**:
```
[FullCoMerge-Choice-Ext]
  unfold(T1)=choice at p {ai from p; Ui}_{i∈I}
  unfold(T2)=choice at p {aj from p; Uj'}_{j∈J}
  ⟹ T1 ⊓cf T2 = choice at p {ak from p; Vk}_{k∈I∪J}
```
onde rótulos comuns têm o mesmo sort e `Vk = Uk⊓cf Uk'` (em `I∩J`), `Uk` (em
`I\J`), `Uk'` (em `J\I`). Ou seja: **une rótulos** de escolhas externas.

> Resumo da intuição (perspectiva de um papel não-envolvido na escolha): se sua
> visão é uma **escolha interna**, as alternativas têm que concordar exatamente
> (ele não pode escolher rótulos diferentes sem ter observado). Se é uma **escolha
> externa do mesmo peer**, os ramos podem ser unidos (a mensagem que chega revela
> qual seguir).

**Exemplo 3.2.7 (merge de streams recursivos):** `T1 = rec u{tick from s; continue u}`
(stream de 1 mensagem) e `T2 = rec v{tick from s; tick from s; continue v}` (stream
de 2). O full coindutivo prova `T1 ⊓cf T2 = T2`: ambos são streams infinitos de
`tick`, agrupados de forma diferente. A obrigação de merge **retorna a si mesma**
após desdobramentos — fecha por coindução.

---

## 5. Subtipagem local (Def. 3.3.1)

A projeção dá o tipo local **esperado**; muitas vezes precisamos compará-lo com um
tipo local que não é idêntico mas descreve uma interface **compatível**. Isso é a
**subtipagem local**: `T ⪯ U` significa "a interface `T` pode ser usada onde se
espera `U`".

> Aqui **não** há subtipagem entre sorts: `≤` é a identidade (`S ≤ S`).

A relação `⪯` é a **maior** relação (coindutiva) gerada por:

```
[Sub-End]    end ⪯ end

[Sub-Send]   S'≤S   T⪯U                       // ENVIO: contravariante no sort
             ─────────────────────────────
             a(S) to q; T  ⪯  a(S') to q; U

[Sub-Recv]   S≤S'   T⪯U                       // RECEBIMENTO: covariante no sort
             ───────────────────────────────
             a(S) from p; T ⪯ a(S') from p; U

[Sub-Choice-Int]  J⊆I, ∀i∈J. Si'≤Si ∧ Ti⪯Ui   // escolha interna: lado esquerdo pode ter MAIS ramos
             choice at p {ai to q; Ti}_{i∈I} ⪯ choice at p {ai to q; Ui}_{j∈J}

[Sub-Choice-Ext]  I⊆J, ∀i∈I. Si≤Si' ∧ Ti⪯Ui   // escolha externa: lado esquerdo aceita MENOS rótulos
             choice at p {ai from p; Ti}_{i∈I} ⪯ choice at p {ai from p; Ui}_{j∈J}

[Sub-Rec-L]  T[rec t{T}/continue t] ⪯ U  ⟹  rec t{T} ⪯ U
[Sub-Rec-R]  T ⪯ U[rec t{U}/continue t]  ⟹  T ⪯ rec t{U}
```

- **Envio = escolha interna (seleção)**, contravariante: quem pode enviar payload
  mais geral serve onde se espera enviar payload mais específico; e ter **ramos
  extras de envio** é inofensivo (todo ramo exigido continua disponível).
- **Recebimento = escolha externa (branching)**, covariante: quem recebe payload
  mais específico serve onde se espera receber mais geral; aceitar **menos
  rótulos** no lado esquerdo é o seguro.
- Esta é a interpretação **baseada em canal** de Gay & Hole (compara interfaces de
  canal, não implementações de processo).

**Exemplo 3.3.3:** `Tproj = rec t{choice at Buyer {pay; continue t, cancel; continue t}}`
e `Tpay = rec u{choice at Buyer {pay; continue u}}`. Vale `Tproj ⪯ Tpay` por
`[Sub-Choice-Int]` (`{pay} ⊆ {pay,cancel}`), fechando coindutivamente no mesmo par.

---

## 6. Contextos de tipagem (Def. 3.4.1)

Um tipo global descreve a interação inteira, mas projeção dá **um** tipo local por
papel. Para comparar o global com **todos** os participantes juntos, agrupamos os
tipos locais num **contexto de tipagem** (mapa finito papel → tipo local):

- **∆** — contexto sobre protocolos locais **padrão**.
- **Γ** — contexto sobre protocolos locais em **forma normal**.
- **Θ** — quando a regra serve para qualquer um dos dois.
- `nfctx(∆)(p) ≜ nfT(∆(p))` — normalização ponto-a-ponto.

### Redução de contexto (Def. 3.4.2)
As reduções locais do Capítulo 2, elevadas a entradas do contexto:
- `[Θ-Out]`, `[Θ-In]`, `[Θ-Choice]`, `[Θ-μ]`: ações locais individuais.
- `[Θ-Sync-Message]`: **sincroniza** entradas send/recv casadas numa comunicação
  de contexto `pq:a` (exige `S ≤ S'`).
- `[∆-Sync-Choice]`: trata escolhas locais **padrão** (revela os ramos selecionados
  primeiro, via reduções de escolha de endpoint).
- `[Γ-Sync-Choice]`: trata escolhas em **forma normal** diretamente (rótulos e
  continuações já expostos).
- `[Θ-Lift]`: preserva papéis fora do subject da comunicação.

### Correspondência de normalização de contextos (Prop. 3.4.3)
Para `Γ = nfctx(∆)`, a redução `pq:a` é preservada **e refletida** em ambas as
direções. (Bidirecional, como a correspondência local do Capítulo 2.)

> A partir daqui, "contexto de tipagem" significa contexto em **forma normal**,
> salvo menção contrária.

---

## 7. Associação (Def. 3.5.1) — o conceito que liga tudo

A projeção dá um tipo local por papel; o contexto registra as interfaces locais
**realmente disponíveis**. Os dois não precisam ser sintaticamente iguais (a
entrada do contexto pode expor uma interface substituível). **Associação** é a
relação que conecta as duas visões:

```
G ⊑ Γ   sse   para todo p ∈ roles(G), existe Tp tal que
              G ↓p Tp   e   Tp ⪯ Γ(p)
```
(Foca em projeção coindutiva com **full merge**.)

Ou seja: cada papel projeta (coindutivamente) para algum tipo local que é
**subtipo** da interface registrada no contexto.

---

## 8. Soundness e Completeness (Teoremas 3.5.2 e 3.5.3)

Os resultados principais dizem que a associação é **preservada nas duas direções
operacionais**. As duas direções **não são simétricas**:

### Soundness (do global para o contexto) — Teorema 3.5.2
> Assuma `G ⊑ Γ`. Se `G → G'` com `α = pq:a`, então existem `α' = pq:a'`, `Γ'` e
> `G''` tais que `G →(α') G''`, `Γ →(α') Γ'` e `G'' ⊑ Γ'`.

**Mais fraco no rótulo:** de um passo global `pq:a`, o contexto associado pode só
casar com **algum** `pq:a'` de mesmos participantes. Esse "afrouxamento" vem da
**subtipagem**: o contexto pode registrar uma interface de envio substituível,
porém com menos ramos.

### Completeness (do contexto para o global) — Teorema 3.5.3
> Assuma `G ⊑ Γ`. Se `Γ → Γ'` com `α = pq:a`, então existe `G'` tal que `G → G'`
> e `G' ⊑ Γ'`.

**Casamento exato de rótulo:** um passo `pq:a` do contexto corresponde a um passo
`pq:a` do global.

### Como as provas funcionam (estrutura, §3.6)

- **Lemas auxiliares (§3.6.1)** estabelecem fatos-chave:
  - *Unfolding tem formas de cabeça* canônicas (Lema 3.6.1).
  - *Unfolding é equivalente por subtipagem*: `unfold(T) ⪯ T` e `T ⪯ unfold(T)` (3.6.2).
  - *Cada ramo está abaixo do full merge*: `Tj ⪯ ⊓_{i∈I} Ti` (Lema 3.6.3) — usado
    repetidamente para papéis não-envolvidos.
  - *Inversão de subtipagem* (3.6.4) e *inversão de projeção* (3.6.5): caracterizam
    as formas possíveis quando se sabe `U ⪯ T` ou `G ↓p T`.
  - *Comunicação casada sob projeção* (3.6.6): garante `Ip ⊆ Iq` e rótulos/sorts
    compatíveis entre o lado que envia e o que recebe.
  - *Inversão de redução de contexto* (3.6.9) e *inversão simultânea de associação*
    (3.6.10): os casos possíveis quando `Γ → Γ'` e `G ⊑ Γ`.
- **Soundness (§3.6.2)**: indução na derivação de `G → G'`, casos `GNF-Msg`,
  `GNF-Choice`, `GNF-Rec`, `GNF-Ctx-Choice`, `GNF-Ctx-Msg`. Os casos de contexto
  usam a hipótese de indução em cada ramo/continuação e reconstroem o passo de
  contexto via `Γ-Sync-*`.
- **Completeness (§3.6.3)**: indução na derivação de `Γ → Γ'`, análise de casos
  via Lema 3.6.10 (mensagem direta, escolha direta, mensagem invisível com regra
  de contexto, escolha invisível com regra de contexto).

---

## 9. De volta às formas padrão (§3.7)

Os teoremas são enunciados para **formas normais**. O Corolário 3.7.1 os transporta
de volta para Scribble **padrão**, usando as correspondências de normalização:

Sejam `G = nfG(G_padrão)` e `Γ = nfctx(∆)`. Se `G ⊑ Γ`:

- **(i)** Se `G_padrão →(pq:a) G'` então existem `a'`, `G''`, `∆'` com
  `G_padrão →(pq:a') G''`, `∆ →(pq:a') ∆'`, e `G'' ⊑ nfctx(∆')`.
- **(ii)** Se `∆ →(pq:a) ∆'` então existe `G'` com `G_padrão →(pq:a) G'` e `G' ⊑ nfctx(∆')`.

O corolário é **assimétrico**: (i) parte de um passo global padrão (preservado por
normalização global, Prop. 2.7.1); (ii) conclui só um passo de **forma normal**
global — porque a normalização global não tem volta (regras de contexto).

---

## 10. Ligação com a implementação

A relação `G ↓r T` (Def. 3.2.3) é exatamente o que o **projetor coindutivo** do
`νScr` realiza, mas por um caminho operacional: ele constrói um **grafo global**
finito, calcula o comportamento local de `r` por **subset construction** com
*knowledge sets*, e reconstrói o tipo local. As condições de uniformidade do
algoritmo (`Expand`) implementam as cláusulas de projeção, e o merge plain/full
escolhe como combinar ramos de recebimento. Ver `03-implementacao-nuscr.md`.
