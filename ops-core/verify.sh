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

RB_BIN="$(command -v rb || true)"
[ -n "$RB_BIN" ] || { echo "[FAIL] 'rb' compiler binary not found on PATH" >&2; exit 6; }

RAN=0
for tf in "$APP_DIR/tests/"*.rbl "$APP_DIR/tests/"*.redblue "$APP_DIR/tests/"*.rb; do
    [ -f "$tf" ] || continue
    RAN=$((RAN + 1))
    if grep -qE '^[[:space:]]*test[[:space:]]+"' "$tf"; then
        (cd "$APP_DIR" && "$RB_BIN" test "tests/$(basename "$tf")")
    else
        (cd "$APP_DIR" && "$RB_BIN" run "tests/$(basename "$tf")")
    fi
done

[ "$RAN" -gt 0 ] || { echo "[FAIL] No .rbl/.redblue/.rb test files found in $APP_DIR/tests" >&2; exit 7; }
echo "[PASS] Application '$APP' passed delta verification ($RAN test file(s))."
