#!/usr/bin/env bash

setup_t3_sandbox_repo() {
    local key=AA04A3F0011865CE282DDA47C274B759F6281702
    local gpg_dir master signatures repos
    local -a gpg

    gpg_dir=$(pacman-conf GPGDir)
    gpg=(sudo gpg --homedir "$gpg_dir" --batch --with-colons --quiet)
    if ! sudo pacman-key --list-keys "$key" &>/dev/null; then
        curl -fsSL https://abdulrahman-aj.github.io/t3-sandbox/key.asc |
            sudo pacman-key --add -
    fi

    # An interrupted import can leave the key present but unsigned.
    master=$("${gpg[@]}" --list-secret-keys | awk -F: '$1 == "sec" && !seen++ { print $5 }')
    signatures=$("${gpg[@]}" --check-signatures "$key")
    if ! awk -F: -v master="$master" '
        $1 == "sig" && $2 == "!" && $5 == master && $11 ~ /l$/ { signed = 1 }
        END { exit !signed }
    ' <<<"$signatures"; then
        sudo pacman-key --lsign-key "$key"
    fi

    repos=$(pacman-conf --repo-list)
    if ! grep -Fxq 't3-sandbox' <<<"$repos"; then
        printf '\n[t3-sandbox]\nServer = https://github.com/abdulrahman-aj/t3-sandbox/releases/latest/download\n' |
            sudo tee -a /etc/pacman.conf >/dev/null
    fi
}

t3_sandbox_name() {
    local config="${XDG_CONFIG_HOME:-$HOME/.config}/t3-sandbox/config"
    local name=${T3_SANDBOX_NAME-} line
    if [[ ! -v T3_SANDBOX_NAME && -f "$config" ]]; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            [[ "$line" == T3_SANDBOX_NAME=* ]] || continue
            name=${line#*=}
            name=${name%$'\r'}
            if [[ $name =~ ^\"(.*)\"$ || $name =~ ^\'(.*)\'$ ]]; then
                name=${BASH_REMATCH[1]}
            fi
            break
        done < "$config"
    fi
    printf '%s\n' "${name:-$(uname -n | cut -d. -f1)-sandbox}"
}

offer_t3_sandbox() {
    [[ -t 0 ]] || return 0

    local name reply memory cpus setting
    local -a up=(env) limits=() as_incus=()
    name=$(t3_sandbox_name)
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
    # Unlike up, limits uses the caller's groups. Keep settings the CLI reads
    # from the environment when giving it incus-admin before the next login.
    if [[ " $(id -nG) " != *" incus-admin "* ]]; then
        as_incus=(sudo -u "$USER" -g incus-admin env "HOME=$HOME")
        for setting in XDG_CONFIG_HOME T3_SANDBOX_NAME T3_SANDBOX_MEMORY T3_SANDBOX_CPUS T3_SANDBOX_CPU_PRIORITY; do
            [[ -v "$setting" ]] && as_incus+=("$setting=${!setting}")
        done
    fi
    if ! "${as_incus[@]}" t3-sandbox limits "${limits[@]}"; then
        printf 'To save your T3 sandbox limits, run t3-sandbox limits' >&2
        printf ' %q' "${limits[@]}" >&2
        printf '\n' >&2
    fi
}
