#!/usr/bin/env bash
# Move flake $1 to its newest inputs. When Nix can't reach a host it only warns,
# keeps the version it has cached and succeeds, so that warning is a failure here.
export NIX_CONFIG='extra-experimental-features = nix-command flakes'
output="$(nix flake update --flake "$1" 2>&1)"; status=$?
echo "$output"
[[ $status == 0 && "$output" != *'using cached version'* ]]
