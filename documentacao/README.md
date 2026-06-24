# Documentação — Projeção Coindutiva para Scribble (νScr)

Conjunto de documentos em português que explicam **a tese** (`../thesis.md`) e **a
implementação** (toolkit `νScr`/`nuscr`) deste repositório. Foi escrito para servir
de **fonte para o NotebookLM**: cada arquivo é autocontido, em prosa, com a notação
matemática transcrita em texto.

## Ordem de leitura recomendada

1. **[00-visao-geral.md](00-visao-geral.md)** — o que é o projeto, o problema,
   o exemplo que motiva tudo, os 4 modos, a fronteira do suportado, e um
   glossário-relâmpago. **Comece por aqui.**
2. **[01-fundamentos-scribble-mpst.md](01-fundamentos-scribble-mpst.md)** —
   (Cap. 2 da tese) sintaxe Scribble, fragmento, semântica síncrona, formas
   normais, normalização, correspondência operacional.
3. **[02-projecao-e-associacao.md](02-projecao-e-associacao.md)** — (Cap. 3, o
   núcleo teórico) projeção indutiva e coindutiva, merge plain/full, subtipagem,
   contextos, associação, soundness e completeness.
4. **[03-implementacao-nuscr.md](03-implementacao-nuscr.md)** — (Cap. 4) pipeline,
   modos, grafo global, knowledge sets, reconstrução, estudos de caso.
5. **[04-arquitetura-codigo.md](04-arquitetura-codigo.md)** — mapa do código OCaml:
   módulos, tipos, funções (com `arquivo:linha`), e tabela teoria→arquivo.
6. **[05-guia-pratico.md](05-guia-pratico.md)** — compilar, rodar a CLI, escrever
   `.nuscr`, testar, gerar código; experimento sugerido.
7. **[06-glossario-e-referencias.md](06-glossario-e-referencias.md)** — glossário
   completo, receita de prova coindutiva, bibliografia, mapa tese↔docs.

## Em uma frase

Este projeto adiciona ao `νScr` a **projeção coindutiva** de protocolos multiparte:
em vez de comparar a *sintaxe* dos tipos (projeção indutiva clássica), ela compara o
**comportamento observável** após desdobrar a recursão — aceitando protocolos
recursivos naturais que a projeção indutiva rejeita, com **soundness e completeness**
provados via a relação de **associação** `G ⊑ Γ`.

## Fontes primárias no repositório

- `../thesis.md` — a tese completa (3000 linhas).
- `../CLAUDE.md` — guia do repositório (⚠ diz que o modo padrão é `inductive-plain`;
  o código real usa `inductive-full`).
- `../Readme.md`, `../CHANGES.md` — visão geral e histórico.
- `../lib/mpst/` — núcleo (gtype, ltype, coinductiveProjection, efsm).
- `../examples/` — protocolos `.nuscr` de exemplo.
