#!/usr/bin/env bash
# Regression (GitLab #2109): perimeter_standalone/scripts/start_server.sh runs
# under `set -euo pipefail`, and three kinds of assignment aborted it before
# the branch written to handle the failure:
#   - COMPILE_OUTPUT=$(mix clean && mix compile ...) on a failed compile, so the
#     "Compilation failed" report never printed;
#   - ENDPOINT_COUNT=$(grep ... | wc -l) when the log had no endpoint line
#     (grep exits 1, pipefail), so the "no endpoint start" warning never printed;
#   - HTTP_RESPONSE=$(curl ...) when the server did not answer, so the branch
#     that reports the failure and stops the server started in STEP 6 never ran
#     and the server was left behind.
#
# Every external command the script drives (mix, curl, lsof, killall, ps,
# sleep) is a stub on PATH; nothing real is compiled, started or killed.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
TARGET="$PROJECT_ROOT/perimeter_standalone/scripts/start_server.sh"

PASS=0
FAIL=0
pass() { printf '  ok   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d)"
cleanup() {
  local pidfile
  for pidfile in "$SANDBOX"/*/server.pid; do
    [[ -f "$pidfile" ]] && kill "$(cat "$pidfile")" 2>/dev/null
  done
  rm -rf "$SANDBOX"
}
trap cleanup EXIT

printf '\nset -e assignment: perimeter start_server.sh\n\n'

make_sandbox() {
  local root="$1"
  mkdir -p "$root/scripts" "$root/bin"
  cp "$TARGET" "$root/scripts/start_server.sh"

  printf '#!/usr/bin/env bash\nexit 1\n' > "$root/bin/killall"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$root/bin/ps"
  printf '#!/usr/bin/env bash\nexec /bin/sleep 0.05\n' > "$root/bin/sleep"
  # curl: nothing is listening; -w still prints 000, exit 7 (couldn't connect).
  printf '#!/usr/bin/env bash\nprintf 000\nexit 7\n' > "$root/bin/curl"
  # lsof: the port is free until the stub server has "bound" it.
  cat > "$root/bin/lsof" <<EOF
#!/usr/bin/env bash
if [[ -f "$root/listening" ]]; then
  echo "beam.smp 4242 user TCP *:4001 (LISTEN)"
  exit 0
fi
exit 1
EOF
  cat > "$root/bin/mix" <<EOF
#!/usr/bin/env bash
case "\$1" in
  compile)
    if [[ "\${COMPILE_FAILS:-0}" == "1" ]]; then
      echo "error: stub compile failure" >&2
      exit 1
    fi
    ;;
  phx.server)
    echo \$\$ > "$root/server.pid"
    touch "$root/listening"
    if [[ "\${ANNOUNCE_ENDPOINT:-0}" == "1" ]]; then
      echo "Running PrismaticPerimeterWeb.Endpoint with Bandit at :4001"
    fi
    exec /bin/sleep 20
    ;;
esac
exit 0
EOF
  chmod +x "$root/bin/"*
}

run_target() {
  local root="$1"
  shift
  (cd "$root" && env "$@" PATH="$root/bin:$PATH" bash "$root/scripts/start_server.sh" 2>&1)
}

server_stopped() {
  local root="$1" pid
  [[ -f "$root/server.pid" ]] || return 1
  pid="$(cat "$root/server.pid")"
  /bin/sleep 0.3
  ! kill -0 "$pid" 2>/dev/null
}

# ── 1. A failed compile reaches the compilation failure report ─────────────
printf 'Failing compilation\n'
C1="$SANDBOX/compile"
make_sandbox "$C1"
out="$(run_target "$C1" COMPILE_FAILS=1)" && rc=0 || rc=$?

if [[ "$out" == *"FAILED: Compilation failed with exit code 1"* ]]; then
  pass "compile failure reaches its report"
else
  fail "compile failure report missing (aborted at the assignment?); tail: $(tail -2 <<<"$out")"
fi
if [[ "$out" == *"stub compile failure"* ]]; then
  pass "captured compiler output is printed"
else
  fail "compiler output is not printed"
fi
if [[ "$rc" -eq 1 ]]; then pass "exit 1"; else fail "expected exit 1, got $rc"; fi

# ── 2. No endpoint line and a dead health endpoint ──────────────────────────
printf 'No endpoint line, health endpoint unreachable\n'
C2="$SANDBOX/no-endpoint"
make_sandbox "$C2"
out="$(run_target "$C2" ANNOUNCE_ENDPOINT=0)" && rc=0 || rc=$?

if [[ "$out" == *"WARNING: No endpoint start message found yet"* ]]; then
  pass "zero endpoint starts reaches the warning"
else
  fail "endpoint warning missing (aborted at ENDPOINT_COUNT?); tail: $(tail -2 <<<"$out")"
fi
if [[ "$out" == *"curl exit code: 7"* \
   && "$out" == *"FAILED: Health endpoint did not return HTTP 200"* ]]; then
  pass "failed curl reaches the health failure branch"
else
  fail "health failure branch not reached"
fi
if server_stopped "$C2"; then
  pass "the server started in STEP 6 is stopped on failure"
else
  fail "the stub server is still running (left behind)"
fi
if [[ "$rc" -eq 1 ]]; then pass "exit 1"; else fail "expected exit 1, got $rc"; fi

# ── 3. One endpoint line, health endpoint unreachable ───────────────────────
printf 'One endpoint line, health endpoint unreachable\n'
C3="$SANDBOX/endpoint"
make_sandbox "$C3"
out="$(run_target "$C3" ANNOUNCE_ENDPOINT=1)" && rc=0 || rc=$?

if [[ "$out" == *"Exactly 1 endpoint start"* ]]; then
  pass "a logged endpoint start is counted"
else
  fail "endpoint start not counted; tail: $(tail -2 <<<"$out")"
fi
if [[ "$out" == *"FAILED: Health endpoint did not return HTTP 200"* ]] \
   && server_stopped "$C3"; then
  pass "failed curl reports and stops the server"
else
  fail "health failure branch not reached or server left running"
fi
if [[ "$rc" -ne 0 ]]; then
  pass "a health failure exits non-zero"
else
  fail "a health failure exited 0"
fi

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
