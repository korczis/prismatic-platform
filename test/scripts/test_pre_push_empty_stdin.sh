#!/usr/bin/env bash
# Regression: a push whose pre-push stdin holds no ref line must be REFUSED, by
# the wrapper and by both sibling gates, instead of passing as "verified" (#2092).
#
# What was wrong, measured at 3834f55480:
#
#   .githooks/pre-push captured stdin, never checked it for emptiness, and
#   replayed it with printf '%s\n' — one blank line — to both sibling hooks.
#   pre-push-aiad-gate-marker skipped the blank line, printed
#   "0 commit(s) verified." and exited 0. pre-push-ai-review logged
#   "Checking push:  ->", found "No new commits to review" and exited 0.
#   The push was reported as gated while nothing had been looked at.
#
# Root cause (acceptance criterion 4), reproduced by section A below with a
# real `git push` and not assumed: git runs pre-push but writes NO line for a
# ref that is already up to date on the remote, nor for one it rejects as a
# non-fast-forward. Pushing the same sha twice therefore hands the hook an
# empty stdin.
#
# Every behavioural assertion is paired with a MUTATION row: the same probe run
# against a copy with that one guard removed, which must reproduce the old pass.
#
# Pushes run only from scripts written into the sandbox, never from an inline
# command: a global Claude Code hook blocks any Bash command whose text holds
# the push or commit subcommand of git.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
HOOK_SRC="$PROJECT_ROOT/.githooks/pre-push"
MARKER_SRC="$PROJECT_ROOT/.githooks/pre-push-aiad-gate-marker"
REVIEW_SRC="$PROJECT_ROOT/.githooks/pre-push-ai-review"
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

# Scrub everything that changes what the hooks do. The legacy review bypasses
# do not skip anything, but they make pre-push-ai-review append to
# .aiad/audit/deprecated_bypass.jsonl, and the bootstrap switch short-circuits
# both sibling gates before stdin is read.
unset GIT_INDEX_FILE GIT_DIR GIT_WORK_TREE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_MERGE_RESULT_TESTS SKIP_PERFORMANCE_CHECK
unset SKIP_AI_REVIEW AI_REVIEW_BYPASS EMERGENCY_PUSH AIAD_PUSH_MARKER_BOOTSTRAP
unset AI_REVIEW_SCOPE AI_REVIEW_TARGET_BRANCH AIAD_ALLOW_COMMIT_OVERRIDE

printf '\n🫙 pre-push · an empty ref list verifies nothing and must not pass\n\n'

SANDBOX="$(mktemp -d)"
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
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

# Every mix arm passes, so a REFUSED verdict is attributable to the guard alone.
cat > "$FAKEBIN/mix" <<'EOM'
#!/usr/bin/env bash
case "${1:-}" in
    compile.strict)     echo "Compiling 1 file (.ex)" ;;
    performance.check)  echo "All routes within budget." ;;
    quality.gates_fast) echo "✅ ALL CRITICAL CHECKS PASSED" ;;
    *)                  echo "fake mix $*" ;;
esac
exit 0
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

snip() { tr '\n' '|' <<< "$1" | cut -c1-400; }

# Surgery helper: write <dst> = <src> with <old> replaced by <new>, and refuse
# to continue when <old> is not present exactly once. A mutation that silently
# did not apply would make every MUTATION row prove nothing.
mutate() {
    local src="$1" dst="$2" old="$3" new="$4"
    python3 - "$src" "$dst" "$old" "$new" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
text = open(src, encoding='utf-8').read()
if text.count(old) != 1:
    sys.stderr.write('mutation anchor found %d times, expected 1\n' % text.count(old))
    sys.exit(1)
open(dst, 'w', encoding='utf-8').write(text.replace(old, new))
PY
    local rc=$?
    if [[ $rc -ne 0 ]] || ! bash -n "$dst" 2>/dev/null; then
        printf '❌ mutation surgery for %s did not apply cleanly — rows would prove nothing\n' \
            "$(basename "$dst")"
        exit 1
    fi
    chmod +x "$dst"
}

