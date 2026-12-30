#!/usr/bin/env bash
set -euo pipefail

repo=abdulrahman-aj/dotfiles
if command -v nuxos >/dev/null; then
    # Skip the T3 Code AppImage until after the setup questions.
    run=(nix shell --override-input t3code path:./nixos path:./nixos#gnumake path:./nixos#gh -c make)
elif [[ -f /etc/arch-release ]]; then
    sudo pacman -Syu --needed --noconfirm git make
    run=(make)
else
    echo "For other systems, see https://github.com/$repo#setup" >&2
    exit 1
fi

[[ -d ~/dotfiles/.git ]] || git clone "https://github.com/$repo.git" ~/dotfiles

cd ~/dotfiles
exec "${run[@]}"
