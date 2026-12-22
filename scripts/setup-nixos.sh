#!/usr/bin/env bash
# Options after the target go to Home Manager.
set -euo pipefail

command -v nixos-version >/dev/null || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

# Works on a copy, so nixos/flake.lock only ever holds versions that installed.
new="$(mktemp -d)"
trap 'rm -rf "$new"' EXIT
cp nixos/flake.* "$new"
nix run "path:$new#home-manager" -- switch --impure --flake "path:$new#default" "${@:2}"
cp "$new/flake.lock" nixos/
