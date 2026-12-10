# Bootstrap a harness

Use this file when a project has no DSL, no adapters, and no spec runner. The bootstrap is its own piece of work with its own plan. Do not hide it inside a feature ticket.

## Find the facts

1. Find the test runner that the project uses. Use that runner. Propose a new tool only when no runner can start the application.
2. List the interfaces of the application: in-process functions, HTTP or RPC API, UI, CLI, message queue.
3. Find how tests start the application today, and how production starts it.
4. List the external systems: payment, email, auth provider, storage. Find the stubs that exist.
5. Find each place that reads the system clock.

## Decide with the user

Ask these questions. Do not settle them alone.

- Which channel is the default? Recommend the lowest interface that still crosses the real domain logic.
- Which other channels get an adapter now? Recommend one. Add the next channel when a scenario needs it.
- Where do the specs live? Recommend one top-level directory, apart from unit tests.
- Which scenario is the walking skeleton? Recommend the shortest real behavior that touches one actor and one check.

## Build

1. Layout:

   ```
   specs/
     <feature>.spec.<ext>      specs
     dsl/
       index.<ext>             `spec()` and the actor objects
       <actor>.<ext>           verbs of one actor
       aliases.<ext>           unique names for each run
     adapters/
       <actor>.<ext>           adapter interface of one actor
       <channel>/<actor>.<ext> one implementation for each channel
       backchannel.<ext>       test clock and stub control
   ```

   Change the names to fit the idiom of the project.

2. `spec(title, options?, body)` wraps the test function of the runner. It reads `options.channels`, runs the body one time for each channel, and puts the channel name in the test title. It gives the body fresh actor objects that hold the adapters of that channel.
3. Write the walking-skeleton spec first. Follow the build loop in `generic.md`.
4. Add the test clock only when a scenario needs time. Replace each direct read of the system clock on that path with an injected clock.
5. Add a stub only when a scenario needs that external system.
6. Add a section to the project `CLAUDE.md`: the DSL path, the channel list, the default channel, and the command that runs the specs.

## Done when

- One spec passes on the default channel and fails when you break the behavior.
- The spec file contains no interface detail.
- Two runs in a row pass without a data reset.
