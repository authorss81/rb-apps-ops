# app-yq

Multi-format YAML/JSON/XML query engine with jq-style expressions, in-place mutation, and atomic file rewrites.

## Features

- Parse YAML, JSON, and XML into a shared document model.
- Evaluate jq-style path expressions (including `[]`, wildcards, slices like `.[1:3]`, pipes, `select`, constructors, arithmetic/comparisons).
- Mutate documents with assignment/update operators (`=`, `|=`, `+=`, `-=`, `*=`, `/=`, `//=`) and `del(...)`.
- Process multi-document YAML/JSON streams independently; merge or overwrite streams with `--merge` / `--overwrite` (including the slurped document list when combined with `-s/--slurp`).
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

Options: `-i/--inplace`, `-o/--output-format`, `--input-format`, `-j/-y/-x`, `--merge`, `--overwrite`, `--backup`, `--backup-suffix`, `--allow-unverified-metadata`, `-r/--raw-output`, `-s/--slurp`, `-n/--null-input`, `-e/--exit-status`, `-N/--no-doc-separators`, `-h/--help`, `-V/--version`.

## Notes

- YAML double-quoted scalars support the complete YAML 1.2 escape set (`\0`, `\a`, `\b`, `\t`, `\n`, `\v`, `\f`, `\r`, `\e`, `\ `, `\"`, `\/`, `\\`, `\N`, `\_`, `\L`, `\P`, `\xXX`, `\uXXXX`, `\UXXXXXXXX`) and escaped line continuations that strip indentation while preserving significant later spaces.
- Security/Unicode policy: YAML and XML reject C0/C1 controls, Unicode format controls (including bidi overrides, zero-width characters, soft hyphen, line/paragraph separators), noncharacters and mid-document UTF-8 BOMs; one leading UTF-8 BOM is accepted and stripped, XML normalizes CRLF/CR to LF, and YAML normalizes CRLF/CR to LF. XML `<!DOCTYPE>`/`<!ENTITY>` declarations and all non-builtin entity references are rejected to prevent XXE and entity-expansion attacks. JSON follows RFC 8259/jq compatibility: a leading BOM is stripped, raw C0 controls in strings are rejected, and bidi/zero-width format controls are preserved as ordinary string content in values and serialized output; this asymmetry is intentional and pinned by tests. Filter nesting is capped at 32 before recursive-descent parsing so hostile `((((...))))` input fails closed before reaching the VM call-depth limit.
- In-place atomic writes use an exclusive same-directory temp file created directly with the complete target content (never create-then-write through a reopened path), revalidate identity/content before commit, and roll back transactionally on failure. Because Redblue has no `fsync`, `chmod`/`fchmod`, `chown`/`fchown`, mode/uid/gid metadata, or xattr/ACL/SELinux APIs, atomic replacement cannot verify or preserve metadata and fails closed by default; pass `--allow-unverified-metadata` to explicitly opt in, or use `--no-atomic` to rewrite the existing inode directly and preserve its metadata. `yc_write_safety_status()` reports these limits and `docs/ledger/app-yq.md` records the explicit `[BLOCKED_BY_CORE]` items.
- XML is projected as records (`+@attr` for attributes, `+content` for pure text, `+nodes` for order-preserving mixed content); repeated child elements become lists. `+content` cannot be combined with child elements, raw `]]>` outside CDATA is rejected, and XML declarations are accepted only once at the very start of the document.
- Redblue has no process-exit API; the CLI returns status in its result record and prints diagnostics to stderr.

## Development

```sh
rb test
```
