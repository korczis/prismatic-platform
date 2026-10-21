#!/usr/bin/env bash
# Regression (#2070): every compile gate must call `mix compile.strict`, never a
# root `mix compile --warnings-as-errors`.
#
# At the umbrella root, `mix compile` first runs deps.loadpaths, which compiles
# every umbrella child as a dependency with --no-warnings-as-errors. The
# recursive compile that would honour the flag then finds nothing left to do, so
# the root compile prints a child's warning and exits 0. Every gate that trusted
# that exit status (pre-commit via check.common, pre-push, CI) let warnings in.
#
# The task itself is tested by apps/prismatic/test/mix/tasks/compile.strict_test.exs,
# which reproduces the root exit 0 in a real two-app umbrella. A correct task is
# worth nothing if no gate calls it, so this suite checks the wiring:
#
#   W  each gate calls compile.strict where it used to compile at the root,
#      and the old dead "pre-commit" arms of pre-push and commit-msg are gone
#   B  quality-unified.sh, run against a fake `mix` whose compile.strict fails,
#      stops at that step in each mode instead of running on to a later
#      command whose exit status would decide the block
#   U  quality-unified.sh fails at every other blocking step too (format,
#      Credo, NMND, audits, tests), and goes on past a step declared advisory
#      (#2141)
#   G  no non-comment line of a live gate file runs a root
#      `compile --warnings-as-errors` in any form, with a positive control
#   M  mutations: each W/B/U/G assertion goes red on a copy with the old line back
#
# Runs without mix; nothing here compiles. Wired into `mix check.ci` and
# `just validate-compile-gate-wiring`.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

PASS=0
FAIL=0
pass() { printf '  ✅ %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  ❌ %s\n' "$1"; FAIL=$((FAIL + 1)); }
check() { if [[ "$2" -eq 0 ]]; then pass "$1"; else fail "$1"; fi; }

SANDBOX="$(mktemp -d)"
cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; return 0; }
trap cleanup EXIT

# Files whose commands decide a compile verdict, relative to the repository root.
# .gitlab-ci/scripts/warmup-ultra.sh is deliberately absent: it is a cache
# warmup that falls back to a plain `mix compile` on failure and gates nothing.
LIVE_GATES=(
    mix.exs
    .githooks/pre-commit
    .githooks/pre-push
    .githooks/commit-msg
    .gitlab-ci.yml
    .gitlab-ci/warmup.yml
    .gitlab-ci/merge-trains.yml
    .gitlab-ci/release.yml
    .gitlab-ci/scripts/quality-unified.sh
    .gitlab/ci/benchee.yml
    scripts/ci/local-gitlab-quality.sh
    scripts/ci/test-quality-gates.sh
    scripts/lib/common.sh
    scripts/ci/nmnd-compliance-gate.sh
    justfile
    apps/prismatic_dev/lib/prismatic_dev/validation/profiles.ex
    apps/prismatic_tooling/lib/mix/tasks/archer.validate.ex
)

# Gate-area files that still contain a root compile with --warnings-as-errors
# and are deliberately not rewired, each with the reason. G3 fails on any other
# file under GATE_AREAS that does, so a new script or CI include cannot bring the
# fail-open root compile back without being listed here or in LIVE_GATES.
KNOWN_UNWIRED=(
    # compiles after `cd "$APP_DIR"`, where --warnings-as-errors does apply
    .githooks/pre-commit.d/55-iintel-schema-check
    # alternate hook files: core.hooksPath runs only .githooks/pre-push
    .githooks/pre-commit-archer-supreme-validation
    .githooks/pre-push-hbfs
    .githooks/pre-push-quality-gates
    .githooks/pre-push-security
    .githooks/pre-push-six-sigma
    # a cache warmup that gates nothing (see the LIVE_GATES note above)
    .gitlab-ci/scripts/warmup-ultra.sh
    # not included by .gitlab-ci.yml (ultra-quality.yml replaced it)
    .gitlab-ci/six-sigma.yml
    # the compile line is fixture text written into a heredoc, not a call
    scripts/ci/quality-parity-self-test.sh
    # no caller anywhere in the repository
    scripts/ci/test_hopax_ci.sh
    scripts/ci/verify-lean4-integration.sh
    scripts/lib/steroid.sh
)
GATE_AREAS=(.githooks .gitlab-ci.yml .gitlab-ci .gitlab scripts/ci scripts/lib scripts/wt
    mix.exs justfile)