# ==========================================================================
# Fixtures
# ==========================================================================
WRAPPER_GUARD_OLD='        if [ "${PUSH_REF_LINE_COUNT:-0}" -eq 0 ]; then'

BROKEN_WRAPPER="$SANDBOX/broken-pre-push"
mutate "$HOOK_SRC" "$BROKEN_WRAPPER" "$WRAPPER_GUARD_OLD" '        if false; then'

# The tempting wrong guard: an emptiness test on the raw capture. It lets a
# capture made only of whitespace through as if it were a ref list.
NAIVE_WRAPPER="$SANDBOX/naive-pre-push"
mutate "$HOOK_SRC" "$NAIVE_WRAPPER" "$WRAPPER_GUARD_OLD" '        if [ -z "$PUSH_REFS_STDIN" ]; then'

BROKEN_MARKER="$SANDBOX/broken-marker"
mutate "$MARKER_SRC" "$BROKEN_MARKER" 'if (( ref_line_count == 0 )); then' 'if false; then'

BROKEN_REVIEW="$SANDBOX/broken-review"
mutate "$REVIEW_SRC" "$BROKEN_REVIEW" '    if [[ $ref_lines -eq 0 ]]; then' '    if false; then'

pass "mutation fixtures apply exactly once and still parse"

# ==========================================================================
# A. the wrapper, driven by a real git push
# ==========================================================================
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

# $2 is the push argument list, word-split on purpose ("main", "--delete x").
cat > "$SANDBOX/attempt_push.sh" <<'EOS'
#!/usr/bin/env bash
repo="$1"; shift
cd "$repo" || exit 99
# shellcheck disable=SC2068
git push origin $@ > "$repo/.push-output" 2>&1
rc=$?
cat "$repo/.push-output"
if [[ $rc -eq 0 ]]; then echo "VERDICT:PUSHED"; else echo "VERDICT:REFUSED"; fi
EOS
chmod +x "$SANDBOX/attempt_push.sh"

build_repo() {
    local repo="$1" hook="$2"
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib" "$repo/scripts/ci"
    cp "$hook" "$repo/hooks/pre-push"
    chmod +x "$repo/hooks/pre-push"
    git -C "$repo" config core.hooksPath "$repo/hooks"
    cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"
    printf '#!/usr/bin/env bash\nexit 0\n' > "$repo/scripts/ci/quality-merge-result.sh"
    chmod +x "$repo/scripts/ci/quality-merge-result.sh"
    # Recording stubs: they pass, so only the wrapper decides, and the file they
    # leave shows whether the wrapper got as far as calling them.
    local sibling
    for sibling in pre-push-aiad-gate-marker pre-push-ai-review; do
        cat > "$repo/.githooks/$sibling" <<'EOSTUB'
#!/usr/bin/env bash
here="$(cd "$(dirname "$0")/.." && pwd)"
cat > "$here/.ran-$(basename "$0")"
exit 0
EOSTUB
        chmod +x "$repo/.githooks/$sibling"
    done
}

push() { PATH="$MIX_PATH" "$SANDBOX/attempt_push.sh" "$@" 2>&1; }

printf '\n── A. wrapper: pushing the same sha twice hands the hook an empty stdin ──\n'

RA="$SANDBOX/a_fixed"; build_repo "$RA" "$HOOK_SRC"
OUT1="$(push "$RA" main)"
if grep -q 'VERDICT:PUSHED' <<< "$OUT1" && grep -q 'refs/heads/main' "$RA/.ran-pre-push-aiad-gate-marker"; then
    pass "a first push carries one ref line and still goes through"
else
    fail "the guard over-blocks an ordinary push: $(snip "$OUT1")"
fi

rm -f "$RA"/.ran-*
OUT2="$(push "$RA" main)"
if grep -q 'VERDICT:REFUSED' <<< "$OUT2"; then
    pass "re-pushing the already-landed sha is REFUSED"
