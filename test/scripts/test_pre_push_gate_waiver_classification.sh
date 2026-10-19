#!/usr/bin/env bash
# Regression: the pre-push perf and quality arms must not waive a real failure,
# and their watchdogs must not leave a process holding the hook's stdout.
#
# 🇨🇿 Proč: obě ramena si sama vystavovala omluvenku a nahlas to říkala:
#
#     Page load performance: timed out (60s soft / SIGKILL after 10s) - continuing
#     Quality gates: infrastructure error (not a code issue) - continuing
#
# Rozhodovalo se přitom podle `grep` nad libovolným výstupem nástroje, kde jednou
# z alternativ byl HOLÝ podřetězec `time out`. Stačilo tedy, aby se ta dvě slova
# objevila kdekoli — v cestě k souboru, v textu nálezu, v moduldocu — a skutečné
# selhání se překlasifikovalo na "infrastructure" a push prošel. Druhá alternativa,
# `ERROR (timeout)`, je dokonce vlastní hlášení brány o tom, že její kontroly
# nedoběhly; to není výpadek stroje, ale rozbitá brána.
#
# Nejhorší případ byl kombinovaný: `mix quality.gates_fast` pouští čtyři kontroly
# paralelně a tiskne řádek za každou. Když jedna vypršela a druhá našla REÁLNÉ
# porušení, starý řetěz podmínek chytil `ERROR (timeout)` dřív, než se kdokoli
# podíval na to porušení, a waivnul celý výstup i s nálezem.
#
# Every assertion below is paired with a MUTATION: the same probe re-run against
# a hook with that one fix reverted, which must reproduce the OLD behaviour.
# Without those rows a green result proves nothing — a waiver is invisible unless
# the waiving form is shown waiving.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Proto se pushe v sandboxu NIKDY nespouštějí z inline
# příkazu — vždy jen ze souboru vytvořeného v sandboxu. Nesahat na to.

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

unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_PERFORMANCE_CHECK

printf '\n🚦 pre-push gate waiver classification · watchdog reparenting\n\n'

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

# Scripted `mix`: the gates themselves are not what this test is about, only how
# the hook CLASSIFIES their output. Each gate's stdout and exit code are dictated
# by files the individual probes write, so a probe can stage precisely the
# combination it means (a real violation, a timeout render, an infra signature).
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
    performance.check)  scripted perf ;;
    quality.gates_fast) scripted qg ;;
    *) echo "fake mix $*"; exit 0 ;;
esac
EOM
chmod +x "$FAKEBIN/mix"

# GNU `timeout` is absent on stock macOS. It must forward the child's exit code
# so the 124/137 rows mean what they say.
cat > "$FAKEBIN/timeout" <<'EOT'
#!/usr/bin/env bash
while [[ "${1:-}" == --* ]]; do shift; done
shift
exec "$@"
EOT
chmod +x "$FAKEBIN/timeout"

MIX_PATH="$FAKEBIN:$CLEAN_PATH"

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

# Output to a FILE, never a `$(...)` capture: section D measures the pipe-blocking
# behaviour deliberately and must be the only place a pipe is used.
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

# Section D only: capture through a PIPE, which is what an orphaned `sleep`
# holding the hook's stdout actually blocks.
cat > "$SANDBOX/push_via_pipe.sh" <<'EOS'
#!/usr/bin/env bash
repo="$1"
cd "$repo" || exit 99
out="$(git push origin main 2>&1)"
printf '%s\n' "$out" > "$repo/.pipe-output"
EOS
chmod +x "$SANDBOX/push_via_pipe.sh"

build_repo() {
    local repo="$1" hook="$2"
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib" "$repo/mixscript"
    cp "$hook" "$repo/hooks/pre-push"
    chmod +x "$repo/hooks/pre-push"
    git -C "$repo" config core.hooksPath "$repo/hooks"

    # The merge-result gate FAILS CLOSED when scripts/ci/quality-merge-result.sh
    # is missing, because that file is tracked in the repository and its absence
    # means a broken checkout. A sandbox repo has no such file, so without this
    # stub every probe below would close on the merge-result arm instead of on
    # the thing it actually measures.
    mkdir -p "$repo/scripts/ci"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/ci/quality-merge-result.sh"
    chmod +x "$repo/scripts/ci/quality-merge-result.sh"
    cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"
    local sibling
    for sibling in pre-push-aiad-gate-marker pre-push-ai-review; do
        cat > "$repo/.githooks/$sibling" <<'EOSTUB'
#!/usr/bin/env bash
here="$(cd "$(dirname "$0")/.." && pwd)"
name="$(basename "$0")"
cat > "$here/.ran-$name"
exit 0
EOSTUB
        chmod +x "$repo/.githooks/$sibling"
    done
}

