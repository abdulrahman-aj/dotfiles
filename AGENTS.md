# dotfiles

For a new machine, follow the setup in README.md.

## Structure

New dotfiles go under `home/` at their deployed relative path. Edits through
links are live. Unless told otherwise, run `make stow` to link new files and
restore replaced links. Plain `make` also runs machine and agent setup and
updates Fish plugins.

Use `make test` for isolated deployment tests. A separate `TARGET` skips
machine setup, but a full deployment still runs agent install and Fisher.

## Deployment Architecture

- Before Stow runs, unmanaged paths that conflict with repo-managed files are moved
  to a timestamped `.dotfiles-backups/` directory under the target home.
- Stow uses `--no-folding`, keeping managed directories writable and linking their
  individual files instead of linking whole directory trees into the repo.
- Keep Fisher after Stow. It must honor `TARGET`, preserve unrelated
  configuration and allow retries.
- Arch app/tool setup uses Pacman with configured binary repositories, restricted
  to the real `$HOME`. Do not introduce AUR builds or require an AUR helper.
- NixOS apps are listed in `nixos/flake.nix`. When adding a tool on Arch, add it
  there too. Only `nuxos edit` applies personal settings to an untouched installer
  template. Never write directly to `/etc/nixos`.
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
changes through the links, and this repo is public, so check changed values
as well as new keys for secrets before committing.

## Constraints

- Keep dotfile configuration portable; avoid platform- or package-manager-specific assumptions.
- Never commit without explicit user authorization.
