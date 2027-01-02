# app-zoxide

A frecency-ranked directory jumper written in pure Redblue. It ports the core
zoxide model: every visit increases a directory's rank and refreshes its
timestamp, and queries rank matches by frequency divided by age. Partial path
words resolve to the highest-scoring match, `z` jumps to the best match, and
`zi` provides an interactive picker.

## Features

- Persistent, keyed-HMAC database with detach/verify/exclusive-publish atomic replacement and signed rollback-floor metadata.
- Frecency scoring: `rank` while younger than an hour, then `rank / age_hours`.
- Partial, case-insensitive query matching across all path components.
- Deterministic tie-breaking by recency, rank, and path.
- `add`, `query`/`z`, `zi`, `remove`, `import`, `export`, `list`, `doctor`,
  `init`/`hook`, `help`, and `version` commands.
- Glob and regular-expression exclusions from `--exclude` and `--exclude-file`.
- Shell integration for bash, zsh, and fish, including the configured
  exclusions in the generated `add` hook.
- Legacy zoxide `path|rank|timestamp` databases are detected, migrated, and
  preserved in a `.bak` file.
- Corrupt databases are quarantined as `.corrupt.<token>` and rebuilt from a
  valid backup; unverified payloads are never salvaged.
- Concurrent saves merge with the latest on-disk database. When an operation
  carries its base snapshot, rank increments are applied as deltas so
  simultaneous visits to the same directory are not lost on the happy path.

## Layout

- `src/app-zoxide.rb` - CLI entry point.
- `src/modules/app_zoxide_core.rb` - storage, frecency, matching, picker, shell
  hook generation, and CLI implementation.
- `modules -> src/modules` and `tests/modules -> ../src/modules` - import links.
- `tests/app-zoxide_test.rb` - deterministic unit and integration tests.
- `rb.toml` / `redblue.manifest` - project metadata.

## Usage

From `apps/app-zoxide`:

```sh
rb run src/app-zoxide.rb --db ~/.zoxide.db add /work/repo
rb run src/app-zoxide.rb --db ~/.zoxide.db query repo
rb run src/app-zoxide.rb --db ~/.zoxide.db zi repo
rb run src/app-zoxide.rb --db ~/.zoxide.db --keys down,enter zi
rb run src/app-zoxide.rb --db ~/.zoxide.db --exclude '/tmp/*' add "$PWD"
rb run src/app-zoxide.rb --db ~/.zoxide.db list
rb run src/app-zoxide.rb --db ~/.zoxide.db --json doctor
rb run src/app-zoxide.rb --db ~/.zoxide.db export backup.txt
rb run src/app-zoxide.rb --db ~/.zoxide.db import backup.txt
rb run src/app-zoxide.rb init bash
rb run src/app-zoxide.rb init zsh
rb run src/app-zoxide.rb init fish
```

The default database is `~/.zoxide.db` (falling back to `/run/user/<uid>/.zoxide.db`
or a verified `XDG_RUNTIME_DIR` when `HOME` is unavailable or fails
verification). Pass `--db` to choose another location inside the verified
per-user `HOME`, `/run/user/<uid>`, or verified `XDG_RUNTIME_DIR` state
directory; shared, system, symlinked, non-regular, and metadata-unverified
paths are rejected. `/var/home/<user>` is accepted for immutable-OS home
layouts while other `/var` system locations remain rejected. `HOME` is trusted
only after directory metadata proves it is a real non-symlink directory owned
by the current UID that group/other cannot write; a lexical path or environment
value alone is never sufficient.

The entry point exits `0` on success, `2` for option/usage errors, and `1` for
other failures, using `sys.exit` with the validated code from `main`.

## Commands

| Command | Description |
| --- | --- |
| `add [DIR]` | Record a visit to `DIR`, defaulting to the current directory. |
| `query [WORDS...]` | Print the best frecency match. |
| `z [WORDS...]` | Alias for `query`. |
| `zi [WORDS...]` | Pick a match interactively. |
| `remove [DIR]` | Remove a directory from the database. |
| `list [WORDS...]` | Print every match, best first. |
| `import FILE` | Merge a legacy zoxide database into the active database. |
| `export FILE` | Write the active database in legacy `path\|rank\|timestamp` form. |
| `doctor` | Report database health and optionally rebuild a normalized copy. |
| `init [SHELL]` / `hook [SHELL]` | Print integration for `bash`, `zsh`, or `fish`. |

## Options

