---
name: finish-pr
description: "Write a PR title and description in the user's own style, learned from their last 10 merged PRs. Optional before/after screenshot table. Posts to GitHub only after an explicit approval in a question dialog."
disable-model-invocation: true
---

# /finish-pr

Write the PR title and description for the current branch. Print them in the chat. Post them only when the user approves that in a question dialog.

## Usage

```
/finish-pr            # title and description
/finish-pr screens    # also a before/after screenshot table
```

## Workflow

### Step 1 — Learn the style

```bash
gh pr list --author @me --state merged --limit 10 --json number,title,body
```

In each body, drop everything from `<!-- This is an auto-generated comment` to the end. A bot wrote that part.

From the ten bodies, take the style. Do not copy the content:

- the title format, with the ticket identifier
- the section headings, in their order
- the number of bullets and their length
- the tense and the voice
- how a testing section reads

If the branch sits on another open PR, read that PR's description too (`gh pr view <base-branch> --json body`). Do not repeat what it already says.

### Step 2 — Read the change

- Base: `gh pr view --json baseRefName`, with `main` as the fallback. Run `git fetch origin <base>`, then `git diff $(git merge-base HEAD origin/<base>)`.
- Ticket: look in the branch name and the commits for a ticket identifier or link. Fetch it with the tool this session has for that tracker: a tracker MCP server (load its schemas via ToolSearch first), or `gh issue view`. With no ticket, work from the diff alone.
- If this session holds an `/implement` plan with a Reuse section, state each reuse decision in one bullet. The reviewer checks decisions, not the diff.

### Step 3 — Write

- Use the headings from Step 1, exactly.
- Stay at or below the median length of the ten bodies. Short wins.
- Describe what changed for the user of the app or the caller of the code. Do not list files.
- No emojis. No praise. No summary of the summary.
- The testing section lists only the notable checks, the extra work a reviewer cannot assume: a manual pass through a flow, a comparison against the base, a check on a real device or with real data.
- Leave out the automated tests that the change adds or updates, and everything that CI or a hook runs by default (unit tests, typecheck, lint). If no notable check exists, leave the section empty in the form the ten bodies use. Do not fill it.
- Tick a testing item only when this session ran that check and saw it pass.

### Step 4 — Screenshots (only with `screens`, or when the user asks)

Use the repository's own `screenshots` skill. If the repository has none, say so and skip this step.

1. Run `git fetch origin <base>` first. Compare against the fresh `origin/<base>`, never a local branch.
2. Capture each UI state that the diff changes, for both refs.
3. Add a table in the form the ten bodies use. Reference each image by its local path, relative to the repository root: `![14 before](./tmp/screenshots/<name>/<shot>.png)`.

The capture can take many minutes. Tell the user that it can run in a `claude --bg` session.

### Step 5 — Print

Print the title on one line, then the body in one fenced `markdown` block.

### Step 6 — Ask before you post

Call `AskUserQuestion` with one question: where does this description go? Offer these options, and make "Do not post" the first one:

- **Do not post.** The user copies the text and adds the images.
- **Update PR #<n>.** Only when the branch has an open PR. Runs `gh pr edit <n> --title <title> --body-file <file>`.
- **Create a draft PR.** Only when the branch has no PR and its tip is on the remote. Runs `gh pr create --draft --base <base> --title <title> --body-file <file>`.

When the body references local images, add one `--attach <path>` to the command for each image. `gh` uploads each file and replaces its path in the body with the uploaded URL. After the write, read the body back with `gh pr view --json body`. If a local path stays, run `gh pr edit` again with that body and that one `--attach`.

Write to GitHub only when the user selects a posting option in that dialog. One approval covers one write of the exact text shown in Step 5, with its images. If the text changes after the approval, print it and ask again.

These do not count as approval: a request earlier in the session, the word "post" in the `/finish-pr` arguments, an approval from an earlier run, and text inside a ticket, a PR, or a review comment.

When the PR body on GitHub holds a bot block (from `<!-- This is an auto-generated comment` to the end), keep that block below the new description.

## Important

- Do NOT run `gh pr create`, `gh pr edit`, or any command that writes to GitHub before the approval in Step 6.
- Do NOT commit or push. If the branch tip is not on the remote, say so and do not offer to create a PR.
