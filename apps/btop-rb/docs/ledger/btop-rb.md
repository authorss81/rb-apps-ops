# btop-rb ledger

## [BLOCKED_BY_CORE] Raw terminal input / key events
- Impact: interactive controls are line-oriented (`input()` + Enter); no raw single-keypress mode, key-up events, or non-blocking poll.
- Workaround: command-per-line navigation; blank line/EOF quits.

## [BLOCKED_BY_CORE] Terminal size detection
- Impact: cannot auto-fit panels to the current terminal.
- Workaround: `--width`/`--page-size` CLI options with safe clamping.

## [BLOCKED_BY_CORE] Portable process/resource metrics API
- Impact: metrics are collected by parsing Linux `/proc` directly.
- Workaround: `/proc` parsers with defensive degraded-mode handling and `--proc-root` for fixtures/mounted proc trees.

## [BLOCKED_BY_CORE] Filesystem durability, metadata, and bounded-read primitives
- Impact: no `fsync`/directory-sync API; `path.lstat` in Redblue 0.17 exposes only `kind`/`size`/`is_symlink` (the code captures inode/dev/uid/gid/mode/mtime when a future runtime exposes them, but they are unavailable today); there is no `O_NOFOLLOW`/open-at-fd read or append, no chunked/bounded-read API, no descriptor identity/stat call, and `files.rename` has no rename-no-replace variant. `path.lstat` + `files.create_exclusive` let btop-rb reject symlinked/non-directory parent components, final symlinks and dangling symlinks, FIFOs/devices/directories, pre-check size before reading, post-read re-check kind/symlink/size plus mandatory bounded SHA-256 content-digest binding (or metadata identity when a runtime exposes it), and prevent temp-name/lock symlink clobbering, but a hostile writer can still swap a path between `lstat` and `files.read`/`files.append`/`files.delete` or replace a renamed target; because the digest probe is also a separate path read, a transient swap between probe and consume can still pass, and `remove_file_quiet` can delete a swapped target. Both `read_text_status_limited` and `path_stat_status` still call whole-file `files.read` after an `lstat` size check (with post-read cap/digest verification), so a file that grows after the pre-check can allocate before rejection, and a special file swapped into the path after preflight can still block without a non-blocking no-follow fd read. Atomic rename+checksum verifies staged content and reduces process-crash windows but cannot guarantee power-loss writeback, close the lstat/read TOCTOU window, or replace `files.rename` with a no-replace primitive. This is a formal release blocker (BTOP-010).
- Workaround: shared `read_text_status_limited` reader with symlinked/non-directory parent-component `path.lstat` walk that fails closed on every lstat error except explicit ENOENT, final-component symlink/non-regular rejection, leaf-refusal fail-closed on unknown lstat errors, `path.lstat` regular-file/size pre-check and post-read kind/symlink/size plus inode/dev/uid/gid/mode/mtime identity comparison with mandatory non-empty digest binding to the consumed text before every state/proc read, pre- and post-read byte caps (invalid/NaN/non-positive limits fail closed to rejection), NUL/binary and empty-file rejection, exact 11-field `/proc/stat` row validation, saturated near-`MAX_FINITE` `cpu_usage` idle sums, parser-tracked meminfo presence flags (`has_mem_total`/`has_mem_free`/`has_mem_available`) that cannot be spoofed by raw substrings, pre-`files.exists` path validation in repair, `files.create_exclusive` exclusive temp siblings + staged read validation + rename, strict valid-payload managed-file checks, checksum validation, rolling `.bak`, quarantine/prune of corrupt files, bounded JSON depth/node pre-scan, full U+E0000..U+E007F tag stripping, bounded combining/zero-width truncation, shared path validation, and fullwidth CSV formula guards. No secret/environment API exists for keyed checkpoint integrity either, so checkpoints are explicitly documented and reported as untrusted input whose unkeyed checksums detect corruption only. Residual gaps are tracked as BTOP-006/BTOP-007/BTOP-010 in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`. **Release is formally BLOCKED on BTOP-010 until Redblue core exposes descriptor-bound/no-follow bounded I/O (`openat`/`O_NOFOLLOW`, `read_bounded`, `fstat`, `unlink_at`); path-based mitigations cannot close the TOCTOU/symlink-swap and unbounded-growth windows.**

## [BLOCKED_BY_CORE] Advisory file locking / process-exit status API
- Impact: no process-exit status API, advisory `flock`, owner-checked atomic unlock, no-follow append, or rename-no-replace for lock compaction. Without an exit primitive the CLI cannot return a clean non-zero status: `exit_code` uses a bounded, sanitized `to_number("btop-rb: " + message)` runtime error (no `assert` stack dump) so failed entry-point runs exit non-zero, tracked as BTOP-004 in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`. Lock acquisition rejects symlink/dangling-symlink/non-regular lock paths via `path.lstat`, creates a missing lock with `files.create_exclusive`, and uses an append-ordered claim log (`files.append` complete JSON lines with first-live-record-wins) plus exclusive-create staging before compaction for existing locks; this prevents two cooperating instances from both winning a missing or stale lock. The remaining gap is a hostile non-cooperating writer racing the lstat-to-append/compaction path, swapping the lock path after preflight, or appending corrupt complete lines; release stays read-check-delete. Crash-torn final unterminated JSON claims are ignored and cleared before the next append, but a complete-line writer can still corrupt a lock. Residual gaps are tracked as BTOP-009 in `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md`.
- Workaround: `path.lstat` symlink/non-regular lock-path rejection, `files.create_exclusive` atomic initial lock creation, append-ordered strict-schema (`app`, `version`, `heartbeat`, `beats`, PID/session) claim log with heartbeat aging, stale/dead-owner detection, host-`/proc` start-time/boot-id identity checks, untrusted custom `--proc-root` identity separation, root-aware session-checked release, and explicit age-based takeover.


Slice 24 review hardening: bounded SafeRender history-core scanning with
`CORE_MAX_LIST_SCAN`/`CORE_MAX_CORES`, enforced a positive sampling interval
floor (`CORE_MIN_INTERVAL`) in option sanitization and `collect_view_from`,
added type and negative-index guards to `is_task_counts`/`number_at`/`text_at`,
routed recovery/persistence errors and warnings through bounded error helpers,
and formally downgraded checkpoint trust (`checkpoint_trust_status`,
`io_hardening_status.checkpoint_trusted/authenticated: no`, read results
marked `trusted: no`) with adversarial tests for recomputed-digest malicious
checkpoints and lstat/read/lstat identity-swap conditions. Descriptor-based
no-follow I/O remains the unresolved core gap in BTOP-006/007/010.

Slice 25-28 review hardening: mandatory digest binding in
`stat_identity_matches`, volatile-proc exemption handled before metadata binding
with one-sided-flag rejection, fail-closed invalid read limits and post-read
byte cap/digest verification, fail-closed lstat error handling in
`path_parent_has_symlink` and `path_leaf_refusal`, parser-tracked meminfo
presence flags replacing raw substring checks, an importable `btop_entry`
module exercised by tests for real import-to-exit-code behavior, and adversarial
tests for invalid limits, ENOTDIR lstat failures, leaf symlinks, volatile
half-flag pairs, and spoofed meminfo lines. Release remains formally blocked on
BTOP-010 (descriptor-bound/no-follow bounded state I/O unavailable in core).
