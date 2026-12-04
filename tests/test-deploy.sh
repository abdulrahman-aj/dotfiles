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

test_t3_sandbox_setup() (
    local bin="$test_root/arch-bin" command script_path
    local offer='source scripts/setup-t3-sandbox.sh; offer_t3_sandbox'

    export HOME="$test_root/arch-home" XDG_CONFIG_HOME="$test_root/arch-home/.config"
    export ARCH_TEST_STATE="$test_root/arch-state" SHELL="$bin/bash"
    unset T3_SANDBOX_NAME T3_SANDBOX_MEMORY T3_SANDBOX_CPUS INCUS_TEST_ADMIN
    mkdir -p "$bin" "$XDG_CONFIG_HOME/t3-sandbox" "$ARCH_TEST_STATE"
    : > "$ARCH_TEST_STATE/pacman.conf"
    script_path=$(command -v script)
    for command in awk bash cat cut env grep mkdir sed uname; do
        ln -s "$(command -v "$command")" "$bin/$command"
    done
    for command in curl gpg id incus pacman-conf pacman-key sudo t3-sandbox tee; do
        ln -s "$repo/tests/fake-arch-command.sh" "$bin/$command"
    done
    export PATH="$bin"

    source scripts/setup-t3-sandbox.sh
    # An imported key without a local signature must be recoverable.
    : > "$ARCH_TEST_STATE/key"
    setup_t3_sandbox_repo
    setup_t3_sandbox_repo
    [[ -f "$ARCH_TEST_STATE/signature" ]] || fail 'key was not locally signed'
    [[ $(pacman-conf --repo-list | grep -Fxc 't3-sandbox') == 1 ]] \
        || fail 'sandbox repository was not configured exactly once'

    # Feed yes and limits in every case so an accidental prompt would create a sandbox.
    printf 'y\n8GiB\n4\n' | bash -c "$offer"
    [[ ! -e "$ARCH_TEST_STATE/started" ]] || fail 'sandbox was created without a terminal'

    printf 'T3_SANDBOX_NAME="custom-sandbox"' > "$XDG_CONFIG_HOME/t3-sandbox/config"
    : > "$ARCH_TEST_STATE/custom-sandbox"
    printf 'y\n8GiB\n4\n' | "$script_path" -qec "$offer" /dev/null >/dev/null
    [[ ! -e "$ARCH_TEST_STATE/started" ]] || fail 'existing sandbox was recreated'

    # An explicitly selected different sandbox still gets offered, and limits survive up.
    export T3_SANDBOX_NAME=another-sandbox
    printf 'y\n8GiB\n4\n' | "$script_path" -qec "$offer" /dev/null >/dev/null
    [[ -d "$ARCH_TEST_STATE/started/memory=8GiB" && -d "$ARCH_TEST_STATE/started/cpus=4" ]] \
        || fail 'setup did not use the selected limits'
    [[ -d "$ARCH_TEST_STATE/limits/memory=8GiB" && -d "$ARCH_TEST_STATE/limits/cpus=4" ]] \
        || fail 'setup did not persist the selected limits'
)

test_conflict_backup
mkdir -p "$test_root/bin"
ln -s "$(command -v realpath)" "$test_root/bin/realpath"
# No package tools are available: another target home must skip setup entirely.
PATH="$test_root/bin" /bin/bash scripts/setup-arch.sh "$test_root/alternate-home"
test_stow_round_trip
test_t3_sandbox_setup

echo "Deployment smoke test passed"
