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

  my.username = "o";
  networking.hostName = "lserver";
  # caddy, docker and samba all rely on open ports
  networking.firewall.enable = false;
  networking.networkmanager.settings.connection."ipv6.addr-gen-mode" = 0;

  environment.systemPackages = with pkgs; [
    caddy
    lm_sensors
    mdadm
  ];

  boot.kernelParams = ["consoleblank=20"];
  hardware.bluetooth.enable = true;

  system.stateVersion = "23.11";
}
