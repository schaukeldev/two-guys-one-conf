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
      # Komodo, im eigenen Compose (/srv/komodo) auf 127.0.0.1:9120.
      # Komodo hat über docker.sock root auf mini7: darum nur Admins per SSO,
      # dahinter zusätzlich der Komodo-Login (Registrierung aus). Nie PIN,
      # Passwort, Share-Link oder Bypass-Regel. API-Zugriff (MCP) per
      # SSH-Tunnel auf localhost:9120, nicht über diese URL.
      komodo = webWithSso {
        name = "Komodo";
        domain = "komodo.b60.dev";
        port = 9120;
      };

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

      # Vaultwarden, im Komodo-Stack auf 127.0.0.1:8222. Absichtlich OHNE
      # Pangolin-Login: die Bitwarden-Apps können weder SSO noch PIN, und der
      # Tresor ist Ende-zu-Ende verschlüsselt. /admin ist von außen gesperrt.
      vaultwarden = {
        name = "Vaultwarden";
        mode = "http";
        full-domain = "fortnitevault.b60.dev";
        targets = [
          {
            hostname = "localhost";
            method = "http";
            port = 8222;
          }
        ];
        auth.sso-enabled = false;
        rules = [
          {
            action = "deny";
            match = "path";
            value = "/admin";
            priority = 1;
          }
          {
            action = "deny";
            match = "path";
            value = "/admin/*";
            priority = 2;
          }
        ];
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

      # FileBrowser Quantum, im Komodo-Stack auf 127.0.0.1:8085.
      # Login per Pangolin-Header (Remote-User): an dieser Ressource darum
      # NUR SSO, nie PIN, Passwort, Share-Link oder Bypass-Regel.
      # Nur Admins; für Member roles = ["Member"] setzen.
      filebrowser = webWithSso {
        name = "Dateien";
        domain = "files.b60.dev";
        port = 8085;
      };

      # Homepage-Dashboard, im Komodo-Stack auf 127.0.0.1:3010.
      # Kein eigener Login: Zugang nur über Pangolin-SSO. Darum nie PIN,
      # Share-Link oder Bypass-Regel.
      # Schlüssel bleibt "homarr" (frühere Ressource): ein neuer Schlüssel
      # legte eine zweite Ressource mit derselben Domain an.
      homarr = webWithSso {
        name = "Dashboard";
        domain = "home.b60.dev";
        port = 3010;
        roles = ["Member"];
      };

      # Pi-hole-Weboberfläche, im Komodo-Stack auf 127.0.0.1:3052.
      # DNS (Port 53) bleibt im LAN offen. Nur Admins.
      pihole = webWithSso {
        name = "Pi-hole";
        domain = "pihole.b60.dev";
        port = 3052;
      };
    };

    # Nur mit verbundenem Pangolin-Client erreichbar, keine öffentliche URL.
    # Ohne Rollen: nur Admins.
    blueprint.private-resources = {
      # Für die HA-App: überall http://192.168.178.29:8123 (zu Hause direkt,
      # unterwegs durch den Tunnel).
      homeassistant-lan = {
        name = "Home Assistant (App)";
        mode = "host";
        destination = "192.168.178.29";
        tcp-ports = "8123";
        disable-icmp = true;
      };

      # Paperless unter derselben Domain wie die öffentliche Ressource:
      # Mit verbundenem Client (und Zugriff) löst der Client
      # paperless.b60.dev privat auf, Newt beendet TLS auf mini7 und schickt
      # Remote-User mit, also kein Pangolin-Login-Fenster. Ohne Client greift
      # weiter die öffentliche SSO-Ressource. Nur Admins.
      paperless-private = {
        name = "Paperless (privat)";
        mode = "http";
        full-domain = "paperless.b60.dev";
        destination = "127.0.0.1";
        destination-port = 8000;
        scheme = "http";
        ssl = true;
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
