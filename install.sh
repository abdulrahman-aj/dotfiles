#!/usr/bin/env bash
set -euo pipefail

repo=abdulrahman-aj/dotfiles
if command -v nuxos >/dev/null; then
    run=(nix shell path:./nixos#gnumake path:./nixos#gh -c make)
elif [[ -f /etc/arch-release ]]; then
    sudo pacman -Syu --needed --noconfirm git make
    run=(make)
else
    echo "For other systems, see https://github.com/$repo#setup" >&2
    exit 1
fi

if [[ -e ~/dotfiles || -L ~/dotfiles ]]; then
    origin=$(git -C ~/dotfiles config --local --get remote.origin.url 2>/dev/null || true)
    if [[ ! -e ~/dotfiles/.git || ( ${origin%.git} != "https://github.com/$repo" &&
                                    ${origin%.git} != "git@github.com:$repo" ) ]]; then
        echo "$HOME/dotfiles exists and isn't a checkout of $repo. Leaving it alone." >&2
        exit 1
    fi
else
    git clone "https://github.com/$repo.git" ~/dotfiles
fi

cd ~/dotfiles
exec "${run[@]}"