audit_has() { [[ -f "$1/.aiad/audit/$2" ]] && grep -q "$3" "$1/.aiad/audit/$2"; }
snip() { tr '\n' '|' <<< "$1" | cut -c1-300; }

# ---------------------------------------------------------------------------
# Fixtures: the live hook, and targeted mutations that revert one fix each.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/fixed-pre-push"
cp "$HOOK_SRC" "$FIXED"

# Mutation 0 — the real-violation regex reverted to plural-only. Isolates
# exactly the AI-review P1 this file's section B2 regression-tests: a check
# that reports its finding with grammatically-correct singular phrasing
# ("Memory Safety: 1 violation") must still be recognised, not just the
# plural form every other fixture in this file happens to use.
BROKEN_SINGULAR="$SANDBOX/broken-singular-pre-push"
sed "s/: \[1-9\]\[0-9\]\* violations?'/: [1-9][0-9]* violations'/g" "$HOOK_SRC" > "$BROKEN_SINGULAR"
if grep -q ": \[1-9\]\[0-9\]\* violations'" "$BROKEN_SINGULAR" \
    && ! grep -q "violations?'" "$BROKEN_SINGULAR"; then
    :
else
    printf '❌ singular-regex mutation surgery did not apply — section B2 would prove nothing\n'; exit 1
fi
if ! bash -n "$BROKEN_SINGULAR" 2>/dev/null; then
    printf '❌ singular-regex mutation fixture does not parse — section B2 would prove nothing\n'; exit 1
fi
chmod +x "$BROKEN_SINGULAR"

# Mutation 1 — the pre-fix classification chain for BOTH arms restored verbatim:
# the bare `time out` substring, `ERROR (timeout)` as an infrastructure
# signature, exit 124 counted as a pass, and no real-violation precedence.
BROKEN_CLASSIFY="$SANDBOX/broken-classify-pre-push"
python3 - "$HOOK_SRC" "$BROKEN_CLASSIFY" <<'PY'
import sys, re
src = open(sys.argv[1], encoding='utf-8').read()

# --- perf arm ---
start = src.index('                PERF_REAL_VIOLATIONS=0')
end = src.index('                else\n', start)
old_perf = (
    '                if [ "$PERF_EXIT" -eq 0 ]; then\n'
    '                    trinity_log "Page load performance: all routes within budget"\n'
    '                elif [ "$PERF_EXIT" -eq 124 ] || [ "$PERF_EXIT" -eq 137 ]; then\n'
    '                    trinity_log "Page load performance: timed out (60s soft / SIGKILL after 10s) - continuing"\n'
    '                elif echo "$PERF_OUTPUT" | grep -q "Could not start application\\|Could not set lock\\|shutdown: failed to start\\|connection refused\\|Postgrex.Error\\|tcp connect\\|econnrefused\\|time out"; then\n'
    '                    trinity_log "Page load performance: infrastructure error (not a code issue) - continuing"\n'
)
src = src[:start] + old_perf + src[end:]

# --- quality arm ---
start = src.index('            QG_REAL_VIOLATIONS=0')
end = src.index('            else\n                trinity_log "BLOCKED: Quality gates failed"', start)
old_qg = (
    '            if [ "$QG_EXIT" -eq 0 ] || [ "$QG_EXIT" -eq 124 ]; then\n'
    '                trinity_log "Quality gates: passed (or timed out)"\n'
    '            elif echo "$QG_OUTPUT" | grep -q "Could not start application\\|Postgrex.Error\\|econnrefused\\|time out\\|shutdown: failed\\|ERROR (timeout)"; then\n'
    '                trinity_log "Quality gates: infrastructure error (not a code issue) - continuing"\n'
)
src = src[:start] + old_qg + src[end:]
open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY

# Mutation 1b — the quality arm's no-verdict branch keyed on TEXT again
# (`ERROR (timeout)` on any exit code) instead of on quality.gates_fast's
# exit 3. That form waived a crashed check printed beside a timed-out one.
BROKEN_NOVERDICT_TEXT="$SANDBOX/broken-noverdict-text-pre-push"
python3 - "$HOOK_SRC" "$BROKEN_NOVERDICT_TEXT" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
old = '            elif [ "$QG_EXIT" -eq 3 ]; then\n'
new = '            elif echo "$QG_OUTPUT" | grep -qE \'ERROR \\(timeout\\)\'; then\n'
if src.count(old) != 1:
    sys.exit(1)
open(sys.argv[2], 'w', encoding='utf-8').write(src.replace(old, new))
PY
if [[ $? -ne 0 ]] || ! grep -qF "grep -qE 'ERROR \(timeout\)'; then" "$BROKEN_NOVERDICT_TEXT"; then
    printf '❌ no-verdict text mutation surgery did not apply — section C2 would prove nothing\n'; exit 1
