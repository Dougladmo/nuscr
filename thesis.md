Coinductive Projection for Scribble: Soundness, Completeness,

and Implementation


```
Abstract
```
Multiparty session types (MPST) provide a top-down method for specifying distributed pro-
tocols globally and checking each participant locally. Projection is the step that extracts the
local behaviour expected from each role. This step is subtle: roles may observe choices only
indirectly, recursive behaviours may be operationally equivalent despite different syntax, and
mergeability must remain expressive without breaking the correspondence between global and
local reductions.
This report studies how coinductive projection for Scribble can be specified, proved correct,
and implemented. It develops a synchronous semantics for Scribble, relates standard protocols
to Scribble normal forms, and defines an association relation between global protocols and local
typing contexts based on coinductive projection, local subtyping, and plain or full merge. The
main technical results are soundness and completeness theorems for association, showing that
global and local reductions simulate one another under the stated projection conditions.
The theory is accompanied by an implementation inνScr through explicit projection modes,
a graph-based coinductive construction of local behaviour, and reconstruction back into local
protocol syntax. The case studies show how this implementation accepts some recursive pro-
tocols rejected by inductive projection while preserving local determinability as a boundary of
the supported fragment.


## Contents

- 1 Introduction
- 2 Background on Scribble
   - 2.1 Standard Scribble Syntax
   - 2.2 Scribble Fragment
   - 2.3 Example Scribble Protocols
   - 2.4 Synchronous Semantics of Scribble
   - 2.5 Scribble Normal Forms
   - 2.6 Normalisation
   - 2.7 Operational Correspondence
- 3 Coinductive Projection and Association
   - 3.1 Inductive Projection
   - 3.2 Coinductive Projection
      - 3.2.1 Coinductive Projection Relation
      - 3.2.2 Coinductive Merge
   - 3.3 Local Subtyping
   - 3.4 Typing Contexts
   - 3.5 Association
   - 3.6 Proofs of Soundness and Completeness
      - 3.6.1 Auxiliary Lemmas
      - 3.6.2 Soundness
      - 3.6.3 Completeness
   - 3.7 From Normal Forms Back to Standard Forms
- 4 Implementation inνScr
   - 4.1 Implementation Goals and Existing Pipeline
   - 4.2 Projection Modes and Integration Points
   - 4.3 Global Graph Construction
   - 4.4 Computing Local Behaviour with Knowledge Sets
   - 4.5 Case Studies
- 5 Conclusion and Future Work
   - 5.1 Future Work
- A Proofs for Soundness and Completeness
- B A Tutorial on Coinduction
   - B.1 Induction as a Least Fixed Point
   - B.2 Coinduction as a Greatest Fixed Point
   - B.3 A Stream Example
   - B.4 Use of Coinduction in This Report


## Chapter 1

# Introduction

Distributed systems are now ubiquitous, from cloud services and payment infrastructure to col-
laborative applications and message-driven architectures. These systems rely on protocols that
coordinate independently implemented participants, but designing such protocols is difficult.
A participant may wait for a reply that its peer is not ready to send, two roles may disagree
about which branch of an interaction has been selected, or one endpoint may leave a recursive
interaction while another still expects the loop to continue. The problem is therefore not only
the data carried by messages, but also the shape of the conversation itself.
Multiparty session types (MPST) address this problem by making the conversation a typed
object. Honda, Yoshida, and Carbone [5] introduced the top-down methodology in which a
whole communication scenario is specified as aglobal type and then projected to onelocal
typefor each participant. Each endpoint implementation can then be checked against its own
local view, while the global specification records the intended conversation as a whole. When
the projected local views remain compatible with the global specification, endpoint checks can
inherit the usual MPST guarantees: communications match, participants do not get stuck
because of protocol disagreement, and endpoint behaviour follows the global contract.
Projection is the key step in this workflow: it turns the global description into the local
behaviour expected from each role. For a direct communication, this step is simple: the sender
sees an output, the receiver sees an input, and unrelated roles continue unchanged. Choices and
recursion make the situation more delicate. A role may observe the consequence of a choice only
later in the protocol, and recursive protocols may describe the same ongoing behaviour even
when their finite syntax is arranged differently. Projection must therefore be expressive enough
for natural protocols while still preserving the connection between the global description and
the local views.
Recent work on top-down and bottom-up MPST highlights this balance. Bottom-up ap-
proaches can check collections of local behaviours directly, but their generality can make liveness
and inference costly [13]. Yoshida and Hou [14] revisit the “Less is More” perspective and show
that top-down reasoning can still give a precise correspondence between global protocols and
local typing contexts. We follow this top-down methodology, aiming to make projection more
expressive while preserving the global/local correspondence that justifies local checks.
Scribble [4, 15, 8] is the concrete protocol language used in this report. It provides MPST-
style global and local protocol descriptions in a notation close to the one used by protocol
designers. We use Scribble as the setting for the theory developed below. The practical target
isνScr [16], an extensible MPST toolchain for working with Scribble-style multiparty protocols.
Our implementation uses this toolchain to study how coinductive projection can be added to
the existing top-down workflow.
The contributions are as follows. First, the report gives a synchronous semantics for Scribble
protocols. Second, it defines the local subtyping and projection machinery needed to compare
global specifications with local typing contexts. Third, it gives a coinductive projection relation


with both plain and full merge variants for branch continuations. Fourth, it proves soundness
and completeness results for association, showing that global and local reductions simulate each
other under coinductive projection and subtyping. Finally, it uses this theory to guide the
correspondingνScr implementation of coinductive projection.


## Chapter 2

# Background on Scribble

This chapter introduces the Featherweight Scribble language [8] used in the rest of the report.
Scribble has global protocols, which describe the whole conversation, and local protocols, which
describe the behaviour of one endpoint. We first present the standard syntax and a synchronous
reduction semantics for both views. We then introduce global and local normal forms, define
normalisation, and record the operational correspondence between the standard and normal-
form presentations.

### 2.1 Standard Scribble Syntax

Definition 2.1.1(Standard Scribble syntax).A standard Scribble global protocolPnames a
collection of roles and gives a bodyGthat describes their interaction:

```
P ::= global protocolpro(roleA 1 ,...,roleAm){G}
G ::= a(S)fromAtoB; G
| choice atA{G 1 }or ···or{Gn}
| rect{G}
| continuet
| end.
```
A standard local protocolLis written from the point of view of one endpoint roleA, with body
T:
L ::= local protocolproatA(roleA 1 ,...,roleAm){T }
T ::= a(S)toB; T
| a(S)fromB; T
| choice atA{T 1 }or···or{Tn}
| rect{T }
| continuet
| end.
HereA,Brange over roles,aranges over message labels,Sranges over payload sorts, and
n≥1 is the number of branches in a standard choice. A payload sort is the type of data carried
by a message, such asintorstring.
The global interactiona(S)fromAtoB;Gmeans that roleAsends labela, carrying a pay-
load of sortS, to roleB, after which the protocol continues asG. The local actionsa(S)toB;T
anda(S)fromB; T describe the corresponding send and receive from the endpoint’s point of
view.
A choice is controlled by the role named afterchoice at. In a global protocol, that role
selects the branch by sending the first message of the chosen branch. In a local protocol, the


same syntax records the endpoint’s local view of such a branch decision: the endpoint either
makes the choice by sending, or waits for a peer to reveal the choice by receiving.
Recursion gives a finite description of an interaction that may repeat. The formrect{X},
whereXis eitherGorL, introduces a named recursion pointt. The constructcontinuetreturns
to control that point. Thus a protocol can describe a loop without writing out every possible
iteration.

### 2.2 Scribble Fragment

The full Scribble syntax is more general than the protocols studied in this report. We restrict
attention to protocols whose choices have a consistent sender and first receiver, whose recursion
variables are closed and guarded, and whose branch does not start with an immediate recursive
jump.

- global choices are non-mixed: every branch of a global choice starts with a message sent by
    the selector to the same first receiver, and the labels at that first visible action are distinct.
    The following protocol is outside the fragment because the first receiver differs between the
    two branches:
       choice atA{
          ok(unit) fromAtoB;end
       }or{
          cancel(unit) fromAtoC;end
       }
    The branch decision is not observed consistently, sinceBsees one branch first whileCsees
    the other.
- similarly, local choices are non-mixed: every branch of a local choice starts with sends to
    the same peer, or every branch starts with receives from the same peer, with distinct labels.
    The following local protocol is outside the fragment because one branch starts with a send
    and the other starts with a receive:
       choice atA{
          ok(unit) toB; end
       }or{
          cancel(unit) fromB;end
       }
- recursion variables are closed, so everycontinuerefers to an enclosingrec, and recursion
    is guarded by communication. Thuscontinuetis outside the fragment when there is no
    enclosing recursion, andrect{continuet}is outside the fragment because the recursion
    jumps back without first performing a communication.
- a branch is not headed bycontinuet, because the branch selection must be observable
    before control returns to a recursion point. The following protocol is outside the fragment:

```
rect{
choice atA{
continuet
}or{
stop(unit) fromAtoB;end
}
}
```
```
The first branch returns to the loop before making the branch decision observable.
```

The choice and continue-headed branch restrictions reappear later in definition of projection in
Chapter 3.

### 2.3 Example Scribble Protocols

Example 2.3.1(Wallet protocol).The first example is a small buyer, seller, and bank protocol.
The buyer asks the seller for a quote, then either accepts the price and pays through the bank
or cancels:
global protocol Wallet(role Buyer, role Seller, role Bank){
quote(int) from Buyer to Seller;
price(int) from Seller to Buyer;
choice at Buyer{
accept(unit) from Buyer to Seller;
pay(int) from Buyer to Bank;
approved(unit) from Bank to Seller;
receipt(unit) from Seller to Buyer;
}or{
cancel(unit) from Buyer to Seller;
}
}

The buyer controls the final choice; if the buyer accepts, the payment interaction with the bank
happens afterwards, and if the buyer cancels, the protocol terminates.
A corresponding local protocol has a similar structure, but it describes one role. For example,
the buyer-side behaviour for the wallet interaction can be written as:

```
local protocol Wallet at Buyer(role Seller, role Bank){
quote(int) to Seller;
price(int) from Seller;
choice at Buyer{
accept(unit) to Seller;
pay(int) to Bank;
receipt(unit) from Seller;
}or{
cancel(unit) to Seller;
}
}
```
Example 2.3.2(Polling protocol). The second example is a recursive polling protocol:

```
global protocol Poll(role Client, role Server){
rec Loop{
choice at Client{
again(unit) from Client to Server;
status(int) from Server to Client;
continue Loop;
}or{
stop(unit) from Client to Server;
}
}
}
```
This protocol is finite representation for a potentially unbounded interaction. If the client sends
again, the server replies with a status message and the protocol returns toLoop. If the client
sendsstop, the interaction exits the loop and terminates.


### 2.4 Synchronous Semantics of Scribble

We now consider how protocols reduce. Rumyana and Yoshida [8] studied Featherweight Scrib-
ble with an asynchronous semantics, where sending and receiving are separate events and a
message may be in transit before it is received. We will use a synchronous presentation: a
communication step records the message as a single interaction between its sender and receiver.
For local protocols, a step is the single endpoint action performed by the owner of the local
protocol.

Definition 2.4.1(Transition labels and subject).The labels are:

α::=pq:a, β::=pq!a|pq?a.
pq:ais the global messageafromptoq. pq!ais the local output byptoq, andpq?ais
the local input bypfromq. We omit payload sorts from labels because these reductions only
record the visible action. For all three labels, we write:

```
subject(pq:a)≜{p,q}, subject(pq!a)≜{p,q}, subject(pq?a)≜{p,q}.
```
Definition 2.4.2(Standard global reduction). The standard global reduction relationG−→Gα ′
is defined by:
GStd-Msg

a(S)fromptoq; G′−−→Gpq:a ′
GStd-Choice
1 ≤j≤n Gj
pq:a
−−→G′
choice atp{G 1 }or···or{Gn}
pq:a
−−→G′
GStd-Rec
G[rect{G}/continuet]−→Gα ′
rect{G}
α
−→G′
The message rule consumes a leading communication. The choice rule follows one branch
and performs the first communication of that branch. The recursion rule unfolds the loop body
before taking a step.

Definition 2.4.3(Standard local reduction).For a local protocol owned by roleA, the standard

local reduction relationT −→Tβ ′is defined by:

```
LStd-Send
```
```
a(S)toB; T′
AB!a
−−−→T′
LStd-Recv
```
a(S)fromB; T′−−−→TAB?a ′
LStd-Choice
1 ≤j≤n Tj
β
−→T′
choice atC{T 1 }or ···or{Tn}
β
−→T′
LStd-Rec
T[rect{T}/continuet]
β
−→T′
rect{T}
β
−→T′
The owner role is fixed by the local protocol being reduced. A send fromAtoBhas label
AB!a, while a receive byAfromBhas labelAB?a. A local choice follows the first local action
of one branch.


### 2.5 Scribble Normal Forms

Standard Scribble is convenient for writing protocols, but its choices do not always expose
the first interaction of each branch at the top level. For the later theory, we use Scribble
normal forms, following Neykova and Yoshida [8]. In a normal form, the first action of each
branch is visible directly in the branch head. This gives reduction rules a clearer shape, while
normalisation relates the normal-form presentation back to standard Scribble.

Definition 2.5.1(Global and local Scribble normal forms).Global normal forms are:

```
P ::= global protocolpro(roleA 1 ,...){G}
G ::= choice atA{Ni}i∈I|N|rect{N}
N ::= a(S)fromAtoB; G|continuet|end.
```
Local normal forms are:

