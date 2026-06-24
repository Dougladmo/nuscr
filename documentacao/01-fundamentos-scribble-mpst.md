# Fundamentos: Scribble e Multiparty Session Types

> Corresponde ao **Capítulo 2 da tese** ("Background on Scribble"). Apresenta a
> linguagem Featherweight Scribble, o fragmento estudado, a semântica síncrona,
> as formas normais e as correspondências operacionais.

---

## 1. Sintaxe padrão de Scribble

Scribble tem **protocolos globais** (a conversa toda) e **protocolos locais**
(um endpoint).

### Protocolo global

```
P ::= global protocol pro(role A1, ..., role Am) { G }

G ::= a(S) from A to B; G          // mensagem: A envia rótulo a (payload S) para B
    | choice at A { G1 } or ... or { Gn }   // escolha controlada por A
    | rec t { G }                  // recursão nomeada t
    | continue t                   // volta ao ponto de recursão t
    | end                          // término
```

### Protocolo local (ponto de vista do papel A)

```
L ::= local protocol pro at A(role A1, ..., role Am) { T }

T ::= a(S) to B; T                 // envio (output) de A para B
    | a(S) from B; T               // recebimento (input) de A vindo de B
    | choice at A { T1 } or ... or { Tn }
    | rec t { T }
    | continue t
    | end
```

**Convenções de notação:**
- `A, B` — papéis (roles). `a` — rótulo (label) da mensagem. `S` — *sort* do
  payload (o tipo do dado: `int`, `string`, `unit`…). `n ≥ 1` ramos na escolha.
- `a(S) from A to B; G`: `A` envia `a` (payload `S`) para `B`, depois segue `G`.
- A **escolha** é controlada pelo papel após `choice at`: globalmente ele
  *seleciona* o ramo enviando a 1ª mensagem; localmente, ou ele envia (faz a
  escolha) ou espera receber (descobre a escolha).
- **Recursão**: `rec t { X }` introduz o ponto `t`; `continue t` retorna a ele.
  Dá descrição finita de interação potencialmente infinita.

---

## 2. O fragmento estudado (restrições importantes)

A tese **não** usa todo o Scribble; restringe a um fragmento bem-comportado.
Quatro restrições (Seção 2.2):

1. **Escolhas globais não-mistas (non-mixed)**: todo ramo de uma escolha global
   começa com uma mensagem enviada **pelo mesmo selecionador para o mesmo
   primeiro receptor**, e os rótulos dessa primeira ação são **distintos**.
   - ❌ Fora do fragmento (receptor difere entre ramos):
     ```
     choice at A {
       ok(unit)     from A to B; end
     } or {
       cancel(unit) from A to C; end
     }
     ```
     `B` vê um ramo primeiro, `C` vê o outro — a decisão não é observada de forma
     consistente.

2. **Escolhas locais não-mistas**: todo ramo começa **ou** com envios ao mesmo
   peer, **ou** com recebimentos do mesmo peer (não pode misturar), com rótulos
   distintos.
   - ❌ Fora do fragmento (um ramo envia, outro recebe):
     ```
     choice at A {
       ok(unit)     to B;   end
     } or {
       cancel(unit) from B; end
     }
     ```

3. **Variáveis de recursão fechadas e guardadas**: todo `continue t` tem um `rec`
   envolvente, e a recursão é **guardada** por comunicação.
   - ❌ `continue t` sem `rec` envolvente.
   - ❌ `rec t { continue t }` — volta sem comunicar antes (não-guardada).

4. **Nenhum ramo começa com `continue t`**: a seleção do ramo precisa ser
   observável **antes** de voltar à recursão.
   - ❌ Fora do fragmento:
     ```
     rec t {
       choice at A {
         continue t
       } or {
         stop(unit) from A to B; end
       }
     }
     ```

As restrições (1) e (4) reaparecem na definição de projeção (Capítulo 3).

---

## 3. Exemplos canônicos

### 3.1 Wallet (Buyer, Seller, Bank) — escolha não-recursiva

Global:
```
global protocol Wallet(role Buyer, role Seller, role Bank){
  quote(int) from Buyer to Seller;
  price(int) from Seller to Buyer;
  choice at Buyer{
    accept(unit)   from Buyer  to Seller;
    pay(int)       from Buyer  to Bank;
    approved(unit) from Bank   to Seller;
    receipt(unit)  from Seller to Buyer;
  } or {
    cancel(unit)   from Buyer  to Seller;
  }
}
```

Local (projeção sobre **Buyer**):
```
local protocol Wallet at Buyer(role Seller, role Bank){
  quote(int) to Seller;
  price(int) from Seller;
  choice at Buyer{
    accept(unit) to Seller;
    pay(int)     to Bank;
    receipt(unit) from Seller;
  } or {
    cancel(unit) to Seller;
  }
}
```
Note que `approved` (Bank → Seller) **desaparece** na visão do Buyer: ele não
participa dessa mensagem.

### 3.2 Poll (Client, Server) — recursão

```
global protocol Poll(role Client, role Server){
  rec Loop{
    choice at Client{
      again(unit)  from Client to Server;
      status(int)  from Server to Client;
      continue Loop;
    } or {
      stop(unit)   from Client to Server;
    }
  }
}
```
Representação finita de interação potencialmente ilimitada: `again` → resposta
`status` → volta ao `Loop`; `stop` → sai e termina.

---

## 4. Semântica síncrona (reduções)

