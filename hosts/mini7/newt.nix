# Newt: Tunnel von mini7 zum Pangolin-VPS (pangolin.b60.dev).
# Baut die Verbindung nach außen auf, auf der Fritzbox muss kein Port offen sein.
{
  services.newt = {
    enable = true;

    settings = {
      endpoint = "https://pangolin.b60.dev";
    };

    # NEWT_ID und NEWT_SECRET liegen nur auf mini7, nicht im Repo (siehe readme).
    environmentFile = "/etc/newt.env";

    # Ressourcen deklarativ; Newt legt sie beim Verbinden in Pangolin an.
    blueprint = {
      public-resources = {
        paperless = {
          name = "Paperless";
          mode = "http";
          full-domain = "paperless.b60.dev";
          targets = [
            {
              # Paperless ist im Komodo-Stack auf 127.0.0.1:8000 veröffentlicht
              hostname = "localhost";
              method = "http";
              port = 8000;
            }
          ];
          auth.sso-enabled = true;
        };
      };

      # Nur über den Pangolin-Client erreichbar, keine öffentliche URL.
      # Mit verbundenem Client: https://komodo.b60.dev
      private-resources = {
        komodo = {
          name = "Komodo";
          mode = "http";
          full-domain = "komodo.b60.dev";
          ssl = true;
          scheme = "http";
          destination = "192.168.178.95";
          destination-port = 9120;
        };
      };
    };
  };
}