fi
if ! bash -n "$BROKEN_NOVERDICT_TEXT" 2>/dev/null; then
    printf '❌ no-verdict text mutation fixture does not parse — section C2 would prove nothing\n'; exit 1
fi
chmod +x "$BROKEN_NOVERDICT_TEXT"

# Mutation 1c — the crashed-check block removed, so a per-check crash line
# falls through to the infrastructure waiver again (#2048 follow-up).
BROKEN_CRASH_WAIVED="$SANDBOX/broken-crash-waived-pre-push"
python3 - "$HOOK_SRC" "$BROKEN_CRASH_WAIVED" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
start_marker = "            elif grep -E ': ERROR \\(' <<< \"$QG_OUTPUT\""
end_marker = '            elif echo "$QG_OUTPUT" | grep -qE "$INFRA_ERROR_RE"; then'
if src.count(start_marker) != 1 or src.count(end_marker) != 1:
    sys.exit(1)
start = src.index(start_marker)
end = src.index(end_marker, start)
open(sys.argv[2], 'w', encoding='utf-8').write(src[:start] + src[end:])
PY
if [[ $? -ne 0 ]] || grep -qF 'a critical check crashed' "$BROKEN_CRASH_WAIVED" \
   || ! bash -n "$BROKEN_CRASH_WAIVED" 2>/dev/null; then
    printf '❌ crashed-check mutation surgery did not apply — section C4 would prove nothing\n'; exit 1
fi
chmod +x "$BROKEN_CRASH_WAIVED"

# Mutation 2 — the watchdog teardown reverted to `kill` alone (no cancel flag, no
# `pkill -P`, output not silenced), which is what reparents the `sleep`.
BROKEN_WATCHDOG="$SANDBOX/broken-watchdog-pre-push"
python3 - "$HOOK_SRC" "$BROKEN_WATCHDOG" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
# perf watchdog: un-silence and drop the cancel guard
src = src.replace(
    '                ) >/dev/null 2>&1 &\n                WATCHDOG_PID=$!',
    '                ) &\n                WATCHDOG_PID=$!')
src = src.replace(
    '                : > "$PERF_WD_CANCEL"\n'
    '                pkill -P "$WATCHDOG_PID" 2>/dev/null || true\n'
    '                kill "$WATCHDOG_PID" 2>/dev/null || true',
    '                kill "$WATCHDOG_PID" 2>/dev/null || true')
# quality watchdog: same
src = src.replace(
    '            ) >/dev/null 2>&1 &\n            QG_WATCHDOG_PID=$!',
    '            ) &\n            QG_WATCHDOG_PID=$!')
src = src.replace(
    '            : > "$QG_WD_CANCEL"\n'
    '            pkill -P "$QG_WATCHDOG_PID" 2>/dev/null || true\n'
    '            kill "$QG_WATCHDOG_PID" 2>/dev/null || true',
    '            kill "$QG_WATCHDOG_PID" 2>/dev/null || true')
open(sys.argv[2], 'w', encoding='utf-8').write(src)
PY

# Both watchdog fixtures get their sleeps shortened so section D measures a
# 12-second block instead of a 150-second one. The property under test is
# "does an orphan hold the hook's stdout", which is duration-independent.
SHORT_FIXED="$SANDBOX/short-fixed-pre-push"
SHORT_BROKEN="$SANDBOX/short-broken-pre-push"
for pair in "$FIXED:$SHORT_FIXED" "$BROKEN_WATCHDOG:$SHORT_BROKEN"; do
    sed -e 's/^                    sleep 90$/                    sleep 12/' \
        -e 's/^                sleep 150$/                sleep 12/' \
        "${pair%%:*}" > "${pair##*:}"
done

for f in "$BROKEN_CLASSIFY" "$BROKEN_WATCHDOG" "$SHORT_FIXED" "$SHORT_BROKEN"; do
    if bash -n "$f" 2>/dev/null; then
        pass "mutation fixture $(basename "$f") is valid bash"
    else
        fail "mutation fixture $(basename "$f") is not valid bash — its rows are unusable"
    fi
done

# The mutations must actually differ from the live hook, or every MUTATION row
# below would pass for the wrong reason.
if grep -q 'econnrefused\\|time out"' "$BROKEN_CLASSIFY"; then
    pass "the classification mutation carries the bare 'time out' substring being fixed"
else
    fail "the classification mutation does not carry the defect — its rows are meaningless"
fi
if ! grep -q 'pkill -P "\$WATCHDOG_PID"' "$SHORT_BROKEN"; then
    pass "the watchdog mutation has the reparenting fix removed"
else
    fail "the watchdog mutation still carries the fix — its rows are meaningless"
