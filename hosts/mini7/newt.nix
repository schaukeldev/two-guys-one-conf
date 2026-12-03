# Newt: Tunnel von mini7 zum Pangolin-VPS (pangolin.b60.dev).
# Baut die Verbindung nach außen auf, auf der Fritzbox muss kein Port offen sein.
let
  # Öffentliche Subdomain hinter dem Pangolin-Login (SSO), Ziel auf mini7 selbst.
  webWithSso = {
    name,
    domain,
    port,
  }: {
    inherit name;
    mode = "http";
    full-domain = domain;
    targets = [
      {
        hostname = "localhost";
        method = "http";
        inherit port;
      }
    ];
    auth.sso-enabled = true;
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
      };

      # Komodo hat über docker.sock root auf mini7: in Pangolin nur dem
      # eigenen Account Zugriff geben und 2FA aktiv lassen.
      komodo = webWithSso {
        name = "Komodo";
        domain = "komodo.b60.dev";
        port = 9120;
      };
    };
  };
}
