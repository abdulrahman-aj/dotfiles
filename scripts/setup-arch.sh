#!/usr/bin/env bash
set -euo pipefail

[[ -f /etc/arch-release ]] || exit 0
target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

# shellcheck source=scripts/setup-t3-sandbox.sh
source "$(dirname "${BASH_SOURCE[0]}")/setup-t3-sandbox.sh"
setup_t3_sandbox_repo

sudo pacman -Syu --needed --noconfirm \
    alacritty neovim python fish stow git curl github-cli git-delta \
    starship zoxide eza fzf fd bat tldr lazygit jq ttf-jetbrains-mono-nerd zed mise \
    nodejs npm nix worktrunk dosfstools ntfs-3g usb_modeswitch \
    google-chrome zen-browser-bin t3code-bin tailscale t3-sandbox
sudo systemctl enable --now nix-daemon.service nix-daemon.socket

if tailscale status &>/dev/null; then
    echo "Tailscale already connected"
elif [[ -t 0 ]]; then
    read -r -p "Set up Tailscale now? [Y/n] " reply
    case "${reply:-Y}" in
    [Yy]*)
        sudo systemctl enable --now tailscaled.service
        sudo tailscale up || echo \
            "Tailscale login skipped; run 'sudo tailscale up' to log in."
        sudo tailscale set --operator="$USER"
        ;;
    *) echo "Skipping Tailscale setup." ;;
    esac
fi

offer_t3_sandbox

# Codex comes from npm because GitHub release downloads can crawl on some
# routes. It skips mise's release-age hold so new Codex models show up on the
# day they ship; @latest makes reruns upgrade instead of reusing an installed
# version. --remove drops the old GitHub-backed entry on existing machines.
mise use -g --remove codex claude herdr \
    'npm:@openai/codex[minimum_release_age=0s]@latest' \
    agy npm:hunkdiff opencode

# Bash as the login shell runs ssh commands and scripts in bash;
# ~/.bashrc starts fish in interactive terminals.
if [[ "$(getent passwd "$USER" | cut -d: -f7)" != /bin/bash ]]; then
    chsh -s /bin/bash "$USER"
fi
