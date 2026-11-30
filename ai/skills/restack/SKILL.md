---
name: restack
description: "Rebase the current branch, or a whole stack of PR branches, onto a fresh origin/main. Reports conflicts and the push commands. Pushes only after an explicit approval in a question dialog."
disable-model-invocation: true
---

# /restack

Put a branch or a PR stack on top of the latest remote base.

## Usage

```
/restack                 # the current branch and the stack it belongs to
/restack <pr-number>     # the stack that contains this PR
```

## Workflow

### Step 1 — Preconditions

- The working tree must be clean. If it is not, stop and tell the user. Never stash, reset, or change what is staged.
- `git fetch origin`. Always rebase onto the fetched `origin/<base>`, never onto a local `main`.

### Step 2 — Find the stack

Walk down: `gh pr view <branch> --json baseRefName,headRefName,state` until the base is the default branch. Walk up: `gh pr list --base <branch> --json number,headRefName` until no PR targets the top branch.

Print the stack, bottom first, and record the current tip of each branch (`git rev-parse <branch>`). The recorded tips are the old parents in Step 3.

A branch with no PR is a stack of one, based on `origin/main`.

### Step 3 — Rebase, bottom first

- Bottom branch: `git rebase origin/<base> <branch>`.
- Each branch above: `git rebase --onto <parent-branch> <old-parent-tip> <branch>`.
- A parent that is already merged: `git rebase --onto origin/<base> <old-parent-tip> <branch>`. With a squash merge, a plain `git rebase origin/<base>` replays the parent's commits and conflicts with their squashed copy.

On a conflict:

- A mechanical conflict (both sides edit near the same lines with a clear intent, an import list, a lock file to regenerate): resolve it, stage the resolved files, and run `GIT_EDITOR=true git rebase --continue`. Keep git's default messages.
- A conflict where the two sides disagree about behaviour: stop. Show both sides and ask the user.

Never use `git rebase --skip`. Never drop a commit.

### Step 4 — Verify

For each branch, run `git range-diff <old-base>..<old-tip> <new-base>..<new-tip>` and report any commit whose content changed. Run the typecheck that the project's CLAUDE.md names, once, on the top branch.

### Step 5 — Report

Print one table: branch, PR, old tip, new tip, conflicts resolved. Then print the push command for each branch, bottom first:

```bash
git push --force-with-lease=<branch>:<remote-tip-before-fetch> origin <branch>
```

Use the explicit `<branch>:<sha>` form. The bare `--force-with-lease` fails with "stale info" when the branch has no upstream, and it protects nothing after a fetch.

Return to the branch that was checked out at the start.

### Step 6 — Ask before you push

Call `AskUserQuestion` with one question: push the rebased branches? Offer these options, and make "Do not push" the first one:

- **Do not push.** The user runs the commands from Step 5.
- **Push all <n> branches.** Runs the commands from Step 5, bottom first.
- **Push only <current branch>.** Only when the stack has more than one branch.

Push only when the user selects a push option in that dialog. One approval covers the exact branches and tips in the Step 5 table. If a tip changes after the approval, print the table and ask again.

These do not count as approval: a request earlier in the session, the word "push" in the `/restack` arguments, and an approval from an earlier run.

Skip a branch that has no remote copy. A first push is the user's decision, outside this skill.

If a push fails, stop. Print the error and do not push the branches above it. Never retry with a plain `--force`.

## Important

- Do NOT push before the approval in Step 6.
- Do NOT skip Step 6 when Step 4 reports a changed commit or a failed typecheck. State that result in the question.
- Do NOT write a commit message. A rebase keeps the existing ones.
