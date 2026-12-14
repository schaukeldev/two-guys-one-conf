{
  pkgs,
  lib,
  config,
  host,
  inputs,
  isDarwin,
  ...
}: let
  repoDir =
    if isDarwin
    then "/etc/nix-darwin"
    else "/etc/nixos";

  ytDlpUrl =
    if isDarwin
    then "https://github.com/yt-dlp/yt-dlp-nightly-builds/releases/latest/download/yt-dlp_macos"
    else "https://github.com/yt-dlp/yt-dlp-nightly-builds/releases/latest/download/yt-dlp_linux";

  ytDlpAuto = pkgs.writeShellScriptBin "yt-dlp" ''
    set -euo pipefail

    BIN="$HOME/.cache/yt-dlp/yt-dlp"
    MAX_AGE=$((48 * 60 * 60)) # 48 hours
    NOW=$(date +%s)

    stat_mtime() {
      stat -f %m "$1" 2>/dev/null || stat -c %Y "$1"
    }

    needs_update() {
      [ ! -x "$BIN" ] && return 0
      LAST=$(stat_mtime "$BIN")
      [ $((NOW - LAST)) -ge "$MAX_AGE" ]
    }

    if needs_update; then
      mkdir -p "$(dirname "$BIN")"
      curl -fL ${ytDlpUrl} -o "$BIN.tmp"
      chmod +x "$BIN.tmp"
      mv "$BIN.tmp" "$BIN"
    fi

    exec "$BIN" "$@"
  '';
in {
  options.my.username = lib.mkOption {
    type = lib.types.str;
    description = "Primary user name used across hosts/platforms.";
  };
  options.my.home = lib.mkOption {
    type = lib.types.str;
    readOnly = true;
    default = config.users.users.${config.my.username}.home;
    defaultText = lib.literalExpression "config.users.users.\${config.my.username}.home";
    description = "Home directory of the primary user.";
  };
  options.my.git = {
    userName = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Git user.name to set for the primary user. Null disables identity and signing.";
    };
    userEmail = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "Git user.email to set for the primary user.";
    };
  };
  options.my.ssh = {
    authorizedKeys = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      description = "SSH authorized keys for the primary user.";
    };
  };

  config = {
    nix = {
      settings.experimental-features = ["nix-command" "flakes"];
      nixPath = ["nixpkgs=${inputs.nixpkgs}"];
    };

    home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      users.${config.my.username} = {
        home.stateVersion = "24.05";
        programs.git = {
          enable = true;
          settings =
            {
              pull.rebase = true;
              rebase.autoStash = true;
              init.defaultBranch = "main";
            }
            // lib.optionalAttrs (config.my.git.userName != null) {
              gpg.format = "ssh";
              user.signingkey = "${config.my.home}/.ssh/id_ed25519.pub";
              commit.gpgsign = true;
              tag.gpgsign = true;
              user.name = config.my.git.userName;
              user.email = config.my.git.userEmail;
            };
        };
      };
    };

    programs.zsh.enable = true;
    users.users.${config.my.username} = {
      shell = pkgs.zsh;
      openssh.authorizedKeys.keys = config.my.ssh.authorizedKeys;
    };

    environment.variables = {
      # tuckr looks for a "dotfiles" directory in here
      TUCKR_HOME = repoDir;
      # used by the r alias, the host name doesn't match the flake attribute on every host
      SYSTEM_FLAKE = "${repoDir}#${host}";
    };

    fonts.packages = with pkgs; [
      nerd-fonts.fira-code
      nerd-fonts.jetbrains-mono
      nerd-fonts.comic-shanns-mono
    ];

    environment.systemPackages = with pkgs; [
      age
      alejandra
      btop
      bun
      croc
      curl
      deno
      dust
      esphome
      ffmpeg
      gh
      git
      go
      goreleaser
      gow
      lazydocker
      nixd
      nodejs_24
      pnpm
      ripgrep
      sops
      tree
      tuckr
      unzip
      uv
      wget
      zip

      ytDlpAuto
      ni # @antfu/ni
    ];
  };
}
