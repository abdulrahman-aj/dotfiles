# dotfiles

Personal configuration managed with GNU Stow.

## Setup

### 1. Clone

This needs internet access and `gh`. On NixOS, run `nix-shell -p gh gnumake`
first and use that shell for steps 1 and 3.

```sh
gh auth login
gh repo clone abdulrahman-aj/dotfiles ~/dotfiles
```

### 2. Prepare the system

**Arch** needs `make` and `sudo`. The deploy step installs packages, including
Chrome, Zen and T3 Code, with Pacman from the configured binary repositories.
Those repositories must provide these packages; setup does not fall back to AUR
builds.

**NixOS** must provide the desktop, JetBrainsMono Nerd Font, Git, curl, Flatpak,
nix-ld and `~/.local/bin` on `PATH`. Only Tailscale needs a line in
`/etc/nixos/configuration.nix`, with your username so that you can run
`tailscale` without sudo:

```nix
services.tailscale = { enable = true; extraSetFlags = [ "--operator=<you>" ]; };
```

Rebuild, then log in. The first login under sudo needs `--operator`, or it
clears that setting.

```sh
sudo nixos-rebuild switch
sudo tailscale up --operator=$USER
```

**Other distributions** need `make`, mise, Node.js and npm.

### 3. Deploy

```sh
make -C ~/dotfiles
```

`make` links configuration, deploys
[agent-config](https://github.com/abdulrahman-aj/agent-config), and sets up Fish.
For the current home, `make agents` runs agent-config's `make setup` to install
or update Claude Code, Codex, Antigravity, OpenCode and ccusage.

On Arch, `make` also installs personal apps and Nix and sets Bash as the
login shell; interactive terminals start Fish. Conflicting dotfiles are
backed up under `~/.dotfiles-backups/`.

On NixOS, `make` also installs or updates your apps, without sudo: T3 Code, Zed,
Fish, mise and the other tools from `nixos/`, and Zen and Chrome from Flathub. If
one of these installs fails, for example without a network connection, `make`
stops before it links any dotfiles.

Desktop preferences target Niri and Dux Shell. Personal Niri settings live in
`~/.config/niri/overrides.kdl`, which arch-niri-dux loads last. The managed MIME
configuration sets Zen as the default browser.

## Update

```sh
update
```

This updates the system, your apps, Flatpaks, mise tools and the agents, from
any directory. It asks for your password once, at the start. A failed part
doesn't stop the others and is listed at the end, but some of its packages may
have been updated. Flatpak and mise only warn when they can't check for updates.

On NixOS, the system part updates the flake in `/etc/nixos` and rebuilds. If the
rebuild fails, that flake's lock stays ahead of the running system. The apps move
to the newest nixos-unstable and T3 Code release, and if a build fails, the
installed version stays. There are no versions to edit, and `flake.lock` stays out
of Git because it would stop working once T3 Code publishes another release.

- **Undo an app update:** `nix profile rollback` goes back one step. T3 Code and
  the other tools are separate steps, which `nix profile history` lists.
- **Undo a system update:** `sudo nixos-rebuild switch --rollback`.
- **Add or remove an app:** edit `nixos/tools/flake.nix` and run `update`.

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