fi
if grep -q 'sleep 12' "$SHORT_FIXED" && grep -q 'sleep 12' "$SHORT_BROKEN"; then
    pass "both watchdog fixtures have their sleeps shortened identically"
else
    fail "sleep shortening did not apply — section D would take 150s or measure nothing"
fi

# Stage a gate's scripted stdout + exit code.
stage() { printf '%s' "$2" > "$1/mixscript/$3.out"; printf '%s' "$4" > "$1/mixscript/$3.rc"; }

# ==========================================================================
printf '\n── A. a real failure whose text contains "time out" must NOT be waived ──\n'
# ==========================================================================

# The exact defect: a genuine quality violation whose message happens to contain
# the words "time out". Nothing here is an infrastructure fault.
POISON_QG='⚡ FAST QUALITY GATES CHECK
❌ Memory Safety: 3 violations
  lib/prismatic/session.ex:42 String.to_atom/1 on user input can time out the atom table
❌ RESULT: FAILED (3 violations)'

RA="$SANDBOX/a_fixed"; build_repo "$RA" "$FIXED"
stage "$RA" "$POISON_QG" qg 1
OUTA="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RA/mixscript" "$SANDBOX/attempt_push.sh" "$RA" 2>&1)"

if grep -q 'VERDICT:REFUSED' <<< "$OUTA"; then
    pass "a real violation whose text contains 'time out' now REFUSES the push"
else
    fail "the poisoned violation still sailed through: $(snip "$OUTA")"
fi
if ! grep -q 'infrastructure error' <<< "$OUTA"; then
    pass "it is no longer classified as an infrastructure error"
else
    fail "still classified as infrastructure: $(snip "$OUTA")"
fi
if grep -q 'Memory Safety: 3 violations' <<< "$OUTA"; then
    pass "the blocking message names the violation instead of hiding it"
else
    fail "the block did not surface the violation: $(snip "$OUTA")"
fi

# MUTATION: the pre-fix chain waives exactly this.
RAM="$SANDBOX/a_broken"; build_repo "$RAM" "$BROKEN_CLASSIFY"
stage "$RAM" "$POISON_QG" qg 1
OUTAM="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RAM/mixscript" "$SANDBOX/attempt_push.sh" "$RAM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTAM" && grep -q 'infrastructure error' <<< "$OUTAM"; then
    pass "MUTATION: the bare 'time out' substring waived this real violation (assertion is not vacuous)"
else
    fail "MUTATION: pre-fix chain did not reproduce the waiver: $(snip "$OUTAM")"
fi

# Same poison against the perf arm.
POISON_PERF='VIOLATION: /reports/time out summary - 980ms (budget: 100ms)'
RP="$SANDBOX/a_perf"; build_repo "$RP" "$FIXED"
stage "$RP" "$POISON_PERF" perf 1
OUTP="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RP/mixscript" "$SANDBOX/attempt_push.sh" "$RP" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTP" && ! grep -q 'Page load performance: infrastructure' <<< "$OUTP"; then
    pass "the perf arm likewise stops waiving a violation containing 'time out'"
else
    fail "the perf arm still waived it: $(snip "$OUTP")"
fi

RPM="$SANDBOX/a_perf_broken"; build_repo "$RPM" "$BROKEN_CLASSIFY"
stage "$RPM" "$POISON_PERF" perf 1
OUTPM="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RPM/mixscript" "$SANDBOX/attempt_push.sh" "$RPM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTPM"; then
    pass "MUTATION: the perf arm used to waive it too"
else
    fail "MUTATION: perf waiver not reproduced: $(snip "$OUTPM")"
fi

# ==========================================================================
printf '\n── A2. a genuine perf "pass":false must not be waived on its own error text ──\n'
# ==========================================================================

# 🇨🇿 `POISON_PERF` výše používá HOLÝ "time out", který INFRA_ERROR_RE (v
# ukotvené podobě) vůbec nematchuje — ten test tedy neprocvičí kód, který má
# nově chránit. Skutečná JSON odpověď `mix performance.check --json`, když
# route spadne, obsahuje formátovaný text výjimky přímo v poli, a ten může
# obsahovat libovolný z INFRA_ERROR_RE tokenů doslova (např. "econnrefused"
# nebo "Postgrex.Error") — sourozenecký commit, co opravuje crash-as-pass
# defekt v tomhle checku, dělá z toho reálný, ne hypotetický tvar výstupu.
POISON_PERF_JSON='{
  "pass": false,
  "violations": 1,
  "crashed": 1,
  "results": [
    {"path": "/hub/dd", "status": "crashed", "error": "** (Mix) econnrefused while dispatching"}
  ]
}'

