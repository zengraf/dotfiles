---
name: implement
description: "Fetch a ticket from the project's issue tracker, create a branch, assess scope, and produce an implementation plan"
disable-model-invocation: true
---

# /implement

Read a ticket, set up the branch, and produce a thorough implementation plan.

Assumes the user has already created a worktree in Zed and started a new thread in it.

## Usage

```
/implement <ticket>
```

`<ticket>` is an identifier or a URL from the project's issue tracker, e.g. `ABC-123`, `#123`, or an issue link.

## Workflow

### Step 1 — Fetch the ticket

Find the tracker from the form of the identifier and from the tools this session has: a tracker MCP server (load its schemas via ToolSearch first), or `gh issue view` for a GitHub issue. If no tool can reach the ticket, ask the user to paste it.

1. Fetch the ticket: description, status, labels, attachments, and the branch name the tracker suggests, if it gives one.
2. Fetch the ticket's comments.
3. If the ticket has a parent, fetch the parent for broader context.

### Step 2 — Create the branch

```bash
git fetch origin main
git checkout -b <branch-name> --no-track origin/main
```

Use the branch name the tracker suggested in Step 1. If it gave none, follow the naming of the user's recent branches (`git branch -r --sort=-committerdate`). Use the repository's default branch if it is not `main`. The explicit `origin/main` base ensures the branch starts from the latest remote main, not from the worktree's detached HEAD. `--no-track` keeps the branch from adopting `origin/main` as its upstream — it starts with no tracking branch, so the first push sets its own remote.

### Step 3 — Assess scope

Based on the ticket description, comments, and parent context:

- Evaluate whether the work fits a single PR
- If the scope is clearly too large (multiple independent concerns, touches many unrelated subsystems), suggest a split into multiple PRs with a brief outline of each
- Default to a single PR — the user prefers this unless there's a strong reason to split
- If suggesting a split, wait for the user to confirm before proceeding
- List the work the ticket needs but does not describe (a missing state, a second call site, a migration). Each gap becomes a grilling question in Step 4: add it to this ticket, or file a new one.
- Decide if the ticket changes behavior. A feature or a bug fix does, and it gets specs. A refactor, a config change, or a copy change does not. State the reason in the plan.

### Step 4 — Plan via grilling

1. Explore the codebase first — read CLAUDE.md, understand existing patterns, find related code, and confirm the scope assessment from Step 3. Facts are yours to find; only decisions go to the user.
2. If the ticket changes behavior, invoke the `bdd` skill and do its plan stage. Look for the spec harness. If the project has none, stop and offer the bootstrap from the `bdd` skill as separate work. Draft the scenarios as text. Dispatch the DSL scout in the same message as the reuse scout.
3. Run the reuse scout. List every component, hook, utility, type, and abstraction the ticket seems to need. Dispatch one `Explore` sub-agent ("very thorough") to find, for each item, the nearest existing code: its `path:line`, what it does, and the gap between it and what the ticket needs. Search by behavior and by shape, not only by name — a sibling often has a different name.
4. Invoke the `grilling` skill over the implementation approach: map the design decisions as a tree and work the frontier in rounds. Per the global Grilling rule, prose carries each round's argument and `AskUserQuestion` carries the decisions. Every item for which the scout found a sibling is a decision for the user: extend the sibling, extract a shared base, or write new code. Never settle it yourself. Each scenario, each channel tag, and each unit test seam is also a decision for the user.
5. When the frontier is empty, output the consolidated implementation plan as a chat message. Cover:
   - Scenarios: each one as a title and three to six plain sentences, with its channels. For a ticket with no specs, the reason.
   - DSL and adapters: each new actor and verb, the existing verbs that the scenarios use (`path:line`), and the adapter methods that each channel lacks.
   - Unit test seams: only the logic that a scenario cannot cover at low cost.
   - Reuse: for each new component or abstraction, the nearest sibling (`path:line`) and the decision the user made about it. "No sibling found" is a valid entry; a missing entry is not.
   - Which files to create/modify
   - The approach for each change, with enough detail that implementation is mechanical
   - Edge cases and gotchas from CLAUDE.md that apply
   - Migration or schema changes if needed
   - What does NOT need to change (to keep scope tight)
   - If a PR split is warranted (see Step 3), outline each PR
6. Wait for the user's explicit go-ahead on the plan.

### Step 5 — Build

After the go-ahead, a ticket with scenarios follows the build loop of the `bdd` skill: one scenario at a time, red before green, the `tdd` skill for each approved seam. Stop and ask when the build shows that an approved scenario is wrong.

### Important

- Do NOT start implementing before the user approves the plan.
- Do NOT create a worktree — the user does that in Zed before running this command.
- Read the project's CLAUDE.md before planning — conventions and gotchas matter.
