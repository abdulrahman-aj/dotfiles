# dotfiles

Personal configuration managed with GNU Stow.

## Setup

Requires internet access, `make` and `gh`. On Arch, setup also requires `sudo`.
On NixOS, run `nix-shell -p gh gnumake` first to get both.
On other distributions, install mise, Node.js and npm first.
On Arch, packages, including Chrome, Zen and T3 Code, are installed with Pacman
from the configured binary repositories. Those repositories must provide these
packages; setup does not fall back to AUR builds.

```sh
gh auth login
gh repo clone abdulrahman-aj/dotfiles ~/dotfiles
cd ~/dotfiles
make
```

`make` links configuration, deploys
[agent-config](https://github.com/abdulrahman-aj/agent-config), and sets up Fish.
For the current home, `make agents` runs agent-config's `make setup` to install
or update Claude Code, Codex, Antigravity, OpenCode and ccusage.

On Arch, `make` also installs personal apps and Nix and sets Bash as the
login shell; interactive terminals start Fish. Conflicting dotfiles are
backed up under `~/.dotfiles-backups/`.

On NixOS, `make` installs the apps listed in `nixos/flake.nix` with Home Manager,
without sudo. The system must provide the desktop, JetBrainsMono Nerd Font, Git, curl,
nix-ld, a flake in `/etc/nixos` and `~/.local/bin` on `PATH`. What needs the system,
such as Tailscale, is in `nixos/personal.nix`. To apply it:

```sh
sudo install -C -m 644 --backup=numbered ~/dotfiles/nixos/personal.nix /etc/nixos/
sudo nixos-rebuild switch
sudo tailscale up --operator=$USER # once per machine
```

A different `personal.nix` already there is kept as `personal.nix.~1~`. If
`/etc/nixos/configuration.nix` doesn't import that file yet, add
`imports = [ ./personal.nix ];` after the first command.

Desktop preferences target Niri and Dux Shell. Personal Niri settings live in
`~/.config/niri/overrides.kdl`, which arch-niri-dux loads last. The managed MIME
configuration sets Zen as the default browser.

## Update

Run `update` from any directory. It updates the system, apps, agents and mise tools,
and lists the parts that failed. It expects this repo in `~/dotfiles`.

On NixOS, the files in `nixos/` say what is installed. After an edit, `update` applies
both. To apply one without updating everything:

- **Apps:** `make -C ~/dotfiles bootstrap`
- **System:** the first two commands above

If an app fails to build, the installed ones stay as they are. Don't install a listed
app with `nix profile` too: the next change then fails and hides every app until you run
`nix profile remove <app>` and apply again. To undo the last change:

- **Apps:** `home-manager switch --rollback`
- **System:** `sudo nixos-rebuild switch --rollback`

## T3 settings

`make` links T3's `settings.json` and `client-settings.json`, so UI changes
show up in git. This repo is public, so GitHub secret scanning with push
protection blocks pushes that contain a known secret format.

T3 runs Gemini through its Antigravity provider. `binaryPath: agy` makes it use
the `agy` CLI that agent-config installs instead of downloading its own
runtime. T3 gives `agy` a private profile, so signing in from a terminal
doesn't sign T3 in: sign in once per machine in T3's Antigravity provider
settings. T3 0.1.11 or newer is needed for that profile to pick up
`~/.gemini/AGENTS.md` and for sign-in on a headless host.

## Commands

- `make bootstrap` — run app and shell setup without linking dotfiles.
- `make check` — check deployment without changing files.
- `make test` — test deployment in temporary homes using Nix.
- `make unstow` — remove managed links.

`TARGET=/another/home` deploys without installing packages or changing the login
shell.