RA2="$SANDBOX/a2_fixed"; build_repo "$RA2" "$FIXED"
stage "$RA2" "$POISON_PERF_JSON" perf 1
OUTA2="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RA2/mixscript" "$SANDBOX/attempt_push.sh" "$RA2" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTA2" && ! grep -q 'Page load performance: infrastructure' <<< "$OUTA2"; then
    pass "a crashed-route pass:false is not waived just because its own error text matches INFRA_ERROR_RE"
else
    fail "the crashed-route violation was waived as infrastructure: $(snip "$OUTA2")"
fi

# MUTATION: the PERF_REAL_VIOLATIONS guard forced off, precedence gone —
# reproduces exactly the P1 an AI review caught: this exact payload sails
# through as an infrastructure waiver.
BROKEN_PERF_GUARD="$SANDBOX/broken-perf-guard-pre-push"
sed "s/if echo \"\$PERF_OUTPUT\" | grep -qE '\"pass\":\[\[:space:\]\]\*false'; then/if false; then/" \
    "$HOOK_SRC" > "$BROKEN_PERF_GUARD"
if grep -q '^                if false; then$' "$BROKEN_PERF_GUARD"; then
    :
else
    printf '❌ perf-guard mutation surgery did not apply — section A2 would prove nothing\n'; exit 1
fi
if ! bash -n "$BROKEN_PERF_GUARD" 2>/dev/null; then
    printf '❌ perf-guard mutation fixture does not parse — section A2 would prove nothing\n'; exit 1
fi
chmod +x "$BROKEN_PERF_GUARD"

RA2M="$SANDBOX/a2_broken"; build_repo "$RA2M" "$BROKEN_PERF_GUARD"
stage "$RA2M" "$POISON_PERF_JSON" perf 1
OUTA2M="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RA2M/mixscript" "$SANDBOX/attempt_push.sh" "$RA2M" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTA2M" && grep -q 'Page load performance: infrastructure' <<< "$OUTA2M"; then
    pass "MUTATION: without PERF_REAL_VIOLATIONS precedence this exact crash sails through as infra"
else
    fail "MUTATION: perf-guard removal did not reproduce the waiver: $(snip "$OUTA2M")"
fi

# ==========================================================================
printf '\n── B. a real violation beside a timed-out sibling check must block ──\n'
# ==========================================================================

# 🇨🇿 Nejzákeřnější tvar: nález a vypršení ve stejném výstupu.
MIXED_QG='⚡ FAST QUALITY GATES CHECK
❌ Memory Safety: 2 violations
❌ Compilation: ERROR (timeout)
❌ RESULT: FAILED (3 violations)'

RB="$SANDBOX/b_fixed"; build_repo "$RB" "$FIXED"
stage "$RB" "$MIXED_QG" qg 1
OUTB="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RB/mixscript" "$SANDBOX/attempt_push.sh" "$RB" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTB"; then
    pass "a violation is not swallowed because a sibling check timed out"
else
    fail "the violation was swallowed by the sibling timeout: $(snip "$OUTB")"
fi

RBM="$SANDBOX/b_broken"; build_repo "$RBM" "$BROKEN_CLASSIFY"
stage "$RBM" "$MIXED_QG" qg 1
OUTBM="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RBM/mixscript" "$SANDBOX/attempt_push.sh" "$RBM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTBM"; then
    pass "MUTATION: ERROR (timeout) used to waive the violation standing next to it"
else
    fail "MUTATION: mixed-output waiver not reproduced: $(snip "$OUTBM")"
fi

# ==========================================================================
printf '\n── B2. a SINGLE violation, grammatically singular, beside a waivable sibling ──\n'
# ==========================================================================

