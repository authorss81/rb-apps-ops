#!/usr/bin/env bash
# =============================================================================
# ops-core/verify.sh — Single-Target Delta Testing Gate (Apps Track)
# Usage: ops-core/verify.sh <app-name> [target_repo]
# =============================================================================

set -euo pipefail

APP="${1:-}"
REPO_DIR="${2:-../target-repo}"

[ -n "$APP" ] || { echo "Usage: $0 <app-name> [target_repo]" >&2; exit 1; }
APP_DIR="$REPO_DIR/apps/$APP"

echo "=== Delta Verification Gate (app): $APP ==="
[ -d "$APP_DIR" ] || { echo "[FAIL] Missing app directory: $APP_DIR" >&2; exit 2; }
[ -d "$APP_DIR/src" ] || { echo "[FAIL] Missing src/ directory in $APP_DIR" >&2; exit 3; }
[ -d "$APP_DIR/tests" ] || { echo "[FAIL] Missing tests/ directory in $APP_DIR" >&2; exit 4; }

if grep -rnE "TODO|FIXME|unimplemented!" "$APP_DIR/src" >/dev/null 2>&1; then
    echo "[FAIL] Placeholder marker detected in $APP_DIR/src" >&2
    exit 5
fi

# Reject flattened symlink files (mode 100644 text file holding 'src/modules' or '../modules')
for _mf in "$APP_DIR/modules" "$APP_DIR/tests/modules"; do
    if [ -f "$_mf" ] && [ ! -L "$_mf" ]; then
        echo "[FAIL] '$_mf' is a regular file instead of a symlink/directory (flattened symlink bug)" >&2
        exit 10
    fi
done

if git -C "$REPO_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
    NEW_RB=$( { git -C "$REPO_DIR" ls-files --others --exclude-standard -- "apps/$APP/*.rb" "apps/$APP/**/*.rb"; git -C "$REPO_DIR" diff --cached --name-only --diff-filter=A -- "apps/$APP/*.rb" "apps/$APP/**/*.rb"; } 2>/dev/null || true )
    if [ -n "$NEW_RB" ]; then
        echo "[FAIL] Newly created .rb file(s) detected — rename to .rbl (never create new .rb files):" >&2
        echo "$NEW_RB" >&2
        exit 9
    fi
fi

RB_BIN="$(command -v rb || true)"
[ -n "$RB_BIN" ] || { echo "[FAIL] 'rb' compiler binary not found on PATH" >&2; exit 6; }

RAN=0
PER_FILE_TIMEOUT="${VERIFY_FILE_TIMEOUT:-600}"
for tf in "$APP_DIR/tests/"*.rbl "$APP_DIR/tests/"*.redblue "$APP_DIR/tests/"*.rb; do
    [ -f "$tf" ] || continue
    RAN=$((RAN + 1))
    TF_BASE="$(basename "$tf")"
    rc=0
    if grep -qE '^[[:space:]]*test[[:space:]]+"' "$tf"; then
        (cd "$APP_DIR" && timeout "$PER_FILE_TIMEOUT" "$RB_BIN" test "tests/$TF_BASE") || rc=$?
    else
        (cd "$APP_DIR" && timeout "$PER_FILE_TIMEOUT" "$RB_BIN" run "tests/$TF_BASE") || rc=$?
    fi
    if [ "$rc" -ne 0 ]; then
        [ "$rc" -eq 124 ] && echo "[FAIL] Timeout (${PER_FILE_TIMEOUT}s) running tests/$TF_BASE" >&2
        exit "$rc"
    fi
done

[ "$RAN" -gt 0 ] || { echo "[FAIL] No .rbl/.redblue/.rb test files found in $APP_DIR/tests" >&2; exit 7; }
echo "[PASS] Application '$APP' passed delta verification ($RAN test file(s))."
