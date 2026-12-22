#!/usr/bin/env bash
# Installs the versions in nixos/flake.lock, or with --update after the target, the newest.
set -euo pipefail

command -v nixos-version >/dev/null || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

# Works on a copy, so nixos/flake.lock only ever holds versions that installed. Another
# run waits here, because it would use the same copy.
exec 9<nixos
flock 9
new="$PWD/nixos/.apply"
rm -rf "$new"
mkdir "$new"
cp nixos/flake.* "$new"
if [[ "${2:-}" == --update ]]; then
    nix flake update --flake "path:$new"
fi
nix run "path:$new#home-manager" -- switch --impure --flake "path:$new#default"
mv "$new/flake.lock" nixos/
