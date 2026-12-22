# dotfiles

Personal dotfiles managed with GNU Stow. Deploying to a new machine: clone the repo and run `make`.

## Structure

`home/` is a stow package that mirrors `~/` 1:1: strip the `home/` prefix to
get the deployed path (e.g. `home/.config/fish/config.fish` → `~/.config/fish/config.fish`).
New dotfiles go under `home/` at their deployed relative path.
New files need `make` to be stowed live; edits to stowed files are live
via symlink unless an app replaced the link — run `make` to verify
and restore, unless told otherwise.

## Key Commands

```bash
make          # deploy everything (stow home/ + AI setup)
make agents   # deploy agent-config and install its tools for the current home
make check    # dry-run and report conflicts
make test     # run deployment tests in isolated temporary homes
make unstow   # remove all symlinks
```

Pass `TARGET=/path/to/home` to deploy to another home directory without
installing packages or changing the login shell.

## Deployment Architecture

- Before Stow runs, unmanaged paths that conflict with repo-managed files are moved
  to a timestamped `.dotfiles-backups/` directory under the target home.
- Stow uses `--no-folding`, keeping managed directories writable and linking their
  individual files instead of linking whole directory trees into the repo.
- Fisher is an external bootstrap step run after Stow. It honors
  `TARGET`, preserves unrelated existing configurations, and is safe to retry.
- Arch app/tool setup uses Pacman with configured binary repositories, restricted
  to the real `$HOME`. Do not introduce AUR builds or require an AUR helper.
- On NixOS, apps come from the flakes in `nixos/`, installed in the user's Nix
  profile by `scripts/nix-app.sh`. They only install packages; Stow owns every
  config file. Their `flake.lock` files stay out of Git. The system provides only
  what the README lists, so `nixos/tools` must have everything else that
  deploying and updating both repos needs.
- `scripts/setup-user.sh` installs user-level tools on every system. It runs
  before Stow, so if one of its installs fails, nothing is linked. When adding a
  tool on Arch, add it for NixOS too.
- `home/.local/bin/update` updates everything on both systems. Each part must be
  able to fail without stopping the others.
- All files in `home/` are stowed. OpenCode configuration belongs exclusively
  to agent-config.
- The repo owns `mimeapps.list` and `xdg-terminals.list` (which sets terminal
  preference order). Applications may atomically replace their Stow links; the
  next deployment backs up changed files and restores repository versions.

## AI Memories & Skills

Shared instructions, skills and OpenCode configuration belong in `~/agent-config`.
Use `make agents` to install them or deploy new skills. See that repo's README
for layout and deployment details. For the current home, `make agents` also runs
agent-config's `make setup` to install the agent CLIs and ccusage.
OpenCode agent profiles are retired; T3 selects providers and models.

## T3 settings

`home/.t3/userdata/` holds T3's settings for personal machines. T3 writes UI
changes through the links, and this repo is public, so check new keys in a diff
for secrets before committing.

## Constraints

- Keep dotfile configuration portable; avoid platform- or package-manager-specific assumptions.
- Never commit without explicit user authorization.