| Option | Description |
| --- | --- |
| `--db FILE` | Database path (default `~/.zoxide.db`, `/run/user/<uid>/.zoxide.db` fallback) under the verified per-user state root. |
| `--now SECONDS` | Inject a clock for deterministic runs and tests. |
| `--exclude PATTERN` | Exclude a glob or regular expression. Repeatable. |
| `--exclude-file FILE` | Read one exclusion pattern per line, ignoring blanks and `#` comments. |
| `--score N` | Rank increment for `add` (default 1). |
| `--keys LIST` | Comma or space separated picker keys for `zi`. |
| `--pick N` | Select the Nth filtered match without reading stdin. |
| `--list`, `-l` | List all matches instead of only the best one. |
| `--json` | Print machine-readable JSON where applicable. |
| `--no-merge` | Replace the database instead of merging on save. |
| `--rebuild` | Rewrite a normalized database during `doctor`. |
| `--shell NAME` | Shell for `init`/`hook`. |
| `--command NAME` | Safe executable used by generated hooks (default `zoxide`). |
| `--help`, `-h` | Print usage. |
| `--version`, `-V` | Print the version. |

When no command is supplied, arguments are treated as a `query`.

## Picker keys

`zi` reads one key or query line at a time. A blank line (or `enter`) accepts
the current match; EOF on a closed stdin cancels. Named control keys are
case-insensitive; single-letter navigation keys are lowercase only so uppercase
`J`, `K`, and `G` remain usable in filter queries.

| Input | Action |
| --- | --- |
| `enter`, `return`, `accept`, `tab`, blank line | Accept the current match. |
| `down`, `j`, `ctrl-n` | Move down. |
| `up`, `k`, `ctrl-p` | Move up. |
| `home`, `g` | First match. |
| `end` | Last match. |
| `backspace`, `ctrl-h` | Delete the last query character. |
| `ctrl-u`, `clear` | Clear the query. |
| `esc`, `escape`, `cancel`, `ctrl-c`, `abort` | Cancel. |
| any other text (including `q` and uppercase `J`/`K`/`G`) | Append to the query. |

Picker queries, keys, key lists, line-mode inputs, and aggregate line-mode
bytes are capped. Terminal control/C1 characters are rejected in input and
escaped in output.

## Database and recovery

Native databases are authenticated with keyed HMAC-SHA-256 and start with
`app-zoxide-db 1 <64-hex-hmac>` followed by a single JSON payload line. The
per-user key lives at `~/.zoxide.key` (or `/run/user/<uid>/.zoxide.key` when
`HOME` is unavailable) and must be a regular non-symlink file outside shared
temporary directories. Key creation and incomplete-key recovery are serialized
with an exclusive key lock. A missing, zero-byte, truncated, or malformed key
fails closed whenever the key's state directory contains an existing database
or database backup; the key is never silently rotated and the existing file is
left untouched for audit/recovery. Only a fresh state directory with no
database or backup state can mint a new key; an incomplete key with no
authenticated state is detached to a unique tombstone, inspected, and
either restored/adopted when valid or discarded only when still empty/
incomplete before creating a fresh key. Database, lock, quarantine, backup,
and key paths reject
directories, symlinks, devices, sensitive `/proc`/`/sys`/system targets,
control characters, shared roots (`/tmp`, `/var/tmp`, `/dev/shm`, `/srv`,
`/opt`, `/mnt`, `/media`, etc.), other users' home directories, and overlong
or non-regular files. Metadata is mandatory and fail-closed: existing keys,
locks, claims, tombstones, temporary files, backups, quarantine files, exports,
and the database must present real regular-file metadata proving current-UID
ownership and owner-only (`0600`) permissions, and their immediate enclosing
directory must present non-symlink directory metadata proving current-UID
ownership with no group/other write bits; special permission bits (setuid,
setgid, sticky) are rejected by masking the low 12 bits, not just the low 9.
Missing or partial `mode`/`uid`
metadata fails closed everywhere; lexical paths, environment `HOME`, or
metadata-less `path.lstat` records are never trusted to authorize state access.
Production never activates any test metadata provider from filesystem flags,
environment variables, or command-line arguments: there is no seal file or
auto-bootstrap path. Decisions always use real `path.lstat` and `/proc`
metadata, with `/proc/thread-self` and `/dev/fd` fallbacks for status/environ/
descriptor views when available; if those views are unavailable the affected
operation fails closed. Because the Redblue runtime exposes no `mode` or `uid`
on `path.lstat`, these metadata-gated operations fail closed in production
until the runtime exposes metadata. Tests opt in only by calling the explicit
in-process provider contract (`zx_test_os_provider_set`/
`zx_test_os_provider_default`) from their own test process to supply
deterministic synthetic metadata, UID, process liveness/start time, and clock
for isolated fixture paths. The production CLI entrypoint
(`src/app-zoxide.rb` -> `production_entrypoint`) fails fast with exit 3 if the
test provider seam is active. Because Redblue modules share one namespace and
there is no conditional test-only build, the seam remains exported for tests;
embedding importers must never install it before production calls (documented
residual risk). The provider preserves real `ino`/`dev` fields and
derives missing identity fields from the kernel descriptor (`/proc/self/fdinfo`)
so pinned-inode verification is actually exercised; tests can inject explicit
`inodes`/`devs` mismatches through the provider. Creation is not gated by the
process umask policy: the application creates files exclusively and validates
the resulting private metadata, so common permissive umasks such as `0002` and
`022` do not block key loading, locking, or saves. No `/proc/self/mem`
permission-trust workaround or metadata-less trust path is used.
Database/exchange writes are restricted to immediate app-state children in the
verified per-user root (`.zoxide*` except the `.zoxide.key` namespace, and
`.zx_*` names), and every temporary-to-final rename re-verifies pinned inode
identity.
Stored paths must be absolute and lexically normalized; relative or traversal
paths are rejected from legacy migration, imports, and keyed payloads.

