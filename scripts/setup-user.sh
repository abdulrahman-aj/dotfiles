#!/usr/bin/env bash
# User-level tools. Runs before Stow, so a failure here leaves the dotfiles
# undeployed instead of half-deployed.
set -euo pipefail

target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

is_nixos=false
command -v nixos-version >/dev/null && is_nixos=true

required=(mise)
if $is_nixos; then required+=(flatpak); fi
for command_name in "${required[@]}"; do
    command -v "$command_name" >/dev/null || {
        echo "Missing required command: $command_name" >&2
        exit 1
    }
done

mise use -g herdr npm:hunkdiff

# nixpkgs has no Zen. Arch installs both browsers with Pacman.
if $is_nixos; then
    flatpak remote-add --user --if-not-exists flathub \
        https://dl.flathub.org/repo/flathub.flatpakrepo
    flatpak install --user --noninteractive --or-update flathub \
        app.zen_browser.zen com.google.Chrome
fi
