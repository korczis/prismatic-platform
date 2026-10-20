#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/generate_test_skeleton.sh runs under
# `set -Eeuo pipefail`.
#   - `MODULE_NAME=$(grep -m 1 "defmodule" ... | sed ...)` aborted the script on a
#     file without `defmodule` (grep exits 1), so "Could not extract module
#     name" was unreachable and the script exited 1 with no message.
#   - `PUBLIC_FUNCTIONS=$(grep -E "^\s*def " ... | ...)` aborted it on a module
#     with no `def` line, after creating the test directory but before writing
#     the skeleton.
#   - `MODULE_FILE=$1` aborted under `set -u` without an argument, so the
#     usage text was unreachable.
#
# Runs against fixture files in a sandbox; nothing in the repository is read
# or written.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/generate_test_skeleton.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT
mkdir -p "$SANDBOX/apps/demo/lib/demo"

printf '# not an Elixir module\nx = 1\n' > "$SANDBOX/apps/demo/lib/demo/no_module.ex"
cat > "$SANDBOX/apps/demo/lib/demo/macro_only.ex" <<'EOF'
defmodule Demo.MacroOnly do
  defmacro shout(x), do: x
end
EOF
cat > "$SANDBOX/apps/demo/lib/demo/plain.ex" <<'EOF'
defmodule Demo.Plain do
  def hello(name), do: name
  defp secret, do: :ok
end
EOF

run_target() {
  (cd "$SANDBOX" && bash "$TARGET" "$1" 2>&1)
}

printf '\nset -e assignment: generate_test_skeleton.sh\n\n'

# ── 1. A file without defmodule reaches the error ───────────────────────────
printf 'File without defmodule\n'
out="$(run_target apps/demo/lib/demo/no_module.ex)" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"Error: Could not extract module name"* ]]; then
  pass "reports that no module name could be extracted"
else
  fail "expected the module-name error and exit 1; rc=$rc out='$out'"
fi
if [[ ! -e "$SANDBOX/apps/demo/test/demo/no_module_test.exs" ]]; then
  pass "no skeleton is written for it"
else
  fail "a skeleton was written for a file without a module"
fi

# ── 2. A module with no def line still gets a skeleton ──────────────────────
printf 'Module with no def line\n'
out="$(run_target apps/demo/lib/demo/macro_only.ex)" && rc=0 || rc=$?
skeleton="$SANDBOX/apps/demo/test/demo/macro_only_test.exs"
if [[ "$rc" -eq 0 && -f "$skeleton" ]] \
   && grep -q '^defmodule Demo.MacroOnlyTest do' "$skeleton"; then
  pass "skeleton written for a module without public functions"
else
  fail "no skeleton (aborted at PUBLIC_FUNCTIONS?); rc=$rc out='$out'"
fi

# ── 3. Positive control ─────────────────────────────────────────────────────
printf 'Module with a public function\n'
out="$(run_target apps/demo/lib/demo/plain.ex)" && rc=0 || rc=$?
skeleton="$SANDBOX/apps/demo/test/demo/plain_test.exs"
if [[ "$rc" -eq 0 && -f "$skeleton" ]] && grep -q 'hello/N works correctly' "$skeleton" \
   && ! grep -q 'secret/N' "$skeleton"; then
  pass "public functions listed, private ones not"
else
  fail "positive control failed; rc=$rc out='$out'"
fi

# ── 4. No argument prints the usage ────────────────────────────────────────
printf 'No argument\n'
out="$( (cd "$SANDBOX" && bash "$TARGET" 2>&1) )" && rc=0 || rc=$?
if [[ "$rc" -eq 1 && "$out" == *"Usage:"* && "$out" != *"unbound variable"* ]]; then
  pass "no argument prints the usage and exits 1"
else
  fail "usage unreachable; rc=$rc out='$out'"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
