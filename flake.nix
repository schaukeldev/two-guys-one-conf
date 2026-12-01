{
  description = "two-guys-one-conf";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
  };

  outputs = inputs @ {
    self,
    home-manager,
    nix-darwin,
    nix-homebrew,
    nixpkgs,
  }: let
    # guy is optional, hosts without one configure everything themselves
    mkDarwin = {
      host,
      guy ? null,
    }:
      nix-darwin.lib.darwinSystem {
        specialArgs = {
          inherit self host guy inputs;
          isDarwin = true;
        };
        modules =
          [./modules/tuckr.nix]
          ++ nixpkgs.lib.optional (guy != null) ./guys/${guy}/default.nix
          ++ [
            ./modules/common.nix
            ./modules/darwin.nix
            nix-homebrew.darwinModules.nix-homebrew
            home-manager.darwinModules.home-manager
            ./modules/homebrew.nix
            ./hosts/${host}/default.nix
          ];
      };

    mkNixos = {
      host,
      guy,
    }:
      nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit self host guy inputs;
          isDarwin = false;
        };
        modules = [
          ./modules/tuckr.nix
          ./guys/${guy}/default.nix
          ./modules/common.nix
          ./modules/nixos.nix
          home-manager.nixosModules.home-manager
          ./hosts/${host}/default.nix
        ];
      };
  in {
    # nix fmt
    formatter = nixpkgs.lib.genAttrs ["aarch64-darwin" "x86_64-linux"] (
      system: nixpkgs.legacyPackages.${system}.alejandra
    );

    # host -> guy, rebuild with: sudo darwin-rebuild switch --flake ".#<host>"
    darwinConfigurations = builtins.mapAttrs (host: guy: mkDarwin {inherit host guy;}) {
      m2-air = "oskar";
      m2-air-p = "paul";
      m3-pro = "oskar";
      m4-mini = null;
      m4-pro = "paul";
    };

    # host -> guy, rebuild with: sudo nixos-rebuild switch --flake ".#<host>"
    nixosConfigurations = builtins.mapAttrs (host: guy: mkNixos {inherit host guy;}) {
      lserver = "oskar";
      mini7 = "paul";
    };
  };
}
