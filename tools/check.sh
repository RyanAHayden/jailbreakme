#!/usr/bin/env bash
# Runner gate: web tests + iOS compile check.
set -euo pipefail
cd "$(dirname "$0")/.."

node --test

if why=$(ios/build.sh --probe 2>&1); then
  ios/build.sh --compile
else
  echo "check: iOS compile skipped (${why//$'\n'/; })"
fi
echo "check ok"
