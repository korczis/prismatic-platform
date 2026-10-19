#!/usr/bin/env bash
# Regression (GitLab #2109): scripts/golf-squad-validation.sh runs under
# `set -Eeuo pipefail`. Its check helpers captured a command's output with
# `output=$(eval "$command")`, bumped counters with `((n++))` and returned 1 on
# failure from a plain statement. Each of those aborted the script before the
# VALIDATION SUMMARY: a failing compile printed "FAIL" with no error text, and
# the very first PASS killed it on the zero-counter increment.
#
# Once the summary is reachable, a PASS must mean something. Several checks
# could never fail: `mix run -e 'Code.ensure_loaded(M)'` exits 0 for a missing
# module, `Repo.__adapter__()` never touches the database, a boolean expression
# exits 0 when false, and one "up" migration satisfied the migrations check.
#
# The script runs in a sandbox whose project root has no real Mix project.
# `mix` is a stub on PATH: `mix run -e EXPR` runs EXPR with the real `elixir`
# after stubs.exs has defined the modules the checks name, so Elixir's own
# semantics decide whether an expression can fail. MISSING_MODULE leaves one
# module undefined, DB_DOWN makes Repo.query!/1 raise, NO_BLACKBOARD skips the
# ETS table, PENDING_MIGRATION lists a migration as down and BROKEN_FLAGS makes
# FeatureFlags.enabled?/1 return false for an enabled flag.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/scripts/golf-squad-validation.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

# `mix run -e` is emulated with the real elixir; without it every check would
# fail for the wrong reason.
if ! command -v elixir >/dev/null 2>&1; then
  echo "FAIL: elixir is required on PATH to emulate mix run -e" >&2
  exit 1
fi

SANDBOX="$(mktemp -d)"
trap 'rm -rf "$SANDBOX"' EXIT

printf '\nset -e assignment: golf-squad-validation.sh\n\n'

make_sandbox() {
  local root="$1"
  mkdir -p "$root/scripts" "$root/bin"
  cp "$TARGET" "$root/scripts/golf-squad-validation.sh"
  # The stub runs the real elixir from the sandbox root; an asdf shim there
  # needs the project's runtime pins to pick a version.
  if [[ -f "$PROJECT_ROOT/.tool-versions" ]]; then
    cp "$PROJECT_ROOT/.tool-versions" "$root/.tool-versions"
  fi
  # mix stub: compile fails with a recognisable message when COMPILE_FAILS=1;
  # ecto.migrations prints "up" so that check can pass; everything else passes.
  cat > "$root/bin/mix" <<'EOF'
#!/usr/bin/env bash
STUB_DIR="$(cd "$(dirname "$0")" && pwd)"
if [[ "${1:-}" == "run" && "${2:-}" == "-e" ]]; then
  exec elixir -r "$STUB_DIR/stubs.exs" -e "$3"
fi
case "$*" in
  *compile*)
    if [[ "${COMPILE_FAILS:-0}" == "1" ]]; then
      echo "error: stub compile failure"
      exit 1
    fi
    ;;
  *ecto.migrations*)
    echo "  up     20260101000000  stub"
    [[ "${PENDING_MIGRATION:-0}" == "1" ]] && echo "  down   20260102000000  pending"
    ;;
esac
exit 0
EOF
  cat > "$root/bin/stubs.exs" <<'EOF'
missing = System.get_env("MISSING_MODULE", "")

for name <- ~w(Prismatic.OSINT.Analytics.MetricsStore
               Prismatic.OSINT.Analytics.TelemetryCollector Prismatic.OSINT.Core
               Prismatic.OSINT.SignalProcessor Prismatic.OSINT.Graph
               Prismatic.OSINT.Fulltext IR.Pipeline PVM.Executor Prismatic.MCP.Client
               Prismatic.MCP.Exec.Server Prismatic.MCP.RateLimiter),
    name != missing do
  Module.create(Module.concat([name]), quote(do: nil), Macro.Env.location(__ENV__))
end

defmodule Prismatic.FeatureFlags do
  # Same return shapes as the real module; BROKEN_FLAGS=1 makes enabled?/1
  # ignore the stored flag.
  def init_table, do: :ok

  def enable(flag, opts) do
    Process.put({:flag, flag}, %{enabled: true, percentage: Keyword.get(opts, :percentage, 100)})
    :ok
  end

  def disable(flag) do
    Process.put({:flag, flag}, %{enabled: false, percentage: 0})
    :ok
  end

  def enabled?(flag) do
    case {System.get_env("BROKEN_FLAGS"), Process.get({:flag, flag})} do
      {"1", _} -> false
      {_, %{enabled: true, percentage: 100}} -> true
      _ -> false
    end
  end

  def status(flag) do
    case Process.get({:flag, flag}) do
      nil -> {:error, :not_found}
      config -> {:ok, config}
    end
  end
