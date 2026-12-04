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

    local name reply memory cpus
    local -a up=(env) limits=() as_incus=()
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
    read -r -p "Sandbox memory [default: 16GiB or 3/4 of RAM, whichever is less]: " memory || return 0
    read -r -p "Sandbox CPUs [default: all]: " cpus || return 0

    if [[ -n "$memory" ]]; then
        up+=("T3_SANDBOX_MEMORY=$memory")
        limits+=("memory=$memory")
    fi
    if [[ -n "$cpus" ]]; then
        up+=("T3_SANDBOX_CPUS=$cpus")
        limits+=("cpus=$cpus")
    fi
    up+=(t3-sandbox up)
    if ! "${up[@]}"; then
        printf 'To resume T3 sandbox setup after addressing the error above, run' >&2
        printf ' %q' "${up[@]}" >&2
        printf '\n' >&2
        if (( ${#limits[@]} )); then
            printf 'Then run t3-sandbox limits' >&2
            printf ' %q' "${limits[@]}" >&2
            printf '\n' >&2
        fi
        return 0
    fi

    (( ${#limits[@]} )) || return 0
    # Unlike up, limits needs incus-admin in the calling process.
    if [[ " $(id -nG) " != *" incus-admin "* ]]; then
        as_incus=(sudo -u "$USER" -g incus-admin env "HOME=$HOME")
    fi
    if ! "${as_incus[@]}" t3-sandbox limits "${limits[@]}"; then
        printf 'To save your T3 sandbox limits, run t3-sandbox limits' >&2
        printf ' %q' "${limits[@]}" >&2
        printf '\n' >&2
    fi
}
