{pkgs, ...}: {
  imports = [
    ./hardware-configuration.nix
    ./restic.nix
    ./newt.nix
  ];

  my.username = "p";
  networking.hostName = "mini7";

  environment.systemPackages = with pkgs; [
    caddy
  ];

  boot.kernelParams = ["consoleblank=20"];

  system.stateVersion = "26.05";
}
