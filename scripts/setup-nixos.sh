#!/usr/bin/env bash
# Installs the versions in nixos/flake.lock, or with --update after the target, the newest.
set -euo pipefail

command -v nixos-version >/dev/null || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

if [[ "${2:-}" == --update ]]; then
    nix flake update --flake "path:$PWD/nixos"
fi
nix run "path:$PWD/nixos#home-manager" -- switch --impure --flake "path:$PWD/nixos#default"
