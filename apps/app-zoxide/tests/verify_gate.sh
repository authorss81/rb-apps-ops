#!/usr/bin/env bash
# Dedicated deterministic verification gate for app-zoxide.
# Runs the in-app suites plus the real cross-process race harness so CI can
# execute every gate deterministically without relying on process-spawn APIs
# that Redblue does not expose.
set -euo pipefail
cd "$(dirname "$0")/.."
rb test tests/app-zoxide_test.rb
rb test tests/multiprocess_race_gate.rbl
bash tests/multiprocess_race.sh
echo "app-zoxide verification gate passed"
