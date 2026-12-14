# hetzner cloud vps (x86), shared by paul and oskar. has no guy, so everything a guy would set
# lives here: one shared account that both guys' ssh keys log in to, no git identity (commits
# made on this box are unsigned) and only the shared dotfiles.
{lib, ...}: {
  imports = [
    ./hardware-configuration.nix
  ];

  my.username = "schaukel";
  my.ssh.authorizedKeys = import ../../guys/oskar/ssh-keys.nix ++ import ../../guys/paul/ssh-keys.nix;

  networking.hostName = "schaukelserver";

  # - boot -------------------------------------------------------------------------------

  # hetzner cloud boots x86 vms through legacy bios, not uefi
  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;
  boot.loader.grub = {
    enable = true;
    device = "/dev/sda";
  };

  # - network ----------------------------------------------------------------------------

  # static addresses through systemd-networkd instead of networkmanager. hetzner routes the
  # ipv4 /32 through 172.31.1.1, which isn't in any subnet of the vm, so the route is on-link.
  # ipv6 goes through the link-local fe80::1
  networking.networkmanager.enable = lib.mkForce false;
  networking.useDHCP = false;
  networking.useNetworkd = true;

  systemd.network.networks."10-public" = {
    matchConfig.Name = "enp1s0";
    address = [
      "167.233.106.103/32"
      "2a01:4f8:c012:41d7::1/64"
    ];
    routes = [
      {
        Gateway = "172.31.1.1";
        GatewayOnLink = true;
      }
      {Gateway = "fe80::1";}
    ];
    linkConfig.RequiredForOnline = "routable";
  };

  networking.nameservers = [
    "185.12.64.1"
    "185.12.64.2"
    "2a01:4ff:ff00::add:1"
    "2a01:4ff:ff00::add:2"
  ];

  # ssh is opened by services.openssh, 80/443 for a reverse proxy
  networking.firewall.allowedTCPPorts = [80 443];

  # 1 gb of ram isn't enough to evaluate this flake. created by hand before the install, which
  # needed it too
  swapDevices = [
    {
      device = "/var/lib/swapfile";
      size = 4 * 1024;
    }
  ];

  # the nixos release the server was installed with, don't bump it afterwards
  system.stateVersion = "26.05";
}
