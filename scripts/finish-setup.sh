#!/usr/bin/env bash
set -euo pipefail

target="$(realpath -m "${1:-$HOME}")"
[[ "$target" == "$(realpath -m "$HOME")" ]] || exit 0

if command -v dms >/dev/null; then
    dms restart || echo 'Dux Shell restart failed; a reboot will apply the settings.' >&2
fi

[[ -t 0 ]] || exit 0

sign_in() {
    local reply
    # Unlock the password manager for GitHub before Tailscale starts its two-minute timer.
    if ! gh auth status --hostname github.com &>/dev/null &&
        read -r -p "Sign in to GitHub now? [Y/n] " reply && [[ ${reply:-Y} == [Yy]* ]]; then
        gh auth login --hostname github.com --git-protocol https --web ||
            echo "To sign in later, run 'gh auth login'."
    fi

    if tailscale status &>/dev/null; then
        echo "Tailscale already connected"
        return
    fi
    if ! read -r -p "Set up Tailscale and allow SSH logins over it? [Y/n] " reply || [[ ${reply:-Y} != [Yy]* ]]; then
        echo "Skipping Tailscale setup."
        return
    fi

    # nuxos enable exits 1 both when already enabled and when the user declines.
    if [[ -f /etc/arch-release ]]; then
        sudo systemctl enable --now tailscaled.service || return 0
    elif systemctl cat tailscaled.service &>/dev/null; then
        sudo systemctl start tailscaled.service || return 0
    else
        nuxos enable tailscale || return 0
    fi
    sudo tailscale up --ssh --operator="$USER" --timeout=2m || echo \
        "Retry 'sudo tailscale up --ssh --operator=$USER' with any extra flags Tailscale listed above."
}

if command -v nuxos >/dev/null || [[ -f /etc/arch-release ]]; then
    sign_in
fi

read -r -p 'Reboot now to apply login-shell and system changes? [y/N] ' reply || exit 0
case "$reply" in
    [Yy]|[Yy][Ee][Ss]) sudo reboot ;;
esac
