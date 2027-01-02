#!/usr/bin/env bash
# Real cross-process race harness for app-zoxide lock/quarantine serialization.
# Run from apps/app-zoxide: bash tests/multiprocess_race.sh
set -euo pipefail
cd "$(dirname "$0")/.."
# Each worker runs several full keyed save cycles; raise the interpreter step
# budget for this host-level harness so contention retries are not cut short.
export REDBLUE_MAX_STEPS="${REDBLUE_MAX_STEPS:-1000000000}"
DB="$(pwd)/tests/.zoxide_multiprocess_$$.db"
cleanup() {
    rm -f "$DB" "$DB".* tests/.zoxide_multiprocess_"$$"_*.db tests/.zoxide_multiprocess_"$$"_*.db.*
}
trap cleanup EXIT
rm -f "$DB" "$DB".*

rb run tests/multiprocess_race_worker.rbl seed "$DB"
pids=()
for w in 1 2 3 4; do
    rb run tests/multiprocess_race_worker.rbl write "$DB" "$w" 8 &
    pids+=("$!")
done
for p in "${pids[@]}"; do wait "$p"; done
if [ -e "$DB.lock" ]; then
    echo "FAIL: lock file remained after concurrent saves" >&2
    exit 1
fi

rb run tests/multiprocess_race_worker.rbl check "$DB"

# Same-path concurrent increments must accumulate exactly (no lost ranks).
pids=()
for w in 1 2 3 4; do
    rb run tests/multiprocess_race_worker.rbl shared "$DB" "$w" 8 &
    pids+=("$!")
done
for p in "${pids[@]}"; do wait "$p"; done
if [ -e "$DB.lock" ]; then
    echo "FAIL: lock file remained after same-path rank race" >&2
    exit 1
fi
# Seed shared rank 1 + 4 workers * 8 increments = 33.
rb run tests/multiprocess_race_worker.rbl check "$DB" 33

# Stale-anchor raw-mismatch contention must not leak descriptors in a real process.
rb run tests/multiprocess_race_worker.rbl fdleak "$DB"

# Corrupt-database open must serialize with concurrent valid saves without
# quarantining or deleting a freshly written valid database.
CORRUPT="$DB.corrupt_race"
rm -f "$CORRUPT" "$CORRUPT".*
printf 'corrupt-race-bytes\n' > "$CORRUPT"
pids=()
rb run tests/multiprocess_race_worker.rbl open "$CORRUPT" 4 &
pids+=("$!")
for w in 5 6; do
    rb run tests/multiprocess_race_worker.rbl write "$CORRUPT" "$w" 4 &
    pids+=("$!")
done
for p in "${pids[@]}"; do wait "$p"; done
if [ -e "$CORRUPT.lock" ]; then
    echo "FAIL: lock file remained after concurrent corrupt-open race" >&2
    exit 1
fi
rm -f "$CORRUPT".corrupt.*
if [ ! -e "$CORRUPT" ] || ! head -c 18 "$CORRUPT" | grep -q 'app-zoxide-db 1 '; then
    echo "FAIL: corrupt database path was left un-rebuilt" >&2
    exit 1
fi
# Real filesystem metadata fixtures: real symlink, real 0600 and 0644 modes.
REAL_DIR="$(pwd)/tests/.zx_real_os_$$"
rm -rf "$REAL_DIR"
mkdir -p "$REAL_DIR"
chmod 700 "$REAL_DIR"
printf 'real-private\n' > "$REAL_DIR/private.db"
chmod 600 "$REAL_DIR/private.db"
printf 'real-world\n' > "$REAL_DIR/world.db"
chmod 644 "$REAL_DIR/world.db"
printf 'real-world-state\n' > "$REAL_DIR/.zoxide.world.db"
chmod 644 "$REAL_DIR/.zoxide.world.db"
printf 'real-private-state\n' > "$REAL_DIR/.zoxide.private.db"
chmod 600 "$REAL_DIR/.zoxide.private.db"
ln -s private.db "$REAL_DIR/link.db"
if [ "$(stat -c %a "$REAL_DIR/private.db")" != "600" ]; then
    echo "FAIL: real private fixture mode was not 0600" >&2
    rm -rf "$REAL_DIR"
    exit 1
fi
if [ "$(stat -c %a "$REAL_DIR/world.db")" != "644" ]; then
    echo "FAIL: real world fixture mode was not 0644" >&2
    rm -rf "$REAL_DIR"
    exit 1
fi
if [ "$(stat -c %a "$REAL_DIR/.zoxide.world.db")" != "644" ]; then
    echo "FAIL: real world state fixture mode was not 0644" >&2
    rm -rf "$REAL_DIR"
    exit 1
fi
if [ "$(stat -c %a "$REAL_DIR/.zoxide.private.db")" != "600" ]; then
    echo "FAIL: real private state fixture mode was not 0600" >&2
    rm -rf "$REAL_DIR"
    exit 1
