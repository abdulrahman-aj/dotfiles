#!/usr/bin/env bash

setup_t3_sandbox_repo() {
    local key=AA04A3F0011865CE282DDA47C274B759F6281702
    local repos

    if ! sudo pacman-key --list-keys "$key" &>/dev/null; then
        curl -fsSL https://abdulrahman-aj.github.io/t3-sandbox/key.asc |
            sudo pacman-key --add -
        sudo pacman-key --lsign-key "$key"
    fi

    repos=$(pacman-conf --repo-list)
    if ! grep -Fxq 't3-sandbox' <<<"$repos"; then
        printf '\n[t3-sandbox]\nServer = https://github.com/abdulrahman-aj/t3-sandbox/releases/latest/download\n' |
            sudo tee -a /etc/pacman.conf >/dev/null
    fi
}

offer_t3_sandbox() {
    [[ -t 0 ]] || return 0

    local name reply
    # Dotfiles use the default name. If you set a custom name, decline the extra offer.
    name="$(uname -n | cut -d. -f1)-sandbox"
    # A config query also finds stopped instances. After the package install,
    # cached sudo can query Incus if this shell predates incus-admin membership.
    if incus config show "local:$name" </dev/null &>/dev/null ||
        sudo -n -u "$USER" -g incus-admin incus config show "local:$name" </dev/null &>/dev/null; then
        return 0
    fi

    read -r -p "Create a T3 sandbox on this machine? [y/N] " reply || return 0
    [[ "$reply" == [Yy]* ]] || return 0
    t3-sandbox up || echo "T3 sandbox setup did not finish. Run 't3-sandbox up' to retry." >&2
}
