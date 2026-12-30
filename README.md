# dotfiles

Personal configuration managed with GNU Stow.

## Setup

On NuxOS or Arch, run this in a terminal:

```sh
bash -c "$(curl -fsSL https://raw.githubusercontent.com/abdulrahman-aj/dotfiles/main/install.sh)"
```

This reuses an existing checkout in `~/dotfiles` without pulling. GitHub
sign-in is optional. Sign in to push over HTTPS.

To set up manually, install Git, Make and GitHub CLI (on NixOS,
`nix-shell -p git gnumake gh`), then run:

```sh
git clone https://github.com/abdulrahman-aj/dotfiles.git ~/dotfiles
cd ~/dotfiles
make
```

Arch needs sudo and binary repositories that provide Chrome, Zen and T3 Code.
On distributions other than Arch and NixOS, first install mise, Node.js, npm
and the tools listed in `scripts/check-prereqs.sh`.

`make` links configuration, deploys
[agent-config](https://github.com/abdulrahman-aj/agent-config), and sets up Fish.
For the current home, `make agents` runs agent-config's `make setup` to install
or update Claude Code, Codex, Antigravity, OpenCode and ccusage.

On Arch, `make` also installs personal apps and Nix and sets Bash as the
login shell; interactive terminals start Fish. Conflicting dotfiles are
backed up under `~/.dotfiles-backups/`.

On NixOS, `make` installs the apps listed in `nixos/flake.nix` with Home Manager,
without sudo. The system must provide the desktop, JetBrainsMono Nerd Font, Git, curl,
nix-ld with the libraries Chrome needs and `~/.local/bin` on `PATH`.

On Arch and NuxOS, `make` offers to set up Tailscale and allow SSH logins to
this computer under your tailnet's rules. This step uses sudo. If you're
already connected, `make` skips it. Run `sudo tailscale set --ssh` to enable
Tailscale SSH on an existing connection.

On NuxOS, the question comes before app downloads. If the service is missing,
`nuxos enable tailscale` shows the change and asks you to confirm it. Answer `y`,
then follow the sign-in link. You can skip this and run `make` again later.

After the questions, `nuxos edit` applies `nixos/personal.nix` only if
`/etc/nixos/personal.nix` has no settings (comments are replaced). This asks for
sudo and disables HTTP/2 so Nix can download over several connections.
`make` installs apps and agents together. If either fails, fix the reported
error and rerun `make`.

On other NixOS systems, set `services.tailscale.enable = true;` in `/etc/nixos`
and run `sudo nixos-rebuild switch`, then `sudo tailscale up --operator=$USER`.

Desktop preferences target Niri and Dux Shell. Personal Niri settings live in
`~/.config/niri/overrides.kdl`, which arch-niri-dux loads last. The managed MIME
configuration sets Zen as the default browser.

## Update

`update` first pulls `~/dotfiles` and `~/agent-config` by fast-forward only and
refreshes the links.

On Arch or NixOS, run `update` from any directory. It updates the system, apps,
agents and mise tools, and lists the parts that failed. It expects this repo
in `~/dotfiles`. On NixOS without
[NuxOS](https://github.com/abdulrahman-aj/nuxos), it leaves the system to you.

On NixOS, `nixos/flake.nix` lists the apps. After an edit, `update` applies it. To apply
it without updating everything, run `make -C ~/dotfiles bootstrap`.

If an app fails to build, the installed ones stay; run `update` again later. To undo the
last change:

- **Apps:** `home-manager switch --rollback`
- **System, on NuxOS:** `nuxos rollback`, then restart

## T3 settings

`make` links T3's `settings.json` and `client-settings.json`, so UI changes
show up in git. Review changes for secrets before committing to this public
repo. GitHub push protection can catch some secrets at push time.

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