A tese usa apresentação **síncrona**: um passo de comunicação registra a mensagem
como **uma única interação** entre emissor e receptor (diferente da assíncrona de
Neykova & Yoshida, onde envio e recebimento são eventos separados com mensagem em
trânsito).

### Rótulos de transição (Def. 2.4.1)

```
α ::= pq:a              // mensagem global: a, de p para q
β ::= pq!a | pq?a       // local: output de p para q  |  input de p vindo de q
```
`subject(pq:a) = subject(pq!a) = subject(pq?a) = {p, q}`. Os *sorts* são omitidos
dos rótulos (a redução só registra a ação visível).

### Redução global padrão (Def. 2.4.2)

- **GStd-Msg**: `a(S) from p to q; G' → G'` com rótulo `pq:a` (consome a mensagem líder).
- **GStd-Choice**: segue um ramo `j` e realiza a 1ª comunicação dele.
- **GStd-Rec**: desdobra o corpo do laço antes de dar o passo
  (`G[rec t{G}/continue t] → G'`).

### Redução local padrão (Def. 2.4.3)

Para um protocolo local de dono `A`:
- **LStd-Send**: `a(S) to B; T' → T'` com rótulo `AB!a`.
- **LStd-Recv**: `a(S) from B; T' → T'` com rótulo `AB?a`.
- **LStd-Choice**: segue a 1ª ação local de um ramo.
- **LStd-Rec**: desdobra a recursão.

---

## 5. Formas normais (Scribble Normal Forms)

**Problema**: na sintaxe padrão, as escolhas nem sempre expõem a 1ª interação de
cada ramo no topo (pode haver escolha aninhada ou recursão na frente). Para a
teoria, usa-se **forma normal**, onde a 1ª ação de cada ramo aparece direto na
cabeça do ramo. Isso dá regras de redução mais limpas.

### Forma normal global (Def. 2.5.1)

```
G ::= choice at A { Ni }_{i∈I}  |  N  |  rec t { N }
N ::= a(S) from A to B; G  |  continue t  |  end
```

### Forma normal local

```
T ::= choice at A { Mi }_{i∈I}  |  M  |  rec t { M }
M ::= a(S) to B; T  |  a(S) from B; T  |  continue t  |  end
```

> A partir do Capítulo 3, "protocolo global" e "protocolo local" significam, por
> padrão, **formas normais** globais e locais, salvo menção contrária.

### Reduções de forma normal

A forma normal global ganha **regras de contexto** que a padrão não tem:

- **GNF-Msg**, **GNF-Choice**, **GNF-Rec**: espelham as regras de superfície.
- **GNF-Ctx-Choice**: como a escolha normal expõe selecionador `p`, receptor `q`,
  rótulos e continuações, uma comunicação **não relacionada** (subject disjunto de
  `{p,q}`) pode **comutar** sob todos os ramos.
- **GNF-Ctx-Msg**: similarmente, uma comunicação independente pode passar à frente
  de uma mensagem cujos papéis são disjuntos.

A forma normal **local** **não** ganha regras de contexto — um endpoint descreve
um único papel, não há comunicação posterior independente para comutar.

---

## 6. Normalização (`nfG`, `nfT`)

Normalização traduz Scribble padrão → forma normal. Usa duas operações auxiliares:

- **Unfolding** (`unfoldG` / `unfoldT`): desdobra recursão de topo até expor a
  primeira interação. `unfold(rec t{N}) = unfold(N[rec t{N}/continue t])`.
- **Flattening** (`flattenG` / `flattenT`): achata escolhas aninhadas numa única
  escolha, coletando todos os ramos.

Definição estrutural (global, idêntica para local sobre corpos `T`):
```
nfG(end)                 = end
nfG(continue t)          = continue t
nfG(a(S) from A to B; G) = a(S) from A to B; nfG(G)
nfG(rec t { G })         = unfoldG(rec t { nfG(G) })
nfG(choice at A {G1}..{Gn}) = choice at A { Gk }_{k∈K}   // K vem do flatten dos ramos normalizados
```

Exemplo (local):
```
Tex      = choice at A { choice at A { M1 } or { M2 } } or { M3 }
nfT(Tex) = choice at A { M1, M2, M3 }
```

---

## 7. Correspondência operacional (por que normal forms são legítimas)

Objetivo: justificar trabalhar com formas normais mostrando que as reduções são
preservadas.

- **Global (Prop. 2.7.1) — uma via apenas**:
  `G → G'` (padrão) ⟹ `nfG(G) → nfG(G')` (normal).
  A **volta não vale**, porque a forma normal global tem regras de contexto que o
  Scribble padrão não tem. (Exemplo: após achatar escolhas aninhadas, um `rs:m`
  pode ocorrer primeiro via `GNF-Ctx-Choice`, o que o protocolo padrão não
  consegue.)

- **Local (Prop. 2.7.2) — duas vias**:
  ```
  T →β T'        ⟹  nfT(T) →β nfT(T')
  nfT(T) →β T'   ⟹  ∃T''. T →β T'' ∧ nfT(T'') = T'
  ```
  Bidirecional porque a forma normal local **não** introduz regras de contexto:
  todo passo normal vem da mesma ação de endpoint no protocolo padrão.

Essa assimetria (global uma-via, local duas-vias) reaparece em §3.7 da tese, onde
os teoremas em forma normal são transportados de volta para o Scribble padrão
(Corolário 3.7.1) — ver `02-projecao-e-associacao.md`.
