{
  lib,
  pkgs,
  ...
}: {
  imports = [
    ./hardware-configuration.nix
    ./raid.nix
    ./system-configuration.nix
  ];

  networking.hostName = "lserver";
  networking.networkmanager.settings.connection."ipv6.addr-gen-mode" = 0;

  environment.systemPackages = with pkgs; [
    caddy
    docker
    lm_sensors
    mdadm
  ];

  boot.kernelParams = ["consoleblank=20"];
  hardware.bluetooth.enable = true;

  system.stateVersion = "23.11";
}
