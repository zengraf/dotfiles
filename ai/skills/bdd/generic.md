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

A spec proves only what an actor can observe through a public interface of the system. Farley: "Interact with the System Under Test (SUT) through public interfaces (no back-door access for tests)."

- Each check names who observes the result and where.
- The database, a storage layer, a log, and an internal object are not public interfaces. No adapter reads them for a check.
- If nobody observes the result, it is not behavior for a spec. Write a unit test.
- Rewrite the scenario until its last sentence starts with an actor. "The record has a keyboard press" has no actor. "The examiner sees the item marked Incorrect" has one.
- Check the nearest place where the actor observes the result. A farther place is a different scenario.
- An adapter finds a thing by its role and its name. When the interface draws a state with no text, the adapter can read the attribute that drives the drawing. This applies only to a state that the actor names: a selected row, a full progress ring.
- A check names a thing that the actor has a word for. Read the name of the check aloud as the actor. If the actor does not say it, it is not a check.
- A hint about an automatic choice (a ring, a highlight, a badge of a default) is not behavior for a spec. Write the concrete case as the actor meets it: "opens the report with the last filter". The hint gets a unit test.
- No check has an attribute as its subject. When the interface shows the fact as text, read the text.
- An adapter adds no probe to the system: no event recorder, no injected script, no test-only attribute. It reads a state that the system already has.
- A channel that cannot observe the result is not a reason for a back door. Run the spec on a channel that can.

## Spec rules

- State what the system does. Do not state how. Write `member.borrows("Dune")`. Do not write a click or a request.
- Reader test: the least technical person who knows the domain can read the spec aloud and agree with it.
- Replacement test: replace the whole system with a person at a desk. The spec must still make sense.
- One scenario for each acceptance criterion. A scenario proves one behavior.
- At most six DSL lines. A longer scenario hides a missing DSL verb or holds two behaviors.
- The title is a sentence about the system: "marks the loan overdue when the loan period ends".
- The body names each actor in the title. An actor that the behavior is about does not hide in the verb of a different actor.
- One file for one feature, with the name of the feature. A spec about a different feature gets its own file.
- Use the smallest count that proves the behavior. Each repeat costs time on every run.
- Blank lines split setup, action, and check. Do not write `given`, `when`, `then` namespaces or comments.
- Each spec creates the data it needs. No spec depends on data from a different spec or from a seed file.
- No helper function in a spec file. A helper is a DSL verb in the wrong layer.

## DSL rules

Actors and verbs:

- One object for each person: `member`, `librarian`. Each verb has one home. Each actor has its own adapter.
- A thing that is not a person is a domain object, and only two kinds exist: time (`time.passes("15 days")`) and the stub of an external system (`payments.declines("Dave")`). They control the world around the system. They never check a result.
- A verb is a domain action in the third person: `borrows`, `returnsBook`.
- A verb names the action, not the gesture. Write `examiner.marksItem("Incorrect")`. Do not write `examiner.pressesKey("2")`. The key, the click, and the selector belong to the adapter.
- When the means is the behavior under test, give it as an option: `examiner.marksItem("Incorrect", { by: "keyboard" })`. The verb stays the same for each means.
- Verb test: change the interface from a screen to a voice command. The verb must still make sense.
- The optional details of a verb go in one typed options object, and each has a default. A spec names only the detail that matters to its scenario.
- A step that each spec needs before an action belongs to the verb. The spec does not repeat it.
- The DSL makes each named entity unique. The spec says `"Dave"`. The DSL creates `"Dave-8f3a"` and maps the alias. Specs then run in parallel and run again on a used system.
- Invent the verb that the scenario needs when you write the scenario. Add no verb for a future scenario, and no parameter that no adapter reads.
- Look for an existing verb before you add one. Two verbs for one action split the vocabulary.

Checks:

- A check starts with `sees`, `has` or `is`: `seesLoanOverdue`, `hasFine`, `isOnPage`. Use `sees` for what the actor observes in the system, `has` for a thing that the actor holds outside it (an email, a file), and `is` for where the actor is.
- A check takes the expected value as an argument: `seesFine("$2")`. Do not add one check for each case.
- A check must be able to fail. It fails when the thing is absent, and it compares the exact value. "Each" reads every shown thing.
- A check fails the spec with a message in domain words: `The member sees the loan as "active", not "overdue".`

## Adapter rules

- The DSL defines one interface for each actor. Each channel implements that interface.
- An adapter method mirrors a DSL verb, with every parameter already resolved: defaults filled, aliases mapped.
- An adapter touches only the interface of its actor. When one actor needs a fact from a different actor, the DSL reads it and gives it.
- A fact or a choice that each channel needs lives beside the adapter interface or in the DSL. A branch that two adapters copy is in the wrong layer.
- No sleep in any layer. `wait(500)` hides a race, and the race returns on a slow machine. A method returns when the adapter sees the concluding event, or it polls with a timeout.
- A retry can wait for an event. It never repeats an action that a person makes once: a second press hides a control that needs two presses.
- One back-channel exists. It sets the test clock and controls the stubs of external systems. Nothing else uses it.
- Stub every system that the team does not control. The stub belongs to the adapter layer, and the DSL controls it through a verb such as `payments.declines("Dave")`.
- Time is an external system. `time.passes("15 days")` moves the test clock. Time moves forward only.

## Speed

Specs are fast. A slow step is a defect: measure it, then fix it in a helper that other suites share.

- When the system reads the clock, move the test clock. Do not wait.
- A speed step keeps the real path: the real events still fire.
- A cache must come from a public mechanism, and it gives no spec the state of a different spec.
- Each speed step is optional. A spec names the part that runs as production does: `spec(title, { real: ["clock"] }, body)`. One part names one speed step, and the name stays stable, because the specs name it.
- No adapter reads `real`. One shared function makes the choice.

## DSL changes

A DSL grows with the specs, and some verbs prove wrong. Each kind of change stops at one layer.

| Problem | Layer that changes | Specs that change |
|---|---|---|
| A verb is too narrow | DSL: add an option with a default, or add a verb | None |
| A verb has the wrong name or the wrong actor | DSL | A rename. The compiler lists each call |
| An adapter interface does not fit a new channel | Adapter interface and its implementations | None |
| `spec()` is wrong: registry, tags, fixtures | The `spec()` module and the runner hosts | None, when the call shape stays |
| The verbs name gestures, not actions | DSL and specs | Each spec that uses those verbs |

Add the new verb beside the old verb, move the specs one file at a time, then delete the old verb. The specs stay green after each step.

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
2. Draft each scenario as text: a title and plain sentences, one for each DSL line. No code.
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
2. Add the DSL verbs, and the adapter methods for the first channel of the spec.
3. Run the spec on that channel. It must fail in a check, with a message in domain words, because the behavior is absent. A type error, a thrown stub, or a harness error is not a valid red.
4. A spec that passes here proves nothing. Break the behavior one time and read the failure message.
5. Write the production code. Use the `tdd` skill for each approved seam. Run the spec until it passes.
6. Run the spec on each other channel of its tag, and add the adapter methods that it needs.
7. Take the next scenario.

Stop and ask the user when the build shows that an approved scenario is wrong or not possible. Do not change an approved scenario without approval.

## Sources

Loosely based on the four-layer model of Dave Farley. The `core` channel and the actor objects are local additions: his samples group the DSL by domain area with one implicit user (`shopping.searchForBook`).

- ATDD guide: https://continuous-delivery.co.uk/downloads/ATDD%20Guide%2026-03-21.pdf
- Java example: https://github.com/davef77/acceptance-testing
- Python example: https://github.com/davef77/Flight-Search-ATDD
