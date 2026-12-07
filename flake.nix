{
  description = "Bigo's Nix configuration flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixpkgs-unstable";
    nixpkgs-stable.url = "github:nixos/nixpkgs/nixos-25.05";
    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nixgl = {
      url = "github:nix-community/nixGL";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    tokio-console.url = "github:tokio-rs/console";
    mash.url = "github:crisidev/mash";
  };

  outputs =
    {
      home-manager,
      nixgl,
      nixpkgs,
      ...
    }@inputs:
    let
      system = "x86_64-linux";
      pkgs = import nixpkgs { inherit system; };

      # Servers: plain nixpkgs, no falcon-specific inputs leaked in. common.nix
      # still needs `inputs.nixpkgs` for nix.nixPath/nix.registry.
      mkServer =
        modules:
        home-manager.lib.homeManagerConfiguration {
          inherit pkgs modules;
          extraSpecialArgs.inputs = { inherit nixpkgs; };
        };

      # Falcon: nixGL + mash overlays, full inputs for flake packages
      falconPkgs = import nixpkgs {
        inherit system;
        overlays = [
          nixgl.overlay
          inputs.mash.overlays.default
        ];
      };

      corelliaModules = [ ./home/corellia.nix ];
    in
    {
      # Available through `home-manager --flake .#host switch`
      homeConfigurations = {
        falcon = home-manager.lib.homeManagerConfiguration {
          pkgs = falconPkgs;
          extraSpecialArgs = { inherit inputs; };
          modules = [ ./home/falcon.nix ];
        };
        corellia = mkServer corelliaModules;
        tatooine = mkServer corelliaModules;
        mandalore = mkServer corelliaModules;
        coruscant = mkServer corelliaModules;
        kamino = mkServer corelliaModules;
        razor = mkServer [ ./home/razor.nix ];
        scarif = mkServer [ ./home/scarif.nix ];
      };

      # Reusable from other flakes (e.g. a private work config) without them
      # living in this repo: import a module and set `identity`/`dotfiles.repoDir`
      # on top. They expect nixgl's overlay in pkgs (see `overlays.default`) and
      # `inputs` (at least `inputs.nixpkgs`) in extraSpecialArgs.
      homeModules = {
        common = ./home/common.nix;
        workstation = ./home/profiles/workstation.nix;
        luks-tpm = ./home/programs/luks-tpm.nix;
      };
      overlays.default = nixgl.overlay;

      formatter.${system} = pkgs.nixfmt;
    };
}