fi
if [ ! -L "$REAL_DIR/link.db" ]; then
    echo "FAIL: real symlink fixture was not a symlink" >&2
    rm -rf "$REAL_DIR"
    exit 1
fi
rb run tests/multiprocess_race_worker.rbl realos "$REAL_DIR"
rm -rf "$REAL_DIR"

# End-to-end real filesystem symlink rejection across save/export/open/backup/quarantine.
SYM_DIR="$(pwd)/tests/.zx_real_symlink_$$"
rm -rf "$SYM_DIR"
mkdir -p "$SYM_DIR"
chmod 700 "$SYM_DIR"
printf 'real-symlink-target\n' > "$SYM_DIR/target"
chmod 600 "$SYM_DIR/target"
ln -s target "$SYM_DIR/.zoxide.save_link"
ln -s target "$SYM_DIR/.zoxide.export_link"
ln -s target "$SYM_DIR/.zoxide.open_link"
ln -s target "$SYM_DIR/.zx_quarantine_link"
ln -s target "$SYM_DIR/.zoxide.backup_link_target.bak"
ln -s target "$SYM_DIR/.zoxide.recover_link_target.bak"
if [ "$(stat -c %a "$SYM_DIR/target")" != "600" ] || [ ! -L "$SYM_DIR/.zoxide.save_link" ] || [ ! -L "$SYM_DIR/.zoxide.backup_link_target.bak" ]; then
    echo "FAIL: real symlink fixture setup failed" >&2
    rm -rf "$SYM_DIR"
    exit 1
fi
rb run tests/multiprocess_race_worker.rbl realsym "$SYM_DIR"
if [ "$(cat "$SYM_DIR/target")" != "real-symlink-target" ] || [ ! -L "$SYM_DIR/.zx_quarantine_link" ]; then
    echo "FAIL: real symlink target or link was modified" >&2
    rm -rf "$SYM_DIR"
    exit 1
fi
rm -rf "$SYM_DIR"

# Concurrent real rename swaps against atomic target replacement must fail
# closed or preserve a raced file without hanging or crashing.
SWAP_TARGET="$DB.swap"
printf 'swap-seed\n' > "$SWAP_TARGET"
chmod 600 "$SWAP_TARGET"
(
    i=0
    while [ "$i" -lt 400 ]; do
        printf 'adversary-%s\n' "$i" > "$SWAP_TARGET.adv.$$"
        chmod 600 "$SWAP_TARGET.adv.$$"
        mv -f "$SWAP_TARGET.adv.$$" "$SWAP_TARGET" 2>/dev/null || true
        i=$((i + 1))
    done
) &
SWAP_PID=$!
rb run tests/multiprocess_race_worker.rbl swapstress "$SWAP_TARGET" 6
kill "$SWAP_PID" 2>/dev/null || true
wait "$SWAP_PID" 2>/dev/null || true
rm -f "$SWAP_TARGET.adv.$$"
if [ ! -e "$SWAP_TARGET" ]; then
    echo "FAIL: rename-swap target disappeared" >&2
    exit 1
fi
rm -f "$SWAP_TARGET" "$SWAP_TARGET".*

# CLI entrypoint process exit checks. Production metadata is unavailable on
# this runtime, so metadata-gated commands fail closed with exit 3; the
# provider-backed worker verifies the runtime-error exit 1 path and malformed
# entrypoint exit 2 through the real entrypoint/sys.exit wiring.
set +e
rb run src/app-zoxide.rb --version >/dev/null 2>&1
rc=$?
if [ "$rc" -ne 0 ]; then
    echo "FAIL: CLI --version exited $rc instead of 0" >&2
    exit 1
fi
rb run src/app-zoxide.rb --definitely-invalid >/dev/null 2>&1
rc=$?
if [ "$rc" -ne 2 ]; then
    echo "FAIL: CLI invalid option exited $rc instead of 2" >&2
    exit 1
fi
rb run src/app-zoxide.rb --db /tmp/zx_cli_fail_closed.db --now 1000 query missing >/dev/null 2>&1
rc=$?
if [ "$rc" -ne 3 ]; then
    echo "FAIL: CLI metadata-less production query exited $rc instead of fail-closed 3" >&2
    exit 1
fi
rb run tests/multiprocess_race_worker.rbl entrypoint "$DB.entry"
rc=$?
if [ "$rc" -ne 1 ]; then
    echo "FAIL: provider-backed entrypoint runtime error exited $rc instead of 1" >&2
    exit 1
fi
rb run tests/multiprocess_race_worker.rbl entrymalformed "$DB.entry"
rc=$?
if [ "$rc" -ne 2 ]; then
    echo "FAIL: malformed entrypoint exited $rc instead of 2" >&2
    exit 1
fi
rm -f "$DB.entry" "$DB.entry".* /tmp/zx_cli_fail_closed.db
set -e

echo "multiprocess race harness passed"
