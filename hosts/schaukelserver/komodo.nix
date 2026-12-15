# komodo: core (with ferretdb on postgres) in docker, periphery natively as a systemd service.
# everything komodo deploys is declared in github.com/schaukeldev/komodo through a resource
# sync. self-contained, so it can be removed by deleting this file and its import.
#
# core only listens on 127.0.0.1:9120. until it's behind pangolin:
#   ssh -L 9120:localhost:9120 schaukel   then open http://localhost:9120
# log in as admin, the password is in secrets.yaml (sops decrypt hosts/schaukelserver/secrets.yaml)
#
# periphery runs as root, it needs docker and the host ssh key for sops. stacks decrypt their
# *.sops.* files in pre_deploy with that key, so the host key must stay a recipient in the
# komodo repo's .sops.yaml.
#
# volumes of stacks go to /srv/volumes, the komodo variable VOLUMES_DIR points there.
# komodo's own data (db, keys, backups, cloned stacks) lives in /srv/komodo.
{
  config,
  inputs,
  pkgs,
  ...
}: let
  rootDir = "/srv/komodo";
  keyDir = "${rootDir}/keys";
  volumesDir = "/srv/volumes";
  serverName = config.networking.hostName;
  network = "komodo";

  # same version as nixpkgs' periphery, core and periphery should match
  coreImage = "ghcr.io/moghtech/komodo-core:${pkgs.komodo.version}";
  ferretdbImage = "ghcr.io/ferretdb/ferretdb:2.7.0";
  postgresImage = "ghcr.io/ferretdb/postgres-documentdb:17-0.107.0-ferretdb-2.7.0";

  inherit (config.sops) placeholder;

  peripheryConfig = (pkgs.formats.toml {}).generate "periphery.config.toml" {
    root_directory = rootDir;
    private_key = "file:${keyDir}/periphery.key";
    core_public_keys = ["file:${keyDir}/core.pub"];
    # outbound to core on the same box, the server is created by KOMODO_FIRST_SERVER_NAME
    core_address = "ws://127.0.0.1:9120";
    connect_as = serverName;
    include_disk_mounts = ["/"];
  };
