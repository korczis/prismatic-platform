#!/usr/bin/env bash
# Regression (GitLab #2109): `scripts/ci/pack-sources-ci.sh validate` runs
# under `set -Eeuo pipefail`, and cmd_validate did
#
#     archive=$(ls -t "$OUTPUT_DIR"/*.zip 2>/dev/null | head -1)
#     if [[ -z "$archive" ]]; then log_error "No archive found ..."; return 1; fi
#
# With no zip in the output directory, ls fails, pipefail fails the pipeline
# and the assignment aborted the script with exit 1 before the message.
#
# Only the read-only `validate` command runs, against a sandbox output dir.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/ci/pack-sources-ci.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/empty" "$SANDBOX/packed" "$SANDBOX/src/config"

run_validate() {
  env CI=true PACK_SOURCES_OUTPUT_DIR="$1" bash "$TARGET" validate 2>&1
}

printf '\nset -e assignment: pack-sources-ci.sh validate\n\n'

# ── 1. No archive in the output directory ───────────────────────────────────
printf 'Empty output directory\n'
out="$(run_validate "$SANDBOX/empty")" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"No archive found in $SANDBOX/empty"* ]]; then
  pass "reaches the no-archive error and exits 1"
else
  fail "expected the no-archive error; rc=$rc out='$out'"
fi

# ── 2. Positive control: a well-formed archive validates ────────────────────
printf 'Well-formed archive\n'
if command -v zip >/dev/null 2>&1 && command -v unzip >/dev/null 2>&1; then
  printf '# stub\n' > "$SANDBOX/src/CLAUDE.md"
  printf 'defmodule Stub.MixProject do\nend\n' > "$SANDBOX/src/mix.exs"
  printf 'import Config\n' > "$SANDBOX/src/config/config.exs"
  (cd "$SANDBOX/src" && zip -qr "$SANDBOX/packed/prismatic-platform-stub.zip" .)
  out="$(run_validate "$SANDBOX/packed")" && rc=0 || rc=$?
  if [[ "$rc" -eq 0 && "$out" == *"Validation complete"* ]]; then
    pass "a complete archive validates"
  else
    fail "positive control: rc=$rc out='$out'"
  fi
else
  fail "zip/unzip not available for the positive control"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