# root_compile_sites <file> — prints "<line>: <text>" for every line that runs a
# root compile with --warnings-as-errors, in each form the repository uses:
# `mix compile ... --warnings-as-errors` (shell, YAML, justfile), a mix alias
# string `"compile --warnings-as-errors ..."`, and an argument list
# `"compile", ... "--warnings-as-errors"` (System.cmd / Mix.Task.run). Comment
# lines and trailing ` # ...` comments are dropped first; `#{` interpolation and
# `$#` are kept, since neither has a blank before and after the `#`.
root_compile_sites() {
    awk '
        /^[[:space:]]*#/ { next }
        {
            code = $0
            sub(/[[:space:]]#([[:space:]].*)?$/, "", code)
        }
        code ~ /(^|[^[:alnum:]_.-])mix[[:space:]]+compile[[:space:]].*--warnings-as-errors/ ||
        code ~ /"compile[[:space:]]+[^"]*--warnings-as-errors/ ||
        code ~ /"compile",.*"--warnings-as-errors"/ { print FNR ": " $0 }
    ' "$1"
}

# block <file> <start-regex> — the lines from the first match of start-regex up
# to and including the first line that closes a mix alias list (`],` or `]`
# indented by six spaces). Regexes passed to awk -v use bracket expressions
# (`[.]`, `[[]`) instead of backslashes, which -v would reinterpret.
block() {
    awk -v start="$2" '
        !on && $0 ~ start { on = 1 }
        on { print }
        on && /^      \],?[[:space:]]*$/ { exit }
    ' "$1"
}

# region <file> <start-regex> <stop-regex> — from start up to, not including, stop.
region() {
    awk -v start="$2" -v stop="$3" '
        on && $0 ~ stop { exit }
        !on && $0 ~ start { on = 1 }
        on { print }
    ' "$1"
}

has_line() { grep -qE -- "$2" <<< "$1"; }

# ---------------------------------------------------------------------------
# Wiring assertions. Each takes the file to judge, so the M rows can run the
# same assertion on a mutated copy.
# ---------------------------------------------------------------------------

mix_check_common_strict() {
    local common
    common="$(block "$1" '^      "check[.]common": [[]')"
    has_line "$common" '^        "compile\.strict",?$'
}

mix_precommit_runs_common() {
    local precommit
    precommit="$(block "$1" '^      "check[.]precommit": [[]')"
    has_line "$precommit" '^        "check\.common",?$'
}

mix_session_end_strict() {
    local session
    session="$(block "$1" '^      "session[.]end[.]verify": [[]')"
    has_line "$session" '^        "compile\.strict",?$'
}

mix_check_ci_runs_wiring() {
    local ci
    ci="$(block "$1" '^      "check[.]ci": [[]')"
    has_line "$ci" 'test/scripts/test_compile_gate_wiring\.sh'
}

# compile_all_envs (check.strict) must run compile.strict per env and raise on
# a failure; it used to discard both System.cmd results and return :ok.
mix_compile_all_envs_checked() {
    local body
    body="$(region "$1" '^  defp compile_all_envs' '^  # Release configuration')"
    has_line "$body" 'System\.cmd\("mix", \["compile\.strict", "--force"\]' &&
        has_line "$body" 'status == 0' &&
        has_line "$body" 'Mix\.raise\("compile\.strict failed' &&
        has_line "$body" 'Enum\.reject\(~w\(dev test prod\), &compile_strict_passes\?/1\)'
}

pre_push_compiles_strict() {
    local arm
    arm="$(region "$1" 'ZERO WARNINGS ENFORCEMENT' 'Compilation check complete')"
    has_line "$arm" '^            mix compile\.strict 2>&1 \| tee "\$COMPILE_LOG"$' &&
        has_line "$arm" '^            COMPILE_EXIT=\$\{PIPESTATUS\[0\]\}$'
}

no_dead_precommit_arm() { ! grep -qE '^    "pre-commit"\)' "$1"; }

precommit_hook_runs_check_precommit() {
    grep -qE '^[[:space:]]*if [^#]*mix check\.precommit' "$1" ||
        grep -qE '^[[:space:]]*mix check\.precommit' "$1"
}

# count_strict <file> — non-comment lines that call `mix compile.strict`.
count_strict() {
    awk '
        /^[[:space:]]*#/ { next }
        /mix[[:space:]]+compile\.strict([^[:alnum:]_.]|$)/ { n++ }
        END { print n + 0 }
    ' "$1"
}

