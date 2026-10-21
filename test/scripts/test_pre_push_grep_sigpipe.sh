#!/usr/bin/env bash
# Regression (#2130): the pre-push hook must read a gate's output by its CONTENT,
# whatever its size. Under `set -euo pipefail`, `echo "$OUT" | grep -q RE` is
# not a content test: when grep matches early and exits, `echo` is still
# writing, dies of SIGPIPE, the pipeline returns 141, and the `if` reads the
# MATCH as a MISS.
#
# What that did, arm by arm (each row below stages exactly that shape):
#   perf     `"pass": false` missed -> fell through to the infrastructure waiver
#            (fail-open); an infrastructure error missed -> blocked as a
#            "violation" (observed 2026-10-19 on a real push: two
#            "echo: write error: Broken pipe" lines, then BLOCKED).
#   quality  `: N violations` missed -> waived on an infrastructure token later
#            in the output; an infrastructure error missed -> blocked.
#   compile  `grep -v ... | grep -q "warning:"` -> the `grep -v` died, `!` turned
#            141 into "no other warning", and a real warning was waived as the
#            umbrella "redefining module" false positive.
#   crash    `grep ... | grep -v ... >/dev/null` -> GNU grep stops at the first
#            match when its output is /dev/null, exactly like -q.
#
# Every behaviour row is paired with a MUTATION: the live hook with the pipe
# form put back, which must reproduce the misread. Row G is a static guard over
# the whole hook, with its own positive control.
#
# Reproducibility: the global hook `~/.claude/hooks/block-git-commit.sh` blocks a
# Bash command whose text has `git` directly followed by `commit` or `push`, so
# pushes run only from a script written into the sandbox.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK_SRC="$PROJECT_ROOT/.githooks/pre-push"
AUDIT_LIB_SRC="$PROJECT_ROOT/.githooks/lib/audit.sh"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() {
    [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"
    return 0
}
trap cleanup EXIT

# A leaked GIT_DIR overrides repository discovery and survives `cd`, which would
# point every git call in this sandbox at the real repository.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_COMMON_DIR
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_PERFORMANCE_CHECK

printf '\n🪈 pre-push gate output · large output, early match (SIGPIPE under pipefail)\n\n'

SANDBOX="$(mktemp -d)"
mkdir -p "$SANDBOX/tmp"

export HOME="$SANDBOX"
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig"
export GIT_CONFIG_SYSTEM="$SANDBOX/gitconfig-system"
export TMPDIR="$SANDBOX/tmp"
export ZOLA_DEPLOY_LOCK="$SANDBOX/no-such-zola.lock"
: > "$GIT_CONFIG_GLOBAL"
: > "$GIT_CONFIG_SYSTEM"

GIT_BIN_DIR="$(dirname "$(command -v git)")"
CLEAN_PATH="$GIT_BIN_DIR:/usr/bin:/bin:/usr/sbin:/sbin"
FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN"

# Scripted `mix`: only the hook's classification of the output is under test.
cat > "$FAKEBIN/mix" <<'EOM'
#!/usr/bin/env bash
task="${1:-}"
scripted() {
    local name="$1"
    if [[ -f "$MIXSCRIPT_DIR/$name.out" ]]; then cat "$MIXSCRIPT_DIR/$name.out"; fi
    if [[ -f "$MIXSCRIPT_DIR/$name.rc" ]]; then exit "$(cat "$MIXSCRIPT_DIR/$name.rc")"; fi
    exit 0
}
case "$task" in
    compile.strict)     scripted compile ;;
    performance.check)  scripted perf ;;
    quality.gates_fast) scripted qg ;;
    *) echo "fake mix $*"; exit 0 ;;
esac
EOM
chmod +x "$FAKEBIN/mix"

# GNU `timeout` is absent on stock macOS. It must forward the child's exit code.
cat > "$FAKEBIN/timeout" <<'EOT'
#!/usr/bin/env bash
while [[ "${1:-}" == --* ]]; do shift; done
shift
exec "$@"
EOT
chmod +x "$FAKEBIN/timeout"

MIX_PATH="$FAKEBIN:$CLEAN_PATH"

