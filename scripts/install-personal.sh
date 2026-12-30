#!/usr/bin/env bash
# nuxos edit passes a temporary copy and checks for concurrent edits before applying it.
set -euo pipefail
if [[ $(grep -v '^[[:space:]]*#' "$1" | tr -d '[:space:]') == '{lib,pkgs,...}:{}' ]]; then
    echo "Replacing empty personal.nix (including comments) to disable HTTP/2 for Nix downloads."
    cp nixos/personal.nix "$1"
fi
