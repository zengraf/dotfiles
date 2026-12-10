# BDD

A spec states what the system does in the words of the problem domain. A person who knows the domain and no code can read it. The same spec runs against each interface of the application through an adapter.

This skill is the reference for the outer loop: one failing spec at a time. The `tdd` skill is the reference for the inner loop below a failing spec.

See [examples.md](examples.md) for one scenario in every layer. See [bootstrap.md](bootstrap.md) when the project has no harness.

## The four layers

| Layer | Contains | Never contains |
|---|---|---|
| Spec | Calls to the DSL, in domain words | Selector, URL, HTTP verb, table name, wait, loop, branch |
| DSL | Actors, verbs, defaults, name aliases | Knowledge of a specific interface |
| Adapter | All knowledge of one interface: pages, routes, function calls, stubs, the test clock | Domain decisions, assertions about more than one verb |
| System | The application, started as production starts it | Test-only entry points |

A layer calls only the layer directly below it.

## No back door

A spec proves only what an actor can observe through a public interface of the system. Farley: "Interact with the System Under Test through public interfaces (no back-door access for tests)."

- Each check names who observes the result and where.
- The database, a storage layer, a log, and an internal object are not public interfaces. No adapter reads them for a check.
- If nobody observes the result, it is not behavior for a spec. Write a unit test.
- Rewrite the scenario until its last sentence starts with an actor. "The record has a keyboard press" has no actor. "The examiner sees the item marked Incorrect" has one.
- A channel that cannot observe the result is not a reason for a back door. Run the spec on a channel that can.

## Spec rules

- State what the system does. Do not state how. Write `member.borrows("Dune")`. Do not write a click or a request.
- Reader test: the least technical person who knows the domain can read the spec aloud and agree with it.
- Replacement test: replace the whole system with a person at a desk. The spec must still make sense.
- One scenario for each acceptance criterion. A scenario proves one behavior.
- Three to six DSL lines. A longer scenario hides a missing DSL verb or holds two behaviors.
- The title is a sentence about the system: "marks the loan overdue when the loan period ends".
- Blank lines split setup, action, and check. Do not write `given`, `when`, `then` namespaces or comments.
- Each spec creates the data it needs. No spec depends on data from a different spec or from a seed file.
- Do not write a spec for behavior that nobody asked for.
- No helper function in a spec file. A helper is a DSL verb in the wrong layer.

## DSL rules

- One object for each person: `member`, `librarian`. Each verb has one home.
- A thing that is not a person is a domain object, and only two kinds exist: time (`time.passes("15 days")`) and the stub of an external system (`payments.declines("Dave")`). They control the world around the system. They never check a result.
- A verb is a domain action in the third person: `borrows`, `returnsBook`.
- A verb names the action, not the gesture. Write `examiner.marksItem("Incorrect")`. Do not write `examiner.pressesKey("2")`. The key, the click, and the selector belong to the adapter.
- When the means is the behavior under test, give it as an option: `examiner.marksItem("Incorrect", { by: "keyboard" })`. The verb stays the same for each means.
- Verb test: change the interface from a screen to a voice command. The verb must still make sense.
- A check starts with `sees` or `has`: `seesLoanOverdue`, `hasFine`. Use `sees` for what the actor observes in the system, and `has` for a thing that the actor holds outside it (an email, a file). A check fails the spec with a message in domain words.
- Each verb takes a typed options object. Every field is optional and has a sensible default. A spec names only the detail that matters to its scenario.
- The DSL makes each named entity unique. The spec says `"Dave"`. The DSL creates `"Dave-8f3a"` and maps the alias. Specs then run in parallel and run again on a used system.
- No sleep in any layer. `wait(500)` hides a race, and the race returns on a slow machine. A verb returns when the adapter sees the concluding event, or the adapter polls with a timeout.
- Invent the verb that the scenario needs when you write the scenario. Do not design verbs for future scenarios.
- Look for an existing verb before you add one. Two verbs for one action split the vocabulary.

## Adapter rules

- The DSL defines one interface for each actor. Each channel implements that interface.
- An adapter method mirrors a DSL verb, with every parameter already resolved: defaults filled, aliases mapped.
- An adapter uses only the public interface of its channel. It does not read the database to check a result.
- One back-channel exists. It sets the test clock and controls the stubs of external systems. Nothing else uses it.
- Stub every system that the team does not control. The stub belongs to the adapter layer, and the DSL controls it through a verb such as `payments.declines("Dave")`.
- Time is an external system. `time.passes("15 days")` moves the test clock. Time moves forward only.

