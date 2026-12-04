{
  lib,
  pkgs,
  isDarwin,
  ...
}:
{
  environment.variables = {
    TUCKR_CUSTOM_TARGETS = "paul";
  };

  # system.defaults.screencapture.target = lib.mkForce "clipboard";

  my = {
    git = {
      userName = "Snoilt";
      userEmail = "paul@oellers.net";
    };
    ssh.authorizedKeys = import ./ssh-keys.nix;
  };
}
// lib.optionalAttrs isDarwin {
  # cli client, unlike the pangolin app it needs no system extension
  environment.systemPackages = [pkgs.pangolin-cli];

  homebrew = {
    masApps = {
      Xcode = 497799835;
      WireGuard = 1451685025;
    };
    brews = [
      "cmake"
      "dfu-util"
      "esptool"
      "opensc"
      "go-task"
      "gotestsum"
      "poppler"
      "ollama"
      "anomalyco/tap/opencode"
      "mole"
    ];
    casks = [
      "android-platform-tools"
      "audacity"
      "bambu-studio"
      "basictex"
      "battery-toolkit"
      "betterdisplay"
      "blender"
      "bruno"
      "codex"
      "codex-app"
      "dbeaver-community"
      "discord"
      "displaylink"
      "docker-desktop"
      "finicky"
      "ghostty"
      "google-chrome"
      "handy"
      "keepingyouawake"
      "leader-key"
      "mullvad-vpn"
      "miniconda"
      "obs"
      "obsidian"
      "omniwm"
      "openlogi"
      "pangolin"
      "prismlauncher"
      "raspberry-pi-imager"
      "raycast"
      "readdle-spark"
      "spotify"
      "stats"
      "steam"
      "telegram-desktop"
      "the-unarchiver"
      "thaw@beta"
      "ungoogled-chromium"
      "utm"
      "visual-studio-code"
      "vlc"
      "vorssaint"
      "zed"
      "zen"
    ];
  };
}
