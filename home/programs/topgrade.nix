{ ... }:
{
  # topgrade — ported 1:1 from home/.config/topgrade.toml.
  programs.topgrade = {
    enable = true;
    settings = {
      misc = {
        set_title = true;
        display_time = true;
        disable = [
          "containers"
          "home_manager"
          "pnpm"
          "poetry"
          "snap"
          "toolbx"
          "uv"
        ];
        ignore_failures = [ "git_repos" ];
      };

      git = {
        max_concurrency = 5;
        repos = [
          "~/.homesick/repos/homeshick"
          "~/.homesick/repos/dotfiles"
          "~/.homesick/repos/lazyvim"
        ];
        arguments = "--ff-only --rebase --autostash";
      };

      python.enable_pip_review = true;
    };
  };
}