printf '\n🧱 compile gates call mix compile.strict (#2070)\n'

# ==========================================================================
printf '\n── W. wiring ──\n'
# ==========================================================================

mix_check_common_strict "$ROOT/mix.exs"
check 'W1 check.common (pre-commit and check.ci) runs "compile.strict"' $?
mix_precommit_runs_common "$ROOT/mix.exs"
check 'W2 check.precommit starts from check.common' $?
precommit_hook_runs_check_precommit "$ROOT/.githooks/pre-commit"
check 'W3 .githooks/pre-commit runs mix check.precommit' $?
mix_session_end_strict "$ROOT/mix.exs"
check 'W4 session.end.verify runs "compile.strict"' $?
mix_compile_all_envs_checked "$ROOT/mix.exs"
check 'W5 compile_all_envs runs compile.strict per env and raises on a failure' $?
mix_check_ci_runs_wiring "$ROOT/mix.exs"
check 'W6 check.ci runs this suite' $?
pre_push_compiles_strict "$ROOT/.githooks/pre-push"
check 'W7 the pre-push compilation arm runs mix compile.strict and reads its exit status' $?
no_dead_precommit_arm "$ROOT/.githooks/pre-push"
check 'W8 .githooks/pre-push has no unreachable "pre-commit" arm' $?
no_dead_precommit_arm "$ROOT/.githooks/commit-msg"
check 'W9 .githooks/commit-msg has no unreachable "pre-commit" arm' $?

# Each CI file and script calls compile.strict as many times as it used to call
# the root compile.
expect_strict() {
    local file="$1" want="$2" got
    got="$(count_strict "$ROOT/$file")"
    [[ "$got" -eq "$want" ]]
    check "W10 $file calls mix compile.strict $want time(s) (found $got)" $?
}
expect_strict .gitlab-ci.yml 1
expect_strict .gitlab-ci/warmup.yml 1
expect_strict .gitlab-ci/merge-trains.yml 1
expect_strict .gitlab-ci/release.yml 1
expect_strict .gitlab-ci/scripts/quality-unified.sh 3
expect_strict .gitlab/ci/benchee.yml 1
expect_strict scripts/ci/local-gitlab-quality.sh 1
expect_strict scripts/ci/test-quality-gates.sh 3
expect_strict scripts/lib/common.sh 1
expect_strict justfile 3

# The pre-push waiver tells a warning-only failure from a compile error by the
# absence of a `** (` banner, so the task must not end a warning failure with
# Mix.raise.
TASK="$ROOT/apps/prismatic/lib/mix/tasks/compile.strict.ex"
grep -q '^defmodule Mix\.Tasks\.Compile\.Strict do$' "$TASK" &&
    grep -q 'exit({:shutdown, 1})' "$TASK"
check 'W11 the task exists and fails a verdict through exit({:shutdown, 1})' $?

# The validation graph (`mix dev.validate`, reached from `just ci-local-fast`,
# `wt test` and local-gitlab-runner quality:fast) and `mix archer.validate` run
# their compile through System.cmd / a port and judge it by the exit status.
profiles_compile_strict() {
    grep -qE '^        command: \{:mix, \["compile\.strict"\]\},$' "$1" &&
        grep -qE '^        command: \{:mix, \["compile\.strict", "--force"\]\},$' "$1"
}
archer_compile_strict() {
    grep -qE '^      cmd\.\("mix", \["compile\.strict", "--force"\],$' "$1"
}
profiles_compile_strict "$ROOT/apps/prismatic_dev/lib/prismatic_dev/validation/profiles.ex"
check 'W12 dev.validate compile_affected/compile_forced run compile.strict' $?
archer_compile_strict "$ROOT/apps/prismatic_tooling/lib/mix/tasks/archer.validate.ex"
check 'W13 archer.validate compiles through compile.strict --force' $?

# ==========================================================================
printf '\n── B. quality-unified.sh stops at a failing compile.strict ──\n'
# ==========================================================================

# Inside `{ ...; } || { ...; }` bash ignores `set -e`, so only the block's last
# command decides it. Each compile.strict call must therefore exit by itself.
mkdir -p "$SANDBOX/bin"
cat > "$SANDBOX/bin/mix" <<'EOM'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MIX_CALL_LOG"
[[ "${1:-}" == "compile.strict" ]] && exit 1
exit 0
EOM
chmod +x "$SANDBOX/bin/mix"