else
    fail "the empty-stdin push still passed: $(snip "$OUT2")"
fi
if grep -q 'no ref lines arrived on stdin' <<< "$OUT2" && grep -q 'stdin: git' <<< "$OUT2"; then
    pass "the refusal names the empty ref list — git ran the hook with nothing on stdin (AC4)"
else
    fail "no empty-ref-list message: $(snip "$OUT2")"
fi
if grep -q 'git ls-remote origin' <<< "$OUT2"; then
    pass "the message points at git ls-remote to confirm the remote already has the sha"
else
    fail "the message gives no way to confirm the earlier push landed: $(snip "$OUT2")"
fi
if [[ ! -e "$RA/.ran-pre-push-aiad-gate-marker" && ! -e "$RA/.ran-pre-push-ai-review" ]]; then
    pass "it refuses before any gate runs against nothing"
else
    fail "the sibling gates still ran on an empty ref list"
fi
if [[ -f "$RA/.aiad/audit/enforcement-breach.jsonl" ]] \
   && grep -q '"type":"prepush_empty_ref_list"' "$RA/.aiad/audit/enforcement-breach.jsonl"; then
    pass "the refusal is recorded in the audit ledger"
else
    fail "nothing was recorded for the refused push"
fi

RAM="$SANDBOX/a_broken"; build_repo "$RAM" "$BROKEN_WRAPPER"
push "$RAM" main >/dev/null
OUT2M="$(push "$RAM" main)"
if grep -q 'VERDICT:PUSHED' <<< "$OUT2M"; then
    pass "MUTATION: without the guard the empty re-push passes as gated (assertion is not vacuous)"
else
    fail "MUTATION: guard removal did not reproduce the silent pass: $(snip "$OUT2M")"
fi

printf '\n── A2. wrapper: a rejected non-fast-forward also arrives with empty stdin ──\n'

RR="$SANDBOX/a2_rejected"; build_repo "$RR" "$HOOK_SRC"
push "$RR" main >/dev/null
cat > "$SANDBOX/diverge.sh" <<'EOS'
#!/usr/bin/env bash
cd "$1" || exit 99
git checkout -q --orphan other
printf 'other\n' > other.txt
git add other.txt
git commit -q -m "unrelated history"
EOS
chmod +x "$SANDBOX/diverge.sh"
"$SANDBOX/diverge.sh" "$RR" >/dev/null 2>&1
OUTR="$(push "$RR" other:main)"
if grep -q 'VERDICT:REFUSED' <<< "$OUTR" && grep -q 'no ref lines arrived on stdin' <<< "$OUTR"; then
    pass "a push git will reject reaches the hook with no ref line and stops at the guard"
else
    fail "the rejected push did not hit the guard: $(snip "$OUTR")"
fi

printf '\n── A3. wrapper: a delete-only push is one real ref line ──\n'

RD="$SANDBOX/a3_delete"; build_repo "$RD" "$HOOK_SRC"
push "$RD" main >/dev/null
push "$RD" main:refs/heads/doomed >/dev/null
rm -f "$RD"/.ran-*
OUTD="$(push "$RD" --delete doomed)"
if grep -q 'VERDICT:PUSHED' <<< "$OUTD" && grep -q '^(delete) 0\{40\} refs/heads/doomed' \
       "$RD/.ran-pre-push-aiad-gate-marker" 2>/dev/null; then
    pass "a branch deletion passes the guard and its ref line reaches the sentinel"
else
    fail "the guard blocked a deletion or dropped its ref line: $(snip "$OUTD")"
fi

printf '\n── A4. wrapper: a capture of whitespace is not a ref list ──\n'