```
L ::= local protocolproatA(roleA 1 ,...){T}
T ::= choice atA{Mi}i∈I|M|rect{M}
M ::= a(S)toB; T|a(S)fromB; T|continuet|end.
```
Normal forms are not meant to introduce new protocol behaviour. They expose the first
action of each branch directly, so the reduction rules do not have to search through nested
choices or recursion to find the next observable action. This is what allows global normal forms
to support context rules. Local normal forms remain endpoint-only, so their reductions do not
need such rules.

Definition 2.5.2(Global normal-form reduction). The global normal-form reduction relation
G−→α G′is defined by:
GNF-Msg

a(S)fromptoq;G′
pq:a
−−→G′
GNF-Choice
j∈I
choice atp{ai(Si)fromptoq;Gi}i∈I
pq:aj
−−−→Gj
GNF-Rec
N[rect{N}/continuet]−→α G′
rect{N}−→α G′
GNF-Ctx-Choice
∀i∈I. Gi−→α G′i subject(α)∩{p,q}=∅
choice atp{ai(Si)fromptoq;Gi}i∈I−→α choice atp{ai(Si)fromptoq;G′i}i∈I
GNF-Ctx-Msg
G
pq:a
−−→G′ {s,t}∩{p,q}=∅
m(S)fromstot; G
pq:a
−−→m(S)fromstot;G′
The first three rules mirror the surface steps of standard Scribble. The two context rules are
available only in normal form. A normal-form choice exposes the selectorp, the first receiverq,
the branch labelsai(Si), and the continuationsGi, so an unrelated communication can safely
commute under all branches when its subject is disjoint from{p,q}.


Definition 2.5.3(Local normal-form reduction).For a local normal-form protocol owned by

A, the relationT
β
−→T′is defined by:
LNF-Send

```
a(S)toB;T′
AB!a
−−−→T′
```
```
LNF-Recv
```
```
a(S)fromB;T′−−−→AB?a T′
LNF-Choice
j∈I Mj
β
−→T′
choice atC{Mi}i∈I
β
−→T′
LNF-Rec
M[rect{M}/continuet]−→β T′
rect{M}
β
−→T′
```
The local normal-form rules are the local counterpart of the standard local rules. They do
not add context rules: a local protocol describes one endpoint, so there is no independent later
communication to commute past the current endpoint action.

### 2.6 Normalisation

Definition 2.6.1 (Global normalisation). Global normalisation translates standard global
Scribble into global normal forms. We usenfGfor the translation function. The translation
uses global unfolding:

```
unfoldG(rect{N}) =unfoldG
```
##### 

```
N[rect{N}/continuet]
```
##### 

```
, unfoldG(G) =G otherwise,
```
and global flattening:

```
flattenG(choice atA{Gi}i∈I) =
```
##### [

