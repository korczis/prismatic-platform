#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/auto-patch-release.sh (run by
# .gitlab-ci/release.yml) starts with
#
#     CURRENT=$(grep -m1 'version:' mix.exs | grep -oP '...')
#     if [ -z "$CURRENT" ]; then echo "ERROR: Could not read version ..."; exit 1; fi
#
# under `set -euo pipefail`. When mix.exs has no version line (or grep has no
# -P, as BSD grep on macOS), the pipeline fails and the assignment aborted the
# release job with exit 1 and no message: the ERROR branch was unreachable.
#
# Runs in a sandbox directory. `sed` is a stub that fails loudly, so the script
# can never get past the version bump into git or CHANGELOG work.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/auto-patch-release.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/bin" "$SANDBOX/no-version" "$SANDBOX/versioned"

# Any sed call means the script got past the version read: stop it there.
printf '#!/usr/bin/env bash\necho "SED_STUB_REACHED"\nexit 97\n' > "$SANDBOX/bin/sed"
chmod +x "$SANDBOX/bin/sed"

printf 'defmodule Umbrella.MixProject do\n  use Mix.Project\nend\n' \
  > "$SANDBOX/no-version/mix.exs"
printf 'defmodule Umbrella.MixProject do\n  def project, do: [version: "1.2.3"]\nend\n' \
  > "$SANDBOX/versioned/mix.exs"

run_in() {
  (cd "$1" && env PATH="$SANDBOX/bin:$PATH" bash "$TARGET" 2>&1)
}

printf '\nset -e assignment: auto-patch-release.sh\n\n'

# ── 1. mix.exs without a version line ───────────────────────────────────────
printf 'mix.exs without a version\n'
out="$(run_in "$SANDBOX/no-version")" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"ERROR: Could not read version from mix.exs"* ]]; then
  pass "reaches the version-read error and exits 1"
else
  fail "expected the ERROR line and exit 1; rc=$rc out='$out'"
fi
if [[ "$out" != *"SED_STUB_REACHED"* ]]; then
  pass "stops before bumping anything"
else
  fail "continued past an unreadable version"
fi

# ── 2. Positive control (needs a grep with -P, as on the Linux CI runner) ───
printf 'mix.exs with a version\n'
if echo '"1.2.3"' | grep -oP '"\K[0-9.]+' >/dev/null 2>&1; then
  out="$(run_in "$SANDBOX/versioned")" && rc=0 || rc=$?
  if [[ "$out" == *"Releasing: 1.2.3 -> 1.2.4 (v1.2.4)"* && "$rc" -eq 97 ]]; then
    pass "reads the version and proceeds to the bump"
  else
    fail "positive control: rc=$rc out='$out'"
  fi
else
  # BSD grep: the failed read must still be reported, not swallowed.
  out="$(run_in "$SANDBOX/versioned")" && rc=0 || rc=$?
  if [[ "$rc" -eq 1 && "$out" == *"ERROR: Could not read version from mix.exs"* ]]; then
    pass "grep without -P: the failed read is reported (exit 1)"
  else
    fail "grep without -P: expected the ERROR line; rc=$rc out='$out'"
  fi
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
