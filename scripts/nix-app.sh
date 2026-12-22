#!/usr/bin/env bash
# Install or update nixos/NAME in the user's Nix profile, at its newest version.
# Each NAME is a separate flake, so a broken T3 Code release can't hold back the
# tools. If a build fails, the installed version stays.
set -euo pipefail

name="$1"
scripts="$(realpath "$(dirname "${BASH_SOURCE[0]}")")"
flake="path:$(realpath "$scripts/../nixos/$name")"
export NIX_CONFIG='extra-experimental-features = nix-command flakes'

# Nix upgrades an entry from where it was first installed, which may be another
# checkout or a built package. jq isn't there before the first install.
profile="$(nix profile list --json)"
installed="$(grep -oP "\"$name\":\{[^}]*?\"(originalUrl\":|storePaths\":\[)\"\K[^\"]+" <<<"$profile" || true)"
if [[ -n "$installed" && "$installed" != "$flake" ]]; then
    echo "$name is installed from $installed, not $flake. To switch:" >&2
    echo "  nix profile remove $name && bash $scripts/nix-app.sh $name" >&2
    exit 1
fi

bash "$scripts/flake-update.sh" "$flake"
if [[ -n "$installed" ]]; then
    nix profile upgrade "$name"
else
    nix profile add "$flake"
fi