# unified_stops <script> <mode> — 0 when the script exits non-zero and calls
# nothing after the failing compile.strict.
unified_stops() {
    local script="$1" mode="$2" work rc log
    work="$(mktemp -d "$SANDBOX/qu.XXXXXX")"
    log="$work/mix-calls.log"
    : > "$log"
    (cd "$work" && PATH="$SANDBOX/bin:$PATH" MIX_CALL_LOG="$log" \
        bash "$script" "$mode" detect false) > "$work/out.log" 2>&1
    rc=$?
    [[ "$rc" -ne 0 ]] && [[ "$(tail -n 1 "$log")" == "compile.strict" ]]
}

for mode in precommit ci full; do
    unified_stops "$ROOT/.gitlab-ci/scripts/quality-unified.sh" "$mode"
    check "B1 quality-unified.sh $mode exits non-zero at a failing compile.strict" $?
done

# ==========================================================================
printf '\n── U. quality-unified.sh fails at every blocking step (#2141) ──\n'
# ==========================================================================

# Inside the old `{ ...; } || { ...; }` block only the last command (the test
# run) decided the job, so a failing format check or Credo run went green.
# A second fake `mix` fails the call whose arguments start with $MIX_FAIL_ON;
# a fake NMND script in the working directory fails when MIX_FAIL_ON is "nmnd".
cat > "$SANDBOX/bin/mix-step" <<'EOM'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$MIX_CALL_LOG"
[[ -n "${MIX_FAIL_ON:-}" && "$*" == "$MIX_FAIL_ON"* ]] && exit 1
exit 0
EOM
chmod +x "$SANDBOX/bin/mix-step"
mkdir -p "$SANDBOX/stepbin"
ln -sf "$SANDBOX/bin/mix-step" "$SANDBOX/stepbin/mix"

# unified_step_run <script> <mode> <fail_on> — runs the script in a scratch
# directory; sets U_RC and U_LOG (the mix and NMND calls, in order).
unified_step_run() {
    local script="$1" mode="$2" fail_on="$3" work
    work="$(mktemp -d "$SANDBOX/qs.XXXXXX")"
    U_LOG="$work/calls.log"
    : > "$U_LOG"
    mkdir -p "$work/.gitlab-ci/scripts"
    cat > "$work/.gitlab-ci/scripts/credo-nmnd-enforcement.sh" <<'EON'
#!/usr/bin/env bash
printf 'nmnd %s\n' "$*" >> "$MIX_CALL_LOG"
[[ "${MIX_FAIL_ON:-}" == "nmnd" ]] && exit 1
exit 0
EON
    chmod +x "$work/.gitlab-ci/scripts/credo-nmnd-enforcement.sh"
    (cd "$work" && PATH="$SANDBOX/stepbin:$PATH" MIX_CALL_LOG="$U_LOG" \
        MIX_FAIL_ON="$fail_on" bash "$script" "$mode" detect false) \
        > "$work/out.log" 2>&1
    U_RC=$?
}

# unified_fails_at <script> <mode> <fail_on> — 0 when the script exits non-zero
# and the failing call is the last one it made.
unified_fails_at() {
    unified_step_run "$1" "$2" "$3"
    [[ "$U_RC" -ne 0 ]] && [[ "$(tail -n 1 "$U_LOG")" == "$3"* ]]
}

# unified_goes_on_past <script> <mode> <fail_on> <next> — 0 when a failing
# advisory step is followed by a call starting with <next>.
unified_goes_on_past() {
    unified_step_run "$1" "$2" "$3"
    awk -v failed="$3" -v next_call="$4" '
        index($0, failed) == 1 { seen = 1; next }
        seen && index($0, next_call) == 1 { found = 1 }
        END { exit found ? 0 : 1 }
    ' "$U_LOG"
}

UNIFIED="$ROOT/.gitlab-ci/scripts/quality-unified.sh"
for step in format credo test; do
    unified_fails_at "$UNIFIED" precommit "$step"
    check "U1 quality-unified.sh precommit exits non-zero at a failing '$step'" $?
done
for step in format credo nmnd test; do
    unified_fails_at "$UNIFIED" ci "$step"
    check "U2 quality-unified.sh ci exits non-zero at a failing '$step'" $?
