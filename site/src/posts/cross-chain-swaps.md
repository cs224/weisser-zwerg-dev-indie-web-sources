---
layout: "layouts/post-with-toc.njk"
title: "Cross-Chain Swaps from First Principles: Transactions, Bridges, and Settlement"
description: "From database transactions to cross-chain swaps: architectures, custody, recovery, and an overview of wallets and swap services"
seodescription: "Cross-chain swaps explained through atomic swaps, IBC, THORChain, and NEAR Intents, with a guide to bridges, custody, recovery, wallets, and swap services."
creationdate: 2026-12-08
keywords: cross-chain swaps, atomic swaps, fault tolerance, distributed transactions, consensus, two-phase commit, HTLC, IBC, blockchain bridges, custody, settlement, recovery, THORChain, Osmosis, NEAR Intents, Chainflip, liquidity providers, swap aggregators, crypto wallets
date: 2026-12-08
tags: ['post']
---

## Rationale

In our publishing experiments, we repeatedly needed to exchange tokens or move value between blockchains.
In this post, I want to explore the technical mechanisms available for carrying out these cross-chain swaps.

> If you are interested in the earlier publishing experiments, see:
>
> * [Nostr from First Principles](../publishing-nostr-basics/)
> * [Hive from First Principles](../publishing-hive-basics/)
> * [Arweave and AR.IO from First Principles](../publishing-arweave-ario-basics/)
> * [Ethereum Swarm from First Principles](../publishing-ethereum-swarm-basics/)
> * [Flux from First Principles](../publishing-flux-basics/)

To understand cross-chain swaps from first principles, we will start with traditional fault tolerance and transaction processing.
We will then examine how these principles apply to blockchains and how existing systems implement cross-chain coordination and transactional behaviour.

## Order and Agreement

Fred B. Schneider's paper [Implementing Fault-Tolerant Services Using the State Machine Approach: A Tutorial](<https://www.cs.cornell.edu/fbs/publications/SMSurvey.pdf>) provides our starting point.
Its terminology is formal, but the underlying idea is simple: take an initial state and apply a list of operations to it, one after another.
Each operation takes the current state and produces the next state.

