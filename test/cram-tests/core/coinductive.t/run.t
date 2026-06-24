Basic coinductive projection
============================

Coinductive full projection is available through the project subcommand and
preserves ordinary projection.

  $ nuscr project BasicMessage.nuscr A@BasicMessage --mode coinductive-full
  Ping() to B;
  (end)

Full vs plain merge behavior
============================

Coinductive full projection can merge external choices by unioning observable
receive labels.

  $ nuscr project FullOnlyReceiveMerge.nuscr C@FullOnlyReceiveMerge --mode coinductive-full
  choice at B {
    Bar() from B;
    (end)
  } or {
    Foo() from B;
    (end)
  }

The same protocol is rejected by plain merge because the observable receive
sets differ.

  $ nuscr project FullOnlyReceiveMerge.nuscr C@FullOnlyReceiveMerge --mode inductive-plain
  project: User error: Unable to merge: Bar() from B; (end) and Foo() from B;
           (end) when projecting on role C
  [124]

  $ nuscr project FullOnlyReceiveMerge.nuscr C@FullOnlyReceiveMerge --mode coinductive-plain
  project: User error: Coinductive projection failed: external-choice states in
           the same knowledge set have different message sets when projecting
           on role C
  [124]

Recursive equivalence beyond inductive syntax
=============================================

Coinductive plain and full projection both accept recursive types that are
equivalent after unfolding.

  $ nuscr project RecursiveReceiveEquivalence.nuscr C@RecursiveReceiveEquivalence --mode coinductive-plain
  Ping() from B;
  rec t1 {
    Ping() from B;
    continue t1;
  }

  $ nuscr project RecursiveReceiveEquivalence.nuscr C@RecursiveReceiveEquivalence --mode coinductive-full
  Ping() from B;
  rec t1 {
    Ping() from B;
    continue t1;
  }

The inductive plain projector still rejects the syntactically different
recursive branches.

  $ nuscr project RecursiveReceiveEquivalence.nuscr C@RecursiveReceiveEquivalence --mode inductive-plain
  project: User error: Unable to merge: rec X { Ping() from B; continue X; }
           and Ping() from B; rec Y { Ping() from B; continue Y; } when
           projecting on role C
  [124]

Merge failure cases
===================

Same-label receive continuations must carry compatible payloads.

  $ nuscr project IncompatibleSameLabelPayload.nuscr C@IncompatibleSameLabelPayload --mode coinductive-full
  project: User error: Coinductive projection failed: duplicate label Same has
           incompatible payloads (Same(int) vs Same(bool)) when projecting on
           role C
  [124]

Invisible paths to end can still fail projection when they require merging
termination with live behaviour.

  $ nuscr project EndVsReceiveMerge.nuscr C@EndVsReceiveMerge --mode coinductive-full
  project: User error: Coinductive projection failed: cannot merge end with a
           non-terminal continuation when projecting on role C
  [124]

Projectability vs balance
=========================

Projection validates every role under the selected projection mode, while the
check subcommand reports balance separately.

  $ nuscr check UnbalancedOptionalRole.nuscr UnbalancedOptionalRole
  check: User error: Balance check failed: global type is not balanced: role C
         is reachable but not unavoidable from state 1
  [124]

  $ nuscr project UnbalancedOptionalRole.nuscr A@UnbalancedOptionalRole --mode coinductive-full
  project: User error: Coinductive projection failed: cannot merge end with a
           non-terminal continuation when projecting on role C
  [124]

Optional role involvement after a choice is rejected even when projecting the
choice role, because project validates all declared roles.

  $ nuscr project OptionalRoleAfterChoice.nuscr p@OptionalRoleAfterChoice --mode inductive-full
  project: User error: Unable to merge: (end) and l3() from q; (end) when
           projecting on role r
  [124]

  $ nuscr project OptionalRoleAfterChoice.nuscr p@OptionalRoleAfterChoice --mode inductive-plain
  project: User error: Unable to merge: (end) and l3() from q; (end) when
           projecting on role r
  [124]

  $ nuscr project OptionalRoleAfterChoice.nuscr p@OptionalRoleAfterChoice --mode coinductive-full
  project: User error: Coinductive projection failed: cannot merge end with a
           non-terminal continuation when projecting on role r
  [124]

  $ nuscr project OptionalRoleAfterChoice.nuscr p@OptionalRoleAfterChoice --mode coinductive-plain
  project: User error: Coinductive projection failed: cannot merge end with a
           non-terminal continuation when projecting on role r
  [124]

  $ nuscr check OptionalRoleAfterChoice.nuscr OptionalRoleAfterChoice
  check: User error: Balance check failed: global type is not balanced: role r
         is reachable but not unavoidable from state 1
  [124]

