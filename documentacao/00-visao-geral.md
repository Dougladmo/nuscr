# Visão Geral — Projeção Coindutiva para Scribble

> Documento-base do conjunto de documentação. Leia este primeiro: ele dá o mapa
> conceitual do projeto, conecta a **tese** (`thesis.md`) com a **implementação**
> (toolkit `νScr`/`nuscr`) e aponta para os demais documentos.

---

## 1. O que é este projeto, em uma frase

É uma extensão do toolkit **νScr (nuscr)** que adiciona **projeção coindutiva**
de protocolos multiparte (Scribble / Multiparty Session Types), junto com a
**teoria** que prova que essa projeção é correta (teoremas de *soundness* e
*completeness* de uma relação chamada **associação**).

Existem, portanto, dois lados que se espelham:

| Lado | Onde vive | O que entrega |
|------|-----------|---------------|
| **Teoria** | `thesis.md` | Semântica síncrona de Scribble, projeção coindutiva, subtipagem, associação, e provas de soundness/completeness. |
| **Prática** | código OCaml (`lib/`, `bin/`) | Quatro modos de projeção selecionáveis por linha de comando; construção em grafo do comportamento local; reconstrução de volta para a sintaxe de tipo local. |

---

## 2. O problema central (por que isso existe)

Sistemas distribuídos coordenam participantes implementados de forma
independente. Os **erros típicos** que queremos evitar por construção:

- um participante espera uma resposta que o outro nunca vai mandar (*deadlock*);
- dois papéis discordam sobre qual ramo de uma escolha foi tomado;
- um endpoint sai de um laço recursivo enquanto o outro ainda espera continuar.

**Multiparty Session Types (MPST)** atacam isso transformando o *protocolo* num
objeto tipado. A metodologia é **top-down** (Honda, Yoshida, Carbone):

```
        especifica-se UM tipo global (a conversa inteira)
                           │
                     PROJEÇÃO (↓)
                           │
        deriva-se UM tipo local para CADA participante
                           │
        cada endpoint é verificado contra sua visão local
```

O passo crítico — e o tema da tese — é a **projeção**: como extrair, do tipo
global, o comportamento local esperado de cada papel.

### Por que a projeção é difícil

- Para uma mensagem direta é trivial: o emissor vê um *output*, o receptor vê um
  *input*, os demais não veem nada.
- **Escolhas** e **recursão** complicam: um papel pode observar a consequência de
  uma escolha só mais tarde, e dois protocolos recursivos podem descrever o
  **mesmo comportamento** mesmo com sintaxe diferente.

A projeção tradicional (**indutiva**) é dirigida pela *sintaxe*: ela compara a
forma textual dos ramos. Isso a torna frágil — rejeita protocolos recursivos
naturais cujos ramos são *comportamentalmente* iguais mas *sintaticamente*
diferentes.

A **projeção coindutiva** resolve isso comparando protocolos pelo seu
**comportamento observável** (o que se vê depois de desdobrar a recursão), e não
pela posição sintática dos `rec`.

---

## 3. O exemplo que motiva tudo (monitor recursivo)

Da tese (Exemplo 3.2.1), projetando sobre o papel `r`:

```
Gmon = rec t {
  choice at p {
    poll(unit)   from p to q; continue t
  } or {
    report(unit) from p to q;
    notify(unit) from q to r; continue t
  }
}
```

- No 1º ramo, `r` não participa → projeta para `continue t`.
- No 2º ramo, `r` recebe `notify` de `q` → projeta para `notify(unit) from q; continue t`.

A **projeção indutiva** (plain *ou* full) **rejeita**: um ramo começa com
`continue t` e o outro com um *receive* — sintaticamente incompatíveis.

Mas intuitivamente a visão de `r` é simplesmente "recebo `notify` repetidamente":

```
Tr = rec u { notify(unit) from q; continue u }
```

A **projeção coindutiva aceita** `Gmon ↓r Tr`, porque os dois lados batem após
desdobramento. Esse ganho de expressividade é a contribuição prática central.

---

## 4. Os quatro modos de projeção

A tese e a implementação cruzam duas dimensões independentes:

|                     | **Plain merge** | **Full merge** |
|---------------------|-----------------|----------------|
| **Indutiva**        | `inductive-plain` (padrão) | `inductive-full` |
| **Coindutiva**      | `coinductive-plain` | `coinductive-full` |

- **Indutiva vs. coindutiva**: sintaxe vs. comportamento (com desdobramento).
- **Plain vs. full merge**: como combinar os ramos para um papel que *não observa*
  a escolha diretamente.
  - **Plain**: só une comportamentos **idênticos**.
  - **Full**: para *escolhas externas* (recebimentos), pode **unir rótulos
    diferentes** do mesmo emissor — é seguro, porque a mensagem que chega revela
    qual ramo seguir. Para *escolhas internas* (envios), exige acordo exato (o
    papel não pode escolher rótulos diferentes sem ter observado a decisão).

