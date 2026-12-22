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

test_update_continues() {
    local bin="$test_root/update-bin"
    local home="$test_root/update-home"
    local output

    mkdir -p "$bin" "$home/dotfiles"
    printf 'agents:\n\t@touch "$(HOME)/agents-ran"\n' > "$home/dotfiles/Makefile"
    # Only these commands exist, so nothing real can run, and sudo fails.
    ln -s "$(command -v bash)" "$(command -v sh)" "$(command -v make)" "$(command -v touch)" "$bin"
    printf '#!%s\nexit 1\n' "$BASH" > "$bin/sudo"
    chmod +x "$bin/sudo"

    ! output="$(HOME="$home" PATH="$bin" bash home/.local/bin/update 2>&1)" \
        || fail 'update hid a failed part'
    [[ -e "$home/agents-ran" ]] || fail 'a failed part stopped the ones after it'
    [[ "$output" == *Failed*System* ]] || fail 'update did not name the failed part'
}

test_lock_matches_installed_apps() {
    local home="$test_root/apply-home"
    local lock="$home/nixos/flake.lock"
    local apply=(env -C "$home" HOME="$home" PATH="$home/bin:$PATH"
        bash "$repo/scripts/setup-nixos.sh" "$home")

    mkdir -p "$home/bin" "$home/nixos"
    echo old > "$lock"
    printf '#!%s\n' "$BASH" > "$home/bin/nixos-version"
    # `nix flake update` locks a new version, and `nix run` installs it or fails.
    printf '#!%s\n[[ $1 == run ]] && exit "${SWITCH:-0}"; echo new > "${4#path:}/flake.lock"\n' \
        "$BASH" > "$home/bin/nix"
    chmod +x "$home/bin/"*

    "${apply[@]}" || fail 'applying the list failed'
    [[ "$(<"$lock")" == old ]] || fail 'applying the list changed the versions'
    ! SWITCH=1 "${apply[@]}" --update || fail 'setup hid a failed switch'
    [[ "$(<"$lock")" == old ]] || fail 'the lock kept versions that failed to install'
    "${apply[@]}" --update || fail 'updating the apps failed'
    [[ "$(<"$lock")" == new ]] || fail 'the lock lost the versions that were installed'
}

test_conflict_backup
test_update_continues
test_lock_matches_installed_apps
mkdir -p "$test_root/bin"
ln -s "$(command -v realpath)" "$test_root/bin/realpath"
printf '#!%s\n' "$BASH" > "$test_root/bin/nixos-version"
chmod +x "$test_root/bin/nixos-version"
# No package tools are available: another target home must skip setup entirely.
PATH="$test_root/bin" "$BASH" scripts/setup-arch.sh "$test_root/alternate-home"
PATH="$test_root/bin" "$BASH" scripts/setup-nixos.sh "$test_root/alternate-home"
test_stow_round_trip

echo "Deployment smoke test passed"