Recursive optional role involvement is rejected by inductive projectability.
The coinductive projector does not check balance, so check remains responsible
for the liveness failure.

  $ nuscr project UnbalancedRecursiveOptionalRole.nuscr p@UnbalancedRecursiveOptionalRole --mode inductive-full
  project: User error: Unable to merge: (end) and l3() from q; (end) when
           projecting on role r
  [124]

  $ nuscr project UnbalancedRecursiveOptionalRole.nuscr p@UnbalancedRecursiveOptionalRole --mode inductive-plain
  project: User error: Unable to merge: (end) and l3() from q; (end) when
           projecting on role r
  [124]

  $ nuscr project UnbalancedRecursiveOptionalRole.nuscr p@UnbalancedRecursiveOptionalRole --mode coinductive-full
  rec t0 {
    choice at p {
      l1() to q;
      continue t0;
    } or {
      l2() to q;
      (end)
    }
  }

  $ nuscr project UnbalancedRecursiveOptionalRole.nuscr p@UnbalancedRecursiveOptionalRole --mode coinductive-plain
  rec t0 {
    choice at p {
      l1() to q;
      continue t0;
    } or {
      l2() to q;
      (end)
    }
  }

  $ nuscr check UnbalancedRecursiveOptionalRole.nuscr UnbalancedRecursiveOptionalRole
  check: User error: Balance check failed: global type is not balanced: role r
         is reachable but not unavoidable from state 1
  [124]

Choice-entry validation
=======================

Choice branches must expose a real communication head; continue does not
select a branch by unfolding through the graph.

  $ nuscr project ContinueHeadChoice.nuscr A@ContinueHeadChoice --mode inductive-full
  project: User error: Choice branch cannot start with continue X; first action
           must be communication
  [124]

  $ nuscr project ContinueHeadChoice.nuscr A@ContinueHeadChoice --mode inductive-plain
  project: User error: Choice branch cannot start with continue X; first action
           must be communication
  [124]

  $ nuscr project ContinueHeadChoice.nuscr A@ContinueHeadChoice --mode coinductive-full
  project: User error: Choice branch cannot start with continue X; first action
           must be communication
  [124]

  $ nuscr project ContinueHeadChoice.nuscr A@ContinueHeadChoice --mode coinductive-plain
  project: User error: Choice branch cannot start with continue X; first action
           must be communication
  [124]

  $ nuscr check ContinueHeadChoice.nuscr ContinueHeadChoice
  check: User error: Choice branch cannot start with continue X; first action
         must be communication
  [124]

Recursive heads and graph recursion structure
=============================================

Choice branches may expose their first action after leading recursive binders.

  $ nuscr project RecExposesChoiceHead.nuscr C@RecExposesChoiceHead --mode coinductive-full
  m2() to S;
  choice at C {
    m(int) to D;
    m1(int) to S;
    (end)
  } or {
    m1(int) to D;
    rec t3 {
      m2(int) to S;
      m1(int) to D;
      continue t3;
    }
  }

  $ nuscr project RecExposesChoiceHead.nuscr S@RecExposesChoiceHead --mode coinductive-full
  m2() from C;
  choice at C {
    m1(int) from C;
    (end)
  } or {
    m2(int) from C;
    rec t2 {
      m2(int) from C;
      continue t2;
    }
  }

  $ nuscr project RecExposesChoiceHead.nuscr D@RecExposesChoiceHead --mode coinductive-full
  choice at C {
    m(int) from C;
    (end)
  } or {
    m1(int) from C;
    rec t1 {
      m1(int) from C;
      continue t1;
    }
  }

