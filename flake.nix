{
  description = "two-guys-one-conf";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    nix-darwin.url = "github:nix-darwin/nix-darwin/master";
    nix-darwin.inputs.nixpkgs.follows = "nixpkgs";
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    nix-homebrew.inputs.brew-src.follows = "brew-src";
    home-manager.url = "github:nix-community/home-manager";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    # encrypted secrets, decrypted on activation. only imported by hosts that use it
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";

    # homebrew itself, a release tag so it reports its version. homebrew-core needs a recent
    # brew, so the update-flake workflow moves this to the latest release along with the taps
    brew-src = {
      url = "github:Homebrew/brew/7.0.19";
      flake = false;
    };

    # homebrew taps, pinned so every machine installs the same versions.
    # any non-flake "github:owner/homebrew-*" input is picked up as a tap by modules/homebrew.nix
    # tap names are lowercased, so "owner/tap/name" brews and casks must be written in lowercase
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    tap-66hex-frame = {
      url = "github:66HEX/homebrew-frame";
      flake = false;
    };
    tap-anomalyco-tap = {
      url = "github:anomalyco/homebrew-tap";
      flake = false;
    };
    tap-mhaeuser-mhaeuser = {
      url = "github:mhaeuser/homebrew-mhaeuser";
      flake = false;
    };
    tap-nikitabobko-tap = {
      url = "github:nikitabobko/homebrew-tap";
      flake = false;
    };
    tap-saffsanity-sill = {
      url = "github:saffsanity/homebrew-sill";
      flake = false;
    };
    tap-tinygo-org-tools = {
      url = "github:tinygo-org/homebrew-tools";
      flake = false;
    };
  };

  outputs = inputs @ {
    self,
    home-manager,
    nix-darwin,
    nix-homebrew,
    nixpkgs,
    ...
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
          nixpkgs.lib.optional (guy != null) ./guys/${guy}/default.nix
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
      guy ? null,
    }:
      nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit self host guy inputs;
          isDarwin = false;
        };
        modules =
          nixpkgs.lib.optional (guy != null) ./guys/${guy}/default.nix
          ++ [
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
      schaukelserver = null;
    };
  };
}
