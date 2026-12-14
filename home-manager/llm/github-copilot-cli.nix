{
  config,
  inputs,
  pkgs,
  ...
}:
let
  herdrHook = "${pkgs.herdr}/share/herdr/integrations/copilot/herdr-agent-state.sh";
  commonLlmSettings = import ./default.nix {
    inherit pkgs;
    basePath = ./.;
    mattPocockSkillsSource = inputs.matt-pocock-skills;
  };

  # Derive Copilot-compatible agent files by stripping OpenCode-only frontmatter
  # fields (mode, model, temperature, tools, permission). The prompt body is
  # preserved exactly. YAML block scalars (description: |) are preserved by
  # continuing to emit indented continuation lines until a non-indented key is
  # encountered. A copilot-tools: field (YAML inline list) is translated to
  # tools: so agents can declare a Copilot-compatible tool allowlist alongside
  # the OpenCode permission block.
  toCopilotAgent =
    name: path:
    pkgs.runCommand "${name}.md" { } ''
      awk '
        BEGIN { in_front = 0; done = 0; in_desc = 0; in_oc_block = 0 }
        /^---$/ {
          if (!in_front) { in_front = 1; print; next }
          if (!done) { done = 1; in_front = 0; in_desc = 0; in_oc_block = 0; print; next }
        }
        in_front && !done {
          if (in_desc) {
            if (/^[[:space:]]/) { print; next }
            in_desc = 0
          }
          if (in_oc_block) {
            if (/^[[:space:]]/) { next }
            in_oc_block = 0
          }
          if (/^name: /) { print "name: ${name}"; next }
          if (/^description:/) { in_desc = 1; print; next }
          if (/^copilot-tools:/) { sub(/^copilot-tools:/, "tools:"); print; next }
          if (/^tools:/ || /^permission:/) { in_oc_block = 1; next }
          if (/^mode: / || /^model: / || /^temperature: /) { next }
          next
        }
        { print }
      ' ${path} > $out
    '';

  # Agents whose OpenCode permission blocks cannot be safely translated to
  # Copilot CLI format and must be excluded from the Copilot export. These
  # agents use permission: ask to require user confirmation at the tool layer;
  # toCopilotAgent strips that block, which would silently remove the safety
  # guarantee. They remain available in OpenCode only.
  copilotExcludedAgents = [
    "chicken" # requires permission: ask for bash/edit
    "fix-agent" # requires permission: ask for bash/edit/write
    "planner" # requires permission: ask for most edit paths
    "security-auditor" # requires permission: ask for bash
    "technical-writer" # requires permission: ask for edit
  ];

  copilotAgents = pkgs.lib.mapAttrs toCopilotAgent (
    pkgs.lib.filterAttrs (name: _: !(builtins.elem name copilotExcludedAgents)) commonLlmSettings.agents
  );
in
{
  home.file."${config.programs.github-copilot-cli.configDir}/hooks/herdr-agent-state.sh" =
    pkgs.lib.mkIf config.programs.herdr.enable
      { source = herdrHook; };

  programs.github-copilot-cli = {
    enable = true; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.enable
    enableMcpIntegration = true; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.enableMcpIntegration
    package = pkgs.github-copilot-cli; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.package # https://search.nixos.org/packages?channel=unstable&type=packages&show=github-copilot-cli
    agents = copilotAgents; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.agents
    configDir =
      if config.home.preferXdgDirectories then
        "${config.xdg.configHome}/copilot"
      else
        "${config.home.homeDirectory}/.copilot"; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.configDir
    context = commonLlmSettings.context; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.context
    lspServers = { }; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.lspServers
    mcpServers = {
      github-copilot = {
        type = "http";
        url = "https://api.githubcopilot.com/mcp/";
      };
    }; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.mcpServers
    settings = {
      # @upstream-issue https://github.com/github/copilot-cli/issues/4576
      includeCoAuthoredBy = false;
      hooks = pkgs.lib.optionalAttrs config.programs.herdr.enable {
        SessionStart = [
          {
            command = "${pkgs.lib.getExe pkgs.bash} ${pkgs.lib.escapeShellArg "${config.programs.github-copilot-cli.configDir}/hooks/herdr-agent-state.sh"}";
            timeoutSec = 10;
            type = "command";
          }
        ];
      };
    }; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.settings
    skills = commonLlmSettings.skills; # https://nix-community.github.io/home-manager/options.xhtml#opt-programs.github-copilot-cli.skills
  };
}
