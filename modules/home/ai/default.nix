{
  pkgs,
  inputs,
  ...
}:
let
  hooks = import ./hooks.nix { inherit pkgs inputs; };

  # `-n`/`--no-config-file` would silently override `--config`, so the wrapper
  # passes `--config` alone.
  nua = pkgs.writeShellScriptBin "nua" ''
    exec ${pkgs.nushell}/bin/nu --config ${../../../ai/agent.nu} -c "$*"
  '';

  # The bundled hooks.json, the lint command the hooks tell the agent to run,
  # and SKILL.md all spawn a bare `node`, which the profile PATH lacks. The
  # runner's PATH lookup of `python3` lands on the /usr/bin CLT stub wherever
  # the profile is missing from PATH. The Stop entry duplicates the ste-gate
  # hook declared in settings.json.
  node = "${pkgs.nodejs-slim}/bin/node";
  ste = pkgs.runCommand "asd-ste100-skill" { nativeBuildInputs = [ pkgs.jq ]; } ''
    cp -r ${inputs.ste-kit}/videos/ep01-the-cure-for-ai-slop/asd-ste100 $out
    chmod -R u+w $out
    jq 'del(.hooks.Stop)
        | (.hooks[][].hooks[] | select(.command == "node")).command
          = "${node}"' \
      $out/hooks/hooks.json > hooks.json
    mv hooks.json $out/hooks/hooks.json
    substituteInPlace $out/hooks/ste-inject.py --replace-fail 'node "{runner}"' '${node} "{runner}"'
    substituteInPlace $out/hooks/ste-refresh.py --replace-fail 'first: node ' 'first: ${node} '
    substituteInPlace $out/SKILL.md --replace-fail 'node hooks/' '${node} hooks/'
    substituteInPlace $out/hooks/run-python.cjs --replace-fail 'command: "python3"' 'command: "${pkgs.python3}/bin/python3"'
  '';

  # Upstream ships no disable-model-invocation and its description auto-triggers
  # on phrases like "be brief"; patched to manual-only.
  caveman = pkgs.runCommand "caveman-skill" { } ''
    cp -r ${inputs.caveman}/skills/caveman $out
    chmod -R u+w $out
    sed -i '/^name: caveman$/a disable-model-invocation: true' $out/SKILL.md
  '';
in
{
  home.packages = [
    pkgs.claude-code
    pkgs.graphify
    pkgs.ipbox
    pkgs.ripgrep
    pkgs.rtk
    nua
  ];

  home.file = {
    ".claude/CLAUDE.md".source = ../../../ai/CLAUDE.md;
    ".claude/skills/review-brief".source = ../../../ai/skills/review-brief;
    ".claude/skills/finish-pr".source = ../../../ai/skills/finish-pr;
    ".claude/skills/address-review".source = ../../../ai/skills/address-review;
    ".claude/skills/restack".source = ../../../ai/skills/restack;
    ".claude/skills/implement".source = ../../../ai/skills/implement;
    ".claude/skills/ctx".source = ../../../ai/skills/ctx;
    ".claude/skills/ipbox".source = ../../../ai/skills/ipbox;
    ".claude/skills/bdd".source = ../../../ai/skills/bdd;
    ".claude/skills/humanizer".source = inputs.humanizer;
    ".claude/skills/graphify".source = "${pkgs.graphify-skill}/skills/graphify";
    ".claude/skills/grilling".source = "${inputs.mattpocock-skills}/skills/productivity/grilling";
    ".claude/skills/wayfinder".source = "${inputs.mattpocock-skills}/skills/engineering/wayfinder";
    ".claude/skills/domain-modeling".source = "${inputs.mattpocock-skills}/skills/engineering/domain-modeling";
    ".claude/skills/research".source = "${inputs.mattpocock-skills}/skills/engineering/research";
    ".claude/skills/prototype".source = "${inputs.mattpocock-skills}/skills/engineering/prototype";
    ".claude/skills/tdd".source = "${inputs.mattpocock-skills}/skills/engineering/tdd";
    ".claude/skills/codebase-design".source = "${inputs.mattpocock-skills}/skills/engineering/codebase-design";
    ".claude/skills/asd-ste100".source = ste;
    ".claude/skills/caveman".source = caveman;

    "Library/Application Support/rtk/config.toml".text = ''
      [hooks]
      exclude_commands = ["nu", "nua"]
    '';

    ".claude/settings.json".text = builtins.toJSON {
      permissions.allow = [
        "AskUserQuestion"
        "Read(~/.local/share/claude-contexts/**)"
        "Edit(~/.local/share/claude-contexts/**)"
        "Edit(~/.local/share/claude-contexts/.gates/**)"
        "Read(~/.local/share/claude-briefs/**)"
        "Edit(~/.local/share/claude-briefs/**)"
      ];
      # `autoCompactEnabled` lives in ~/.claude.json, which Claude Code rewrites at
      # runtime, so the env var is the declarative switch.
      env.DISABLE_AUTO_COMPACT = "1";
      outputStyle = "Concise";
      tui = "fullscreen";
      mcpServers.linear = {
        type = "sse";
        url = "https://mcp.linear.app/sse";
      };
      # `claude plugin install` writes enabledPlugins into this file, which is a
      # read-only store symlink — so the agterm plugin is declared instead.
      extraKnownMarketplaces.agterm.source = {
        source = "github";
        repo = "umputun/agterm";
      };
      enabledPlugins."agterm@agterm" = true;
      inherit hooks;
    };
  };
}
