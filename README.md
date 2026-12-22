# dotfiles

Personal configuration managed with GNU Stow.

## Setup

### 1. Clone

This needs internet access and `gh`.

```sh
gh auth login
gh repo clone abdulrahman-aj/dotfiles ~/dotfiles
```

### 2. Prepare the system

**Arch** needs `make` and `sudo`. The deploy step installs packages, including
Chrome, Zen and T3 Code, with Pacman from the configured binary repositories.
Those repositories must provide these packages; setup does not fall back to AUR
builds.

**NixOS** gets its system packages from `nixos/personal.nix`: T3 Code, Zed, the
shell tools, Fish and Tailscale. The module expects the system to provide the
desktop, JetBrainsMono Nerd Font, Git, gh, make, Neovim, Python, Node.js, mise
and Flatpak.

1. Copy the module next to the system configuration:

   ```sh
   sudo cp ~/dotfiles/nixos/personal.nix /etc/nixos/
   ```

   If `/etc/nixos` is a Git repository, also run
   `sudo git -C /etc/nixos add personal.nix`, because flakes ignore untracked
   files.
2. Import it in `/etc/nixos/configuration.nix` with your username, which lets
   you run `tailscale` without sudo:

   ```nix
   imports = [ (import ./personal.nix { user = "<you>"; }) ];
   ```

3. Rebuild, then log in to Tailscale. The first login under sudo needs
   `--operator`, or it clears the setting from step 2.

   ```sh
   sudo nixos-rebuild switch
   sudo tailscale up --operator=$USER
   ```

To change the module later, edit it in this repo, then repeat the copy and the
rebuild. A rebuild without the copy keeps using the old version. Rebuilding
works offline as long as the change needs no new packages.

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

On NixOS, `make` also installs or updates Zen and Chrome from Flathub for the
current user. If that step fails, for example without a network connection,
`make` stops before it links any dotfiles.

Desktop preferences target Niri and Dux Shell. Personal Niri settings live in
`~/.config/niri/overrides.kdl`, which arch-niri-dux loads last. The managed MIME
configuration sets Zen as the default browser.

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
