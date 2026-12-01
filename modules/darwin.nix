{
  self,
  config,
  host,
  lib,
  pkgs,
  ...
}: let
  hasFinicky = lib.any (cask: cask.name == "finicky") config.homebrew.casks;

  # macos renames the mac on its own when another device answers for its bonjour name (a
  # stale record on a sleep proxy, or the mac seeing itself over ethernet and wi-fi), e.g.
  # m4-mini -> m4-mini-2. nix-darwin only sets the names on switch, so put them back here
  hostNames = lib.filterAttrs (_: name: name != null) {
    ComputerName = config.networking.computerName;
    LocalHostName = config.networking.localHostName;
    HostName = config.networking.hostName;
  };
  healHostNames = pkgs.writeShellScript "heal-hostnames" (lib.concatLines (lib.mapAttrsToList
    (key: name: ''
      current=$(/usr/sbin/scutil --get ${key} 2>/dev/null || true)
      if [ "$current" != ${lib.escapeShellArg name} ]; then
        echo "$(date '+%F %T') ${key}: '$current' -> '${name}'"
        /usr/sbin/scutil --set ${key} ${lib.escapeShellArg name}
      fi
    '')
    hostNames));
in {
  users.users.${config.my.username}.home = "/Users/${config.my.username}";
  security.pam.services.sudo_local.touchIdAuth = true;
  security.pam.services.sudo_local.reattach = true; # needed inside tmux (z4h starts one)
  system.activationScripts.postActivation.text = lib.mkMerge [
    # allow touch id for sudo while DisplayLink (screen capture) is active
    ''
      defaults write /Library/Preferences/com.apple.security.authorization ignoreArd -bool true
    ''

    # macs without a gc schedule collect garbage on every switch instead. a launchd schedule
    # skips runs while the mac is shut down, rebuilds happen often enough
    (lib.mkIf (!config.nix.gc.automatic) (lib.mkAfter ''
      echo "collecting nix garbage older than 14 days..." >&2
      ${config.nix.package}/bin/nix-collect-garbage --delete-older-than 14d \
        || echo "nix garbage collection failed" >&2
    ''))
  ];

  launchd.user.agents.set-wallpaper = {
    serviceConfig = {
      ProgramArguments = [
        "/usr/bin/osascript"
        "-l"
        "JavaScript"
        "${./set-background.js}"
        "/System/Library/Desktop Pictures/Solid Colors/Stone.png"
      ];
      RunAtLoad = true;
      StandardOutPath = "/tmp/set-wallpaper.out";
      StandardErrorPath = "/tmp/set-wallpaper.err";
    };
  };

  # only guys that install finicky get it set as the default browser
  launchd.user.agents.set-browser = lib.mkIf hasFinicky {
    serviceConfig = {
      ProgramArguments = [
        "${pkgs.defaultbrowser}/bin/defaultbrowser"
        "finicky"
      ];
      RunAtLoad = true;
      StandardOutPath = "/tmp/set-browser.out";
      StandardErrorPath = "/tmp/set-browser.err";
    };
  };

  networking = lib.mkDefault {
    hostName = host;
    computerName = host;
    localHostName = host;
  };

  # runs whenever the network settings change (that's where the names live), the hourly
  # interval is a fallback. a reset only logs when a name had actually drifted
  launchd.daemons.heal-hostnames = {
    command = "${healHostNames}";
    serviceConfig = {
      RunAtLoad = true;
      WatchPaths = ["/Library/Preferences/SystemConfiguration/preferences.plist"];
      StartInterval = 3600;
      StandardOutPath = "/var/log/heal-hostnames.log";
      StandardErrorPath = "/var/log/heal-hostnames.log";
    };
  };

  power.sleep = {
    display = lib.mkDefault 20;
    computer = lib.mkDefault 30;
  };

  environment.systemPackages = lib.optionals hasFinicky [
    pkgs.defaultbrowser
  ];

  system = {
    # Set Git commit hash for darwin-version.
    configurationRevision = self.rev or self.dirtyRev or null;

    # Used for backwards compatibility, please read the changelog before changing.
    # $ darwin-rebuild changelog
    stateVersion = 6;

    primaryUser = config.my.username;

    keyboard = {
      enableKeyMapping = true;
      remapCapsLockToEscape = true;
    };

    defaults = {
      loginwindow = {
        LoginwindowText = host;
      };

      NSGlobalDomain = {
        NSWindowResizeTime = 0.05;

        AppleShowAllExtensions = true;
        ApplePressAndHoldEnabled = false;

        KeyRepeat = 2; # Values: 120, 90, 60, 30, 12, 6, 2
        InitialKeyRepeat = 15; # Values: 120, 94, 68, 35, 25, 15

        "com.apple.mouse.tapBehavior" = 1;
        "com.apple.sound.beep.volume" = 0.8;
        "com.apple.sound.beep.feedback" = 0;

        AppleInterfaceStyleSwitchesAutomatically = false;
        AppleMeasurementUnits = "Centimeters";
        AppleMetricUnits = 1;
        AppleTemperatureUnit = "Celsius";

        NSAutomaticCapitalizationEnabled = false;
        NSAutomaticDashSubstitutionEnabled = false;
        NSAutomaticInlinePredictionEnabled = false;
        NSAutomaticPeriodSubstitutionEnabled = false;
        NSAutomaticQuoteSubstitutionEnabled = false;
        NSAutomaticSpellingCorrectionEnabled = false;

        NSDocumentSaveNewDocumentsToCloud = false;
        NSNavPanelExpandedStateForSaveMode = true;
        NSNavPanelExpandedStateForSaveMode2 = true;

        NSTableViewDefaultSizeMode = 1;
        AppleKeyboardUIMode = 2;
        NSUseAnimatedFocusRing = true;

        # Enable spring loading for directories
        "com.apple.springing.enabled" = true;
        # Remove the spring loading delay for directories
        "com.apple.springing.delay" = 0.0;
      };

      CustomUserPreferences = {
        "NSGlobalDomain" = {
          NSColorSimulateHardwareAccent = lib.mkDefault true;
          NSColorSimulatedHardwareEnclosureNumber = lib.mkDefault 5;
          "com.apple.mouse.linear" = 1;
          "com.apple.mouse.scaling" = 0.875;
        };
        "com.apple.screensaver" = {
          # Require password immediately after sleep or screen saver begins
          askForPassword = 1;
          askForPasswordDelay = 0;
        };
        "com.apple.screencapture" = {
          "save-selections" = 0;
        };
        "com.apple.desktopservices" = {
          DSDontWriteNetworkStores = true;
          DSDontWriteUSBStores = true;
        };
        "com.apple.symbolichotkeys" = {
          AppleSymbolicHotKeys = {
            # use option+^ to "Move focus to next window" (german keyboard, works after re-login)
            "27" = {
              enabled = true;
              value = {
                parameters = [
                  65535
                  10
                  1048576
                ];
                type = "standard";
              };
            };

            # disable ctrl+space input source switching
            "60" = {
              enabled = 0;
              value = {
                parameters = [
                  32
                  49
                  262144
                ];
                type = "standard";
              };
            };
            "61" = {
              enabled = 0;
              value = {
                parameters = [
                  32
                  49
                  786432
                ];
                type = "standard";
              };
            };
          };
        };
      };

      LaunchServices = {
        # disable "Application Downloaded from Internet" popup
        LSQuarantine = false;
      };

      dock = {
        autohide = true;
        autohide-delay = 0.0;
        autohide-time-modifier = 0.15;
        minimize-to-application = true;
        show-recents = false;
        launchanim = true;
        orientation = "bottom";
        tilesize = 34;
        magnification = true;
        largesize = 38;

        # bottom-left is screen saver, rest is disabled
        wvous-tl-corner = 1;
        wvous-tr-corner = 1;
        wvous-bl-corner = 5;
        wvous-br-corner = 1;

        persistent-apps = lib.mkDefault [];
        persistent-others = [
          {
            folder = {
              path = "${config.my.home}/Downloads/";
              arrangement = "date-added";
              displayas = "stack";
              showas = "fan";
            };
          }
          {
            folder = {
              path = "${config.my.home}/Desktop/";
              arrangement = "date-added";
              displayas = "stack";
              showas = "fan";
            };
          }
        ];
      };

      finder = {
        _FXShowPosixPathInTitle = false;
        AppleShowAllExtensions = true;
        AppleShowAllFiles = true;
        CreateDesktop = true;
        FXDefaultSearchScope = "SCcf";
        FXEnableExtensionChangeWarning = false;
        FXPreferredViewStyle = "Nlsv";
        NewWindowTarget = "Desktop";
        QuitMenuItem = false;
        ShowPathbar = true;
        ShowStatusBar = false;
      };

      trackpad = {
        Clicking = true;
        TrackpadThreeFingerDrag = true;
      };

      screencapture = {
        location = "~/Desktop";
        show-thumbnail = true;
        target = "preview";
        type = "png";
      };

      screensaver = {
        askForPassword = true;
        askForPasswordDelay = 0;
      };

      menuExtraClock = {
        FlashDateSeparators = false;
        ShowDate = 2;
        ShowDayOfMonth = false;
        ShowDayOfWeek = false;
        ShowSeconds = true;
      };

      hitoolbox = {
        AppleFnUsageType = "Do Nothing";
      };

      WindowManager = {
        EnableStandardClickToShowDesktop = false;
        EnableTiledWindowMargins = false;
        StageManagerHideWidgets = true;
        StandardHideWidgets = true;
        EnableTilingByEdgeDrag = false;
        EnableTopTilingByEdgeDrag = false;
        EnableTilingOptionAccelerator = false;
      };

      controlcenter = {
        BatteryShowPercentage = true;
        NowPlaying = false;
        Sound = true;
      };
    };
  };
}