# 🇨🇿 `: [1-9][0-9]* violations` matchuje jen množné číslo. Kontrola hlásící
# přesně jedno porušení gramaticky správně ("1 violation") by tím regexem
# neprošla a spadla by do stejné infrastructure/timeout větve o pár řádků
# níž — přesně ta tichá výjimka, kterou celý tenhle soubor zavírá, jen pro
# jediné číslo.
#
# The sibling is a boot-time log line carrying an infrastructure signature. It
# used to be a timeout, but the hook no longer waives on the `ERROR (timeout)`
# text (only on quality.gates_fast's exit 3), and a per-check `ERROR (check
# crashed ...)` line now blocks on its own (section C4), so neither reaches a
# waiver with exit 1. INFRA_ERROR_RE is still text-keyed on the whole output,
# and it is the waiver a missed singular finding would fall into.
SINGULAR_QG='⚡ FAST QUALITY GATES CHECK
[error] Postgrex.Protocol (#PID<0.412.0>) failed to connect: ** (DBConnection.ConnectionError) tcp connect (localhost:5432): connection refused - :econnrefused
❌ Memory Safety: 1 violation
✅ Compilation: 0 violations
❌ RESULT: FAILED (1 violations)'

RB2="$SANDBOX/b2_fixed"; build_repo "$RB2" "$FIXED"
stage "$RB2" "$SINGULAR_QG" qg 1
OUTB2="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RB2/mixscript" "$SANDBOX/attempt_push.sh" "$RB2" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTB2"; then
    pass "a singular '1 violation' is not swallowed by a sibling timeout either"
else
    fail "the singular violation was swallowed: $(snip "$OUTB2")"
fi

RB2M="$SANDBOX/b2_broken"; build_repo "$RB2M" "$BROKEN_SINGULAR"
stage "$RB2M" "$SINGULAR_QG" qg 1
OUTB2M="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RB2M/mixscript" "$SANDBOX/attempt_push.sh" "$RB2M" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTB2M"; then
    pass "MUTATION: the plural-only regex used to miss it and fall through to the infrastructure waiver"
else
    fail "MUTATION: plural-only regex did not reproduce the singular miss: $(snip "$OUTB2M")"
fi

# ==========================================================================
printf '\n── C. a gate that produced no verdict says so, and is audited ──\n'
# ==========================================================================

# The shape `mix quality.gates_fast` emits when no check failed and every check
# ran out of its budget (30s minus a 2s margin each): exit 3, "NO VERDICT".
# Before #2048's follow-up the same run exited 1 and printed
# "RESULT: FAILED (4 violations)", counting each timeout as a violation.
NOVERDICT_QG='⚡ FAST QUALITY GATES CHECK
❌ Memory Safety: ERROR (timeout)
❌ Compilation: ERROR (timeout)
❌ Regression Prevention: ERROR (timeout)
❌ Forbidden Patterns: ERROR (timeout)
⚠️  RESULT: NO VERDICT (0 violations; 4 of 4 checks did not complete)'

RC="$SANDBOX/c_fixed"; build_repo "$RC" "$FIXED"
stage "$RC" "$NOVERDICT_QG" qg 3
OUTC="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC/mixscript" "$SANDBOX/attempt_push.sh" "$RC" 2>&1)"

if grep -q 'NOT ENFORCED' <<< "$OUTC"; then
    pass "a verdict-less gate is reported as NOT ENFORCED"
else
    fail "the verdict-less gate did not say so: $(snip "$OUTC")"
fi
if ! grep -q 'Quality gates: infrastructure error' <<< "$OUTC"; then
    pass "it no longer claims to be an infrastructure error"
else
    fail "it still claims infrastructure: $(snip "$OUTC")"
fi
if audit_has "$RC" bypass_attempts.jsonl prepush_gate_not_enforcing; then
    pass "the non-enforcing gate leaves an audit record"
else
    fail "a gate stopped enforcing and left no trace"
fi
# Staged rollout: this is deliberately NOT a block yet (see S7 in the report) —
# the row exists so that flipping it later is a visible, intentional change.
if grep -q 'VERDICT:PUSHED' <<< "$OUTC"; then
    pass "it is still non-blocking (staged rollout), but now loudly and on the record"
else
    fail "the verdict-less gate became blocking — that was not this change's remit"
fi

# MUTATION: the pre-fix chain called this "infrastructure error" and wrote nothing.
RCM="$SANDBOX/c_broken"; build_repo "$RCM" "$BROKEN_CLASSIFY"
stage "$RCM" "$NOVERDICT_QG" qg 3
OUTCM="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RCM/mixscript" "$SANDBOX/attempt_push.sh" "$RCM" 2>&1)"
if grep -q 'infrastructure error' <<< "$OUTCM" && \
   ! audit_has "$RCM" bypass_attempts.jsonl prepush_gate_not_enforcing; then
    pass "MUTATION: it used to call itself infrastructure and record nothing"
else
    fail "MUTATION: mislabel not reproduced: $(snip "$OUTCM")"
fi

# ==========================================================================
printf '\n── C2. a crashed check beside a timed-out one must still block ──\n'
# ==========================================================================

# quality.gates_fast exits 1 for any crash. The hook used to key "no verdict" on
# the text `ERROR (timeout)`, which this output also carries, so the crash was
# waived along with the timeout and the push went through.
CRASH_QG='⚡ FAST QUALITY GATES CHECK
❌ Memory Safety: ERROR (timeout)
❌ Compilation: ERROR (check crashed: :killed)
✅ Regression Prevention: 0 violations
✅ Forbidden Patterns: 0 violations
❌ RESULT: FAILED (0 violations, 1 check(s) crashed, 1 check(s) timed out)'

RC2="$SANDBOX/c2_fixed"; build_repo "$RC2" "$FIXED"
stage "$RC2" "$CRASH_QG" qg 1
OUTC2="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC2/mixscript" "$SANDBOX/attempt_push.sh" "$RC2" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTC2" && grep -q 'BLOCKED: Quality gates failed' <<< "$OUTC2"; then
    pass "a crash next to a timeout blocks the push: the exit code decides, not the text"
