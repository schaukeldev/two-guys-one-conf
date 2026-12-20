# komodo periphery agent, connects outbound to komodo core. self-contained so it can be
# removed by deleting this file and its import in default.nix.
#
# first connect: create an onboarding key in core (server settings), then on this box
#   mkdir -p ~/.config/komodo && pbpaste > ~/.config/komodo/onboarding.key
#   sudo launchctl kickstart -k system/org.nixos.komodo-periphery
# once the server exists in core, the key file can be deleted. docker desktop has to be
# running in ci's session for container management (see ci.nix).
#
# periphery runs as o, so its keys stay in o's private home. stacks and their volumes live
# in /Users/Shared/komodo instead, because docker runs as ci and can only mount what ci can
# read. that folder belongs to the docker-access group.
{
  config,
  lib,
  pkgs,
  ...
}: let
  shared = import ./shared.nix {inherit config lib;};

  userHome = config.my.home;
  logDir = "${userHome}/Library/Logs";
  keyDir = "${userHome}/komodo/keys";
  rootDir = "/Users/Shared/komodo";
  dockerData = "${rootDir}/data";
  onboardingKeyFile = "${userHome}/.config/komodo/onboarding.key";
  # periphery's own docker config. o's has credsStore = desktop, which writes registry
  # logins to the login keychain, and a daemon can't (keychain error -61). without a
  # credsStore they go into this config.json, in o's private home. periphery logs in
  # again before every deploy, so it's rewritten on each switch
  dockerConfigDir = "${userHome}/.config/komodo/docker";
  dockerConfig = builtins.toJSON {
    # a config without any auths still gets the platform default (osxkeychain), since
    # docker-credential-osxkeychain is in PATH. any entry here turns that off
    auths."placeholder.invalid" = {};
    # compose, buildx etc. come with docker desktop
    cliPluginsExtraDirs = ["/Applications/Docker.app/Contents/Resources/cli-plugins"];
  };

  # nixpkgs' komodo, which can lag behind core, so core may show a version mismatch. that's
  # only a warning. the official periphery-apple release isn't a drop-in alternative: it
  # links homebrew's openssl and reports itself as v0.0.0
  periphery = pkgs.komodo;

  peripheryConfig = (pkgs.formats.toml {}).generate "periphery.config.toml" {
    root_directory = rootDir;
    # both default to ${rootDir}/keys, which ci could read
    private_key = "file:${keyDir}/periphery.key";
    core_public_keys = ["file:${keyDir}/core.pub"];
    core_address = "https://komodo.wein.lol";
    connect_as = "m4-mini";
    default_terminal_command = "zsh";
  };

  # the onboarding key is a secret, so it's only read from a local file when present
  peripheryWithKey = pkgs.writeShellScript "komodo-periphery" ''
    set -euo pipefail

    if [ -s "${onboardingKeyFile}" ]; then
      export PERIPHERY_ONBOARDING_KEY_FILE="${onboardingKeyFile}"
    fi

    exec ${periphery}/bin/periphery --config-path ${peripheryConfig}
  '';
in {
  # setgid, so files periphery creates keep the docker-access group and ci's docker can
  # read them
  system.activationScripts.postActivation.text = lib.mkAfter ''
    mkdir -p ${dockerData}
    chown ${config.my.username}:${shared.dockerGroup} ${rootDir} ${dockerData}
    chmod 2770 ${rootDir} ${dockerData}

    mkdir -p ${dockerConfigDir}
    printf '%s\n' ${lib.escapeShellArg dockerConfig} > ${dockerConfigDir}/config.json
    chown -R ${config.my.username}:staff ${userHome}/.config/komodo
    chmod 700 ${userHome}/.config/komodo ${dockerConfigDir}
    chmod 600 ${dockerConfigDir}/config.json
  '';

  # a daemon running as o rather than o's agent, so it's up from boot whoever is logged in
  # (ci auto-logs in, o usually isn't). launchd gives it o's groups, so it can use the
  # docker-access socket. command makes nix-darwin wait for /nix/store at boot
  launchd.daemons.komodo-periphery.command = "${peripheryWithKey}";
  launchd.daemons.komodo-periphery.serviceConfig = {
    UserName = config.my.username;
    EnvironmentVariables = {
      HOME = userHome;
      # periphery runs git, docker and build tools
      PATH = shared.servicePath config.my.username;
      # ci's docker desktop, through the relay in ci.nix
      DOCKER_HOST = "unix://${shared.dockerSocket}";
      # stacks use $DOCKER_DATA for volume paths, same as on lserver
      DOCKER_DATA = dockerData;
      DOCKER_CONFIG = dockerConfigDir;
      # git's osxkeychain helper fails the same way. periphery passes the token in the clone
      # url anyway, so an empty helper (which resets the list) is enough
      GIT_CONFIG_COUNT = "1";
      GIT_CONFIG_KEY_0 = "credential.helper";
      GIT_CONFIG_VALUE_0 = "";
    };
    WorkingDirectory = userHome;
    RunAtLoad = true;
    KeepAlive = true;
    StandardOutPath = "${logDir}/komodo-periphery.out.log";
    StandardErrorPath = "${logDir}/komodo-periphery.err.log";
  };
}
