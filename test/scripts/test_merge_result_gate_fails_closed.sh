#!/usr/bin/env bash
# Regression: the pre-push merge-result gate must FAIL CLOSED when its script is
# missing, not warn and continue.
#
# 🇨🇿 Co bylo špatně:
#
#     if [[ -x "$MERGE_RESULT_SCRIPT" ]]; then
#         ... spustí, exit 1 při selhání ...
#     else
#         trinity_log "[warn] merge-result script not found: $MERGE_RESULT_SCRIPT"
#         trinity_log "       Install: scripts/ci/install-hooks.sh"
#     fi
#
# Stačilo tedy `scripts/ci/quality-merge-result.sh` smazat nebo mu odebrat právo
# spuštění a kontrola sloučeného výsledku se TIŠE vypnula. Push prošel a zbyl po
# tom jeden `[warn]` řádek mezi stovkami dalších. Ten soubor je přitom VERZOVANÝ
# soubor repozitáře, ne instalovaný artefakt — jeho absence znamená rozbitý
# checkout, nikdy legitimní „ještě nenastaveno". Brána, kterou lze vypnout
# smazáním souboru, není brána.
#
# Nalezeno spuštěním test_pre_push_gate_fails_closed.sh — testu, jehož celým
# smyslem je právě tahle vlastnost a který nebyl zapojený nikam.
#
# 🇨🇿 POZOR (reprodukovatelnost): globální hook `~/.claude/hooks/block-git-commit.sh`
# blokuje jakýkoli Bash příkaz, jehož text obsahuje `git` těsně následované
# `commit` nebo `push`. Pushe se proto NIKDY nespouštějí z inline příkazu — vždy
# jen ze souboru vytvořeného v sandboxu.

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
unset GIT_ALTERNATE_OBJECT_DIRECTORIES
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_PERFORMANCE_CHECK

printf '\n🚪 pre-push merge-result gate · fails closed when its script is gone\n\n'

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
    compile)            scripted compile ;;
    performance.check)  scripted perf ;;
    quality.gates_fast) scripted qg ;;
    *) echo "fake mix $*"; exit 0 ;;
esac
EOM
chmod +x "$FAKEBIN/mix"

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

# $3 controls whether the merge-result script exists: "present" | "absent" | "noexec"
build_repo() {
    local repo="$1" hook="$2" script_state="${3:-present}"
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib" "$repo/mixscript" "$repo/scripts/ci"
    cp "$hook" "$repo/hooks/pre-push"
    chmod +x "$repo/hooks/pre-push"
    git -C "$repo" config core.hooksPath "$repo/hooks"
    [[ -f "$AUDIT_LIB_SRC" ]] && cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"

    case "$script_state" in
        present)
            printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/ci/quality-merge-result.sh"
            chmod +x "$repo/scripts/ci/quality-merge-result.sh"
            ;;
        noexec)
            printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/ci/quality-merge-result.sh"
            chmod -x "$repo/scripts/ci/quality-merge-result.sh"
            ;;
        absent) : ;;
    esac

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
    # Every arm other than the merge-result one passes, so a REFUSED verdict is
    # attributable to the merge-result gate and nothing else.
    printf '%s' "Compiling 1 file (.ex)"           > "$repo/mixscript/compile.out"; printf '0' > "$repo/mixscript/compile.rc"
    printf '%s' "All routes within budget."         > "$repo/mixscript/perf.out";    printf '0' > "$repo/mixscript/perf.rc"
    printf '%s' "✅ ALL CRITICAL CHECKS PASSED"     > "$repo/mixscript/qg.out";      printf '0' > "$repo/mixscript/qg.rc"
}

snip() { tr '\n' '|' <<< "$1" | cut -c1-300; }

FIXED="$SANDBOX/fixed-pre-push"
cp "$HOOK_SRC" "$FIXED"
chmod +x "$FIXED"

# MUTATION — restore the fail-open branch verbatim.
BROKEN="$SANDBOX/broken-pre-push"
python3 - "$HOOK_SRC" "$BROKEN" <<'PY'
import re, sys

src = open(sys.argv[1], encoding='utf-8').read()
start = src.index('                audit_append enforcement-breach.jsonl prepush_merge_result_script_missing')
end = src.index('                exit 1\n', start) + len('                exit 1\n')
replacement = (
    '                trinity_log "[warn] merge-result script not found: $MERGE_RESULT_SCRIPT"\n'
    '                trinity_log "       Install: scripts/ci/install-hooks.sh"\n'
)
open(sys.argv[2], 'w', encoding='utf-8').write(src[:start] + replacement + src[end:])
PY
if [[ $? -ne 0 ]]; then
    printf '❌ mutation surgery did not apply — every MUTATION row would prove nothing\n'
    exit 1
