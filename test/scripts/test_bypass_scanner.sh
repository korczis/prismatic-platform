#!/usr/bin/env bash
# test_bypass_scanner.sh — proves the bypass-pattern scanner still bites.
#
# The scanner carries an exemption list, and an exemption list only ever grows.
# Every entry on it is a hole, so the question that matters is not "does the
# scan pass" but "does it still catch a real bypass planted where the
# exemptions live".
#
# Canaries go in a sandbox that mirrors the exempt paths, never in the live
# working tree: a crash or a concurrent run would otherwise leave bypass-shaped
# files behind in the repository, which is a worse outcome than the bug this
# guards against. The scanner takes a root argument for exactly this.
#
# The real tree is checked once, separately, because a gate that cannot run
# clean gets ignored — which is how this one came to hard-fail on main.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
SCANNER="$PROJECT_ROOT/scripts/ci/scan-bypass-patterns.sh"

PASS=0
FAIL=0

pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

# Assembled so this file does not carry the literal it is about.
FLAG="--no-ver""ify"

# scan <relative-path> <line...> — build a fresh sandbox holding exactly one
# script, run the scanner against it, return its exit status.
scan_with() {
  local path="$1"
  shift
  rm -rf "$SANDBOX"
  mkdir -p "$SANDBOX/$(dirname "$path")"
  {
    printf '#!/usr/bin/env bash\n'
    printf '%s\n' "$@"
  } > "$SANDBOX/$path"
  (cd "$SANDBOX" && "$SCANNER" . >/dev/null 2>&1)
}

printf '\n== bypass scanner ==\n'

if [[ ! -x "$SCANNER" ]]; then
  fail "scanner not found or not executable: $SCANNER"
  printf '\n  %d passed, %d failed\n\n' "$PASS" "$FAIL"
  exit 1
fi

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/bypass-scanner-test.XXXXXX")" || {
  fail "could not create sandbox"
  exit 1
}

# 1. The tree as committed must scan clean, or the gate is unrunnable and gets
#    ignored. This is the only check that touches the real repository, and it
#    only reads.
if (cd "$PROJECT_ROOT" && "$SCANNER" . >/dev/null 2>&1); then
  pass "the repository scans clean"
else
  fail "the repository reports violations — the gate is unrunnable"
  (cd "$PROJECT_ROOT" && "$SCANNER" . 2>&1 | sed 's/^/       /' | head -10)
fi

# 2. A bypass beside the exempt gate file. This is the case a directory-wide
#    exclusion would miss, and the reason the files are named individually.
if scan_with "scripts/hooks/zz-canary.sh" "git commit $FLAG -m planted"; then
  fail "a bypass in scripts/hooks/ slipped through — exemption is too broad"
else
  pass "catches a bypass beside the exempt gate file"
fi

# 3. Same, beside the exempt sandbox tests.
if scan_with "test/scripts/zz-canary.sh" "git commit $FLAG -m planted"; then
  fail "a bypass in test/scripts/ slipped through — exemption is too broad"
else
  pass "catches a bypass beside the exempt test files"
fi

# 4. An ordinary script with no exemption anywhere near it.
if scan_with "scripts/zz-canary.sh" "git commit $FLAG -m planted"; then
  fail "a bypass in scripts/ slipped through"
else
  pass "catches a bypass in an ordinary script"
fi

# 5. A mention is not an invocation. Comments and help text name the flag
#    constantly; flagging those is what got the earlier exclusions written too
#    broadly in the first place.
if scan_with "scripts/zz-canary.sh" \
  "# never run git commit $FLAG" \
  "echo \"do not use $FLAG\""; then
  pass "a comment and an echo are not invocations"
else
  fail "flags a mention as a bypass — this is what makes a gate get ignored"
fi

# 6. The reporter-line exclusion must not become a hole. A harness writes
#    `pass "some message"` describing a bypass, which is a mention. The same
#    leading token with a command substitution executes one, and a rule that
#    exempted the whole line would let it through: a bypass hidden inside the
#    exemption meant for descriptions of bypasses.
if scan_with "scripts/zz-canary.sh" "pass \"describes git commit $FLAG only\""; then
  pass "a reporter line with a plain literal is a mention"
else
  fail "flags a test-harness message as a bypass"
fi

if scan_with "scripts/zz-canary.sh" "pass \"\$(git commit $FLAG -m sneaky)\""; then
  fail "a bypass inside a reporter's command substitution slipped through"
else
  pass "catches a bypass hidden in a reporter's command substitution"
fi

# 7. Nothing was written into the repository. The canaries lived in the sandbox,
#    so this is a statement about the test itself, not about the scanner.
if (cd "$PROJECT_ROOT" && "$SCANNER" . >/dev/null 2>&1); then
  pass "the repository is untouched by this test"
else
  fail "canary residue left in the working tree"
fi

printf '\n  %d passed, %d failed\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]] || exit 1
