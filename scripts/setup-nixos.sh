#!/usr/bin/env bash
set -euo pipefail

command -v nixos-version >/dev/null || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

flatpak remote-add --user --if-not-exists flathub \
    https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak install --user --noninteractive --or-update flathub \
    app.zen_browser.zen com.google.Chrome
# Separate profile entries, so a broken T3 Code release can't hold back the tools.
nix profile add "path:$PWD/nixos#tools" "path:$PWD/nixos#t3code"

mise use -g herdr npm:hunkdiff
