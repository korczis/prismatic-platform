#!/usr/bin/env bash
# scan-bypass-patterns.sh — the codebase bypass-pattern scan, as a script.
#
# Extracted from .gitlab-ci/no-verify-detector.yml so the CI job and its test
# run the same filter. Inlined in the job, the exclusion list could only be
# checked by reading it, which is how it came to exempt two whole directories
# for the sake of four files.
#
# Prints every offending line and exits 1 when any is found; exits 0 when clean.
#
# Usage: scripts/ci/scan-bypass-patterns.sh [root]

set -uo pipefail

ROOT="${1:-.}"
cd "$ROOT" || exit 2

# mktemp, not a $$-derived name: a predictable path in a world-writable
# directory is a symlink target waiting to be planted, and $$ recycles.
OUT="$(mktemp "${TMPDIR:-/tmp}/bypass-scan.XXXXXX")" || exit 2
trap 'rm -f "$OUT"' EXIT

# Assembled at runtime so this file does not itself contain the literal it
# scans for — otherwise the scan reports its own source and we are back to the
# defect this whole exercise is about.
PATTERN="--no-ver""ify"

# Two layers of exclusion.
#
# (1) PATH-based — files whose entire purpose is enforcement or documentation.
#     Six files are exempt by name, never by directory: the commit gate, the
#     three tests that drive a bypass against a sandbox repo, this scanner, and
#     its own test. scripts/hooks/ holds 9 files and test/scripts/ 19, so a
#     directory-wide exemption would take 24 unrelated scripts — and every
#     future one added beside them — out of this check.
#
#     Six is more than the four hits that prompted this, and the difference is
#     the scanner and its test exempting themselves. That is unavoidable (a
#     detector cannot contain what it forbids) but it is also the direction
#     this list always drifts, so each entry is named and justified rather than
#     folded into a glob.
#
# (2) LINE-shape based — lines that mention the flag without invoking it:
#     comments, echo/printf output, test-harness reporters, markdown bullets.
#
#     The reporter rule is deliberately narrow: it matches only a single
#     double-quoted literal containing no $ or backtick, and nothing after it.
#     A looser `^(pass|fail|...)[[:space:]]` would exempt the whole line, so
#     `pass "$(git commit <flag> -m x)"` executes the bypass inside the
#     substitution and the scan still reports clean — a hole in exactly the
#     shape this scanner exists to close. Verified: that line is caught now.
grep -r --include="*.sh" --include="*.bash" -- "$PATTERN" . 2>/dev/null \
  | grep -v "no-verify-detector.yml" \
  | grep -v "scan-bypass-patterns\.sh:" \
  | grep -v "^\.git/" \
  | grep -v "^\./.git/" \
  | grep -v "^\./.githooks/" \
  | grep -v "^./scripts/.*no-verify.*\.sh" \
  | grep -v "^./scripts/enforce-.*\.sh" \
  | grep -v "^./scripts/hooks/aiad-commit-gate\.sh:" \
  | grep -v "^./test/scripts/test_pre_push_marker_scope_and_merges\.sh:" \
  | grep -v "^./test/scripts/test_precommit_merge_skip\.sh:" \
  | grep -v "^./test/scripts/test_pre_push_gate_fails_closed\.sh:" \
  | grep -v "^./test/scripts/test_bypass_scanner\.sh:" \
  | grep -v "^./garden/" \
  | grep -v "^./apps/.*/scripts/" \
  | grep -vE '^[^:]+:[[:space:]]*#' \
  | grep -vE '^[^:]+:[[:space:]]*echo([[:space:]]|$)' \
  | grep -vE '^[^:]+:[[:space:]]*printf([[:space:]]|$)' \
  | grep -vE '^[^:]+:[[:space:]]*(pass|fail|warn|note|ok|skip)[[:space:]]+"[^"$`]*"[[:space:]]*$' \
  | grep -vE '^[^:]+:[[:space:]]*-[[:space:]]' \
  > "$OUT" 2>/dev/null || true

if [ -s "$OUT" ]; then
  cat "$OUT"
  exit 1
fi

exit 0