in {
  imports = [inputs.sops-nix.nixosModules.sops];

  # - secrets --------------------------------------------------------------------------------
  # decrypted with the host ssh key (sops-nix converts it to an age key)
  sops.defaultSopsFile = ./secrets.yaml;
  sops.age.sshKeyPaths = ["/etc/ssh/ssh_host_ed25519_key"];
  sops.secrets = {
    komodo_db_password = {};
    komodo_jwt_secret = {};
    komodo_webhook_secret = {};
    komodo_admin_password = {};
    komodo_github_token = {};
  };

  # postgres and ferretdb only need the db credentials, core gets the rest too
  sops.templates."komodo-db.env".content = ''
    POSTGRES_USER=komodo
    POSTGRES_PASSWORD=${placeholder.komodo_db_password}
    FERRETDB_POSTGRESQL_URL=postgres://komodo:${placeholder.komodo_db_password}@komodo-postgres:5432/postgres
  '';
  sops.templates."komodo-core.env".content = ''
    KOMODO_DATABASE_USERNAME=komodo
    KOMODO_DATABASE_PASSWORD=${placeholder.komodo_db_password}
    KOMODO_JWT_SECRET=${placeholder.komodo_jwt_secret}
    KOMODO_WEBHOOK_SECRET=${placeholder.komodo_webhook_secret}
    KOMODO_INIT_ADMIN_PASSWORD=${placeholder.komodo_admin_password}
  '';
  # git providers can only be set in a config file. the account name is what stacks and syncs
  # use as git_account
  sops.templates."komodo-core.toml".content = ''
    [[git_provider]]
    domain = "github.com"
    accounts = [{ username = "schaukeldev", token = "${placeholder.komodo_github_token}" }]
  '';

  # - core -----------------------------------------------------------------------------------
  systemd.tmpfiles.rules = [
    "d ${rootDir} 0750 root root -"
    "d ${keyDir} 0700 root root -"
    "d ${rootDir}/backups 0700 root root -"
    # postgres runs as 999:999 inside its container. tmpfiles adjusts owners on every
    # switch, so these must match the containers or they lose access to their data
    "d ${rootDir}/postgres 0700 999 999 -"
    # ferretdb runs as 1000:1000 inside its container
    "d ${rootDir}/ferretdb 0700 1000 1000 -"
    "d ${volumesDir} 0755 root root -"
  ];

  # one network for the three containers, so core reaches ferretdb by name
  systemd.services.docker-network-komodo = {
    description = "docker network for komodo";
    after = ["docker.service"];
    requires = ["docker.service"];
    before = map (c: "docker-${c}.service") ["komodo-postgres" "komodo-ferretdb" "komodo-core"];
    requiredBy = map (c: "docker-${c}.service") ["komodo-postgres" "komodo-ferretdb" "komodo-core"];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      ${pkgs.docker}/bin/docker network inspect ${network} >/dev/null 2>&1 \
        || ${pkgs.docker}/bin/docker network create ${network}
    '';
  };

  virtualisation.oci-containers.backend = "docker";
  virtualisation.oci-containers.containers = {
    komodo-postgres = {
      image = postgresImage;
      environment.POSTGRES_DB = "postgres";
      environmentFiles = [config.sops.templates."komodo-db.env".path];
      volumes = ["${rootDir}/postgres:/var/lib/postgresql/data"];
      labels."komodo.skip" = "";
      extraOptions = ["--network=${network}"];
    };

    komodo-ferretdb = {
      image = ferretdbImage;
      environmentFiles = [config.sops.templates."komodo-db.env".path];
      volumes = ["${rootDir}/ferretdb:/state"];
      dependsOn = ["komodo-postgres"];
      labels."komodo.skip" = "";
      extraOptions = ["--network=${network}"];
    };

    komodo-core = {
      image = coreImage;
      ports = ["127.0.0.1:9120:9120"];
      environment = {
        TZ = config.time.timeZone;
        KOMODO_HOST = "https://komodo.schaukel.dev";
        KOMODO_TITLE = "Schaukel";
        KOMODO_DATABASE_ADDRESS = "komodo-ferretdb:27017";
        KOMODO_PERIPHERY_PUBLIC_KEY = "file:/config/keys/periphery.pub";
        KOMODO_FIRST_SERVER_NAME = serverName;
        KOMODO_LOCAL_AUTH = "true";
        KOMODO_INIT_ADMIN_USERNAME = "admin";
        KOMODO_DISABLE_USER_REGISTRATION = "true";
        KOMODO_ENABLE_NEW_USERS = "false";
      };
      environmentFiles = [config.sops.templates."komodo-core.env".path];
      volumes = [
        "${keyDir}:/config/keys"
        "${rootDir}/backups:/backups"
        "${config.sops.templates."komodo-core.toml".path}:/config/config.toml:ro"
      ];
      dependsOn = ["komodo-ferretdb"];
      labels."komodo.skip" = "";
      extraOptions = ["--network=${network}" "--init"];
    };
  };

  # - periphery ------------------------------------------------------------------------------
  systemd.services.komodo-periphery = {
    description = "komodo periphery";
    wantedBy = ["multi-user.target"];
    after = ["docker.service" "docker-komodo-core.service" "network-online.target"];
    wants = ["network-online.target"];
    requires = ["docker.service"];
    # stacks run git, docker compose and sops in pre_deploy. periphery checks for git with
    # `which git`, so which is needed too
    path = with pkgs; [bash coreutils docker docker-compose git sops which];
    environment.SOPS_AGE_SSH_PRIVATE_KEY_FILE = "/etc/ssh/ssh_host_ed25519_key";
    serviceConfig = {
      ExecStart = "${pkgs.komodo}/bin/periphery --config-path ${peripheryConfig}";
      Restart = "always";
      RestartSec = 5;
    };
  };

  # - firewall -------------------------------------------------------------------------------
  # pangolin runs on the host network (see the pangolin stack in schaukeldev/komodo), so this
  # firewall is what keeps its internal ports private. open: gerbil's wireguard for newt sites
  # and pangolin clients, and traefik's http3 (tcp 80/443 are in default.nix)
  networking.firewall.allowedUDPPorts = [51820 21820 443];
}
