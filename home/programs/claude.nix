{ config, ... }:
let
  claudeDir = ../claude;
  repoClaudeDir = "${config.dotfiles.repoDir}/home/claude";
  inherit (config.programs.claude-code) configDir;
in
{
  programs.claude-code = {
    enable = true;
    # Claude Code uses its native self-updating install (~/.local/bin/claude);
    # the nixpkgs build lags behind and would shadow it in PATH.
    package = null;
    # Pulls in RTK.md, which `rtk init` writes and keeps up to date itself.
    context = claudeDir + "/CLAUDE.md";
  };

  home.file = {
    "${configDir}/CLAUDE.md".force = true;
    # Imported from CLAUDE.md (@STYLE.md), so it has to sit next to it.
    "${configDir}/STYLE.md" = {
      source = claudeDir + "/STYLE.md";
      force = true;
    };
    # settings.json is deliberately unmanaged: Claude Code rewrites it
    # (/model, /config, plugins, permission grants, auto-mode environment)
    # and replaces any symlink with a regular file when it does.
  };

  # Linked to the repo copy too: claude-powerline reloads its config on change,
  # so edits apply without a switch.
  xdg.configFile."claude-powerline/config.json" = {
    source = config.lib.file.mkOutOfStoreSymlink "${repoClaudeDir}/powerline.json";
    force = true;
  };
}
