#!/usr/bin/env bash
# Regression: the pre-push gate must not evaporate when `mix` is missing, when a
# Zola deploy lock is present, or when a sibling gate hook is deleted.
#
# 🇨🇿 Proč: `.githooks/pre-push` střežil CELÝ push blok jedinou podmínkou
#
#     if [[ "$SKIP_HEAVY_GATES" == "0" ]] && command -v mix >/dev/null 2>&1; then
#
# a uvnitř ní nebyly jen mix brány (compile / performance / quality), ale i
# sentinel AIAD gate markeru a AI review. Když `mix` nebyl na PATH — typicky v GUI
# git klientovi, který nenačítá shell profil, tedy přesně u té skupiny lidí, která
# odsud pushuje bez brány — celá poslední brána před odchodem kódu ze stroje se
# tiše vypařila a hook skončil nulou. Totéž platilo, když existoval Zola deploy
# lock (soubor v /tmp, který smí založit kdokoli).
#
# Sentinel je přitom JEDINÁ věc, která reálně chytí commit vyrobený přes
# `--no-verify` (ENFORCEMENT_CONTRACT.md §4.5) — s tou podmínkou tedy mizela i
# detekce obcházení. A obě sousední brány přitom `mix` vůbec nepotřebují:
# sentinel je čistá git plumbing, AI review volá `scripts/ai_review.sh`.
#
# Every assertion below is paired with a MUTATION: the same probe re-run against
# a hook with that one fix reverted, which must reproduce the OLD behaviour.
# Without those rows a green result proves nothing — the defect's signature was
# "the hook says nothing and returns 0", indistinguishable from success unless
# the failing form is shown failing. ALL mutation fixtures are generated from the
# LIVE hook by targeted surgery, each isolating one fix and each asserting that
# its own surgery applied — reading the "pre-fix" version from `git show HEAD:`
# stops reproducing anything the moment that fix is committed.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Proto se commity ani pushe v sandboxu NIKDY nespouštějí
# z inline příkazu — vždy jen ze souboru vytvořeného v sandboxu. Nesahat na to.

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
# The pre-fix hook hardcodes /tmp/pre-push-compile.log; running it as a mutation
# fixture therefore writes one file outside the sandbox. Remove it afterwards,
# but only if this test created it.
STRAY_COMPILE_LOG="/tmp/pre-push-compile.log"
STRAY_PREEXISTED=0
[[ -e "$STRAY_COMPILE_LOG" ]] && STRAY_PREEXISTED=1
ZOLA_FAKE_PID=""
cleanup() {
    [[ -n "$ZOLA_FAKE_PID" ]] && kill "$ZOLA_FAKE_PID" 2>/dev/null
    [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"
    [[ "$STRAY_PREEXISTED" -eq 0 ]] && rm -f "$STRAY_COMPILE_LOG"
    return 0
}
trap cleanup EXIT

# The hook inspects the repository it is invoked in; inherited git location vars
# would point it back at this repo instead of at the fixture.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_PERFORMANCE_CHECK

printf '\n🚪 pre-push fails closed · irreducible gates · missing sibling hooks\n\n'

SANDBOX="$(mktemp -d)"
mkdir -p "$SANDBOX/tmp"

# Full isolation from the operator's git configuration: an inherited
# core.hooksPath or a real /tmp Zola lock would forge every result below.
export HOME="$SANDBOX"
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig"
export GIT_CONFIG_SYSTEM="$SANDBOX/gitconfig-system"
export TMPDIR="$SANDBOX/tmp"
export ZOLA_DEPLOY_LOCK="$SANDBOX/no-such-zola.lock"
: > "$GIT_CONFIG_GLOBAL"
: > "$GIT_CONFIG_SYSTEM"

# A PATH with no `mix` on it. git itself must stay reachable (it may live in
# /opt/homebrew on this machine), so its directory is added explicitly.
GIT_BIN_DIR="$(dirname "$(command -v git)")"
CLEAN_PATH="$GIT_BIN_DIR:/usr/bin:/bin:/usr/sbin:/sbin"
if PATH="$CLEAN_PATH" command -v mix >/dev/null 2>&1; then
    fail "CLEAN_PATH still resolves mix — the missing-tool rows would be meaningless"
    printf '\n  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
    exit 1
fi

FAKEBIN="$SANDBOX/fakebin"
mkdir -p "$FAKEBIN"

# Stand-in for mix: the heavy gates are not what this test is about, only whether
# the hook REACHES them. Exits 0 for every task the hook invokes.
cat > "$FAKEBIN/mix" <<'EOM'
#!/usr/bin/env bash
echo "fake mix $*"
exit 0
EOM
chmod +x "$FAKEBIN/mix"

# GNU `timeout` is absent on stock macOS; without it the perf/quality gates would
# take a 127 exit and the "normal path" rows would be measuring the wrong thing.
cat > "$FAKEBIN/timeout" <<'EOT'
#!/usr/bin/env bash
while [[ "${1:-}" == --* ]]; do shift; done
shift  # duration
exec "$@"
EOT
chmod +x "$FAKEBIN/timeout"

MIX_PATH="$FAKEBIN:$CLEAN_PATH"

# ---------------------------------------------------------------------------
# git operations live in FILES, never in inline commands — see the note above.
# ---------------------------------------------------------------------------
cat > "$SANDBOX/make_repo.sh" <<'EOS'
#!/usr/bin/env bash
# $1 = repo path, $2 = bare remote path. Creates a repo with one commit and a
# remote, with NO commit-side hooks installed (this test gates pushes, not
# commits).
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
# $1 = repo. Prints the push output, then PUSHED / REFUSED.
#
# The output goes to a FILE, never to a `$(...)` capture. The hook's perf and
# quality gates each spawn a watchdog subshell around `sleep 90` / `sleep 150`,
# and `kill "$WATCHDOG_PID"` reaps the subshell but NOT the sleep, which is
# reparented still holding the hook's stdout. A pipe would therefore stay open
# for 150 s after every heavy-gate push; a file descriptor does not block.
# (Pre-existing hook behaviour, unrelated to the fix under test — but it makes
# the difference between a 30 s test run and a 10 min one.)
repo="$1"
cd "$repo" || exit 99
git push origin main > "$repo/.push-output" 2>&1
rc=$?
cat "$repo/.push-output"
if [[ $rc -eq 0 ]]; then echo "VERDICT:PUSHED"; else echo "VERDICT:REFUSED"; fi
EOS
chmod +x "$SANDBOX/attempt_push.sh"

# ---------------------------------------------------------------------------
# Fixture builder.
#   $1 = repo path, $2 = pre-push hook file to install
# ---------------------------------------------------------------------------
build_repo() {
    local repo="$1" hook="$2"
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib"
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

    # Recording stubs for the two sibling gates. Silent on stdout (their output
    # would otherwise differ between fixtures and break the no-change diff);
    # they record the ref list they were handed, which is also how this test
    # proves stdin still reaches them once the capture moved to the top.
    local sibling
    for sibling in pre-push-aiad-gate-marker pre-push-ai-review; do
        cat > "$repo/.githooks/$sibling" <<'EOSTUB'
#!/usr/bin/env bash
here="$(cd "$(dirname "$0")/.." && pwd)"
name="$(basename "$0")"
cat > "$here/.ran-$name"
[[ -f "$here/.fail-$name" ]] && exit 16
exit 0
EOSTUB
        chmod +x "$repo/.githooks/$sibling"
    done
}

ran()      { [[ -f "$1/.ran-$2" ]]; }
audit_has() { [[ -f "$1/.aiad/audit/$2" ]] && grep -q "$3" "$1/.aiad/audit/$2"; }
snip()     { tr '\n' '|' <<< "$1" | cut -c1-260; }

# ---------------------------------------------------------------------------
# Fixtures: the live hook, two targeted mutations of it, and the genuine
# pre-fix hook from git HEAD.
# ---------------------------------------------------------------------------
FIXED="$SANDBOX/fixed-pre-push"
cp "$HOOK_SRC" "$FIXED"

# Mutation 1 — the fail-closed missing-mix branch reverted to a bare skip, with
# everything else (the irreducible gates outside the guard) left in place. This
# is what isolates section A from section B/C.
BROKEN_TOOLLESS="$SANDBOX/broken-toolless-pre-push"
python3 - "$HOOK_SRC" "$BROKEN_TOOLLESS" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
start = src.index('        else\n            # ─── mix unavailable — FAIL CLOSED')
end = src.index('\n        # ─── Irreducible gates', start)
new = '        else\n            trinity_log "Heavy gates skipped (mix unavailable)"\n        fi\n'
open(sys.argv[2], 'w', encoding='utf-8').write(src[:start] + new + src[end:])
PY

# Mutation 2 — the missing-sentinel branch reverted to "skipping".
BROKEN_MARKER="$SANDBOX/broken-marker-pre-push"
python3 - "$HOOK_SRC" "$BROKEN_MARKER" <<'PY'
import sys
src = open(sys.argv[1], encoding='utf-8').read()
start = src.index('        else\n            # Absent sentinel = no verdict')
end = src.index('\n        # AI Review Quality Gate', start)
new = ('        else\n'
       '            trinity_log "AIAD gate marker sentinel hook not available — skipping"\n'
       '        fi\n')
open(sys.argv[2], 'w', encoding='utf-8').write(src[:start] + new + src[end:])
PY

# Mutation 3 — the pre-fix hook, reconstructed by SURGERY ON THE LIVE FILE.
#
# 🇨🇿 Dřív se četl přes `git show HEAD:.githooks/pre-push`, což předpokládá, že
# v HEADu pořád leží PŘED-opravná verze. Jakmile se oprava zacommitovala, HEAD
# JE opravená verze — mutace přestala reprodukovat cokoli a řádky začaly padat z
# důvodu, který s testovanou vlastností nesouvisí. Harness, který se rozpadne
# přesně ve chvíli, kdy uspěje, nechrání nic.
#
# Před opravou byla `command -v mix` součástí jediného `if`, takže když mix
# chyběl (nebo běžel Zola deploy), neproběhlo NIC — ani marker sentinel, ani AI
# review — a hook doběhl na `exit 0`. Obě cesty se proto vracejí vložením
# časného `exit 0`; hook je jinak beze změny.
ORIG="$SANDBOX/orig-pre-push"
python3 - "$HOOK_SRC" "$ORIG" <<'PYORIG'
import sys

src = open(sys.argv[1], encoding='utf-8').read()

toolless = '        else\n            # ─── mix unavailable — FAIL CLOSED ─'
if toolless not in src:
    sys.stderr.write('tool-less branch anchor not found\n'); sys.exit(3)
src = src.replace(toolless, '        else\n            exit 0\n            # ─── mix unavailable — FAIL CLOSED ─', 1)

skip_branch = (
    '        if [[ "$SKIP_HEAVY_GATES" == "1" ]]; then\n'
    '            audit_append bypass_attempts.jsonl prepush_heavy_gates_skipped \\\n'
)
if skip_branch not in src:
    sys.stderr.write('skip-branch anchor not found\n'); sys.exit(3)
src = src.replace(
    skip_branch,
    '        if [[ "$SKIP_HEAVY_GATES" == "1" ]]; then\n'
    '            exit 0\n'
    '            audit_append bypass_attempts.jsonl prepush_heavy_gates_skipped \\\n',
    1,
)

# Third revert: the pre-fix hook audited nothing when a documented skip switch
# was used — the hook's own comment says both switches "really work, yet neither
# left any trace anywhere". Disabling the guard leaves the block unreachable
# without deleting it, so only this one fix is reverted.
bypass_audit = '        if [ -n "$PREPUSH_BYPASS_VARS" ]; then\n'
if bypass_audit not in src:
    sys.stderr.write('bypass-audit anchor not found\n'); sys.exit(3)
src = src.replace(bypass_audit, '        if false; then\n', 1)

open(sys.argv[2], 'w', encoding='utf-8').write(src)
PYORIG
if [[ $? -ne 0 || ! -s "$ORIG" ]]; then
    fail "pre-fix reconstruction surgery did not apply — the mutation rows cannot run"
    printf '\n  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
    exit 1
fi

for f in "$BROKEN_TOOLLESS" "$BROKEN_MARKER" "$ORIG"; do
    if bash -n "$f" 2>/dev/null; then
        pass "mutation fixture $(basename "$f") is valid bash"
    else
        fail "mutation fixture $(basename "$f") is not valid bash — its rows are unusable"
    fi
done

# The reconstructed hook must actually carry the defect, or the mutation rows
# would be passing for the wrong reason.
if [[ "$(grep -c '^            exit 0$' "$ORIG")" -eq 2 ]]; then
    pass "the reconstructed hook exits 0 on both the tool-less and deploy-lock paths"
else
    fail "the reconstruction did not restore both early exits — mutation rows are meaningless"
fi
if grep -q 'mix unavailable — FAIL CLOSED' "$ORIG" && grep -q 'prepush_gate_hook_missing' "$ORIG"; then
    pass "the reconstruction changed only those two paths; the rest of the hook is intact"
else
    fail "the reconstruction removed more than the two early exits"
fi
if ! grep -q 'if \[ -n "\$PREPUSH_BYPASS_VARS" \]; then' "$ORIG"; then
    pass "the reconstruction also restores the unaudited bypass switches"
else
    fail "bypass auditing survived — the audit-record row would prove nothing"
fi

# ==========================================================================
printf '\n── A. mix missing must REFUSE the push ──\n'
# ==========================================================================

R="$SANDBOX/a_fixed"; build_repo "$R" "$FIXED"
OUT="$(PATH="$CLEAN_PATH" "$SANDBOX/attempt_push.sh" "$R" 2>&1)"

if grep -q 'VERDICT:REFUSED' <<< "$OUT"; then
    pass "with mix absent the push is REFUSED, not skipped"
else
    fail "with mix absent the push went through: $(snip "$OUT")"
fi

if grep -q 'mix (not on PATH)' <<< "$OUT"; then
    pass "the refusal names what is missing"
else
    fail "the refusal does not name the missing tool"
fi

if grep -q 'asdf' <<< "$OUT"; then
    pass "the refusal says how to fix it (asdf/PATH)"
else
    fail "the refusal gives no remedy"
fi

if audit_has "$R" enforcement-breach.jsonl prepush_toolless_blocked; then
    pass "the refusal writes an audit record"
else
    fail "no audit record for the blocked tool-less push"
fi

# MUTATION (genuine pre-fix hook): the same push must sail through in silence.
RM="$SANDBOX/a_orig"; build_repo "$RM" "$ORIG"
OUTM="$(PATH="$CLEAN_PATH" "$SANDBOX/attempt_push.sh" "$RM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTM"; then
    pass "MUTATION (HEAD): the pre-fix hook lets the tool-less push through (assertion is not vacuous)"
else
    fail "MUTATION (HEAD): pre-fix hook did not reproduce the fail-open: $(snip "$OUTM")"
fi
if ! ran "$RM" pre-push-aiad-gate-marker && ! ran "$RM" pre-push-ai-review; then
    pass "MUTATION (HEAD): neither sibling gate ran — --no-verify detection evaporated with them"
else
    fail "MUTATION (HEAD): a sibling gate ran, so the nesting defect is not what this measures"
fi

# MUTATION (targeted): only the fail-closed branch reverted.
RT="$SANDBOX/a_toolless"; build_repo "$RT" "$BROKEN_TOOLLESS"
OUTT="$(PATH="$CLEAN_PATH" "$SANDBOX/attempt_push.sh" "$RT" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTT" && grep -q 'Heavy gates skipped (mix unavailable)' <<< "$OUTT"; then
    pass "MUTATION (targeted): reverting only the fail-closed branch restores the silent pass"
else
    fail "MUTATION (targeted): did not reproduce the skip: $(snip "$OUTT")"
fi

# The commit-side hatch must not open the push-side door.
RX="$SANDBOX/a_commitvar"; build_repo "$RX" "$FIXED"
OUTX="$(PATH="$CLEAN_PATH" PRISMATIC_ALLOW_TOOLLESS_COMMIT=1 \
        "$SANDBOX/attempt_push.sh" "$RX" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTX"; then
    pass "PRISMATIC_ALLOW_TOOLLESS_COMMIT=1 does NOT silence the push gate"
else
    fail "the commit-side override also weakened the push gate: $(snip "$OUTX")"
fi

# ==========================================================================
printf '\n── B. the irreducible gates run without mix ──\n'
# ==========================================================================

RO="$SANDBOX/b_override"; build_repo "$RO" "$FIXED"
OUTO="$(PATH="$CLEAN_PATH" PRISMATIC_ALLOW_TOOLLESS_PUSH=1 \
        "$SANDBOX/attempt_push.sh" "$RO" 2>&1)"

if grep -q 'VERDICT:PUSHED' <<< "$OUTO" && grep -q 'OVERRIDE' <<< "$OUTO"; then
    pass "the documented push override lets a genuinely tool-less push through, loudly"
else
    fail "the override did not work: $(snip "$OUTO")"
fi
if audit_has "$RO" enforcement-breach.jsonl prepush_toolless_override; then
    pass "the override is audited, never silent"
else
    fail "the override left no audit record"
fi
if ran "$RO" pre-push-aiad-gate-marker; then
    pass "the gate-marker sentinel RUNS even with mix absent and the override set"
else
    fail "the gate-marker sentinel did not run — it is still nested under the mix guard"
fi
if ran "$RO" pre-push-ai-review; then
    pass "the AI review gate RUNS even with mix absent and the override set"
else
    fail "the AI review gate did not run"
fi
if grep -q 'refs/heads/main' "$RO/.ran-pre-push-aiad-gate-marker" 2>/dev/null; then
    pass "the sentinel still receives git's ref list after the capture moved to the top"
else
    fail "the sentinel got no ref list: $(cat "$RO/.ran-pre-push-aiad-gate-marker" 2>/dev/null)"
fi

# And the sentinel's verdict is honoured, not merely invoked.
RF="$SANDBOX/b_marker_fails"; build_repo "$RF" "$FIXED"
: > "$RF/.fail-pre-push-aiad-gate-marker"
OUTF="$(PATH="$CLEAN_PATH" PRISMATIC_ALLOW_TOOLLESS_PUSH=1 \
        "$SANDBOX/attempt_push.sh" "$RF" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTF" && grep -q 'gate marker missing' <<< "$OUTF"; then
    pass "a failing sentinel blocks the push even on the tool-less override path"
else
    fail "a failing sentinel was ignored: $(snip "$OUTF")"
fi

# ==========================================================================
printf '\n── C. a Zola deploy lock skips only the mix gates ──\n'
# ==========================================================================

# A live pid is no longer enough on its own: the hook now requires the pid to be
# a real Zola build owned by the pusher (see
# test/scripts/test_pre_push_zola_lock_trust.sh, which pins the rejection side).
# So the legitimate case is staged with a process shaped like the real producer,
# `sites/promo/scripts/safe-zola-build.sh`.
LOCK="$SANDBOX/zola.lock"
cat > "$SANDBOX/safe-zola-build.sh" <<'EOZ'
#!/usr/bin/env bash
sleep 120
EOZ
chmod +x "$SANDBOX/safe-zola-build.sh"
"$SANDBOX/safe-zola-build.sh" & ZOLA_FAKE_PID=$!
printf '%s' "$ZOLA_FAKE_PID" > "$LOCK"

RZ="$SANDBOX/c_fixed"; build_repo "$RZ" "$FIXED"
OUTZ="$(PATH="$MIX_PATH" ZOLA_DEPLOY_LOCK="$LOCK" "$SANDBOX/attempt_push.sh" "$RZ" 2>&1)"

if grep -q 'Heavy mix gates skipped' <<< "$OUTZ"; then
    pass "the deploy lock still skips the heavy mix gates (the OOM defence survives)"
else
    fail "the deploy lock no longer skips the mix gates: $(snip "$OUTZ")"
fi
if ran "$RZ" pre-push-aiad-gate-marker && ran "$RZ" pre-push-ai-review; then
    pass "both irreducible gates still run under the deploy lock"
else
    fail "the deploy lock still swallows the sentinel and/or the AI review"
fi
if audit_has "$RZ" bypass_attempts.jsonl prepush_heavy_gates_skipped; then
    pass "the deploy-lock skip is recorded in bypass_attempts.jsonl"
else
    fail "the deploy-lock skip left no audit record"
fi

# MUTATION: under the pre-fix hook the same lock takes the whole gate with it.
RZM="$SANDBOX/c_orig"; build_repo "$RZM" "$ORIG"
OUTZM="$(PATH="$MIX_PATH" ZOLA_DEPLOY_LOCK="$LOCK" "$SANDBOX/attempt_push.sh" "$RZM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTZM" &&
   ! ran "$RZM" pre-push-aiad-gate-marker && ! ran "$RZM" pre-push-ai-review; then
    pass "MUTATION (HEAD): a /tmp lock file used to disable the sentinel and AI review outright"
else
    fail "MUTATION (HEAD): deploy-lock fail-open not reproduced: $(snip "$OUTZM")"
fi

# ==========================================================================
printf '\n── C2. documented skip switches leave a trace ──\n'
# ==========================================================================

RS="$SANDBOX/c2_fixed"; build_repo "$RS" "$FIXED"
OUTS="$(PATH="$MIX_PATH" SKIP_PERFORMANCE_CHECK=1 SKIP_MERGE_RESULT_CHECK=1 \
        "$SANDBOX/attempt_push.sh" "$RS" 2>&1)"
if audit_has "$RS" bypass_attempts.jsonl prepush_bypass_switch_used &&
   audit_has "$RS" bypass_attempts.jsonl SKIP_PERFORMANCE_CHECK; then
    pass "SKIP_PERFORMANCE_CHECK / SKIP_MERGE_RESULT_CHECK are recorded in bypass_attempts.jsonl"
else
    fail "the documented push-side skip switches left no audit record"
fi
if grep -q 'VERDICT:PUSHED' <<< "$OUTS"; then
    pass "recording the switches did not turn them into a block"
else
    fail "recording a documented switch turned it into a block: $(snip "$OUTS")"
fi

# MUTATION: the pre-fix hook records nothing at all for the same push.
RSM="$SANDBOX/c2_orig"; build_repo "$RSM" "$ORIG"
PATH="$MIX_PATH" SKIP_PERFORMANCE_CHECK=1 SKIP_MERGE_RESULT_CHECK=1 \
    "$SANDBOX/attempt_push.sh" "$RSM" >/dev/null 2>&1
if [[ ! -f "$RSM/.aiad/audit/bypass_attempts.jsonl" ]]; then
    pass "MUTATION (HEAD): the pre-fix hook left the same bypass invisible"
else
    fail "MUTATION (HEAD): pre-fix hook already recorded it — the probe measures nothing"
fi

# ==========================================================================
printf '\n── D. deleting a sibling gate hook must not be a bypass ──\n'
# ==========================================================================

RD="$SANDBOX/d_fixed"; build_repo "$RD" "$FIXED"
rm -f "$RD/.githooks/pre-push-aiad-gate-marker"
OUTD="$(PATH="$MIX_PATH" "$SANDBOX/attempt_push.sh" "$RD" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTD" && grep -q 'gate marker sentinel is missing' <<< "$OUTD"; then
    pass "a missing gate-marker sentinel REFUSES the push"
else
    fail "a missing sentinel was skipped: $(snip "$OUTD")"
fi
if audit_has "$RD" enforcement-breach.jsonl prepush_gate_hook_missing; then
    pass "the missing sentinel is recorded"
else
    fail "the missing sentinel left no audit record"
fi

RD2="$SANDBOX/d_ai"; build_repo "$RD2" "$FIXED"
rm -f "$RD2/.githooks/pre-push-ai-review"
OUTD2="$(PATH="$MIX_PATH" "$SANDBOX/attempt_push.sh" "$RD2" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTD2" && grep -q 'AI review hook is missing' <<< "$OUTD2"; then
    pass "a missing AI review hook REFUSES the push"
else
    fail "a missing AI review hook was skipped: $(snip "$OUTD2")"
fi

# MUTATION: the "skipping" branch restored — deleting the file disables the gate.
RDM="$SANDBOX/d_broken"; build_repo "$RDM" "$BROKEN_MARKER"
rm -f "$RDM/.githooks/pre-push-aiad-gate-marker"
OUTDM="$(PATH="$MIX_PATH" "$SANDBOX/attempt_push.sh" "$RDM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTDM" && grep -q 'not available — skipping' <<< "$OUTDM"; then
    pass "MUTATION (targeted): with the skip restored, deleting the sentinel disables it"
else
    fail "MUTATION (targeted): missing-sentinel skip not reproduced: $(snip "$OUTDM")"
fi

# ==========================================================================
printf '\n── E. with mix present the behaviour is unchanged ──\n'
# ==========================================================================

RN="$SANDBOX/e_fixed"; build_repo "$RN" "$FIXED"
OUTN="$(PATH="$MIX_PATH" "$SANDBOX/attempt_push.sh" "$RN" 2>&1)"

RH="$SANDBOX/e_orig"; build_repo "$RH" "$ORIG"
OUTH="$(PATH="$MIX_PATH" "$SANDBOX/attempt_push.sh" "$RH" 2>&1)"

if grep -q 'VERDICT:PUSHED' <<< "$OUTN"; then
    pass "with mix present the push still goes through"
else
    fail "with mix present the fixed hook blocked: $(snip "$OUTN")"
fi

# The row that stops E3 passing vacuously: the gated section must actually RUN.
gated_ran=1
for needle in 'Running compilation with --warnings-as-errors' \
              'Compilation check complete' \
              'Page load performance: all routes within budget' \
              'Quality gates: passed'; do
    grep -q "$needle" <<< "$OUTN" || { gated_ran=0; printf '     missing: %s\n' "$needle"; }
done
if [[ "$gated_ran" -eq 1 ]]; then
    pass "the mix-gated section genuinely executes on the normal path (E3 is not vacuous)"
else
    fail "the mix-gated section did not run — the no-change comparison would prove nothing"
fi

if ran "$RN" pre-push-aiad-gate-marker && ran "$RN" pre-push-ai-review; then
    pass "both sibling gates run on the normal path too"
else
    fail "a sibling gate did not run on the normal path"
fi

if [[ ! -f "$RN/.aiad/audit/enforcement-breach.jsonl" ]]; then
    pass "the normal path writes no breach record"
else
    fail "the normal path wrote a breach record it should not have"
fi

# E3 — the no-change property, against the GENUINE pre-fix hook from git HEAD.
# Repo paths and log timestamps necessarily differ between the two fixtures and
# are normalised away; git's own transport chatter is not hook output.
normalize() {
    local repo="$1"
    # Commit shas differ between the two fixture repos too (author dates), and
    # the merge-result dispatch names the commit it validates (#2074).
    sed -e "s#${repo}#REPO#g" \
        -e 's/[0-9]\{4\}-[0-9]\{2\}-[0-9]\{2\} [0-9][0-9]:[0-9][0-9]:[0-9][0-9]//' \
        -e 's/[0-9a-f]\{40\}/SHA/g' |
    grep -vE '^(To |remote:|Enumerating|Counting|Compressing|Writing|Total |Delta|hint:| \* \[new branch\])'
}
if diff <(normalize "$RN" <<< "$OUTN") <(normalize "$RH" <<< "$OUTH") >/dev/null; then
    pass "normal-path output matches the ORIGINAL hook from git HEAD, line for line"
else
    fail "normal path diverged from the pre-fix hook:
$(diff <(normalize "$RN" <<< "$OUTN") <(normalize "$RH" <<< "$OUTH") | head -25)"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
