#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$repo"

test_root="$(mktemp -d)"
trap 'rm -rf "$test_root"' EXIT

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

test_conflict_backup() {
    local target="$test_root/conflict-home"
    local backup

    mkdir -p "$target/.config"
    printf 'existing fish config\n' > "$target/.config/fish"
    bash scripts/manage-conflicts.sh backup "$target" >/dev/null

    backup="$(find "$target/.dotfiles-backups" -path '*/.config/fish' -type f -print -quit)"
    [[ -n "$backup" ]] || fail "blocking path was not backed up"
    grep -qx 'existing fish config' "$backup" || fail "backup content changed"
}

test_stow_round_trip() {
    local target="$test_root/stow-home"
    local agent_checkout="$test_root/agents"
    local leftover_link

    mkdir -p "$target"
    mkdir -p "$agent_checkout"
    printf 'install check uninstall:\n\t@test "$(TARGET)" = "%s"\n' "$target" \
        > "$agent_checkout/Makefile"
    mkdir -p "$target/.config/niri/dms" "$target/.config/alacritty"
    printf 'keep\n' > "$target/.config/niri/dms/binds.kdl"
    printf 'keep\n' > "$target/.config/alacritty/alacritty.toml"
    make -s stow TARGET="$target" >/dev/null
    make -s agents TARGET="$target" AGENT_CONFIG_DIR="$agent_checkout" >/dev/null

    [[ -d "$target/.config/niri" && ! -L "$target/.config/niri" ]] \
        || fail "Niri directory was folded into the repository"
    [[ -L "$target/.config/niri/dms/binds.kdl" ]] || fail 'Niri bindings are not linked'
    [[ -L "$target/.config/dms/config.d/preferences.json" ]] || fail 'Dux preferences are not linked'
    [[ -L "$target/.config/alacritty/alacritty.toml" ]] || fail 'Alacritty config is not linked'
    make -s check TARGET="$target" AGENT_CONFIG_DIR="$agent_checkout" >/dev/null
    make -s unstow TARGET="$target" AGENT_CONFIG_DIR="$agent_checkout" >/dev/null
    leftover_link="$(find "$target" -type l -print -quit)"
    [[ -z "$leftover_link" ]] || fail "managed link was not unstowed: $leftover_link"
}

test_user_setup() {
    local bin="$test_root/user-bin"
    local home="$test_root/user-home"
    local tool

    mkdir -p "$bin" "$home"
    ln -s "$(command -v realpath)" "$bin/realpath"
    for tool in bash mise nixos-version; do
        printf '#!%s\n: > "$HOME/%s-ran"\n' "$BASH" "$tool" > "$bin/$tool"
        chmod +x "$bin/$tool"
    done

    HOME="$home" PATH="$bin" "$BASH" scripts/setup-user.sh "$test_root/alternate-home" \
        || fail 'user setup failed for another home'
    [[ ! -e "$home/mise-ran" ]] || fail 'deploying to another home installed tools'

    # NixOS without Flatpak must stop before it installs anything.
    ! HOME="$home" PATH="$bin" "$BASH" scripts/setup-user.sh "$home" 2>/dev/null \
        || fail 'user setup passed on NixOS without Flatpak'
    [[ ! -e "$home/bash-ran" ]] || fail 'apps were installed before the Flatpak check'

    # Other systems don't need Flatpak.
    rm "$bin/nixos-version"
    HOME="$home" PATH="$bin" "$BASH" scripts/setup-user.sh "$home" \
        || fail 'user setup needs Flatpak outside NixOS'
    [[ -e "$home/mise-ran" ]] || fail 'user tools were not installed'
}

test_nix_app() {
    # Stands in for Nix: $SOURCE is where "tools" was installed from, and $NOTE is
    # what looking for new versions prints.
    nix() {
        case "$1 $2" in
            'profile list') echo '{"elements":{"tools":{"active":true,'"$SOURCE"'}}}' ;;
            'flake update') echo "$NOTE" ;;
        esac
    }
    export -f nix
    local -x NOTE='' SOURCE

    for SOURCE in '"originalUrl":"path:/elsewhere/nixos/tools"' '"storePaths":["/nix/store/x-tools"]'; do
        ! bash scripts/nix-app.sh tools &>/dev/null || fail "updating an app from $SOURCE passed"
    done
    SOURCE='"originalUrl":"path:'"$repo"'/nixos/tools","storePaths":["/nix/store/x-tools"]'
    bash scripts/nix-app.sh tools >/dev/null || fail 'an installed app could not be updated'
    NOTE='warning: unable to download; using cached version'
    ! bash scripts/nix-app.sh tools >/dev/null || fail 'an update without a network passed'
}

test_update() {
    local bin="$test_root/update-bin"
    local home="$test_root/update-home"
    local output tool

    mkdir -p "$bin" "$home/agent-config"
    printf 'setup:\n\t@touch "$(HOME)/agents-ran"\n' > "$home/agent-config/Makefile"
    # The system part fails. Nothing real may run, so these shadow the host's tools.
    printf '#!%s\nexit 1\n' "$BASH" > "$bin/sudo"
    printf '#!%s\n' "$BASH" > "$bin/mise"
    chmod +x "$bin"/*
    for tool in bash env make realpath sh touch; do
        ln -s "$(command -v "$tool")" "$bin/$tool"
    done

    ! output="$(HOME="$home" PATH="$bin" "$BASH" home/.local/bin/update 2>&1)" \
        || fail 'update hid a failed part'
    [[ -e "$home/agents-ran" ]] || fail 'a failed part stopped the agents update'
    [[ "$output" == *Failed*System* ]] || fail 'update did not name the failed part'
}

test_conflict_backup
test_user_setup
test_nix_app
test_update
mkdir -p "$test_root/bin"
ln -s "$(command -v realpath)" "$test_root/bin/realpath"
# No package tools are available: another target home must skip setup entirely.
PATH="$test_root/bin" "$BASH" scripts/setup-arch.sh "$test_root/alternate-home"
test_stow_round_trip

echo "Deployment smoke test passed"
