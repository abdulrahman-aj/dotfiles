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

test_install() (
    export HOME="$test_root/install" USER=tester
    local bin="$HOME/bin"
    mkdir -p "$bin" "$HOME/dotfiles"
    ln -s "$(command -v bash)" "$(command -v sh)" "$(command -v git)" "$(command -v make)" \
        "$(command -v realpath)" "$(command -v touch)" "$(command -v script)" "$bin"
    ln -s "$(command -v cmp)" "$(command -v cp)" "$(command -v mktemp)" "$(command -v cat)" "$(command -v rm)" "$bin"
    ln -s "$(command -v grep)" "$(command -v tr)" "$bin"
    ln -s "$BASH" "$bin/nixos-version"
    printf '#!%s\nif [[ $1 == edit ]]; then exec $VISUAL "$HOME/personal.nix"; fi\ntouch "$HOME/login"\n' "$BASH" > "$bin/nuxos"
    printf '#!%s\n[[ $2 == status ]] && exit 1\ntouch "$HOME/login"\n' "$BASH" > "$bin/gh"
    printf '#!%s\nif [[ $1 == shell ]]; then exec make; fi\ntouch "$HOME/apps"\n' "$BASH" > "$bin/nix"
    chmod +x "$bin"/{nuxos,gh,nix}
    export PATH="$bin" SHELL="$BASH"

    printf 'all:\n\t@touch ran\n' > "$HOME/dotfiles/Makefile"
    git init -q "$HOME/dotfiles"
    bash install.sh
    [[ -e "$HOME/dotfiles/ran" ]] || fail 'installer did not use the local Makefile'

    echo "{ lib, pkgs, ... }: { nix.settings.http2 = true; }" > "$HOME/personal.nix"
    cp "$HOME/personal.nix" "$HOME/original"
    # Only the finish step should read the three answers (GitHub, Tailscale, reboot).
    printf 'ready\nn\nn\nn\ndone\n' | script -qec '
        bash scripts/setup-nixos.sh && read -r rest && test "$rest" = ready &&
        bash scripts/finish-setup.sh && read -r rest && test "$rest" = done
    ' /dev/null || fail 'setup asked questions at the wrong stage'
    cmp "$HOME/original" "$HOME/personal.nix" || fail 'overwrote personal settings'
    [[ -e "$HOME/apps" && ! -e "$HOME/login" ]] || fail 'expected apps without signing in'

    printf '#!%s\n[[ $1 == shell ]] || exit 0\n[[ -e "$HOME/online" ]] || { echo offline >&2; exit 1; }\ntouch "$HOME/agents"\n' "$BASH" > "$bin/nix"
    local output
    ! output=$(bash scripts/setup-nixos.sh "$HOME" --agents 2>&1 </dev/null) || fail 'ignored a failed download'
    [[ $output == *offline* ]] || fail 'hid the download error'
    touch "$HOME/online"
    bash scripts/setup-nixos.sh "$HOME" --agents </dev/null
    [[ -e "$HOME/agents" ]] || fail 'did not retry the download'
)

test_update_continues() {
    local bin="$test_root/update-bin" upstream="$test_root/upstream" output
    local -x HOME="$test_root/update-home"
    mkdir -p "$bin" "$HOME" "$upstream/home"
    # Only these commands exist, so system setup cannot run.
    ln -s "$(command -v bash)" "$(command -v sh)" "$(command -v make)" "$(command -v touch)" \
        "$(command -v git)" "$(command -v stow)" "$bin"
    ln -s "$(type -P true)" "$bin/sudo"
    ln -s "$(type -P true)" "$bin/mise"
    printf 'agents:\n\t@touch "$(HOME)/agents-ran"\nstow:\n\t@stow --no-folding -R -t "$(HOME)" home\n' > "$upstream/Makefile"
    touch "$upstream/home/settings"
    git init -qb main "$upstream"
    git -C "$upstream" config user.name Test
    git -C "$upstream" config user.email test@example.org
    git -C "$upstream" add .
    git -C "$upstream" commit -qm initial
    git clone -q "$upstream" "$HOME/dotfiles"
    git -C "$HOME/dotfiles" config pull.rebase true

    echo local > "$test_root/edit"
    cp "$test_root/edit" "$HOME/dotfiles/home/settings"
    touch "$upstream/home/new"
    git -C "$upstream" add .
    git -C "$upstream" commit -qm new
    PATH="$bin" bash home/.local/bin/update
    cmp "$test_root/edit" "$HOME/settings" || fail 'lost an unrelated edit'
    [[ "$HOME/new" -ef "$HOME/dotfiles/home/new" ]] || fail 'new dotfile not linked'

    rm "$HOME/agents-ran"
    echo remote > "$upstream/home/settings"
    git -C "$upstream" commit -qam clash
    ln -sf "$(type -P false)" "$bin/sudo"
    ! output="$(PATH="$bin" bash home/.local/bin/update 2>&1)" || fail 'update hid a failed part'
    cmp "$test_root/edit" "$HOME/settings" || fail 'lost a conflicting edit'
    [[ -e "$HOME/agents-ran" ]] || fail 'a failed part stopped the ones after it'
    [[ "$output" == *Failed*Dotfiles*System* ]] || fail 'update did not name the failed parts'
}

test_conflict_backup
test_update_continues
test_install
mkdir -p "$test_root/bin"
ln -s "$(command -v realpath)" "$test_root/bin/realpath"
printf '#!%s\n' "$BASH" > "$test_root/bin/nixos-version"
chmod +x "$test_root/bin/nixos-version"
# No package tools are available: another target home must skip setup entirely.
PATH="$test_root/bin" "$BASH" scripts/setup-arch.sh "$test_root/alternate-home"
PATH="$test_root/bin" "$BASH" scripts/setup-nixos.sh "$test_root/alternate-home"
test_stow_round_trip

echo "Deployment smoke test passed"
