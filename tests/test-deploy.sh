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

# T3's settings used to link into agent-config. Taking them over must keep the
# live contents, and must refuse when the repo's copy differs.
test_link_from_agent_config() {
    local target="$test_root/moved-home"
    local other="$target/agent-config/home/.t3/userdata"
    local settings=.t3/userdata/settings.json
    local backup

    mkdir -p "$target/.t3/userdata" "$other"
    printf '{"changed": true}\n' > "$other/settings.json"
    ln -sr "$other/settings.json" "$target/$settings"
    ! bash scripts/manage-conflicts.sh backup "$target" >/dev/null 2>&1 \
        || fail "diverged link was replaced"
    [[ "$(realpath "$target/$settings")" == "$other/settings.json" ]] \
        || fail "refusal changed the diverged link"

    cp "home/$settings" "$other/settings.json"
    make -s stow TARGET="$target" >/dev/null
    [[ "$(realpath "$target/$settings")" == "$repo/home/$settings" ]] \
        || fail "settings do not link into this repo"
    backup="$(find "$target/.dotfiles-backups" -path "*/$settings" -print -quit)"
    [[ -f "$backup" && ! -L "$backup" ]] || fail "backup is not a regular file"
    cmp -s "$backup" "home/$settings" || fail "backup lost the linked contents"
}

# A user's own link elsewhere keeps the plain backup: it must not block make.
test_unrelated_link() {
    local target="$test_root/linked-home"
    local custom="$test_root/my-fish/config.fish"

    mkdir -p "$target/.config/fish" "${custom%/*}"
    printf 'my own fish config\n' > "$custom"
    ln -s "$custom" "$target/.config/fish/config.fish"
    make -s stow TARGET="$target" >/dev/null || fail "unrelated link blocked stow"
    [[ "$(realpath "$target/.config/fish/config.fish")" == "$repo/home/.config/fish/config.fish" ]] \
        || fail "fish config does not link into this repo"
    grep -qx 'my own fish config' "$custom" || fail "linked file changed"
    find "$target/.dotfiles-backups" -path '*/.config/fish/config.fish' | grep -q . \
        || fail "unrelated link was not backed up"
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

test_conflict_backup
mkdir -p "$test_root/bin"
ln -s "$(command -v realpath)" "$test_root/bin/realpath"
# No package tools are available: another target home must skip setup entirely.
PATH="$test_root/bin" /bin/bash scripts/setup-arch.sh "$test_root/alternate-home"
test_link_from_agent_config
test_unrelated_link
test_stow_round_trip

echo "Deployment smoke test passed"
