# Ubuntu GNOME workstation: everything falcon has that isn't tied to the
# machine or the user, so another flake (the work one) can reuse it by
# importing `homeModules.workstation` and adding its own identity on top.
{
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../common.nix
    ../theme
    ../programs/flatpak.nix
    ../programs/fonts.nix
    ../programs/gh.nix
    ../programs/ghostty.nix
    ../programs/gnome.nix
    ../programs/touchpad-scroll.nix
    ../programs/gpg.nix
    ../programs/k9s.nix
    ../programs/kitty.nix
    ../programs/lazygit.nix
    ../programs/mimeapps.nix
    ../programs/claude.nix
    ../programs/dotnet.nix
    ../programs/node.nix
    ../programs/python.nix
    ../programs/qt.nix
    ../programs/rust.nix
    ../programs/topgrade.nix
    ../programs/xdg-config.nix
    ../programs/zathura.nix
    ../programs/zellij.nix
  ];

  config = {
    home.packages = with pkgs; [
      age
      argonaut
      ansible
      argocd
      #aseprite
      awscli2
      brightnessctl
      clang_19
      cmake
      cmctl
      curl
      d2
      deadnix
      delta
      direnv
      eza
      fastfetch
      fd
      feh
      figlet
      file
      font-awesome
      fzf
      glab
      glibc
      glow
      go
      heaptrack
      htop
      hwinfo
      hyfetch
      hyperfine
      imagemagick
      iotop
      jdk
      jq
      just
      k3sup
      kubectl
      kubectl-cnpg
      kubectx
      kubernetes-helm
      kyverno
      lua51Packages.lua
      luarocks
      meson
      mkdocs
      #mosh
      nerd-fonts.symbols-only
      nix-direnv
      nix-output-monitor
      nixd
      nixfmt
      nixgl.auto.nixGLDefault
      nixgl.nixGLIntel
      ninja
      openssl
      opencode
      pkg-config
      poppler
      protobuf
      redis
      ripgrep
      ruby
      rubyPackages.rails
      scaleway-cli
      socat
      sops
      statix
      stern
      strace
      tokei
      #trunk
      tzupdate
      valgrind
      wev
      which
      yamllint
      ydotool
      yq-go
      xvfb
      zenith
      zoxide
      zstd
    ];

    nixGLPrefixIntel = "${pkgs.nixgl.nixGLIntel}/bin/nixGLIntel";

    # nixGLPrefixAuto = "${pkgs.nixgl.auto.nixGLDefault}/bin/nixGL";
    # nixGLPrefixNvidia = "${pkgs.nixgl.auto.nixGLNvidia}/bin/nixGLNvidia-560.35.03";

    home = {
      sessionVariables = {
        PKG_CONFIG_PATH = "${pkgs.openssl.dev}/lib/pkgconfig:$PKG_CONFIG_PATH";
        OPENSSL_DIR = "${pkgs.openssl.dev}";
        OPENSSL_LIB_DIR = "${pkgs.openssl.out}/lib";
        OPENSSL_INCLUDE_DIR = "${pkgs.openssl.dev}/include";
        UV_HTTP_TIMEOUT = "600";
        NIXPKGS_ALLOW_UNFREE = "1";
      };
      file.".local/bin/uv".source = "${pkgs.uv}/bin/uv";
      # Guarded: bob is a cargo install, not every machine has it yet.
      activation.updateNeovim = lib.mkAfter ''
        if [ -x $HOME/.cargo/bin/bob ]; then
          $HOME/.cargo/bin/bob update
        fi
      '';
      extraOutputsToInstall = [ "dev" ];
    };

    programs.direnv.enableZshIntegration = true;

    # btop's bundled Tokyo Night Storm theme; no theme background, so kitty's
    # translucency shows through like the rest of the terminal tools.
    programs.btop = {
      enable = true;
      settings = {
        color_theme = "tokyo-storm";
        theme_background = false;
      };
    };
  };
}