The corresponding inductive full projection still fails on recursive merging.

  $ nuscr project RecExposesChoiceHead.nuscr S@RecExposesChoiceHead --mode inductive-full
  project: User error: Unable to merge: m1(int) from C; (end) and rec SEND {
           m2(int) from C; continue SEND; } when projecting on role S
  [124]

Nested recursion variables that enter the same graph state collapse to one
state-derived binder before EFSM conversion.

  $ nuscr project SharedLoopEntry.nuscr A@SharedLoopEntry --mode coinductive-full
  rec t0 {
    choice at A {
      m1() to B;
      continue t0;
    } or {
      m2() to B;
      continue t0;
    }
  }

  $ nuscr project SharedLoopEntry.nuscr B@SharedLoopEntry --mode coinductive-full
  rec t0 {
    choice at A {
      m1() from A;
      continue t0;
    } or {
      m2() from A;
      continue t0;
    }
  }

The graph-to-local conversion preserves distinct loop entries within the same
cycle.

  $ nuscr project DistinctLoopEntries.nuscr A@DistinctLoopEntries --mode coinductive-full
  rec t0 {
    Start() to B;
    rec t1 {
      Step() to B;
      choice at A {
        Inner() to B;
        continue t1;
      } or {
        Outer() to B;
        continue t0;
      }
    }
  }

Reused recursion variable names in disjoint scopes
==================================================

A recursion variable name reused in sibling choice branches binds to its own
lexical scope. Each branch keeps its own loop body instead of collapsing onto
the last binder that shared the name.

  $ nuscr project SiblingReusedRecVar.nuscr A@SiblingReusedRecVar --mode coinductive-full
  choice at A {
    apple() to B;
    rec t1 {
      red() to B;
      continue t1;
    }
  } or {
    banana() to B;
    rec t2 {
      yellow() to B;
      continue t2;
    }
  }

Legacy EFSM and codegen consumers
=================================

The existing EFSM and codegen paths consume the coinductive local type.

  $ nuscr --projection coinductive-full --fsm C@FullOnlyReceiveMerge FullOnlyReceiveMerge.nuscr | sed -n '1,11p' | sed 's/[[:space:]]*$//' | sed '/^$/d'
  digraph G {
    0;
    2;
    4;
    0 -> 2 [label="B?Bar()", ];
    0 -> 4 [label="B?Foo()", ];
    }

  $ nuscr --projection coinductive-full --gencode-ocaml B@BasicMessage BasicMessage.nuscr | sed -n '1,4p'
  module type Callbacks  =
    sig type nonrec t val state0ReceivePing : t -> unit -> t end
  module Impl_BasicMessage_B(CB:Callbacks) =
    struct

  $ nuscr --projection coinductive-full --fsm A@SharedLoopEntry SharedLoopEntry.nuscr | sed '/^ *$/d'
  digraph G {
    0;
    0 -> 0 [label="B!m1()", ];
    0 -> 0 [label="B!m2()", ];
    }

  $ nuscr --projection inductive-full --fsm A@SharedLoopEntry SharedLoopEntry.nuscr
  nuscr: I'm sorry, it is unfortunate Multiple recursions with variables in
         choices is not implemented (raised at lib/mpst/efsm.ml: line 332)
  [124]

Reference examples
==================

Representative non-parallel session-types-main coinductive-full cases project
successfully.

  $ nuscr project SessionTypesMainExamples.nuscr r@Gcf3 --mode coinductive-full
  choice at p {
    l1() from p;
    (end)
  } or {
    l2() from p;
    (end)
  } or {
    l3() from p;
    (end)
  }

  $ nuscr project SessionTypesMainExamples.nuscr r@Gmf1 --mode coinductive-full
  rec t0 {
    choice at q {
      a() from q;
      reset() from q;
      continue t0;
    } or {
      b() from q;
      continue t0;
    } or {
      done() from q;
      (end)
    }
  }

  $ nuscr project SessionTypesMainExamples.nuscr d@Example4 --mode coinductive-full
  rec t0 {
    choice at c {
      loop() from c;
      continue t0;
    } or {
      stop() from c;
      (end)
    }
  }