Strict format versioning is enforced: unsupported versions, bad/missing HMACs,
header-stripped JSON, and tampered payloads are rejected as corrupt. Each signed
database carries a monotonically increasing generation and a signed
`<db>.rollback.tmp` rollback floor records the latest authenticated generation
and checksum. Replaying an older signed database, substituting a valid
legacy-formatted file after an authenticated database existed, or corrupting
the rollback floor fails closed; a crash window where the database advanced
before the floor is healed on load. Deleting both the database and its signed
floor remains a tamper-proof-storage limitation of the filesystem API (ZOX-012). Plain-text
legacy zoxide files (`path|rank|timestamp`) are accepted only for explicit
migration and are backed up as `.bak`. Writes go to a unique `.tmp.<token>`
file and are renamed into place; the previous valid file is copied to `.bak`
first. Export is bounded before writing.

On open:

- A valid legacy zoxide database is migrated under the lock and the original is
  kept as `.bak`.
- A corrupt database is detached to `.corrupt.<token>` only after pinning its
  inode and bytes and taking the database lock; the rename is verified against
  the pinned inode and a raced replacement is restored instead of deleted.
- A valid `.bak` is loaded and restored under that same lock; otherwise
  unverified payloads are never salvaged and an empty database is rebuilt. The
  database is re-read under the lock first so a concurrent valid save is never
  quarantined, restored over, or overwritten.

Concurrent updates use an exclusive-create lock file plus a read-merge-write
cycle. Lock payloads carry `pid`, `token`, process `started` time, and a
`created` timestamp for diagnostics. Staleness depends only on owner liveness
and PID start-time identity: a live process with a matching PID and start time
is never reclaimed because of wall-clock age or lease expiry, a live PID whose
start time differs is stale due to PID reuse, and a dead owner or an
incomplete/truncated lock payload is reclaimable. Stale-lock claims, steals,
releases, and incomplete-key cleanup anchor the opened inode through the
descriptor directory (`/proc/self/fd`, falling back to `/proc/thread-self/fd`
or `/dev/fd`), verify its private metadata and normalized raw bytes,
compare-remove via uniquely bounded tombstones, and restore a detached fresh
replacement lock without overwrite-capable rename by using an exclusive-create
claim at the live path; a concurrently created live file is never clobbered.
Existing targets are replaced by detaching the verified inode to a unique
tombstone, verifying identity and bytes, publishing the replacement
exclusively, and then removing only the exact verified tombstone; a raced
replacement is restored/preserved and never overwritten.
Path and descriptor lock reads normalize trailing-line/CRLF differences
identically, and every anchored inspection closes its descriptor on every
branch. The merge keeps on-disk paths that the writer did not know about and,
when a base snapshot is supplied, adds rank deltas so concurrent visits to the
same path accumulate.

