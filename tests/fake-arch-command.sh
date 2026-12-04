#!/usr/bin/env bash
set -euo pipefail

state=${ARCH_TEST_STATE:?}
case "${0##*/}" in
    sudo)
        if [[ "$1" == -n ]]; then shift; fi
        case "$1" in
            -u) shift 4; INCUS_TEST_ADMIN=1 exec "$@" ;;
            pacman-key|gpg|tee) exec "$@" ;;
            *) exit 1 ;;
        esac
        ;;
    pacman-key)
        # An attempted duplicate import or signature fails the test.
        set -o noclobber
        case "$1" in
            --list-keys) [[ -f "$state/key" ]] ;;
            --add) cat > "$state/key" ;;
            --lsign-key) [[ -f "$state/key" ]] && : > "$state/signature" ;;
            *) exit 1 ;;
        esac
        ;;
    gpg)
        case "${6-}" in
            --list-secret-keys) printf 'sec::::master:\n' ;;
            --check-signatures)
                if [[ -f "$state/signature" ]]; then
                    printf 'sig:!:::master::::::13l:\n'
                fi
                ;;
            *) exit 1 ;;
        esac
        ;;
    pacman-conf)
        case "$1" in
            GPGDir) printf '%s/keyring\n' "$state" ;;
            --repo-list) sed -n 's/^\[\(.*\)\]$/\1/p' "$state/pacman.conf" ;;
            *) exit 1 ;;
        esac
        ;;
    curl) printf 'downloaded key\n' ;;
    tee) cat >> "$state/pacman.conf" ;;
    id) printf 'users\n' ;;
    incus)
        [[ ${INCUS_TEST_ADMIN-} == 1 && "$2" == show && -f "$state/${3#local:}" ]]
        ;;
    t3-sandbox)
        case "$1" in
            up)
                mkdir -p "$state/started/memory=${T3_SANDBOX_MEMORY-}" "$state/started/cpus=${T3_SANDBOX_CPUS-}"
                ;;
            limits)
                [[ ${INCUS_TEST_ADMIN-} == 1 ]]
                shift
                cd "$state"
                mkdir -p limits
                cd limits
                mkdir -- "$@"
                ;;
            *) exit 1 ;;
        esac
        ;;
    *) exit 1 ;;
esac
