---
name: ctx
description: "Load, create, or switch the active task context — a dense, persistent working-memory file in ~/.local/share/claude-contexts/ that makes resuming long tasks cheap and prevents context poisoning"
---

# /ctx — task contexts

A **task context** is one dense file that holds the durable working memory of a task. It holds the goal, current state, decisions, gotchas, corrections, file map, and next steps. A fresh session resumes from it in a few hundred tokens and does not replay a large transcript. You rewrite it in place, so a later agent never inherits stale or superseded notes.

Contexts are **freeform**: one can span multiple tickets or repos. They live globally at `~/.local/share/claude-contexts/<slug>.md`. Reading and writing there is pre-authorized (no permission prompts).

A `SessionStart` hook lists recent contexts. On the first turn of each chat, it opens an `AskUserQuestion` picker to choose one. This skill is the schema reference and gives explicit control. The picker takes at most four options, so it shows the three most-recent contexts plus *None*. A line just above it names the overflow: older recent contexts and all stale ones. To load an older or brand-new context, type its slug into the built-in *Other* field.

## Usage

```
/ctx                 # open the picker (AskUserQuestion): most-recent contexts + None; Other = any other slug
/ctx <slug>          # load <slug>, make it the active context
/ctx new <slug>      # create ~/.local/share/claude-contexts/<slug>.md from the skeleton, make it active
/ctx none            # disable the protocol for this session
```

`<slug>` is kebab-case (`auth-refactor`, `q3-billing-spike`).

## Loading

`Read ~/.local/share/claude-contexts/<slug>.md` and treat it as ground truth for prior work. Do not re-derive what it already records. If a line contradicts what you now observe, the file is stale. Fix it in place (see Maintenance).

## Schema

Use exactly these keys, in this order, each **once**. Omit an empty key. **Never invent new sections.** If an item does not fit a key, put it in the closest one. If it fits none, it is not durable enough to keep.

```
# <slug> · <last-updated date> · scope: <freeform — area / tickets / repos>
G: goal — what "done" looks like + the frame (epic, tickets, hard constraints).   [durable]
S: state — where things stand RIGHT NOW; the active focus. Rewrite every session.  [volatile]
D: decisions — durable choices + rationale, as "X not Y (why)".                    [durable]
!: gotchas — true, surprising landmines + the fix. Things that WILL bite again.    [durable]
✗: corrections — wrong assumptions / dead ends a future agent must NOT repeat.     [durable]
F: files — path = role; path = role.                                               [durable]
N: next — ordered, FUTURE-only steps.                                              [volatile]
Q: open questions / unknowns.                                                      [volatile]
```

**`!` vs `✗`** are the two anti-poisoning keys. Keep them distinct:
- `!` = a *true and non-obvious* fact that trips you (a footgun + its fix): "Tailwind `svg{display:block}` drops inline icons → wrap in an inline-flex span."
- `✗` = a *false or abandoned* idea that an agent assumes or retries without the note: "branch X is NOT the design ref — it's a legacy snapshot."

Example:

```
# auth-refactor · 2026-06-08 · scope: api repo · ABC-476/490
G: session auth → JWT, /login API unchanged. 476=core, 490=refresh.
S: access+refresh issuing done; rotation in review; revoke-list next.
D: RS256 not HS256 (multi-service verify); 15m access + 7d refresh.
!: verify() must resolve Element via ownerDocument realm — bare `instanceof` fails cross-iframe.
✗: NOT Redis — stateless now; don't reintroduce a session store.
F: src/auth/jwt.ts=core; src/mw/auth.ts=guard.
N: 1 revoke-list 2 e2e
Q: rotate refresh every use or sliding window?
```

## Maintenance (the point of the whole thing)

The file is a **continuously compressed snapshot, not a worklog.** After each meaningful step, edit it. It must read as if the current state was always the plan.

- **Rewrite the volatile keys** (`S`, `N`, `Q`) freely.
  - `S` always names the *current* focus. Never leave the focus of the last session there.
  - `N` is **future-only**. When a step is done, delete it and fold its durable outcome into `D`/`!`/`F`.
  - A dated list of finished work is the exact failure that this format prevents.
- **Grow the durable keys** (`D`, `!`, `✗`, `F`) sparingly.
  - **Correct or delete in place** the instant a line becomes superseded. Never leave both the old and the new value.
  - Example: a colour changed blue→orange. The file says orange, full stop.
  - A known-false line is poison.
- **Keep the destination, not the journey.** "tried blue, then green, settled on yellow because X" → "yellow (X)". Dead branches are not knowledge.
- **Do not record** what the repo already says: test names, line-by-line diffs, anything you can derive from the code. Do not record transient status ("check passes"), narration, or praise.
- **Stay small.** Aim < ~4 KB. A PostToolUse hook tells you to compress the file when it passes 8 KB. A bloating key is the signal to compress it. Do not spill into a new section.

## Density rules

Write for the model, not for prose. Maximize meaning per token:

- Telegraphic: drop articles and filler. "mw swapped" not "I have swapped the middleware".
- Symbols: `→` leads-to/becomes, `=` is/maps, `;` separates, `&` and, `✗` not/wrong, `✓` done.
- Abbreviate once unambiguous (`mw`=middleware, `cov`=coverage, `req`/`resp`, `repo`).
- **Do not** gzip, base64, or binary-encode the file. High-entropy bytes tokenize *worse* than terse text (≈1 token/byte vs ~4 chars/token). The file then costs more tokens, not fewer. Dense natural shorthand is the actual win.
