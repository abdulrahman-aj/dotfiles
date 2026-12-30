#!/usr/bin/env bash
# nuxos edit passes a temporary copy and checks for concurrent edits before applying it.
set -eu
if cmp -s nixos/personal.default.nix "$1"; then
    echo "Turning off HTTP/2 for parallel Nix downloads."
    cp nixos/personal.nix "$1"
fi
