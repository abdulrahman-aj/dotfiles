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
    local leftover_link src dest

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
    git ls-files -z --cached --others --exclude-standard -- home | while IFS= read -r -d '' src; do
        dest="$target/${src#home/}"
        [[ -L "$dest" && "$dest" -ef "$src" ]] || fail "Check Stow ignores and link target for $src"
    done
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

test_update_pulls() (
    export HOME="$test_root/pull" GIT_CONFIG_NOSYSTEM=1
    export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.org
    export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.org
    local upstream="$test_root/upstream" dots="$HOME/dotfiles" output before
    mkdir -p "$HOME/bin" "$upstream/home/old" "$upstream/home/.local/bin"
    export PATH="$HOME/bin:$PATH"
    for cmd in sudo mise nixos-version nuxos nix; do
        ln -s "$(type -P true)" "$HOME/bin/$cmd"
    done
    cp -r Makefile scripts "$upstream"
    cp home/.local/bin/update "$upstream/home/.local/bin/"
    touch "$upstream/home/old/move" "$upstream/home/old/remove" "$upstream/home/settings"
    git init -qb main "$upstream"
    git -C "$upstream" add .
    git -C "$upstream" commit -qm initial
    git clone -q "$upstream" "$dots"
    git init -qb main "$test_root/agents-upstream"
    printf 'install setup:\n\t@true\n' > "$test_root/agents-upstream/Makefile"
    git -C "$test_root/agents-upstream" add .
    git -C "$test_root/agents-upstream" commit -qm initial
    git clone -q "$test_root/agents-upstream" "$HOME/agent-config"
    make -s -C "$dots" stow >/dev/null

    printf 'local\n' > "$HOME/settings"
    cp "$HOME/settings" "$test_root/local"
    mv "$upstream/home/old/move" "$upstream/home/moved"
    rm "$upstream/home/old/remove"
    touch "$upstream/home/new"
    echo 'touch "$HOME/new-update"' >> "$upstream/home/.local/bin/update"
    git -C "$upstream" add -A
    git -C "$upstream" commit -qm links
    bash "$HOME/.local/bin/update"
    cmp "$test_root/local" "$HOME/settings" || fail 'update lost a harmless edit'
    [[ -e "$HOME/new-update" ]] || fail 'update kept running the old script'
    [[ "$HOME/new" -ef "$dots/home/new" && "$HOME/moved" -ef "$dots/home/moved" ]] || fail 'missing new links'
    [[ ! -L "$HOME/old/move" && ! -L "$HOME/old/remove" ]] || fail 'stale links after update'

    touch "$upstream/home/retry"
    git -C "$upstream" add home/retry
    git -C "$upstream" commit -qm retry
    ! STOW=false bash "$HOME/.local/bin/update" >/dev/null 2>&1 || fail 'update hid a failed stow'
    [[ -e "$dots/home/retry" && ! -e "$HOME/retry" ]] || fail 'expected a pulled but unlinked file'
    bash "$HOME/.local/bin/update"
    [[ "$HOME/retry" -ef "$dots/home/retry" ]] || fail 'update did not retry stow'

    before=$(git -C "$dots" rev-parse HEAD)
    echo remote > "$upstream/home/settings"
    git -C "$upstream" commit -qam clash
    printf 'install setup:\n\t@touch "$(HOME)/agents-updated"\n' > "$test_root/agents-upstream/Makefile"
    git -C "$test_root/agents-upstream" commit -qam change
    git -C "$dots" config merge.autoStash true
    ! output=$(bash "$HOME/.local/bin/update" 2>&1) || fail 'update hid a conflict'
    [[ $output == *Failed*dotfiles* && $(git -C "$dots" rev-parse HEAD) == "$before" ]] || fail 'clash advanced dotfiles'
    cmp "$test_root/local" "$HOME/settings" || fail 'update lost a conflicting edit'
    [[ -e "$HOME/agents-updated" ]] || fail 'failed dotfiles pull stopped agent-config'
)

test_update_pulls
test_conflict_backup
test_update_continues
mkdir -p "$test_root/bin"
ln -s "$(command -v realpath)" "$test_root/bin/realpath"
printf '#!%s\n' "$BASH" > "$test_root/bin/nixos-version"
chmod +x "$test_root/bin/nixos-version"
# No package tools are available: another target home must skip setup entirely.
PATH="$test_root/bin" "$BASH" scripts/setup-arch.sh "$test_root/alternate-home"
PATH="$test_root/bin" "$BASH" scripts/setup-nixos.sh "$test_root/alternate-home"
test_stow_round_trip

echo "Deployment smoke test passed"
