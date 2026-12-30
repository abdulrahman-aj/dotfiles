#!/usr/bin/env bash
set -euo pipefail

[[ -t 0 ]] || exit 0
gh auth status --hostname github.com &>/dev/null && exit 0
if read -r -p "Sign in to GitHub now? [Y/n] " reply && [[ ${reply:-Y} == [Yy]* ]]; then
    gh auth login --hostname github.com --git-protocol https --web ||
        echo "To sign in later, run 'gh auth login'."
fi
