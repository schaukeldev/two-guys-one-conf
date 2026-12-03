![NIX CONF](./manual-config/cover.png)
shared schaukel nix config. _why didn't they just get another cup..._ 😔✊

### structure

- `modules/`: config "layers"
- `hosts/`: overrides for specific machines
- `dotfiles/`: used with [tuckr](https://github.com/RaphGL/Tuckr)
- `plist/`: 3rd party app configs that i couldn't figure out a nixy way to configure
- `manual-config/`: 3rd party app configs that i couldn't figure out an automated way to configure
- `guys/`: just some guys in a folder nothing weird
- `.github/`: ci builds every host, notifications, manual flake.lock update

### setup after resetting a mac

hosts are the attribute names in `flake.nix` (`m2-air`, `m3-pro`, `m4-mini`, ...). for a
machine that isn't in there yet, see "new host or guy" at the bottom first.

1. command line tools (for git) and rosetta

   ```sh
   xcode-select --install
   softwareupdate --install-rosetta --agree-to-license
   ```

2. install nix with the official installer, then open a new terminal. the config turns on
   flakes and takes over the nix install on the first switch

   ```sh
   sh <(curl --proto '=https' --tlsv1.2 -L https://nixos.org/nix/install)
   ```

3. clone the config to `/etc/nix-darwin` (the directory must be empty, add `-b <branch>` for a branch)

   ```sh
   sudo mkdir -p /etc/nix-darwin
   sudo chown $(id -nu):$(id -ng) /etc/nix-darwin
   git clone https://github.com/schaukeldev/two-guys-one-conf /etc/nix-darwin
   cd /etc/nix-darwin
   ```

4. desktop hosts only: sign in to the app store, xcode and wireguard are installed from there

5. first switch. `darwin-rebuild` isn't installed yet, so it runs through `nix run`, with the
   nix-darwin version pinned in `flake.lock`

   ```sh
   sudo nix --extra-experimental-features "nix-command flakes" \
     run --inputs-from . "nix-darwin#darwin-rebuild" -- switch --flake ".#<host>"
   ```

   if it aborts with "Unexpected files in /etc" (the installer writes some of them), rename each
   listed file and rerun, e.g.

   ```sh
   sudo mv /etc/nix/nix.conf /etc/nix/nix.conf.before-nix-darwin
   ```

6. open a new terminal, link dotfiles and apply plists

   ```sh
   tuckr add --only-files -fy \*
   ./plist/apply.sh
   ```

   finicky becomes the default browser at login. if the confirmation dialog got dismissed,
   run `defaultbrowser finicky`.

7. the ssh key is gone with the reset, and git signs commits with it. make a new one, add it to
   github for both pushing and signing, and swap the old one in `guys/<guy>/ssh-keys.nix` so the
   other machines accept it

   ```sh
   ssh-keygen -t ed25519
   gh auth login
   gh ssh-key add ~/.ssh/id_ed25519.pub --type authentication --title <host>
   gh ssh-key add ~/.ssh/id_ed25519.pub --type signing --title <host>
   ```

after that, in a new terminal:

- `r` rebuilds this host from `/etc/nix-darwin`, from any directory
- `u` pulls and then rebuilds

`r` finds the host through `SYSTEM_FLAKE`, which the config sets. on the work macs (host name
differs from the flake attribute) the very first rebuild after pulling this needs
`sudo darwin-rebuild switch --flake "/etc/nix-darwin#<host>"` once.

for m4-mini, see the manual steps at the top of `hosts/m4-mini/default.nix`.

### setup after resetting a nixos server

1. install nixos from the iso, then clone the config next to the generated one

   ```sh
   sudo mv /etc/nixos /etc/nixos.installer
   sudo git clone https://github.com/schaukeldev/two-guys-one-conf /etc/nixos
   sudo chown -R <user>:users /etc/nixos
   ```

2. the reinstall formats the disks, so their uuids change. copy the new hardware config over the
   host's and commit it

   ```sh
   cp /etc/nixos.installer/hardware-configuration.nix /etc/nixos/hosts/<host>/
   ```

3. put the secrets the config expects in place
   - lserver: samba credentials in `/etc/nixos/hosts/lserver/smb-secrets` (gitignored)
   - mini7: restic password in `/etc/restic-password`, and a `qnap-restic` host in
     `/root/.ssh/config`, and the newt credentials in `/etc/newt.env`
     (`NEWT_ID=...` and `NEWT_SECRET=...`, mode 600, from the mini7 site in pangolin)

4. first switch

   ```sh
   sudo nixos-rebuild switch --flake "/etc/nixos#<host>" \
     --option experimental-features "nix-command flakes"
   ```

5. in a new terminal, link dotfiles and set up the ssh key like on a mac (steps 6 and 7 there,
   without the plists). `r` and `u` work the same

### homebrew

homebrew itself and all its taps are pinned in `flake.lock`, so every mac installs the same
formula and cask versions. each switch upgrades installed apps to the pinned versions.

- update everything: run the update flake workflow on github. it moves homebrew to its latest
  release and bumps the taps with it, homebrew-core needs a recent brew
- update a single app, from any directory. it bumps only that app's tap, switches without
  upgrading anything, then upgrades just the apps you name. everything else from the bumped tap
  is upgraded on the next plain `r`. commit and push `flake.lock` afterwards so the other macs
  follow

  ```sh
  brew-bump zed anomalyco/tap/opencode-v2
  ```

  installed casks are looked up in homebrew-cask, other names in homebrew-core. third-party apps
  need their full `<owner>/<tap>/<name>`

- add a tap: add it as a non-flake input to `flake.nix` and run `nix flake lock`. every pinned tap
  is tapped and trusted on every mac, `homebrew.taps` isn't needed

  ```nix
  tap-<owner>-<tap> = {
    url = "github:<owner>/homebrew-<tap>";
    flake = false;
  };
  ```

- app store apps that company device management installs are listed in `modules/work-mac.nix`
  only so cleanup doesn't remove them, brew bundle skips installing and upgrading them

### manual steps

- apply exports from `./manual-config`
- hide spotlight icon in menubar in `system settings > menu bar`
- in `system settings > lock screen`
  - turn display off 20 mins, 30 mins
  - require password immediately
  - disable show user name and photo
- turn off optimized charging and display dimming on battery `system settings > battery`

### if the keyboard is fucked

something something `ansi` layout instead of `iso`, `^` and `<` are swapped.
sometimes macos runs the keyboard setup for logitech mouse and then ignores the keychron keyboard.

try removing the keyboard type plist, reboot and run the setup again.

```sh
sudo rm -fr /Library/Preferences/com.apple.keyboardtype.plist
```

or set the correct type `41` instead of `43`, maybe [automate it in the config](https://github.com/pinnacol/macadmin/blob/609c8a21ac7558d896c59b5feaa75f11243ab4d1/scripts/DefineKeyboards/DefineKeyboards.sh) sometime.

<details>
<summary><b>new host or guy</b></summary>

#### new host

1. add it to the host list in `flake.nix`, as `<host> = "<guy>";` under `darwinConfigurations`
   or `nixosConfigurations` (`null` for no guy, that host then sets everything a guy would)
2. create `hosts/<host>/default.nix`. it needs at least

   ```nix
   {
     nixpkgs.hostPlatform = "aarch64-darwin"; # or x86_64-linux
     my.username = "<login name>";
   }
   ```

   - work macs: `imports = [../../modules/work-mac.nix];`, and `networking.hostName`,
     `computerName` and `localHostName` if the machine's name differs from `<host>`
   - nixos: import the generated `hardware-configuration.nix` and set `system.stateVersion` to
     the release it was installed with

3. ci picks the host up from the flake, nothing to add there

#### new guy

1. create `guys/<guy>/default.nix` with
   - `environment.variables.TUCKR_CUSTOM_TARGETS = "<guy>";`
   - `my.git.userName` and `my.git.userEmail`, which also turn on commit signing
   - `my.ssh.authorizedKeys = import ./ssh-keys.nix;`
   - on darwin (`lib.optionalAttrs isDarwin`): `homebrew.brews`, `casks` and `masApps` (taps come
     from `flake.nix`, see homebrew)

2. create `guys/<guy>/ssh-keys.nix`, a list of public keys
3. personal dotfiles go in `dotfiles/Configs/<app>_#<guy>/`, tuckr links them when
   `TUCKR_CUSTOM_TARGETS` matches. shared ones go in `dotfiles/Configs/<app>/`

</details>