Safety limits bound database/export bytes, entry counts, query bytes, exclusion
patterns, shared aggregate regex/glob compile and match work, picker input and
worst-case copy/match/sort/normalization work, legacy line length, descriptor
discovery entries (overflow fails closed), and terminal output. Exclusion
regex compilation draws from one shared aggregate budget across all patterns;
picker construction caps supplied entries at the entry limit and charges
copy/match/sort work before doing it. Bounded file reads delegate to the
descriptor-anchored reader so post-open pinned identity and hard size caps are
enforced before streaming, with linear bounded descriptor-snapshot diffing
instead of uncapped quadratic scans. See
`docs/ledger/app-zoxide.md` and `docs/OUT_OF_SCOPE_FINDINGS_LEDGER.md` for core
API limitations (file mode/owner metadata, `openat`/`O_NOFOLLOW`/`fstat`,
`fsync`, symlink creation fixtures, and process spawning).

## Tests

Run from this directory:

```sh
rb test
bash tests/multiprocess_race.sh
bash tests/verify_gate.sh
```

`tests/verify_gate.sh` is the dedicated deterministic verification gate: it
runs the in-app suites and the deterministic race gate, then executes the real
cross-process `tests/multiprocess_race.sh` harness so CI exercises real
lock/quarantine/rename races without depending on a process-spawn API in
Redblue.

The shell harness launches several real `rb run` processes against the same
database to verify lock/merge, same-path rank accumulation, corrupt/open
quarantine serialization, descriptor-leak checks, real symlink and
`chmod 0600`/`0644` fixtures, and concurrent real rename swaps against atomic
replacement; it also checks real CLI subprocess exit statuses (`--version` 0,
invalid option 2, metadata-less production fail-closed 3, and provider-backed
entrypoint runtime error 1 / malformed argv 2). These host fixtures exercise
real filesystem metadata where the core exposes it (kind, size, symlink,
descriptor-derived inode/device) and verify that production fails closed where
numeric mode/uid metadata is unavailable; synthetic-provider tests are not
claimed to be true production integration for mode/uid enforcement. The
in-app suite skips the host-harness helper when no arguments are supplied. Git
does not preserve non-executable permission bits, so the committed fixture
tree is checked for symlink/regular behavior while the host harness creates
and verifies real `0600`/`0644` modes at run time. Because Redblue has no
process-spawn API, the normal `rb test` gate also runs
`tests/multiprocess_race_gate.rbl`, which deterministically exercises lock
exclusivity in creation windows, stale-anchor raw-mismatch descriptor cleanup,
same-path stale-base rank accumulation, no-clobber lock restoration, lock
release-race preservation, behavioral constant-time/HMAC/rollback tamper
failure branches, and cross-process harness wiring through
`tests/verify_gate.sh`. The
suite drives an explicit in-process provider fixture with isolated paths under
`tests/`, synthetic `0600` file/`0700` directory metadata plus real
descriptor-derived inode/device identity, a fixed UID, mocked PID
liveness/start time, and a deterministic clock, so it does not depend on
ambient host permissions, umask, or `/proc/self/mem`. Bounded stream readers
enforce a hard per-line ceiling in addition to aggregate byte caps and fail
closed on concurrent file growth; bounded path reads use the same descriptor-
anchored identity/size checks as the anchored reader; because
`files.next_line` still allocates a complete physical line before the post-line
check can reject it, a hostile single line can allocate up to the line's full
size before rejection (ZOX-009). Descriptor discovery is capped and fails
closed on a descriptor flood. Production metadata absence is honestly recorded
as `[BLOCKED_BY_CORE]` (ZOX-006): the test provider seam is never activated in
production, and production fails closed without core mode/uid metadata. It covers frecency,
visits, ranking and partial resolution, exclusions, native and
legacy parsing, keyed-HMAC forgery/version/stripped-JSON rejection and strict
byte validation of exported HMAC input bounds, signed rollback/replay and
legacy-downgrade rejection, terminal control sanitization,
symlink/directory/sensitive-path/namespace rejection, special mode-bit
rejection, migration, quarantine, backup
recovery, concurrent merges and stale-lock claims with pinned compare-remove
and racing fresh-lock restoration, pre/post-detach atomic replacement races,
owner-liveness/PID-start-time staleness
without lease or wall-clock override, fail-closed key loss with existing
database/backup state and fresh-state-only key generation, per-line stream
ceilings and concurrent append/growth rejection, key lock contention and
incomplete-key tombstones, relative/traversal path rejection, `/var/home` policy and
portable descriptor/proc fallbacks, strict provider-backed metadata
fail-closed behavior with inode-mismatch rejection, byte, query, aggregate regex, and picker
copy/match/sort budget limits plus the picker entry cap, malformed inputs,
persistent add/remove/import/export, the picker, shell hooks for all three
shells, CLI option parsing, entrypoint wrapping/exit-code mapping and source
wiring, and end-to-end CLI usage.
