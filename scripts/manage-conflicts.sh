#!/usr/bin/env bash
set -euo pipefail

usage() {
    echo "usage: $0 {check|backup} TARGET" >&2
    exit 2
}

[[ $# -eq 2 ]] || usage

mode="$1"
target="$2"

[[ "$mode" == "check" || "$mode" == "backup" ]] || usage

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
package_root="$repo/home"
target="$(realpath -m "$target")"
declare -a conflicts=()
declare -A seen=()

is_managed_path() {
    local source_path="$1"
    local target_path="$2"

    [[ -e "$target_path" || -L "$target_path" ]] || return 1
    [[ "$(realpath -m "$target_path")" == "$(realpath -m "$source_path")" ]]
}

find_blocking_ancestor() {
    local relative_path="$1"
    local prefix=""
    local source_path target_path
    local -a parts

    IFS='/' read -ra parts <<< "$relative_path"
    for ((index = 0; index < ${#parts[@]} - 1; index++)); do
        prefix="${prefix:+$prefix/}${parts[$index]}"
        source_path="$package_root/$prefix"
        target_path="$target/$prefix"

        [[ -e "$target_path" || -L "$target_path" ]] || continue
        [[ -d "$target_path" && ! -L "$target_path" ]] && continue
        is_managed_path "$source_path" "$target_path" && continue

        printf '%s\n' "$prefix"
        return 0
    done

    return 1
}

add_conflict() {
    local relative_path="$1"

    # Several files can share one blocking ancestor; back it up only once.
    if [[ -z "${seen[$relative_path]+x}" ]]; then
        conflicts+=("$relative_path")
        seen["$relative_path"]=1
    fi
}

while IFS= read -r -d '' source_path; do
    relative_path="${source_path#"$package_root"/}"
    if blocking_path="$(find_blocking_ancestor "$relative_path")"; then
        add_conflict "$blocking_path"
        continue
    fi

    target_path="$target/$relative_path"
    if [[ -e "$target_path" || -L "$target_path" ]] \
        && ! is_managed_path "$source_path" "$target_path"; then
        add_conflict "$relative_path"
    fi
done < <(find "$package_root" \( -type f -o -type l \) -print0)

if ((${#conflicts[@]} == 0)); then
    echo "No unmanaged conflicts found"
    exit 0
fi

if [[ "$mode" == "check" ]]; then
    echo "Unmanaged paths would be backed up by make:" >&2
    printf '  - %s\n' "${conflicts[@]}" >&2
    exit 1
fi

# Files that moved here from agent-config are links into its checkout, holding
# live state that agent-config's update discards. Replace one only when the
# repo's copy matches, so the new link resolves to the same contents. Checked
# before any move, so a refusal leaves the home untouched. Other links keep
# the plain backup below.
agent_config="$(realpath -m "${AGENT_CONFIG_DIR:-$target/agent-config}")"
from_agent_config() {
    [[ -L "$1" && -f "$1" && "$(realpath "$1")" == "$agent_config"/* ]]
}

declare -a diverged=()
for relative_path in "${conflicts[@]}"; do
    existing="$target/$relative_path"
    from_agent_config "$existing" && [[ -f "$package_root/$relative_path" ]] || continue
    cmp -s "$existing" "$package_root/$relative_path" || diverged+=("$relative_path")
done
if ((${#diverged[@]})); then
    echo "These links into agent-config differ from the repo's copy; copy them into home/ or remove them, then rerun make:" >&2
    for relative_path in "${diverged[@]}"; do
        printf '  - %s -> %s\n' "$target/$relative_path" "$(realpath "$target/$relative_path")" >&2
    done
    exit 1
fi

backup_root="$target/.dotfiles-backups/$(date -u +%Y%m%dT%H%M%SZ)-$$"

for relative_path in "${conflicts[@]}"; do
    source_path="$target/$relative_path"
    backup_path="$backup_root/$relative_path"
    mkdir -p "$(dirname "$backup_path")"
    if from_agent_config "$source_path"; then
        # Back up the contents: agent-config is about to drop the file.
        cp -- "$source_path" "$backup_path"
        rm -- "$source_path"
    else
        mv -- "$source_path" "$backup_path"
    fi
    printf 'Backed up %s -> %s\n' "$source_path" "$backup_path"
done