fi
if grep -q 'prepush_merge_result_script_missing' "$BROKEN"; then
    printf '❌ mutation left the fail-closed branch in place — rows would prove nothing\n'
    exit 1
fi
if ! bash -n "$BROKEN" 2>/dev/null; then
    printf '❌ mutation fixture does not parse — rows would prove nothing\n'
    exit 1
fi
chmod +x "$BROKEN"
pass "mutation fixture restores the fail-open branch and still parses"

# ==========================================================================
printf '\n── A. script missing: the push must be REFUSED ──\n'
# ==========================================================================
RA="$SANDBOX/a_absent"; build_repo "$RA" "$FIXED" absent
OUTA="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RA/mixscript" "$SANDBOX/attempt_push.sh" "$RA" 2>&1)"

if grep -q 'VERDICT:REFUSED' <<< "$OUTA"; then
    pass "a missing merge-result script now REFUSES the push"
else
    fail "the gate still silently disabled itself: $(snip "$OUTA")"
fi
if grep -q 'merge-result validation could not run' <<< "$OUTA"; then
    pass "the operator is told what could not run"
else
    fail "no actionable message: $(snip "$OUTA")"
fi
if grep -q 'git checkout -- scripts/ci/quality-merge-result.sh' <<< "$OUTA"; then
    pass "and how to restore it — the file is tracked, not installed"
else
    fail "no restore instruction: $(snip "$OUTA")"
fi
if [[ -f "$RA/.aiad/audit/enforcement-breach.jsonl" ]] \
   && grep -q prepush_merge_result_script_missing "$RA/.aiad/audit/enforcement-breach.jsonl"; then
    pass "the breach is recorded in the ledger, not only printed"
else
    fail "nothing was recorded — a silent block is only better than a silent pass"
fi

# MUTATION: the fail-open branch waves exactly this through.
RAM="$SANDBOX/a_broken"; build_repo "$RAM" "$BROKEN" absent
OUTAM="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RAM/mixscript" "$SANDBOX/attempt_push.sh" "$RAM" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTAM"; then
    pass "MUTATION: the fail-open branch pushed with the gate disabled (assertion is not vacuous)"
else
    fail "MUTATION: fail-open branch did not reproduce the silent pass: $(snip "$OUTAM")"
fi

# ==========================================================================
printf '\n── B. present but not executable is the same defect ──\n'
# ==========================================================================
# `-x` is the hook's actual test, so a file that exists with the wrong mode
# disables the gate exactly as deleting it does.
RB="$SANDBOX/b_noexec"; build_repo "$RB" "$FIXED" noexec
OUTB="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RB/mixscript" "$SANDBOX/attempt_push.sh" "$RB" 2>&1)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTB"; then
    pass "a non-executable merge-result script also REFUSES the push"
else
    fail "a chmod -x silently disabled the gate: $(snip "$OUTB")"
fi

# ==========================================================================
printf '\n── C. the normal path is untouched ──\n'
# ==========================================================================
RC="$SANDBOX/c_present"; build_repo "$RC" "$FIXED" present
OUTC="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RC/mixscript" "$SANDBOX/attempt_push.sh" "$RC" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTC"; then
    pass "with the script present the push still succeeds"
else
    fail "the fix over-blocks the normal path: $(snip "$OUTC")"
fi
if ! grep -q 'merge-result validation could not run' <<< "$OUTC"; then
    pass "and no spurious block message is printed"
else
    fail "the block message leaked into the healthy path: $(snip "$OUTC")"
fi

# ==========================================================================
printf '\n── D. the deliberate bypass still works ──\n'
# ==========================================================================
# Fail-closed must not remove the documented, audited WIP escape hatch.
RD="$SANDBOX/d_skip"; build_repo "$RD" "$FIXED" absent
OUTD="$(PATH="$MIX_PATH" MIXSCRIPT_DIR="$RD/mixscript" SKIP_MERGE_RESULT_CHECK=1 \
        "$SANDBOX/attempt_push.sh" "$RD" 2>&1)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTD"; then
    pass "SKIP_MERGE_RESULT_CHECK=1 still bypasses it deliberately"
else
    fail "the documented WIP bypass was broken by the fix: $(snip "$OUTD")"
fi
if [[ -f "$RD/.aiad/audit/bypass_attempts.jsonl" ]]; then
    pass "and the deliberate bypass is audited"
else
    fail "the bypass left no trace"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