In functional programming, this is the familiar **reduce** or **fold** pattern, also explored in [Rich Hickey's writing on reducers](<https://clojure.org/news/2012/05/08/reducers>).
The essential loop looks like this in pseudocode:

```text
state = initial_state
for operation in operations:
    state = apply_operation(state, operation)
```

Or, expressed as a reduction:

```text
final_state = reduce(apply_operation, initial_state, operations)
```

The current value is the **state**, and `apply_operation` supplies the rules for changing it.
Together, these describe what the paper calls a **state machine**.

### Order and Commutativity

Suppose our state is simply the number `10`, and our operations are "add 5" and "multiply by 2":

| Operation order | Calculation | Final state |
| --- | --- | --- |
| Add 5, then multiply by 2 | `(10 + 5) * 2` | `30` |
| Multiply by 2, then add 5 | `(10 * 2) + 5` | `25` |

<br>

Both calculations use the same operations, but produce different results.
The operations **do not commute**: changing their order changes the outcome.

### The Role of Determinism

Now run the same computation on several machines, each running a **replica** of the state machine.
If they start from the same state and apply the same operations in the same order, they reach the same result.
The rules must also be **deterministic**: the same state and operation must always produce the same next state.

> If the current time affects an operation's result, the timestamp must be supplied as part of the agreed input.
> Reading each machine's clock independently could produce different results.

### Coordination Requirements

Schneider separates the coordination requirement into two parts:

* **Agreement:** all correctly functioning replicas receive the same operations.
* **Order:** they process those operations in the same relative order.

The machines can work at different speeds.
Their states match whenever they have processed the same initial part of the list.

The challenge is maintaining agreement and order when messages are delayed, machines fail, or participants send conflicting information.

> **An aside: CRDTs.** Some data types can converge without one agreed global order of updates.
> For example, adding two elements to a set gives the same result in either order.
> [Conflict-free replicated data types (CRDTs)](<https://perso.lip6.fr/Marc.Shapiro/papers/2011/Comprehensive-CRDTs-RR7506-2011-01.pdf>) use commuting concurrent operations or suitable merge rules to achieve this.
> Updates must still propagate between replicas, and some designs require causal ordering, but these structures avoid the need to establish one total order for all updates.

### Paxos and Raft

Our ordered list of operations is usually called a **log**.
A **consensus protocol** lets the replicas agree on which operation belongs at each position in that log, even when some machines fail.
Two of the best-known approaches are **Paxos** and **Raft**:

* **Paxos**, developed by Leslie Lamport, provides a protocol for agreeing on a value.
  Repeated instances, commonly organised as **Multi-Paxos**, establish the successive entries in a replicated log.
  Lamport explains the connection to state machines in [Paxos Made Simple](<https://lamport.azurewebsites.net/pubs/paxos-simple.pdf>).
* **Raft**, developed by Diego Ongaro and John Ousterhout, approaches replicated-log consensus through leader election, log replication, and rules that preserve already committed entries.
  Its paper, [In Search of an Understandable Consensus Algorithm](<https://raft.github.io/raft.pdf>), was explicitly written to make the protocol easier to understand.

Both use **majorities** to make decisions that survive failures.
A group of five replicas can tolerate two crashes and continue agreeing on new entries, provided the remaining three can communicate and conditions allow a stable leader to operate.
If a majority is unavailable, agreement on new entries must wait; previously agreed entries remain protected.

These protocols assume that participants follow their rules, even when machines crash or messages are delayed or lost.
Handling participants that lie or deliberately send contradictory information requires protocols designed for **Byzantine failures**.

## Transactions Within One System

We can use these ideas to build a database that behaves as one logical system, even when it runs on several machines.
We still need to explain how several changes become one transaction.
For example, transferring an amount between two accounts should make the debit and credit visible together.

> Database transaction guarantees are commonly summarised as **ACID**:
>
> * **Atomicity:** all or nothing: all changes take effect, or none do.
> * **Consistency:** transactions preserve the database's defined constraints.
> * **Isolation:** concurrent transactions behave as if they were executed one at a time.
> * **Durability:** acknowledged commits survive a crash.

### The Log and Transaction Boundaries

The log also provides a foundation for recovery.
With **write-ahead logging (WAL)**, records describing changes reach durable storage before the changed database pages are written there.
The [database recovery notes from Carnegie Mellon](<https://15445.courses.cs.cmu.edu/fall2019/notes/21-recovery.pdf>) explain this ordering.
In a replicated service, consensus can establish the agreed log entries, which each replica then applies.

Recording and replaying individual operations does not yet specify which changes should become visible together.
We introduce transaction boundaries: **begin**, followed by operations, and finally either **commit** or **rollback**.
These boundaries need execution rules: work remains tentative until commit, and rollback abandons it.

### Construct a New State and Advance the Head

One simple implementation uses **[persistent data structures](<https://en.wikipedia.org/wiki/Persistent_data_structure>)**.

> Chris Okasaki explores these ideas in [Purely Functional Data Structures](<https://www.amazon.de/Purely-Functional-Data-Structures-Okasaki/dp/0521663504/>).

Each update creates a new immutable version while leaving the previous version intact.
The versions share unchanged parts, so updating a value does not require copying the entire structure.

> **Example: a persistent linked list.** Start with an immutable list `[B, C]`, reached through `old_head`.
> To prepend `A`, allocate one new node whose next pointer refers to the existing `B` node:
>
> ```text
> new_head -> [A]
>              |
>              v
> old_head -> [B] -> [C] -> null
> ```
>
> `new_head` now reaches `[A, B, C]`, while `old_head` still reaches `[B, C]`.
> Both versions use the same `B` and `C` nodes, which remain unchanged.

We can represent an application's state as an **immutable** graph of objects in memory.
An update creates a **new root** while reusing **unchanged immutable objects**.
A mutable reference, which we will call **head**, identifies the **root** of the current committed state.

> We used the same pattern in the [Arweave article](../publishing-arweave-ario-basics/#what-a-publishing-tool-could-automate): immutable revisions, with one mutable reference identifying the current revision.

* A transaction begins by reading `head` and retaining the current root, `S0`.
* The transaction's operations then build a new graph with a private root, `S1`, reusing unchanged immutable objects from `S0`.
* Meanwhile, concurrent readers holding `S0` continue to see the original state.
* The transaction then has two possible outcomes:
  * **Commit:** use an atomic **compare-and-swap** to change `head` from `S0` to `S1`.
    This succeeds only if `head` still points to the starting root, `S0`.
    If another transaction advances `head` first, the comparison fails.
    This attempt must then retry from the new committed state or abort.
  * **Rollback:** discard the private reference to `S1`, leaving `head` unchanged by this transaction.
    Garbage collection can reclaim tentative nodes that are no longer reachable.
    Objects still shared with other versions remain available.

A reader obtains a complete version by reading `head` once and following that graph.
Advancing `head` publishes the transaction's changes together, while readers retaining `S0` can finish using their earlier snapshot.

A [Clojure atom](<https://clojure.org/reference/atoms>) can serve as `head`, holding the root of the whole immutable application state.
Clojure's [refs and transactions](<https://clojure.org/reference/refs>) support coordinated changes when state is held across several references.

> I explored this pattern in my [2014 XAResource experiment](<https://github.com/cs224/jta-xaresource-compatibility-testcases/tree/main/core-quickstarts/optimistic-xa-resource-base>).
> Its [in-memory counter example](<https://github.com/cs224/jta-xaresource-compatibility-testcases/tree/main/core-quickstarts/counter/optimistic-in-memory-xa-resource-counter>) uses immutable transaction state and compare-and-swap to participate in a transaction protocol.

Java code can use immutable objects and **lenses** to construct new versions.

> For concrete examples, see these two blog posts from 2014:
>
> * [Immutable domain and lenses in Java 8](https://davids-code.blogspot.com/2014/02/immutable-domain-and-lenses-in-java-8.html)
> * [Immutable domain and lenses in Java 8 part 2 - experimentation](https://davids-code.blogspot.com/2014/02/immutable-domain-and-lenses-in-java-8_14.html)

A lens focuses on part of a larger value and provides a way to build an updated value around it.
Composing lenses lets us express updates to deeply nested fields.
Unchanged objects can be reused, and the resulting root is published through the same commit step.
[Benjamin Pierce's work on lenses](<https://www.cis.upenn.edu/~bcpierce/papers/index.html#Lenses>) provides background on these bidirectional transformations.

> **Persistence and durability.** Here, *persistent* means that earlier versions remain usable.
> The graphs and their head reference can live entirely in memory.
> Preserving committed changes across a crash requires durable logging and recovery as well.

To replicate this design, a commit request carries an identifier for its starting version, together with the proposed changes.
Each replica checks that version as part of applying the agreed log, so replicas processing the same history reach the same commit or abort decision.
On commit, each machine publishes its own corresponding in-memory root.
A successful transaction's changes and commit decision must be durably recorded before the service acknowledges it as durable.

## Transactions Across Two or More Systems

So far, one database has controlled the state, the commit decision, and recovery.
The wish to retain the operational simplicity and convenience of one database and its local transactions can shape the whole architecture.
It is worth spending some time understanding why we might want to keep more of an application inside it, and what opposing pressures force us to leave that nice and cosy environment.

### The Pull of a Single Database

The story usually goes as follows:

1. A single database gives application developers a comparatively simple transaction model.
   The database owns the relevant state, commit decision, logging, and recovery.
2. We want to keep that simplicity as the application grows.
   Consequently, more state, coordination, and workflow move into the database.
   Previously independent components become calculations, adapters, or reactions to database changes.
3. Performance requirements eventually challenge that arrangement.
   Moving work outside the database can improve latency, throughput, or independent scaling, but then we must confront coordination and failure cases that the database previously handled internally.

The database "eats" the application because developers want to remain inside its convenient execution model.
This behaves rather like the `*` in a greedy regular expression such as `.*`: the database keeps **"eating" more of the application**.
The desire to preserve its convenient transactional environment turns the database into the common mechanism for storing state, handing off work, and driving workflows.
As we will see later, two-phase commit introduces operational complications that further motivate this consolidation into one database.

### Composition Under Shared Rules

This behaviour also appears when we compose finer-grained abstractions under additional constraints.
Composition under these conditions seems to "infect" everything it touches.
Examples include composing:

* transactions in databases,
* monadic computations in functional programming languages such as Haskell, or
* asynchronous operations using async/await in languages such as JavaScript or Python.

We have to distinguish composing pure functions that calculate values from composing operations whose execution must follow shared rules.

With ordinary composition of pure functions, we connect an output to an input:

```txt
(g ∘ f)(x) = g(f(x))
```

The function `f` calculates a value, and `g` uses that value to calculate another.
For `g`, it does not matter how its input was obtained.
The value is enough; `g` does not have to participate in the execution of `f`.

In our other examples, connecting values is not enough.
We must also preserve rules about when the next step can run, what happens if a step cannot produce a result, or when changes become final:

* **Async/await:** the value may not be available yet.
  The next step must wait for it, and the combined operation must accommodate that waiting too.
  Putting an asynchronous operation inside another function does not make its result immediately available.

* **Monadic composition:** the computation carries additional meaning, such as possible failure or changing state.
  With `Maybe`, for example, a missing result means that the next dependent step cannot run.
  With `State`, the next step must receive the state produced by the previous one.
  Composition preserves these rules throughout the combined computation.

* **Transactions:** a change may still be tentative.
  If the next change must succeed or fail together with it, both must remain under the same transaction's control.
  Putting them in separate functions or components does not allow either to commit independently while preserving the combined guarantee.

The similarity is that the rules governing a step become obligations of the larger operation containing it.
That larger operation can itself become a step in another operation, so the obligations spread.

### Function Coloring

Bob Nystrom's [What Color is Your Function?](<https://journal.stuffwithstuff.com/2015/02/01/what-color-is-your-function/>) describes this effect in asynchronous programming.
In languages such as JavaScript and Python, asynchronous operations produce promises or awaitables.
A caller that needs the eventual result must accommodate asynchronous execution: await it, propagate the promise or awaitable, or use an explicit boundary that handles execution.
That requirement can propagate through the caller, its caller, and further up the program.
Nystrom calls this **function coloring**.
I like the term because it captures both intuitions: the greediness of a regular expression and the way a rule seems to "infect" everything it touches.

The differences lie in what must spread.
Asynchronous execution must accommodate waiting; monadic composition carries the chosen computational effects; transactional composition must preserve control over commit and rollback.
Ordinary pure calculations can still be used within all three.
It is the enclosing operation that must accommodate the additional rules.

For database transactions, this becomes an architectural pressure.
Keeping those rules easy to enforce encourages us to move more state and work into the same database.
The database consequently "eats" more of the application, and the growing concentration of work can eventually conflict with its performance requirements.

#### Continuations, the Bridge Between the Examples

A **continuation** represents the work that remains after a step produces its result.
In `g(f(x))`, the remaining work after `f(x)` is to apply `g` to its result and continue with the surrounding computation.
Ordinary pure functions have continuations too: the call stack usually represents them implicitly.
**Continuation-passing style (CPS)** makes them explicit by passing a function describing that remaining work.

The connection to monadic composition is visible in the type of `bind`:

```haskell
(>>=) :: m a -> (a -> m b) -> m b
```

The second argument, `a -> m b`, describes the remaining monadic computation once the first step produces an `a`.
The monad determines how the work proceeds: for example, skip the continuation on failure or run its computation with the updated state.
An asynchronous operation similarly arranges for the remaining work to resume when its result becomes available.

In my [control-structures examples](<https://github.com/cs224/dev-meetup-control-structures/blob/master/body.md#L1516-L1523>), I described the CPS transformation as "contagious": changing one call can force changes throughout its callers.
The fiber examples preserve sequential code while propagating the `SuspendExecution` marker through those callers.
The runtime manages the suspended computation, while the requirement to accommodate suspension remains.
Research on [monadic reflection](<https://pl.cs.uni-tuebingen.de/publications/brachthaeuser21representing.pdf>) develops this connection further, using delimited continuations-captured up to a chosen boundary-to express monadic effects in direct-style code.

**Continuations describe what remains; coloring expresses the rules under which that work may continue.**
For transactions, those rules also govern shared state and when changes become final.
Capturing or resuming a continuation does not, by itself, undo an external effect or preserve a promise to commit.
State protection, commit coordination, and recovery must still enforce the transaction's guarantees.

### Composing Transactional Operations

Haskell's **software transactional memory (STM)** connects monadic composition directly to transactions.
Its operations remain tentative while we compose them; the [`atomically` operation](<https://downloads.haskell.org/ghc/9.10.1/docs/libraries/base-4.20.0.0-1f57/GHC-Conc-Sync.html#v:atomically>) runs the combined action as one transaction:

```haskell
-- Compose the changes, then commit them together:
atomically (debit source amount >> credit destination amount)

-- Commit each change independently:
atomically (debit source amount) >> atomically (credit destination amount)
```

Here, `debit` and `credit` are STM actions, and `>>` sequences them.
In the first version, the debit and credit commit together.
In the second, the debit can remain committed if the credit fails.
The transaction boundary determines whether the composed operation retains the combined guarantee.

Philip Wadler's [Monads for Functional Programming](<https://homepages.inf.ed.ac.uk/wadler/papers/marktoberdorf/baastad.pdf>) explains monadic composition; [Composable Memory Transactions](<https://timharris.uk/papers/2005-ppopp-composable.pdf>) describes the STM design.

> STM provides atomicity for memory operations within one process, without crash durability.
> Ordinary I/O is excluded from its safe interface because retrying a transaction must not repeat irreversible external effects.
> Sequencing operations in an arbitrary monad does not, by itself, make them atomic.

### The Cost of Staying Inside One Database

Keeping work inside one database need not mean running the whole application as one giant transaction.
For example, saving an order and recording pending work can share one transaction, while later workflow steps use their own transactions.
The application still relies on the database to store state and coordinate progress.

Along the way, components can become **"glorified stored procedures"**.
They may run as ordinary processes or serverless functions such as AWS Lambda, yet mainly calculate from database state, react to changed records, or adapt results for other systems.
Their role is to extend an application whose state and progress are still controlled by the database.

There is a deliberately provocative way to express the appeal:

> In principle, **all computer science problems have been solved**: databases exist.
> We only have to ignore response times, throughput, resource limits, and the other non-functional requirements.

That convenience concentrates work: more processing and communication depend on database reads, writes, and commits.
As demand grows, those operations compete for the same capacity, and contention and waiting can make the system too slow.
The design can express the required behaviour while failing to deliver it at the required speed.
This is the opposing pressure: moving work out can improve performance, but also brings back coordination and recovery problems that the database had handled for us.

Pat Helland describes this progression in [Mind Your State for Your State of Mind](<https://db.cs.cmu.edu/events/pat-helland-salesforce/>): database transactions simplified application development, while scaling beyond one database brought difficult questions about semantics, performance, and failures back.
Leaving the database's convenient transactional color means deciding explicitly which guarantees the separate components can preserve and how they recover when something goes wrong.

#### A Foreign Exchange System Inside One Database

I once encountered a foreign exchange trading system built around a single database.
Every quote update passed through the database, and quotes were distributed to recipients as a side effect of observing changes to a table.
The database served as the store of current quotes and as the mechanism driving their distribution.
As the number of users grew, the system became so slow that it was unusable.

The attraction was clear: keep the work within a familiar model and let the database handle transactions and recovery.
In practice, the database became a bottleneck for both quote updates and their distribution.
A quote that arrives too late can be useless even when the state used to produce it is consistent.
This was a practical lesson in how **non-functional requirements** can make an otherwise appealing architecture unusable.

### A Database and a JMS Queue

With independently managed systems, each has its own state and commit decision.
Replicating each system's log gives us agreement within that system; it does not give us a transaction spanning both.

A traditional Java application might need to save an order in a database and send a message to a **Java Message Service (JMS)** queue so that another component can process it.
We want both operations to commit, or both to roll back.

Committing them separately leaves a failure window.
If the database commits first and the application crashes before sending the message, the order remains unprocessed.
Reversing the order can leave a message referring to an order that was never committed.

The [Jakarta EE 9.1 tutorial](<https://jakarta.ee/learn/docs/jakartaee-tutorial/9.1/messaging/jms-concepts/jms-concepts.html>) describes combining database and messaging operations in one distributed transaction.
This requires participating resources that support the coordination protocol, commonly exposed through **XA**.

> The transaction covers saving the order and enqueueing the message.
> The consumer's later processing has its own transaction boundary; see section 11.3.5 of the [Jakarta Messaging specification](<https://jakarta.ee/specifications/messaging/3.1/jakarta-messaging-spec-3.1>).

### Two-Phase Commit

The traditional way to give the database and queue one shared commit decision is **two-phase commit (2PC)**.
A **transaction manager**, acting as coordinator, asks the database and message broker to complete their parts of the transaction in two phases:

1. **Prepare.** Each participant checks whether it can commit, durably records enough information to honour its promise after a crash, and votes yes or no.
   A yes vote means that the participant is prepared to follow the coordinator's final decision.
2. **Commit or rollback.** If everyone votes yes, the coordinator durably records a commit decision and tells the participants to commit.
   If preparation fails before that decision, it can decide to roll back instead.

The [Jakarta Transactions 2.0 specification](<https://jakarta.ee/specifications/transactions/2.0/jakarta-transactions-spec-2.0.html>) describes how transaction managers coordinate XA resource managers.
Once a commit decision is durable, recovery must finish that decision, even if some participants have temporarily disappeared.

> 2PC coordinates the commit outcome.
> Isolation also depends on the participants' concurrency controls and how cross-system reads are performed.

#### Intent, Decision, and Completion

Conceptually, we distinguish **declaring what we intend to do** from **establishing that it has been done**.
The prepare phase records each participant's readiness to carry out the proposed transaction.
This is a binding promise: after voting yes, a participant must retain the recoverable state needed to honour the coordinator's final decision.
That decision may still be either commit or rollback.

The second phase fulfils the agreed decision: make the prepared changes final, or abandon them.
A durable commit decision can exist before every participant has completed its work or confirmed completion.
Recovery uses the recorded decision to finish what remains outstanding.
We therefore track both what must happen and what we know has happened.

#### Desired State and Observed State

I encountered a similar distinction in industrial control systems using **programmable logic controllers (PLCs)**.
We tracked the **desired state**, describing what the system should do, and the **observed state**, reported by read-back sensors.
Sending a command did not establish that the physical system had reached the requested state.

A discrepancy could be normal while the equipment responded.
If it persisted beyond the allowed time, an alarm called for a human to investigate and take over.
Comparing the two states and acting on the difference is a form of **reconciliation**: request a change, observe the result, and address any remaining gap.

The same distinction matters across software system boundaries.
A request or recorded intention tells us what should happen; a response or subsequent observation gives us evidence of what happened.
A timeout means that completion has not been established within the expected time.
The operation might already have taken effect, with its confirmation delayed or lost.
An unresolved discrepancy therefore needs recovery or investigation; the timeout alone does not tell us which outcome is safe to assume.

> We will encounter a related separation in [NEAR Intents](<https://near.org/blog/expanding-near-intents-passkeys-otc-trading-now-live>): users declare a desired outcome, and solvers work to fulfil it.
> We will examine its execution and settlement guarantees separately; the shared idea here is expressing an outcome before establishing its fulfilment.

#### Oracles as a Read-Back Path

The PLC's read-back path gives us a useful analogy for blockchain **[oracles](<https://ethereum.org/developers/docs/oracles/>)**.
An oracle supplies information about events or conditions outside the blockchain's own state, such as a market price or a report of a transfer on another chain.
Like sensor readings, these inputs let the system act on observations of something beyond its direct control.

We already encountered the term in our [Swarm article](../publishing-ethereum-swarm-basics/#batch-payment-per-duration).
Swarm's [storage-price oracle](<https://docs.ethswarm.org/docs/concepts/incentives/price-oracle/>) reads data recorded by the redistribution contract, derives a network-utilisation signal, and adjusts postage-stamp prices accordingly.
Here, the oracle contract combines reading protocol observations with a control action: changing the price in response to network conditions.

As with a PLC's sensors, we must ask where observations come from, how they are verified, and whether they are fresh enough.
Consensus can establish agreement on a submitted report without, by itself, establishing that the report correctly represents external reality.
We will return to these trust and verification questions when examining cross-chain swaps.

#### An Experiment with Two XA Resources

I explored coordination between XA resources in my [2014 JTA XAResource compatibility project](<https://github.com/cs224/jta-xaresource-compatibility-testcases>), mentioned earlier in connection with immutable state and compare-and-swap.
Its main purpose was to investigate whether custom resource implementations honoured the transaction protocol when the Narayana transaction manager coordinated them.

The [counter example](<https://github.com/cs224/jta-xaresource-compatibility-testcases/blob/main/core-quickstarts/counter/optimistic-in-memory-xa-resource-counter/src/test/java/xaresource/compatibility/quickstarts/counter/optimisticInMemoryJcaCounter/CounterResourceConnectionTestAdapter.java>) gives us a simple shared constraint.
Two counters start at `10,000` each.
A transaction subtracts `1,000` from one and adds `1,000` to the other, so their combined value must remain `20,000`.
Committing only one change would violate that invariant.

Each resource manages its own state, while Narayana enlists both in one JTA transaction and coordinates preparation and completion.
The [concurrency tests](<https://github.com/cs224/jta-xaresource-compatibility-testcases/blob/main/testcases/src/main/java/xaresource/compatibility/testcases/TwoXAResourcesWithNarayanaTransactionManagerMultiThreadedInvariantTest.java>) explore how transaction isolation and interleaved operations affect this shared invariant.
These examples run two in-memory resources in one JVM, making the coordination protocol easy to inspect.

The [companion quickstarts repository](<https://github.com/cs224/jta-xaresource-compatibility-quickstarts>) preserves the scaffold for additional examples; the implemented counter examples live alongside the compatibility tests.

#### Where Processing Can Block

**A promise to commit must be backed by preventing other transactions from invalidating it.**

Consider our earlier compare-and-swap example.
A transaction starts from `S0` and constructs a candidate `S1`.
If another transaction advances `head` first, our final compare-and-swap fails.
Within one system, we can abort that attempt or retry from the new state.

After voting yes during XA preparation, we no longer have that freedom.
The coordinator may already have decided to commit, and another participant may already have committed its part.
We cannot then report that our own commit has become impossible because another thread changed the shared state.

Preparation must therefore **validate and reserve the state** before making the promise.
In the single-head model, this means atomically checking the starting state and installing a prepared reservation that prevents competing updates.
**All other transactions that would advance that resource's shared `head` are prevented from committing until the prepared transaction commits or rolls back.**
They must wait, retry later, or abort.

The [prepare and completion code in my XAResource example](<https://github.com/cs224/jta-xaresource-compatibility-testcases/blob/main/core-quickstarts/optimistic-xa-resource-base/src/main/java/xaresource/compatibility/quickstarts/optimisticJcaXAResourceBase/recoverystates/AbstractOptimisticXAResourceBaseStateActive.java>) does precisely this.
Preparation installs a marker for the prepared transaction; competing updates cannot replace that reserved state.
Commit publishes the new value and clears the reservation, while rollback discards the candidate and clears the reservation.

> The pause concerns competing changes to the protected state.
> Threads can still compute privately or read existing immutable snapshots.
> Databases with finer-grained locking can reserve particular records and allow unrelated updates to continue; prepared transactions retain their locks until completion, as the [PostgreSQL documentation](<https://www.postgresql.org/docs/15/sql-prepare-transaction.html>) explains.

This reservation period exists even when nothing fails.
Communication delays and durable writes prolong the time during which conflicting transactions cannot complete.
With one shared head for the whole application state, the reservation prevents every other transaction from committing an update through that head.

**The coordinator does not have to crash for processing to get stuck.**
A database may hang during preparation, a broker may stop responding to a completion request, or a network failure may prevent a response from arriving.
A resource may also carry out an operation and lose its acknowledgement, leaving the caller uncertain about completion.
The coordinator can remain healthy throughout.

Sometimes the decision is known, but a participant cannot complete it.
Sometimes a prepared participant cannot establish the decision and must keep its reservations because another participant may already have committed.
Simply rolling back after a timeout could then contradict a commit elsewhere.
Jim Gray and Leslie Lamport explain this uncertainty and the blocking problem in [Consensus on Transaction Commit](<https://lamport.azurewebsites.net/video/consensus-on-transaction-commit.pdf>).

> The [recovery experiment in my 2014 project](<https://github.com/cs224/jta-xaresource-compatibility-testcases/blob/main/testcases/src/main/java/xaresource/compatibility/testcases/TwoXAResourcesWithNarayanaTransactionManagerSingleThreadedRecoveryTest.java>) injects a failure at a resource's completion path.
> A wrapper throws exceptions instead of forwarding commit and rollback calls, and the test then invokes Narayana's recovery mechanism.
> Its comments document unresolved recovery behaviour.

The protocol phase and application dependencies determine how far the blockage spreads.
Before a commit decision, the coordinator may abort; after a durable commit decision, healthy participants can complete while an unavailable participant awaits recovery.
But outstanding reservations and blocked calls can hold up dependent transactions and exhaust connection or worker pools.
**If critical shared resources remain blocked, the application can effectively come to a halt.**

This is the operational complication that makes staying inside one database so attractive: the period during which local work remains blocked now depends on progress and recovery in other systems.

> A single database can still stall, deadlock, or fail.
> Its local transaction manager controls the commit decision and recovery; ordinary local transactions avoid waiting for an external coordinator to resolve independently managed prepared resources.

Gray and Lamport also describe **Paxos Commit**, which uses consensus to tolerate coordinator failures.
Progress still depends on its quorum and communication assumptions, and a transaction still needs every required participant's agreement to commit.
Replicating the coordination mechanism cannot make an unavailable resource carry out its part of the transaction.

#### The Nightmare Scenario

Now imagine that automatic recovery is making no progress.
Important records or messages remain reserved, dependent requests pile up, and the application is effectively stopped.
An operator has to restore service without breaking the promises already made.

The operator needs answers to questions such as:

* Which business operation does this transaction represent?
* What did each resource prepare, and what is it still reserving?
* Was a commit or rollback decision durably recorded?
* Which participants carried out that decision, and which merely failed to acknowledge it?
* What remains outstanding, and which action will complete the transaction consistently?

The earlier PLC example relied on being able to compare desired state with observed state.
Here, that comparison requires evidence from several independently managed systems.
The transaction manager's log, database diagnostics, broker transaction store, and application logs may each expose only part of the story, using identifiers that must first be correlated.
They may offer no clear view of the intended business operation and its actual progress.

A database gives us SQL as a familiar way to inspect business records, alongside its transaction diagnostics.
Queue contents are harder to interpret in this context.
[Jakarta Messaging](<https://jakarta.ee/specifications/messaging/3.1/jakarta-messaging-spec-3.1.html>) provides message browsing, while leaving queue administration to provider-specific tools.
Browsing visible messages does not establish which sends or acknowledgements are still tentative, or what the global transaction decided.
An empty queue alone cannot tell us whether a message was never committed or was already consumed.

Broker-specific recovery tools can expose more information without presenting the whole picture.
For example, the [Artemis 2.25 management documentation](<https://activemq.apache.org/components/artemis/documentation/2.25.0/management.html>) describes prepared transactions represented by opaque Base64 identifiers, alongside operations to force their commit or rollback.
Having those operations available does not tell the operator which outcome is consistent with what the other participants have done.

A wrong intervention can turn an outage into inconsistent data.
If the database has committed an order, forcing the broker's prepared send to roll back can leave that order without its processing message.
Without an idempotent receiver, sending another message "just in case" can instead duplicate work if the original was already delivered.
Restarting a component does not erase its durable promises or establish what happened elsewhere.

**The system is stopped, the evidence is scattered, and the people expected to recover it cannot readily determine which action preserves consistency.**
Reconstructing that picture under outage pressure can be a nightmare.
Choosing 2PC means accepting responsibility for operating and recovering the combined protocol, including the participant state that ordinary application interfaces may barely expose.

### When the Application Allows Simpler Coordination

Before extending the transactional boundary, we should ask which changes really need one shared commit decision.
Some applications can preserve their business rules while allowing delayed visibility or coordinating less often.
That gives us alternatives to concentrating everything in one database or coordinating every operation through 2PC.

#### CALM: When Coordination Is Unnecessary

The **CALM theorem**, short for **Consistency As Logical Monotonicity**, gives us a general criterion for when a distributed computation can produce consistent results without coordination.
Within its formal model, this is possible exactly when the computation is **monotonic**: adding input facts can add conclusions, but cannot invalidate conclusions already reached.
Hellerstein and Peter Alvaro explain the result in [Keeping CALM: When Distributed Consistency Is Easy](<https://arxiv.org/abs/1901.01930>).

The intuition is simple:

> If learning more cannot invalidate what we have already concluded, we can make progress without first checking with everyone else.

For example, we can report that an event has been observed as soon as its evidence arrives.
Additional observations do not invalidate that conclusion.
To conclude that **nobody** has observed the event, however, we must know that the relevant information is complete.
A delayed message could otherwise overturn our conclusion.

Our earlier log model establishes one agreed order because changing the order of operations can change their results.
Monotonic computations let participants derive valid partial results independently and accumulate further conclusions as facts arrive.
This can remove the need for consensus over a single execution order for those computations.
Communication to propagate facts remains necessary, and participants may temporarily know different subsets.
The consistency guarantee concerns the eventual result, rather than an immediately identical view everywhere.

Originally proposed by Hellerstein as the **CALM conjecture**, its central monotonicity claim was formalized and proved by Tom Ameloot, Frank Neven, and Jan Van den Bussche, with a conference paper in 2011 and an [expanded journal version in 2013](<https://doi.org/10.1145/2450142.2450151>).

For example, the **CRDTs** mentioned earlier can let replicas accept updates independently and merge them later.
Adding elements to a grow-only set works even when replicas initially see different subsets, provided updates eventually propagate.
We relax the requirement for an immediately shared view while retaining convergence; the [CRDT study](<https://perso.lip6.fr/Marc.Shapiro/papers/2011/Comprehensive-CRDTs-RR7506-2011-01.pdf>) explains the relevant conditions.

Convergence alone does not enforce every business constraint.
If a spending counter stands at `90` and the limit is `100`, two systems might each independently approve spending `10`.
Their updates can merge perfectly and still produce the unacceptable total `110`.

#### Escrow: Reserve Spending Rights

For a spending limit, we can sometimes reserve **rights** in advance.
Suppose the total budget is `1,000` units:

| System | Reserved spending rights |
| --- | --- |
| A | 600 units |
| B | 400 units |

<br>

Each system atomically checks and consumes its own rights when approving spending.
As long as rights cannot be allocated or spent twice, the combined spending stays within `1,000`.
Each purchase can proceed locally within that allowance.

If B becomes unreachable, A can continue using its remaining rights.
A may nevertheless have to stop when its allowance runs out, even if B still has unused capacity.
Allocating, transferring, and recovering rights requires safe accounting, but coordination is needed less often than for every individual purchase.

We preserve the business rule: the global spending limit remains strict.
What we relax is the need to consult an up-to-date global balance for every decision, because each system has already been assigned rights it can spend locally.
Balegas and colleagues describe this combination of escrow and CRDTs in their work on [bounded counters and numeric invariants](<https://arxiv.org/abs/1503.09052>).

> **Escrow can also reduce the impact of a blocked transaction.**
> In [The Escrow Transactional Method](<https://cs.umb.edu/~poneil/EscrowTM.pdf>), Patrick O'Neil explains how reserving a quantity can leave the rest available for other work.
> His distributed transaction example still uses 2PC, but an uncertain transaction ties up its reservation instead of blocking access to the entire balance.

#### Idempotency: Retry Without Repeating the Effect

Another useful property is **idempotency**: processing the same logical operation repeatedly has the same business effect as processing it once.
This can make recovery much easier when a message may have been processed but its acknowledgement was lost.

If the receiver provides this guarantee, we can resend the message **"just in case"**.
If the operation has not completed, the receiver carries it out; if it has already completed, the receiver recognises the retry and avoids repeating its effect.
We no longer have to establish whether the first attempt succeeded before trying again.
Amazon discusses this approach in [Making retries safe with idempotent APIs](<https://aws.amazon.com/builders-library/making-retries-safe-with-idempotent-APIs/>).

An operation may be naturally idempotent, such as adding an identifier to a set.
For other operations, an [idempotent consumer](<https://microservices.io/patterns/communication-style/idempotent-consumer.html>) can record a stable operation ID alongside its business changes in **one local database transaction**.
The record and the changes must commit together, so a crash cannot leave one without the other.
All retries must reuse that operation ID, and the receiver must retain the record for as long as duplicate requests can arrive.

This helps us complete an operation that is still intended, despite uncertainty about earlier delivery.
It does not make changes across several systems atomic or resolve the commit decision of an outstanding XA transaction.

#### Relax the Timing: A Transactional Outbox

Return to the database and JMS queue.
If a committed order may wait before its message reaches the queue, the [transactional outbox pattern](<https://microservices.io/patterns/data/transactional-outbox.html>) offers another option.

We save the order and an outgoing-message record in **one database transaction**.
This is the pending-work table mentioned earlier, now recording the intent to send a message to a separate broker.
A separate relay reads committed outbox entries and sends them to the broker, retrying when necessary.
The database can continue accepting orders while the broker is unavailable, within its storage and operational limits.

This allows a delay between the database commit and delivery to the queue.
Retries can also produce duplicate messages, so the consumer must provide the idempotency described above.
The atomic guarantee covers the order and the intent to send its message; delivery across the system boundary is eventual.
We keep a local transaction while explicitly relaxing the timing of the cross-system workflow.

## Mapping the Model to Blockchains

We can now map the same ideas onto a blockchain.
**The chain plays the role of the replicated log, and the blockchain's consensus protocol supplies order and agreement.**
The terminology changes, but the basic construction is familiar:

| Earlier model | Blockchain equivalent |
| --- | --- |
| Ordered log of operations | Ordered transactions grouped into a chain of blocks |
| Replicas applying the log | Nodes validating and processing the chain |
| State-transition rules | Protocol rules for updating balances, contract storage, and other chain state |
| Consensus over log entries | Agreement on the accepted history of blocks |
| One system's transaction boundary | State controlled by that chain's execution rules |

<br>

### The Chain as the Log

A block groups transactions, and a cryptographic hash links it to its predecessor.
The sequence of blocks, together with the transaction order within each block, gives us an ordered history.
[Bitcoin's white paper](<https://bitcoin.org/bitcoin.pdf>) describes this construction as a way to establish which spend happened first and prevent the same coins from being spent twice.

We then apply that history to a starting state using the agreed rules.
This is the same **reduce/fold** pattern we started with.
Nodes that start from the same state and process the same history under the same deterministic rules arrive at the same resulting state.
They can be at different points in processing that history, just as our earlier replicas could.

The hash links make a particular history verifiable; they do not, by themselves, make everyone agree to use it.
That is the job of consensus.

### "Proof of ..." and Consensus

A blockchain's consensus protocol fills the role that Paxos or Raft filled in our earlier model, but it can operate under different assumptions about participation and failures.
A public blockchain must also account for participants deliberately sending conflicting information and prevent someone from gaining control simply by creating many identities.

**Proof of work (PoW)** and **proof of stake (PoS)** are central parts of common solutions.
They give computational work or staked capital a role in determining who can produce blocks and how much influence participants have.
The complete protocol also needs rules for accepting valid blocks and choosing between competing histories.
Ethereum's [consensus documentation](<https://ethereum.org/en/developers/docs/consensus-mechanisms/>) makes this distinction explicitly: PoW or PoS alone is not the whole consensus protocol.

We must also distinguish **a transaction appearing in a block** from **that block being settled enough to rely on**.
In Bitcoin, additional blocks make replacing an earlier part of the chain increasingly unlikely under the protocol's security assumptions; this is commonly called **probabilistic finality**.
Ethereum's proof-of-stake protocol also has explicitly [finalized checkpoints](<https://ethereum.org/en/developers/docs/consensus-mechanisms/pos/#finality>), protected by its voting rules and economic penalties.
Different blockchains therefore give us different finality conditions.

### The Boundary Remains One Chain

Within a chain that supports atomic smart-contract execution, a transaction can combine several operations so that their business-state changes succeed or revert together.
For an on-chain swap, this can keep the exchange of both assets under one transaction's control.
The chain's execution rules govern both sides.

With two independent chains, each has its own log, state, consensus protocol, and finality conditions.
A transaction on chain A cannot simply include chain B's state in its own commit or rollback.
Even perfect agreement within each chain would not give us one atomic transaction across both.

We are back at the cross-system problem: **how do we ensure that the two sides of an exchange fulfil their obligations when neither chain controls the whole operation?**
Observing a transaction on the other chain introduces another question: what evidence tells us that it happened, and when is its history settled enough to act on?
These are the coordination and read-back questions that cross-chain swap facilities must address.

## Swaps Within One Blockchain

Before crossing that boundary, we can now explain why the [SOL → ARIO swap in our Arweave experiment](<../publishing-arweave-ario-basics/#acquire-the-required-ario>) felt so straightforward.
I connected [Phantom](<https://phantom.com/>) to [Jupiter](<https://jup.ag/>), inspected the quote, signed, and received ARIO in the same wallet.
Both assets already belonged to **Solana**: SOL is its native currency, and ARIO is a token issued on that chain.
This exchange took place entirely within one blockchain.

That kept us inside the convenient transactional environment we have been discussing.
**One chain controlled both sides of the exchange and could apply them together.**

### [Jupiter](<https://jup.ag/>) Finds a Route; Solana Executes It

[Raydium](<https://docs.raydium.io/protocol-overview/architecture>) provides Solana programs and liquidity pools against which tokens can be traded.
Other participants supply the pool's assets, and the program's rules determine how a trade changes its balances.
[Jupiter](<https://developers.jup.ag/docs/swap>) finds a route through available liquidity and prepares the transaction for the wallet to sign.
A route can use [Raydium](<https://raydium.io/>) pools, other trading venues, or market-maker quotes.

A route may involve several pools and intermediate tokens.
That can still be **one transaction**: all the participating programs and balances are governed by Solana's execution rules.
The programs can have different authors and purposes while sharing the same transaction boundary.

When the swap instructions execute in one Solana transaction, **they all succeed or their state changes are rolled back**.
If the route cannot deliver the required minimum ARIO, it cannot complete just the part that takes my SOL.
Solana's [transaction documentation](<https://solana.com/docs/core/transactions>) describes this atomic execution and also makes clear that a failed transaction can still incur a network fee.

We still depend on the chain's consensus and finality, but we have only one chain's outcome to establish.
There is no second blockchain whose separate commit decision must be reconciled with the first.

### The Same Property in Other Facilities

Our earlier articles contain several more examples of this same transaction boundary.
Some were part of the walkthroughs; others were facilities we discussed or quotes we compared:

| Facility | Exchange within one chain | Where we encountered it |
| --- | --- | --- |
| **[CoW Swap](<https://swap.cow.fi/>)** | ETH → USDS on Ethereum; xDAI → xBZZ on Gnosis | The two local trading steps in our [Swarm funding route](<../publishing-ethereum-swarm-basics/#acquire-xdai-and-xbzz-with-cow-swap>) |
| **[CoW Swap](<https://swap.cow.fi/>)** | ETH → FLUX-ETH on Ethereum | A [quote compared in the Flux experiment](<../publishing-flux-basics/#compare-the-direct-swap-with-cow>); I did not execute this alternative |
| **[Sushi](<https://www.sushi.com/>)** | USDFC → native FIL on Filecoin | The [swap used to obtain enough FIL](<../publishing-flux-basics/#get-enough-fil-to-complete-setup>) for the Filecoin storage experiment |
| **[Uniswap](<https://app.uniswap.org/>)** | Trading into ERC-20 NYM on Ethereum | Discussed in the Arweave article's [same-chain examples](<../publishing-arweave-ario-basics/#jupiter-and-raydium:-an-atomic-swap-on-one-chain>) |
| **[Osmosis](<https://app.osmosis.zone/>)** | Trading into an IBC representation of NYM on [Osmosis](<https://app.osmosis.zone/>) | Discussed in those [NYM acquisition examples](<../publishing-arweave-ario-basics/#jupiter-and-raydium:-an-atomic-swap-on-one-chain>); the local trade leaves the balance on [Osmosis](<https://app.osmosis.zone/>) |
| **[Zano Trade](<https://trade.zano.org/>) / [Ionic swaps](<https://docs.zano.org/docs/learn/how-zano-works/ionic-swaps/>)** | Exchanging ZANO and confidential assets on Zano | Mentioned in our [atomic-swap discussion](<../publishing-arweave-ario-basics/#atomic-swaps-can-also-cross-chains>); both sides of this particular mechanism settle on Zano |

<br>

These facilities organise trading differently.
[CoW](<https://swap.cow.fi/>) uses signed orders and competing solvers; its [settlement contract](<https://docs.cow.fi/cow-protocol/reference/contracts/core/settlement>) checks the orders and executes the exchange under the chain's transaction rules.
Zano's [Ionic swaps](<https://docs.zano.org/docs/learn/how-zano-works/ionic-swaps/>) let two parties jointly construct a single transaction exchanging their assets.
The common property is **atomic settlement within one chain**, whichever mechanism finds the counterparty or constructs the trade.

### Preparation and Settlement Can Be Separate Steps

The surrounding workflow can nevertheless involve more than one transaction.
In the [Sushi](<https://www.sushi.com/>) experiment, I first approved spending **0.1 USDFC**, then submitted the actual swap.
The approval recorded permission; it left the tokens in my wallet.
The later swap transaction spent the USDFC and delivered FIL together.
Stopping after the approval left the exchange unperformed, with the spending permission still in place.

[CoW](<https://swap.cow.fi/>) also separates arranging an order from settling it.
Its [native-token flow](<https://docs.cow.fi/cow-protocol/tutorials/cow-swap/native>) can first wrap and commit the input funds to an order, with settlement happening later and a refund path if the order remains unfilled.
The guarantee of atomic exchange applies to settlement; it does not mean that order placement and every preparatory step occur in that same transaction.
These stages still remain under one chain's rules.

The same boundary also limits what the successful swap gives us.
Buying NYM on Ethereum or [Osmosis](<https://app.osmosis.zone/>) does not yet put native NYM on Nyx; buying FLUX-ETH does not put native FLUX in our Flux wallet.
A token representation's backing and redemption remain separate questions.
Likewise, [CoW](<https://swap.cow.fi/>)'s Ethereum → Gnosis transfer was the cross-chain step between our two local Swarm trades.

**The property belongs to the particular exchange and its execution boundary, not to the name of the interface.**
Once the desired result requires another blockchain to act, we leave the simple case that made our [Jupiter](<https://jup.ag/>) experience so attractive.

## Cross-Chain Atomic Swaps Through Conditional Escrow

Some exchanges can nevertheless link transactions on two chains without a separate transaction manager deciding whether both should commit.
The [Zano-BTC swap example](<https://github.com/hyle-team/atomic_swap_example>) illustrates how to exchange BTC on Bitcoin for ZANO on Zano using **hash time-locked contracts**, or **HTLCs**.
The published implementation is a testnet proof of concept; we will use it to understand the mechanism.

The connection to our earlier discussion is **conditional escrow**.
We reserve particular assets and specify in advance who may claim them, what evidence they must provide, and how the original owner can recover them if the exchange does not proceed.

### Record an Enforceable Conditional Promise

An HTLC combines two conditions:

* A **hash lock** lets the designated recipient claim the funds by providing a secret whose hash matches an agreed value, together with the required signature.
* A **time lock** establishes when the original owner's refund path becomes available.

Both chains must support compatible conditions, including the same hash function.
The assets are committed to these spending rules through ordinary local transactions, one on each chain.
Each chain then enforces the rules governing its own funds.

This makes the recorded intent concrete: **these funds are already reserved, and the conditions for releasing them are already fixed**.
A later claim supplies the evidence required by that promise.
Neither chain needs to ask an external transaction manager which outcome it should honour.

### Linking Two Escrows with One Secret

Suppose Alice has BTC and wants ZANO, while Bob wants the opposite exchange.
A simplified successful sequence looks like this:

1. **Alice chooses a secret.** She shares its hash with Bob while keeping the secret itself private.
2. **Alice locks her BTC.** Bob can claim it with the secret and his signature. Alice's refund path becomes available after a relatively long timeout.
3. **Bob checks the Bitcoin transaction and locks his ZANO.** He verifies the amount, spending conditions, and sufficient confirmation of Alice's funding transaction. His Zano escrow uses the same hash, names Alice as recipient, and has a shorter claim period.
4. **Alice checks Bob's escrow and claims the ZANO.** Her claim reveals the secret. She does this only after verifying the promised payment and allowing enough time for the remaining steps.
5. **Bob observes the revealed secret and claims the BTC.** The longer Bitcoin timeout gives him a margin to get this transaction confirmed before Alice can recover the BTC.

Revealing the secret to obtain one payment also gives the other participant what they need to claim the corresponding payment.
The [HTLC walkthrough used by the example](<https://bcoin.io/guides/swaps.html>) explains why the timeouts must be staggered.

> The secret is an unlocking condition, rather than proof to Bitcoin that a Zano payment occurred.
> The wallets perform the read-back: they inspect the other chain's escrow and observe the secret when it is revealed.
> Each chain only verifies its own spending conditions.

### Recovery Is Part of the Original Agreement

If Bob never supplies the promised escrow, Alice can recover her BTC through its refund path after the timeout.
If both escrows exist but Alice never reveals the secret, the timeout paths let the owners recover their funds.
The [Zano implementation described in 2021](<https://blog.zano.org/atomic-swaps-part-2/>) has a useful detail: an unredeemed HTLC becomes spendable by the original owner after expiry without a separate refund transaction.
Bitcoin's refund path requires a transaction spending the locked output back to its owner.

This differs from the unresolved promise in 2PC.
A prepared XA resource cannot safely infer a rollback just because a timeout elapsed: another participant might already have committed.
Here, the recovery conditions were part of the agreement before either side locked its funds.
The staggered timeouts are chosen to let a participant respond to the other side's claim before its own payment can be refunded.

The reservation is also limited to the assets placed in escrow.
Other transactions on both chains can continue; the exchange does not reserve a whole shared application state as our single-root XA example did.

There are still timing and failure assumptions.
The participants, or software acting for them, must monitor the chains and submit claims in time, with suitable margins for confirmation delays and reorganisations.
A halted or censoring chain can prevent timely execution, and a refund becomes usable only as its chain progresses.
Maurice Herlihy's [Atomic Cross-Chain Swaps](<https://arxiv.org/abs/1801.09515>) formalizes the safety and progress requirements of such protocols.

**All-or-nothing here is a guarantee about the exchange's eventual outcome under those assumptions.**
There is no simultaneous commit across both logs: one claim can already be confirmed while the other participant still has to exercise its corresponding claim.
An unsuccessful exchange can also incur fees and tie up funds until recovery.

### How This Relates to CALM

There is a useful monotonic element: **learning the secret adds knowledge that cannot subsequently be taken away**.
Once Bob knows a valid secret, he can check its hash locally and use it without asking a coordinator for permission.
The knowledge persists; the right to claim remains subject to the escrow's spending and timing rules.

The absence of a transaction manager, however, does not by itself establish coordination-freedom in CALM's formal sense.
The complete protocol still depends on ordered spending decisions within each chain, confirmation of the escrows, and correctly timed claims and refunds.

The practical connection is that **the application's restricted requirements let us replace general transaction coordination with a specialised protocol**.
We are exchanging specified, reserved assets under verifiable conditions, with recovery paths agreed in advance.
Conditional escrow and the shared secret make this possible without extending a transaction manager's authority across both chains.

### Concrete Implementations and Compatible Pairs

Several facilities we encountered in the earlier articles implement this conditional-exchange model.
They use two related mechanisms, whose requirements determine which pairs they can support.

#### Literal HTLC Swaps

* **[Bison Wallet / DCRDEX](<https://dex.decred.org/>)** uses the shared-secret and staggered-timeout construction described above.
  Its [atomic-settlement specification](<https://github.com/decred/dcrdex/blob/master/spec/atomic.mediawiki>) walks through an exchange between BTC and **[Decred (DCR)](<https://docs.decred.org/>)**, the native coin of the Decred blockchain.
  The server matches orders and relays messages, while the traders' wallets construct and redeem the contracts on the two chains.
* **[Komodo Wallet technology, now offered through Gleec Exchange Wallet](<https://gleec.com/komodo/wallet/>)**, supports hash-and-time-locked exchanges across compatible chains, including Bitcoin and Ethereum.
  Bitcoin's script and an Ethereum smart contract can enforce corresponding conditions even though the chains have different execution models.
* **[BasicSwap](<https://basicswapdex.com/>)** supports secret-hash HTLC swaps alongside other constructions.
  Its [protocol overview](<https://basicswapdex.com/docs/about/under-the-hood>) explains that it now retains the HTLC approach for cases such as Dash and PIVX, while favouring adaptor signatures where supported.

#### Related Adaptor-Signature Swaps

An **adaptor signature** links the payments through specially constructed signatures.
Completing and publishing one signature lets the other participant recover secret information needed to claim the corresponding payment.
This performs a role similar to revealing the HTLC's preimage, without requiring the same explicit hash-lock script on both chains.

[BasicSwap](<https://basicswapdex.com/>) uses this approach for its documented [BTC-XMR and LTC-XMR swaps](<https://basicswapdex.com/faq.html>).
Monero does not provide Bitcoin-style scripting, so we cannot simply put our earlier HTLC on each chain unchanged.
The adaptor-signature protocol supplies another way to link the claims, with its own cryptographic requirements and recovery procedure.

This is an extension of the conditional-escrow idea, rather than a universal recipe for exchanging any two assets.

#### Which Pairs Can Actually Be Traded?

There are three separate questions:

1. **Can the chains enforce the required conditions?** A literal HTLC swap needs compatible hash checks, authorised claims, and usable timeout/refund paths.
   Adaptor-signature constructions need compatible cryptographic operations and a protocol designed for the participating chains.
2. **Has the software implemented that particular asset combination?** Supporting a blockchain or displaying a token balance does not automatically provide the required swap transactions, address handling, and recovery logic.
3. **Is there a market and a willing counterparty?** The relevant market must be enabled, and an offer must exist for the desired amount and price.
   Protocol support alone does not supply liquidity.

> In principle, **two EVM-compatible chains** generally provide the functionality needed for the same [HTLC mechanism](<https://comit.network/docs/0.13.0/core-concepts/atomic-swap-htlc/>).
> They can often reuse essentially the same contract logic.

The following examples were checked against the linked documentation:

| Pair | Implementation | Construction and scope |
| --- | --- | --- |
| **BTC ↔ [DCR](<https://docs.decred.org/>)** | [Bison Wallet / DCRDEX](<https://dex.decred.org/>) | Literal HTLCs; the [worked example in its settlement specification](<https://github.com/decred/dcrdex/blob/master/spec/atomic.mediawiki>) |
| **BTC ↔ ETH** | [Gleec Exchange Wallet / Komodo Wallet technology](<https://gleec.com/komodo/wallet/>) | Corresponding hash-and-time conditions enforced by Bitcoin scripts and Ethereum contracts |
| **BTC ↔ ZEC** | [Bison Wallet / DCRDEX](<https://dex.decred.org/>) | HTLC settlement; the [audited Zcash integration](<https://leastauthority.com/zcg-dcrdex-zcash-integration-final-audit-report/>) uses transparent addresses for the swaps |
| **BTC ↔ XMR; LTC ↔ XMR** | [BasicSwap](<https://basicswapdex.com/faq.html>) | Adaptor-signature swaps, including support for Monero's different transaction model |
| **BTC ↔ ZANO** | [Zano-BTC example implementation](<https://github.com/hyle-team/atomic_swap_example>) | HTLCs demonstrated on test networks; this example does not establish an available production market |

<br>

The Zcash example also shows why **supporting a coin does not imply supporting every form of that coin's transactions**.
The audited implementation's transparent-address swaps do not provide the privacy of a shielded Zcash transaction.
Likewise, acquiring a wrapped representation on another chain would be a different exchange from trading the native asset through these protocols.

These examples establish concrete implementations and supported constructions.
A trade we can execute now additionally requires the relevant software configuration, market, and liquidity.

#### A Cryptocurrency Noticeboard and a Chat Between Strangers

Imagine a [Craigslist](<https://www.craigslist.org/>) for cryptocurrencies: users publish offers, find a counterparty, and agree on an exchange through ordinary chat messages.
Two people might know only each other's public keys and receiving addresses, without knowing or being able to establish each other's real identity.
**The noticeboard helps them agree; the blockchains enforce the exchange.**

Their wallet software must turn that conversation into precise terms: the two networks, token identities, amounts, recipients, secret hash, and timeouts.
Each participant checks that the on-chain escrows actually match those terms before proceeding.
The wallets then monitor the claims and carry out the settlement or recovery steps described above.
The messaging service holds no funds and makes no commit decision.
Its role is to carry offers and messages between the participants.

A useful route for our publishing experiment would be:

```text
ETH → USDS             USDS ⇄ xDAI                 xDAI → xBZZ
on Ethereum            Ethereum ↔ Gnosis           on Gnosis
local atomic swap      bilateral HTLC swap         local atomic swap
```

For the middle step, our counterparty already owns xDAI on Gnosis and wants USDS on Ethereum.
We exchange ownership of existing balances: the USDS stays on Ethereum, and the xDAI stays on Gnosis.
The shared-secret and timeout mechanism links the two conditional payments without giving a swap operator custody of either side.

Both USDS and xDAI target the US dollar.
Putting the slower cross-chain step between these two assets reduces exposure to volatile exchange rates during the wait.
We can price and execute the ETH → USDS trade before it and the xDAI → xBZZ trade afterwards, without requiring one ETH-to-xBZZ quote to remain valid throughout the whole journey.
Fees, spreads, and differences between the dollar pegs still matter, and the final xBZZ purchase uses the price available when we make it.

[BasicSwap](<https://basicswapdex.com/>) demonstrates this separation between communication and settlement.
Its [architecture documentation](<https://basicswapdex.com/docs/about/under-the-hood>) describes a distributed order book and peer-to-peer messages carrying offers and swap data, with the swap software running for each participant.
The documented messaging options already include [Nostr](<../publishing-nostr-basics/>).
The participants' wallets execute the exchange on the relevant blockchains; a separate trusted exchange operator is unnecessary.
The USDS/xDAI route above illustrates the design; that particular pair still needs suitable contracts, wallet integrations, and a willing counterparty.

**Each exchange has its own atomicity boundary.**
The three-step journey is a sequence of exchanges, rather than one transaction covering everything.
If the middle step does not complete, we retain or recover USDS.

## [IBC](<https://ibcprotocol.dev/docs>): Verifying Messages Between Blockchains

Our HTLC example linked two payments through a shared secret.
The wallets observed the two chains, while each chain enforced its own spending conditions.
[Inter-Blockchain Communication (IBC)](<https://ibcprotocol.dev/docs/ibc/01-introduction/01-what-is-ibc>) provides a more general mechanism: chains exchange packets whose origin and contents can be verified by the receiving chain.
Applications can use those packets to transfer assets or coordinate other operations.

### The Toolkit, the Consensus Engine, and the Protocol

The Cosmos ecosystem brings together several pieces that fit our earlier model:

| Component | Role |
| --- | --- |
| **[Cosmos SDK](<https://github.com/cosmos/cosmos-sdk>)** | A modular framework for building a blockchain's application state machine, including accounts, balances, and custom transaction rules |
| **[CometBFT](<https://cometbft.com/>)** | A commonly used consensus engine that supplies agreement on blocks and replicated execution of the application state machine |
| **[IBC](<https://ibcprotocol.dev/docs>)** | A protocol for authenticated communication between independent chains, with applications defining what the messages mean |

<br>

The [Cosmos SDK](<https://github.com/cosmos/cosmos-sdk>) helps developers build their own chain and integrate modules implementing the cross-chain protocol.
Each chain still has its own state, log, and consensus.
Using the same toolkit does not put all those chains under one transaction manager.

> [IBC](<https://ibcprotocol.dev/docs/ibc/01-introduction/01-what-is-ibc>) also has implementations outside the Cosmos ecosystem, including EVM environments.
> We will describe its classic **consensus light-client model** here; other verification mechanisms have different trust assumptions.

### From Recorded Intent to Verified Receipt

In this model, chain B maintains an on-chain **light client** of chain A.
The light client checks the consensus evidence needed to accept A's block headers.
B can then verify a cryptographic proof that particular data was committed in A's state, without replaying A's entire application.
The [light-client and proof model](<https://github.com/informalsystems/hermes/blob/master/docs/spec/relayer/Relayer.md>) explains this distinction.

A simplified exchange of messages looks like this:

1. **Record the outgoing packet.** A local transaction on A records a commitment to the packet as part of A's state.
2. **Carry the packet and evidence.** A **relayer** obtains the packet and proof, supplies any required client updates, and submits them to B.
3. **Verify and process locally.** B checks the evidence against its light client of A and applies the receiving application's rules in a transaction on B.
4. **Report the result.** An acknowledgement recorded on B can be carried back to A with proof of that acknowledgement.

The relayer transports evidence; the receiving chain verifies it.
A fabricated claim from a relayer cannot pass correct verification, while delivery still requires someone to relay the messages and both chains to make the necessary progress.
Packet receipts also let the protocol reject duplicate processing, connecting this to our earlier discussion of idempotency.

This supplies a [read-back path](#oracles-as-a-read-back-path) with verifiable evidence about the other system's recorded state.
The evidence establishes what that chain committed under its consensus and light-client assumptions.
It does not independently establish the truth of an external statement that someone recorded there.

### Token Transfers Through Escrow and Representations

The **[ICS-20 fungible-token transfer application](<https://ibcprotocol.dev/docs/ibc/spec/app/ics-020-fungible-token-transfer/README>)** gives these messages a specific meaning.
For a simple outward transfer from an asset's source chain A to chain B:

* A escrows the asset and records the outgoing transfer packet.
* B verifies the packet and issues a corresponding **voucher**, a representation of that asset on B.
* Returning along the same path burns the voucher on B and releases the escrowed asset on A, again using verified messages.

We do not need another trader who already owns a different asset on B.
We are making an asset usable on another chain through a backed representation, rather than negotiating an exchange of two existing balances as in our HTLC example.
A later trade against a pool on B is a separate operation.

This connects to the [NYM acquisition example in our Arweave article](<../publishing-arweave-ario-basics/#jupiter-and-raydium:-an-atomic-swap-on-one-chain>): acquiring a NYM balance on [Osmosis](<https://app.osmosis.zone/>) and obtaining native NYM on Nyx are distinct steps.

### Completion and Recovery Across Separate Logs

**A missing acknowledgement does not prove that the destination failed to process the packet.**
It may already have processed it while the acknowledgement is still waiting to be relayed.

The classic [packet protocol](<https://ibcprotocol.dev/docs/ibc/spec/core/ics-004-channel-and-packet-semantics/README>) therefore requires evidence for a timeout: the destination has reached the packet's timeout height or timestamp, and its recorded state shows that the packet was not received.
The deadline also prevents that packet from being accepted later.
The sender can then perform the application's timeout handling without risking both a refund and a late successful delivery.

For [ICS-20 transfers](<https://ibcprotocol.dev/docs/ibc/spec/app/ics-020-fungible-token-transfer/README>), a verified timeout or an error acknowledgement triggers the appropriate refund logic.
A local clock and silence from the destination are insufficient.
If the required destination state cannot be proven, recovery can remain pending.
The funds reserved for the transfer remain tied up while unrelated local work can continue.

These are still separate transactions recorded in separate logs.
**Authenticated cross-chain communication does not create one shared ACID transaction boundary.**
The protocol supplies verifiable messages and defined delivery outcomes; the application must specify the resulting state changes and recovery rules.

### Deployments Beyond Cosmos SDK Chains

A chain does not have to adopt the [Cosmos SDK](<https://github.com/cosmos/cosmos-sdk>) to implement [IBC](<https://ibcprotocol.dev/docs>).
It needs an implementation suited to its own execution model and a way for the other chain to verify the relevant state.
There are concrete examples across several ecosystems, although their deployment status and verification assumptions differ:

* **Ethereum:** [IBC Eureka](<https://cointelegraph.com/news/cosmos-introduces-ibc-eureka-ethereum-compatibility-layer>) launched its Ethereum mainnet connection in April 2025.
  Its [Solidity implementation](<https://github.com/lfdt-ibc/ibc-contracts>) implements IBC v2 messaging and verification through smart contracts.
  Ethereum retains its own consensus and application environment; it does not become a Cosmos SDK chain.

* **Polkadot and Kusama:** The Substrate-based [Composable and Picasso parachains](<https://composablefi.medium.com/composable-picassos-year-in-review-launching-pica-ibc-outside-of-cosmos-9e30f4d1d50e>) deployed a connection in 2023.
  The [protocol's retrospective](<https://ibcprotocol.dev/blog/ibc-turns-3>) documents this extension beyond Cosmos SDK chains.
  These parachains use a different blockchain framework and consensus infrastructure.

  > **What is a parachain?** A [parachain](<https://developers.polkadot.com/wiki/learn/learn-parachains/>) has its own application state and sequence of blocks.
  > Nodes called **collators** propose blocks; the associated **relay chain's validators** check those state transitions and provide shared security and finality.
  > In our earlier terminology, separate application state machines share the infrastructure that validates and finalises their blocks.

  > **Where do Polkadot and Kusama fit?** They are [separate networks](<https://developers.polkadot.com/wiki/learn/learn-comparisons-kusama/>), each with its own relay chain and attached parachains.
  > Kusama serves as a live **canary network** for earlier deployments, with real assets and its own governance.
  > The [Picasso parachain](<https://composable.finance/picasso/>) is attached to Kusama; its sister chain, [Composable](<https://github.com/ComposableFi/composable>), is attached to Polkadot.
  > Their connection therefore crosses between two different shared-security domains.

* **Solana:** [Picasso's Solana integration](<https://medium.com/@Picasso_Network/solana-ibc-launch-sequence-61b52fde3b79>) announced live transfers in May 2024.
  The 2025 paper [Be My Guest: Welcoming Interoperability into IBC-Incompatible Blockchains](<https://doi.org/10.1109/DSN-S65789.2025.00057>) describes its mainnet deployment: a **guest-blockchain layer** adds the state proofs and interfaces needed for communication.
  That layer has its own validators, adding verification assumptions beyond Solana's consensus.
  This establishes a historical mainnet deployment; the original transfer service's present availability has not been verified here.

  > **One project, several components.** The [Picasso name](<https://composable.finance/picasso/>) also appears in the project's wider interoperability work.
  > Its [source repository](<https://github.com/ComposableFi/composable>) distinguishes the parachains, a separate Cosmos-based chain, and the Solana interoperability software.
  > The shared project name does not mean that all these components are secured by Kusama's relay chain.

* **Cardano:** A connection to [Injective](<https://injective.com/>) was [demonstrated on testnet in 2026](<https://cardano.org/news/2026-08-05-community-digest/>).
  The [Cardano IBC implementation](<https://github.com/cardano-foundation/cardano-ibc-incubator>) currently describes itself as **pre-production**.
  Its experimental probabilistic light client uses configured observers and settlement heuristics, with explicit trust assumptions that differ from the classic Tendermint light-client model.
  This is a testnet integration, rather than evidence of a production mainnet connection.

* **Hyperledger Fabric:** [YUI Fabric-IBC](<https://github.com/hyperledger-labs/yui-fabric-ibc>) provides chaincode and modules for communication between Fabric networks, or between Fabric and Cosmos/Tendermint chains.
  Fabric is a framework for separate permissioned networks, so this is an integration implementation whose deployment depends on the participating networks.
  There is no single public Fabric mainnet that the implementation connects automatically.

* **Penumbra:** Its [custom implementation](<https://protocol.penumbra.zone/main/ibc.html>) supports the protocol without using the Cosmos SDK.
  It belongs to the broader Cosmos ecosystem, illustrating that **not using the SDK** and **being outside that ecosystem** are different distinctions.

The common protocol lets applications exchange messages across these different environments.
To understand the guarantees of a particular connection, we must still ask **what evidence the receiving chain verifies and whose correct behaviour that evidence depends on**.
The classic light-client walkthrough above describes one answer; the guest-chain and probabilistic-client examples show why the protocol's name alone does not settle that question.

### [Osmosis](<https://app.osmosis.zone/>): Cross-Chain Transfers and Local Swaps

[Osmosis](<https://docs.osmosis.zone/learn/osmosis/>) is a decentralised exchange and DeFi hub implemented on its own Cosmos SDK blockchain.
Its trading logic and liquidity pools live on that chain.

[Osmosis](<https://app.osmosis.zone/>) uses [IBC](<https://docs.osmosis.zone/learn/ibc/>) extensively to bring assets onto its chain and send them to other chains.

A basic journey between IBC-enabled chains has three parts:

1. **Transfer in.** Move an asset from its source chain to the exchange through an IBC transfer.
   The escrow-and-voucher mechanism described above gives us a balance that can be used on the receiving chain.
2. **Swap locally.** A [pool swap](<https://docs.osmosis.zone/learn/how-trading-works/>) exchanges that balance for another asset available on [Osmosis](<https://app.osmosis.zone/>).
   The input and output balances and the relevant pool reserves change within one transaction on that chain.
3. **Transfer out, if needed.** Send the purchased asset to another chain through a further IBC transfer.
   This is how a balance acquired at the exchange can become usable on the chain where we need it.

**The exchange brings trading into one local transaction boundary, with cross-chain transfers around it.**
This explains how a cross-chain liquidity hub can offer the convenient single-chain swaps discussed earlier.
It also makes the distinction in our NYM example concrete: exchanging assets and obtaining the resulting balance on Nyx involve different steps.

#### Asset Names, Bridge Versions, and Alloyed Tokens

An asset's displayed name does not tell us its complete journey or what backs the balance we are trading.
The [asset registry](<https://github.com/cosmos/chain-registry/blob/master/osmosis/assetlist.json>) distinguishes several forms:

| Form | Examples | What the exchange holds or records |
| --- | --- | --- |
| **Direct IBC representation** | NYM from Nyx | An ICS-20 voucher backed by the source chain's escrow |
| **Bridge-issued representation arriving over IBC** | Litecoin (Int3), Zcash (Int3), axlFIL | A voucher for an asset issued by an intermediary bridge chain |
| **Alloyed asset** | Versions displayed as BTC, ETH, SOL, Tether USD (USDT), LTC, FIL, POL, or ZEC | A locally issued token backed by a basket of supported versions of the same underlying asset |

<br>

The **`(Int3)` suffix** identifies the version supplied by the [Int3face bridge](<https://github.com/cosmos/chain-registry/blob/master/int3face/assetlist.json>).
Its intended Litecoin route was:

```text
Native LTC on Litecoin
    → bridge-issued LTC on an intermediary chain
    → ICS-20 voucher on the exchange
```

This does not require Litecoin itself to implement IBC.
The intermediary chain provides the IBC connection, while the bridge supplies the connection to the native coins.
In this design, the native LTC stays on Litecoin; the IBC voucher represents the asset issued by the bridge.
Redemption therefore depends on the bridge's own accounting and release mechanism.
The intended withdrawal reverses these steps and releases native LTC to a Litecoin address.
The suffix identifies that particular bridge version; another representation of the same currency can have different backing and a different redemption route.

An **[alloyed asset](<https://docs.osmosis.zone/learn/features/alloyed-assets/>)** adds another layer.
A local contract holds supported versions of an asset and issues a common trading token, such as `allBTC`, against that basket.
The backing versions may have arrived over IBC, but the alloy itself is issued locally.
This combines liquidity that would otherwise be split across several versions and lets the interface use a simpler name such as BTC.

To withdraw native coins, the alloy must first be converted into a suitable backing version, then follow that version's transfer or redemption route.
Available backing balances and the contract's limits determine which versions can be withdrawn.
The plain ticker therefore identifies neither one particular bridge nor a guaranteed exit path.

#### Returning to the Native Chain Depends on the Route

**A visible asset listing does not establish that native-chain redemption still works.**
The [Int3face bridge's shutdown](<https://github.com/osmosis-labs/osmosis-frontend/pull/4432>) provides a concrete example.
The frontend removed its live bridge provider in a change merged on **17 August 2026**.
The [asset configuration checked for this article](<https://github.com/osmosis-labs/assetlists/blob/main/osmosis-1/osmosis.zone_assets.json>) marks deposits and withdrawals for its assets as halted because the source chain was discontinued (`source_chain_killed`).
The alloyed LTC and ZEC entries carry those halt flags too.

Existing token balances can remain recorded, and an entry can remain searchable, after its redemption route has closed.
A local trade, where liquidity remains, changes who owns that representation; it does not restore the bridge's ability to deliver the native coins.

This connects to our earlier distinction between recorded state and the obligations behind it.
**IBC can prove that a bridge-issued token was transferred correctly without proving that its underlying native coins remain redeemable.**
We must understand both the verified transfer and the backing mechanism to know what a particular balance means.

#### Automating Transfers and Swaps

The [cross-chain swap facilities](<https://docs.osmosis.zone/integrate/crosschain-swaps/>) can automate the sequence of transfers and a local swap.
With **[IBC hooks](<https://docs.osmosis.zone/learn/features/ibc-hooks/>)**, an incoming transfer carries instructions to call a smart contract when the tokens arrive.
A suitable swap contract can receive those tokens and exchange them in the same local operation, without requiring the user to submit a separate swap transaction.

For an ordinary synchronous hook, token receipt and the contract call succeed together on the receiving chain.
If the call fails, those local changes are rolled back and an error acknowledgement enables the source chain's refund handling once it is relayed and verified.
The source-chain transaction and its recovery remain separate log entries.

> **One user action can involve several commits.** An onward transfer still needs its own acknowledgement or timeout handling.
> A failed delivery does not automatically undo an already committed swap.
> The [hook module's discussion of asynchronous acknowledgements](<https://docs.osmosis.zone/build/chain/ibc-hooks/#async-acks>) explicitly distinguishes delaying an acknowledgement from being able to reverse all earlier actions.
> The application must define where funds remain and how they can be recovered if a later step fails.

### An Unverified Worked Example: Polygon USDC to Native NYM

> **Not verified in practice: I have not tried this workflow.**
> This example combines documentation with read-only routing quotes.
> Separate quotes were returned for the deposit, local swap, and NYM withdrawal; a combined end-to-end quote was not returned.
> Wallet interactions, actual transfers, fees paid, and recovery have not been tested.

Suppose we hold **native USDC on Polygon** in [MetaMask](<https://metamask.io/>) and want **native NYM on Nyx**.
The starting token is [Circle-issued Polygon USDC](<https://developers.circle.com/stablecoins/usdc-contract-addresses>), with contract address `0x3c499c542cEF5E3811e1192ce70d8cC03d5c3359`.
This identifies the particular asset we are spending; an older bridged USDC.e balance would require a different starting route.

#### The Wallets and the Route Planner

[MetaMask](<https://metamask.io/>) would authorise the Polygon transactions.
A Cosmos wallet such as [Keplr](<https://www.keplr.app/>) would provide our account on [Osmosis](<https://app.osmosis.zone/>).
The final recipient would be our Nyx wallet's address, beginning `n1…`.
These are accounts on different chains, even when one interface guides us through the whole process.

**[Skip:Go](<https://go.skip.build/>)** supplies that guidance.
Its [routing service](<https://docs.skip.build/go/general/getting-started>) finds paths through supported bridges and exchanges, quotes fees, prepares transactions for our wallets to sign, and tracks progress.
Its [Smart Relay service](<https://docs.skip.build/go/general/smart-relay>) can perform follow-up transactions, such as completing a cross-chain mint, for a quoted fee.
The [Osmosis frontend](<https://docs.osmosis.zone/integrate/crosschain-swaps/>) already uses this routing infrastructure for cross-chain transfers; the standalone application gives us another way to request a route.

This is **workflow orchestration**.
The route planner connects operations whose guarantees come from the underlying chains, contracts, and transfer protocols.

#### What Happens on Each Chain

The separate quotes described the following sequence:

1. **Polygon → Injective: transfer native USDC through [CCTP v2](<https://developers.circle.com/cctp>).**
   USDC is burned on Polygon.
   Circle attests to the burn, and that attestation authorises minting native USDC on [Injective](<https://injective.com/blog/usdc>).
   This is an issuer-authorised burn-and-mint mechanism, with Circle supplying the evidence needed for the next step.

   > **CCTP is Circle-specific.** [Cross-Chain Transfer Protocol](<https://developers.circle.com/cctp>) is provided by USDC's issuer, Circle.
   > The destination contract verifies Circle's signed attestation before minting USDC.
   > Anyone can integrate the protocol, but completion still depends on Circle's attestation infrastructure.
   > Its [extension for EURC and configured third-party assets](<https://developers.circle.com/cctp/expanded-assets>) uses the same attestation model.

2. **Injective → [Osmosis](<https://app.osmosis.zone/>): transfer USDC through [IBC](<https://docs.osmosis.zone/learn/ibc/>).**
   USDC is escrowed on the sending chain, and a corresponding voucher becomes available on the exchange's chain.
   This balance is identified as **USDC.inj**, or USDC via Injective.
3. **Swap locally: USDC.inj → alloyed USDC → NYM.**
   The quoted pool route first converted the incoming balance into **allUSDC**, then exchanged it for the Nyx-backed NYM voucher.
   Both operations take place within one local transaction on [Osmosis](<https://app.osmosis.zone/>).
   **Alloying happens here, after the cross-chain deposit.**
4. **[Osmosis](<https://app.osmosis.zone/>) → Nyx: withdraw NYM through IBC.**
   Returning the voucher along its [registered Nyx transfer path](<https://github.com/cosmos/chain-registry/blob/master/osmosis/assetlist.json>) burns it on the exchange's chain and releases the corresponding native NYM from escrow on Nyx.
   Our `n1…` receiving address then holds native NYM, rather than the exchange's IBC representation.

> **Routes change.** Older guides often use Noble as the intermediate USDC chain.
> [Circle's announced withdrawal of Noble support](<https://www.circle.com/blog/circle-is-discontinuing-support-for-usdc-and-cctp-v1-on-noble>) is why this example follows the quoted route through [Injective](<https://injective.com/blog/injective-usdc-canonical-standard>).

##### [Injective](<https://injective.com/>): Cosmos and EVM on One Blockchain

[Injective](<https://injective.com/blog/unveiling-injective-evm-the-fastest-unified-developer-environment>) is a Cosmos SDK-based blockchain with an EVM integrated into the same chain.
The **Cosmos SDK** supplies the framework for its native application modules; the **Ethereum Virtual Machine (EVM)** executes Ethereum-style smart contracts.
Native modules and EVM contracts operate under the same chain's consensus infrastructure.
In our earlier terminology, **one agreed log drives a state machine that understands several kinds of operations**.

This also explains the [wallet options for native USDC](<https://injective.com/usdc>):

| Wallet | Access to the chain | Account address | Network identifier |
| --- | --- | --- | --- |
| [MetaMask](<https://metamask.io/>) | EVM-compatible transactions and contracts | `0x…` | `1776` |
| [Keplr](<https://www.keplr.app/>) | Native Cosmos transactions and modules | `inj1…` | `injective-1` |

<br>

The numeric EVM identifier and the Cosmos identifier name the same network; the [EVM setup guide](<https://injective.com/blog/how-to-add-injective-to-meta-mask>) documents how to add it to [MetaMask](<https://metamask.io/>).
The two address formats can identify the same underlying account, while independently created wallets can control different accounts.
For a transfer that ends on [Injective](<https://injective.com/>), either wallet can therefore be used to manage the native USDC balance there.

The **[MultiVM Token Standard (MTS)](<https://docs.injective.network/developers-evm/multivm-token-standard>)** connects the token accounting across these environments.
An ordinary ERC-20 implementation typically keeps balances in its own EVM contract storage.
An MTS-compatible contract instead delegates balance and supply operations to the chain's **native bank module**.
The EVM contract provides the familiar ERC-20 interface, while the bank module holds the authoritative balances and total supply.

The connection is the **[bank precompile](<https://docs.injective.network/developers-evm/bank-precompile>)**: a built-in entry point that a Solidity contract calls like a contract, but whose implementation runs in the blockchain's native code.
Both an ERC-20 transfer through that entry point and a native Cosmos transfer update the same accounting.
This is one logical state replicated by the chain's validators.

For example, suppose an account holds 100 units of an MTS token.
An EVM transaction transfers 30 units away, leaving 70.
A native Cosmos balance query reads that same 70; no second balance needs to catch up.
A subsequent native transfer of 10 leaves 60, which the ERC-20 interface can also read.
The [wrapped-INJ implementation](<https://injective.com/blog/multivm-token-standard-wrapped-inj>) illustrates this delegation to native token accounting.

**The token implementation must participate in this arrangement.**
A conventional ERC-20 contract that maintains an independent balance mapping does not automatically become an MTS token.
Existing native denominations can be paired with compatible ERC-20 contracts, while EVM-first MTS tokens obtain a bank denomination derived from their contract address.
The [pairing documentation](<https://docs.injective.network/developers-evm/erc20-module>) explains why registering a mapping alone does not establish that the contract delegates its accounting correctly.
ERC-20 allowances and other contract-specific state can still live in EVM storage; MTS unifies the underlying token balances and supply.

[Native USDC](<https://docs.injective.network/developers-defi/usdc-stablecoin>) implements this shared-balance model.
Consequently, USDC minted through CCTP's EVM contracts becomes accessible to native Cosmos modules, including the machinery used for an onward IBC transfer.
No additional cross-chain transfer is needed between those two environments inside [Injective](<https://injective.com/>).
Circle's issuance authority and the chain's token permissions still govern the permitted operations.

> **Why do we still visit [Osmosis](<https://app.osmosis.zone/>)?** MTS makes the same USDC usable through several interfaces; IBC transfers it to another chain.
> Neither operation exchanges USDC for NYM.
> In our quoted example, the exchange supplies the NYM liquidity.
> Another verified market and an appropriate transfer path could replace it, but sending USDC to Nyx alone would leave us with a USDC representation there.

#### Three User Actions, Several Commit Points

An attempt would start in [Skip:Go](<https://go.skip.build/>) by selecting **Polygon / native USDC** as the source and **Osmosis / USDC.inj** as the destination.
After that deposit completed, we would buy NYM through the [Osmosis trading interface](<https://app.osmosis.zone/>).
Finally, we would select **NYM → Withdraw → Nyx**, using our intended `n1…` address as the recipient; the [withdrawal documentation](<https://support.osmosis.zone/tutorials/withdrawingfromosmosis>) explains how to select a different receiving address.
Each action would need a fresh quote and confirmation of the required wallet gas balances and fees.

The visible workflow is **deposit, swap, withdraw**, while the deposit itself already spans several systems.
If the deposit completes but the local trade never executes, we hold USDC on the exchange's chain.
If the swap commits but we have not yet started the withdrawal, we hold its NYM representation there.
Once a transfer is under way, its own completion and recovery rules apply.
**The route has several commit points; it does not acquire one shared all-or-nothing boundary merely because software guides us through it.**

## Bridges

A **bridge** connects actions recorded in separate systems.
For token transfers, the central question is how an action on one chain justifies crediting a balance or making a payout on another.
We have already encountered this with the historical [Int3face bridge](<https://github.com/cosmos/chain-registry/blob/master/int3face/assetlist.json>) and with [CCTP](<https://developers.circle.com/cctp>).
Their role becomes clearer when we return to our earlier examples of XA resources and PLCs.

### A Shared Interface and Different Promises

A database and a JMS broker can both expose an **XA interface**, while storing data, reserving resources, and recovering in very different ways.
The transaction manager uses their shared protocol to coordinate work without having to implement either resource itself.
The [XAResource contract](<https://jakarta.ee/specifications/transactions/2.0/jakarta-transactions-spec-2.0.html>) defines the promises each participant must keep.

Bridges provide a similar architectural role.
An application can work with deposits and withdrawals across several chains through bridge interfaces, while each implementation handles the external system differently.
Understanding the interface gives us the meaning of its requests and responses.
Understanding its guarantees also requires knowing how it verifies events, controls assets, and completes or recovers transfers.

For example, [NEAR Intents](<https://docs.near-intents.org/integration/bridging/overview>) documents several implementations behind this role, including [Omni Bridge](<https://docs.near-intents.org/integration/bridging/overview#omni-bridge>), [POA Bridge](<https://docs.near-intents.org/integration/bridging/overview#poa-bridge>), and [HOT Bridge](<https://docs.near-intents.org/integration/bridging/overview#hot-bridge>).
Each covers particular chains and has its own trust model.

**The crucial comparison is what each response promises.**
An XA participant voting yes during preparation promises to preserve the ability to follow a later commit or rollback decision.
A bridge confirming a deposit usually reports that a source-chain action has already happened and supplies the evidence needed to authorise the next step.
The receiving system must understand which of those situations it is dealing with.

### Observation and Action

Our PLC example distinguished the **desired state** from the **observed state**.
A bridge has the same two responsibilities across a software boundary.
On the observation side, it establishes evidence that a deposit, burn, or other relevant event occurred.
On the action side, it arranges a corresponding mint, release, or payout.
These responsibilities may be implemented by different contracts, relayers, observers, and signing services.

The observation side plays the role of an **[oracle](<https://ethereum.org/developers/docs/oracles/>)**.
For a withdrawal, "pay this address on the other chain" describes the desired state.
Evidence that the other chain recorded the payment supplies the read-back.
A record that the withdrawal was requested establishes the obligation, while subsequent observations establish how far its fulfilment has progressed.

How that evidence is accepted matters.
In the classic [IBC](<https://ibcprotocol.dev/docs>) model described above, a relayer carries a proof that the receiving chain verifies against its light client.
With [CCTP](<https://developers.circle.com/cctp>), the destination contract accepts Circle's signed attestation to authorise minting after a burn.
Both connect knowledge across chains, using different verification and trust assumptions.

The evidence also has a scope.
A proof that an intermediary chain recorded a bridge-issued token establishes a fact about that chain's state.
Whether the underlying native asset remains available for redemption depends on the bridge's backing and release mechanism.
We saw the practical consequence in the [Int3face shutdown](<https://github.com/osmosis-labs/osmosis-frontend/pull/4432>).

### Notaries, Escrow, and Buyer Protection

A bridge that holds assets and confirms their receipt resembles an intermediary in a traditional transaction.
Two familiar roles help explain its responsibilities.

* **Attestation** is the notary-like role of confirming a fact, such as receipt of a payment.
* **Custody and conditional release** are the escrow role of holding assets and releasing or returning them according to agreed rules.

A lawyer's client escrow account, an *anwaltliches Anderkonto*, illustrates the custody role.
A bridge can combine these responsibilities or distribute them among different participants and contracts.

[Ricardo's buyer-protection service](<https://help.ricardo.ch/hc/en-ch/articles/11747125323036-Steps-for-a-purchase-with-Buyer-Protection>) gives us a familiar example.
The buyer pays, the funds are temporarily held, and the seller can proceed once payment is recognised.
Payment to the seller follows delivery and inspection under the service's rules.
Its [dispute-handling service](<https://help.ricardo.ch/hc/en-ch/articles/11705673253916-What-is-Buyer-Protection>) provides a path for addressing disagreements.

**Payment into escrow and release to the seller are separate events.**
The first establishes that the funds are available under the intermediary's control, while the second remains conditional.
Similarly, a bridge deposit can already be final on the source chain while a corresponding credit or payout remains outstanding.
For a bridge holding native coins behind a circulating representation, custody can continue until someone redeems that representation.

### Reputation and Accountability

The traditional arrangement gives both parties an intermediary whose confirmations and custody they agree to trust.
An established operator has an ongoing business and reputation at stake.
Losing confidence in its handling of client funds can threaten the future income on which that business depends.
That incentive is part of the trust model.

The arrangement becomes more concrete through identifiable operators, agreed custody duties, and procedures for resolving disputes.
Independence matters too, because both sides need confidence in how the intermediary handles conflicting interests.
Its operational security and ability to honour releases remain part of fulfilling those duties.

For bridges, the basis for confidence varies with the implementation.
Assurances can come from accountable operators, contracts enforcing custody rules, cryptographic proofs of recorded events, or a combination of these mechanisms.
The [bridge design and trust models](<https://ethereum.org/developers/docs/bridges/>) determine who controls the assets, whose confirmations are accepted, and how outstanding obligations can be resolved.

### A Shared Place to Settle Trades

The idea of a **huge transaction manager** captures an architectural attraction of [Osmosis](<https://app.osmosis.zone/>).
Many assets become usable within one agreed state, where a local transaction can exchange their representations atomically.
The chain records balances and decides which local changes commit.

Coordination of the wider workflow involves additional components.
[Skip:Go](<https://go.skip.build/>) can plan the route and arrange its successive operations, while the exchange executes the local trade and each transfer mechanism handles movement across its boundary.
The [cross-chain swap documentation](<https://docs.osmosis.zone/integrate/crosschain-swaps/>) describes how these pieces fit together.

[NEAR Intents](<https://docs.near-intents.org/integration/market-makers/introduction>) uses a related arrangement.
The user declares a desired exchange, and solvers offer terms for fulfilling it.
Deposited assets are represented by balances in the [Verifier contract's ledger](<https://docs.near-intents.org/integration/verifier-contract/introduction>), where matched user and solver intents can update those balances atomically.
Bridges provide the entry and exit paths to external chains.

**The center can decide the outcome of the changes under its own control.**
For changes elsewhere, it relies on the relevant protocol's promises and evidence of completion.
Its authority over the local trade and its knowledge of an external payout are therefore separate parts of the workflow.

### Different Bridges for Pay-In and Pay-Out

**The incoming payment and outgoing payout can use different bridges.**
[NEAR Intents](<https://docs.near-intents.org/integration/bridging/overview>) connects its settlement system to several bridge providers, each serving particular chains under its own trust model.

Consider a simple example in which we exchange asset X for asset Y, with native coins held in bridge vaults.
A solver has already funded a balance representing Y in the settlement system.

1. **Deposit X through bridge A.** The bridge receives X and the corresponding balance is credited to us in the settlement ledger.
2. **Exchange balances in the center.** Our X balance passes to the solver, and the agreed Y balance passes to us.
   These matched changes happen atomically in the [Verifier contract](<https://docs.near-intents.org/integration/verifier-contract/introduction>).
3. **Withdraw Y through bridge B.** The outgoing bridge releases the corresponding native asset to our destination-chain address.

During the local exchange, **the native coins can remain in their separate bridge vaults**.
The center changes ownership of the corresponding balances.
The solver can subsequently redeem its acquired X through bridge A, while we redeem our acquired Y through bridge B, under their respective rules.

The escrow analogy therefore applies to each bridge's custody and release obligations.
The settlement ledger connects those relationships by exchanging the balances they support.
Each bridge's reputation, backing, verification mechanism, and recovery procedures remain relevant to its own part of the route.

If bridge B stops making progress after settlement, the exchange of balances has already committed while delivery of Y remains outstanding.
The input deposit, local exchange, and output payout must consequently be tracked as separate facts.

### The Cross-System Work Remains at the Edges

Suppose a deposit has completed, the local trade commits, and the outgoing bridge then stops making progress.
The system must retain enough information to establish what is owed, where the assets remain, whether a payout happened, and what can safely be retried.
An external transfer that already committed requires a further transfer or a protocol-defined recovery action to return the funds.

This brings us back to the desired-state and read-back comparison.
A timeout can reveal an unresolved discrepancy while leaving the actual outcome uncertain.
Safe retries require identifiers and duplicate protection that prevent the same obligation from producing two payouts.
The bridge's recovery rules determine how that discrepancy can be resolved.

There is also a connection to our earlier observation that the database **"eats" the application**.
Here, representations of assets from many chains enter one settlement system so that trading them can use its convenient local transaction model.
**The system brings the balances together, while the bridges carry the obligations across the remaining boundaries.**
The difficult cross-system work consequently concentrates around deposits, withdrawals, and recovery.

### Further Reading

* [Ethereum.org - Bridges](<https://ethereum.org/developers/docs/bridges/>) provides an overview of transfer mechanisms, verification models, security risks, and design trade-offs.
* [LI.FI - What Are Blockchain Bridges and How Can We Classify Them?](<https://li.fi/knowledge-hub/blockchain-bridges-and-classification>) explores the wider design space by classifying bridges according to how they work, what they connect, and the functionality they provide.

## [THORChain](<https://thorchain.org/>) - Bringing the Vaults Under One Protocol

[THORChain](<https://docs.thorchain.org/native-cross-chain-swaps>) comes close to how I originally imagined cross-chain swaps working.
One protocol manages the trading inventory, observes incoming payments, decides how much to exchange, and controls the accounts from which outgoing payments are made.
Those accounts hold native assets on the connected blockchains.

This gives our earlier **"eats all"** intuition a concrete meaning.
The system brings custody and the ability to make external payments into the same protocol that coordinates the trade.

### Cosmos SDK Ancestry and a Different Approach to Interoperability

[THORChain](<https://dev.thorchain.org/technical-faq.html>) is built on the [Cosmos SDK](<https://docs.cosmos.network/>) and uses [CometBFT](<https://docs.cometbft.com/>) consensus infrastructure.
It shares the blockchain-building toolkit we encountered earlier, with its own application state and rules for swaps, liquidity, and vault management.

Choosing that toolkit and enabling [IBC](<https://ibcprotocol.dev/docs>) are separate decisions.
The project's [current documentation](<https://dev.thorchain.org/concepts/secured-assets.html>) explicitly states that IBC is disabled.
Its native cross-chain swaps use **[Bifrost](<https://dev.thorchain.org/bifrost/how-bifrost-works.html>)**, which connects external-chain observation with the construction and signing of outgoing transactions.

Bitcoin can accept a payment from a protocol-controlled Bitcoin address using its ordinary transaction rules.
Ethereum can do the same for an Ethereum account.
The integration work lives in chain-specific clients and the shared machinery controlling those accounts.

For native-asset swaps, this initially felt to me like an **"improved IBC"** because more of the complete operation is integrated into one system.
The comparison concerns the scope of that integration.
In the classic [IBC light-client model](<https://ibcprotocol.dev/docs/ibc/01-introduction/01-what-is-ibc>), a receiving chain verifies proofs against the source chain's consensus.
Here, external-event recognition depends on the observing validators, while spending from vaults depends on the required signing participants.
The verification and custody assumptions change along with the scope of responsibility.
The distinction also concerns what is delivered: an [IBC token transfer](#token-transfers-through-escrow-and-representations) can mint or redeem a representation of the same asset, while this exchange pays out a different native asset from existing inventory.

### Taking Control of Both Ends

The external accounts are organised as **[Asgard vaults](<https://dev.thorchain.org/bifrost/vault-behaviors.html>)**.
A vault has addresses on supported chains, where it receives deposits, holds trading inventory, and makes outgoing payments.
Several physical vaults can divide the inventory and signing work among different committees.

The important meaning of **control** is spending authority over those accounts.
For a BTC-to-ETH swap, the protocol can recognise BTC arriving at one of its Bitcoin addresses and authorise ETH leaving one of its Ethereum addresses.
Liquidity providers supply the capital, and the protocol's accounting records their interests in the pools.

This extends the coordination boundary we discussed in the bridges section.
[THORChain](<https://dev.thorchain.org/technical-faq.html>) integrates the market, the vault accounting, and the machinery that can carry out the resulting payments.
Bitcoin and Ethereum still determine transaction acceptance and finality under their own rules.

### Liquidity Pools and Automated Market Making

A market maker keeps inventory available so that someone wanting to sell can trade even when a matching buyer arrives at a different time.
The market maker offers prices and bears the consequences of holding that inventory while prices move.
This supplies liquidity between otherwise independent trading decisions.

> For further background, see **M. F. M. (Maury) Osborne**, *The Stock Market and Finance from a Physicist's Viewpoint*.

An **automated market maker (AMM)** implements trading rules against pooled inventory.
Liquidity providers supply capital, and the protocol calculates the output for a proposed trade from pool balances, trade size, and its fee rules.
Those providers earn fees while remaining exposed to changes in the value and composition of the inventory.

[THORChain's liquidity pools](<https://docs.thorchain.org/native-cross-chain-swaps>) pair supported assets with **[RUNE](<https://docs.thorchain.org/what-is-thorchain-and-rune>)**, the protocol's native asset.
RUNE belongs to this separate Layer-1 blockchain, where the protocol records pool balances, liquidity-provider claims, and validator bonds.
A BTC-to-ETH swap follows an internal route through two pools.

```txt
BTC → RUNE → ETH
```

The protocol updates the BTC/RUNE and ETH/RUNE pool accounting on its own chain.
The native BTC is held in a Bitcoin vault, and the native ETH for the payout comes from an Ethereum vault.
The intermediate RUNE accounting stays on the protocol's own chain.
Using a common intermediate asset allows each supported asset to have a pool against RUNE, rather than needing a separate pool for every possible trading pair.
The user can receive ETH directly without managing the intermediate RUNE balance.

The [pricing mechanism](<https://docs.thorchain.org/liquidity>) includes slip-based liquidity fees that depend on trade size relative to pool depth.
Arbitrageurs trade against differences between pool prices and external markets, bringing information about those markets into the pools through actual trades.
This is another way for external conditions to influence the system, alongside the oracle-like observations of deposits and payouts.

### Liquidity Providers, Yield, and Financial Viability

Automation makes the liquidity provider's participation largely passive.
The provider still owns market-making inventory and bears its financial risks.
We therefore need to understand both the position being funded and the source of its return.

#### Two-Sided Pools and One-Sided Deposits

An ordinary BTC/RUNE pool contains both assets.
The [liquidity-provider documentation](<https://docs.thorchain.org/technical-documentation/understanding-thorchain/roles/liquidity-providers>) describes two ways to fund a position.

* **Symmetrical funding** supplies equal market values of both assets, such as USD 1,000 of BTC and USD 1,000 of RUNE.
* **Asymmetrical funding** supplies unequal values, including a deposit entirely in BTC or entirely in RUNE.
  The resulting position is a share of the two-asset pool, with the costs of conversion and rebalancing reflected in what the provider receives.

**Funding with one asset still creates exposure to both assets in the pool.**
A provider who starts with BTC alone can consequently acquire substantial RUNE exposure through the position.
The funding transaction and the economic exposure are separate questions.

Symmetrical funding also involves separate transactions: BTC arrives on Bitcoin, while native RUNE arrives on the protocol's own chain.
The [paired-deposit mechanism](<https://wiki.thorchain.no/deep-dives/liquidity-actions#deposit-modes-and-pool-scope>) links the contributions, with the first potentially remaining pending until its counterpart arrives.
Equal market values do not require simultaneous arrival.
An entirely new pool still needs real inventory on both sides before it can support exchanges; asymmetrical funding of an existing pool draws on inventory already supplied.

#### Pool Ownership and Vault Custody

The [pool accounting](<https://docs.thorchain.org/technical-documentation/understanding-thorchain/roles/liquidity-providers>) credits providers with **liquidity units**, representing a proportional claim on the pool's changing balances.

> Suppose Alice owns 20% of a pool containing 5 BTC and a quantity of RUNE.
> If trading changes its balances to 4 BTC and a larger quantity of RUNE, her share represents 0.8 BTC and 20% of that new RUNE balance, before withdrawal costs and any applicable adjustments.

The protocol controls the vault keys, while providers hold the economic claims recorded in its ledger.
A provider cannot independently sign a withdrawal of their original BTC from the shared vault.
Withdrawing requires the protocol to honour the claim and complete the corresponding payouts.
The provider therefore bears custody and availability risk throughout the time their capital remains deposited.

#### The Single-Asset [Savers](<https://blog.thorchain.org/thorchain-savers-vaults>) Product and Its Default

The historical **[Savers Vaults](<https://blog.thorchain.org/thorchain-savers-vaults>)** product offered a different arrangement.
It was presented as a way to deposit a native asset such as BTC and earn yield denominated in that asset, with the depositor avoiding direct price exposure to RUNE.

The [THORFi restructuring account](<https://blog.thorchain.org/tcy-launch>) records the default of the lending and Savers programmes in 2025.
Outstanding claims were dollarised when those products were paused on **24 January 2025**.
Affected claimants became eligible to claim **[TCY](<https://blog.thorchain.org/tcy-launch>)**, a token whose stakers share 10% of protocol income.
The value recoverable through that arrangement depends on the token's market value and future distributions.

Single-asset denomination therefore coexisted with substantial protocol solvency and recovery risk.
This history matters when reading older descriptions of earning passive yield on native Bitcoin.

#### Where the Return Comes From

Swappers pay liquidity fees, and the protocol's distribution rules determine how income supports liquidity providers, node operators, and other recipients.
The provider receives a variable share of the pool's earnings as the inventory is traded.
The familiar language of **"interest"** describes the appearance of passive income, while its economic source is capital committed to market-making.

The [November 2026 report](<https://blog.thorchain.org/state-of-the-network-november-2026>) illustrates the competing demands on this income.
Of USD 5.59 million distributed during the month, it reports about USD 269,000 going to liquidity providers, USD 3.03 million to bonded nodes, and USD 1.12 million to protocol-owned liquidity.
These are system-wide monthly flows, with each provider's return depending on the relevant pool and ownership share.
They do not by themselves establish an annual return on a provider's capital.

#### Reading the Yield Alongside the Risks

Currently, the [network-wide estimate for liquidity-provider earnings](<https://gateway.liquify.com/chain/thorchain_midgard/v2/network>) was approximately **1.8% APY**, also displayed by the [THORWallet network dashboard](<https://app.thorwallet.org/cockpit/network>).
Individual pools generated different levels of earnings, as the figures below show.

To compare those earnings, we need to use the same capital denominator and distinguish the network estimate from each pool's recorded income.

##### The Network Estimate

The [network calculation in Midgard 2.34.1](<https://gitlab.com/thorchain/midgard/-/blob/2.34.1/internal/timeseries/lookup.go>) estimates weekly pool income from the preceding seven days' network fees, estimated block rewards, and the current pool-allocation factor.
It divides that estimate by **twice the total pooled RUNE**, representing both sides' combined value, and annualises with weekly compounding.

This uses a network-wide allocation model.
It is not simply a weighted average of the individual pools' reported 30-day rates, and it does not measure the realised return of a particular provider.

##### Individual Pools and the Capital Denominator

A current read-only [pool query with a 30-day look-back](<https://gateway.liquify.com/chain/thorchain_midgard/v2/pools?period=30d>) returned the `poolAPY` values below.
The [pool calculation in Midgard 2.34.1](<https://gitlab.com/thorchain/midgard/-/blob/2.34.1/internal/api/json.go>) divides recorded liquidity fees plus net reward adjustments by the pool's **current RUNE-side balance**, then annualises with compounding.

An ordinary two-sided pool contains approximately the same value again in its other asset, when valued at the pool's exchange rate.
Using that combined capital as the denominator gives a substantially different percentage.

| Pool | API-reported `poolAPY` | Same earnings against the current two-sided pool value, annualised |
| --- | --- | --- |
| BTC/RUNE | 10.56% | Approximately 5.16% |
| ETH/RUNE | 22.92% | Approximately 10.92% |
| ATOM/RUNE | 0.93% | Approximately 0.46% |

<br>

For ETH/RUNE, the recorded earnings were approximately **1.71% of the RUNE-side balance over 30 days**.
Against both sides together, that becomes approximately **0.855%**.
Compounding that rate over `365 / 30` periods produces approximately **10.92%**.

**These are arithmetic comparisons of earnings metrics, not verified returns on an individual LP position.**
They use current balances rather than the capital a particular provider had invested throughout the period.
A shrinking pool can consequently produce a higher reported rate even without higher earnings.
Extrapolating a recent period also assumes its conditions can continue.

##### Financial Viability and Continued Operation

The reason to examine earnings is to assess **whether the service has an economic basis for continuing to operate**.
A user exchanging BTC for ETH depends on people continuing to supply capital, run nodes, and maintain the software.
Automating the trades does not remove those costs or the need to compensate the participants bearing them.

* **Liquidity providers** must earn enough to justify keeping their capital in the pools, given its market exposure and custody risk.
* **Node operators** must be able to cover infrastructure and operating costs, while finding it worthwhile to commit their bonded capital.
* **Development and security work** need continuing resources to maintain integrations, investigate failures, and repair vulnerabilities.

Assessing whether the compensation is adequate requires comparable earnings relative to the full capital committed, changes in that capital's value, costs, and the custody and availability risks being taken.
Higher fee income can coexist with a loss in market value.

The amount of income and its distribution both matter.
Substantial trading activity can generate fees while leaving an essential group of participants insufficiently compensated.
A high return for one group does not ensure that another group will continue supplying what the service needs.

If the income adequately supports these roles, participants have an economic reason to stay, making continued operation more likely.
If it persistently falls short, the service depends on reserves, subsidies, or participants accepting losses.
Providers can reduce their commitment when withdrawals are available, and operators may eventually leave.
Less liquidity increases price impact and can make swaps less attractive, while fee income per remaining unit of capital may rise.
Whether the system retains enough capital depends on trading demand, competition, fee allocation, and the losses providers expect to bear.
Losing operators can also reduce the ability to complete payouts.

[Protocol-owned liquidity](<https://blog.thorchain.org/how-thorchain-s-new-system-income-distribution-works/>) uses a portion of system income to build positions owned by the protocol itself.
This can reduce reliance on attracting new outside deposits, while placing the inventory and loss exposure on the protocol's own capital.

The earnings figures above help us assess that foundation.
Establishing its strength also requires understanding operating costs, the risks participants bear, and whether capital and operators are staying.
For a swapper, this matters because **after the incoming payment, completing the payout or a refund still requires the system to keep functioning**.

### Shared Custody Through Threshold Signatures

The power to spend from vaults is distributed through a **[threshold signature scheme (TSS)](<https://dev.thorchain.org/bifrost/tss.html>)**.
Participants jointly generate a vault public key and individual secret shares.
The intended signing protocol uses those shares cooperatively, keeping the complete private key unassembled.

A particular vault has an assigned signing committee.
The documented threshold requires a two-thirds supermajority of its participants to cooperate.
Under the scheme's security assumptions, one participant's share is insufficient to authorise a payment.

The resulting signature can be verified against the vault's public key using the destination chain's ordinary signature rules.
That chain can therefore accept a valid Bitcoin or Ethereum transaction while the authority producing its signature is distributed among several participants.
Unlike an on-chain multisignature arrangement that checks several signatures, this mechanism jointly produces an ordinary signature.

**Agreement on a payment and authority to sign it are two responsibilities.**
The protocol's state machine determines the intended outgoing transfer.
The vault committee supplies the signature needed to carry it out.
Correct operation depends on both the integrity of that decision and the security of the signing machinery.

Bitcoin or Ethereum verifies the resulting signature, without checking whether the payment followed the exchange protocol's rules.
A sufficiently powerful signing coalition, or an attacker who defeats the threshold implementation, can therefore spend vault assets outside the intended workflow.

### Following a Swap from Deposit to Payout

Consider a simple BTC-to-ETH swap executed as one trade, with sufficient liquidity and acceptable pricing.
The [native-swap walkthrough](<https://docs.thorchain.org/native-cross-chain-swaps>) and [transaction-flow documentation](<https://dev.thorchain.org/bifrost/how-bifrost-works.html>) connect its stages.

1. **Pay into the Bitcoin vault.** The user sends BTC to the current inbound address, with instructions identifying the desired swap and destination.
2. **Observe the deposit and reach agreement.** Nodes running [Bifrost](<https://dev.thorchain.org/bifrost/how-bifrost-works.html>) inspect Bitcoin's state and report the incoming transaction.
   The documented observation mechanism requires matching reports from at least 67% of active nodes, alongside the applicable confirmation rules.
   This is the protocol's integrated, oracle-like read-back path for the external deposit.
3. **Apply the exchange to the shared state.** The deterministic swap logic updates the two pools and records the resulting outbound payment obligation.
4. **Schedule the payout.** The protocol assigns the outgoing ETH transfer to a suitable vault, subject to its outbound scheduling rules.
5. **Sign and broadcast.** The assigned committee cooperates to produce a valid Ethereum transaction, which is submitted to the Ethereum network.
6. **Report the outgoing activity.** The signing nodes report the broadcast result back to the protocol.
   The destination transaction can then be checked on Ethereum; delivery and finality depend on that chain's acceptance rules.

In our earlier language, the agreed log drives the pool accounting and the record of what should happen next.
The outbound record expresses the **desired state**, while observations of external execution provide the **read-back**.
A signed or broadcast transaction and a confirmed destination payment establish different stages of progress.
The observation quorum and the vault's signing threshold also apply to different groups and responsibilities.

A front end such as the [official swap interface](<https://swap.thorchain.org/>) can present this as one swap: sign the incoming transfer and wait for the output.
The separate commit points remain beneath that interface.

### Churn, Key Rotation, and Vault Migration

The protocol also needs a way to change who participates in custody.
Its **[churn and vault lifecycle](<https://dev.thorchain.org/bifrost/vault-behaviors.html>)** rotates validator membership and creates replacement vaults with fresh keys.

The protocol schedules churns through the `ChurnInterval` parameter.
The current [Mimir snapshot](<https://gateway.liquify.com/chain/thorchain_api/thorchain/mimir>) included `CHURNINTERVAL = 43200`, nominally about three days under the [documented reference-block timing](<https://dev.thorchain.org/mimir.html#block-time>).
At each permitted churn, validator membership can change and replacement vaults are created.
Execution of the schedule depends on the network being able and permitted to complete that work.

New committees perform distributed key generation.
The new vaults become active, while previous vaults enter a retiring state and migrate their funds to the replacements.
A retiring vault remains relevant until its assets have been moved and its outstanding responsibilities handled.

This rotation changes which participants must cooperate to authorise future payments and limits the lifetime of a funded vault's key.
That protection takes effect as assets actually leave the retiring vault.
It depends on successful key generation and real asset transfers on the external chains.
Signing availability, transaction fees, and confirmation times consequently affect the migration.

### Economic Security and Accountability

Threshold cryptography defines how many signing participants must cooperate.
The protocol's [economic security model](<https://docs.thorchain.org/network-security-governance>) also gives those participants capital at stake.
Node operators bond RUNE, receive rewards for participation, and face protocol-defined penalties for misconduct.
These can include slashing bonded capital when unauthorised vault spending is detected.

The documented economic target is bonded RUNE worth approximately twice the non-RUNE assets in the pools, subject to operator-controlled parameters.
Its **Incentive Pendulum** is intended to encourage a suitable balance between custody capacity and trading liquidity through reward incentives.
Actual income allocation also follows governance decisions, including the [2026 changes introducing protocol-owned liquidity](<https://blog.thorchain.org/how-thorchain-s-new-system-income-distribution-works/>).
The target, the current collateral ratio, and the resulting returns need to be assessed separately.

Providers of trading inventory and operators controlling its keys can be different people.
Bonding addresses that separation by putting the operators' capital at risk too.
Its deterrent value depends on the market value of RUNE relative to the assets a committee can spend.
A fall in RUNE's price can weaken that protection while also reducing the value of liquidity providers' RUNE exposure.

This connects to our discussion of reputation and accountability.
Here, bonded capital and protocol-enforced consequences supplement incentives to keep the service operating correctly.
The security assumptions include the independence of the relevant operators, the security of their shares, and the value and enforceability of the penalties.
Slashing a bond cannot reverse an already accepted Bitcoin or Ethereum transaction.
Compensating a loss depends on the capital available and the recovery arrangements adopted.

### Security Incidents and Paused Key Rotation

#### The May 2026 Vault Exploit

On **15 May 2026**, an attacker drained approximately **$10.7 million** from an Asgard vault.
The [initial incident report](<https://blog.thorchain.org/thorchain-exploit-report-1>) identifies the attacker as a node operator admitted to the active set two days earlier.
Automatic solvency checks detected the discrepancy within minutes, and node operators coordinated a wider controlled halt within roughly two hours.

The [technical post-mortem](<https://blog.thorchain.org/thorchain-exploit-report-3>) explains vulnerabilities in the **GG20 threshold-signing implementation** used at the time.
Three weaknesses worked together:

* A participant could introduce a malformed Paillier encryption key during setup.
* A defective range proof failed to bind the value being checked to the encrypted value actually used.
* Inadequate masking leaked information during signing exchanges.

The attacker progressively recovered secret shares and reconstructed the vault's private key.
**One malicious signing participant acquired spending authority that the design was supposed to require a committee to exercise.**
The threshold guarantee depended on those signing rounds preserving the confidentiality of the participants' shares.
Bitcoin's ordinary signature verification continued to work: the stolen key produced signatures that were valid under the external chains' rules.

Recovery involved patches, cryptographic review, and governance decisions about handling the losses.
The [May report](<https://blog.thorchain.org/state-of-the-network-may>) records the malicious operator's bond being slashed and a recovery framework approved by the nodes.
The [Q3 report](<https://blog.thorchain.org/thorchain-quarterly-report-q3-2026>) dates the trading restart to **22 June** and says validator churn returned with v3.20 in late August, after being halted for more than 60 days following the restart.
Trading availability and the restoration of regular key rotation had separate recovery timelines.
The same report records encryption of stored key shares in v3.20 and still describes migration to DKLS for ECDSA signing and FROST for Schnorr signing as ongoing work.

#### Upstream Fixes, an Old Fork, and a Missed Combination

The [3 July post-mortem](<https://blog.thorchain.org/thorchain-exploit-report-2>) reports that the individual weaknesses had already been corrected upstream.

| Code | Relevant history reported in the post-mortem |
| --- | --- |
| Upstream [`tss-lib` v2.0.0](<https://github.com/bnb-chain/tss-lib/releases/tag/v2.0.0>) | Two corrections in August 2023 |
| Upstream [`tss-lib` v3.0.0](<https://github.com/bnb-chain/tss-lib/releases/tag/v3.0.0>) | The third correction in 2024 |
| Deployed fork based on v0.1.6 | Predated all three corrections |

<br>

The upstream [v2.0.0 release notes](<https://github.com/bnb-chain/tss-lib/releases/tag/v2.0.0>) explicitly recommended upgrading participants and their wallets because of the security updates.
[Fireblocks' 2023 research](<https://www.fireblocks.com/blog/gg18-and-gg20-paillier-key-vulnerability-technical-report>) had also described the malformed-Paillier-key vulnerability class.

According to the post-mortem, an internal security review considered the weaknesses individually insufficient to justify an emergency upgrade.
The team re-examined the known BitForge and TSSHOCK attacks in late 2025 and judged them inapplicable to its production library.
It prioritised migration to a different signing scheme.
Previous audits had missed the combined attack path.

**The distinction matters: known weaknesses had been reviewed and upstream fixes existed, while the practical combination had escaped that assessment.**
Maintaining a fork requires a continuing process for evaluating and incorporating upstream security corrections.
Planning a replacement leaves the deployed implementation responsible for protecting the assets until migration is complete.

#### Signing Failures as an Early Warning

The attacker caused **864 failed signing rounds over approximately two and a half days**.
The [post-mortem](<https://blog.thorchain.org/thorchain-exploit-report-2>) says failures looked ordinary individually, but their concentration around one validator could have supplied an early warning.
Monitoring that pattern was a missing operational defence.

Once the complete key had leaked, pausing the protocol could not prevent its use directly on an external chain.
The read-back could detect missing funds after the transfer; prevention also required visibility into the signing process before that point.

#### Could Faster Rotation Have Prevented the Attack?

The leakage accumulated against one vault key.
Replacing that key and moving its funds before enough information escaped could have interrupted the observed attack.
**Rotation is therefore a useful additional defence against attacks that need repeated interactions with the same key.**

The two-and-a-half-day attack duration nevertheless establishes no safe rotation interval.
The [technical analysis](<https://blog.thorchain.org/thorchain-exploit-report-3>) estimates around **16 signing interactions to extract a peer's share**, with committee selection affecting how many interactions were needed overall.
The attacker induced failures to obtain retries.
Useful signing interactions, rather than elapsed time alone, determined the opportunity to recover the key.

The old vault also remains exposed until its funds have actually migrated.
Frequent rotation requires distributed key generation, external-chain transfers, fees, and confirmation time, and migration can itself become stuck.
A nominal three-day churn schedule consequently provides no guaranteed upper bound on a funded key's lifetime.
Correcting the leakage addresses the underlying vulnerability; rotation and monitoring add further protection.

#### Later Incidents and Repeated Rotation Delays

The [November network report](<https://blog.thorchain.org/state-of-the-network-november-2026>) documents further interruptions.
A one-block Ethereum reorganisation on **31 October** prompted a precautionary pause lasting two days.
On **10 November**, an exploit of the FIN trading contract in [Rujira](<https://rujira.network/>), the smart-contract application layer, led to an app-layer halt that remained in place at month end.

Routine maintenance also encountered cross-chain dependencies.
A [14 November operator discussion](<https://blog.thorchain.org/thorchain-needs-a-churn-for-xmr-and-base-limit-orders-could-cut-slippage-by-up-to-20-bps>) describes a stuck Base refund and oversized Bitcoin transaction memos preventing progress on churn.
Rotating custody required the outstanding transfers and migration machinery to work.

The [month-end account](<https://blog.thorchain.org/state-of-the-network-november-2026>) records churns on **18 and 21 November**, the first since 11 October, followed by another pause.
It also records a pause on new bonding while a bug awaited the planned v3.22 fix.
These reports show that software defects and unfinished cross-chain work can interrupt the normal rotation cycle.

> **With churn paused, existing vault committees continue to hold custody while the normal periodic replacement of keys and membership is delayed.**

#### What the Post-Incident Liquidity Figures Show

The [Q2 2026 report](<https://blog.thorchain.org/thorchain-quarterly-report-q2-2026>) and [Q3 2026 report](<https://blog.thorchain.org/thorchain-quarterly-report-q3-2026>) record a contraction followed by a recovery in reported liquidity.

| Reporting period | Reported starting liquidity | Reported ending liquidity |
| --- | --- | --- |
| Q2 2026, including the May exploit | USD 66.82 million | USD 48.93 million |
| Q3 2026, after the trading restart | USD 54.58 million | USD 89.82 million |

<br>

These are the figures as published; the Q2 ending and Q3 starting values differ.
They should not be treated as one reconciled series of deposits and withdrawals.

Dollar-denominated liquidity changes with asset prices, accounting adjustments, and capital flows.
Protocol-owned liquidity also contributes to pool depth.
To establish whether private providers are leaving, we would need to separate their asset-denominated deposits and withdrawals from those other effects.
The figures establish neither continuous abandonment after the exploit nor adequate compensation for the providers who stayed.

### What This Control Buys and Where Coordination Remains

**The same protocol decides what should be paid and controls the vault machinery capable of paying it.**
That is the architectural attraction behind bringing both ends under one system.
It can coordinate inventory, reserve funds for outgoing work, and track payment obligations within its own agreed state.

The source deposit, internal exchange, and destination payment still occupy separate logs.
Each has its own completion point.
After a trade commits internally, an outstanding payout requires continued progress in signing and on the destination chain.
The documented [delay stages](<https://dev.thorchain.org/concepts/delays.html>) distinguish observation, confirmation policies, outbound scheduling, and external-chain confirmation.

**This is a non-atomic cross-chain exchange with threshold-controlled custody.**
After the incoming transfer, both the intended payout and any refund depend on the protocol's custody and execution machinery.
The user has no independent timelocked refund path of the kind described in the HTLC section.
Bringing the vaults under one protocol makes the workflow easier to coordinate, while leaving those custody and recovery dependencies in place.

The [security mechanisms](<https://docs.thorchain.org/technical-documentation/technical-deep-dive/security>) include comparing recorded vault balances with the balances observed on external chains.
Discrepancies can trigger a halt for the affected chain, connecting directly to our PLC example of desired state, read-back, and an unresolved difference requiring attention.
The [transaction tracker](<https://track.thorchain.org/>) provides a view of inbound and outbound progress.

Latency and throughput remain design constraints.
Large requests can use [streaming swaps](<https://docs.thorchain.org/liquidity>) that divide execution into several trades over time, allowing arbitrage between them and trading execution time against pricing.
The single-trade walkthrough above describes one execution within that broader range of behaviour.

The **"eats all"** tendency consequently moves the coordination work into a larger protocol boundary.
Supporting another blockchain adds observation, transaction construction, fee handling, finality rules, signing requirements, and recovery behaviour to that system's responsibilities.
Its operation depends on the capacity and availability of those components and the external networks they serve.

### Other Systems Following the Same Model

Two other protocols combine their own agreed ledger, trading machinery, external-chain observations, and threshold-controlled vaults in a similar way.

#### [Maya Protocol](<https://docs.mayaprotocol.com/>)

This is a **fork of [THORChain](<https://thorchain.org/>)**, running an independent Cosmos SDK blockchain with its own validators and liquidity.
[CACAO](<https://docs.mayaprotocol.com/introduction/readme/cacao>) takes the common pool and security role played by RUNE.
A BTC-to-ETH exchange follows `BTC → CACAO → ETH`: validators recognise the deposit, update pool accounting, and jointly authorise the native-asset payout.
The [token economics](<https://docs.mayaprotocol.com/introduction/readme/cacao>) also include a separate MAYA revenue-sharing token; supported chains, liquidity, and operational decisions are independent.

#### [Chainflip](<https://docs.chainflip.io/protocol/protocol-overview>)

Its validators likewise observe deposits and control native-asset vaults through threshold signatures, while its own **Substrate-based State Chain** records balances and executes trades.
The principal trading difference is its [Just-in-Time AMM](<https://docs.chainflip.io/protocol/just-in-time-amm-protocol>): liquidity providers can compete for incoming swaps by updating concentrated liquidity and limit orders.
[USDC-denominated pools](<https://docs.chainflip.io/protocol/usdusdc-denominated-pools>) provide routes such as `BTC → USDC → ETH`, while [FLIP](<https://docs.chainflip.io/validators/validator-auctions-bonds-and-rewards>) is used for validator staking.

Both retain the same separation between the external deposit, internal exchange, and destination payout, with custody and completion dependent on their respective protocols.

## The Role of Wallets

[THORWallet](<https://www.thorwallet.org/>), with its integration of [THORChain](<https://thorchain.org/>), brings another part of the exchange into focus: the wallet itself.
Its [integrated swap facilities](<https://www.thorwallet.org/help/swap-routes-compared>) combine managing assets with comparing quotes and arranging exchanges through several protocols.

At first glance, a swap seems independent of the wallets: one wallet pays, and another receives.
Our [BasicSwap](<https://basicswapdex.com/docs/about/under-the-hood>) example shows why there can be more to it.
The wallets and their swap software must agree on precise terms, construct conditional transactions, exchange protocol messages, monitor the chains, and carry out claims or recovery.
For HTLC and adaptor-signature swaps, they participate in the protocol that links the payments.
Supporting ordinary transfers on both chains supplies only part of that functionality.

The role depends on the exchange mechanism.
With a [THORChain](<https://docs.thorchain.org/native-cross-chain-swaps>) route, the wallet can send the incoming payment and specify the receiving address, while the protocol's vault machinery performs the payout.
A wallet such as [THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) also helps compare the available routes, expected output, fees, and execution times.
The chosen route still determines custody and recovery guarantees; a useful interface makes those differences visible.

I used to judge a wallet mainly by the chains it supported and its ability to handle assets such as ERC-20 tokens on those chains.
I have also come to value **how easily and safely it helps me exchange between assets**.
Finding a route, preparing the right transactions, and helping me understand their guarantees are valuable capabilities in their own right.
The wallet becomes part of making the whole exchange usable.

### Wallets as a Guide to the Swap Ecosystem

Swap-centred wallets also provide a useful way to **discover the exchange ecosystem**.
I started by investigating [THORChain](<https://thorchain.org/>), followed the connection to [THORWallet](<https://www.thorwallet.org/>), and found its [list of swap routes](<https://www.thorwallet.org/help/swap-routes-compared>).
That brought [Maya](<https://docs.mayaprotocol.com/>), [Chainflip](<https://docs.chainflip.io/protocol/protocol-overview>), and [NEAR Intents](<https://docs.near-intents.org/>) into the same comparison.
Familiar names such as [Jupiter](<https://jup.ag/>) also appear there, connecting this investigation with our earlier Solana swaps.

The publishing experiments supplied other examples:

| Wallet or entry point | What it helped us discover |
| --- | --- |
| [Zelcore](<https://zelcore.io/>) | In the [Flux funding walkthrough](<../publishing-flux-basics/#compare-the-direct-swap-with-cow>), its swap menu exposed [ChangeHero](<https://changehero.io/>) as a direct ETH-to-native-FLUX route. I compared the offers and completed that conversion. Its [provider list](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) gives us further services and routers to investigate. |
| [Edge Wallet](<https://edge.app/>) | Our [Arweave research](<../publishing-arweave-ario-basics/#similar-swap-interfaces-can-hide-different-trust-models>) identified its [NYM swap integration](<https://edge.app/blog/company-news/introducing-nym-token-support-how-to-store-and-use-nym/>), with liquidity supplied by Nym. The wallet integration exposed another way to acquire native NYM. |
| [Bison Wallet / DCRDEX](<https://dex.decred.org/>) and [Gleec's Komodo wallet technology](<https://gleec.com/komodo/wallet/>) | The [atomic-swap research in the Arweave article](<../publishing-arweave-ario-basics/#atomic-swaps-can-also-cross-chains>) introduced wallets built around cross-chain atomic settlement. Here, exploring the wallet also leads directly to the exchange protocol it implements. |

<br>

This gives us a practical starting point even when we do not yet know the names of the relevant protocols.
We can inspect the routes offered for an asset pair, compare quotes, and follow the provider names into their documentation.
The next questions then follow: who controls the deposited funds, how the payout is authorised, and how an interrupted exchange recovers.
A wallet's swap menu can therefore serve as a map of the available exchange mechanisms as well as a convenient way to use them.

## [NEAR Intents](<https://docs.near-intents.org/>) - Shared Settlement, Independent Market Makers

Like [Osmosis](<https://app.osmosis.zone/>), this system brings asset representations into one ledger, where trading can use local transaction guarantees.
Like the [native-asset exchanges described above](#following-a-swap-from-deposit-to-payout), it connects payments on otherwise independent blockchains.
Here, competing market makers supply prices and inventory, while bridges handle the external assets.
**Trading, settlement, and cross-chain custody are separate responsibilities.**

| Component | Responsibility |
| --- | --- |
| [Verifier](<https://docs.near-intents.org/integration/verifier-contract/introduction>) | The `intents.near` smart contract on NEAR records balances and settles matched instructions. |
| [Solvers](<https://docs.near-intents.org/integration/market-makers/introduction>) | Independent market makers supply liquidity and competing quotes. |
| [Bridges](<https://docs.near-intents.org/integration/bridging/overview>) | Connect external deposits and payouts with the settlement ledger. |
| [1Click](<https://docs.near-intents.org/integration/distribution-channels/1click-api/about-1click-api>) | Arranges quoting, routing, execution tracking, and refund handling for applications and wallets. |

<br>

### Solvers Choose Their Own Prices and Exposure

Each [solver](<https://docs.near-intents.org/integration/market-makers/introduction>) decides which requests to fill and what price to offer.
It can account for its inventory, market prices, hedging opportunities, bridge costs, and desired margin.
It maintains its own balances and can rebalance through other venues.
There is no mandatory RUNE-like intermediary for every trade.

I find this attractive from the liquidity provider's perspective: **each market maker can adapt its pricing to the risks it chooses to bear**.
Its capital follows its own trading decisions, instead of automatically participating in a common pool's pricing curve.
This also recalls the [active market-making model](#chainflip) we encountered earlier.

The independence concerns inventory and pricing; solvers still depend on the settlement contract and the bridges they use.
The [solver terms](<https://docs.near-intents.org/integration/market-makers/solver-terms-of-use>) place market, inventory, hedging, and settlement risks with the solver.
The [financial-viability question](#financial-viability-and-continued-operation) remains: enough market makers must find quoting and filling trades worthwhile for competitive liquidity to continue.

### Following One BTC-to-ETH Exchange

Consider a route that uses the Verifier.
An **intent** expresses authorised changes under specified conditions, connecting to our earlier discussion of [recording what should happen](#intent,-decision,-and-completion).
The user seeks the agreed output, and a solver supplies matching terms.

1. **Obtain a quote.** A wallet or [1Click](<https://docs.near-intents.org/integration/distribution-channels/1click-api/about-1click-api>) obtains competing offers and prepares the chosen exchange.
2. **Deposit BTC.** The user pays a bridge deposit address on Bitcoin. Once processed, a corresponding BTC-backed balance is credited in the settlement system.
3. **Exchange balances locally.** The solver supplies an ETH-backed balance it already holds. Matched instructions exchange the two balances atomically inside the Verifier.
4. **Withdraw ETH.** The bridge associated with the acquired ETH representation pays native ETH to the destination address on Ethereum.

The native coins can remain in their respective bridge vaults during the local trade.
The solver can keep inventory between trades, replenishing or redeeming balances when needed.

> This describes the Verifier-based route. The [1Click service terms](<https://docs.near-intents.org/security-compliance/terms-of-service>) also allow some routes to execute through third-party components outside that protocol.

### Bridges Connect the Settlement Ledger to Other Chains

The [bridge integrations](<https://docs.near-intents.org/integration/bridging/overview>) include [Omni Bridge](<https://docs.near-intents.org/integration/bridging/overview#omni-bridge>), [PoA Bridge](<https://docs.near-intents.org/integration/bridging/overview#poa-bridge>), and [HOT Bridge](<https://docs.near-intents.org/integration/bridging/overview#hot-bridge>), with different chain coverage and trust models.
As in our [earlier example](#different-bridges-for-pay-in-and-pay-out), the incoming and outgoing payments can use different bridges.

The Verifier identifies the balances by their token identifiers.
Two representations labelled BTC can have different backing and redemption paths.
Trading between distinct token identifiers needs corresponding liquidity; sharing a ticker does not make them the same balance.
This is the same issue we encountered with [different bridge versions on Osmosis](#asset-names,-bridge-versions,-and-alloyed-tokens).

Separate components can also share an operator: the [service terms](<https://docs.near-intents.org/security-compliance/terms-of-service>) identify Intents Technology as operating both 1Click and the PoA Bridge.

#### Can the Same Bridges Serve Osmosis and NEAR Intents?

A bridge can serve several settlement systems if it provides the appropriate connections.
Its custody and verification machinery can expose different interfaces to each one.

[Osmosis](<https://docs.osmosis.zone/integrate/channels/>) normally receives external assets over IBC.
A bridge can issue its asset representation on an IBC-connected chain, which then transfers it to Osmosis.
The bridge itself need not implement IBC at every endpoint.
A bridge serving NEAR could add such a connection; its existing NEAR integration does not automatically provide one.

Conversely, a bridge serving Osmosis could add a NEAR endpoint that issues a NEAR-compatible token.
The [Verifier accepts NEP-141 fungible tokens and NEP-245 multi-tokens](<https://docs.near-intents.org/integration/verifier-contract/deposits-and-withdrawals/deposits>), so this approach would not require IBC on NEAR.
Solvers would still need to recognise the representation and provide quotes and liquidity, with a functioning redemption path.

An IBC connection to NEAR offers another possible route for Cosmos-side representations.
[Octopus Network's NEAR-IBC implementation](<https://github.com/octopus-network/near-ibc>) already implements IBC and ICS-20 through NEAR smart contracts.
We have not verified a currently operational Osmosis-NEAR route for the assets discussed here.
Such a route also needs deployed connections, working relayers, and support for the particular assets.

> There is already overlap between these ecosystems: [HOT documents its Gonka integration](<https://hot-labs.org/chains/gonka>), including NEAR Intents support.
> [Gonka is a Cosmos SDK chain](<https://hot-labs.org/blog/what-is-gonka-ai-decentralized-network-for-ai-computations>).
> Supporting one Cosmos chain does not automatically make every asset on Osmosis available through that bridge.

Transporting a bridge-issued representation through IBC leaves its backing and redemption dependent on the original bridge.

### Atomic Settlement and Outstanding Payouts

The [Verifier's matched balance changes](<https://docs.near-intents.org/integration/verifier-contract/intent-types-and-execution#token_diff>) commit together.
The source deposit and destination payout remain separate transactions, just as in our [earlier cross-system model](#the-cross-system-work-remains-at-the-edges).
An ETH withdrawal failure therefore does not undo an already completed exchange of the two backed balances.

Recovery depends on the failed stage and bridge.
For example, the documented [Bitcoin deposit-refund procedure](<https://docs.near-intents.org/integration/bridging/btc-deposit-refund>) applies to deposits that never finalised on NEAR.
It involves a contract request, a timelock, and MPC signing of the Bitcoin refund.
It still needs that signing infrastructure to function, unlike an independently spendable HTLC refund path on Bitcoin.

The [solver terms](<https://docs.near-intents.org/integration/market-makers/solver-terms-of-use>) also describe governance powers to pause or upgrade the Verifier and affect balances held there.
Independent pricing consequently coexists with shared settlement, governance, and bridge dependencies.
A completed ledger trade can leave an outstanding external payout, which must be tracked and recovered under the relevant bridge's rules.

## An HTLC Safety Net Around a Swap Facility

The [conditional-escrow mechanism](#cross-chain-atomic-swaps-through-conditional-escrow) can also protect an exchange with a swap facility.
The facility supplies a quote and manages its inventory, while both native-chain payments remain subject to linked spending conditions.
**The user wants either the agreed output or an independently exercisable refund of the input.**

Two HTLCs linked by one secret, with staggered refund deadlines, can provide this protection for compatible asset pairs.
The link is the shared secret; nesting contracts inside one another is unnecessary.

### Link the Pay-In and Pay-Out

For a BTC-to-ETH exchange:

1. **The wallet generates a secret** and shares only its hash with the facility.
2. **The user locks BTC on Bitcoin.** The facility can claim it using the secret; the user's refund path becomes available after the longer timeout.
3. **The facility verifies that lock and locks the agreed ETH on Ethereum**, payable to the user under the same hash, with an earlier refund deadline.
4. **The wallet verifies the ETH escrow**, including the amount, recipient, hash, timing, and sufficient confirmation. It then claims the ETH, revealing the secret.
5. **The facility observes the secret and claims the BTC**, using the remaining time before the user's refund path opens.

If the facility never supplies a valid ETH escrow, the wallet keeps the secret private and can recover the BTC after the timeout.
If neither side claims, each can recover its own locked funds.
The [same atomic-swap principle](#linking-two-escrows-with-one-secret) applies whether the counterparty is another individual or a facility controlling threshold-signed vaults.

### What the Facility and Wallet Must Support

**The input must remain conditionally locked until the output is secured.**
An unconditional deposit into an ordinary vault gives up this independent refund path.
The documented [THORChain swap flow](<https://dev.thorchain.org/swap-guide/quickstart-guide.html>) uses vault deposits followed by threshold-signed payouts.
Adding this safety net would require support for observing and claiming incoming HTLCs, funding outgoing HTLCs, and accounting for pending swaps and cancellations.

Alternatively, an independent market maker could offer the outer atomic swap and use [THORChain](<https://thorchain.org/>) for its own trading or inventory management.
That market maker would bear the underlying facility's execution risk.
It could not spend the user's conditionally locked input in an ordinary swap while preserving the user's independent right to recover it.

There is a capital cost: **the counterparty must fund the output before obtaining unconditional access to the input**.
Its quoted price must account for that reservation, possible cancellations, and the risks of managing inventory.
The protection concerns this particular exchange; capital already held in ordinary liquidity pools or vaults retains its existing custody exposure.

With protocol support, a wallet such as [THORWallet](<https://www.thorwallet.org/>) could make the process convenient.
It could preserve the secret, construct the transactions, verify both escrows against the chains, monitor deadlines, and submit claims or refunds.
This extends [the wallet's role in settlement](#the-role-of-wallets); a wallet interface alone cannot impose these spending conditions on a facility.

> The [timing and recovery assumptions discussed earlier](#recovery-is-part-of-the-original-agreement) still apply: compatible chain primitives, correct scripts or contracts, suitable confirmation margins, and timely transaction inclusion.
> A refund requires the relevant chain to progress and the necessary transaction to be submitted.
> Recovery returns the escrowed input through the agreed spending path; it does not erase transaction history, fees, or waiting time.

### [Garden](<https://docs.garden.finance/docs/home/about>): Solvers with HTLC Settlement

This combination already has a concrete implementation to investigate.
[Garden](<https://docs.garden.finance/docs/home/about>) describes a network of competing solvers that fill cross-chain swap requests, with settlement through HTLCs.
Its [settlement overview](<https://docs.garden.finance/docs/contracts/overview>) links the source and destination escrows through the same secret.

The [Bitcoin implementation](<https://docs.garden.finance/docs/contracts/bitcoin>) uses scripts with claim, timed refund, and cooperative cancellation paths.
Its [EVM contracts](<https://docs.garden.finance/docs/contracts/evm>) support native ETH and ERC-20 tokens under corresponding hash-and-time conditions.
Early cancellation requires the other party's cooperation; the timed refund path supplies recovery when that cooperation is unavailable.

Here, solvers provide pricing and liquidity, while the native chains enforce the conditional exchange.
That makes the model relevant to wallet-integrated swaps: convenient quoting can coexist with a refund path enforced outside the swap facility's internal ledger.
This describes the documented design; we have not tested a swap through the service here.

## An Overview of the Swap Facilities We Encountered

The publishing experiments and their accompanying research introduced many more names than we needed for the actual funding transactions.
This directory brings those facilities together, including candidates investigated for Arweave, Swarm, Flux, and Filecoin but never used in a walkthrough.
The descriptions refer back to the mechanisms developed above.

| Mechanism | What connects payment and receipt? |
| --- | --- |
| Trading within one chain | The chain executes the exchange atomically. |
| Trading backed balances in a shared ledger | Local settlement exchanges the representations; deposits, redemption, and backing have their own dependencies. |
| Native-asset vault protocols | The protocol coordinates trading and authorises external payouts through its custody machinery. |
| Cross-chain atomic swaps | Linked escrows or related cryptographic constructions provide conditional claims and recovery paths. |
| Route aggregators | The selected swaps, bridges, or solvers determine completion and recovery. |
| Deposit-based exchange services | The provider receives the input and subsequently pays the output under its service terms. |

<br>

One brand can offer several of these mechanisms.
Wallet notes below distinguish a built-in provider from a website we connect a wallet to for signing.

### [Jupiter](<https://jup.ag/>): Solana Liquidity Aggregation

It searches Solana pools and market-maker quotes and arranges execution, as in our [SOL-to-ARIO purchase](<../publishing-arweave-ario-basics/#acquire-the-required-ario>).
The [same-chain settlement](#jupiter-finds-a-route;-solana-executes-it) supplies the atomicity; a separately offered bridge route has additional dependencies.
We used its website with [Phantom](<https://phantom.com/>); [Cake Wallet](<https://docs.cakewallet.com/features/basic/swap>) and [THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) also list it as a built-in provider.

### [Raydium](<https://docs.raydium.io/>): Solana Trading Pools

Its automated market makers hold liquidity in on-chain pools, including constant-product and concentrated-liquidity designs.
This makes it a trading venue that an aggregator such as [Jupiter](<https://jup.ag/>) can use.
Wallets sign Solana transactions against those programs; the pool exchange stays within Solana's transaction boundary.

### [Uniswap](<https://developers.uniswap.org/docs/get-started/concepts/traders/swaps>): EVM Trading Pools and Additional Execution Modes

The pool-based protocol exchanges assets through smart contracts on the selected chain, with liquidity supplied by pool participants.
Like [Raydium](<https://docs.raydium.io/>) on Solana, it is an **automated market maker**: traders exchange against pool reserves, with the execution price calculated by the pool's rules.
Here, the contracts execute on Ethereum or another supported EVM chain, and the input and output transfers settle together in one transaction on that chain.
For example, exchanging USDC for DAI on Ethereum leaves the received DAI on Ethereum; moving it to Gnosis requires an additional cross-chain mechanism.
[Uniswap Wallet](<https://support.uniswap.org/hc/en-us/articles/11306054635277-How-to-swap-tokens-using-the-Uniswap-Wallet>) integrates swaps; its [UniswapX mode](<https://support.uniswap.org/hc/en-us/articles/29769330885005-How-to-swap-on-UniswapX-using-the-Uniswap-Wallet>) instead uses competing fillers, and its bridge function introduces cross-chain settlement.

### [Sushi](<https://www.sushi.com/>): Local Trading, Including Filecoin

It offers the same broad AMM service as [Uniswap](<https://developers.uniswap.org/docs/get-started/concepts/traders/swaps>): liquidity providers fund pools, and smart contracts execute trades against those reserves on the selected chain.
The two protocols have separate contracts, pool liquidity, and interfaces.
Its [Filecoin deployment](<https://www.sushi.com/blog/sushi-is-live-on-filecoin>) provides AMM pools on Filecoin's EVM.

[Uniswap's deployment registry](<https://developers.uniswap.org/deployments>) also lists v3 contracts on Filecoin, including a pool factory and swap router.
However, its [Trading API's supported-chain list](<https://developers.uniswap.org/docs/trading/swapping-api/supported-chains>) does currently not include Filecoin.
**Contract deployment, support in an interface or API, and sufficient liquidity for a particular pair are separate questions.**
The deployed contracts alone do not establish an executable USDFC-to-FIL route through that API.

For our [Filecoin funding experiment](<../publishing-flux-basics/#get-enough-fil-to-complete-setup>), we therefore used [Sushi](<https://www.sushi.com/>) with [MetaMask](<https://metamask.io/>), and the USDFC-to-native-FIL exchange actually worked.
The spending approval and the subsequent atomic swap were separate transactions.
Its cross-chain interface, [SushiXSwap](#sushixswap:-cross-chain-routing-through-li.fi), uses the different settlement model described next.

### [SushiXSwap](<https://www.sushi.com/faq/product/SushiXSwap/sushixswap-faq>): Cross-Chain Routing Through LI.FI

This interface uses [LI.FI](<https://li.fi/>) to assemble routes across exchanges, bridges, and execution providers.
It therefore belongs to the same aggregation family as [Jumper](<https://jumper.exchange/>).
A route can combine:

```text
source-chain swap → bridge transfer → destination-chain swap
```

The [published FAQ](<https://www.sushi.com/faq/product/SushiXSwap/sushixswap-faq>) describes selecting providers and comparing routes by speed or the amount received.
Trading and transfer steps can be supplied by other protocols, including providers such as [Across](<https://across.to/>).
Users connect an EVM wallet to Sushi's web interface to authorise the prepared transactions.

**The selected route determines custody, completion, and recovery.**
Atomic execution of an individual chain transaction does not make the whole journey atomic across chains.
As [LI.FI's partial-completion documentation](<https://docs.li.fi/agents/workflows/partial-completion>) explains, a bridge transfer can succeed while the destination swap fails.
The user then receives an intermediate asset on the destination chain, and completing the intended conversion requires further action.
The successful source transaction remains committed.

> **Local trading support and cross-chain routing support are separate.**
> Currently, Filecoin is absent from the FAQ's published cross-chain network list.

### [CoW Swap](<https://swap.cow.fi/>): Solver Competition and Batch Settlement

Users authorise trade conditions; competing solvers match orders or use external liquidity, and an on-chain settlement enforces the accepted exchange.
The Gnosis xDAI-to-xBZZ leg uses this [local transaction model](#the-same-property-in-other-facilities).
Its [cross-chain feature](<https://docs.cow.fi/cow-protocol/tutorials/cow-swap/swap-and-bridge>) adds a bridge after the source swap.
We connected [MetaMask](<https://metamask.io/>) and the [Zelcore extension](<https://zelcore.io/>); those were dApp connections.
Its [Safe Wallet integration](<https://docs.cow.fi/cow-protocol/tutorials/swap-in-safe-app>) also lets Safe apps embed the trading widget.

### [Zano Trade](<https://docs.zano.org/docs/use/zano-trade/>): Ionic Swaps Within Zano

An **Ionic Swap** is Zano's mechanism for exchanging assets through **one jointly constructed, confidential transaction on the Zano blockchain**.
Suppose Alice wants to exchange ZANO for a token Bob owns, also issued on Zano:

1. **Alice's wallet creates a proposal** specifying what she offers and what she expects in return. It contains her part of an incomplete transaction.
2. **Bob's wallet checks the terms** and, if he accepts, adds his contribution and authorisation to complete the transaction.
3. **The completed transaction is submitted to Zano.** Both payments become effective together, or neither does. The incomplete proposal alone does not transfer Alice's funds.

The [Ionic Swaps guide](<https://docs.zano.org/docs/build/confidential-assets/ionic-swaps/>) explains this construction.
**Both payments are governed by one chain's transaction rules.**
Unlike our [cross-chain HTLC example](#linking-two-escrows-with-one-secret), this does not need secret revelation and staggered refund timeouts to link transactions on two independent chains.

The parties agree on the price; the transaction mechanism enforces the exchange without requiring an AMM pool.
The site's coordinator matches orders and helps arrange the transaction, while the traders' wallets authorise settlement and retain control of the funds.
The [official wallets also support direct swaps](<https://docs.zano.org/docs/use/zano-trade/>), so using the site is optional.
The [Zano Companion](<https://docs.zano.org/docs/use/companion/>) connects the site to the desktop wallet and is integrated into Zano Mobile Wallet.

Settlement details, including asset types and amounts, remain confidential to the participants; information advertised in an offer is disclosed to its audience.
The mechanism exchanges **assets represented on Zano**.
A BTC-backed asset issued on Zano still has a separate backing mechanism; receiving it is different from receiving native Bitcoin.

### [RAILGUN-Integrated Wallets](<https://docs.railgun.org/wiki/learn/integrating-railgun/example-dex-swaps>): Private Access to DEX Trading

An adapter combines spending from a private balance, trading through an external DEX, and shielding the purchased tokens in one chain transaction.
This adds privacy around the user's balance while the external DEX interaction remains public.
The documentation names [Railway Wallet](<https://www.railway.xyz/>) and [Terminal Wallet](<https://terminal-wallet.com/>) as integrating [0x](<https://0x.org/>) routing for these swaps.

### [Osmosis](<https://app.osmosis.zone/>): IBC Arrivals and Local Exchange

Assets arrive as IBC-transferred balances and trade through pools on the Osmosis blockchain.
The trade is local; the [incoming and outgoing transfers](#osmosis:-cross-chain-transfers-and-local-swaps) remain separate operations, and bridge-backed assets retain their original bridge risks.
Its [getting-started guide](<https://docs.osmosis.zone/learn/get-started/>) supports wallet access through [Keplr](<https://www.keplr.app/>).

### [THORChain](<https://thorchain.org/>): Native-Asset Vaults and RUNE Pools

Its own consensus coordinates pool trading and native-chain vaults controlled through threshold signatures.
RUNE connects the trading pools; external deposit and payout remain separate transactions.
The [detailed discussion above](#taking-control-of-both-ends) covers custody, liquidity economics, and recovery.
[THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) integrates its standard and streaming routes.

### [Maya Protocol](<https://docs.mayaprotocol.com/>): A Related Vault-and-Pool Protocol

This fork follows the same broad architecture, with its own validator network, vaults, and CACAO-centred pools.
Its assets, liquidity, and security are separate from those of its ancestor.
See the [earlier comparison](#maya-protocol).
[THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) lists standard and streaming routes.

### [Chainflip](<https://docs.chainflip.io/protocol/protocol-overview>): Native Vaults with Active Market Making

Its State Chain coordinates threshold-controlled vaults and a Just-in-Time AMM, where liquidity providers actively compete for trades.
USDC-centred trading differs from the RUNE/CACAO pool model; native-chain deposit and payout still require protocol execution.
See the [comparison above](#chainflip).
Built-in providers include [THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) and [Cake Wallet](<https://docs.cakewallet.com/support/swap>).

### [NEAR Intents](<https://docs.near-intents.org/>): Independent Solvers and Shared Settlement

Solvers quote against their own inventory, the Verifier settles matched balances on NEAR, and bridges connect those balances to external deposits and payouts.
Atomic ledger settlement therefore coexists with [outstanding external-payment obligations](#atomic-settlement-and-outstanding-payouts).
Both [THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) and [Cake Wallet](<https://docs.cakewallet.com/support/swap>) integrate the system.

### [Permaswap](<https://permaswap.network/>) and [everPay](<https://docs.everpay.io/en/docs/guide/dive/overview>): From Backed Balances to Trading Agents

The [older interface](<https://app.permaswap.network/>) and the [newer application](<https://permaswap.network/>) represent different architectures.
The older design trades backed balances in a shared payment ledger; the newer application targets programmable trading agents using [FusionFi Protocol](<https://ffp.gitbook.io/fusionfi>) and [HyMatrix](<https://docs.hymatrix.com/docs/concepts/hymatrix/>).
The distinction matters for custody, Arweave's role, and whether a route is currently usable.

#### The Older Shared-Ledger Design

The older design follows the same broad pattern as [Osmosis](#osmosis:-cross-chain-transfers-and-local-swaps): **bring representations of external assets into one settlement system, then exchange them atomically there**.
On that blockchain, incoming assets commonly take the form of **ICS-20 IBC vouchers**.
Here, the corresponding "receipts" are backed account balances in [everPay](<https://docs.everpay.io/en/docs/guide/dive/overview>).
[Permaswap](<https://paragraph.com/@permaswap/permaswap-network-whitepaper>) supplies the trading function, while that ledger supplies the common accounting and settlement domain.

| Role | [Osmosis](<https://app.osmosis.zone/>) | [Permaswap](<https://app.permaswap.network/explore>) / [everPay](<https://docs.everpay.io/en/docs/guide/dive/overview>) |
| --- | --- | --- |
| Represent external assets | Incoming assets commonly represented as ICS-20 IBC vouchers | Backed ledger balances |
| Arrange prices and liquidity | On-chain trading pools | Routers collect liquidity-provider quotes |
| Execute the atomic exchange | A transaction on its blockchain | A bundle transaction within the settlement ledger |
| Execute and verify accounting rules | The blockchain's validators execute its state transitions | Off-chain execution, with independent replay of records stored on Arweave |

<br>

**In both designs, the trade becomes a local transaction again.**
Transfers into and out of that common domain, and release of any native backing assets, retain their own completion and recovery requirements.

#### Why AR and Arweave Appear Here

**AR is Arweave's native coin**, used to pay for transactions and storage on that network.
We encountered this route while investigating alternatives for acquiring native AR in the [Arweave publishing experiment](<../publishing-arweave-ario-basics/>), with [Wander](<https://www.wander.app/>) as the receiving wallet.

Arweave has two distinct roles in this design:

* **An asset's home chain.** Native AR held on Arweave backs AR-denominated balances in the settlement ledger.
* **The transaction-log store.** Arweave also stores the ordered records used to reconstruct that ledger, including operations involving assets backed on other chains, such as ETH on Ethereum.

Storing the transaction records on Arweave does not move the backing ETH off Ethereum.

#### How the Settlement Ledger Works

The [deposit documentation](<https://docs.everpay.io/en/docs/guide/dive/deposit>) describes sending native-chain assets to custody addresses and receiving corresponding balances in the payment system.
For example, depositing ETH into its Ethereum custody contract credits an ETH-backed ledger balance.
Depositing native AR into its Arweave custody account credits an AR-backed balance.
Users sign instructions to transfer or exchange those balances.

According to the [system overview](<https://docs.everpay.io/en/docs/guide/dive/overview>), a coordinator checks operations, orders them, and publishes them in batches on Arweave.
The accounting rules execute off-chain.
Independent **detectors** read the published records and apply the same rules to reconstruct balances.
This returns to our [ordered-operation model](#order-and-agreement): replay the agreed log to reproduce the state.
The coordinator's real-time view can include pending operations before their records have been published.

The [Permaswap design](<https://paragraph.com/@permaswap/permaswap-network-whitepaper>) adds routers and liquidity providers on top of this ledger.
Routers collect quotes; users and the relevant liquidity providers sign the proposed exchange.
An [everPay bundle](<https://docs.everpay.io/en/docs/guide/dive/bundle>) groups the exchange's internal transfers so that they succeed or roll back together.
That atomicity concerns ledger balances; native-chain deposits and withdrawals remain separate operations.

#### What Arweave Threshold-Signature Custody Means

The [backing arrangements](<https://docs.everpay.io/en/docs/guide/basic-info>) use multisignature contracts on Ethereum and threshold-signature custody on Arweave.
The asset managers are called **watchmen**.

For native AR, funds sit at an Arweave custody address whose signing authority is distributed among those managers.
A sufficient group must cooperate to produce the signature authorising an outgoing AR transaction.
This has the same purpose as the [threshold-controlled vaults discussed earlier](#shared-custody-through-threshold-signatures): distributing control of native funds among several parties.
It is the payment system's custody arrangement, separate from Arweave's own consensus mechanism.

The user holds the key authorising instructions against their ledger balance; the watchmen control release of the native backing assets.
For a [withdrawal](<https://docs.everpay.io/en/docs/guide/dive/withdraw>), the ledger records a reduction of the balance, and the custody machinery releases the corresponding native assets to the destination address.
**Being able to verify the transaction log does not itself let a user sign a withdrawal from the custody account.**

#### An Unverified Route from Ethereum to Native AR

In that older design, the acquisition route we investigated was:

```text
ETH on Ethereum
  → deposit into everPay's Ethereum custody contract
  → ETH-backed everPay balance
  → Permaswap exchange within everPay
  → AR-backed everPay balance
  → withdrawal of native AR on Arweave to Wander
```

[MetaMask](<https://metamask.io/>) can fund the Ethereum side, while the final payout goes to the Arweave receiving address.
The AR backing the purchased balance must already have been supplied; exchanging ledger balances does not create native AR.
We did not verify a live quote or complete this withdrawal route.

This resembles [shared-ledger trading followed by an external payout](#following-one-btc-to-eth-exchange).
A completed internal exchange can leave a withdrawal outstanding if the custody signers or native chain cannot complete it.

#### The Newer Application: Programmable Trading Agents

[FusionFi Protocol (FFP)](<https://ffp.gitbook.io/fusionfi>) defines interactions between **agents**: programs that manage assets and perform financial operations.
An agent can implement a liquidity pool, an order book, or an arbitrage strategy; the term does not necessarily mean an AI system.
The [AMM example](<https://ffp.gitbook.io/fusionfi/development/use-case/amm-agent>) creates an agent, deposits tokens, adds liquidity, and places orders that another agent can take.

The [published AO demonstration](<https://github.com/permadao/ffp-demo>) illustrates this model.
Its [settlement code](<https://github.com/permadao/ffp-demo/blob/develop/blueprints/basic.lua>) sends requests to a shared FFP settlement process.
Agents therefore still need a common mechanism for completing their exchanges.
The [client currently served by the newer site](<https://permaswap.network/assets/index-f723202f.js>) targets [HyMatrix](<https://docs.hymatrix.com/docs/concepts/hymatrix/>) services and identifies its protocol requests as FFP version 2.
The examples explain the agent model; they do not establish the current deployment's custody and withdrawal arrangements.
We cannot simply carry over the older watchmen model or assume that native-chain deposits and payouts become atomic.

##### Does This Still Use Arweave?

[HyMatrix's design](<https://docs.hymatrix.com/docs/concepts/log/>) separates execution from storage: nodes execute operations and produce logs that can be stored and replayed for verification.
Arweave remains a supported place to store those logs.
However, its [Chainkit module](<https://docs.hymatrix.com/docs/join-the-network/chainkit/>) is **optional and disabled by default**.
When enabled, it uploads node messages to Arweave and retrieves missing records from that storage.
We have not established whether the current application's nodes enable it.

The uploader pays Arweave storage fees in **AR**.
That use of AR is separate from offering native AR as a traded asset: recording activity on Arweave does not establish that users can buy AR and withdraw it to their own Arweave wallet.

#### Availability

The [older frontend](<https://app.permaswap.network/>) loaded, but its required [router endpoint](<https://router.permaswap.network/halo/info>) could not be resolved to a usable network address.
This explains the reported network errors without establishing that the underlying payment system has closed.
The [everPay information endpoint](<https://api.everpay.io/info>) still responded and reported an open, synchronised service; a successful information query does not verify trading or withdrawals.

The [newer frontend](<https://permaswap.network/>) also loaded, but its [pool-data endpoint](<https://api-ffpscan.permaswap.network/pools>) failed TLS certificate hostname validation.
We did not verify a working quote, swap, or native-AR withdrawal through either interface.
**The acquisition route above remains an architectural illustration, with current operational availability unverified.**

### [Bison Wallet / DCRDEX](<https://dex.decred.org/>): Order Matching and Atomic Settlement

A server matches orders and relays messages, while the traders' wallet software carries out [HTLC settlement](<https://github.com/decred/dcrdex/blob/master/spec/atomic.mediawiki>) on the native chains.
The matching server does not hold the traded funds.
The wallet is part of the protocol, including monitoring and recovery.
Its Zcash integration uses transparent swap transactions, as the [integration audit](<https://leastauthority.com/zcg-dcrdex-zcash-integration-final-audit-report/>) explains.

### [BasicSwap](<https://docs.basicswapdex.com/>): Peer-to-Peer Atomic Swaps

Its wallet software exchanges offers and protocol messages over peer-to-peer networks and settles directly between traders.
It supports both literal HTLCs and adaptor-signature constructions, including BTC-Monero swaps.
This is the [noticeboard-style model](#a-cryptocurrency-noticeboard-and-a-chat-between-strangers) implemented as a dedicated exchange client; pair compatibility and timely recovery remain part of the protocol.

### [Gleec's Komodo Wallet Technology](<https://gleec.com/komodo/wallet/>): Wallet-Integrated Atomic Swaps

Previously encountered as Komodo Wallet / AtomicDEX, this combines a wallet and exchange client using linked HTLCs or corresponding contract logic for supported chains.
It belongs with the direct atomic-swap implementations rather than ordinary deposit-and-payout services.
The wallet software manages the conditional transactions and their settlement or recovery.

### [Garden](<https://docs.garden.finance/docs/home/about>): Solvers with HTLC Settlement

Competing solvers supply quotes and liquidity, while native-chain HTLCs link the payments.
This is the [outer safety-net model](#an-htlc-safety-net-around-a-swap-facility) developed immediately above.
Its documentation lists integrations including [Phantom](<https://phantom.com/>) and [MetaMask](<https://metamask.io/>).
We reviewed the design, without executing a swap through it.

### [The Zano-BTC Example](<https://github.com/hyle-team/atomic_swap_example>): A Testnet Proof of Concept

This demonstrates shared-secret HTLCs across Bitcoin and Zano and supplied our [worked explanation](#linking-two-escrows-with-one-secret).
The published code explicitly targets test networks and requires further security and privacy work.
It establishes a construction to study, rather than an available production market or a verified wallet integration.

### [Zwap](<https://forum.zcashcommunity.com/t/zwap-trustless-shielded-atomic-swaps-for-zcash-early-access/55874>): A Shielded-Swap Claim Requiring Scrutiny

The early-access announcement claims Orchard-shielded Zcash swaps against ETH and USDC on Ethereum/Base using a cross-curve construction.
The same discussion contains unresolved objections about the claimed Zcash enforcement and reports of inaccessible services.
It remains a research lead here, without an established working route or verified wallet integration.

### [Skip Go](<https://docs.skip.build/go/general/getting-started>): Composing Transfers and Trades

It assembles routes from DEX trades and transports including IBC, CCTP, and other bridge protocols.
Our [Polygon-USDC-to-NYM example](#an-unverified-worked-example:-polygon-usdc-to-native-nym) illustrates this role.
Its [failure documentation](<https://docs.skip.build/go/advanced-transfer/handling-cross-chain-failure-cases>) explains recovery from partially completed routes.
[THORWallet](<https://www.thorwallet.org/help/swap-routes-compared>) lists Skip routes; Cosmos and EVM wallets sign their respective legs.

### [SpectreDAO's NYM Swap Interface](<https://explorer.nym.spectredao.net/swap>): A Skip-Based Frontend

This community interface, linked from [Nym's token page](<https://nym.com/token>), uses [Skip](<https://docs.skip.build/go/general/getting-started>) to compose routes into native NYM on Nyx.
Its guarantees follow the chosen DEX and transfer steps.
It is a convenient access point to those mechanisms, with wallet connections for the relevant source chain and destination.

### [LI.FI](<https://li.fi/>): DEX and Bridge Aggregation

It searches and composes underlying exchanges, bridges, and execution services for applications and wallets.
The resulting route may combine several commit points.
Its [partial-completion documentation](<https://docs.li.fi/agents/workflows/partial-completion>) explicitly covers receiving an intermediate bridged asset when a destination swap fails.
This is route construction and tracking, rather than one universal settlement guarantee.

### [Jumper](<https://jumper.exchange/>): An Interface to Aggregated Routes

Built on [LI.FI](<https://li.fi/>), it exposes route comparison and execution through a user-facing website.
We considered it for getting native xDAI onto Gnosis during the Swarm research.
It resembles [Skip Go](<https://go.skip.build/>) in composing underlying mechanisms.
A connected [MetaMask](<https://metamask.io/>) account signs the EVM transactions; the selected route determines cross-chain recovery.

### [Squid](<https://docs.squidrouter.com/additional-resources/architecture/faq>): Cross-Chain Execution and Funding

We encountered its embedded funding interface in the [Filecoin Pay experiment](<../publishing-flux-basics/#fund-storage-from-polygon>), using [MetaMask](<https://metamask.io/>).
It combines asset conversion, cross-chain movement, and destination contract calls, allowing a route to end in a deposit into an application.
Its documentation distinguishes the original Coral execution engine, using Axelar/LayerZero messaging, from Squid Intents and its market-maker quote auctions.
The product and route determine the settlement mechanism.

### [Across](<https://across.to/>): Relayers Front the Destination Funds

[Relayers](<https://legacy.docs.across.to/introduction/actors>) fulfil a user's request using their own destination-chain inventory and are reimbursed through the protocol's settlement machinery.
[Optimistic verification and UMA's oracle](<https://legacy.docs.across.to/introduction/security>) secure repayment accounting.
This separates fast user delivery from later settlement between infrastructure participants.
It appears in the [CoW cross-chain workflow](<https://docs.cow.fi/cow-protocol/tutorials/cow-swap/swap-and-bridge>); its recovery rules differ from HTLC secret revelation.

### [Bungee / Socket](<https://docs.socket.tech/about/what-is-socket>): Routing and Solver-Based Execution

This was another candidate in the Swarm funding research.
The stack connects bridge providers, DEX liquidity, and solver networks.
Its [Open Liquidity Marketplace design](<https://www.bungee.exchange/litepaper.pdf>) distinguishes inventory-funded fills, collateral-backed execution, and proof-based settlement.
Those choices determine the completion evidence and recovery mechanism; they are more specific than the generic label "cross-chain swap".

### [MetaMask Swaps](<https://metamask.io/swaps>): A Wallet's Own Aggregation Layer

The built-in interface collects quotes from exchanges and market makers and can arrange swaps or bridge routes across its supported networks.
The selected execution path supplies the guarantees.
In the Filecoin experiment, we instead used [Sushi](<https://www.sushi.com/>) through the wallet's signing interface: support for signing a chain and support for quoting it inside the wallet are separate capabilities.

### [ChangeHero](<https://changehero.io/>): Deposit, Exchange, and Payout

This was the provider behind our completed [ETH-to-native-FLUX conversion in Zelcore](<../publishing-flux-basics/#compare-the-direct-swap-with-cow>).
It receives the source payment, processes the conversion, and sends the output to the chosen address.
Completion and refunds depend on the service's execution and policies, rather than a user-controlled HTLC refund.
[Zelcore](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) integrates its offers.

### [ChangeNOW](<https://changenow.io/faq>): An Exchange Service Behind Wallet Interfaces

Its conventional exchange route follows the same deposit-and-payout model, with fixed or floating quotes and provider-managed completion and refunds.
The company also offers other products, so the selected service matters.
Both [Zelcore](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) and [Cake Wallet](<https://docs.cakewallet.com/support/swap>) list it.
We investigated it for native AR; an advertised asset listing alone did not establish an available quote.

### [Changelly](<https://changelly.com/faq/changelly/about/>): Several Products Under One Name

Its instant-exchange service receives a deposit, converts it through its liquidity arrangements, and sends the output.
Its [troubleshooting documentation](<https://changelly.com/faq/changelly/exchange-troubleshooting/>) describes holds, manual processing, and refunds.
The separate DeFi Swap aggregator and PRO exchange use different execution models.
[Zelcore](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) lists the provider; the relevant offer identifies which service is being used.

### [SimpleSwap](<https://simpleswap.io/crypto-to-crypto/sol-ar>): A Candidate for Native AR

We found its documented SOL-to-AR deposit-and-payout route while looking for an alternative way to fund an Arweave address.
Its internal liquidity sourcing can aggregate markets, while the user still sends a deposit and waits for a separate payout.
[Zelcore](<https://docs.zelcore.io/docs/guides/swaps-fees-and-limits/>) lists it among its providers.
This route was researched, without an executed native-AR swap in our walkthrough.

### [SwapSpace](<https://swapspace.co/faq>): Comparing Exchange Providers

It compares offers from independent exchange services and lets the user choose one.
For a deposit-based offer, the selected provider receives the funds and performs the exchange; the aggregator supplies comparison, tracking, and support coordination.
Its role resembles other quote aggregators, while the underlying custody can differ substantially.
We encountered it as another candidate for native AR delivery to [Wander](<https://www.wander.app/>).

### [Trocador](<https://trocador.app/en/about/>): Provider Comparison Inside a Wallet

It compares exchange offers and information such as provider reliability and identity-check risk.
For its deposit-based routes, users trade with the selected exchange; the aggregator does not control the deposited funds.
[Cake Wallet](<https://docs.cakewallet.com/support/swap>) integrates it, creating another aggregation layer between the wallet and the actual exchange provider.

### [Zelcore Fusion](<https://docs.zelcore.io/docs/guides/flux-fusion-bridge-guide/>): A Swap Interface and FLUX Conversion Routes

The name appears around both the wallet's provider-routed swap experience and conversions involving FLUX parallel assets.
Our [Flux discussion](<../publishing-flux-basics/#what-does-fusion-do?>) separates those roles.
A conversion between native FLUX and an issued parallel asset depends on its backing and release machinery; selecting an unrelated exchange provider introduces that provider's deposit-and-payout terms.
The integration is built into [Zelcore](<https://zelcore.io/>).

### [Nym's General Swap Service](<https://swap.nym.com/>): Acquire Native NYM

Its workflow accepts supported source assets and arranges a native-NYM payout, with deposit-confirmation, completion, and refund states.
We described that service-coordinated route in the [Arweave detour](<../publishing-arweave-ario-basics/#similar-swap-interfaces-can-hide-different-trust-models>).
[Edge Wallet](<https://edge.app/blog/company-news/introducing-nym-token-support-how-to-store-and-use-nym/>) integrates NYM swaps using Nym-provided liquidity.
The wallet integration does not itself establish an independently enforceable cross-chain refund path.

### [Nym's ZEC-to-NYM Swapper](<https://zcash-swapper.nym.com/swap>): Shielded Input, Native or ERC-20 Output

Its [announcement](<https://nym.com/blog/zec-nym-swapper>) describes paying with shielded Zcash and receiving either native NYM on Nyx or ERC-20 NYM on Ethereum.
This specialises the acquisition workflow around privacy at the input.
That privacy property is separate from atomic settlement: we have not established a bilateral HTLC recovery mechanism for this service.

### [The NYM-for-NYM Swapper](<https://nym.com/blog/nym-for-nym-swapper-app-bridges-native-and-erc20-token>): Bridging Representations

The 2024 walkthrough used Gravity Bridge to convert between Ethereum ERC-20 NYM and native NYM, with [MetaMask](<https://metamask.io/>) and [Keplr](<https://www.keplr.app/>).
Here, "swap" concerns moving between representations of the same asset through locking and redemption.
The guide documents the mechanism and wallet roles; current operation of that historical route needs separate verification.

> Other uses of the word appear in our [Arweave conversion detour](<../publishing-arweave-ario-basics/#detour:-converting-between-tokens,-chains,-and-payment-systems>), including payment-layer conversions and refreshing ecash proofs.
> Swarm's [SWAP protocol](<https://docs.ethswarm.org/docs/concepts/incentives/bandwidth-incentives/>) concerns bandwidth accounting between peers.
> The facilities above concern acquiring, exchanging, or moving assets for those systems.

## Conclusion

We started from first principles about consensus in distributed systems where blockchains give us another implementation of this model, with its own participation assumptions and finality rules.

Against that background, the many swap facilities fall into a few recognisable architectural patterns:

* **Exchange assets within one chain.** Our [Jupiter](<https://jup.ag/>) experience was straightforward because both assets were already under Solana's transaction rules.
* **Bring asset representations into a shared settlement domain.** [Osmosis](<https://app.osmosis.zone/>) combines [IBC](<https://ibcprotocol.dev/docs>) transfers with local trading; [NEAR Intents](<https://docs.near-intents.org/>) settles exchanges of bridged balances. Trading becomes local to the settlement domain, while transfers, backing, and redemption retain their own dependencies.
* **Bring native-asset vaults under one protocol.** [THORChain](<https://thorchain.org/>), [Maya](<https://docs.mayaprotocol.com/>), and [Chainflip](<https://docs.chainflip.io/protocol/protocol-overview>) coordinate trading and external payouts through shared custody machinery. Their control over both ends still leaves separate deposit, trade, and payout completion points.
* **Link conditional payments across chains.** HTLCs and related adaptor-signature constructions can connect claims and refunds without a conventional transaction manager. Compatible chain primitives, correct implementation, and timely recovery remain essential.

The broader [service overview](#an-overview-of-the-swap-facilities-we-encountered) shows how wallets, route aggregators, and deposit-based exchange services expose or combine these mechanisms.
A single interface can offer several architectures, and a single route can contain several commit points.
Wallets can help discover providers and compare offers; in some protocols, they also construct the conditional transactions and carry out recovery.
The selected route determines which guarantees the user receives.

The detailed protocol discussions also showed why architecture alone is insufficient.
Implementation failures, custody arrangements, operational visibility, and unavailable services affect whether an exchange completes and how it recovers.
Continued operation also needs enough income to retain liquidity and support the participants securing and operating the system.
Security, financial viability, response times, and throughput all matter to whether the design remains useful in practice.

For any proposed swap, we can now ask concrete questions: which asset and representation will arrive, who controls the funds at each stage, what evidence authorises the next step, and how can an unfinished exchange recover?
Following those questions through the complete route makes the differences behind the convenient word **"swap"** much easier to understand.