done
for step in format credo nmnd hex.audit deps.audit test; do
    unified_fails_at "$UNIFIED" full "$step"
    check "U3 quality-unified.sh full exits non-zero at a failing '$step'" $?
done
unified_goes_on_past "$UNIFIED" precommit nmnd "test "
check "U4 precommit: the advisory NMND analysis does not stop the job" $?
unified_goes_on_past "$UNIFIED" ci hex.audit "test "
check "U5 ci: the advisory hex.audit does not stop the job (blocking is #2085)" $?
unified_step_run "$UNIFIED" precommit ""
grep -q '^test ' "$U_LOG"
check "U6 positive control: precommit with every step passing reaches the test run" $?

# ==========================================================================
printf '\n── G. no root compile --warnings-as-errors in a live gate ──\n'
# ==========================================================================

hits_total=0
for file in "${LIVE_GATES[@]}"; do
    if [[ ! -f "$ROOT/$file" ]]; then
        fail "G1 live gate file is missing: $file"
        continue
    fi
    hits="$(root_compile_sites "$ROOT/$file")"
    if [[ -n "$hits" ]]; then
        hits_total=$((hits_total + 1))
        fail "G1 $file still runs a root compile --warnings-as-errors:"
        printf '%s\n' "$hits" | sed 's/^/       /'
    fi
done
[[ "$hits_total" -eq 0 ]] &&
    pass "G1 none of ${#LIVE_GATES[@]} live gate files runs a root compile --warnings-as-errors"

