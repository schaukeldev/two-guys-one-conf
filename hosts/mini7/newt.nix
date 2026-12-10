# Newt: Tunnel von mini7 zum Pangolin-VPS (pangolin.b60.dev).
# Baut die Verbindung nach außen auf, auf der Fritzbox muss kein Port offen sein.
let
  # Öffentliche Subdomain hinter dem Pangolin-Login (SSO).
  # Ziel ist standardmäßig mini7 selbst, sonst ein Gerät im LAN.
  webWithSso = {
    name,
    domain,
    port,
    host ? "localhost",
    # Rollen mit Zugriff; leer = nur Admins (Admin hat immer Zugriff)
    roles ? [],
  }: {
    inherit name;
    mode = "http";
    full-domain = domain;
    targets = [
      {
        hostname = host;
        method = "http";
        inherit port;
      }
    ];
    auth = {
      sso-enabled = true;
      sso-roles = roles;
    };
  };
in {
  services.newt = {
    enable = true;

    settings = {
      endpoint = "https://pangolin.b60.dev";
    };

    # NEWT_ID und NEWT_SECRET liegen nur auf mini7, nicht im Repo (siehe readme).
    environmentFile = "/etc/newt.env";

    # Ressourcen deklarativ; Newt legt sie beim Verbinden in Pangolin an.
    blueprint.public-resources = {
      # im Komodo-Stack auf 127.0.0.1:8000 veröffentlicht
      paperless = webWithSso {
        name = "Paperless";
        domain = "paperless.b60.dev";
        port = 8000;
        roles = ["Member"];
      };

      # Mail Profiler, im Komodo-Stack auf 127.0.0.1:3001.
      # Login per Pangolin-Header (Remote-Email): an dieser Ressource darum
      # NUR SSO, nie PIN, Passwort, Share-Link oder Bypass-Regel.
      mail-profiler = webWithSso {
        name = "Mail Profiler";
        domain = "mail-setup.b60.dev";
        port = 3001;
        roles = ["Member"];
      };

      # Pingvin Share (share.b60.dev) steht absichtlich NICHT hier, sondern nur
      # in der Pangolin-UI: sie hat einen PIN, und jedes Anwenden des Blueprints
      # löscht einen PIN, der nicht im (öffentlichen) Blueprint steht.

      # Home Assistant OS auf dem Raspberry Pi (IP in der Fritzbox fest vergeben).
      # HA braucht dafür mini7 (192.168.178.95) in http.trusted_proxies.
      # Nur Admins.
      homeassistant = webWithSso {
        name = "Home Assistant";
        domain = "ha.b60.dev";
        host = "192.168.178.29";
        port = 8123;
      };
    };

    # Nur mit verbundenem Pangolin-Client erreichbar, keine öffentliche URL.
    # Ohne Rollen: nur Admins.
    blueprint.private-resources = {
      # Komodo hat über docker.sock root auf mini7: keine öffentliche URL,
      # nur mit Client unter https://komodo.b60.dev.
      komodo = {
        name = "Komodo";
        mode = "http";
        full-domain = "komodo.b60.dev";
        ssl = true;
        scheme = "http";
        destination = "192.168.178.95";
        destination-port = 9120;
      };

      # Für die HA-App: überall http://192.168.178.29:8123 (zu Hause direkt,
      # unterwegs durch den Tunnel).
      homeassistant-lan = {
        name = "Home Assistant (App)";
        mode = "host";
        destination = "192.168.178.29";
        tcp-ports = "8123";
        disable-icmp = true;
      };

      # SSH auf mini7 selbst: unterwegs wie zu Hause `ssh mini7`.
      mini7-ssh = {
        name = "mini7 SSH";
        mode = "host";
        destination = "192.168.178.95";
        tcp-ports = "22";
        disable-icmp = true;
      };
    };
  };
}
