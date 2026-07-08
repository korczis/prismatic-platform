#!/usr/bin/env bash
# One-shot LAB smoke: seed -> policies -> capability matrix -> agent render demo.
# Precondition: dev server already running (see README.md). FAKE data only.
set -euo pipefail
cd "$(dirname "$0")"
./01-seed.sh >/dev/null
./02-policies.sh >/dev/null
./03-policy-tests.sh
./04-agent-demo.sh
echo "SMOKE OK"
