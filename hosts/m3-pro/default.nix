{config, ...}: {
  imports = [../../modules/work-mac.nix];

  nixpkgs.hostPlatform = "aarch64-darwin";
  my.username = "o";

  networking = {
    hostName = "LMDT001849997";
    computerName = "LMDT001849997";
    localHostName = "LMDT001849997";
  };

  system.defaults.CustomUserPreferences."NSGlobalDomain" = {
    NSColorSimulateHardwareAccent = null;
    NSColorSimulatedHardwareEnclosureNumber = null;
    AppleAccentColor = 6;
  };

  system.defaults.dock.persistent-apps = [
    "/System/Applications/Messages.app"
    "/Applications/Spark Desktop.app"
    "/System/Applications/Photos.app"
    "/System/Applications/System Settings.app"
    "/Applications/Microsoft Teams.app"
    "/Applications/Microsoft Outlook.app"
    "/Applications/Google Chrome.app"
    "/Applications/Brave Browser.app"
    "/Applications/Visual Studio Code.app"
    "/Applications/iTerm.app"
    "/Applications/Obsidian.app"
    "/Users/${config.my.username}/Applications/Brave Browser Apps.localized/WhatsApp Web.app"
    "/Applications/Telegram Desktop.app"
    "/Applications/Spotify.app"
    "/Applications/Xcode.app"
    "/Applications/BambuStudio.app"
  ];
}
