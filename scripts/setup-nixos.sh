#!/usr/bin/env bash
# Installs the versions in nixos/flake.lock, or with --update after the target, the newest.
set -euo pipefail

command -v nixos-version >/dev/null || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

setup_tailscale() {
    local reply
    if tailscale status &>/dev/null; then
        echo "Tailscale already connected"
        return
    fi
    if ! read -r -p "Set up Tailscale and allow SSH logins over it? [Y/n] " reply || [[ ${reply:-Y} != [Yy]* ]]; then
        echo "Skipping Tailscale setup."
        return
    fi

    # nuxos enable exits 1 both when already enabled and when the user declines.
    if systemctl cat tailscaled.service &>/dev/null; then
        sudo systemctl start tailscaled.service || return 0
    else
        nuxos enable tailscale || return 0
    fi
    sudo tailscale up --ssh --operator="$USER" --timeout=2m || echo \
        "Retry 'sudo tailscale up --ssh --operator=$USER' with any extra flags Tailscale listed above."
}

if [[ "${2:-}" == --update ]]; then
    nix flake update --flake "path:$PWD/nixos"
elif [[ -t 0 ]] && command -v nuxos >/dev/null; then
    bash scripts/setup-github.sh
    setup_tailscale
fi
nix run "path:$PWD/nixos#home-manager" -- switch --impure --flake "path:$PWD/nixos#default"
