{
  config,
  pkgs,
  ...
}: let
  user = config.my.username;
  # mount.cifs takes names as well as ids
  owner = "uid=${user},gid=${config.users.users.${user}.group}";
  automountOpts = "x-systemd.automount,noauto,x-systemd.idle-timeout=60,x-systemd.device-timeout=5s,x-systemd.mount-timeout=5s";
  dfreeScript = pkgs.writeShellScript "dfree.sh" ''
    # samba wants "<total> <available>" in 1K blocks. -P keeps long device names on one line
    ${pkgs.coreutils}/bin/df -Pk "$1" | ${pkgs.coreutils}/bin/tail -1 | ${pkgs.gawk}/bin/awk '{print $2" "$4}'
  '';
in {
  environment.systemPackages = with pkgs; [
    cifs-utils
  ];

  # sda -> fat 2tb
  # sdb -> crap 2tb
  # sdc -> trans0-2tb
  # sdd -> trans1-2tb
  fileSystems = {
    "/media/raids" = {
      device = "/dev/md0";
      fsType = "ext4";
      options = ["nofail" "x-systemd.device-timeout=30s"];
    };
    "/media/hserver-home" = {
      device = "//hserver/o";
      fsType = "cifs";
      options = [
        "${automountOpts},credentials=/etc/nixos/hosts/lserver/smb-secrets,${owner}"
      ];
    };
    "/media/hserver-2TB" = {
      device = "//hserver/2TB-SPINNINGRUST";
      fsType = "cifs";
      options = [
        "${automountOpts},credentials=/etc/nixos/hosts/lserver/smb-secrets,${owner}"
      ];
    };
    "/media/hserver-1TB-SSD" = {
      device = "//hserver/1TB-SSD";
      fsType = "cifs";
      options = [
        "${automountOpts},credentials=/etc/nixos/hosts/lserver/smb-secrets,${owner}"
      ];
    };
    "/media/hserver-tk2tb" = {
      device = "//hserver/TK-2TB";
      fsType = "cifs";
      options = [
        "${automountOpts},credentials=/etc/nixos/hosts/lserver/smb-secrets,${owner}"
      ];
    };
    "/media/hserver-paperless" = {
      device = "//hserver/paperless";
      fsType = "cifs";
      options = [
        "${automountOpts},credentials=/etc/nixos/hosts/lserver/smb-secrets,${owner}"
      ];
    };
  };

  services.samba = {
    enable = true;
    openFirewall = true;
    settings = {
      global = {
        workgroup = "WORKGROUP";
        "server string" = "smbnix";
        "netbios name" = "smbnix";
        security = "user";
        # note: localhost is the ipv6 localhost ::1
        "hosts allow" = "192.168.21.0/24 10.10.4.0/24 127.0.0.1 localhost";
        "hosts deny" = "0.0.0.0/0";
        "guest account" = "nobody";
        "map to guest" = "bad user";
        "dfree command" = "${dfreeScript}";
        "dfree cache time" = "60";
        # create mask strips the x bit, so without this windows can't run .exe files
        "acl allow execute always" = "yes";
      };
      home = {
        path = config.my.home;
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = user;
      };
      raids = {
        path = "/media/raids";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = user;
      };
      paperless = {
        path = "${config.my.home}/container-data/paperless/consume";
        browseable = "yes";
        "read only" = "no";
        "guest ok" = "no";
        "create mask" = "0644";
        "directory mask" = "0755";
        "force user" = user;
      };
    };
  };

  services.samba-wsdd = {
    enable = true;
    openFirewall = true;
  };
}
