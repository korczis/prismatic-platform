#!/bin/sh
# Regression tests for the Majordomus hook wiring (docs/adrs/ADR-0114).
#
# Every section runs the real code, with a stub majordomus or with none at all; nothing here
# infers behaviour from where a line sits in a file.
#
# 1. .githooks/pre-commit.d/80-majordomus-doctor is ADVISORY: it exits 0 when majordomus is
#    not installed and when `majordomus doctor` fails, and it reports the finding.
# 2. The finish-contract block of .githooks/pre-push, extracted between its markers and
#    executed: skipped without majordomus, and the exit code of `finish --check` reaches the
#    hook in both directions.
# 3. The four Claude Code capture shims under .claude/hooks/ fail open without majordomus
#    and, when it exists, hand the payload to `majordomus --repo <root> capture ...` for
#    their own event.
# 4. The Claude Code project settings wire each shim to its event, and nothing to the retired
#    prompt adapter.
#
# Wired into `check.ci` (root mix.exs).
set -u

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_PREFIX

repo_root=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "test-majordomus-hooks: not inside a Git worktree" >&2
  exit 2
}
cd "$repo_root" || exit 2

subhook=.githooks/pre-commit.d/80-majordomus-doctor
prepush=.githooks/pre-push
# MJ_HOOKS_SETTINGS measures another settings file, so the wiring check can be shown to fail on a
# mutated copy without touching the real one.
settings=${MJ_HOOKS_SETTINGS:-.claude/settings.json}
fail=0

check() {
  if [ "$1" = ok ]; then
    echo "  ok   $2"
  else
    echo "  FAIL $2" >&2
    fail=1
  fi
}

expect_status() { # want got label
  if [ "$2" -eq "$1" ]; then check ok "$3"; else check fail "$3 (exit $2, expected $1)"; fi
}

tmp=$(mktemp -d) || exit 2
trap 'rm -rf "$tmp"' EXIT INT TERM
SH=$(command -v sh)