# GNU grep (2.27+) treats an output of /dev/null like -q and stops at the first
# match. The BSD grep on macOS does not, so the crash-line row would be green on
# both forms here. This shim gives the row GNU's documented behaviour.
GNUISH="$SANDBOX/gnuish"
mkdir -p "$GNUISH"
REAL_GREP="$(PATH="$CLEAN_PATH" command -v grep)"
cat > "$GNUISH/grep" <<EOG
#!/bin/bash
if [[ /dev/stdout -ef /dev/null ]]; then exec "$REAL_GREP" -q "\$@"; fi
exec "$REAL_GREP" "\$@"
EOG
chmod +x "$GNUISH/grep"
GNU_MIX_PATH="$GNUISH:$MIX_PATH"

cat > "$SANDBOX/make_repo.sh" <<'EOS'
#!/usr/bin/env bash
repo="$1"; remote="$2"
mkdir -p "$repo"
git init -q -b main "$repo" >/dev/null 2>&1
git init -q --bare "$remote" >/dev/null 2>&1
cd "$repo" || exit 99
git config user.email "test@example.com"
git config user.name "Test"
git remote add origin "$remote"
printf 'seed\n' > seed.txt
git add -A >/dev/null 2>&1
git commit -q -m "seed" >/dev/null 2>&1
EOS
chmod +x "$SANDBOX/make_repo.sh"

cat > "$SANDBOX/attempt_push.sh" <<'EOS'
#!/usr/bin/env bash
repo="$1"
cd "$repo" || exit 99
git push origin main > "$repo/.push-output" 2>&1
rc=$?
cat "$repo/.push-output"
if [[ $rc -eq 0 ]]; then echo "VERDICT:PUSHED"; else echo "VERDICT:REFUSED"; fi
EOS
chmod +x "$SANDBOX/attempt_push.sh"

