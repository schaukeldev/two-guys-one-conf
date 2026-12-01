# values shared by the m4-mini modules. not a module, import it with
#   shared = import ./shared.nix {inherit config lib;};
{
  config,
  lib,
}: let
  dockerDir = "/Users/Shared/docker";
in {
  # members can use ci's docker through the relay socket in ci.nix
  dockerGroup = "docker-access";
  inherit dockerDir;
  dockerSocket = "${dockerDir}/docker.sock";

  # launchd jobs don't get the login shell PATH, so they'd miss nix and brew tools
  servicePath = user:
    lib.concatStringsSep ":" [
      "${config.homebrew.prefix}/bin"
      "${config.homebrew.prefix}/sbin"
      "/etc/profiles/per-user/${user}/bin"
      "/run/current-system/sw/bin"
      "/nix/var/nix/profiles/default/bin"
      "/usr/local/bin"
      "/usr/bin"
      "/bin"
      "/usr/sbin"
      "/sbin"
    ];
}
