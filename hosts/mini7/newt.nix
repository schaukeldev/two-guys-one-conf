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

      # Nur Admins: Komodo hat über docker.sock root auf mini7.
      komodo = webWithSso {
        name = "Komodo";
        domain = "komodo.b60.dev";
        port = 9120;
      };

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
    # Für die HA-App: überall http://192.168.178.29:8123 (zu Hause direkt,
    # unterwegs durch den Tunnel). Ohne Rollen: nur Admins.
    blueprint.private-resources = {
      homeassistant-lan = {
        name = "Home Assistant (App)";
        mode = "host";
        destination = "192.168.178.29";
        tcp-ports = "8123";
        disable-icmp = true;
      };
    };
  };
}