Na CLI:

```bash
dune exec nuscr -- project <arquivo.nuscr> <papel>@<protocolo> --mode coinductive-full
```

---

## 5. A fronteira do que é suportado (resultados dos estudos de caso)

A projeção coindutiva é mais expressiva, mas **não aceita tudo**. O limite é a
**determinabilidade local**: num dado estado, o papel precisa ter **uma única
direção e um único par (peer)** bem definidos para a próxima ação.

Tabela 4.1 da tese (IP=indutiva plain, IF=indutiva full, CP=coindutiva plain,
CF=coindutiva full):

| Protocolo          | IP | IF | CP | CF |
|--------------------|----|----|----|----|
| CommitProtocol     | ✅ | ✅ | ✅ | ✅ |
| MonitoringStream   | ✅ | ✅ | ✅ | ✅ |
| SupportTicket      | ❌ | ❌ | ✅ | ✅ |
| HealthSystem       | ❌ | ❌ | ❌ | ❌ |

- **SupportTicket**: três laços sintáticos diferentes que a indutiva rejeita; a
  coindutiva aceita porque calcula o comportamento observável (vira um único laço).
- **HealthSystem**: rejeitado por **todos** — comunicações invisíveis levam um
  papel a estados visíveis com **peers diferentes**, então não há "próximo peer"
  único. É a fronteira do fragmento suportado.

---

## 6. Mapa dos documentos

| Documento | Conteúdo |
|-----------|----------|
| `00-visao-geral.md` | **(este)** mapa conceitual e atalhos. |
| `01-fundamentos-scribble-mpst.md` | Capítulo 2 da tese: sintaxe Scribble, fragmento suportado, semântica síncrona, formas normais, normalização, correspondência operacional. |
| `02-projecao-e-associacao.md` | Capítulo 3 da tese: projeção indutiva e coindutiva, merge plain/full, subtipagem local, contextos de tipagem, associação, soundness e completeness. |
| `03-implementacao-nuscr.md` | Capítulo 4 da tese: pipeline, modos, grafo global, *knowledge sets*, reconstrução, estudos de caso. |
| `04-arquitetura-codigo.md` | Mapa do código OCaml: módulos, arquivos, tipos e funções, como o código realiza a teoria. |
| `05-guia-pratico.md` | Como compilar, rodar a CLI, escrever `.nuscr`, testar, gerar código. |
| `06-glossario-e-referencias.md` | Glossário de termos e bibliografia da tese. |

---

## 7. Glossário-relâmpago (os 12 termos que destravam tudo)

- **MPST**: Multiparty Session Types — tipos de sessão multiparte.
- **Tipo global (G)**: descrição da conversa inteira, com todos os papéis.
- **Tipo local (T / L)**: visão de **um** endpoint.
- **Papel (role)**: um participante (`p`, `q`, `r`, Buyer, Seller…).
- **Projeção (`G ↾ r` indutiva / `G ↓r T` coindutiva)**: derivar o tipo local de `r`.
- **Merge (`⊓`)**: combinar projeções de ramos para um papel que não observou a escolha.
- **Escolha interna**: o papel **envia** (seleciona o ramo).
- **Escolha externa**: o papel **recebe** (descobre o ramo pela mensagem que chega).
- **Subtipagem local (`T ⪯ U`)**: a interface `T` pode ser usada onde se espera `U`.
- **Contexto de tipagem (Γ / ∆)**: coleção de tipos locais indexada por papel.
- **Associação (`G ⊑ Γ`)**: cada papel de `G` projeta para um tipo abaixo de `Γ(p)`.
- **Forma normal (LSNF/GSNF)**: forma em que a 1ª ação de cada ramo aparece no topo.
- **Coindução**: definição como **maior** ponto fixo; prova por exibir uma relação
  candidata fechada sob as cláusulas observacionais (ver Apêndice B da tese).

---

## 8. Resultados teóricos principais (em uma linha cada)

- **Soundness da associação** (Teorema 3.5.2): se `G ⊑ Γ` e `G` dá um passo
  `pq:a`, então `Γ` consegue um passo casado `pq:a'` (mesmos participantes), com
  associação preservada. *Mais fraco no rótulo por causa da subtipagem.*
- **Completeness da associação** (Teorema 3.5.3): se `G ⊑ Γ` e `Γ` dá um passo
  `pq:a`, então `G` dá exatamente o passo `pq:a`, com associação preservada.
  *Casamento exato de rótulo.*
- **Correspondência de normalização** (Cap. 2 e §3.7): permite transportar esses
  resultados das formas normais de volta para o Scribble padrão.
