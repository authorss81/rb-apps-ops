# app-yq

Multi-format YAML/JSON/XML query engine with jq-style expressions, in-place mutation, and atomic file rewrites.

## Features

- Parse YAML, JSON, and XML into a shared document model.
- Evaluate jq-style path expressions (including `[]`, wildcards, slices like `.[1:3]`, pipes, `select`, constructors, arithmetic/comparisons).
- Mutate documents with assignment/update operators (`=`, `|=`, `+=`, `-=`, `*=`, `/=`, `//=`) and `del(...)`.
- Process multi-document YAML/JSON streams independently; merge or overwrite streams with `--merge` / `--overwrite`.
- In-place edits (`-i`) via same-directory temp file + atomic rename; optional backups (`--backup`, `--backup-suffix`).
- Parse/evaluation errors include line/column diagnostics; missing pure paths return non-zero status.

## Usage

Run from `apps/app-yq`:

```sh
rb run src/app-yq.rb '.a.b' config.yaml
rb run src/app-yq.rb -o json '.items[].name' data.yaml
rb run src/app-yq.rb --input-format xml '.root.name' data.xml
rb run src/app-yq.rb -i '.a.b = 2' config.yaml
rb run src/app-yq.rb --merge '.' a.yaml b.yaml
rb run src/app-yq.rb -s 'length' docs.yaml
```

Options: `-i/--inplace`, `-o/--output-format`, `--input-format`, `-j/-y/-x`, `--merge`, `--overwrite`, `--backup`, `--backup-suffix`, `-r/--raw-output`, `-s/--slurp`, `-n/--null-input`, `-e/--exit-status`, `-N/--no-doc-separators`, `-h/--help`, `-V/--version`.

## Notes

- Security/Unicode policy: YAML and XML reject C0/C1 controls, Unicode format controls (including bidi overrides, zero-width characters, soft hyphen, line/paragraph separators), noncharacters and mid-document UTF-8 BOMs; one leading UTF-8 BOM is accepted and stripped, XML normalizes CRLF/CR to LF, and YAML normalizes CRLF/CR to LF. XML `<!DOCTYPE>`/`<!ENTITY>` declarations and all non-builtin entity references are rejected to prevent XXE and entity-expansion attacks. JSON follows RFC 8259/jq compatibility: a leading BOM is stripped, raw C0 controls in strings are rejected, and bidi/zero-width format controls are preserved as ordinary string content in values and serialized output; this asymmetry is intentional and pinned by tests. Filter nesting is capped at 32 before recursive-descent parsing so hostile `((((...))))` input fails closed before reaching the VM call-depth limit.
- In-place writes use an exclusive same-directory temp file seeded from the pinned verified source (preserving mode on platforms where `files.copy` does), revalidate identity/content before commit, and roll back transactionally on failure. Redblue has no `fsync`, `chmod`, mode/uid metadata, or descriptor-relative `renameat`/`unlinkat` API, so power-loss durability, mode enforcement, and the residual final-check-to-path-syscall windows for commit/delete are reported honestly by `yc_write_safety_status()` (`fsync_available: no`, `durable_to_power_loss: no`, `residual_toctou_window/path_based_commit_residual/path_based_delete_residual: yes`) and tracked in `docs/ledger/app-yq.md`.
- Stream readers pin regular-file handles through their already-open `/proc/self/fd/N` descriptor and recheck regular kind, size, realpath and identity before and immediately before the byte-exact read, preserving newlines/CRLF/lone CR byte-for-byte. Non-regular pipe/FIFO/device streams are rejected fail-closed before reading because core exposes no bounded raw-chunk or terminator-preserving reader; `/dev/null` remains accepted as exact empty input. Core still lacks chunked reads, so a concurrent grow between the final metadata recheck and `files.read` remains a documented residual window.
- XML is projected as records (`+@attr` for attributes, `+content` for pure text, `+nodes` for order-preserving mixed content); repeated child elements become lists. `+content` cannot be combined with child elements, raw `]]>` outside CDATA is rejected, and XML declarations are accepted only once at the very start of the document.
- Redblue has no process-exit API; the CLI returns status in its result record and prints diagnostics to stderr.

## Development

```sh
rb test
```
