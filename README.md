# rbl-app/ops

Autonomous orchestrator for [`rbl-app/apps`](https://github.com/rbl-app/apps) (Redblue Practical Apps (<=4 Parallel Workers)).

## Workflows
- `.github/workflows/worker.yml`: Up to 18 parallel OpenCode workers (2 reserved CI slots), executing `ops-core/dispatch.sh`.
- `.github/workflows/auditor.yml`: Automated domain gap auditor replenishing `phases.json`.
- `.github/workflows/nightly_sweep.yml`: Resumable 6-hour single-target delta sweep with cursor checkpointing.
- `.github/workflows/smoke_test.yml` & `smoke_parallel.yml`: Preflight validation for secrets, `phases.json`, and `rb` release tooling.
- `.github/workflows/triage_evaluator.yml`: Automated compiler regression vs. downstream obsolescence attribution.