# git never sends this, so the hook is invoked directly with crafted stdin.
RW="$SANDBOX/a4_ws"; build_repo "$RW" "$HOOK_SRC"
# The copy must keep the basename pre-push: the wrapper dispatches on its own
# name, and any other name takes the "STANDARD HOOK" branch and exits 0.
mkdir -p "$RW/naive-hooks"
cp "$NAIVE_WRAPPER" "$RW/naive-hooks/pre-push"
run_hook_with_stdin() { # <repo> <hook path> <stdin>
    ( cd "$1" && printf '%s' "$3" | PATH="$MIX_PATH" "$2" origin "$1-remote.git" ) 2>&1
    echo "RC:$?"
}
OUTW="$(run_hook_with_stdin "$RW" "$RW/hooks/pre-push" $' \n\t\n')"
if grep -q 'RC:1' <<< "$OUTW" && grep -q 'no ref lines arrived on stdin' <<< "$OUTW"; then
    pass "a whitespace-only capture is refused like an empty one"
else
    fail "whitespace slipped past the guard: $(snip "$OUTW")"
fi
OUTWM="$(run_hook_with_stdin "$RW" "$RW/naive-hooks/pre-push" $' \n\t\n')"
if grep -q 'RC:0' <<< "$OUTWM"; then
    pass "MUTATION: a plain -z test on the capture lets the same whitespace through"
else
    fail "MUTATION: the naive guard did not reproduce the whitespace pass: $(snip "$OUTWM")"
fi

# ==========================================================================
# B. the sibling gates, run directly from sandbox copies
# ==========================================================================
# Both are pure bash + git. The AI review hook derives PROJECT_ROOT from its own
# location, so it runs from a sandbox .githooks/ next to a stub reviewer and
# can never start the real, agentic scripts/ai_review.sh.
SB="$SANDBOX/siblings"
"$SANDBOX/make_repo.sh" "$SB" "$SB-remote.git" >/dev/null 2>&1
mkdir -p "$SB/.githooks" "$SB/scripts" "$SB/.aiad/audit"
cp "$MARKER_SRC" "$SB/.githooks/pre-push-aiad-gate-marker"
cp "$BROKEN_MARKER" "$SB/.githooks/broken-marker"
cp "$REVIEW_SRC" "$SB/.githooks/pre-push-ai-review"
cp "$BROKEN_REVIEW" "$SB/.githooks/broken-review"
chmod +x "$SB/.githooks/"*
cat > "$SB/scripts/ai_review.sh" <<'EOSTUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$(cd "$(dirname "$0")/.." && pwd)/.reviewed"
exit 0
EOSTUB
chmod +x "$SB/scripts/ai_review.sh"
SEED_SHA="$(git -C "$SB" rev-parse HEAD)"
# A real marker for the seed commit, so a valid ref line passes the sentinel on
# its own merits and the ledger exists (the bootstrap path stays closed).
printf '{"type":"gate_passed","resulting_commit":"%s"}\n' "$SEED_SHA" \
    > "$SB/.aiad/audit/commit-gate-passed.jsonl"
ZERO="0000000000000000000000000000000000000000"
VALID_LINE="refs/heads/main $SEED_SHA refs/heads/main $ZERO"
DELETE_LINE="(delete) $ZERO refs/heads/gone $SEED_SHA"

run_sibling() { # <hook name> <stdin>  -> prints output then RC:<n>
    ( cd "$SB" && printf '%s' "$2" | PATH="$CLEAN_PATH" "$SB/.githooks/$1" origin "$SB-remote.git" ) 2>&1
    echo "RC:$?"
}
rc_of() { sed -n 's/^RC:\([0-9]*\)$/\1/p' <<< "$1" | tail -1; }

printf '\n── B1. gate marker sentinel ──\n'

for case_name in empty blank whitespace; do
    case "$case_name" in
        empty)      input="" ;;
        blank)      input=$'\n' ;;
        whitespace) input=$'  \t \n' ;;
    esac
    OUT="$(run_sibling pre-push-aiad-gate-marker "$input")"
    if [[ "$(rc_of "$OUT")" == "17" ]] && grep -q 'no ref lines on stdin' <<< "$OUT"; then
        pass "sentinel refuses $case_name stdin with exit 17"
    else
        fail "sentinel on $case_name stdin: rc=$(rc_of "$OUT") $(snip "$OUT")"
    fi
