#!/usr/bin/env bash
# Installs the versions in nixos/flake.lock, or with --update after the target, the newest.
set -euo pipefail

command -v nixos-version >/dev/null || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

if [[ "${2:-}" == --update ]]; then
    nix flake update --flake "path:$PWD/nixos"
elif [[ -t 0 ]] && command -v nuxos >/dev/null; then
    # Older installers used { pkgs, ... }: {}. Accept a bare {} too.
    if [[ -r /etc/nixos/personal.nix ]] &&
        [[ $(grep -v '^[[:space:]]*#' /etc/nixos/personal.nix | tr -d '[:space:]') =~ ^(\{[[:alnum:]_,]*\.\.\.\}:)?\{\}$ ]]; then
        echo "Replacing empty personal.nix (including comments) to disable HTTP/2 for Nix downloads."
        VISUAL='cp nixos/personal.nix' nuxos edit
    fi
fi

if [[ ${2:-} == --agents ]]; then
    log=$(mktemp)
    echo "Installing agents alongside apps. Follow agent progress in $log"
    nix shell --no-eval-cache --no-write-lock-file path:./nixos#{mise,nodejs,stow} -c make agents >"$log" 2>&1 &
    agents=$!
    trap 'kill "$agents" 2>/dev/null || true; rm -f "$log"' EXIT
fi
status=0
nix run "path:$PWD/nixos#home-manager" -- switch --impure --flake "path:$PWD/nixos#default" || status=1
if [[ ${2:-} == --agents ]]; then
    echo "Waiting for agents..."
    wait "$agents" || { cat "$log" >&2; status=1; }
fi
exit "$status"
