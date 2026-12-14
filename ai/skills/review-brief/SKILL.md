---
name: review-brief
description: "Review the local diff or a PR for missed reuse, abstraction misfit, scope gaps, convention breaks, and spec DSL faults. Asks the user at most 5 decisions in a question dialog and fixes the mechanical findings after one approval."
disable-model-invocation: true
---

# /review-brief

Replace a full read of a diff with at most five decisions. The user does not read a report. The user answers questions and opens only the lines that a question names.

## Usage

```
/review-brief                 # the current branch, uncommitted work included
/review-brief <pr-number>     # a pull request, yours or a colleague's
/review-brief miss <text>     # log a flaw the last run did not report
```

## Workflow

### Step 1 — Gather the inputs

Collect these yourself. Do not analyze the diff in this session.

- **Diff.**
  - No argument: find the base with `gh pr view --json baseRefName` and fall back to `main`. Run `git fetch origin <base>`, then `git diff $(git merge-base HEAD origin/<base>)`. That form includes staged and unstaged work. Never change what is staged.
  - PR number: `gh pr view <n> --json title,body,baseRefName,headRefName,author` and `gh pr diff <n>`. If the working tree is clean, run `gh pr checkout <n>` so the writer can read the surrounding code. If the tree is dirty, stop and tell the user.
- **Ticket.** Look in the branch name, PR title, and PR body for a ticket identifier or link (`ABC-123`, `#123`, an issue URL). Fetch the ticket, its comments, and its parent with the tool this session has for that tracker: a tracker MCP server (load its schemas via ToolSearch first), or `gh issue view`. With no ticket, the PR body is the statement of scope.
- **Plan.** If this session holds an approved `/implement` plan, copy it verbatim. If not, use the PR body.

### Step 2 — Dispatch a blind writer

Spawn one fresh `general-purpose` sub-agent, never a fork. A writer that inherits this session inherits the author's reasons and confirms them.

Give it only: the repository path, the base ref, the command that produces the diff, the ticket text, the plan text, and the rules below. Do not give it your opinion of the change, the history of the session, or any reason the code looks the way it does.

The writer works read-only and looks for five things:

1. **Reuse.** For each component, hook, utility, type, or abstraction the diff adds, the nearest existing sibling. Search by behavior and by shape, not only by name.
2. **Abstraction.** For each abstraction the diff adds or changes, the signs of a misfit at its call sites: a flag or prop that only one caller sets, a caller that works around it, a special case inside it, a name that describes one use.
3. **Scope.** Each ticket requirement the diff does not meet, each change the ticket did not ask for, each place where the code differs from the plan, and work the ticket needs but does not describe.
4. **Convention.** Code that breaks a pattern the surrounding files follow. Skip what a linter or a review bot reports.
5. **Spec DSL.** When the diff adds a spec, a DSL verb, a check, or an adapter method, read each name aloud as the domain expert. Report a verb that names a gesture or a mechanism, a check that the actor has no word for, an adapter that reads an attribute, storage, or a prop for a check, and a scenario that a unit test proves better.

The writer puts each finding in one of two bins and reports nothing else:

- **decide**: the user must choose. The right answer depends on intent, design, or scope.
- **fix**: one correct change exists, it is small, and it does not change behavior. Examples: one shared helper for a repeated expression, a type that ties two lists together.

The writer leaves out a finding when its own text says that no action is needed, when the simpler form in the code is fine, or when it is only a note. Fifteen findings is a failed run. A finding with no `path:line` and no named mechanism is not a finding.

For each finding the writer returns:

- `bin`: decide or fix
- `tag`: reuse, abstraction, scope, convention, or dsl
- `headline`: at most 15 words, the problem in plain terms, no file names
- `open`: one repository-relative `path:line`, the best single place to look
- `options`: for decide, two or three actions, the recommended one first. For fix, the one change.
- `cost`: what happens if this merges as it is, in at most 10 words
- `evidence`: the full argument with every `path:line`, as long as it needs

### Step 3 — Save the evidence

Write all findings to `~/.local/share/claude-briefs/<repo>-<branch-or-pr>.md`, and overwrite an older file for the same target. One heading for each finding: the headline, then `open`, then the evidence. This file is the appendix. Do not tell the user to read it.

### Step 4 — Ask

Rank the decide findings by `cost`, highest first. Keep the first five.

Print one table and no other prose: number, headline, `open`. The user opens those lines in the editor.

Then call `AskUserQuestion`, one question for each decision:

- The question is the headline plus the `open` location and the `cost`.
- The options come from the writer, with the recommended one first. Always include "Keep as is".
- The tool takes four questions in one call. Use a second call for the fifth.

Then ask one more question for the fix bin: apply all N fixes? List each fix in one line of at most 12 words in the question. Options: "Apply all", "Apply none". The user names exceptions in the free-text field.

If more than five decide findings exist, print one line after the dialog: the count of the others and the absolute path of the evidence file. Do not print their text.

No findings: say "No decisions" in one line and stop.

### Step 5 — Act

- **Own branch (no argument).** Make the changes the user chose, and the approved fixes. Leave all work unstaged. For "new ticket" answers, print the ticket text. Do not create the ticket.
- **A PR number.** Change no code. For each decision where the user chose an action, print one review comment: the `path:line`, then one or two terse sentences in the user's voice. Do not post.

## `miss` — the miss log

The user reads only the lines that the questions name. When a later review, a bug, or a colleague shows a flaw that the run did not report, the user runs `/review-brief miss <text>`. Append one line to `~/.local/share/claude-briefs/misses.md`:

```
<YYYY-MM-DD> · <repo> · <branch or PR> · <reuse|abstraction|scope|convention|dsl|bug|other> · <the flaw, one sentence> · <in the evidence file but not asked | not found at all>
```

Do not rewrite older lines. Check the evidence file before you write the last field: a finding that was found but ranked below the fifth is a ranking fault, not a search fault.

## Important

- Do NOT print the evidence, the findings list, or a summary of the diff in the chat. The table and the questions are the whole output.
- Do NOT change code before the user answers in Step 4.
- Do NOT commit, push, change what is staged, or post anything to GitHub or to the issue tracker.
- For a colleague's PR, read the existing PR and ticket comments first, and leave out a finding that someone already raised or that a comment explains.