# G3: discovery. Every tracked file under GATE_AREAS (outside the archived
# .githooks/legacy/, and not Markdown) that runs a root compile must be a listed
# gate or a listed exception; anything else is a gate this suite does not know.
in_list() {
    local needle="$1"; shift
    local item
    for item in "$@"; do [[ "$item" == "$needle" ]] && return 0; done
    return 1
}
unlisted=0
discovered=()
while IFS= read -r file; do
    [[ "$file" == .githooks/legacy/* || "$file" == *.md ]] && continue
    [[ -f "$ROOT/$file" ]] || continue
    [[ -n "$(root_compile_sites "$ROOT/$file")" ]] || continue
    discovered+=("$file")
    in_list "$file" "${LIVE_GATES[@]}" "${KNOWN_UNWIRED[@]}" && continue
    unlisted=$((unlisted + 1))
    fail "G3 $file runs a root compile --warnings-as-errors and is not a known gate"
done < <(git -C "$ROOT" ls-files -- "${GATE_AREAS[@]}")
[[ "$unlisted" -eq 0 ]] &&
    pass "G3 every gate-area file with a root compile is listed (${#discovered[@]} found)"
# Positive control for G3: each listed exception must be found by the same scan.
# An empty scan (a broken ls-files or detector) cannot then read as "nothing
# unlisted", and an exception whose file was fixed or removed is reported stale.
stale=0
for file in "${KNOWN_UNWIRED[@]}"; do
    if ! in_list "$file" ${discovered[@]+"${discovered[@]}"}; then
        stale=$((stale + 1))
        fail "G4 listed exception $file no longer runs a root compile: drop it from KNOWN_UNWIRED"
    fi
done
[[ "$stale" -eq 0 ]] &&
    pass "G4 the discovery scan finds all ${#KNOWN_UNWIRED[@]} listed exceptions"

cat > "$SANDBOX/detector-control" <<'EOC'
# mix compile --warnings-as-errors   (a comment: not a call)
    - mix compile --warnings-as-errors
    mix compile --force --warnings-as-errors 2>&1 | tee log
run_check "Compile (dev)" "MIX_ENV=dev mix compile --warnings-as-errors --force" false
        "compile --warnings-as-errors --force",
    Mix.Task.run("compile", ["--warnings-as-errors", "--force"])
    System.cmd("mix", ["compile", "--warnings-as-errors"], env: [{"MIX_ENV", "test"}])
    - mix compile.strict
        "compile.strict",
    mix compile --return-errors
    System.cmd("mix", ["compile.strict"], env: [{"MIX_ENV", "test"}])
    - mix compile.strict  # not mix compile --warnings-as-errors
EOC
control_hits="$(root_compile_sites "$SANDBOX/detector-control" | wc -l | tr -d ' ')"
[[ "$control_hits" -eq 6 ]]
check "G2 positive control: 6 of 6 planted root compiles flagged, no others ($control_hits)" $?

# ==========================================================================
printf '\n── M. mutations: the old wiring put back goes red ──\n'
# ==========================================================================

# mutate <src> <dst> <old> <new> — replaces exactly one occurrence, or fails.
mutate() {
    python3 - "$1" "$2" "$3" "$4" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
text = open(src, encoding="utf-8").read()
if text.count(old) != 1:
    sys.stderr.write("mutation needle not found exactly once: %r\n" % old)
    sys.exit(3)
open(dst, "w", encoding="utf-8").write(text.replace(old, new))
PY
}

mutant_is_red() {
    local label="$1" assertion="$2" mutant="$3" expect_detector="$4"
    if "$assertion" "$mutant"; then
        fail "$label: the wiring assertion stayed green"
        return
    fi
    if [[ "$expect_detector" == "1" && -z "$(root_compile_sites "$mutant")" ]]; then
        fail "$label: the G detector did not flag it"
        return
    fi
    pass "$label"
}

M="$SANDBOX/mix.exs.check_common"
if mutate "$ROOT/mix.exs" "$M" '        "compile.strict",
        "promo.fix_links --check",' '        "compile --warnings-as-errors --force",
        "promo.fix_links --check",'; then
    mutant_is_red 'M1 check.common back on the root compile' mix_check_common_strict "$M" 1
else
    fail 'M1 mutation did not apply to mix.exs'
fi

M="$SANDBOX/mix.exs.session_end"
if mutate "$ROOT/mix.exs" "$M" '      "session.end.verify": [
        "compile.strict",' '      "session.end.verify": [
        "compile --warnings-as-errors",'; then
    mutant_is_red 'M2 session.end.verify back on the root compile' mix_session_end_strict "$M" 1
else
    fail 'M2 mutation did not apply to mix.exs'
fi

M="$SANDBOX/mix.exs.all_envs"
if mutate "$ROOT/mix.exs" "$M" '    status == 0
' '    _ = status
    true
'; then
    mutant_is_red 'M3 compile_all_envs ignoring the exit status' \
        mix_compile_all_envs_checked "$M" 0
else
    fail 'M3 mutation did not apply to mix.exs'
fi

M="$SANDBOX/pre-push.root_compile"
if mutate "$ROOT/.githooks/pre-push" "$M" \
    '            mix compile.strict 2>&1 | tee "$COMPILE_LOG"' \
    '            mix compile --warnings-as-errors 2>&1 | tee "$COMPILE_LOG"'; then
    mutant_is_red 'M4 pre-push back on the root compile' pre_push_compiles_strict "$M" 1
else
    fail 'M4 mutation did not apply to .githooks/pre-push'
fi

M="$SANDBOX/commit-msg.dead_arm"
if mutate "$ROOT/.githooks/commit-msg" "$M" '    "post-commit")' '    "pre-commit")
        mix compile --warnings-as-errors --force || exit 1
        ;;
    "post-commit")'; then
    mutant_is_red 'M5 commit-msg with the dead pre-commit arm back' no_dead_precommit_arm "$M" 1
else
    fail 'M5 mutation did not apply to .githooks/commit-msg'
fi

M="$SANDBOX/quality-unified.fail_open"
if mutate "$ROOT/.gitlab-ci/scripts/quality-unified.sh" "$M" \
    '        echo_error "${FAILURE_MESSAGE}"
        exit 1' \
    '        echo_error "${FAILURE_MESSAGE}"
        return 0'; then
    if unified_stops "$M" ci; then
        fail 'M6 quality-unified.sh with steps that do not exit: B1 stayed green'
    else
        pass 'M6 quality-unified.sh with steps that do not exit: B1 goes red'
    fi
    if unified_fails_at "$M" precommit credo; then
        fail 'M8 quality-unified.sh with steps that do not exit: U1 credo stayed green'
    else
        pass 'M8 quality-unified.sh with steps that do not exit: U1 credo goes red'
    fi
else
    fail 'M6 mutation did not apply to quality-unified.sh'
fi

M="$SANDBOX/profiles.root_compile"
if mutate "$ROOT/apps/prismatic_dev/lib/prismatic_dev/validation/profiles.ex" "$M" \
    '        command: {:mix, ["compile.strict"]},' \
    '        command: {:mix, ["compile", "--warnings-as-errors"]},'; then
    mutant_is_red 'M7 dev.validate compile_affected back on the root compile' \
        profiles_compile_strict "$M" 1
else
    fail 'M7 mutation did not apply to profiles.ex'
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
