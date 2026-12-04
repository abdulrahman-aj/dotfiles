#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
check="$repo/scripts/check-t3-settings.py"
fixtures="$(mktemp -d)"
trap 'rm -rf "$fixtures"' EXIT

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

# $1 = case name, stdin = settings.json contents
fixture() {
    mkdir -p "$fixtures/$1"
    cat > "$fixtures/$1/settings.json"
    printf '%s\n' "$fixtures/$1/settings.json"
}

passes() { python3 "$check" "$@" 2>/dev/null || fail "check rejected: $*"; }
rejects() { ! python3 "$check" "$1" 2>/dev/null || fail "check accepted: $1"; }

passes
passes "$(fixture clean <<'JSON'
{"favorites": [], "providerInstances": {"opencode": {"environment": {},
 "config": {"serverPassword": "", "binaryPath": "opencode"}}}}
JSON
)"
rejects "$(fixture new-key <<'JSON'
{"favorites": [], "brandNewSetting": true}
JSON
)"
rejects "$(fixture server-password <<'JSON'
{"providerInstances": {"opencode": {"config": {"serverPassword": "hunter2"}}}}
JSON
)"
rejects "$(fixture speech-credentials <<'JSON'
{"cloudSpeechCredentials": {"openai": "sk-test"}}
JSON
)"
rejects "$(fixture provider-environment <<'JSON'
{"providerInstances": {"codex": {"environment": {"OPENAI_BASE_URL": "x"}}}}
JSON
)"

echo "T3 settings check test passed"
