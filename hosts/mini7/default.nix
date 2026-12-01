{
  lib,
  pkgs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./restic.nix
  ];

  my.username = "p";
  networking.hostName = "mini7";
  networking.firewall.enable = lib.mkForce true;

  environment.systemPackages = with pkgs; [
    caddy
    docker
  ];

  boot.kernelParams = ["consoleblank=20"];

  system.stateVersion = "26.05";
}
