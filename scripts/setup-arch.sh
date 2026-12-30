#!/usr/bin/env bash
set -euo pipefail

[[ -f /etc/arch-release ]] || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

# Bash as the login shell runs ssh commands and scripts in bash;
# ~/.bashrc starts fish in interactive terminals.
if [[ -t 0 && "$(getent passwd "$USER" | cut -d: -f7)" != /bin/bash ]]; then
    chsh -s /bin/bash "$USER"
fi

sudo pacman -Syu --needed --noconfirm \
    github-cli tailscale alacritty neovim python fish stow git make curl git-delta \
    starship zoxide eza fzf fd bat btop tldr lazygit jq ttf-jetbrains-mono-nerd zed mise \
    nodejs npm nix worktrunk dosfstools ntfs-3g usb_modeswitch \
    google-chrome zen-browser-bin t3code-bin
sudo systemctl enable --now nix-daemon.service nix-daemon.socket

mise use -g herdr npm:hunkdiff