end

defmodule Prismatic.Repo do
  def query!(_sql) do
    if System.get_env("DB_DOWN") == "1", do: raise("connection refused"), else: %{rows: [[1]]}
  end
end

if System.get_env("NO_BLACKBOARD") != "1", do: :ets.new(:mcp_blackboard, [:named_table])
EOF
  chmod +x "$root/bin/mix"
}

# check_failed <output> <check name>: the named check printed FAIL.
check_failed() {
  grep -qE "^  $2\.\.\. +FAIL" <<<"$1"
}

run_target() {
  local root="$1"
  shift
  local rc=0 raw
  raw="$(cd "$root" && env "$@" PATH="$root/bin:$PATH" \
    bash "$root/scripts/golf-squad-validation.sh" 2>&1)" || rc=$?
  # Strip colour codes so the counters can be matched exactly.
  sed $'s/\033\\[[0-9;]*m//g' <<<"$raw"
  return "$rc"
}

# ── 1. A failing compile reaches the error branch and the summary ───────────
printf 'Failing compile command\n'
FAILING="$SANDBOX/failing"
make_sandbox "$FAILING"
out="$(run_target "$FAILING" COMPILE_FAILS=1)" && rc=0 || rc=$?

if [[ "$out" == *"VALIDATION SUMMARY"* ]]; then
  pass "summary is reached after failures"
else
  fail "summary never printed (script aborted mid-way); output tail: $(tail -3 <<<"$out")"
fi
if [[ "$out" == *"Error (exit 1): error: stub compile failure"* ]]; then
  pass "check_with_output prints the failing command's exit code and output"
else
  fail "error output of the failing compile is missing"
fi
if [[ "$rc" -eq 1 && "$out" == *"VALIDATION FAILED"* ]]; then
  pass "failures turn into exit 1 with VALIDATION FAILED"
else
  fail "expected exit 1 with VALIDATION FAILED; got rc=$rc"
fi
if grep -qE '^Tests Failed: [1-9]' <<<"$out"; then
  pass "failed checks are counted"
else
  fail "Tests Failed counter is zero or missing"
fi

# ── 2. Positive control: every check passing exits 0 ────────────────────────
printf 'All checks passing\n'
PASSING="$SANDBOX/passing"
make_sandbox "$PASSING"
mkdir -p "$PASSING/apps/prismatic_web/lib/prismatic_web/live"
echo 'live "/osint-analytics", OsintAnalyticsLive' \
  > "$PASSING/apps/prismatic_web/lib/prismatic_web/router.ex"
: > "$PASSING/apps/prismatic_web/lib/prismatic_web/live/osint_analytics_live.ex"
out="$(run_target "$PASSING" COMPILE_FAILS=0)" && rc=0 || rc=$?

if [[ "$rc" -eq 0 && "$out" == *"ALL VALIDATION CHECKS PASSED"* ]]; then
  pass "all checks passing exits 0"
else
  fail "expected exit 0 with ALL VALIDATION CHECKS PASSED; got rc=$rc; tail: $(tail -3 <<<"$out")"
fi
if grep -qE '^Tests Failed: 0$' <<<"$out"; then
  pass "no failures counted when everything passes"
else
  fail "Tests Failed should be 0"
fi

# ── 3. Each check can fail ──────────────────────────────────────────────────
printf 'Checks that used to pass unconditionally\n'
probe() {
  local label="$1" check_name="$2"
  shift 2
  local out rc
  out="$(run_target "$PASSING" "$@")" && rc=0 || rc=$?
  if [[ "$rc" -eq 1 ]] && check_failed "$out" "$check_name"; then
    pass "$label"
  else
    fail "$label: rc=$rc; line: $(grep -F "$check_name..." <<<"$out")"
  fi
}
probe "a missing module fails its check" "IR.Pipeline module" MISSING_MODULE=IR.Pipeline
probe "an unreachable database fails" "Database reachable" DB_DOWN=1
probe "a pending migration fails" "Migrations up to date" PENDING_MIGRATION=1
probe "a missing blackboard table fails" "MCP Blackboard tables exist" NO_BLACKBOARD=1
probe "a flag that does not read as enabled fails" "Check flag functionality" BROKEN_FLAGS=1

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
