#!/usr/bin/env bash
set -euo pipefail

[[ -f /etc/arch-release ]] || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

sudo pacman -Syu --needed --noconfirm github-cli tailscale
bash scripts/setup-github.sh

if tailscale status &>/dev/null; then
    echo "Tailscale already connected"
elif [[ -t 0 ]]; then
    if ! read -r -p "Set up Tailscale and allow SSH logins over it? [Y/n] " reply || [[ ${reply:-Y} != [Yy]* ]]; then
        echo "Skipping Tailscale setup."
    elif sudo systemctl enable --now tailscaled.service; then
        sudo tailscale up --ssh --operator="$USER" --timeout=2m || echo \
            "Retry 'sudo tailscale up --ssh --operator=$USER' with any extra flags Tailscale listed above."
    fi
fi

# Bash as the login shell runs ssh commands and scripts in bash;
# ~/.bashrc starts fish in interactive terminals.
if [[ -t 0 && "$(getent passwd "$USER" | cut -d: -f7)" != /bin/bash ]]; then
    chsh -s /bin/bash "$USER"
fi

sudo pacman -S --needed --noconfirm \
    alacritty neovim python fish stow git make curl git-delta \
    starship zoxide eza fzf fd bat btop tldr lazygit jq ttf-jetbrains-mono-nerd zed mise \
    nodejs npm nix worktrunk dosfstools ntfs-3g usb_modeswitch \
    google-chrome zen-browser-bin t3code-bin
sudo systemctl enable --now nix-daemon.service nix-daemon.socket

mise use -g herdr npm:hunkdiff