## DSL changes

A DSL grows with the specs, and some verbs prove wrong. Each kind of change stops at one layer.

| Problem | Layer that changes | Specs that change |
|---|---|---|
| A verb is too narrow | DSL: add an option with a default, or add a verb | None |
| A verb has the wrong name or the wrong actor | DSL | A rename. The compiler lists each call |
| An adapter interface does not fit a new channel | Adapter interface and its implementations | None |
| `spec()` is wrong: registry, tags, fixtures | The `spec()` module and the runner hosts | None, when the call shape stays |
| The verbs name gestures, not actions | DSL and specs | Each spec that uses those verbs |

Do the change in three steps. The specs stay green after each step.

1. Add the new verb beside the old verb.
2. Move the specs to the new verb, one file at a time.
3. Delete the old verb when no spec calls it.

A spec that passed before a pure DSL change and fails after it points at the DSL, not at the product.

## Channels

A channel is one interface of the application: `core`, `api`, `ui`, or a different interface that the project names.

- A spec runs on the lowest channel that can express it. That channel is the default and needs no tag.
- A spec adds channels with a tag when a higher interface carries its own risk: `spec(title, { channels: ["core", "ui"] }, body)`. The body does not change.
- A spec names only a higher channel when the default channel cannot prove the behavior: `spec(title, { channels: ["ui"] }, body)`. An example is focus order, which a simulated DOM does not prove.
- A spec never names a channel in its body.
- A verb that a tagged channel cannot do yet is a missing adapter method. Add the method. Do not branch in the spec.

The project `CLAUDE.md` gives the DSL path, the channel list, and the default channel. If it gives none, look for a harness. If no harness exists, read [bootstrap.md](bootstrap.md) and stop the ticket work.

## Plan stage

Do these steps before any code.

1. Decide if the work changes behavior. A feature gets scenarios. A bug fix gets one scenario that fails because of the bug. A refactor, a config change, or a copy change gets no spec. State the reason in the plan.
2. Draft each scenario as text: a title and three to six plain sentences. No code.
3. Dispatch the DSL scout (brief below) with the draft scenarios.
4. For each check sentence, name the actor who observes the result and the place. With no actor or no place, move the check to the unit test seams of step 6.
5. From the report, list each new verb, each new actor, and each adapter method that a channel lacks.
6. List the unit test seams. A seam belongs in the list when a scenario cannot cover the logic at low cost (dense rules, many edge cases), or when nobody observes the result. The spec is the default proof.
7. Show the scenarios, the DSL additions, the adapter changes, and the seams to the user. Wait for approval.

### DSL scout

Dispatch one `Explore` sub-agent, "very thorough", with this brief:

> Read the DSL at `<path>` and its adapters. Draft scenarios follow. For each sentence of each scenario, report: the existing actor and verb that expresses it (`path:line`), or the nearest verb and the gap, or "none". For each verb you report, list the channels that implement it. Report each existing verb that does the same action as a different verb. Search by behavior, not only by name. Do not propose new verbs.

## Build loop

Work one scenario at a time. Do not write the next spec before the current one passes.

1. Write the spec with the DSL that you want to exist.
2. Add the DSL verbs and the adapter methods as stubs that fail.
3. Run the spec. Make sure that it fails for the expected reason: the behavior is absent. A type error or a harness error is not a valid red.
4. Write the adapter methods for the default channel.
5. Write the production code. Use the `tdd` skill for each approved seam.
6. Run the spec until it passes. Then run it on each tagged channel and add the adapter methods that it needs.
7. Take the next scenario.

Stop and ask the user when the build shows that an approved scenario is wrong or not possible. Do not change an approved scenario without approval.

## Sources

Loosely based on the four-layer model of Dave Farley. The `core` channel and the actor objects are local additions: his samples group the DSL by domain area with one implicit user (`shopping.searchForBook`).

- ATDD guide: https://continuous-delivery.co.uk/downloads/ATDD%20Guide%2026-03-21.pdf
- Java example: https://github.com/davef77/acceptance-testing
- Python example: https://github.com/davef77/Flight-Search-ATDD