else
    fail "the crash was waived with the timeout: $(snip "$OUTC2")"
fi
if ! grep -q 'NOT ENFORCED' <<< "$OUTC2"; then
    pass "and it is not reported as a gate without a verdict"
else
    fail "a crash was reported as NOT ENFORCED: $(snip "$OUTC2")"
fi

RC2M="$SANDBOX/c2_broken"; build_repo "$RC2M" "$BROKEN_NOVERDICT_TEXT"
stage "$RC2M" "$CRASH_QG" qg 1
OUTC2M="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC2M/mixscript" "$SANDBOX/attempt_push.sh" "$RC2M" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTC2M" && grep -q 'NOT ENFORCED' <<< "$OUTC2M"; then
    pass "MUTATION: keyed on the ERROR (timeout) text, the crash is waived and the push goes through"
else
    fail "MUTATION: the text-keyed branch did not reproduce the waived crash: $(snip "$OUTC2M")"
fi

# The pre-follow-up output shape (exit 1, a timeout counted as a violation) can
# no longer be emitted. If it ever is, exit 1 means "failed" and the hook blocks.
RC3="$SANDBOX/c3_legacy"; build_repo "$RC3" "$FIXED"
stage "$RC3" '❌ Memory Safety: ERROR (timeout)
❌ RESULT: FAILED (1 violations)' qg 1
OUTC3="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC3/mixscript" "$SANDBOX/attempt_push.sh" "$RC3" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTC3"; then
    pass "exit 1 with timeout text is a failure, not a missing verdict"
else
    fail "exit 1 was waived on its text: $(snip "$OUTC3")"
fi

# A genuine infrastructure signature must still be waived — the tightening must
# not have thrown away the case the waiver legitimately exists for.
INFRA_QG='** (Mix) Could not start application prismatic: exited in: PrismaticRepo.start_link/1
    ** (EXIT) econnrefused'
RCI="$SANDBOX/c_infra"; build_repo "$RCI" "$FIXED"
stage "$RCI" "$INFRA_QG" qg 1
OUTCI="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RCI/mixscript" "$SANDBOX/attempt_push.sh" "$RCI" 2>&1)"
if grep -q 'Quality gates: infrastructure error' <<< "$OUTCI" && grep -q 'VERDICT:PUSHED' <<< "$OUTCI"; then
    pass "a genuine infrastructure signature is still waived"
else
    fail "the tightening broke the legitimate infrastructure waiver: $(snip "$OUTCI")"
fi

# And the Elixir exit-reason render that the bare substring was there to catch
# is still matched in its anchored form.
EXIT_QG='** (exit) exited in: GenServer.call(PrismaticRepo, :checkout, 5000)
    ** (EXIT) time out'
RCE="$SANDBOX/c_exit"; build_repo "$RCE" "$FIXED"
stage "$RCE" "$EXIT_QG" qg 1
OUTCE="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RCE/mixscript" "$SANDBOX/attempt_push.sh" "$RCE" 2>&1)"
if grep -q 'Quality gates: infrastructure error' <<< "$OUTCE"; then
    pass "the anchored '(EXIT) time out' render is still recognised as infrastructure"
else
    fail "the anchored exit-reason form stopped matching: $(snip "$OUTCE")"
fi

# ==========================================================================
printf '\n── C4. a crashed check is not waived by its own log report ──\n'
# ==========================================================================

# The checks run unlinked since the #2048 follow-up, so a crash no longer kills
# the VM: quality.gates_fast prints the per-check ERROR line and exits 1. The
# crashed task's log report is printed beside it, and for a GenServer.call
# timeout it carries `(EXIT) time out`, an INFRA_ERROR_RE token.
REAL_CRASH_QG='⚡ FAST QUALITY GATES CHECK
✅ Memory Safety: 0 violations
✅ Compilation: 0 violations
❌ Regression Prevention: ERROR (check crashed: {:timeout, {GenServer, :call, [PrismaticRepo, :checkout, 5000]}})
✅ Forbidden Patterns: 0 violations
❌ RESULT: FAILED (0 violations, 1 check(s) crashed)
[error] Task #PID<0.123.0> started from #PID<0.100.0> terminating
** (stop) exited in: GenServer.call(PrismaticRepo, :checkout, 5000)
    ** (EXIT) time out'

RC4="$SANDBOX/c4_fixed"; build_repo "$RC4" "$FIXED"
stage "$RC4" "$REAL_CRASH_QG" qg 1
OUTC4="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC4/mixscript" "$SANDBOX/attempt_push.sh" "$RC4" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTC4" && grep -q 'a critical check crashed' <<< "$OUTC4" \
   && ! grep -q 'Quality gates: infrastructure error' <<< "$OUTC4"; then
    pass "a crash line blocks even when the crash report carries '(EXIT) time out'"