```
i∈I
```
```
flattenG(Gi)
```
```
flattenG(G) = {G} otherwise.
```
```
We definenfGstructurally:
```
```
nfG(end) = end
nfG(continuet) = continuet
nfG(a(S)fromAtoB;G) = a(S)fromAtoB;nfG(G)
nfG(rect{G}) = unfoldG(rect{nfG(G)}).
```
For choices, if [

```
1 ≤i≤n
```
```
flattenG(nfG(Gi)) ={Gk}k∈K,
```
then
nfG(choice atA{G 1 }or···or{Gn}) =choice atA{Gk}k∈K.


Definition 2.6.2(Local normalisation). Local normalisation is defined in the same way, but
over local protocol bodies. The local unfolding operation is:

```
unfoldT(rect{M}) =unfoldT
```
##### 

```
M[rect{M}/continuet]
```
##### 

```
, unfoldT(T) =T otherwise,
```
and local flattening is:

```
flattenT(choice atA{Ti}i∈I) =
```
##### [

```
i∈I
```
```
flattenT(Ti)
```
```
flattenT(T) = {T} otherwise.
```
```
We definenfTstructurally:
```
```
nfT(end) = end
nfT(continuet) = continuet
nfT(a(S)toB;T) = a(S)toB;nfT(T)
nfT(a(S)fromB;T) = a(S)fromB;nfT(T)
nfT(rect{T}) = unfoldT(rect{nfT(T)}).
```
For choices, if [

```
1 ≤i≤n
```
```
flattenT(nfT(Ti)) ={Mk}k∈K,
```
then
nfT(choice atA{T 1 }or···or{Tn}) =choice atA{Mk}k∈K.

```
For example, letM 1 ,M 2 ,M 3 be local normal-form branch bodies. Then:
```
```
Tex = choice atA{choice atA{M 1 }or{M 2 }}or{M 3 }
nfT(Tex) = choice atA{M 1 ,M 2 ,M 3 }.
```
The inner choice supplies the branch set{M 1 ,M 2 }, and the outer choice supplies the choice
constructor that contains all three branches.

### 2.7 Operational Correspondence

We now relate the two presentations of Scribble used in this chapter. Standard Scribble stays
close to the source syntax, while normal forms give the later rules a more stable shape. The aim
of this section is to justify working with normal forms by showing how standard reductions are
preserved. The global result is one-way, because global normal-form reduction has context rules
that standard Scribble does not have. For local protocols, the correspondence can be stated in
both directions, since local normal-form reduction adds no context rules.

Proposition 2.7.1(Global normalisation correspondence). For every standard global protocol
Gin this fragment,
G−→Gα ′ =⇒ nfG(G)−→α nfG(G′).


```
The converse does not hold. For example, consider:
```
```
choice atp{
choice atp{
a(unit) fromptoq;
m(unit) fromrtos;
}or{
b(unit) fromptoq;
m(unit) fromrtos;
}
}or{
c(unit) fromptoq;
m(unit) fromrtos;
}
```
This protocol is not already in normal form, because one branch of the outer choice is another
choice. Normalisation flattens it into one normal-form choice with three branch heads fromp
toq, and the continuation of each branch starts withmfromrtos. The normal-form protocol
can therefore performrs:mbyGNF-Ctx-Choice, since{r,s}is disjoint from{p,q}. The
standard protocol cannot perform this step first: its top-level choice must first follow one of the
branch decisions made byp.
For local protocols, normalisation preserves and reflects endpoint reductions.

Proposition 2.7.2 (Local normalisation correspondence). For every standard local protocol
bodyT in this fragment, owned by roleA:

```
T
β
−→T′ =⇒ nfT(T)
β
−→nfT(T′),
```
and
nfT(T)
β
−→T′ =⇒ ∃T′′.T
β
−→T′′andnfT(T′′) =T′.

The local correspondence is two-way because local normal-form reduction does not introduce
context rules. Normalisation only exposes the branch heads and unfolds top-level recursion,
so every local normal-form step comes from the same endpoint action in the standard local
protocol.


## Chapter 3

# Coinductive Projection and

# Association

This chapter develops the projection and association machinery used for the main operational
correspondence result between global and local protocols. We start from the standard inductive
projection of global protocols onto local protocols, generalise it coinductively, and then use local
subtyping to relate the resulting projected local protocols. The chapter ends with soundness
and completeness for this association.

### 3.1 Inductive Projection

In Example 2.3.1, we introduced a global Wallet protocol with a buyer-side local protocol of
similar structure. This similarity is not accidental: the local protocol is obtained by projecting
the global protocol onto Buyer. Projection maps a global protocol to a local protocol describing
the behaviour expected from a single role.The standard definition in the MPST literature [12] is
inductive, defined structurally over the syntax of global protocols. We follow that presentation
to define inductive projection for Scribble global normal forms. For simplicity, in the remainder
of this report we refer to Scribble global and local normal forms as global and local protocols,
respectively, unless stated otherwise.

Definition 3.1.1 (Roles of a global protocol). The roles of a global protocol are defined as
follows:

```
roles(end) = ∅
roles(continuet) = ∅
roles(rect{G}) = roles(G)
roles(a(S)fromptoq;G) = {p,q}∪roles(G)
roles(choice atp{ai(Si)fromptoq;Gi}i∈I) = {p,q}∪
```
##### [

```
i∈I
```
```
roles(Gi).
```
Definition 3.1.2(Inductive projection). We writeG↾r= T when the inductive projection
ofGonto roleris defined and equal toT. The rule[IndProj-Choice-Other]relies on a
partial merge operation

```
d
, defined below, to combine the branch projections of roles that do
```

not observe the choice directly.

```
[IndProj-End] end↾r=end
[IndProj-Var] (continuet)↾r=continuet
[IndProj-Rec-In] (rect{G})↾r=rect{G↾r} r∈roles(G)
[IndProj-Rec-Out] (rect{G})↾r=end
ifr /∈roles(G) andfv(G)⊆{t}
[IndProj-Msg-Send] (a(S)fromptoq;G)↾p=a(S)toq; (G↾p)
[IndProj-Msg-Recv] (a(S)fromptoq;G)↾q=a(S)fromp; (G↾q)
[IndProj-Msg-Other] (a(S)fromptoq;G)↾r=G↾r r /∈{p,q}
[IndProj-Choice-Sel] (choice atp{ai(Si)fromptoq;Gi}i∈I)↾p
=choice atp{ai(Si)toq;Gi↾p}i∈I
[IndProj-Choice-Recv] (choice atp{ai(Si)fromptoq;Gi}i∈I)↾q
=choice atp{ai(Si)fromp;Gi↾q}i∈I
[IndProj-Choice-Other] (choice atp{ai(Si)fromptoq;Gi}i∈I)↾r
=
```
```
l
i∈I
(Gi↾r) r /∈{p,q}.
```
If no clause applies, the projection is undefined.

The clauses above follow the usual intuition that projection keeps only the behaviour visible
to the projected role. More concretely:

- Termination and recursion variables are preserved unchanged.
- A recursive protocol is projected by projecting its body whenrparticipates in the body.
    Ifris uninvolved in a closed recursive loop, the projection isend.
- For a messagea(S) fromptoq, the senderprecords an output toq, the receiverqrecords
    an input fromp, and any other role skips the communication.
- For a choice made byptowardsq, the selectorpobtains an internal choice and the receiver
    qobtains an external choice. Any other role must behave consistently across all branches,
    so its branch projections are combined using

```
d
.
```
Definition 3.1.3 (Well formedness for projection). A global protocolGiswell formed for
projectionif projection is defined for every role:

```
∀r∈roles(G). G↾r is defined.
```
The choice clauses are projectable only for protocols satisfying the fragment restrictions from
Section 2.2: consistent selector and first receiver, distinct branch heads, and no continue-headed
branch.
The next definition gives the two merge operations that can be used to instantiate

```
d
.
```
Definition 3.1.4(Inductive plain merge). Plain merge⊓iponly allows syntactically identical
local protocols to be merged:
T⊓ipU=T iff T=U.

It is undefined otherwise. We write

```
dip
i∈ITifor the finite iterated application of⊓
ip.
```

Definition 3.1.5(Inductive full merge).Full merge is the partial binary operation⊓ifon local
protocols defined by the following clauses:

```
[IndMerge-End] end⊓ifend=end
[IndMerge-Var] continuet⊓ifcontinuet=continuet
[IndMerge-Rec] rect{T}⊓ifrect{U}=rect{T⊓ifU}
[IndMerge-Send]
a(S)toq;T⊓ifa(S)toq;U=a(S)toq; (T⊓ifU)
[IndMerge-Recv]
a(S)fromp;T⊓ifa(S)fromp;U=a(S)fromp; (T⊓ifU)
[IndMerge-Choice-Int]
choice atr{ai(Si)toq;Ti}i∈I⊓ifchoice atr{ai(Si)toq;Ui}i∈I
=choice atr{ai(Si)toq; (Ti⊓ifUi)}i∈I
[IndMerge-Choice-Ext]
choice atp{ai(Si)fromp;Ti}i∈I⊓ifchoice atp{aj(Sj′)fromp;Uj}j∈J
=choice atp{ak(Rk)fromp;Vk}k∈I∪J,
```
where the rule is defined only ifSk=S′kfor everyk∈I∩J, and

```
Rk=
```
##### (

```
Sk ifk∈I\J,
Sk′ ifk∈J\I,
```
```
Vk=
```
##### 

##### 

##### 

```
Tk⊓ifUk ifk∈I∩J,
Tk ifk∈I\J,
Uk ifk∈J\I.
```
In all other cases, full merge is undefined.

```
We write
```
```
dif
i∈ITifor the finite iterated application of⊓
if.
Taking
```
```
d
=
```
```
dip
gives inductive plain projection, and taking
```
```
d
=
```
dif
gives inductive full
projection.
Full merge is less restrictive than plain merge only for external choices. An uninvolved role
may safely receive more possible branch labels, because the sender reveals the branch by its
first message. It may not safely send different branch labels, because it has not observed the
branch decision.

Example 3.1.6(Projecting through an unrelated message).Let

```
G=req(int) fromptoq;log(unit) fromqtos;done(unit) fromqtop;end.
```
Projection ontopgives

```
G↾p=req(int) toq; done(unit) fromq;end.
```
The first message is a send byp, the middle message is dropped by[IndProj-Msg-Other],
and the final message is a receive byp.

Example 3.1.7(Plain and full merge for an uninvolved role).Supposepchooses between two
messages toq, and thenqsends eitherx(int)ory(bool)tor:

```
choice atp{
a(unit) fromptoq;x(int) fromqtor; end
or
b(unit) fromptoq;y(bool) fromqtor; end
}
```
Role r is not involved in the first message of either branch, so its branch projections are
x(int) fromq;endandy(bool) fromq;end. Plain merge rejects them because they are not struc-
turally equal. Full merge accepts them as one external choice fromqwith both labels.


### 3.2 Coinductive Projection

The inductive definition of projection is highly syntax-directed, which can be restrictive when
handling global protocols, particularly recursive ones. Consider the following protocol.

Example 3.2.1(Recursive optional monitor).Let

```
Gmon=rect{choice atp{
poll(unit) fromptoq;continuet
or
report(unit) fromptoq;
notify(unit) fromqtor;continuet}}.
```
We project ontor. In the first branch,rdoes not participate, yieldingcontinuet. In the second
branch,rreceivesnotifyfromq, yielding

```
notify(unit) fromq;continuet.
```
Plain merge rejects these branch projections because they are unequal. Full merge also rejects
them, since one branch begins with continue t while the other begins with a receive action.
Intuitively, however,r’s local view is simply a repeated notification:

```
Tr=recu{notify(unit) fromq;continueu}.
```
This example motivates a more expressive notion of projection, namely coinductive projection,
based on protocol behaviour rather than syntactic structure alone.

Coinductive definitions characterise the greatest relation closed under a given set of ob-
servational rules. In our setting, protocols are observed through their head interactions after
recursive unfolding. This permits recursive protocols to be compared behaviourally rather than
by the syntactic placement of recursion binders. Readers unfamiliar with coinduction may wish
to consult the tutorial in Appendix B, as well as standard references such as Kozen and Silva [7]
and Pierce [11, Chapter 21].

Definition 3.2.2(Unfolding).The unfolding operation exposes the first interaction of a recur-
sive protocol. We slightly abuse notation by using the same unfolding function for global and
local normal forms:

```
unfold(rect{U}) =unfold
```
##### 

```
U[rect{U}/continuet]
```
##### 

```
, unfold(U) =U otherwise.
```
#### 3.2.1 Coinductive Projection Relation

Definition 3.2.3(Coinductive projection). Thecoinductive projectionof a global protocolG
onto roleris the largest relationG↓rT between globalsGand local protocolsT such that,


wheneverG↓rTholds, the following clauses are satisfied:

```
[CoProj-End] r /∈roles(G) impliesunfold(T) =end.
[CoProj-Msg-Recv]
unfold(G) =a(S)fromptor;G′implies
unfold(T) =a(S)fromp;T′and G′↓rT′.
[CoProj-Msg-Send]
unfold(G) =a(S)fromrtoq;G′implies
unfold(T) =a(S)toq;T′and G′↓rT′.
[CoProj-Msg-Other]
unfold(G) =a(S)fromptoq;G′, r /∈{p,q}implies G′↓rT.
[CoProj-Choice-Recv]
unfold(G) =choice atp{ai(Si)fromptor;Gi}i∈Iimplies
unfold(T) =choice atp{ai(Si)fromp;Ti}i∈Iand∀i∈I. Gi↓rTi.
[CoProj-Choice-Sel]
unfold(G) =choice atr{ai(Si)fromrtoq;Gi}i∈Iimplies
unfold(T) =choice atr{ai(Si)toq;Ti}i∈Iand∀i∈I. Gi↓rTi.
[CoProj-Choice-Other]
unfold(G) =choice atp{ai(Si)fromptoq;Gi}i∈I, r /∈{p,q}implies
∃{Ti}i∈I.
```
##### 

```
∀i∈I. Gi↓rTi
```
##### 

```
andT=
```
```
l
```
```
i∈I
```
```
Ti.
```
The uninvolved-choice clause depends on some merge operation

d
which we will cover below.
Each clause compares the unfolded head of the current global protocol with the unfolded
head of the local protocol. The rest of the protocol is then required to be in the same coinductive
projection relation, which allows recursive cases to close by returning to a comparison that is
already being checked.

- [CoProj-End]says that, oncerno longer occurs in the global protocol, the local view
    must unfold toend.
- The message clauses either consume a matching local send or receive, or skip a global
    message whenris not involved. In the skip case, the local protocol is unchanged.
- The active choice clauses expose the corresponding local internal or external choice, and
    every branch continuation must again be projectable.
- [CoProj-Choice-Other]handles a choice made by other roles. The branch projections
    must be merged; if the chosen merge operation is undefined, then projection is undefined.

#### 3.2.2 Coinductive Merge

We adapt the coinductive plain and full merge of Udomsrirungruang et al. [13], but make the
interpretation of merge notation explicit. We write

```
⊓cp for coinductive plain merge, ⊓cf for coinductive full merge.
```
```
In the following, let⊓stand for either⊓cpor⊓cf. The notation
```
```
T 1 ⊓T 2 =T
```
is relational: it means that the triple (T 1 ,T 2 ,T) belongs to the greatest ternary relation gener-
ated by the corresponding merge rules. Thus⊓is not assumed to be a binary function on local
protocols. If no such local protocolsTexists, then the merge ofT 1 andT 2 is undefined.


```
For a finite non-empty family (Ti)i∈I, we writeT=
```
d
i∈ITias shorthand for repeated use
of the binary merge relation. That is, the typesTican be ordered asTi 1 ,...,Tinso that there
exist intermediate typesU 2 ,...,Unwith

```
Ti 1 ⊓Ti 2 =U 2 , U 2 ⊓Ti 3 =U 3 , ..., Un− 1 ⊓Tin=Un,
```
andT=Un. Thus

d
is not a iterated function application; it only abbreviates the existence of
such a finite sequence of pairwise merges.

Definition 3.2.4(Coinductive plain merge). Coinductive plain merge is the ternary relation
writtenT 1 ⊓cpT 2 =Tand defined by the following clauses:

```
[PlainCoMerge-End] unfold(T 1 ) =end,unfold(T 2 ) =endimpliesT 1 ⊓cpT 2 =end.
[PlainCoMerge-Send]
unfold(T 1 ) =a(S)toq;U 1 , unfold(T 2 ) =a(S)toq;U 2
implies T 1 ⊓cpT 2 =a(S)toq; (U 1 ⊓cpU 2 ).
[PlainCoMerge-Recv]
unfold(T 1 ) =a(S)fromp;U 1 , unfold(T 2 ) =a(S)fromp;U 2
implies T 1 ⊓cpT 2 =a(S)fromp; (U 1 ⊓cpU 2 ).
[PlainCoMerge-Choice-Int]
unfold(T 1 ) =choice atr{ai(Si)toq;Ui}i∈I,
unfold(T 2 ) =choice atr{ai(Si)toq;Ui′}i∈I
implies T 1 ⊓cpT 2 =choice atr{ai(Si)toq;Ui⊓cpUi′}i∈I.
[PlainCoMerge-Choice-Ext]
unfold(T 1 ) =choice atp{ai(Si)fromp;Ui}i∈I,
unfold(T 2 ) =choice atp{ai(Si)fromp;Ui′}i∈I
implies T 1 ⊓cpT 2 =choice atp{ai(Si)fromp;Ui⊓cpUi′}i∈I.
```
The merge is undefined when no clause matches the unfolded heads.

Definition 3.2.5(Coinductive full merge).Coinductive full merge is the partial ternary relation
writtenT 1 ⊓cfT 2 =Tand defined by the following clauses:

```
[FullCoMerge-End] unfold(T 1 ) =end,unfold(T 2 ) =endimpliesT 1 ⊓cfT 2 =end.
[FullCoMerge-Send]
unfold(T 1 ) =a(S)toq;U 1 , unfold(T 2 ) =a(S)toq;U 2
implies T 1 ⊓cfT 2 =a(S)toq; (U 1 ⊓cfU 2 ).
[FullCoMerge-Recv]
unfold(T 1 ) =a(S)fromp;U 1 , unfold(T 2 ) =a(S)fromp;U 2
implies T 1 ⊓cfT 2 =a(S)fromp; (U 1 ⊓cfU 2 ).
[FullCoMerge-Choice-Int]
unfold(T 1 ) =choice atr{ai(Si)toq;Ui}i∈I,
unfold(T 2 ) =choice atr{ai(Si)toq;Ui′}i∈I
implies T 1 ⊓cfT 2 =choice atr{ai(Si)toq;Ui⊓cfUi′}i∈I.
[FullCoMerge-Choice-Ext]
unfold(T 1 ) =choice atp{ai(Si)fromp;Ui}i∈I,
unfold(T 2 ) =choice atp{aj(Sj′)fromp;Uj′}j∈J
implies T 1 ⊓cfT 2 =choice atp{ak(Rk)fromp;Vk}k∈I∪J.
```
In[FullCoMerge-Choice-Ext], common labels have the same payload sortRk, and

```
Vk=
```
##### 

##### 

##### 

```
Uk⊓cfUk′ ifk∈I∩J
Uk ifk∈I\J
Uk′ ifk∈J\I.
```

The merge is undefined when no clause matches the unfolded heads.

The choice clauses are best understood from the perspective of a role that is uninvolved
in the global choice being projected. Such a role has not observed which branch was selected.
Hence, if its projected behaviour is an internal choice, the alternatives must agree exactly: the
role cannot safely choose different labels in different branches. If its projected behaviour is
an external choice from the same peer, however, the branches may be unioned, because the
incoming label reveals which continuation to follow. Shared labels must still have the same
payload sort and mergeable continuations.

Example 3.2.6(Projecting the recursive optional monitor). Recall Example 3.2.1. To show
Gmon↓rTr, by maximality of coinduction it is enough to exhibit a candidate relation that is
closed by the clauses above. Let

```
Gpoll=poll(unit) fromptoq;Gmon,
Gnotify=notify(unit) fromqtor;Gmon,
Greport=report(unit) fromptoq;Gnotify.
```
We use
Rmon={(Gmon,Tr),(Gpoll,Tr),
(Greport,Tr),(Gnotify,Tr)}.

Starting from (Gmon,Tr),[CoProj-Choice-Other]applies after unfoldingGmon. Sincer /∈
{p,q}, we must check the branch pairs (Gpoll,Tr) and (Greport,Tr). Both are inRmon, and the
merge step returnsTrup to unfolding.
For (Gpoll,Tr),[CoProj-Msg-Other]skips thepollmessage and returns to (Gmon,Tr).
For (Greport,Tr), the same clause skips thereport message and leaves (Gnotify,Tr). Finally,
[CoProj-Msg-Recv]checks the notification:

```
unfold(Tr) =notify(unit) fromq;Tr,
```
and the continuation is again (Gmon,Tr). The coinductive plain merge relation⊓cpalso contains
the needed judgement, because both branch behaviours agree after unfolding. Coinductive full
merge is only needed when compatible external branches must be unioned.

Example 3.2.7 (Coinductively merging recursive streams). We now use an example where
coinductive merge itself has to compare recursive protocols through their unfolded heads. Let

```
Gone=rect{tick(unit) fromstor;continuet},
Gtwo=recv{tick(unit) fromstor;tick(unit) fromstor;continuev},
Gstreams=choice atp{one(unit) fromptoq;Gone}or{two(unit) fromptoq;Gtwo}.
```
We projectGstreamsontor. The two branch continuations project to

```
T 1 =recu{tick(unit) froms;continueu},
T 2 =recv{tick(unit) froms;tick(unit) froms;continuev}.
```
For the two-message stream we also name the one-message remainder:

```
G′two=tick(unit) fromstor;Gtwo, T 2 ′=tick(unit) froms;T 2.
```
The candidate projection relation is

```
Rstreams={(Gstreams,T 2 ),(Gone,T 1 ),
(Gtwo,T 2 ),(G′two,T 2 ′)}.
```

Starting from (Gstreams,T 2 ),[CoProj-Choice-Other]requires the two branch pairs (Gone,T 1 )
and (Gtwo,T 2 ), as well asT 1 ⊓cfT 2 =T 2. The pair (Gone,T 1 ) closes after one receive, because
both sides unfold to atickfromsand return to the same pair. The pair (Gtwo,T 2 ) reduces to
(G′two,T 2 ′), and that pair reduces back to (Gtwo,T 2 ).
We still need to showT 1 ⊓cfT 2 =T 2. We have

```
unfold(T 1 ) =tick(unit) froms;T 1 , unfold(T 2 ) =tick(unit) froms;T 2 ′.
```
By[FullCoMerge-Recv], we needT 1 ⊓cfT 2 ′=T 2 ′. Unfolding again gives

```
unfold(T 1 ) =tick(unit) froms;T 1 , unfold(T 2 ′) =tick(unit) froms;T 2 ,
```
so the merge obligation returns toT 1 ⊓cfT 2 =T 2. Thus coinductive full merge accepts the
two recursive behaviours: both are infinitetickstreams, but one groups the recursion after one
message and the other after two.

### 3.3 Local Subtyping

Projection gives the local protocol expected for a role. However, we often need to compare this
projection with a local protocol that is not syntactically identical to it, but still describes a
compatible interface. This compatibility is expressed by local subtyping: T ⪯U means that
the interface described byT can be used where the interface described byUis expected.
In this report, we do not consider subtyping between payload sorts, thus take≤to be the
identity relation:

##### S≤S

```
[Sort-Id]
```
Definition 3.3.1(Local subtyping). We take≤to be the identity relation on payload sorts.
Thelocal subtypingrelation⪯is the largest relation on local protocols generated by the following
rules. The double horizontal line marks that the definition is coinductive.

Termination.

```
end⪯end
```
```
=========[Sub-End]
```
Plain send and receive.

```
S′≤S T⪯U
a(S)toq;T ⪯ a(S′)toq;U
```
```
==============================[Sub-Send]
```
##### S≤S′ T⪯U

```
a(S)fromp; T ⪯ a(S′)fromp;U
```
```
====================================[Sub-Recv]
```
Choice at a rolep.

```
J⊆I ∀i∈J. Si′≤Si ∧ Ti⪯Ui
choice atp{ai(Si)toq;Ti}i∈I ⪯ choice atp{ai(S′i)toq;Ui}i∈J
```
```
===============================================================[Sub-Choice-Int]
```
```
I⊆J ∀i∈I. Si≤Si′ ∧ Ti⪯Ui
choice atp{ai(Si)fromp;Ti}i∈I ⪯ choice atp{ai(Si′)fromp;Ui}i∈J
```
```
====================================================================[Sub-Choice-Ext]
```

Recursion.

```
T[rect{T}/continuet]⪯U
rect{T}⪯U
```
```
==========================[Sub-Rec-L]
```
```
T⪯U[rect{U}/continuet]
T⪯rect{U}
```
```
==========================[Sub-Rec-R]
```
Send corresponds tointernal choice(selection), which is contravariant in the carried sort.
A channel interface that can send a more general payload can be used where a more specific
sending interface is expected. Receive corresponds toexternal choice(branching), which is
covariant in the carried sort. A receiving interface that receives a more specific payload sort
can be used where a more general receiving interface is expected.
For choices, the same variance applies to the branch set. The internal choice clause is the
choice-level form of sending: extra selections are harmless because every required branch is still
available. The external choice clause is the choice-level form of receiving: the left-hand side is
the more specific receiving interface, accepting fewer labels and receiving more specific payload
sorts on common labels.

Remark3.3.2 (Reading local subtyping).The rules above use the channel-based interpretation of
subtyping, following Gay and Hole’s session subtyping [3]. Under this interpretation, subtyping
compares channel interfaces rather than process implementations.
The literature also considers process-based subtyping, which asks when one process may
safely replace another. For a comparison of the two views, see Gay [2].

Example 3.3.3(Local subtyping).Let

```
Tproj=rect{choice at Buyer{pay(card)to Seller;continuet,cancel(unit)to Seller;continuet}},
Tpay=recu{choice at Buyer{pay(card)to Seller;continueu}}.
```
ThenTproj⪯Tpay. To see this coinductively, take a relation containing the pair (Tproj,Tpay).
After unfolding both recursive types,[Sub-Choice-Int]applies because{pay}⊆{pay,cancel},
and the only continuation obligation is again (Tproj,Tpay). Thus the proof closes by returning
to the same pair.

### 3.4 Typing Contexts

A global protocol describes a whole interaction, but projection gives one local protocol for each
role. To compare the global protocol with the behaviour of all of its participants, we need
to keep these local protocols together. A typing context is this collection of local protocols,
indexed by role.
We use ∆ for contexts over standard local protocols and Γ for contexts over local normal-
form protocols. When a rule applies to either kind of context, we write Θ to indicate that the
rule may be instantiated with either ∆ or Γ.

Definition 3.4.1(Typing contexts).Astandard typing context∆ is a finite map from roles to
standard local protocol bodies. Anormal-form typing contextΓ is a finite map from roles to
local normal-form protocol bodies. The update Γ[p7→T] replaces the local protocol stored for
rolep, and similarly for ∆[p7→T].
The pointwise normalisation of a standard typing context is the normal-form typing context
nfctx(∆) with the same domain as ∆, defined by

```
nfctx(∆)(p)≜nfT(∆(p)).
```
Definition 3.4.2(Typing context reduction).

```
p:a(S)toq;U
pq!a
−−→p:U
```
```
[Θ-Out]
q:a(S)fromp;U
qp?a
−−−→q:U
```
```
[Θ-In]
```

```
j∈I p:Uj−→β p:U′
p:choicer{Ui}i∈I
β
−→p:U′
```
```
[Θ-Choice]
```
```
p:U[rect{U}/continuet]
β
−→p:U′
p:rect{U}−→β p:U′
```
```
[Θ-μ]
```
##### S≤S′

```
p:a(S)toq;Up, q:a(S′)fromp;Uq
pq:a
−−→p:Up, q:Uq
```
```
[Θ-Sync-Message]
```
```
Cp=choice atp{Ti}i∈I Cq=choice atp{Uj}j∈J
p:Cp
pq!a
−−→p:T q:Cq
qp?a
−−−→q:U pselects a brancha(S) toq,
qaccepts a brancha(S′) fromp, andS≤S′
p:Cp, q:Cq
pq:a
−−→p:T, q:U
```
```
[∆-Sync-Choice]
```
```
Cp=choice atp{ai(Si)toq;Ti}i∈I
Cq=choice atp{a′j(Sj′)fromp;Tj′}j∈J
k∈I l∈J ak=a′l Sk≤Sl′
p:Cp, q:Cq
pq:ak
−−−→p:Tk, q:Tl′
```
```
[Γ-Sync-Choice]
```
```
Θ−→α Θ′
Θ,r:U−→α Θ′,r:U
```
```
[Θ-Lift]
```
- [Θ-Out],[Θ-In],[Θ-Choice], and[Θ-μ]are the local reductions from Chapter 2, lifted
    to entries in a typing context.
- [Θ-Sync-Message]synchronises matching send and receive entries into one context com-
    munication.
- [∆-Sync-Choice]handles standard local choices by using endpoint choice reductions to
    reveal the selected branches first.
- [Γ-Sync-Choice]handles normal-form choices directly, since their labels and continuations
    are already exposed.
- [Θ-Lift]preserves roles outside the subject of the communication.

Proposition 3.4.3(Typing context normalisation correspondence).Let∆be a standard typing
context and letΓ =nfctx(∆). Then:

```
∆
pq:a
−−→∆′ =⇒ Γ
pq:a
−−→nfctx(∆′),
```
and
Γ
pq:a
−−→Γ′ =⇒ ∃∆′.∆
pq:a
−−→∆′andnfctx(∆′) = Γ′.

In the sequel, we write “typing context” for “normal-form typing context”, unless stated
otherwise.


### 3.5 Association

Projection gives a local protocol for each role of a global protocol, while a typing context
records the local interfaces that are actually available. The two need not be syntactically equal:
a context entry may expose a substitutable interface. Association is the relation that connects
these two views. In this section, we focus only on association based on coinductive projection
with full merge.

Definition 3.5.1(Association). A normal-form typing context Γ isassociatedwith a global
Scribble protocolG, written
G⊑Γ,

iff for every rolep∈roles(G), there exists a local protocolTpsuch that

```
G↓pTp and Tp ⪯ Γ(p).
```
The main results state that association is preserved in both operational directions. Sound-
ness starts from a global step and finds a matching context step. Completeness starts from
a context step and finds a matching global step. The two directions are not quite symmetric.
Completeness has exact label matching: a context steppq:acorresponds to a global steppq:a.
Soundness is weaker: from a global steppq:a, the associated context may only be guaranteed
to match somepq:a′with the same participants. This mismatch comes from subtyping: the
context may record a substitutable but branch-narrower sending interface.

Theorem 3.5.2(Soundness of Association). AssumeG⊑Γ. IfG−→α G′, whereα=pq:a,
then there existα′=pq:a′,Γ′, andG′′such that

```
Gα
```
```
′
−→G′′, Γ α
```
```
′
−→Γ′, G′′⊑Γ′.
```
Theorem 3.5.3(Completeness of Association).AssumeG⊑Γ. IfΓ
α
−→Γ′, whereα=pq:a,
then there existsG′such that

```
G
α
−→G′ and G′⊑Γ′.
```
### 3.6 Proofs of Soundness and Completeness

#### 3.6.1 Auxiliary Lemmas

Lemma 3.6.1(Unfoldings: head forms). For any closed, well-guarded global Scribble protocol
G,unfold(G)can only be of the formendorp→q:{ai(Si).Gi}i∈I. For any closed, well-guarded
local Scribble protocolT,unfold(T)can only be of the formend,a(S)toq; T′,a(S)fromp;T′,
orchoice atX{Ti}i∈I.

Lemma 3.6.2(Unfolding is subtyping-equivalent).For any closed, well-guarded local Scribble
protocolT,
unfold(T) ⪯ T and T ⪯ unfold(T).

Lemma 3.6.3(Each branch is below coinductive full merge).Let{Ti}i∈Ibe a finite, non-empty
family of closed, well-guarded local Scribble protocols in LSNF. If coinductive full merge

d
i∈ITi
is defined, then for everyj∈I,
Tj ⪯

```
l
```
```
i∈I
```
```
Ti.
```

Lemma 3.6.4(Inversion of Scribble subtyping).LetU,Tbe local Scribble protocols in normal
form.

(Send.)IfU⪯a(S)toq; T, then there existS′,U′such that

```
unfold(U) =a(S′)toq; U′, S′≤S, U′⪯T.
```
(Receive.)IfU⪯a(S)fromp; T, then there existS′,U′such that

```
unfold(U) =a(S′)fromp;U′, S≤S′, U′⪯T.
```
(Internal choice atA.)IfU⪯choice atA{ai(Si)toB;Ti}i∈I,then there existJ⊇Iand,
for eachj∈J,Uj′,Sj′such that

```
unfold(U) =choice atA{aj(Sj′)toB;Uj′}j∈J, ∀i∈I.(Si≤Si′ ∧ Ui′⪯Ti).
```
(External choice atA.)IfU⪯choice atA{ai(Si)fromB; Ti}i∈I,then there existJ⊆I
and, for eachi∈I, typesUi′,S′isuch that

```
unfold(U) =choice atA{aj(S′j)fromB; Uj′}j∈J, ∀j∈J.(S′j≤Sj ∧ Uj′⪯Tj).
```
Lemma 3.6.5(Inversion of Scribble projection).LetGbe a closed, well-guarded global Scribble
protocol and letpbe a role. AssumeG↓pT 0 andT 0 ⪯Tfor some local protocolT.

1. Ifunfold(T) =choice atp{ai(Si)toq; Ti}i∈I,then either:
    (a) unfold(G) =p→q:{aj(Sj′).Gj}j∈Jfor someJwithI⊆J, and for alli∈Ithere
       existsTi^0 such that

```
Gi↓pTi^0 and Ti^0 ⪯Ti and S′i≤Si;
```
```
(b)unfold(G) =r→s:{bk(Rk).Gk}k∈Kwithp /∈ {r,s}, and there existsTk^0 for each
k∈Ksuch that
Gk↓pTk^0 and Tk^0 ⪯T.
```
2. Ifunfold(T) =choice atp{ai(Si)fromq; Ti}i∈I,then either:
    (a) unfold(G) =q→p:{aj(Sj′).Gj}j∈Jfor someJwithJ⊆I, and for allj∈Jthere
       existsTj^0 such that

```
Gj↓pTj^0 and Tj^0 ⪯Tj and Sj≤Sj′;
```
```
(b)unfold(G) =r→s:{bk(Rk).Gk}k∈Kwithp /∈ {r,s}, and there existsTk^0 for each
k∈Ksuch that
Gk↓pTk^0 and Tk^0 ⪯T.
```
3. Ifunfold(T) =end, thenp /∈roles(G).

Lemma 3.6.6(Matching communication under projection).If two Scribble local protocolsT,U
are supertype of an internal choice and an external choice with matching roles, obtained via pro-
jection from a global type G, i.e.Tp^0 ⪯ unfold(T) =choice atp{ai(Si)toq;Ti}i∈IpandTq^0 ⪯
unfold(T) =choice atp{a′i(Si′)fromq;Ti′}i∈Iq, whereG↓pTp^0 and G↓qTq^0 , then

```
Ip⊆Iq and ∀i∈Ip.
```
##### 

```
ai=a′i ∧ Si≤S′i
```
##### 

##### .


Lemma 3.6.7.IfΓ−→α Γ′, then for allp /∈subject(α),Γ′(p) = Γ(p).

Lemma 3.6.8(Context reduction depends only on the active roles).AssumeΓ 1
pq:a
−−→Γ′ 1 and
Γ 2 (p) = Γ 1 (p),Γ 2 (q) = Γ 1 (q).Then there existsΓ′ 2 such that

```
Γ 2
pq:a
−−→Γ′ 2 ,
```
with
Γ′ 2 (p) = Γ′ 1 (p), Γ′ 2 (q) = Γ′ 1 (q),

and
Γ′ 2 (r) = Γ 2 (r) for allr /∈{p,q}.

Lemma 3.6.9(Inversion of local context reduction). IfΓ−→α Γ′withα≜pq:a, then one of
the following holds:

```
1.unfold(Γ(p)) =a(S)toq;Tpandunfold(Γ(q)) =a(S′)fromp;Tq, withS⪯S′, or
```
```
2.unfold(Γ(p)) =choice atp{ai(Si)toq;Ti}i∈Iandunfold(Γ(q)) =choice atp{a′j(S′j)fromp;Tj′}j∈J,
and there existk∈Iandk′∈Jsuch thatα=ak=a′k′andSk⪯Sk′′.
```
Lemma 3.6.10(Simultaneous Inversion of Association). LetG⊑ΓandΓ−→α Γ′withα≜pq:
a, then either

```
1.unfold(Γ(p)) = a(S) to q;Tp and unfold(Γ(q)) = a(S′) from p;Tq, andunfold(G) =
a(S′′)from p toq;G′, whereS ⪯ S′′ ⪯ S′ and there existTp′,Tq′ such thatG′↓p Tp′
andG′↓qTq′, withTp′⪯TpandTq′⪯Tq, or
```
```
2.unfold(Γ(p)) =choice atp{ai(Si)toq;Ti}i∈Ipandunfold(Γ(q)) =choice atp{a′i(Si′)fromp;Ti′}i∈Iq,
andunfold(G) =choice atp{a′′i(S′′i)fromptoq;G′i}i∈I, whereIp⊆I⊆Iq,∀i∈Ip:
Si⪯S′′i and∃Ui. G′i↓pUiwithUi⪯Ti, and∀i∈Iq: S′′i ⪯S′iand∃Vi. G′i↓qViwith
Vi⪯Ti′, or
```
```
3.unfold(G) =m(S′′)fromstot;G′, where{p,q}∩{s,t}=∅and there existTp′,Tq′such
thatG′↓pTp′andG′↓qTq′, withTp′⪯Γ(p)andTq′⪯Γ(q), or
```
```
4.unfold(G) =choice ats{mj(S′′j)fromstot;G′j}j∈J, where{p,q}∩{s,t}=∅ and for
allj ∈J there existTj′p,Tj′q such thatG′j↓pTj′pand G′j↓q Tj′q, with Tj′p ⪯Γ(p)and
Tj′q⪯Γ(q).
```
#### 3.6.2 Soundness

Proof of Theorem 3.5.2. AssumeG⊑Γ andG
α
−→G′withα=pq:a. We proceed by induction
on the derivation ofG−→α G′.

Case GNF-Msg.ThenG=a(S)fromptoq; G′′, α=pq:aand there exist local protocols
Tp andTp′ such thatG↓p Tp, Tp ⪯Γ(p) andunfold(Tp) =a(S)to q; Tp′ whereG′′↓p Tp′.
Similary, there exist local protocolsTqandTq′such thatG↓pTq, Tq⪯Γ(q) andunfold(Tq) =
a(S′)fromp;Tq′, andG′′↓qTq′. Applying Lemma 3.6.4 and Lemma 3.6.6, we haveunfold(Γ(p)) =
a(Sp)toq; Up, unfold(Γ(q)) =a(Sq)fromp; Uq, whereSp⪯S⪯S′ ⪯Sq. Define Γ′(p) =
Up, Γ′(q) =UqΓ′(x) = Γ(x) forx /∈{p,q}, then by construction Γ−→α Γ′andG′′⊑Γ′.

Case GNF-Choice.Then

```
G=p→q:{ai(Si).Gi}i∈I, α=pq:ajfor somej∈I, G′=Gj.
```

By definition of association and coinductive projection, there exist local protocolsTpandTip
such thatG↓pTp, Tp⪯Γ(p) andunfold(Tp) =choice atp{ai(Si)toq;Tip}i∈I.Similarly there
existTqandTiqsuch thatG↓qTq, Tq⪯Γ(q) andunfold(Tq) =choice atp{ai(Si)fromp;Tiq}i∈I.
Apply Lemma 3.6.4 toTp⪯Γ(p) to obtainIp⊆Iand

```
unfold(Γ(p)) =choice atp{ai(Sip)toq;Ui}i∈Ip,
```
with
∀i∈Ip. Sip≤Si and Tip⪯Ui.
Similarly, applying Lemma 3.6.4 toTq⪯Γ(q) yieldsI⊆Iqand

```
unfold(Γ(q)) =choice atq{ai(Sqi)fromp; Vi}i∈Iq,
```
with
∀i∈I. Si≤Sqi and Tiq⪯Vi.
By Lemma 3.6.6, we haveIp⊆Iqand for alli∈Ip,

```
Spi≤Siq.
```
Fix anyk∈Ipand letα′≜pq:ak. By ruleGNF-Choicewe have

```
Gα
```
```
′
−→G′′ with G′′≜Gk.
```
We next construct the context reduction. From the head forms above, rolepcan output and
roleqcan input along branchk, and sinceSpk≤Sqk, rule Γ-Syncapplies. Thus there exists Γ′
such that
Γ
α′
−→Γ′, Γ′(p) =Uk, Γ′(q) =Vk,

and for allr /∈{p,q}, Γ′(r) = Γ(r).

We showG′′⊑Γ′by constructing witnesses.

Rolep.We haveGk↓pTkpandTkp⪯Uk= Γ′(p).

Roleq. SimilarlyGk↓qTkqandTkq⪯Vk= Γ′(q).

Roler̸=p,q. By definition ofG↓rTr, there exists{Tir}i∈Isuch that

```
unfold(Tr) =
```
```
l
```
```
i∈I
```
```
Tir and ∀i∈I. Gi↓rTir.
```
In particular,Gk↓rTkr. By Lemma 3.6.3,Tkr⪯

d
i∈IT
r
i =unfold(Tr),and henceT
r
k ⪯Tr⪯
Γ(r) = Γ′(r). ThusG′′⊑Γ′.

Case GNF-Rec. ThenG = rec t{G 0 } andG 0 [rec t{G 0 }/continuet] −→α G′. Note that
unfold(G) =G 0 [rect{G 0 }/continuet], soG 0 [rec t{G 0 }/continuet]⊑Γ. By IH there exists

α′ such that Γ α

```
′
−→Γ′, G 0 [rec t{G 0 }/continuet] α
```
```
′
−→G′ andG′ ⊑ Γ′. But by GNF-Rec,
```
Gα

```
′
−→G′, so we are done.
```
Case GNF-Ctx-Choice.Then

```
G=p→q:{ai(Si).Gi}i∈I, ∀i∈I. Gi−→α G′i, ,α=rs:a, {r,s}∩{p,q}=∅,
```
and
G′=p→q:{ai(Si).G′i}i∈I.


For eachi∈I, we construct a context Γisuch thatGi⊑Γi. SinceG⊑Γ, by definition of associ-
ation and coinductive projection there exist local protocolsTp,Tqand families{Tip}i∈I,{Tiq}i∈I
such that

```
G↓pTp, Tp⪯Γ(p), unfold(Tp) =choice atp{ai(Si)toq;Tip}i∈I,
```
```
G↓qTq, Tq⪯Γ(q), unfold(Tq) =choice atq{ai(Si)fromp; Tiq}i∈I,
```
and moreover for eachi∈I,Gi↓pTipandGi↓qTiq.
Define Γiby

```
Γi(p)≜Tip, Γi(q)≜Tiq, Γi(x)≜Γ(x) for allx∈roles(G)\{p,q}.
```
We showGi⊑Γi. Forpandq, the witnesses areTipandTiqas above. For anyx̸=p,q, since
unfold(G) =p→q:{ai(Si).Gi}i∈Iandx /∈ {p,q}, by definition of projection and association
there exist local types{Tix}i∈Isuch that

```
G↓xTx, Tx⪯Γ(x), unfold(Tx) =
```
```
l
```
```
i∈I
```
```
Tix, ∀i∈I. Gi↓xTix.
```
In particular,Gi↓xTix. By Lemma 3.6.3,Tix⪯

d
i∈IT
x
i =unfold(Tx),henceT
x
i ⪯Tx⪯Γ(x) =
Γi(x). ThusGi⊑Γi.

Apply the induction hypothesis to each premiseGi−→α G′iunder the associated context Γi. For
eachi∈I, there existα′i=rs:a′i, Γ′i, andHisuch that

```
Gi
```
```
α′i
−→Hi, Γi
```
```
α′i
−→Γ′i, Hi⊑Γ′i.
```
Fix an arbitraryj∈I, we show that Γ can reduce byα′j. By construction Γ(r) = Γj(r) and

Γ(s) = Γj(s), we apply Lemma 3.6.9 on Γj

```
α′j
−→Γ′jand perform case analysis:
```
1. unfold(Γ(r)) =m(S′)tos;Trandunfold(Γ(s)) =m(S′′);Tswithα′j =mandS′⪯S′′.

```
Hence Γ
```
```
α′j
−→Γ′by Γ-Sync-Message(and Γ-μif necessary).
```
2. unfold(Γ(r)) =choice atr{mk(S′k)tos;Tk′}k∈K,unfold(Γ(s)) =choice atr{m′l(S′′l)fromr;Tl′′}l∈L
    and there existsk∈K,l∈Lsuch thatmk=m′l=a′jandSk′ ≤S′′k. Hence Γ

```
α′j
−→Γ′by
Γ-Sync-Choice(and Γ-μif necessary).
```
In either case we obtain Γ

```
α′j
−→Γ′for some Γ′. By completeness of association, there existsG′
```
such thatG

```
α′j
−→G′andG′⊑Γ′as required.
```
Case GNF-Ctx-Msg.ThenG=m(S)fromstot;G 0 , G 0 −→α G′′ 0 , α=pq:a,{s,t}∩{p,q}=
∅,andG′=m(S)fromstot;G′′ 0.
We first construct a context Γ 0 such thatG 0 ⊑Γ 0.
For roles, sinceG⊑Γ, there existsTssuch thatG↓sTsandTs⪯ Γ(s).By inversion
of projection, there existsTs^0 such thatunfold(Ts) =m(S)tot; Ts^0 andG 0 ↓sTs^0 .Applying
Lemma 3.6.4 toTs⪯Γ(s), we obtainunfold(Γ(s)) =m(Ss)tot; UswithSs≤SandTs^0 ⪯Us.
Similarly for rolet, there existsTtsuch thatG↓tTtandTt⪯Γ(t).By inversion of projection,
there existsTt^0 such thatunfold(Tt) =m(S)froms; Tt^0 andG 0 ↓tTt^0 .Applying Lemma 3.6.4,
we obtainunfold(Γ(t)) =m(St)froms; UtwithS≤StandTt^0 ⪯Ut.
For anyr /∈ {s,t}, since the head message does not involver, by definition of projection
there existsTrsuch thatG 0 ↓rTrandTr⪯Γ(r).
Define Γ 0 by Γ 0 (s)≜Us, Γ 0 (t)≜Ut, Γ 0 (x)≜Γ(x) forx /∈ {s,t}.Then by construction
G 0 ⊑Γ 0.


```
Apply the induction hypothesis toG 0 −→α G′′ 0 under Γ 0. Then there existα′=pq:a′, Γ′ 0 ,
```
andHsuch thatG 0 α

```
′
−→H, Γ 0 α
```
′
−→Γ′ 0 , H⊑Γ′ 0.
Sincesubject(α′) ={p,q}and{s,t}∩{p,q}=∅, Lemma 3.6.7 gives Γ′ 0 (s) = Γ 0 (s) =Usand
Γ′ 0 (t) = Γ 0 (t) =Ut.

```
By ruleGNF-Ctx-Msg,Gα
```
```
′
−→G′′′whereG′′′≜m(S)fromstot;H.
We next reconstruct a reduction from Γ. Since Γ 0 (p) = Γ(p) and Γ 0 (q) = Γ(q), by
```
Lemma 3.6.8 there exists Γ′ such that Γ
α′
−→ Γ′,with Γ′(p) = Γ′ 0 (p), Γ′(q) = Γ′ 0 (q), and
Γ′(x) = Γ(x) for allx /∈{p,q}. In particular, sinces,t /∈{p,q}, Γ′(s) = Γ(s) and Γ′(t) = Γ(t).
It remains to showG′′′⊑Γ′.
Roles. SinceH ⊑ Γ′ 0 , there existsWssuch thatH ↓sWsandWs ⪯Γ′ 0 (s) =Us.By
definition of projection,G′′′↓sm(S)tot;Ws.Sinceunfold(Γ(s)) =m(Ss)tot;UswithSs≤S
andWs⪯Us,we getm(S)tot; Ws⪯unfold(Γ(s)).Hencem(S)tot; Ws⪯Γ(s) = Γ′(s).
Rolet. Similarly, sinceH⊑Γ′ 0 , there existsWtsuch thatH↓tWtandWt⪯Γ′ 0 (t) =Ut.
By definition of projection,G′′′↓tm(S)froms;Wt.Sinceunfold(Γ(t)) =m(St)froms;Utwith
S≤StandWt⪯Ut,we getm(S)froms;Wt⪯unfold(Γ(t)).Hencem(S)froms;Wt⪯Γ(t) =
Γ′(t).
Roler /∈{s,t}.Since the head message does not involver, projection is preserved:G′′′↓r
WriffH↓rWr.FromH⊑Γ′ 0 , there existsWrsuch thatH↓rWrandWr⪯Γ′ 0 (r).Ifr∈{p,q},
then Γ′ 0 (r) = Γ′(r) by construction. Ifr /∈{p,q,s,t}, then Γ′ 0 (r) = Γ 0 (r) = Γ(r) = Γ′(r). Thus
in all casesWr⪯Γ′(r).
ThereforeG′′′⊑Γ′, as required.

#### 3.6.3 Completeness

Proof of Theorem 3.5.3. By induction on the derivation of Γ
α
−→Γ′and case analysis on Lemma 3.6.10.

1. From the premise, we have

```
unfold(Γ(p)) =a(Sp)toq;Up (3.1)
unfold(Γ(q)) =a(Sq)fromp;Uq (3.2)
unfold(G) =a(S)fromptoq;G 0 (3.3)
Sp⪯S⪯Sq (3.4)
G 0 ↓pTp, Tp⪯Up (3.5)
G 0 ↓qTq, Tq⪯Uq (3.6)
```
```
From (3), by ruleGNF-Msg, we deriveG−→α G 0. It remains to showG 0 ⊑Γ′.
For rolep, from (5) we haveG 0 ↓pTpandTp⪯Up= Γ′(p).
For roleq, from (6) we haveG 0 ↓qTqandTq⪯Uq= Γ′(q).
For any roler̸=p,q, sinceG⊑Γ, there existsTrsuch thatG↓r TrandTr⪯ Γ(r).
Becauseris not involved inα, the projection is preserved, soG 0 ↓rTr. By Lemma 3.6.7,
Γ′(r) = Γ(r), henceTr⪯Γ′(r).
```

2. From the premise, we have

```
unfold(Γ(p)) =choice atp{ai(Spi)toq;Ui}i∈Ip (3.7)
unfold(Γ(q)) =choice atp{ai(Sqi)fromp;Vi}i∈Iq
(3.8)
unfold(G) =choice atp{ai(Si)fromptoq;Gi}i∈I
(3.9)
Ip⊆I⊆Iq (3.10)
∀i∈Ip: Sip⪯Si ∧ ∃Tip. Gi↓pTip, Tip⪯Ui (3.11)
∀i∈I: Si⪯Siq ∧ ∃Tiq. Gi↓qTiq, Tiq⪯Vi (3.12)
```
```
By inversion of Γ
pq:a
−−→Γ′, there existsk∈Ip∩Iqsuch thata=ak. SinceIp⊆I, we have
k∈I. From (9) and ruleGNF-Choice, we deriveG−→α Gk. It remains to showGk⊑Γ′.
For rolep, from (11) we haveGk↓pTkpandTkp⪯Uk= Γ′(p).
For roleq, from (12) we haveGk↓qTkqandTkq⪯Vk= Γ′(q).
For any roler̸=p,q, from association there existsWsuch thatG↓rWandW⪯Γ(r). By
definition of projection, there exist{Wi}i∈Isuch that∀i∈I. Gi↓rWiandW=
```
```
d
i∈IWi.
By Lemma 3.6.3, Wk ⪯
```
```
d
i∈IWi = W. Also, by Lemma 3.6.7, Γ
′(r) = Γ(r). Hence
Wk⪯W⪯Γ(r) = Γ′(r), as required.
```
3. We knowunfold(G) =m(S)fromstot;G 0 , where{p,q}∩{s,t}=∅, and there exist
    Tp,Tqsuch thatG 0 ↓pTp,G 0 ↓qTq, withTp⪯Γ(p) andTq⪯Γ(q).
    SinceG⊑ Γ, there existTs,Ttsuch thatG 0 ↓sTs,G 0 ↓t Tt,G↓sm(S)tot;Ts, and
    G↓tm(S)froms;Tt, withm(S)tot;Ts⪯Γ(s) andm(S)froms;Tt⪯Γ(t).
    Define Γ 0 by Γ 0 (s) =Ts, Γ 0 (t) =Tt, and Γ 0 (r) = Γ(r) forr /∈ {s,t}. In particular,
    Γ 0 (p) = Γ(p) and Γ 0 (q) = Γ(q), hence Γ 0
       pq:a
−−→∆ for some ∆. It is easy to check that
    G 0 ⊑Γ 0.
    Applying the induction hypothesis to Γ 0 −−→pq:a ∆, we obtainG 1 such thatG 0 −−→pq:a G 1 and
    G 1 ⊑∆. ByGNF-Ctx-Msg,

```
G
pq:a
−−→G 2 where G 2 =m(S)fromstot;G 1.
```
```
It remains to showG 2 ⊑Γ′.
```
- For roles, by inversion of the send subtyping we haveunfold(Γ(s)) =m(Ss)tot;Us,
    whereSs⪯SandTs⪯Us. By definition of projection,G 2 ↓sm(S)tot;Ts′where
    G 1 ↓sTs′. SinceG 1 ⊑∆, we haveTs′⪯∆(s). By Lemma 3.6.7, ∆(s) = Γ 0 (s) =Ts,
    soTs′⪯Ts⪯Us. Hencem(S)tot;Ts′⪯Γ(s) = Γ′(s). The case fortis symmetric.
- For rolep, sinceG 1 ⊑∆, there existsTp′such thatG 1 ↓pTp′ andTp′⪯∆(p). By
    definition of projection,G 2 ↓pTp′. By Lemma 3.6.8, from Γ 0
       pq:a
−−→∆, Γ
pq:a
−−→Γ′, and
    Γ 0 (p) = Γ(p), Γ 0 (q) = Γ(q), we obtain ∆(p) = Γ′(p). HenceTp′⪯Γ′(p), as required.
    The case forqis symmetric.
- For any other roler, by definition of projection,G 2 ↓rTr′wheneverG 1 ↓rTr′. From
    G 1 ⊑ ∆, we obtainTr′ ⪯∆(r). By Lemma 3.6.7, ∆(r) = Γ 0 (r) = Γ(r) = Γ′(r).
    HenceTr′⪯Γ′(r), as required.
4. We know

```
unfold(G) =choice ats{mj(Sj)fromstot;Gj}j∈J, {p,q}∩{s,t}=∅,
```

and for allj∈Jthere existTjp,Tjqsuch thatGj↓pTjpandGj↓qTjq, withTjp⪯Γ(p) and
Tjq⪯Γ(q).

For eachj∈J, we construct a typing context Γjsuch that Γj
pq:a
−−→Γ′j for some Γ′j and
Gj⊑Γj.

We define Γjrole by role.

- For roles, by association there existsUsuch thatG↓sUandU⪯Γ(s). By definition
    of projection,unfold(U) =choice ats{mj(Sj)tot;Uj}j∈Jand∀j∈J. Gj↓sUj.
    By inversion ofSub-Choice-Int, we have

```
unfold(Γ(s)) =choice ats{mj(S′j)tot;Uj′}j∈Js,
```
```
whereJs⊆J, and∀j∈Js. Uj⪯Uj′.
To construct Γj, let Γj(s) =Uj′ifj∈Js, and Γj(s) =Ujotherwise. Then in either
caseGj↓sUjandUj⪯Γj(s).
```
- For rolet, by association there existsV such thatG↓tV andV ⪯Γ(t). By definition
    of projection,unfold(V) =choice ats{mj(Sj)froms;Vj}j∈Jand∀j∈J. Gj↓tVj.
    By inversion ofSub-Choice-Ext, we have

```
unfold(Γ(t)) =choice ats{mj(Sj′′)froms;Vj′}j∈Jt,
```
```
whereJ⊆Jt, and∀j∈J. Vj⪯Vj′.
To construct Γj, let Γj(t) =Vj′. ThenGj↓tVjandVj⪯Γj(t).
```
- For any other roler, by association there existsWsuch thatG↓rW andW⪯Γ(r).
    By definition of projection, there exists{Wi}i∈J such that∀i∈J. Gi↓rWiand
    W =

```
d
i∈JWi. Define Γj(r) = Γ(r). ThenWj ⪯
```
```
d
i∈JWi=W ⪯Γ(r) = Γj(r),
using Lemma 3.6.3.
```
Since Γj(p) = Γ(p) and Γj(q) = Γ(q), Γjcan reduce by the same communicationpq:a,

so Γj
pq:a
−−→Γ′jfor some Γ′j.

Applying the induction hypothesis to Γj
pq:a
−−→Γ′j, we obtainGj
pq:a
−−→G′jandG′j⊑Γ′j.

Let
G∗=choice ats{mj(Sj)fromstot;G′j}j∈J.

ByGNF-Ctx-Choice, we haveG−→α G∗. It remains to showG∗⊑Γ′.

For roles, we have

```
unfold(Γ(s)) =choice ats{mj(S′j)tot;Uj′}j∈Js,
```
whereJs⊆J, and for eachj∈Js,Uj⪯Uj′andSj′⪯Sj. Sincesis not involved inpq:a,
Lemma 3.6.7 gives Γ′j(s) = Γj(s) =Uj′for eachj∈Js. FromG′j⊑Γ′j, there existsUj′′
such thatG′j↓sUj′′andUj′′⪯Γ′j(s) =Uj′. Thus

```
G∗↓schoice ats{mj(Sj)tot;Uj′′}j∈J and choice ats{mj(Sj)tot;Uj′′}j∈J⪯Γ′(s),
```
since Γ′(s) = Γ(s) by Lemma 3.6.7.

For rolet, similarly,

```
unfold(Γ(t)) =choice ats{mj(Sj′′)froms;Vj′}j∈Jt,
```

```
whereJ⊆Jt, and for eachj∈J,Vj⪯Vj′andSj⪯S′′j. Sincetis not involved inpq:a,
Γ′j(t) = Γj(t) =Vj′. FromG′j ⊑Γ′j, there existsVj′′such thatG′j↓tVj′′andVj′′⪯Vj′.
Hence
```
```
G∗↓tchoice ats{mj(Sj)froms;Vj′′}j∈J and choice ats{mj(Sj)froms;Vj′′}j∈J⪯Γ′(t),
```
```
since Γ′(t) = Γ(t).
For any other roler, by definition of projection there existsW′ such thatG∗↓r W′.
Again by definition of projection, there exists{Wi′}i∈Jsuch that∀i∈J. G′i↓rWi′and
W′=
```
```
d
i∈JW
′
i. Fix anyj∈J. FromG
′
j⊑Γ
′
j, we obtainW
′
j⪯Γ
′
j(r). Sincer /∈ {p,q},
by construction and Lemma 3.6.7, Γ′j(r) = Γ(r) = Γ′(r). Hence, by Lemma 3.6.3,
```
```
W′=
```
```
l
```
```
i∈J
```
```
Wi′⪯Wj′⪯Γ′(r).
```
```
This completes the proof thatG∗⊑Γ′.
```
### 3.7 From Normal Forms Back to Standard Forms

The soundness and completeness theorems above are stated for normal forms. To relate them
back to standard Scribble, we use the established normalisation correspondences: global normal-
isation preserves global reductions, while context normalisation preserves and reflects reductions
of typing contexts.

Corollary 3.7.1 (Standard-form consequences of normal-form correspondence). LetG be a
standard global protocol, and let∆be a standard typing context. Define

```
G=nfG(G) and Γ =nfctx(∆).
```
IfG⊑Γ, then the following hold.

```
(i) IfG−−→Gpq:a ′, then there exista′,G′′, and∆′such that
```
##### G

```
pq:a′
−−−→G′′, ∆
pq:a′
−−−→∆′, G′′⊑nfctx(∆′).
```
```
(ii) If∆
pq:a
−−→∆′, then there existsG′such that
```
```
G−−→pq:a G′ and G′⊑nfctx(∆′).
```
Proof.For (i), Proposition 2.7.1 gives

```
G=nfG(G)
pq:a
−−→nfG(G′).
```
SinceG⊑Γ, Theorem 3.5.2 gives a labelpq:a′, a context Γ′, and a normal-form global protocol
G′′such that
Gpq:a

```
′
−−−→G′′, Γ pq:a
```
```
′
−−−→Γ′, G′′⊑Γ′.
```
The reflected direction of Proposition 3.4.3 then gives ∆′with

```
∆
pq:a′
−−−→∆′ and nfctx(∆′) = Γ′.
```
ThereforeG′′⊑nfctx(∆′).


```
For (ii), Proposition 3.4.3 gives
```
```
Γ =nfctx(∆)
pq:a
−−→nfctx(∆′).
```
SinceG⊑Γ, Theorem 3.5.3 gives a normal-form global protocolG′such that

```
G
pq:a
−−→G′ and G′⊑nfctx(∆′).
```
The corollary is asymmetric. Part (i) starts from a standard global step, because every such
step is preserved by global normalisation. Part (ii) concludes only a normal-form global step:
global normal forms have context rules that standard forms do not, so Proposition 2.7.1 has no
converse direction to apply.


## Chapter 4

# Implementation in νScr

This chapter describes the implementation of the projection modes developed in the previous
chapter. The aim is not to give a line-by-line account of the code, but to explain the represen-
tations and algorithms that make the theory executable. We focus on the projection pipeline,
the graph representation used for coinductive projection, and the way the result is converted
back into the local type syntax already used by the rest of the tool.

### 4.1 Implementation Goals and Existing Pipeline

Our implementation extendsνScr [16], a lightweight Scribble toolchain.νScr already provides
a pipeline from Scribble source files to local endpoint artefacts.

```
Source
file
```
```
Parsed global
protocol
```
```
Internal
global type
```
```
Inductive
projection
```
```
Local
type EFSM
```
```
Local
artefacts
```
```
Figure 4.1: The existingνScr pipeline, with our extension changing the projection stage.
```
Figure 4.1 illustrates the original pipeline. Protocols in a Scribble source file are first parsed
into internal global types, then projected to local types, translated into endpoint finite-state ma-
chines [6], and finally used to generate local Scribble protocols or endpoint code. Our extension
replaces the projection stage with a coinductive variant.
The main design goal is to integrate coinductive projection into the existing architecture
in a clean and extensible way. This leads to two key requirements. First, the implementa-
tion must realise the coinductive behaviour described in the previous chapter. In particular,
recursive protocols should be interpreted according to their observable behaviour, rather than
the syntactic placement of recursion binders. Second, the implementation should preserve the
local type representation expected by the rest ofνScr, so that the surrounding pipeline remains
unchanged: earlier stages still produce internal global protocols, and later stages still consume
ordinary local protocols.
This guides the design we describe below. We extend the projection stage with an inter-
face that provides different projection modes, while keeping the implementation of coinductive
projection encapsulated within that stage.


### 4.2 Projection Modes and Integration Points

The first implementation change is to make the projection strategy explicit. Rather than treat-
ing projection as a fixed operation, we expose it as a user-selectable mode. The available modes
correspond to the four combinations of inductive or coinductive projection with plain or full
merge introduced in the previous chapter.
This provides a small but useful integration point. The projection interface takes a mode,
selects the corresponding algorithm, and returns the standard local type syntax already used
throughoutνScr. For inductive modes, this simply invokes the existing recursive projector. For
coinductive modes, it constructs a local graph for the selected role and then translates that
graph back into the same local type representation. As a result, later stages such as EFSM
construction and local artefact generation do not require a separate coinductive pipeline.
The command line exposes projection through

```
nuscr project FILE ROLE@PROTOCOL --mode MODE.
```
Before printing the projected local protocol forROLE, this command checks that projection
succeeds for every declared role under the selected mode. This mirrors Definition 3.1.3: a
global protocol is well formed for projection only if projection is defined for every role.

### 4.3 Global Graph Construction

Coinductive projection begins by translating the internal global type into a finite graph that
captures the observable communication structure of the protocol. The input to this translation
is the internal global type representation sketched in Figure 4.2. The implementation stores
some additional bookkeeping information, such as lazy unfoldings for recursion variables, but
the constructors shown here are the ones relevant to the graph construction itself.

```
type global_type =
| MessageG of message * RoleName.t * RoleName.t * global_type
| ChoiceG of RoleName.t * global_type list
| MuG of TypeVariableName.t * rec_var list * global_type
| TVarG of TypeVariableName.t * Expr.t list
| EndG
```
```
Figure 4.2: Simplified OCaml representation of internal global types.
```
Recursive behaviour is represented by cycles in the graph rather than by repeatedly unfolding
the syntax. Figure 4.3 shows a simplified version of the graph representation produced by the
construction.
Each node in the graph represents a communication point in the protocol. A state records
the sender, the receiver, and the labelled branches available at that point. Each branch is paired
with a continuation describing how execution may proceed afterwards.
A continuation records two pieces of information: the successor states reachable after the
communication, and whether execution may terminate along that path. Immediately after
graph construction, the successor set is usually either empty, for termination, or a singleton
containing the next state. The representation as a set becomes useful later, when multiple
continuations are combined during local graph construction.
The translation follows the structure of the global type closely. Termination becomes a
continuation marked as reaching the end of the protocol. A message introduces a state with a
single outgoing branch whose continuation is obtained from the remainder of the protocol. A


```
type continuation =
{ states : IntSet.t
; reaches_end : bool }
```
```
type global_branch = message * continuation
```
```
type global_state =
{ sender : RoleName.t
; receiver : RoleName.t
; branches : global_branch list }
```
```
type global_graph =
{ initial_state : int option
; states : global_state array }
```
```
Figure 4.3: Simplified OCaml representation of the finite global graph.
```
choice introduces a state whose branches correspond to the communication heads selected by
the choice role. Recursion binders record the entry state of their body, while recursion variables
become edges back to the recorded state. In this way, potentially infinite recursive behaviour
is represented by a finite cyclic graph.
For example, the following recursive protocol still produces a finite graph:

rec X {
choice at A {
m1() from A to B;
continue X;
} or {
m2() from A to B;
continue X;
}
}

The resulting graph contains a single choice state with senderAand receiverB. Its two
outgoing branches are labelledm1andm2, and both continuations loop back to the same state.
This captures the central idea behind the coinductive representation: potentially unbounded
recursive behaviour is encoded as a finite cyclic structure that can later be projected into local
graphs.

### 4.4 Computing Local Behaviour with Knowledge Sets

After the global graph has been built, the next task is to compute the local behaviour of a
chosen roler. This local behaviour should describe exactly whatrcan observe and perform
in the global protocol, so that the implementation realises Definition 3.2.3. The coinductive
projector does not construct the local type directly. Instead, it first builds the intermediate
local graph shown in Figure 4.4; the next section explains how this graph is translated back
into local type.
A node of the local graph represents a local control state forr. Each node is assigned
an integer identifier when it is first created, and successors are stored by referring to these
identifiers. There are two kinds of node. AnActionnode represents a single visible action ofr,
either sending a message to another role or receiving a message from another role, followed by


one successor state. AChoicenode represents a local branching point, where the next visible
action determines which successor state is taken. Thus the outgoing edges of the local graph are
the continuations of local actions: following an edge means thatrhas performed corresponding
communication and then continues from the successor local state. The use ofint optionallows
termination to be represented directly:Nonerepresentsend, whileSome ipoints to the local
state numberedi.

```
type local_action =
| Send of message * RoleName.t
| Receive of message * RoleName.t
```
```
type local_state =
| Action of local_action * int option
| Choice of RoleName.t * (local_action * int option) list
```
```
type local_graph =
{ initial_state : int option
; states : local_state array }
```
```
Figure 4.4: Simplified OCaml representation of the local graph.
```
The graph is built by subset construction. From the viewpoint ofr, not every global com-
munication is observable. A global state isvisibletorwhen the next communication at that
state hasras its sender or receiver. Otherwise the state is invisible tor: the global protocol
may move through it, butr’s local behaviour performs no corresponding action.
Given a continuation, the algorithm therefore follows invisible communications until it
reaches either termination or visible global states. We call these visible states the frontier
of the continuation. The frontier records all places wherermay next become involved, after
any number of communications between other roles.
Aknowledge setis such a frontier, viewed as the current local state ofr. It contains all
visible global states that are still possible fromr’s point of view. These states may be different
globally, butrcannot distinguish them, because the differences arise only from communications
that do not involver. Each distinct knowledge set is therefore represented by one node in the
local graph.
The role of expansion is to advance one knowledge set by one local step. Suppose the
current knowledge set isK. Each state inKis a possible global state whereris next involved.
Expansion inspects these states together and asks whether they determine one well-defined local
move forr. If they do, the move becomes the outgoing behaviour of the local state forK. Each
branch of that move then leads to a new continuation, which is closed again to form the next
knowledge set. In this way, the local graph is built by repeatedly moving from one knowledge
set to its successor knowledge sets.
Figure 4.5 gives the algorithm at the level used by the implementation. The input toClose
is a graph continuation: a finite set of global states, together with a flag recording whether
termination is also reachable from that point. The initial continuation contains the initial
global state of the global graph. Thus the initial knowledge setK 0 is obtained by closing the
initial global state under invisible communications.
The closure operation is a breadth-first search from this continuation. It keeps a queue of
pending global states and a visited set, so invisible cycles cannot make the search diverge. If the
same closure can both terminate and reach a visible state, projection fails: locally, this would
require combiningendwith a continuing behaviour, which is not a valid local type.
The functionRealiseturns knowledge sets into numbered local graph states. If the knowl-


ProjectRole(G, r, mode):
graph := BuildGlobalGraph(G)
K0 := Close(graph.initial_state, r)
return Realise(K0)

Close(c, r):
pending := queue(c.states)
seen := empty
frontier := empty
reachesEnd := c.reachesEnd

```
while pending is not empty:
s := popFront(pending)
if s is not in seen:
add s to seen
if state s involves r:
add s to frontier
else:
for each branch b from s:
reachesEnd := reachesEnd or b.continuation.reachesEnd
push b.continuation.states onto pending
```
```
if reachesEnd and frontier is not empty:
reject
return frontier
```
Realise(K):
if K is empty:
return end
if K already has a local state:
return that state
id := allocate a local state for K
localState := Expand(K, r, mode)
realise each successor knowledge set in localState
store localState at id
return id

Expand(K, r, mode):
require a uniform direction and peer
require send labels to agree
merge receive branches according to mode
close each branch continuation to obtain successor knowledge sets
return an Action or Choice state

```
Figure 4.5: Subset construction for computing the local graph of roler.
```

edge set is empty, it represents local termination. If the knowledge set has already been assigned
a state number, that number is reused. Otherwise, a fresh state number is allocated, the knowl-
edge set is expanded, and the successor knowledge sets produced by the expansion are realised
in the same way.
The functionExpand implements the uniformity conditions required by the coinductive
projection clauses. All visible states in the knowledge set must agree on the direction of the
next action and on the peer role. Ifris sending, the available labels must also agree. Receive
states are handled according to the selected merge mode. In coinductive plain projection, all
receive states in the knowledge set must have the same message signature. In coinductive full
projection, compatible receive states from the same peer may contribute different labels, which
are combined into one external choice.
Once a local step has been chosen, each branch continuation is computed recursively to
obtain a successor knowledge set. If that successor has already been allocated a local state,
Realisereuses it. This is how recursion is recovered in the implementation. The algorithm
does not compare recursive source fragments syntactically; instead, it detects that the same
finite knowledge set has appeared again and closes the corresponding cycle in the local graph.

### 4.5 Case Studies

We close the chapter with a small set of case studies illustrating where the projection modes
agree and where they differ. The examples are not intended as a performance evaluation, but
as representative tests of the implementation.

```
global protocol CommitProtocol(role client, role manager,
role node1, role node2) {
rec t {
update() from client to manager;
update() from manager to node1;
update() from manager to node2;
ok() from node1 to manager;
ok() from node2 to manager;
ok() from manager to client;
continue t;
}
}
```
```
Figure 4.6: TheCommitProtocolcase study.
```
```
global protocol MonitoringStream(role Agent, role Collector) {
choice at Agent {
rec Heartbeat {
heartbeat(ts: int) from Agent to Collector;
continue Heartbeat;
}
} or {
rec Metrics {
sample(value: int) from Agent to Collector;
continue Metrics;
}
}
}
```
```
Figure 4.7: TheMonitoringStreamcase study.
```

global protocol SupportTicket(role User, role SupportDesk,
role BackendSystem, role Agent) {
rec ticket {
choice at User {
loop() from User to SupportDesk;
choice at BackendSystem {
loop() from BackendSystem to Agent;
continue ticket;
} or {
stop() from BackendSystem to Agent;
rec followup {
choice at User {
loop() from User to SupportDesk;
continue followup;
} or {
stop() from User to SupportDesk;
}
}
}
} or {
stop() from User to SupportDesk;
rec closing {
choice at BackendSystem {
loop() from BackendSystem to Agent;
continue closing;
} or {
stop() from BackendSystem to Agent;
}
}
}
}
}

```
Figure 4.8: TheSupportTicketcase study.
```
global protocol HealthSystem(role P, role HS, role SS,
role AS, role T, role ES) {
rec t {
sendData() from P to HS;
subscribed() from HS to SS;
choice at SS {
nok() from SS to HS;
notSubscribed() from HS to P;
continue t;
} or {
ok() from SS to HS;
account() from HS to AS;
logCreated() from AS to HS;
fwd() from HS to T;
fwdOk() from T to HS;
helpReq() from T to ES;
provideService() from ES to P;
continue t;
}
}
}

```
Figure 4.9: TheHealthSystemcase study.
```

```
Protocol IP IF CP CF
CommitProtocol yes yes yes yes
MonitoringStream yes yes yes yes
SupportTicket no no yes yes
HealthSystem no no no no
```
Table 4.1: Projection results for the selected case studies. IP, IF, CP, and CF abbreviate
inductive plain, inductive full, coinductive plain, and coinductive full projection.

Table 4.1 summarises the projection results. For these examples, the plain and full variants
agree, so the main boundary is between inductive and coinductive projection.
CommitProtocol, shown in Figure 4.6, is a simple distributed commit loop. All four pro-
jection modes accept it. For the client, both the inductive and coinductive projectors produce
the same observable behaviour: sendupdateto the manager, receiveok, and repeat.
MonitoringStream, shown in Figure 4.7, is also accepted by all four modes, but it shows a
difference in the generated local syntax. The inductive projector follows the source structure,
keeping separate recursion binders forHeartbeatandMetrics. The coinductive projector
reconstructs recursion from the local graph instead. For roleAgent, this produces the local
type shown in Figure 4.10: each branch first sends the message that selects the stream, and
then enters a generated recursive loop for the repeated behaviour.

```
Inductive full
```
```
choice at Agent {
rec Heartbeat {
heartbeat(ts: int) to Collector;
continue Heartbeat;
}
} or {
rec Metrics {
sample(value: int) to Collector;
continue Metrics;
}
}
```
```
Coinductive full
```
```
choice at Agent {
heartbeat(ts: int) to Collector;
rec t1 {
heartbeat(ts: int) to Collector;
continue t1;
}
} or {
sample(value: int) to Collector;
rec t2 {
sample(value: int) to Collector;
continue t2;
}
}
```
```
Figure 4.10: Inductive and coinductive projections ofMonitoringStreamfor roleAgent.
```
SupportTicket, shown in Figure 4.8, shows a case where the local behaviour is simple,
even though the source protocol uses several different recursion binders. The source protocol
contains three syntactic loops: the outer ticket loop, a follow-up loop for the user, and a
closing loop for the backend system and agent. The inductive projector rejects the protocol
because these continuations do not match syntactically. The coinductive projector accepts it
by computing the local graph from the behaviour visible to each role. ForAgent, the resulting
local type is the single recursive external choice shown in Figure 4.11: repeatedly receiveloop
fromBackendSystem, or receivestopand terminate.
HealthSystem, shown in Figure 4.9, remains outside the supported projectable fragment.
In this protocol, invisible communications can lead a role to visible states with different peers.
The coinductive projector rejects such a knowledge set because there is no single next peer from
which the role can determine its local action.


rec t0 {
choice at BackendSystem {
loop() from BackendSystem;
continue t0;
} or {
stop() from BackendSystem;
(end)
}
}

```
Figure 4.11: Coinductive projection ofSupportTicketfor roleAgent.
```

## Chapter 5

# Conclusion and Future Work

This report has developed and implemented coinductive projection for Scribble protocols. The
motivation was to make projection depend on the local behaviour observable by each role, rather
than only on the syntactic structure of the global protocol. Coinductive projection addresses
this by computing the behaviour visible to each role, rather than relying only on the syntactic
shape of the source protocol.
The report makes both a theoretical and a practical contribution. Theoretically, it gives
synchronous semantics for Scribble and develops the projection, subtyping, and association
machinery used to relate global protocols to local typing contexts, together with soundness and
completeness results for their reductions. Practically, it integrates coinductive projection into
νScr through explicit projection modes, a graph based construction of local behaviour, and
reconstruction back into local protocols. The case studies illustrate the intended boundary:
coinductive projection accepts some recursive protocols outside the inductive fragment, while
still rejecting protocols where a role cannot determine its next local action.

### 5.1 Future Work

A first direction is to extend the theory to mixed choice. This report works with non mixed
choices, where the relevant local behaviour has a single communication direction. Mixed choice
would allow choices whose branches combine sending and receiving behaviour, increasing expres-
siveness but also requiring a more careful semantic account [9, 10]. Extending the theory would
therefore require labelled transition systems for global and local protocols with mixed choices,
a corresponding coinductive projection relation, and new association results. A synchronous
semantics would be the natural starting point, since it is closest to the setting studied in this
report. The asynchronous setting would be more demanding, because the correspondence would
also need to account for queued messages and temporary differences between global and local
observations.
This extension would also be interesting to implement inνScr. The current knowledge
set construction assumes that the possible next actions in a local state have a uniform shape.
With mixed choice, a knowledge set may instead contain both sends and receives as available
alternatives. Supporting this would therefore require a more general local graph construction
and a reconstruction procedure capable of expressing the richer local choice structure.
A second direction concerns dynamically updatable multiparty session protocols. Work
on dynamically updatable multiparty session protocols introduces aνScr based toolchain for
protocols with dynamic and unbounded participants [1]. Their setting addresses a different
source of expressiveness from the one studied here, namely the ability to add participants
and update communication topologies during protocol execution. A coinductive account of
projection for this framework could generalise the projection mechanism used there, with the
aim of covering a larger class of well formed protocols involving dynamic participants. Such a


development would need both new metatheory and corresponding support inνScr.
A final direction is to connect coinductive projection withνScr’s existing support for refine-
ment types. The toolchain already supports refined payloads through theRefinementTypes
pragma, following the line of work on refined multiparty session types [17]. The coinductive
projector developed in this report does not yet handle this extension. Extending it would mean
preserving not only the communication structure of a protocol, but also the data-dependent
constraints attached to its messages. This may require revisiting subtyping and mergeability,
since compatibility between branches would depend not only on labels and continuations, but
also on the logical relationship between their refinements.


## Appendix A

# Proofs for Soundness and

# Completeness

This appendix contains the full proofs of the auxiliary lemmas used in Section 3.6.


## Appendix B

# A Tutorial on Coinduction

This appendix gives a short tutorial introduction to fixed-point induction and coinduction. Its
purpose is to explain the coinductive proof pattern used in the main text: choose a candidate
relation, check that its elements are supported by the defining clauses, and then use the fact
that the coinductive relation is the greatest fixed point.
The appendix is not intended to develop the general theory of coalgebra or fixed points in
full. It only sets up the intuition and notation needed to read the coinductive projection, merge,
and subtyping arguments used in this report.

### B.1 Induction as a Least Fixed Point

LetUbe a universe of possible objects, and let

```
F:P(U)→P(U)
```
be an operator on subsets ofU. We read a subsetX⊆U as a collection of objects that have
already been established. The operatorFthen describes the rules of construction:F(X) is the
set of objects that can be obtained by applying one rule, using objects fromXas premises.

Definition B.1.1(Monotone operator). An operatorF:P(U)→P(U) ismonotoneif

```
X⊆Y implies F(X)⊆F(Y).
```
In other words, adding more assumptions cannot remove possible consequences.

Definition B.1.2(Closed sets and least fixed points). LetF:P(U)→ P(U) be a monotone
operator.
A setX⊆UisF-closedif
F(X)⊆X.

This means thatXalready contains all one-step consequences of its elements.
A setX⊆Uis afixed pointofF if

```
F(X) =X.
```
Theleast fixed pointofF, writtenμF, is the smallest fixed point ofFwith respect to subset
inclusion:
F(μF) =μF and Y =F(Y) impliesμF⊆Y.

Equivalently,μFis the smallest set closed under the rules described byF.


```
One way to understandμFis by starting from the empty set and repeatedly applyingF:
```
```
∅⊆F(∅)⊆F^2 (∅)⊆···.
```
Each step adds the objects that can be generated from the objects already obtained. The
process stops, conceptually, when applyingF adds nothing new. The result is the least fixed
point: it contains everything forced by the rules, but nothing extra.

Theorem B.1.3(Fixed-point induction). LetF:P(U)→ P(U)be monotone, and letμFbe
its least fixed point. To prove that every inductively generated object satisfies a propertyP⊆U,
it is enough to prove thatP isF-closed:

```
F(P)⊆P.
```
Then
μF⊆P.
The theorem says that we do not prove membership inP separately for each object ofμF.
Instead, we show thatPis preserved by the same rules that generateμF.

Example B.1.4(A small induction proof). TakeU=Nand define

```
F(X) ={ 0 }∪{n+ 1|n∈X}.
```
It is trivial to see the least fixed point of this operator isN: it contains 0, is closed under
successor, and contains no objects not forced by these rules.
Suppose addition is defined by recursion on its first argument:

```
0 +m=m, (n+ 1) +m= (n+m) + 1.
```
We prove thatn+ 0 =nfor alln∈N. Let

```
P={n∈N|n+ 0 =n}.
```
By the principle of fixed-point induction, it is enough to show thatPisF-closed.
First, 0∈P, because
0 + 0 = 0.

Next, supposen∈P, son+ 0 =n. Then

```
(n+ 1) + 0 = (n+ 0) + 1 =n+ 1,
```
son+ 1∈P. HenceF(P)⊆P, and the induction principle gives

```
N=μF⊆P.
```
Thereforen+ 0 =nfor everyn∈N.

RemarkB.1.5 (Relation to standard mathematical induction).For the natural-number operator

```
F(X) ={ 0 }∪{n+ 1|n∈X},
```
the closure conditionF(P)⊆Pexpands to

```
{ 0 }∪{n+ 1|n∈P}⊆P.
```
This is exactly the usual pair of proof obligations:

```
0 ∈P and n∈Pimpliesn+ 1∈P.
```
Thus standard mathematical induction is the least fixed-point induction principle specialised
to the rules generating the natural numbers.


### B.2 Coinduction as a Greatest Fixed Point

Coinduction is the dual of induction. Induction proves membership in the least fixed point
generated by construction rules. Coinduction proves membership in the greatest fixed point
determined by observations.

Definition B.2.1(Consistent sets and greatest fixed points).LetUbe a universe of assertions,
and let
F:P(U)→P(U)

be a monotone operator.
A setX⊆UisF-consistentif
X⊆F(X).

For coinduction,F(X) should be read as the set of assertions that pass one observable check
whenXis used for the follow-up obligations. ThusF-consistency means that every assertion
inXcan be defended for one step, with the remaining obligations again drawn fromX.
Thegreatest fixed point ofF, writtenνF, is the largest fixed point ofF with respect to
subset inclusion:

```
F(νF) =νF and Y =F(Y) impliesY⊆νF.
```
One way to understandνF is by starting from the largest possible setU and repeatedly
applyingF:
U⊇F(U)⊇F^2 (U)⊇···.

HereF removes assertions that fail the one-step observation check. The process stops, con-
ceptually, when applyingF removes nothing more. The result is the greatest fixed point: it
contains exactly the assertions that can keep passing the observation checks indefinitely.

Theorem B.2.2(Principle of fixed-point coinduction). LetF:P(U)→ P(U)be monotone,
and letνFbe its greatest fixed point. IfR⊆U isF-consistent, then

```
R⊆νF.
```
A coinductive proof therefore amounts to choosing a candidate setR of assertions and
provingR⊆F(R). The candidateRmay refer back to itself, but only through the definition
ofF: each return toRmust be guarded by one observable check. This guarded use of the
candidate is what makes the apparently circular proof sound.

### B.3 A Stream Example

Streams are a simple example of coinductive data. Unlike lists, streams do not have an empty
case. In Haskell notation, we can write:

```
data Stream a = Cons a (Stream a)
```
A stream can be observed through two selector functions: headS, which returns the first
element, andtailS, which returns the remaining stream.

```
headS :: Stream a -> a
headS (Cons x _) = x
```
```
tailS :: Stream a -> Stream a
tailS (Cons _ xs) = xs
```

Two streams are behaviourally equal if every observation gives the same result. For streams,
one observation consists of comparing the heads; after that, the tails should again be be-
haviourally equal.
We formalise this one-step test by defining an operator F on binary relations between
streams:
F(R) ={(s,t)|headS(s) =headS(t) and (tailS(s),tailS(t))∈R}.

Thus (s,t)∈F(R) means thatsandtagree on their current heads, and that the remaining
comparison of their tails is already included in the candidate relationR.
Stream bisimilarity, written∼, is the greatest fixed point of this operator:

```
∼= νF.
```
Therefore, to proves∼t, it is enough to find a relationRwith (s,t)∈RandR⊆F(R).
Fixed-point coinduction then givesR⊆νF, so (s,t)∈νF, i.e.s∼t.

Example B.3.1(Two constant streams).Fixa∈A. Consider the two streams

```
s=Consa s, t=Consa t.
```
In Haskell notation:
s = Cons a s t = Cons a t.
We proves∼tby coinduction. Let

```
R={(s,t)}.
```
This relation contains the single assertion that we want to prove. To showR⊆F(R), we only
need to check that this assertion passes one stream observation.
The heads agree:
headS(s) =a=headS(t).

After removing the heads, the remaining comparison is again the same pair:

```
(tailS(s),tailS(t)) = (s,t)∈R.
```
Hence (s,t)∈F(R), soR⊆F(R). By fixed-point coinduction,R⊆∼, and therefores∼t.

### B.4 Use of Coinduction in This Report

The coinductive definitions in this report use the same proof principle as the stream example,
but the relations are over protocols rather than streams. For example, Definition 3.2.3 defines
G↓rTas the largest relation satisfying the projection clauses. Each clause compares the next
observable structure ofGandT, and then requires their continuations to be related again.
Thus, to prove a judgement such asG↓rT, it is enough to construct a candidate relationR
containing (G,T) and show that every pair inRis justified by the projection clauses. The proof
does not need to unfold recursive protocols indefinitely. If applying a projection clause leads to
a continuation pair (G′,T′) that is already inR, that branch is justified by coinduction.


# Bibliography

```
[1] David Castro-Perez and Nobuko Yoshida. Dynamically updatable multiparty session pro-
tocols: Generating concurrent go code from unbounded protocols. In37th European Con-
ference on Object-Oriented Programming, volume 263 ofLeibniz International Proceedings
in Informatics, pages 6:1–6:30. Schloss Dagstuhl – Leibniz-Zentrum f ̈ur Informatik, 2023.
```
```
[2] Simon J. Gay. Subtyping supports safe session substitution. InA List of Successes That
Can Change the World, volume 9600 ofLecture Notes in Computer Science, pages 95–108.
Springer, 2016.
[3] Simon J. Gay and Malcolm Hole. Subtyping for session types in the pi calculus. Acta
Informatica, 42(2–3):191–225, 2005.
```
```
[4] Kohei Honda, Aybek Mukhamedov, Gary Brown, Tzu-Chun Chen, and Nobuko Yoshida.
Scribbling interactions with a formal foundation. In Raja Natarajan and Adegboyega Ojo,
editors,Distributed Computing and Internet Technology, pages 55–75, Berlin, Heidelberg,
```
2011. Springer Berlin Heidelberg.

```
[5] Kohei Honda, Nobuko Yoshida, and Marco Carbone. Multiparty asynchronous session
types. InProceedings of POPL 2008, pages 273–284, 2008.
[6] Raymond Hu and Nobuko Yoshida. Hybrid session verification through endpoint api gen-
eration. volume 9633, pages 401–418, 04 2016.
```
```
[7] Dexter Kozen and Alexandra Silva. Practical coinduction. Mathematical Structures in
Computer Science, 27(7):1132–1152, 2017.
```
```
[8] Rumyana Neykova and Nobuko Yoshida. Featherweight scribble. In Lecture Notes in
Computer Science, volume 11665, pages 236–259. Springer, 2019.
[9] Kirstin Peters and Nobuko Yoshida. Mixed choice in session types. Information and
Computation, 298:105164, 2024.
```
[10] Kirstin Peters and Nobuko Yoshida. Separation and encodability in mixed choice multiparty
sessions. InProceedings of the 39th Annual ACM/IEEE Symposium on Logic in Computer
Science, pages 62:1–62:15. Association for Computing Machinery, 2024.

[11] Benjamin C. Pierce. Chapter 21. InTypes and Programming Languages, chapter 21. MIT
Press, Cambridge, MA, 2002.

[12] Alceste Scalas and Nobuko Yoshida. Less is more: multiparty session types revisited.Proc.
ACM Program. Lang., 3(POPL), January 2019.

[13] Thien Udomsrirungruang and Nobuko Yoshida. Top-down or bottom-up? complexity
analyses of synchronous multiparty session types. InProceedings of POPL 2025, 2025.

[14] Nobuko Yoshida and Ping Hou. Less is more revisited: Association with global protocols
and multiparty sessions.Theoretical Computer Science, 2026.


[15] Nobuko Yoshida, Raymond Hu, Rumyana Neykova, and Nicholas Ng. The scribble protocol
language. In 8th International Symposium on Trustworthy Global Computing - Volume
8358 , TGC 2013, pages 22–41, Berlin, Heidelberg, 2013. Springer-Verlag.

[16] Nobuko Yoshida, Fangyi Zhou, and Francisco Ferreira. Communicating finite state ma-
chines and an extensible toolchain for multiparty session types, 2021.

[17] Fangyi Zhou, Francisco Ferreira, Raymond Hu, Rumyana Neykova, and Nobuko Yoshida.
Statically verified refinements for multiparty protocols. Proceedings of the ACM on Pro-
gramming Languages, 4(OOPSLA):1–30, 2020.