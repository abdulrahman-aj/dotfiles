#!/usr/bin/env bash
# User-level tools. Runs before Stow, so a failure here leaves the dotfiles
# undeployed instead of half-deployed.
set -euo pipefail

target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

if command -v nixos-version >/dev/null; then
    # Checked first, so that nothing is installed without it.
    command -v flatpak >/dev/null || { echo "Missing required command: flatpak" >&2; exit 1; }

    bash scripts/nix-app.sh tools
    bash scripts/nix-app.sh t3code
    # nixpkgs has no Zen. Arch installs both browsers with Pacman.
    flatpak remote-add --user --if-not-exists flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install --user --noninteractive --or-update flathub \
        app.zen_browser.zen com.google.Chrome
fi

mise use -g herdr npm:hunkdiff
