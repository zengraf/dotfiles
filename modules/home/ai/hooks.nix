{ pkgs, inputs }:
let
  claudeHook = "${pkgs.claude-hooks}/bin/claude-hook";

  # ste-gate falls back to ~/.claude/skills/asd-ste100/scripts/ste-lint.py (our
  # symlink) and writes its state under ~/.claude/ste-gate/, so running it from
  # the read-only store is safe.
  steGate = "${pkgs.python3}/bin/python3 ${inputs.ste-kit}/videos/ep01-the-cure-for-ai-slop/asd-ste100/hooks/ste-gate.py";

  # agterm's Help ▸ Install Agent Status Hooks does an atomic write to
  # ~/.claude/settings.json, replacing the store symlink — so its registrations
  # are mirrored here, pointing at the scripts bundled with the app. The script
  # exits silently when AGTERM_SESSION_ID is unset (any other terminal). The
  # installer bakes the agtermctl path into its copy. The bundled original
  # falls back to `agtermctl` on PATH, which only Homebrew provides.
  agtermStatus = "AGTERMCTL=/Applications/agterm.app/Contents/MacOS/agtermctl /Applications/agterm.app/Contents/Resources/agent-status/agterm-claude-status.sh";

  commandHook = command: {
    type = "command";
    inherit command;
  };
in
{
  SessionStart = [
    {
      matcher = "startup|resume|clear";
      hooks = [ (commandHook "${claudeHook} session-start") ];
    }
  ];

  UserPromptSubmit = [
    {
      hooks = [ (commandHook "${agtermStatus} active --blink") ];
    }
  ];

  PreToolUse = [
    {
      matcher = ".*";
      hooks = [ (commandHook "${claudeHook} pre-tool-use") ];
    }
    {
      matcher = "Bash";
      hooks = [ (commandHook "${pkgs.rtk}/bin/rtk hook claude") ];
    }
  ];

  PostToolUse = [
    {
      matcher = "Edit|Write";
      hooks = [ (commandHook "${claudeHook} post-tool-use") ];
    }
    {
      hooks = [ (commandHook "${agtermStatus} active --blink") ];
    }
  ];

  Stop = [
    {
      hooks = [
        (commandHook "${steGate}")
        (commandHook "${agtermStatus} completed --auto-reset")
      ];
    }
  ];

  Notification = [
    {
      matcher = "permission_prompt";
      hooks = [ (commandHook "${agtermStatus} blocked") ];
    }
  ];
}
