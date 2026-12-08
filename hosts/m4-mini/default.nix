# mac mini build server (gitlab runner for ios) + general purpose box. has no guy, so
# everything a guy would set lives here.
#
# the ci account (auto-login, gitlab runner, docker) lives in ci.nix, komodo in
# komodo-periphery.nix. both have their own manual steps.
#
# manual steps after the first switch:
# - turn off filevault, auto-login needs it off
# - system settings > general > sharing: enable screen sharing (needed for novnc too)
# - xcodes install --latest && xcodes runtimes install "iOS <version>" (needs an apple id login,
#   or download the .xip elsewhere and use xcodes install --path <file>.xip), then
#   ln -s /Applications/Xcode-<version>.app /Applications/Xcode.app for the dock
{
  config,
  host,
  lib,
  pkgs,
  ...
}: let
  userHome = config.my.home;
  logDir = "${userHome}/Library/Logs";

  # novnc reads its default settings from defaults.json in the web root
  novncDefaults = (pkgs.formats.json {}).generate "novnc-defaults.json" {
    show_dot = true; # show dot when no cursor
    autoconnect = true; # connect on page load, straight to the login prompt
    resize = "scale"; # local scaling: fit the remote screen into the browser window
  };
  # nix store files are dated 1970, so browsers cache them heuristically for years and a
  # changed defaults.json never shows up. fetch it without the cache instead (no-cache
  # wouldn't do: the server answers "not modified" since the date never changes)
  novncWeb = pkgs.runCommand "novnc-web" {} ''
    cp -r ${pkgs.novnc}/share/webapps/novnc $out
    chmod u+w $out $out/vnc.html
    cp ${novncDefaults} $out/defaults.json

    substituteInPlace $out/vnc.html \
      --replace-fail "fetch('./defaults.json')" "fetch('./defaults.json', { cache: 'no-store' })" \
      --replace-fail "fetch('./mandatory.json')" "fetch('./mandatory.json', { cache: 'no-store' })"
  '';

  # creates a self-signed cert on first start. without --ssl-only, websockify detects tls
  # per connection, so the same port still answers plain http
  # no spaces: the novnc launcher passes the cert path to websockify unquoted
  novncCertDir = "${userHome}/.local/share/novnc";
  novncWithCert = pkgs.writeShellScript "novnc-with-cert" ''
    set -euo pipefail

    cert="${novncCertDir}/cert.pem"
    key="${novncCertDir}/key.pem"

    if [ ! -s "$cert" ] || [ ! -s "$key" ]; then
      mkdir -p "${novncCertDir}"
      ${pkgs.openssl}/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 3650 \
        -keyout "$key" -out "$cert" -subj "/CN=${host}" \
        -addext "subjectAltName=DNS:${host},DNS:${host}.local,DNS:localhost,IP:127.0.0.1"
      chmod 600 "$key"
    fi

    exec ${pkgs.novnc}/bin/novnc --listen 6080 --vnc localhost:5900 \
      --cert "$cert" --key "$key" --web ${novncWeb}
  '';
in {
  imports = [
    ./all-users.nix
    ./ci.nix
    ./komodo-periphery.nix
    ./people.nix
  ];

  nixpkgs.hostPlatform = "aarch64-darwin";
  my.username = "o";

  environment.variables = {
    TUCKR_CUSTOM_TARGETS = "oskar";
  };

  environment.systemPackages = [
    pkgs.gitlab-runner
  ];

  # no git identity: commits made on this box are unsigned
  my.ssh.authorizedKeys = import ../../guys/oskar/ssh-keys.nix;

  # no app store sign-in on this box, so no masApps. xcode comes from xcodes instead
  homebrew = {
    brews = [
      "cocoapods"
      "fastlane"
      "mole" # Mac cleaner
      "xcodes" # Xcode versions + simulator runtimes
    ];
    casks = [
      "bruno"
      "dbeaver-community"
      "docker-desktop"
      "helium-browser"
      "iina" # video player
      "iterm2"
      "linearmouse"
      "macpacker"
      "raycast"
      "stats"
      "zed"
    ];
  };

  system.defaults.CustomUserPreferences."NSGlobalDomain" = {
    NSColorSimulateHardwareAccent = null;
    NSColorSimulatedHardwareEnclosureNumber = null;
    AppleAccentColor = 6;

    # with _HIHideMenuBar below: "automatically hide and show the menu bar" = never
    AppleMenuBarVisibleInFullscreen = true;
  };

  # auto-hiding menu bar is a pain over remote desktop
  system.defaults.NSGlobalDomain._HIHideMenuBar = false;

  # - power ------------------------------------------------------------------------------

  power = {
    sleep = {
      computer = "never";
      harddisk = "never";
    };
    restartAfterPowerFailure = true;
    restartAfterFreeze = true;
  };

  networking.wakeOnLan.enable = true;

  # - remote access ----------------------------------------------------------------------

  services.openssh.enable = true;

  # browser remote desktop, proxies macos screen sharing. port 6080 serves both:
  # - https://<host>:6080/vnc.html with a self-signed cert (accept the warning once)
  # - http://<host>:6080/vnc.html for a reverse proxy that terminates tls itself
  # screen sharing's login needs browser crypto, which only exists on https or localhost,
  # so plain http only works from localhost or behind that proxy.
  # a daemon running as o rather than o's agent, so it's up from boot whoever is logged in
  # (ci auto-logs in, o usually isn't). it only relays to screen sharing, no gui needed
  # command (not ProgramArguments) makes nix-darwin wait for /nix/store, which isn't mounted
  # yet when launchd starts daemons at boot
  launchd.daemons.novnc.command = "${novncWithCert}";
  launchd.daemons.novnc.serviceConfig = {
    UserName = config.my.username;
    WorkingDirectory = userHome;
    RunAtLoad = true;
    KeepAlive = true;
    StandardOutPath = "${logDir}/novnc.out.log";
    StandardErrorPath = "${logDir}/novnc.err.log";
  };

  # - code signing -----------------------------------------------------------------------

  # apple's wwdr g3 intermediate, which issues apple development/distribution certificates.
  # macos doesn't ship it (xcode adds it when signing in with an apple id), and without it a
  # signing identity counts as invalid: the ci ipa job's find-identity found 0 valid. in the
  # system keychain it covers the runner and everyone signing in xcode on this box.
  # sha-1 06EC0659..., valid until 2030
  system.activationScripts.postActivation.text = lib.mkAfter ''
    if ! security find-certificate -a -Z /Library/Keychains/System.keychain | grep -q 06EC06599F4ED0027CC58956B4D3AC1255114F35; then
      echo "adding apple wwdr g3 intermediate to the system keychain..." >&2
      security add-certificates -k /Library/Keychains/System.keychain ${./certs/apple-wwdr-g3.pem}
    fi
  '';

  # - nix store --------------------------------------------------------------------------

  nix.gc = {
    automatic = true;
    interval = {
      Weekday = 0;
      Hour = 4;
      Minute = 0;
    };
    options = "--delete-older-than 14d";
  };
  nix.optimise.automatic = true;
}
