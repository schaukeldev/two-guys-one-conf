{
  config,
  inputs,
  lib,
  self,
  ...
}: let
  # - pinned taps ----------------------------------------------------------------------
  # every non-flake github input whose repo is "homebrew-*" is a tap, so adding a tap only
  # takes an input in flake.nix. the lock file knows owner and repo, the inputs don't
  lock = lib.importJSON (self + "/flake.lock");
  brewVersion = lock.nodes.${lock.nodes.${lock.root}.inputs.brew-src}.original.ref;

  tapInputs = lib.pipe lock.nodes.${lock.root}.inputs [
    (lib.mapAttrsToList (input: node: lock.nodes.${node} // {inherit input;}))
    (lib.filter (node: !(node.flake or true) && lib.hasPrefix "homebrew-" node.original.repo or ""))
    (map (node: let
      inherit (node.original) owner repo;
      name = lib.toLower "${owner}/${lib.removePrefix "homebrew-" repo}";
    in
      lib.nameValuePair name {
        path = "${owner}/${repo}";
        src = inputs.${node.input};
      }))
    lib.listToAttrs
  ];

  # official taps are always trusted. third-party ones need trust since homebrew 7, and every
  # pinned one only changes through a reviewed flake.lock bump, so trust them all
  officialTaps = ["homebrew/core" "homebrew/cask"];
  thirdPartyTaps = lib.subtractLists officialTaps (lib.attrNames tapInputs);

  # "owner/tap/name" brews and casks name their tap, which must be pinned too
  # tapInputs keys are lowercased but this takes the entry as written, so entries must be lowercase
  tapOf = name: let
    parts = lib.splitString "/" name;
  in
    if lib.length parts == 3
    then "${lib.elemAt parts 0}/${lib.elemAt parts 1}"
    else null;

  entries = config.homebrew.brews ++ config.homebrew.casks;
  usedTaps = map (tap: tap.name) config.homebrew.taps ++ lib.remove null (map (entry: tapOf entry.name) entries);
  missingTaps = lib.unique (lib.filter (tap: !(tapInputs ? ${tap})) usedTaps);
in {
  assertions = [
    {
      assertion = missingTaps == [];
      message = ''
        homebrew taps without a pinned flake input: ${lib.concatStringsSep ", " missingTaps}
        add them to flake.nix as non-flake inputs, e.g. url = "github:owner/homebrew-tap"
      '';
    }
  ];

  nix-homebrew = {
    enable = true;
    user = config.my.username;
    enableRosetta = true;
    autoMigrate = true;

    # nix-homebrew names brew after the tag in its own lock, not the brew-src it follows
    package =
      inputs.brew-src
      // {
        name = "brew-${brewVersion}";
        version = brewVersion;
      };

    # pinning homebrew-core also makes the brew wrapper set HOMEBREW_NO_INSTALL_FROM_API,
    # so installs come from the pinned tap instead of the live api
    mutableTaps = false;
    taps = lib.mapAttrs' (_: tap: lib.nameValuePair tap.path tap.src) tapInputs;
  };

  # pinned taps are a symlink into the store, a previously tapped directory blocks that.
  # move it aside once instead of making every machine clean up by hand
  system.activationScripts.homebrew.text = lib.mkOrder 400 ''
    for taps in /opt/homebrew/Library/Taps /usr/local/Homebrew/Library/Taps; do
      if [[ -d "$taps" && ! -L "$taps" ]]; then
        backup="$taps.pre-pinning.$(date +%s)"
        echo >&2 "moving mutable homebrew taps aside: $backup"
        mv "$taps" "$backup"
      fi
    done
  '';

  homebrew = {
    enable = true;
    # caskArgs.no_quarantine = true;
    global = {
      autoUpdate = false;
    };
    onActivation = {
      cleanup = "zap";
      # taps are pinned, so upgrading moves every machine to the versions in flake.lock
      upgrade = true;
    };
    brews = ["mas"];
    # every pinned tap on every mac, brew bundle's cleanup rewrites the trust store from these
    taps =
      officialTaps
      ++ map (name: {
        inherit name;
        trusted = true;
      })
      thirdPartyTaps;
  };
}
