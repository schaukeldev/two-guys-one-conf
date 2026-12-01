{config, ...}: {
  nix-homebrew = {
    enable = true;
    user = config.my.username;
    enableRosetta = true;
    autoMigrate = true;
  };

  homebrew = {
    enable = true;
    # caskArgs.no_quarantine = true;
    global = {
      autoUpdate = false;
    };
    onActivation = {
      cleanup = "zap";
      upgrade = false;
    };
    brews = ["mas"];
  };
}