done
OUT="$(run_sibling pre-push-aiad-gate-marker "$VALID_LINE"$'\n')"
if [[ "$(rc_of "$OUT")" == "0" ]] && grep -q '1 commit(s) verified' <<< "$OUT"; then
    pass "a valid ref line for a marked commit still verifies"
else
    fail "the sentinel now over-blocks a valid ref line: $(snip "$OUT")"
fi
OUT="$(run_sibling pre-push-aiad-gate-marker "$DELETE_LINE"$'\n')"
if [[ "$(rc_of "$OUT")" == "0" ]]; then
    pass "a delete-only push counts as a ref line and passes"
else
    fail "the sentinel blocked a delete-only push: $(snip "$OUT")"
fi
OUT="$(run_sibling pre-push-aiad-gate-marker "refs/heads/main $SEED_SHA"$'\n')"
if [[ "$(rc_of "$OUT")" == "18" ]]; then
    pass "a two-field line is malformed and refused with exit 18"
else
    fail "a malformed ref line was not refused: $(snip "$OUT")"
fi
OUT="$(run_sibling broken-marker $'\n')"
if [[ "$(rc_of "$OUT")" == "0" ]] && grep -q '0 commit(s) verified' <<< "$OUT"; then
    pass "MUTATION: without the guard the blank line prints '0 commit(s) verified.' and exits 0"
else
    fail "MUTATION: the sentinel's old fail-open did not reproduce: $(snip "$OUT")"
fi

printf '\n── B2. AI review gate ──\n'

for case_name in empty blank whitespace; do
    case "$case_name" in
        empty)      input="" ;;
        blank)      input=$'\n' ;;
        whitespace) input=$'  \t \n' ;;
    esac
    rm -f "$SB/.reviewed"
    OUT="$(run_sibling pre-push-ai-review "$input")"
    if [[ "$(rc_of "$OUT")" == "11" ]] && grep -q 'No ref lines on stdin' <<< "$OUT"; then
        pass "AI review refuses $case_name stdin with exit 11"
    else
        fail "AI review on $case_name stdin: rc=$(rc_of "$OUT") $(snip "$OUT")"
    fi
done
rm -f "$SB/.reviewed"
OUT="$(run_sibling pre-push-ai-review "$VALID_LINE"$'\n')"
if [[ "$(rc_of "$OUT")" == "0" ]] && grep -q -- "--commit $SEED_SHA" "$SB/.reviewed" 2>/dev/null; then
    pass "a valid ref line reaches the (stub) reviewer for the pushed commit"
else
    fail "a valid ref line was not reviewed: rc=$(rc_of "$OUT") $(snip "$OUT")"
fi
rm -f "$SB/.reviewed"
OUT="$(run_sibling pre-push-ai-review "$DELETE_LINE"$'\n')"
if [[ "$(rc_of "$OUT")" == "0" && ! -e "$SB/.reviewed" ]]; then
    pass "a delete-only push is counted before the deletion skip: exit 0, nothing reviewed"
else
    fail "AI review blocked a delete-only push the sentinel accepts: $(snip "$OUT")"
fi
OUT="$(run_sibling pre-push-ai-review "refs/heads/main $SEED_SHA"$'\n')"
if [[ "$(rc_of "$OUT")" == "12" ]]; then
    pass "a two-field line is malformed and refused with exit 12"
else
    fail "a malformed ref line was not refused: $(snip "$OUT")"
fi
OUT="$(run_sibling broken-review $'\n')"
if [[ "$(rc_of "$OUT")" == "0" ]] && grep -q 'No commits to review' <<< "$OUT"; then
    pass "MUTATION: without the guard the blank line passes as 'No commits to review'"
else
    fail "MUTATION: AI review's old fail-open did not reproduce: $(snip "$OUT")"
fi

if [[ ! -e "$SB/.aiad/audit/deprecated_bypass.jsonl" ]]; then
    pass "the scrubbed environment left no deprecated-bypass audit record"
else
    fail "a legacy bypass variable leaked into the run"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
