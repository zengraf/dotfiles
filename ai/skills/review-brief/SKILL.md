---
name: review-brief
description: "Write a review brief for the local diff or a PR: missed reuse, abstraction misfit, scope gaps, and convention breaks, each with a path:line to open"
disable-model-invocation: true
---

# /review-brief

Tell the user which hunks of a diff need their eyes, and why. The brief replaces a full read of the diff. It does not hunt for local bugs; CodeRabbit does that.

## Usage

```
/review-brief                 # the current branch, uncommitted work included
/review-brief <pr-number>     # a pull request, yours or a colleague's
/review-brief miss <text>     # log a flaw the last brief did not report
```

## Workflow

### Step 1 — Gather the inputs

Collect these yourself. Do not analyze the diff in this session.

- **Diff.**
  - No argument: find the base with `gh pr view --json baseRefName` and fall back to `main`. Run `git fetch origin <base>`, then `git diff $(git merge-base HEAD origin/<base>)`. That form includes staged and unstaged work. Never change what is staged.
  - PR number: `gh pr view <n> --json title,body,baseRefName,headRefName,author` and `gh pr diff <n>`. If the working tree is clean, run `gh pr checkout <n>` so the writer can read the surrounding code. If the tree is dirty, stop and tell the user.
- **Ticket.** Look in the branch name, PR title, and PR body for a ticket identifier or link (`ABC-123`, `#123`, an issue URL). Fetch the ticket, its comments, and its parent with the tool this session has for that tracker: a tracker MCP server (load its schemas via ToolSearch first), or `gh issue view`. If you find no ticket or cannot reach it, say "no ticket" in the brief and use the PR body as the statement of scope.
- **Plan.** If this session holds an approved `/implement` plan, copy it verbatim. If not, use the PR body. If neither exists, say "no plan" in the brief.

### Step 2 — Dispatch a blind writer

Spawn one fresh `general-purpose` sub-agent, never a fork. A writer that inherits this session inherits the author's reasons and confirms them.

Give it only: the repository path, the base ref, the command that produces the diff, the ticket text, the plan text, and the brief format from Step 3. Do not give it your opinion of the change, the history of the session, or any reason the code looks the way it does.

Tell the writer to do this, read-only:

1. Read the project's CLAUDE.md, then every changed file around each hunk.
2. **Reuse.** For each component, hook, utility, type, or abstraction the diff adds, search the codebase for the nearest existing sibling. Search by behavior and by shape, not only by name. Report the sibling even when the new code is justified.
3. **Abstraction.** For each abstraction the diff adds or changes, look at its call sites. Flag the signs of a misfit: a flag or prop that only one caller sets, a caller that works around the abstraction, a special case inside it, a name that describes one use. Compare with the plan and report each place where the code does something the plan did not say.
4. **Scope.** Compare the diff with the ticket. Report each requirement the diff does not cover, each change the ticket did not ask for, and any work the ticket needs but does not describe.
5. **Convention.** Report code that breaks a pattern the surrounding files follow. Skip what a linter or CodeRabbit reports.
6. Sort the remaining changed files into "safe to skim", with one reason for each group.

A finding with no `path:line` and no named mechanism is not a finding. The writer must leave it out.

### Step 3 — Write the brief file

Write the writer's result to `~/.local/share/claude-briefs/<repo>-<branch-or-pr>.md`, and overwrite an older brief for the same target. Use repository-relative `path:line` so the user can paste it into Zed's file finder.

```markdown
# Brief: <branch or PR #n> — <ticket id> <ticket title>
base: <base ref> · <N> files, <M> hunks · read <K> hunks

## Read these
1. **[reuse]** `src/a/NewThing.tsx:14` — nearest sibling `src/b/OldThing.tsx:9`. <What overlaps, what differs, one sentence.> → extend | share a base | fine as is
2. **[abstraction]** `src/a/useThing.ts:40` — <the sign of a misfit, one sentence>.
3. **[plan]** `src/a/thing.ts:88` — plan said <X>, code does <Y>.
4. **[scope]** `src/a/thing.ts:120` — <requirement not covered | change not asked for>.
5. **[convention]** `src/a/thing.ts:7` — <the pattern, and one file that follows it>.

## Ticket gaps
- <Work the ticket needs but does not describe. A candidate for a new ticket.>

## Safe to skim
- `src/a/*.test.ts` — tests for the code above.
- `src/generated/**` — generated.
```

Order "Read these" by how costly the finding is to fix after merge. Leave out a section that has no entries, and say "No findings" under "Read these" when that is the truth. Do not pad.

### Step 4 — Report

Reply with the full absolute path of the brief, the count for each tag, and the first three entries. Do not paste the whole brief.

## `miss` — the miss log

When the user finds a flaw that the brief did not report, they run `/review-brief miss <text>`. Append one line to `~/.local/share/claude-briefs/misses.md`:

```
<YYYY-MM-DD> · <repo> · <branch or PR> · <reuse|abstraction|plan|scope|convention|bug|other> · <the flaw, one sentence> · <why the writer missed it, if the brief or diff shows it>
```

Do not rewrite older lines. The log decides whether the brief can replace the full read.

## Important

- Read-only. Do NOT change code, run tests, or run builds.
- Do NOT post anything to GitHub or to the issue tracker.
- For a colleague's PR, read the existing PR and ticket comments first, and leave out a finding that someone already raised or that a comment explains.
