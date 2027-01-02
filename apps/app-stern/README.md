# app-stern

`app-stern` is a pure-Redblue multi-pod Kubernetes log tailer in the style of
[`stern/stern`](https://github.com/stern/stern) (MIT). It watches pods matching
a namespace, label selector and pod-name regex, opens one Kubernetes log stream
per container, and multiplexes every line with a color-coded
`namespace pod container` prefix.

## Features

- Watches pods through the Kubernetes list/watch API, with resource-version
  tracking, bookmarks, label selectors and namespace or all-namespace scope.
- Starts and stops container log streams as pods are added, modified or
  deleted, including a fresh stream for a replacement pod with a new UID.
- Server-side request parameters for namespace, label selector, container,
  `sinceSeconds`, `sinceTime`, `tailLines`, `timestamps` and `follow`.
- Client-side pod-query regex and repeatable include/exclude line regexes.
- Deterministic color assignment with distinct ANSI colors for concurrently
  active streams.
- Reconnect logic that keeps the last resource version on transient watch
  failures, relists on `410 Gone`/expired errors, and suppresses duplicate log
  lines with timestamp-and-content fingerprints plus `sinceTime` continuation.
- Initial tail is requested only on the first successful fetch per stream;
  later reconnects continue from the last observed timestamp.
- Graceful cancellation closes every watch and log stream and exits with
  status 0. `--cancel-after` and `apply_key` model Ctrl-C deterministically.
- Text, raw-message and JSON output modes, plus `--only-log-lines`.

## Requirements

- Redblue `rb` on `PATH` (manifest language `0.2.0`).
- An injected transport boundary (a function returning a bounded response or a
  stream object with `open`/`next`/`close`) for deterministic execution and
  tests. Live HTTP via `network.get` is explicitly `[BLOCKED_BY_CORE]`: Redblue
  cannot enforce a request timeout/cancellation or bound a streaming response
  body, so `stern_live_request` returns a `[BLOCKED_BY_CORE]` error instead of
  hanging or buffering unbounded data. See `docs/ledger/app-stern.md`.

## Run

From `apps/app-stern`:

```sh
rb run src/app-stern.rbl --help
rb run src/app-stern.rbl --version
```

The CLI parses and validates the same options used by the library, but live
`rb run` requests currently fail with `[BLOCKED_BY_CORE]` because Redblue's
live HTTP primitive cannot enforce the required timeout and body/stream limits.
Programs and tests supply a deterministic injected transport instead (see
`tests/fixtures/stern_fixtures.rbl` for the memory transport).

### Options

| Option | Meaning |
| --- | --- |
| `-n, --namespace NAME` | namespace to watch |
| `-A, --all-namespaces` | watch every namespace |
| `-l, --selector SELECTOR` | Kubernetes label selector (server-side) |
| `--field-selector SELECTOR` | Kubernetes field selector (server-side) |
| `--container NAME` | restrict to a container (repeatable) |
| `--exclude-container NAME` | skip a container (repeatable) |
| `--init-containers` | include init containers |
| `-i, --include REGEX` | keep lines matching any include regex |
| `-e, --exclude REGEX` | drop lines matching any exclude regex |
| `--since DURATION` | duration window such as `1h30m`, `10s`, `2d` |
| `--since-time RFC3339` | absolute start time |
| `--tail N` | initial lines per stream (`-1` means all) |
| `-t, --timestamps` | show timestamps |
| `--only-log-lines` | print only messages |
| `-o, --output default\|raw\|json` | output format |
| `--color auto\|always\|never` | ANSI prefix colors |
| `--max-log-requests N` | cap log requests per round |
| `--poll-interval S` | delay between rounds while following |
| `--max-rounds N` | stop after N rounds (`0` follows forever) |
| `--cancel-after N` | inject a Ctrl-C before round N |
| `--server URL` | Kubernetes API base URL |
| `--kubeconfig FILE`, `--context NAME` | rejected with guidance to use `--server` |
| `--once`, `--no-follow` | run one round |
| `-h, --help`, `-V, --version` | help and version |

Positional `pod-query-regex` is matched against pod names client-side.

## Design

The Kubernetes watch endpoint cannot apply regex log filters, so those are
client-side. Everything the API supports is pushed into the request path:
namespace, label selector, container name, `sinceSeconds`/`sinceTime`,
`tailLines`, `timestamps=true` and `follow=true`.

Each stream records its pod UID, container, last timestamp and a bounded set of
line fingerprints. On reconnect the watch resumes from the last resource
version; a `410 Gone` response triggers a clean relist. Log requests resume with
`sinceTime=<last timestamp>`, and fingerprints drop the boundary line that the
API returns again. Deleting a pod closes its streams; adding a replacement UID
creates new streams without touching old output.

Redblue has no OS signal handler, thread scheduler, WebSocket API, or bounded
cancellable HTTP client. The watch and log streams are therefore modelled as a
cooperative round-robin multiplexer over injectable transports, with explicit
deadline, chunk-count and body-size limits; `cancel_after` and
`apply_key("ctrl-c")` prove the cancellation path. The live HTTP boundary and
other core gaps are recorded as `[BLOCKED_BY_CORE]` in
`docs/ledger/app-stern.md`.

## Layout

```
apps/app-stern/
  README.md
  rb.toml
  redblue.manifest
  src/app-stern.rbl                entry point
  src/modules/stern_core.rbl       options, pod/watch/log models, multiplexer, CLI
  modules/                         import directory (links core and test fixture)
  tests/app-stern_test.rbl         deterministic unit and integration tests
  tests/fixtures/stern_fixtures.rbl test-only Kubernetes memory transport
  tests/modules -> ../modules      test-scoped import link
```

## Test

From `apps/app-stern`:

```sh
rb test
```

The suite covers option parsing, duration and pod parsing, selectors, regex
filters, request parameters, color assignment, watch event application,
resource-version reconnects, `410` relisting, pod churn, duplicate suppression,
multiplexed ordering, cancellation and end-to-end memory transports. It needs
no cluster and no network access.