# A PATH holding only the basic tools the hooks and shims need, and no majordomus.
mkdir -p "$tmp/bare" "$tmp/stub"
for tool in sh grep sed printf dirname cat; do
  src=$(command -v "$tool" 2>/dev/null) || continue
  case "$src" in /*) ln -s "$src" "$tmp/bare/$tool" ;; esac
done

# A majordomus that records its arguments and its standard input, prints a finding, and
# exits with the code it was made with.
make_stub() {
  rm -f "$tmp/stub/args" "$tmp/stub/stdin"
  cat >"$tmp/stub/majordomus" <<STUB
#!/bin/sh
printf '%s\n' "\$*" > "$tmp/stub/args"
cat > "$tmp/stub/stdin"
echo "FAIL stub     injected failure"
exit $1
STUB
  chmod +x "$tmp/stub/majordomus"
}

# Positive control: the bare PATH really has no majordomus, so "not installed" below is the
# branch under test and not an accident of this machine.
if PATH="$tmp/bare" command -v majordomus >/dev/null 2>&1; then
  check fail "control: bare PATH must not resolve majordomus"
else
  check ok "control: bare PATH does not resolve majordomus"
fi

# ---------------------------------------------------------------- 1. advisory doctor
out=$(PATH="$tmp/bare" "$SH" "$subhook" </dev/null 2>&1)
expect_status 0 $? "subhook exits 0 without majordomus"
case "$out" in
  *"not installed"*) check ok "subhook says majordomus is not installed" ;;
  *) check fail "subhook says majordomus is not installed (got: $out)" ;;
esac

make_stub 10
out=$(PATH="$tmp/stub:$tmp/bare" "$SH" "$subhook" </dev/null 2>&1)
expect_status 0 $? "subhook exits 0 when doctor fails (advisory)"
case "$out" in
  *"injected failure"*"ADVISORY"*) check ok "subhook reports the doctor finding" ;;
  *) check fail "subhook reports the doctor finding (got: $out)" ;;
esac

# ---------------------------------------------------------------- 2. pre-push finish block
starts=$(grep -c '^[[:space:]]*# >>> majordomus-finish$' "$prepush" || true)
ends=$(grep -c '^[[:space:]]*# <<< majordomus-finish$' "$prepush" || true)
if [ "$starts" = 1 ] && [ "$ends" = 1 ]; then
  check ok "pre-push marks the finish block exactly once"
else
  check fail "pre-push marks the finish block exactly once (start=$starts end=$ends)"
fi
block=$(awk '/^[[:space:]]*# >>> majordomus-finish$/ { f = 1; next }
             /^[[:space:]]*# <<< majordomus-finish$/ { f = 0 }
             f' "$prepush")
case "$block" in
  *"majordomus finish --check"*) check ok "the marked block invokes majordomus finish --check" ;;
  *) check fail "the marked block invokes majordomus finish --check" ;;
esac
# The block runs inside the hook, where trinity_log exists; everything after it in the hook is
# stood in for by a plain success, so a refusal the block swallows reads as a pass.
{
  echo 'trinity_log() { echo "LOG: $*"; }'
  printf '%s\n' "$block"
  echo 'exit 0'
} >"$tmp/finish-block.sh"

out=$(PATH="$tmp/bare" "$SH" "$tmp/finish-block.sh" </dev/null 2>&1)
expect_status 0 $? "pre-push finish block passes without majordomus"
case "$out" in
  *"not installed"*) check ok "pre-push finish block says the contract was not checked" ;;
  *) check fail "pre-push finish block says the contract was not checked (got: $out)" ;;
esac

make_stub 10
PATH="$tmp/stub:$tmp/bare" "$SH" "$tmp/finish-block.sh" </dev/null >/dev/null 2>&1
expect_status 10 $? "pre-push finish block propagates a refusal of finish --check"
if [ "$(cat "$tmp/stub/args" 2>/dev/null)" = "finish --check" ]; then
  check ok "pre-push finish block calls exactly: majordomus finish --check"
else
  check fail "pre-push finish block calls exactly: majordomus finish --check (got: $(cat "$tmp/stub/args" 2>/dev/null))"
fi

make_stub 0
PATH="$tmp/stub:$tmp/bare" "$SH" "$tmp/finish-block.sh" </dev/null >/dev/null 2>&1
expect_status 0 $? "pre-push finish block passes when finish --check accepts"

# ---------------------------------------------------------------- 3. capture shims
# Each shim prefers a repository-local executable; one would silently take the stub's place.
for local_bin in bin/majordomus .majordomus/bin/majordomus; do
  if [ -x "$local_bin" ]; then
    check fail "no repository-local $local_bin shadows the installed majordomus"
  fi
done

for spec in \
  "majordomus-capture:capture prompt --provider claude-code" \
  "majordomus-session-start:capture session --provider claude-code --event start" \
  "majordomus-session-end:capture session --provider claude-code --event end" \
  "majordomus-session-compact:capture session --provider claude-code --event compact"; do
  shim=${spec%%:*}
  want=${spec#*:}
  path=.claude/hooks/$shim
  if [ ! -x "$path" ]; then
    check fail "$path exists and is executable"
    continue
  fi

  printf '{"prompt":"probe"}' | PATH="$tmp/bare" "$SH" "$path" >/dev/null 2>&1
  expect_status 0 $? "$shim fails open without majordomus"

  make_stub 0
  printf '{"prompt":"probe"}' | PATH="$tmp/stub:$tmp/bare" "$SH" "$path" >/dev/null 2>&1
  expect_status 0 $? "$shim runs majordomus when it exists"
  args=$(cat "$tmp/stub/args" 2>/dev/null)
  case "$args" in
    "--repo "*"/$(basename "$repo_root") $want") check ok "$shim passes: --repo <root> $want" ;;
    *) check fail "$shim passes: --repo <root> $want (got: $args)" ;;
  esac
  if [ "$shim" = majordomus-capture ]; then
    if [ "$(cat "$tmp/stub/stdin" 2>/dev/null)" = '{"prompt":"probe"}' ]; then
      check ok "$shim forwards the hook payload unchanged"
    else
      check fail "$shim forwards the hook payload unchanged (got: $(cat "$tmp/stub/stdin" 2>/dev/null))"
    fi
  fi
done

# ---------------------------------------------------------------- 4. settings wiring
for pair in \
  "UserPromptSubmit:majordomus-capture" \
  "SessionStart:majordomus-session-start" \
  "SessionEnd:majordomus-session-end" \
  "PreCompact:majordomus-session-compact"; do
  event=${pair%%:*}
  shim=${pair#*:}
  # The event's entry, from its key to the next event key or the end of the hooks object,
  # must name its own shim.
  if awk -v e="\"$event\":" -v s="/.claude/hooks/$shim\"" '
       /^    "[A-Za-z]+":/ { inside = index($0, e) > 0 }
       inside && index($0, s) { found = 1 }
       END { exit !found }' "$settings"; then
    check ok "$event runs .claude/hooks/$shim"
  else
    check fail "$event runs .claude/hooks/$shim"
  fi
done
if grep -q 'log-user-prompt' "$settings"; then
  check fail "no hook runs the retired prompt adapter"
else
  check ok "no hook runs the retired prompt adapter"
fi

[ "$fail" -eq 0 ] || exit 1
echo "test-majordomus-hooks: ok"