build_repo() {
    local repo="$1" hook="$2"
    [[ -n "$repo" && "$repo" == "$SANDBOX"/* ]] || { echo "build_repo: bad path '$repo'"; exit 99; }
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib" "$repo/mixscript"
    cp "$hook" "$repo/hooks/pre-push"
    chmod +x "$repo/hooks/pre-push"
    git -C "$repo" config core.hooksPath "$repo/hooks"
    # The merge-result gate fails closed without this tracked script.
    mkdir -p "$repo/scripts/ci"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/ci/quality-merge-result.sh"
    chmod +x "$repo/scripts/ci/quality-merge-result.sh"
    cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"
    local sibling
    for sibling in pre-push-aiad-gate-marker pre-push-ai-review; do
        cat > "$repo/.githooks/$sibling" <<'EOSTUB'
#!/usr/bin/env bash
cat >/dev/null
exit 0
EOSTUB
        chmod +x "$repo/.githooks/$sibling"
    done
    # Every arm green unless the row stages otherwise, so a verdict is
    # attributable to the one arm the row is about.
    stage "$repo" "Compiling 12 files (.ex)" compile 0
    stage "$repo" "All routes within budget." perf 0
    stage "$repo" "✅ ALL CRITICAL CHECKS PASSED" qg 0
}

stage() { printf '%s\n' "$2" > "$1/mixscript/$3.out"; printf '%s' "$4" > "$1/mixscript/$3.rc"; }
audit_has() { [[ -f "$1/.aiad/audit/$2" ]] && grep -q "$3" "$1/.aiad/audit/$2"; }
snip() { grep -E 'BLOCKED|infrastructure|allowing push|Broken pipe|VERDICT' <<< "$1" \
    | tr '\n' '|' | cut -c1-400; }

# run_push <name> <hook> <path> — builds a repo and leaves its output in $OUT.
# Staging happens between build and push, so this takes a staging callback.
OUT=""
run_push() {
    local name="$1" hook="$2" path="$3" stager="$4"
    local repo="$SANDBOX/$name"
    build_repo "$repo" "$hook"
    "$stager" "$repo"
    OUT="$(PATH="$path" MIXSCRIPT_DIR="$repo/mixscript" "$SANDBOX/attempt_push.sh" "$repo" 2>&1)"
    LAST_REPO="$repo"
}

# Large output: well past any pipe buffer (64 KiB on macOS and Linux), so a
# writer still has data in flight when an early-exiting reader closes the pipe.
# The filler matches none of the hook's patterns.
FILLER="$(awk 'BEGIN { for (i = 1; i <= 20000; i++) printf "  route /hub/sample/%d measured in 12ms\n", i }')"
INFRA_LINE='** (Mix) Could not start application prismatic: exited in: PrismaticRepo.start_link/1 econnrefused'

# ---------------------------------------------------------------------------
# Fixtures: the live hook, and the live hook with the pipe forms put back.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/fixed-pre-push"
cp "$HOOK_SRC" "$FIXED"

BROKEN="$SANDBOX/broken-sigpipe-pre-push"
python3 - "$HOOK_SRC" "$BROKEN" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
swaps = [
    ('if grep -qE \'"pass":[[:space:]]*false\' <<< "$PERF_OUTPUT"; then',
     'if echo "$PERF_OUTPUT" | grep -qE \'"pass":[[:space:]]*false\'; then'),
    ('elif grep -qE "$INFRA_ERROR_RE" <<< "$PERF_OUTPUT"; then',
     'elif echo "$PERF_OUTPUT" | grep -qE "$INFRA_ERROR_RE"; then'),
    ('if grep -qE \': [1-9][0-9]* violations?\' <<< "$QG_OUTPUT"; then',
     'if echo "$QG_OUTPUT" | grep -qE \': [1-9][0-9]* violations?\'; then'),
    ('elif grep -qE "$INFRA_ERROR_RE" <<< "$QG_OUTPUT"; then',
     'elif echo "$QG_OUTPUT" | grep -qE "$INFRA_ERROR_RE"; then'),
    ('elif [ -n "$QG_CRASH_LINES" ]; then',
     'elif grep -E \': ERROR \\(\' <<< "$QG_OUTPUT" | grep -vE \': ERROR \\(timeout\\)$\' >/dev/null; then'),
    ('[ "${COMPILE_OTHER_WARNINGS:-0}" -eq 0 ] && \\',
     '! grep -v "redefining module" "$COMPILE_LOG" | grep -q "warning:" && \\'),
]
missing = [old for old, _ in swaps if src.count(old) != 1]
if missing:
    for old in missing:
        sys.stderr.write('surgery needle not found exactly once: %s\n' % old)
    sys.exit(3)
for old, new in swaps:
    src = src.replace(old, new)
open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY
SURGERY_RC=$?
HAVE_MUTATION=0
if [[ $SURGERY_RC -eq 0 ]] && bash -n "$BROKEN" 2>/dev/null; then
    chmod +x "$BROKEN"
    HAVE_MUTATION=1
    pass "mutation fixture puts all six pipe forms back and still parses"
else
    fail "mutation surgery did not apply to the live hook — MUTATION rows are skipped"
fi
if bash -n "$FIXED" 2>/dev/null; then
    pass "the live pre-push hook parses"
else
    fail "the live pre-push hook does not parse"
fi

# row <label> <status> — records a pass or fail; the status is the preceding chain's $?.
row() { if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1 — $(snip "$OUT")"; fi; }
has() { grep -qF -- "$1" <<< "$OUT"; }

# ==========================================================================
printf '\n── P. perf arm ──\n'
# ==========================================================================

# P1: a real violation on the first line, an infrastructure token on the last.
stage_p1() { stage "$1" "{\"pass\": false, \"violations\": 1}
$FILLER
$INFRA_LINE" perf 1; }
run_push p1_fixed "$FIXED" "$MIX_PATH" stage_p1
has 'VERDICT:REFUSED' && has 'BLOCKED: Page load performance violations' \
    && ! has 'Page load performance: infrastructure'
row 'P1 a large output with "pass": false first is read as a violation and blocks' $?
if [[ $HAVE_MUTATION -eq 1 ]]; then
    run_push p1_broken "$BROKEN" "$MIX_PATH" stage_p1
    has 'VERDICT:PUSHED' && has 'Page load performance: infrastructure'
    row 'P1 MUTATION: echo | grep -q misses it and the infra token at the end waives it' $?
fi

# P2: an infrastructure signature on the first line and no verdict.
stage_p2() { stage "$1" "$INFRA_LINE
$FILLER" perf 1; }
run_push p2_fixed "$FIXED" "$MIX_PATH" stage_p2
has 'VERDICT:PUSHED' && has 'Page load performance: infrastructure error' \
    && audit_has "$LAST_REPO" bypass_attempts.jsonl prepush_gate_infra_waived
row 'P2 a large output with an infrastructure signature first is waived and audited' $?
if [[ $HAVE_MUTATION -eq 1 ]]; then
    run_push p2_broken "$BROKEN" "$MIX_PATH" stage_p2
    has 'VERDICT:REFUSED' && ! has 'Page load performance: infrastructure'
    row 'P2 MUTATION: echo | grep -q misses the signature and blocks an infra error' $?
fi

# P3: neither a verdict nor a signature — blocks, naming what it actually saw.
stage_p3() { stage "$1" "$FILLER
** (RuntimeError) route table could not be built" perf 1; }
run_push p3_fixed "$FIXED" "$MIX_PATH" stage_p3
has 'VERDICT:REFUSED' && has 'performance.check failed (exit 1)' \
    && has 'route table could not be built' && ! has 'Fix routes exceeding'
row 'P3 an unclassified perf failure blocks with its exit code and its own last lines' $?

# ==========================================================================
printf '\n── Q. quality arm ──\n'
# ==========================================================================

# Q1: a violation count first, an infrastructure token last.
stage_q1() { stage "$1" "❌ Memory Safety: 3 violations
$FILLER
$INFRA_LINE" qg 1; }
run_push q1_fixed "$FIXED" "$MIX_PATH" stage_q1
has 'VERDICT:REFUSED' && has 'BLOCKED: Quality gates reported violations' \
    && has 'Memory Safety: 3 violations'
row 'Q1 a large output with ": 3 violations" first is read as a violation and blocks' $?
if [[ $HAVE_MUTATION -eq 1 ]]; then
    run_push q1_broken "$BROKEN" "$MIX_PATH" stage_q1
    has 'VERDICT:PUSHED' && has 'Quality gates: infrastructure error'
    row 'Q1 MUTATION: echo | grep -q misses the count and the infra token waives it' $?
fi

# Q2: an infrastructure signature first.
stage_q2() { stage "$1" "$INFRA_LINE
$FILLER" qg 1; }
run_push q2_fixed "$FIXED" "$MIX_PATH" stage_q2
has 'VERDICT:PUSHED' && has 'Quality gates: infrastructure error' \
    && audit_has "$LAST_REPO" bypass_attempts.jsonl prepush_gate_infra_waived
row 'Q2 a large output with an infrastructure signature first is waived and audited' $?
if [[ $HAVE_MUTATION -eq 1 ]]; then
    run_push q2_broken "$BROKEN" "$MIX_PATH" stage_q2
    has 'VERDICT:REFUSED' && ! has 'Quality gates: infrastructure'
    row 'Q2 MUTATION: echo | grep -q misses the signature and blocks an infra error' $?
fi

# Q3: a crashed check first, then many timed-out lines, an infra token last.
# Run with GNU grep's /dev/null behaviour (see GNUISH above).
TIMEOUTS="$(awk 'BEGIN { for (i = 1; i <= 20000; i++) printf "❌ Check %d: ERROR (timeout)\n", i }')"
stage_q3() { stage "$1" "❌ Compilation: ERROR (check crashed: :killed)
$TIMEOUTS
$INFRA_LINE" qg 1; }
run_push q3_fixed "$FIXED" "$GNU_MIX_PATH" stage_q3
has 'VERDICT:REFUSED' && has 'a critical check crashed' \
    && has 'Compilation: ERROR (check crashed: :killed)'
row 'Q3 a crash line first in a large output blocks, also under GNU grep' $?
if [[ $HAVE_MUTATION -eq 1 ]]; then
    run_push q3_broken "$BROKEN" "$GNU_MIX_PATH" stage_q3
    has 'VERDICT:PUSHED' && has 'Quality gates: infrastructure error'
    row 'Q3 MUTATION: grep | grep -v >/dev/null under GNU grep misses the crash and waives it' $?
fi

# Q4: unclassified — blocks with its exit code and its own last lines.
stage_q4() { stage "$1" "$FILLER
quality.gates_fast: unexpected result shape" qg 1; }
run_push q4_fixed "$FIXED" "$MIX_PATH" stage_q4
has 'VERDICT:REFUSED' && has 'Quality gates failed (exit 1)' \
    && has 'unexpected result shape' && ! has 'Fix violations before pushing'
row 'Q4 an unclassified quality failure blocks with its exit code and its own last lines' $?

# ==========================================================================
printf '\n── C. compilation arm ──\n'
# ==========================================================================

# C1: the umbrella notice, then a real warning, then a long log.
stage_c1() { stage "$1" "warning: redefining module Prismatic.Foo (current version loaded from _build)
warning: variable \"unused\" is unused
$FILLER" compile 1; }
run_push c1_fixed "$FIXED" "$MIX_PATH" stage_c1
has 'VERDICT:REFUSED' && has 'Compilation warnings detected' && ! has 'allowing push'
row 'C1 a real warning near the top of a large compile log blocks' $?
if [[ $HAVE_MUTATION -eq 1 ]]; then
    run_push c1_broken "$BROKEN" "$MIX_PATH" stage_c1
    has 'VERDICT:PUSHED' && has 'allowing push'
    row 'C1 MUTATION: grep -v | grep -q dies of SIGPIPE and the warning is waived' $?
fi

# C2: the legitimate waiver survives a large log.
stage_c2() { stage "$1" "warning: redefining module Prismatic.Foo (current version loaded from _build)
$FILLER" compile 1; }
run_push c2_fixed "$FIXED" "$MIX_PATH" stage_c2
has 'VERDICT:PUSHED' && has 'allowing push'
row 'C2 a large log with only the redefining-module notice is still waived' $?

# ==========================================================================
printf '\n── G. no pipe into an early-exiting reader remains in the hook ──\n'
# ==========================================================================

# Joins continuation lines (ending in `\` or `|`), drops comments, and reports
# any pipe into a reader that can stop before EOF: `grep` with -q, --quiet,
# --silent, -m/--max-count or an output of /dev/null, and `head`.
early_exit_greps() {
    awk '
        { line = $0 }
        line ~ /^[[:space:]]*#/ { next }
        { buf = buf " " line }
        line ~ /(\\|\|)[[:space:]]*$/ { next }
        {
            if (buf ~ /\|[[:space:]]*(command[[:space:]]+)?grep[[:space:]]([^|]*[[:space:]])?-[[:alpha:]]*q/ \
                || buf ~ /\|[[:space:]]*(command[[:space:]]+)?grep[[:space:]][^|]*--(quiet|silent|max-count)/ \
                || buf ~ /\|[[:space:]]*(command[[:space:]]+)?grep[[:space:]]([^|]*[[:space:]])?-[[:alpha:]]*m/ \
                || buf ~ /\|[[:space:]]*head([[:space:]]|$)/ \
                || buf ~ /\|[[:space:]]*(command[[:space:]]+)?grep[[:space:]][^|]*>[[:space:]]*\/dev\/null/)
                print NR ": " buf
            buf = ""
        }
    ' "$1"
}

LIVE_HITS="$(early_exit_greps "$HOOK_SRC")"
if [[ -z "$LIVE_HITS" ]]; then
    pass "G1 .githooks/pre-push has no pipe into grep -q/-m/--quiet, grep >/dev/null or head"
else
    fail "G1 .githooks/pre-push still pipes into an early-exiting reader:"
    printf '%s\n' "$LIVE_HITS" | sed 's/^/       /'
fi

# Positive controls: the detector must see every form it claims to catch,
# including one split across lines, or G1 green would mean nothing.
cat > "$SANDBOX/detector-control.sh" <<'EOC'
# echo "$X" | grep -q comment lines are ignored
if echo "$X" | grep -qE 'a'; then :; fi
if printf '%s\n' "$X" | grep -Eq 'b'; then :; fi
if grep -v c f \
    | grep -q d; then :; fi
if grep e <<< "$X" | grep -v f >/dev/null; then :; fi
if echo "$X" | grep --quiet g; then :; fi
first="$(echo "$X" | grep -m1 i)"
first="$(echo "$X" | head -n 1)"
n="$(echo "$X" | grep -c h || true)"
EOC
CONTROL_HITS="$(early_exit_greps "$SANDBOX/detector-control.sh" | wc -l | tr -d ' ')"
if [[ "$CONTROL_HITS" -eq 7 ]]; then
    pass "G2 positive control: the detector flags 7 of 7 planted forms and not the comment or grep -c"
else
    fail "G2 positive control: expected 7 hits, got $CONTROL_HITS"
    early_exit_greps "$SANDBOX/detector-control.sh" | sed 's/^/       /'
fi
if [[ $HAVE_MUTATION -eq 1 ]]; then
    MUT_HITS="$(early_exit_greps "$BROKEN" | wc -l | tr -d ' ')"
    if [[ "$MUT_HITS" -ge 6 ]]; then
        pass "G3 MUTATION: the detector flags all $MUT_HITS reintroduced pipe forms"
    else
        fail "G3 MUTATION: the detector found only $MUT_HITS of 6 reintroduced pipe forms"
    fi
fi

# ==========================================================================
printf '\n── H. pre-push-aiad-gate-marker reads its ledger by content (#2132) ──\n'
# ==========================================================================

# The sentinel had the same class: `has_ledger_marker` ended in
# `tail -n 5000 ledger | while ...; done | grep -q '^match$'`. The loop stops at
# the first match, `tail` dies of SIGPIPE once the rest of the ledger exceeds a
# pipe buffer, and the function returned 141 for a row that is there: "no
# marker", push refused. Latent while the live ledger is under 64 KiB.
MARKER_SRC="$PROJECT_ROOT/.githooks/pre-push-aiad-gate-marker"

MARKER_HITS="$(early_exit_greps "$MARKER_SRC")"
if [[ -z "$MARKER_HITS" ]]; then
    pass "H1 .githooks/pre-push-aiad-gate-marker has no pipe into grep -q/-m/--quiet, grep >/dev/null or head"
else
    fail "H1 .githooks/pre-push-aiad-gate-marker still pipes into an early-exiting reader:"
    printf '%s\n' "$MARKER_HITS" | sed 's/^/       /'
fi

# The live hook with the pipe form put back. Surgery on the CURRENT file,
# asserted to apply, so a reword fails loudly instead of going vacuously green.
MARKER_BROKEN="$SANDBOX/broken-gate-marker"
if python3 - "$MARKER_SRC" "$MARKER_BROKEN" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
fixed_head = (
    '  local recent line ts_str epoch\n'
    '  recent="$(tail -n 5000 "$AUDIT_PASSED" 2>/dev/null)" || return 1\n'
    '  while IFS= read -r line; do\n')
broken_head = '  tail -n 5000 "$AUDIT_PASSED" 2>/dev/null | while IFS= read -r line; do\n'
fixed_match = '      return 0\n    fi\n  done <<< "$recent"\n  return 1\n}\n'
broken_match = "      printf 'match\\n'\n      return 0\n    fi\n  done | grep -q '^match$'\n}\n"
if src.count(fixed_head) != 1 or src.count(fixed_match) != 1:
    sys.exit(1)
src = src.replace(fixed_head, broken_head).replace(fixed_match, broken_match)
open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY
then
    pass "H2 mutation fixture: the pipe form was put back into has_ledger_marker"
    MUT_MARKER_HITS="$(early_exit_greps "$MARKER_BROKEN" | wc -l | tr -d ' ')"
    if [[ "$MUT_MARKER_HITS" -ge 1 ]]; then
        pass "H3 MUTATION: the detector flags the reintroduced pipe in the marker hook"
    else
        fail "H3 MUTATION: the detector missed the reintroduced pipe in the marker hook"
    fi
else
    fail "H2 mutation fixture: has_ledger_marker no longer has the shape this suite rewrites"
    MARKER_BROKEN=""
fi

# Behaviour: the function, extracted from each hook, runs under the hook's own
# shell options against a ledger of 4000 rows whose only time-window match is
# the FIRST row, so about 800 KiB are still unread when the loop stops.
extract_fn() { # <file> <name>
    awk -v head="$2() {" 'index($0, head) == 1 { on = 1 } on { print } on && /^}$/ { exit }' "$1"
}
LEDGER_BIG="$SANDBOX/ledger-big.jsonl"
LEDGER_LATE="$SANDBOX/ledger-late.jsonl"
LEDGER_NONE="$SANDBOX/ledger-none.jsonl"
COMMIT_EPOCH=1767225600   # 2026-01-01T00:00:00Z
legacy_row='{"ts":"2026-01-01T00:00:10Z","type":"gate_passed","parent_at_gate_time":"p","branch":"main"}'
FILLER_ROWS="$(awk 'BEGIN { for (i = 1; i <= 3999; i++)
    printf "{\"ts\":\"2025-06-01T00:00:00Z\",\"type\":\"gate_passed\",\"resulting_commit\":\"%040d\",\"tree_sha\":\"%040d\",\"note\":\"filler row %d for a ledger past the pipe buffer\"}\n", i, i, i }')"
printf '%s\n%s\n' "$legacy_row" "$FILLER_ROWS" > "$LEDGER_BIG"
printf '%s\n%s\n' "$FILLER_ROWS" "$legacy_row" > "$LEDGER_LATE"
printf '%s\n' "$FILLER_ROWS" > "$LEDGER_NONE"

cat > "$SANDBOX/ledger-harness.sh" <<'EOH'
#!/usr/bin/env bash
set -Eeuo pipefail
AUDIT_PASSED="$1"
WINDOW_S=1800
# has_ledger_marker asks git for the commit time and nothing else.
git() { printf '%s\n' "$COMMIT_EPOCH"; }
# shellcheck disable=SC1090
source "$2"
rc=0
has_ledger_marker 0123456789abcdef0123456789abcdef01234567 || rc=$?
if [[ "$rc" -eq 0 ]]; then echo HIT; else echo "MISS rc=$rc"; fi
EOH
ledger_verdict() { # <ledger> <function file>
    COMMIT_EPOCH="$COMMIT_EPOCH" bash "$SANDBOX/ledger-harness.sh" "$1" "$2" 2>&1
}

extract_fn "$MARKER_SRC" has_ledger_marker > "$SANDBOX/fn-fixed.sh"
if grep -q '^has_ledger_marker() {$' "$SANDBOX/fn-fixed.sh" && grep -q '^}$' "$SANDBOX/fn-fixed.sh"; then
    for ledger in "$LEDGER_BIG:H4 an early match in a 4000-row ledger is found:HIT" \
                  "$LEDGER_LATE:H5 a match on the last row is found:HIT" \
                  "$LEDGER_NONE:H6 a ledger without a match reads as no marker (rc 1, not a crash):MISS rc=1"; do
        file="${ledger%%:*}"; rest="${ledger#*:}"; label="${rest%%:*}"; want="${rest#*:}"
        got="$(ledger_verdict "$file" "$SANDBOX/fn-fixed.sh")"
        if [[ "$got" == "$want" ]]; then pass "$label"; else fail "$label: got '$got', want '$want'"; fi
    done
else
    fail "H4 has_ledger_marker could not be extracted from the live hook"
fi
if [[ -n "$MARKER_BROKEN" ]]; then
    extract_fn "$MARKER_BROKEN" has_ledger_marker > "$SANDBOX/fn-broken.sh"
    got="$(ledger_verdict "$LEDGER_BIG" "$SANDBOX/fn-broken.sh")"
    if [[ "$got" == "MISS rc=141" ]]; then
        pass "H7 MUTATION: the pipe form reads the same early match as a miss (rc 141, SIGPIPE)"
    else
        fail "H7 MUTATION: the pipe form was expected to miss with rc 141, got '$got'"
    fi
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