else
    fail "the crashed check was waived as infrastructure: $(snip "$OUTC4")"
fi

RC4M="$SANDBOX/c4_broken"; build_repo "$RC4M" "$BROKEN_CRASH_WAIVED"
stage "$RC4M" "$REAL_CRASH_QG" qg 1
OUTC4M="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC4M/mixscript" "$SANDBOX/attempt_push.sh" "$RC4M" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTC4M" && grep -q 'infrastructure error' <<< "$OUTC4M"; then
    pass "MUTATION: without the crashed-check block the infrastructure waiver lets it through"
else
    fail "MUTATION: removing the crashed-check block did not reproduce the waiver: $(snip "$OUTC4M")"
fi

COMPILE_ERR_QG='❌ Compilation: ERROR (compile exited 1: error: undefined variable "y")
❌ Memory Safety: ERROR (timeout)
❌ RESULT: FAILED (0 violations, 1 check(s) crashed, 1 check(s) timed out)'
RC4C="$SANDBOX/c4_compile"; build_repo "$RC4C" "$FIXED"
stage "$RC4C" "$COMPILE_ERR_QG" qg 1
OUTC4C="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC4C/mixscript" "$SANDBOX/attempt_push.sh" "$RC4C" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTC4C" && grep -q 'compile exited 1' <<< "$OUTC4C"; then
    pass "a compile that exited non-zero without warnings blocks and names the error"
else
    fail "the failed compile did not block with its reason: $(snip "$OUTC4C")"
fi

# ==========================================================================
printf '\n── D. the watchdog must not leave a process holding the hook stdout ──\n'
# ==========================================================================

# 🇨🇿 `kill "$WATCHDOG_PID"` sklidil subshell, ale ne `sleep` uvnitř něj: ten se
# přepojil pod init a dál držel STDOUT hooku. Programový `git push`, který si
# výstup bere přes rouru, proto po doběhnutí bran ještě čekal celou délku spánku.
# Měří se to jediným způsobem, jakým se to projevuje — dobou, po kterou `$(...)`
# nad pushem nevrátí.
time_pipe_push() {
    local repo="$1" start end
    start=$(date +%s)
    PATH="$MIX_PATH" MIXSCRIPT_DIR="$repo/mixscript" \
        "$SANDBOX/push_via_pipe.sh" "$repo" >/dev/null 2>&1
    end=$(date +%s)
    echo $(( end - start ))
}

RD="$SANDBOX/d_fixed"; build_repo "$RD" "$SHORT_FIXED"
D_FIXED_SECS="$(time_pipe_push "$RD")"
if [[ "$D_FIXED_SECS" -lt 8 ]]; then
    pass "with the fix a piped push returns promptly (${D_FIXED_SECS}s < 8s)"
else
    fail "a piped push still blocked for ${D_FIXED_SECS}s — stdout is still held"
fi

RDM="$SANDBOX/d_broken"; build_repo "$RDM" "$SHORT_BROKEN"
D_BROKEN_SECS="$(time_pipe_push "$RDM")"
if [[ "$D_BROKEN_SECS" -ge 8 ]]; then
    pass "MUTATION: without it the same push blocks on the orphaned sleep (${D_BROKEN_SECS}s ≥ 8s)"
else
    fail "MUTATION: the reparenting block did not reproduce (${D_BROKEN_SECS}s) — row D1 proves nothing"
fi

# ==========================================================================
printf '\n── E. the passing path is untouched ──\n'
# ==========================================================================

RE="$SANDBOX/e_fixed"; build_repo "$RE" "$FIXED"
stage "$RE" "All routes within budget." perf 0
stage "$RE" "✅ ALL CRITICAL CHECKS PASSED" qg 0
OUTE="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RE/mixscript" "$SANDBOX/attempt_push.sh" "$RE" 2>&1)"

if grep -q 'VERDICT:PUSHED' <<< "$OUTE"; then
    pass "a clean run still pushes"
else
    fail "a clean run was blocked: $(snip "$OUTE")"
fi
for needle in 'Page load performance: all routes within budget' 'Quality gates: passed'; do
    if grep -q "$needle" <<< "$OUTE"; then
        pass "clean-run message preserved verbatim: $needle"
    else
        fail "clean-run message changed — the sibling no-change proof would break: $needle"
    fi
done
if [[ ! -f "$RE/.aiad/audit/bypass_attempts.jsonl" ]]; then
    pass "a clean run records no waiver"
else
    fail "a clean run wrote a waiver record: $(cat "$RE/.aiad/audit/bypass_attempts.jsonl")"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
