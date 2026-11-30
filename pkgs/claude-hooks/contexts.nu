# Surface task contexts at session start, then gate tool use until one is chosen.
# Schema and details live in the `ctx` skill.

def dir [] { $env.HOME | path join ".local" "share" "claude-contexts" }

def fmt [c] {
  if (($c.scope? | default "") == "") { $"  • ($c.slug) — ($c.days)d" } else { $"  • ($c.slug) — ($c.days)d · ($c.scope)" }
}

# stdout is added to the model's context.
export def banner [input: record] {
  let sid = ($input.session_id? | default "unknown")
  let dir = (dir)
  mkdir ($dir | path join ".gates")

  let contexts = (
    ls $dir
    | where type == file and ($it.name | str ends-with ".md")
    | insert slug {|f| $f.name | path basename | str replace --regex '\.md$' '' }
    | insert days {|f| (((date now) - $f.modified) / 1day) | math floor }
    | insert scope {|f|
        let head = (try { open --raw $f.name | lines | first } catch { "" })
        if ($head | str contains "scope:") { $head | str replace --regex '^.*scope:\s*' '' | str trim } else { "" }
      }
    | sort-by modified --reverse
  )

  let recent = ($contexts | where days <= 7)
  let stale = ($contexts | where days > 7 and days <= 30)

  print "== TASK CONTEXTS (dense persistent memory for cheap resume; /ctx for schema) =="
  print $"Session id: ($sid)"
  print "Recent (≤7d):"
  if ($recent | is-empty) {
    print "  (none)"
  } else {
    for c in $recent { print (fmt $c) }
  }
  if (not ($stale | is-empty)) {
    print "Stale (8–30d):"
    for c in $stale { print (fmt $c) }
  }

  print r#'
GATE: a PreToolUse hook blocks EVERY tool except AskUserQuestion until a context is chosen this session. Resolve it as your FIRST action, before replying in prose and before starting the user's task (a task in the first message is NOT permission to skip this):
• If more than 3 contexts appear above, FIRST print one short prose line naming the overflow (every listed context except the 3 you'll show as options), since those aren't in the picker; the user selects one by typing its slug into the built-in Other field.
• Then call AskUserQuestion: ONE question, multiSelect false, header "Task ctx", question "Which task context for this session?". Options (the tool caps at 4): the 3 MOST-RECENT contexts above (label = slug, description = its "Nd · scope"), plus a final "None" option ("work without a task context"). Any other or older context, or a brand-new one, the user types as a slug via Other.
• Act on the answer. A slug whose file exists → Read ~/.local/share/claude-contexts/<slug>.md (auto-resolves the gate; treat it as ground truth for prior work and do not re-derive it). A slug with no file yet → create it from the /ctx skeleton (now active). "None" → Write an empty file at ~/.local/share/claude-contexts/.gates/<Session id above> to unblock.
WHILE working (context active): after each meaningful step, Edit the file: add new state AND fix/delete now-stale lines (prevents poisoning). N is future-only: fold finished steps into D/!/F and delete. Keep it dense and small (<~4KB, a hook caps it at 8KB): telegraphic, keys G/S/D/!/✗/F/N/Q (schema in /ctx). Reading and writing in ~/.local/share/claude-contexts/ is pre-authorized.'#
}

# Runs after the write, never as a PreToolUse deny: a file already over the cap
# stays over it after one shrinking Edit, so a deny would block its own cleanup.
export def size-cap [input: record] {
  let file = ($input.tool_input?.file_path? | default "")
  if not (($file | str starts-with (dir)) and ($file | str ends-with ".md")) { return null }

  let size = (try { ls -D $file | get 0.size } catch { return null })
  if $size <= 8kib { return null }

  {
    hookEventName: "PostToolUse"
    additionalContext: $"Context file ($file | path basename) is ($size / 1kib | math round) KB, over the 8 KB cap. Compress it now, before the next step: delete lines about finished work, keep one line for each decision that still constrains the task, and keep G, S, ! and N current. Repeat until the file is under the cap."
  }
}

# permissions.allow is ignored for writes under the protected ~/.claude dir; approve via PreToolUse instead.
def force-allow [reason: string] {
  { hookEventName: "PreToolUse", permissionDecision: "allow", permissionDecisionReason: $reason }
}

export def gate [input: record] {
  if (($env.CLAUDE_CTX_SKIP? | default "") != "") { return null }

  let sid = ($input.session_id? | default "")
  if $sid == "" { return null }

  let contexts = (dir)
  let gatedir = ($contexts | path join ".gates")
  try { mkdir $gatedir }
  let marker = ($gatedir | path join $sid)

  let tool = ($input.tool_name? | default "")
  let file = ($input.tool_input?.file_path? | default "")

  # The context picker must run while the gate is still unresolved.
  if ($tool == "AskUserQuestion") { return null }

  if ($file != "" and ($file | str starts-with $gatedir)) {
    return (force-allow "ctx: gate marker")
  }

  if (($tool in ["Read" "Edit" "Write"]) and ($file != "") and ($file | str starts-with $contexts) and ($file | str ends-with ".md")) {
    try { touch $marker }
    return (force-allow "ctx: context file")
  }

  if ($marker | path exists) { return null }

  let reason = $'Task-context gate unresolved — resolve before any other tool. Load or create a context in ~/.local/share/claude-contexts, or for "none" write an empty file at ~/.local/share/claude-contexts/.gates/($sid). See /ctx.'
  { hookEventName: "PreToolUse", permissionDecision: "deny", permissionDecisionReason: $reason }
}
