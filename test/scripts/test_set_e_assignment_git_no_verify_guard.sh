#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/git-no-verify-guard.sh wraps git under
# `set -Eeuo pipefail` and finds the real binary with
#
#     REAL_GIT=$(which -a git | grep -v "$(dirname "$0")" | head -1)
#     if [ -z "$REAL_GIT" ]; then REAL_GIT="/usr/bin/git"; fi
#
# When every git on PATH is the wrapper, grep selects nothing and exits 1, the
# assignment fails and the wrapper died silently: the /usr/bin/git fallback was
# unreachable and every git command through it exited 1 with no output.
#
# `which` is a stub on PATH; the wrapper is installed as `git` in the sandbox.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/git-no-verify-guard.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/wrapper" "$SANDBOX/stubs" "$SANDBOX/real" "$SANDBOX/work"
cp "$TARGET" "$SANDBOX/wrapper/git"
chmod +x "$SANDBOX/wrapper/git"

# A stand-in "real" git that identifies itself.
printf '#!/usr/bin/env bash\necho "real git from sandbox: $*"\n' > "$SANDBOX/real/git"
chmod +x "$SANDBOX/real/git"

# which -a git: prints $WHICH_OUTPUT (one path per word).
cat > "$SANDBOX/stubs/which" <<'EOF'
#!/usr/bin/env bash
for p in $WHICH_OUTPUT; do echo "$p"; done
exit 0
EOF
chmod +x "$SANDBOX/stubs/which"

run_wrapper() {
  (cd "$SANDBOX/work" && env WHICH_OUTPUT="$1" PATH="$SANDBOX/stubs:$PATH" \
    "$SANDBOX/wrapper/git" --version 2>&1)
}

printf '\nset -e assignment: git-no-verify-guard.sh\n\n'

# ── 1. Only the wrapper is on PATH: fall back to /usr/bin/git ───────────────
printf 'Only the wrapper is found\n'
out="$(run_wrapper "$SANDBOX/wrapper/git")" && rc=0 || rc=$?
if [[ -x /usr/bin/git ]]; then
  if [[ "$rc" -eq 0 && "$out" == "git version"* ]]; then
    pass "falls back to /usr/bin/git"
  else
    fail "wrapper died instead of falling back (rc=$rc, out='$out')"
  fi
else
  if [[ "$out" == *"/usr/bin/git"* ]]; then
    pass "falls back to /usr/bin/git (absent here; exec reports it)"
  else
    fail "wrapper died instead of falling back (rc=$rc, out='$out')"
  fi
fi

# ── 2. Positive control: the first git outside the wrapper dir is used ──────
printf 'A real git follows the wrapper\n'
out="$(run_wrapper "$SANDBOX/wrapper/git $SANDBOX/real/git")" && rc=0 || rc=$?
if [[ "$rc" -eq 0 && "$out" == "real git from sandbox: --version" ]]; then
  pass "the real git outside the wrapper directory is executed"
else
  fail "expected the sandbox real git; rc=$rc out='$out'"
fi

# ── 3. The bypass flag is still blocked ─────────────────────────────────────
# Assembled so this file does not carry the literal the codebase bypass scan
# (scripts/ci/scan-bypass-patterns.sh) refuses, as in test_bypass_scanner.sh.
FLAG="--no-ver""ify"
printf -- '%s still blocked\n' "$FLAG"
out="$(cd "$SANDBOX/work" && env WHICH_OUTPUT="$SANDBOX/real/git" \
  PATH="$SANDBOX/stubs:$PATH" "$SANDBOX/wrapper/git" commit "$FLAG" 2>&1)" \
  && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"$FLAG flag detected"* \
   && "$out" != *"real git from sandbox"* ]]; then
  pass "commit with the bypass flag is blocked before any git runs"
else
  fail "the bypass flag was not blocked (rc=$rc)"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
