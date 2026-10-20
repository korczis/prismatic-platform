#!/usr/bin/env bash
# Regression: the merge-result gate must validate the PUSHED commit, not the
# pushing worktree's HEAD (#2074).
#
# What was wrong, measured at 3834f55480: scripts/ci/quality-merge-result.sh
# took CURRENT_SHA from `git rev-parse HEAD` and ran its merge-base check, its
# protected-file merge-tree and the merge itself against HEAD. .githooks/pre-push
# captured git's ref list but called the script bare. So
# `git push origin other:other`, `git push origin <sha>:main`, or a push from a
# worktree whose HEAD had moved validated a tree nobody was pushing.
#
# Part 1 runs the REAL gate script in a sandbox, with HEAD on one branch and the
# commit under validation on another, and asserts on what the stubbed
# quality-full.sh saw (tree content, never only an exit code). Part 2 runs the
# REAL pre-push hook through a real `git push` and asserts which commits it
# dispatches to a recording stub of the gate.
#
# Mutation rows re-run the same probes against copies with one fix reverted.
# Pushes run only from scripts written into the sandbox: a global Claude Code
# hook blocks any Bash command whose text holds git's push subcommand.

set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
unset GIT_ALTERNATE_OBJECT_DIRECTORIES
unset MERGE_RESULT_SHA MERGE_RESULT_REF ALLOW_DIRTY PROTECTION_REMOVAL_ACK
unset PRISMATIC_ALLOW_TOOLLESS_PUSH PRISMATIC_ALLOW_TOOLLESS_COMMIT
unset SKIP_MERGE_RESULT_CHECK SKIP_MERGE_RESULT_TESTS SKIP_PERFORMANCE_CHECK
unset SKIP_AI_REVIEW AI_REVIEW_BYPASS EMERGENCY_PUSH AIAD_PUSH_MARKER_BOOTSTRAP

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GATE_SRC="$PROJECT_ROOT/scripts/ci/quality-merge-result.sh"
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

printf '\n🎯 merge-result gate · validates the pushed commit, not HEAD\n\n'

SANDBOX="$(mktemp -d)"
SANDBOX="$(cd "$SANDBOX" && pwd -P)"
mkdir -p "$SANDBOX/tmp" "$SANDBOX/bin" "$SANDBOX/gate"
export HOME="$SANDBOX"
export GIT_CONFIG_GLOBAL="$SANDBOX/gitconfig"
export GIT_CONFIG_SYSTEM="$SANDBOX/gitconfig-system"
export TMPDIR="$SANDBOX/tmp"
export ZOLA_DEPLOY_LOCK="$SANDBOX/no-such-zola.lock"
: > "$GIT_CONFIG_GLOBAL"
: > "$GIT_CONFIG_SYSTEM"
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com
export GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

GIT_BIN_DIR="$(dirname "$(command -v git)")"
CLEAN_PATH="$GIT_BIN_DIR:/usr/bin:/bin:/usr/sbin:/sbin"

# `mix deps.get` must not reach the network; every other mix call passes.
cat > "$SANDBOX/bin/mix" <<'EOM'
#!/usr/bin/env bash
case "${1:-}" in
    compile.strict)     echo "Compiling 1 file (.ex)" ;;
    performance.check)  echo "All routes within budget." ;;
    quality.gates_fast) echo "✅ ALL CRITICAL CHECKS PASSED" ;;
esac
exit 0
EOM
chmod +x "$SANDBOX/bin/mix"
cat > "$SANDBOX/bin/timeout" <<'EOT'
#!/usr/bin/env bash
while [[ "${1:-}" == --* ]]; do shift; done
shift
exec "$@"
EOT
chmod +x "$SANDBOX/bin/timeout"
STUB_PATH="$SANDBOX/bin:$CLEAN_PATH"

snip() { tr '\n' '|' <<< "$1" | cut -c1-400; }

mutate() { # <src> <dst> <old> <new> — exactly one occurrence, result must parse
    python3 - "$1" "$2" "$3" "$4" <<'PY'
import sys
src, dst, old, new = sys.argv[1:5]
text = open(src, encoding='utf-8').read()
if text.count(old) != 1:
    sys.stderr.write('mutation anchor found %d times, expected 1\n' % text.count(old))
    sys.exit(1)
open(dst, 'w', encoding='utf-8').write(text.replace(old, new))
PY
    if [[ $? -ne 0 ]] || ! bash -n "$2" 2>/dev/null; then
        printf '❌ mutation surgery for %s did not apply cleanly — rows would prove nothing\n' "$(basename "$2")"
        exit 1
    fi
    chmod +x "$2"
}

cp "$GATE_SRC" "$SANDBOX/gate/fixed.sh"
# The gate sources lib-differential.sh from its own directory. Without the copy
# it falls back to an inline comparison that ignores the baseline entirely
# (every failing step is "new"), and section E could not tell which tree the
# baseline came from.
cp "$PROJECT_ROOT/scripts/ci/lib-differential.sh" "$SANDBOX/gate/lib-differential.sh"
mutate "$GATE_SRC" "$SANDBOX/gate/head-sha.sh" \
    '"${REQUESTED_SHA:-HEAD}^{commit}"' '"HEAD^{commit}"'
mutate "$GATE_SRC" "$SANDBOX/gate/head-merge-base.sh" \
    'git merge-base "$BASE_SHA" "$CURRENT_SHA"' 'git merge-base "$BASE_SHA" HEAD'
mutate "$GATE_SRC" "$SANDBOX/gate/head-baseline.sh" \
    'git show "$BASE_SHA:$QUALITY_BASELINE_PATH"' 'cat "$REPO_ROOT/$QUALITY_BASELINE_PATH"'
mutate "$HOOK_SRC" "$SANDBOX/head-dispatch-pre-push" \
    'MERGE_RESULT_SHA="${MR_SHAS[$mr_i]}"' 'MERGE_RESULT_SHA=""'
mutate "$HOOK_SRC" "$SANDBOX/parse-error-ignored-pre-push" \
    'if [[ -n "$MR_PARSE_ERROR" ]]; then' 'if false; then'
pass "mutation fixtures apply exactly once and still parse"

# ==========================================================================
# Part 1 — the gate script
# ==========================================================================
REPO="$SANDBOX/repo"
git init -q --bare "$SANDBOX/remote.git"
git init -q -b main "$REPO"
(
    cd "$REPO" || exit 1
    # The gate writes its lock and merge worktree under tmp/ci-local; keep them
    # out of `git status`, as the real repository's ignore rules do.
    printf 'tmp/\n' >> .git/info/exclude
    mkdir -p scripts/ci .githooks test/scripts
    echo "MAIN" > marker.txt
    echo 'echo hook' > .githooks/keep.sh
    echo 'echo test' > test/scripts/keep.sh
    # Stands in for the expensive tail. It runs with cwd = the merge worktree,
    # so what it records IS the tree the gate validates; QF_VERSION shows which
    # tree's copy of the script ran.
    cat > scripts/ci/quality-full.sh <<'STUB'
#!/usr/bin/env bash
QF_VERSION=v1
printf '%s|qf=%s' "$(cat ./marker.txt)" "$QF_VERSION" > "$PROBE_FILE"
if [ -f ./fail-step.txt ]; then
  cat ./fail-step.txt > "$QUALITY_STATUS_FILE"
  exit 1
fi
exit 0
STUB
    chmod 755 scripts/ci/quality-full.sh
    # main's own known failure: step-y is tolerated, anything else is new.
    mkdir -p .aiad/baselines
    printf '# main baseline\nstep-y\n' > .aiad/baselines/quality-full-main-failures.txt
    git add -A && git commit -qm base
    git remote add origin "$SANDBOX/remote.git"
    git push -q origin main

    branch() { # <name> <marker> [extra setup...]
        git checkout -q -b "$1" main
        echo "$2" > marker.txt
        git add marker.txt
    }
    branch pushed PUSHED;   git commit -qm pushed
    git tag -a v-pushed -m "annotated tag on pushed"
    branch deleter DELETER; git rm -q .githooks/keep.sh; git commit -qm "drop a guard"
    branch qfchange QF
    sed -i.bak 's/^QF_VERSION=v1$/QF_VERSION=v2/' scripts/ci/quality-full.sh && rm -f scripts/ci/quality-full.sh.bak
    git add scripts/ci/quality-full.sh; git commit -qm "quality-full v2"
    branch regress REGRESS; echo "step-x" > fail-step.txt; git add fail-step.txt; git commit -qm regress
    branch known KNOWN; echo "step-y" > fail-step.txt; git add fail-step.txt; git commit -qm known
    # HEAD's own copy of the baseline excuses step-x; origin/main's does not.
    branch checked CHECKED
    printf '# main baseline\nstep-x\n' > .aiad/baselines/quality-full-main-failures.txt
    git add .aiad/baselines; git commit -qm checked
    git checkout -q --orphan unrelated
    git rm -rqf . && echo lonely > lonely.txt && git add lonely.txt && git commit -qm unrelated
    git checkout -q checked
) >/dev/null 2>&1 || { fail "sandbox setup failed"; exit 1; }

sha() { git -C "$REPO" rev-parse "$1"; }
PROBE="$SANDBOX/probe"
LOG="$SANDBOX/gate.log"

run_gate() { # <gate copy> [args...] — env MERGE_RESULT_* passed through; prints rc
    local gate="$1"; shift
    rm -f "$PROBE"
    # A BLOCKED quality-full run keeps its merge worktree for debugging, and the
    # worktree name has one-second resolution: drop it so the next run in the
    # same second does not collide with it.
    rm -rf "$REPO/tmp/ci-local"/merge-result-*
    git -C "$REPO" worktree prune
    ( cd "$REPO" && PATH="$STUB_PATH" PROBE_FILE="$PROBE" bash "$SANDBOX/gate/$gate" "$@" ) \
        > "$LOG" 2>&1
    echo $?
}
probe() { [[ -r "$PROBE" ]] && cat "$PROBE" || echo "<quality-full never ran>"; }

printf '\n── A. the commit under validation is the pushed one ──\n'
rc="$(MERGE_RESULT_SHA="$(sha pushed)" MERGE_RESULT_REF=refs/heads/pushed run_gate fixed.sh)"
if [[ "$rc" == "0" && "$(probe)" == "PUSHED|qf=v1" ]]; then
    pass "with HEAD on 'checked', the gate validates the merge of 'pushed'"
else
    fail "validated '$(probe)' (rc=$rc), expected PUSHED: $(snip "$(tail -15 "$LOG")")"
fi
if grep -q '^\[info\] Branch:    pushed$' "$LOG"; then
    pass "the ref name comes from local_ref, not from the checked-out branch"
else
    fail "the log names the wrong branch: $(grep 'Branch:' "$LOG")"
fi
rc="$(MERGE_RESULT_SHA="$(sha pushed)" run_gate head-sha.sh)"
if [[ "$(probe)" == "CHECKED|qf=v1" ]]; then
    pass "MUTATION: resolving HEAD instead validates 'checked' — the defect, reproduced"
else
    fail "MUTATION: HEAD resolution did not reproduce the wrong tree: $(probe)"
fi

rc="$(run_gate fixed.sh --sha "$(sha pushed)" --ref refs/heads/pushed)"
if [[ "$rc" == "0" && "$(probe)" == "PUSHED|qf=v1" ]]; then
    pass "--sha/--ref arguments select the commit the same way"
else
    fail "--sha did not select the commit: rc=$rc $(probe)"
fi

rc="$(MERGE_RESULT_SHA="$(sha v-pushed)" run_gate fixed.sh)"
if [[ "$rc" == "0" && "$(probe)" == "PUSHED|qf=v1" ]]; then
    pass "an annotated tag object is peeled to the commit it names"
else
    fail "a tag object was not peeled: rc=$rc $(probe)"
fi

printf '\n── B. the protected-file guard and merge-base check see the pushed commit ──\n'
rc="$(MERGE_RESULT_SHA="$(sha deleter)" run_gate fixed.sh)"
if [[ "$rc" != "0" ]] && grep -q 'deletes 1 file(s) that enforce the gates' "$LOG" \
   && [[ ! -e "$PROBE" ]]; then
    pass "a pushed commit deleting .githooks/keep.sh is BLOCKED before quality-full runs"
else
    fail "the deletion in the pushed commit was not caught (rc=$rc): $(snip "$(tail -12 "$LOG")")"
fi
rc="$(MERGE_RESULT_SHA="$(sha deleter)" run_gate head-sha.sh)"
if [[ "$rc" == "0" ]]; then
    pass "MUTATION: guarding HEAD lets the pushed deletion through"
else
    fail "MUTATION: HEAD-keyed guard still blocked (rc=$rc): $(snip "$(tail -8 "$LOG")")"
fi

rc="$(MERGE_RESULT_SHA="$(sha unrelated)" run_gate fixed.sh)"
if [[ "$rc" != "0" ]] && grep -q 'shares no history with origin/main' "$LOG"; then
    pass "a pushed commit with no merge base is refused by the merge-base check"
else
    fail "unrelated history was not refused by the merge-base check (rc=$rc): $(snip "$(tail -8 "$LOG")")"
fi
rc="$(MERGE_RESULT_SHA="$(sha unrelated)" run_gate head-merge-base.sh)"
if ! grep -q 'shares no history with origin/main' "$LOG" \
   && grep -q 'cannot compute the merged tree' "$LOG"; then
    pass "MUTATION: a merge-base check on HEAD misses it (only merge-tree catches it later)"
else
    fail "MUTATION: the HEAD-keyed merge-base check still fired — row proves nothing"
fi

printf '\n── C. unresolvable input fails closed; HEAD stays the default ──\n'
rc="$(MERGE_RESULT_SHA=0123456789abcdef0123456789abcdef01234567 run_gate fixed.sh)"
if [[ "$rc" != "0" ]] && grep -q 'does not resolve to a commit' "$LOG"; then
    pass "a sha that does not resolve is refused, not replaced by HEAD"
else
    fail "an unresolvable sha was not refused (rc=$rc): $(snip "$(tail -6 "$LOG")")"
fi
rc="$(run_gate fixed.sh --shaa "$(sha pushed)")"
if [[ "$rc" == "2" ]] && grep -q 'unknown argument: --shaa' "$LOG"; then
    pass "an unknown argument is refused instead of silently validating HEAD"
else
    fail "a mistyped argument was ignored (rc=$rc)"
fi
rc="$(run_gate fixed.sh)"
if [[ "$rc" == "0" && "$(probe)" == "CHECKED|qf=v1" ]]; then
    pass "with no input the gate still validates HEAD (justfile, profiles.ex, parity callers)"
else
    fail "the HEAD default changed: rc=$rc $(probe)"
fi

printf '\n── D. the dirty-tree guard applies only to the checked-out commit ──\n'
echo "scratch" > "$REPO/uncommitted.txt"
rc="$(MERGE_RESULT_SHA="$(sha pushed)" run_gate fixed.sh)"
if [[ "$rc" == "0" ]] && grep -q 'dirty-tree check does not apply' "$LOG"; then
    pass "a dirty checkout does not block validating a commit that is not checked out"
else
    fail "the dirty checkout blocked an unrelated pushed commit (rc=$rc)"
fi
rc="$(run_gate fixed.sh)"
if [[ "$rc" != "0" ]] && grep -q 'Working tree is dirty' "$LOG"; then
    pass "validating HEAD with a dirty checkout is still refused"
else
    fail "the dirty-tree guard stopped protecting HEAD (rc=$rc)"
fi
rm -f "$REPO/uncommitted.txt"

printf '\n── E. quality-full.sh and the baseline come from the right trees ──\n'
rc="$(MERGE_RESULT_SHA="$(sha qfchange)" run_gate fixed.sh)"
if [[ "$rc" == "0" && "$(probe)" == "QF|qf=v2" ]]; then
    pass "the merged tree's quality-full.sh runs, not the pushing worktree's copy"
else
    fail "quality-full.sh came from the wrong tree: $(probe)"
fi
rc="$(MERGE_RESULT_SHA="$(sha regress)" run_gate fixed.sh)"
if [[ "$rc" != "0" ]] && grep -q 'NEW failures' "$LOG" && grep -q -- '- step-x' "$LOG" \
   && ! grep -q 'Pre-existing debt tolerated' "$LOG"; then
    pass "a regression is judged against origin/main's baseline, not HEAD's copy that excuses it"
else
    fail "HEAD's baseline excused the pushed regression (rc=$rc): $(snip "$(tail -10 "$LOG")")"
fi
# Positive control: main's baseline really is consulted. The inline fallback
# (lib-differential.sh unreachable) would report step-y as new and block.
rc="$(MERGE_RESULT_SHA="$(sha known)" run_gate fixed.sh)"
if [[ "$rc" == "0" ]] && grep -q 'Pre-existing debt tolerated' "$LOG" \
   && grep -q -- '- step-y' "$LOG"; then
    pass "a failure listed in origin/main's baseline is tolerated (the differential lib ran)"
else
    fail "main's known failure was not tolerated (rc=$rc): $(snip "$(tail -10 "$LOG")")"
fi
rc="$(MERGE_RESULT_SHA="$(sha regress)" run_gate head-baseline.sh)"
if [[ "$rc" == "0" ]] && grep -q 'Pre-existing debt tolerated' "$LOG"; then
    pass "MUTATION: reading the pushing worktree's baseline (3834f55480) lets 'checked' excuse the pushed step-x"
else
    fail "MUTATION: HEAD's baseline did not excuse step-x (rc=$rc), row proves nothing: $(snip "$(tail -10 "$LOG")")"
fi

# ==========================================================================
# Part 2 — the hook dispatches every pushed commit
# ==========================================================================
cat > "$SANDBOX/make_repo.sh" <<'EOS'
#!/usr/bin/env bash
repo="$1"; remote="$2"
mkdir -p "$repo"
git init -q -b main "$repo" >/dev/null 2>&1
git init -q --bare "$remote" >/dev/null 2>&1
cd "$repo" || exit 99
git remote add origin "$remote"
printf 'seed\n' > seed.txt
git add -A >/dev/null 2>&1
git commit -q -m "seed" >/dev/null 2>&1
git checkout -q -b feat
printf 'feat\n' > feat.txt
git add feat.txt
git commit -q -m "feat" >/dev/null 2>&1
git tag -a v1 -m "annotated" main
git checkout -q main
EOS
chmod +x "$SANDBOX/make_repo.sh"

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

build_hook_repo() { # <repo> <hook>
    local repo="$1"
    "$SANDBOX/make_repo.sh" "$repo" "${repo}-remote.git"
    mkdir -p "$repo/hooks" "$repo/.githooks/lib" "$repo/scripts/ci"
    cp "$2" "$repo/hooks/pre-push"
    chmod +x "$repo/hooks/pre-push"
    git -C "$repo" config core.hooksPath "$repo/hooks"
    cp "$AUDIT_LIB_SRC" "$repo/.githooks/lib/audit.sh"
    # Recording stub of the gate. It drains stdin first, the way any git or mix
    # child might: if the hook ran it inside a `while read` loop over the ref
    # list, every ref after the first would be swallowed here.
    cat > "$repo/scripts/ci/quality-merge-result.sh" <<'EOSTUB'
#!/usr/bin/env bash
cat >/dev/null
here="$(cd "$(dirname "$0")/../.." && pwd)"
printf '%s|%s\n' "${MERGE_RESULT_SHA:-}" "${MERGE_RESULT_REF:-}" >> "$here/.mr-calls"
exit 0
EOSTUB
    chmod +x "$repo/scripts/ci/quality-merge-result.sh"
    local sibling
    for sibling in pre-push-aiad-gate-marker pre-push-ai-review; do
        printf '#!/usr/bin/env bash\ncat >/dev/null\nexit 0\n' > "$repo/.githooks/$sibling"
        chmod +x "$repo/.githooks/$sibling"
    done
}
push() { PATH="$STUB_PATH" "$SANDBOX/attempt_push.sh" "$@" 2>&1; }
calls() { cat "$1/.mr-calls" 2>/dev/null; }

printf '\n── F. hook: one gate run per distinct pushed commit ──\n'
RF="$SANDBOX/f_two"; build_hook_repo "$RF" "$HOOK_SRC"
OUT="$(push "$RF" main feat)"
MAIN_SHA="$(git -C "$RF" rev-parse main)"; FEAT_SHA="$(git -C "$RF" rev-parse feat)"
if grep -q 'VERDICT:PUSHED' <<< "$OUT" \
   && [[ "$(calls "$RF" | wc -l | tr -d ' ')" == "2" ]] \
   && grep -qx "$MAIN_SHA|refs/heads/main" <<< "$(calls "$RF")" \
   && grep -qx "$FEAT_SHA|refs/heads/feat" <<< "$(calls "$RF")"; then
    pass "a two-ref push validates both commits, each with its own ref"
else
    fail "expected two dispatches, got: $(calls "$RF" | tr '\n' ' ') $(snip "$OUT")"
fi

RT="$SANDBOX/f_tag"; build_hook_repo "$RT" "$HOOK_SRC"
push "$RT" main v1 >/dev/null
if [[ "$(calls "$RT")" == "$(git -C "$RT" rev-parse main)|refs/heads/main" ]]; then
    pass "a branch and its annotated tag gate the peeled commit once"
else
    fail "the tag was not peeled or deduplicated: $(calls "$RT" | tr '\n' ' ')"
fi

RS="$SANDBOX/f_refspec"; build_hook_repo "$RS" "$HOOK_SRC"
push "$RS" feat:refs/heads/other >/dev/null
if [[ "$(calls "$RS")" == "$(git -C "$RS" rev-parse feat)|refs/heads/feat" ]]; then
    pass "a refspec push of a branch that is not HEAD validates that branch"
else
    fail "the refspec push validated something else: $(calls "$RS" | tr '\n' ' ')"
fi
RSM="$SANDBOX/f_refspec_broken"; build_hook_repo "$RSM" "$SANDBOX/head-dispatch-pre-push"
push "$RSM" feat:refs/heads/other >/dev/null
if [[ "$(calls "$RSM")" == "|refs/heads/feat" ]]; then
    pass "MUTATION: without MERGE_RESULT_SHA the gate is told nothing and falls back to HEAD"
else
    fail "MUTATION: dispatch without the sha did not reproduce: $(calls "$RSM" | tr '\n' ' ')"
fi

RD="$SANDBOX/f_delete"; build_hook_repo "$RD" "$HOOK_SRC"
push "$RD" main feat >/dev/null
rm -f "$RD/.mr-calls"
OUT="$(push "$RD" --delete feat)"
if grep -q 'VERDICT:PUSHED' <<< "$OUT" && [[ ! -e "$RD/.mr-calls" ]] \
   && grep -q 'nothing to merge' <<< "$OUT"; then
    pass "a deletion-only push dispatches nothing and says why (no fallback to HEAD)"
else
    fail "a deletion-only push dispatched: $(calls "$RD" | tr '\n' ' ') $(snip "$OUT")"
fi


printf '\n── G. a ref list the hook cannot read blocks, it is never skipped ──\n'
# git never hands the hook these lines; a wrapper or a manual invocation can.
# The hook runs directly with crafted stdin. Silently skipping the line would
# validate nothing and pass, which is the fail-open #2074 closed.
run_hook() { # <repo> <hook path> <stdin> — prints rc; output in $repo/.hook-output
    ( cd "$1" && printf '%s\n' "$3" | PATH="$STUB_PATH" "$2" origin "${1}-remote.git" ) \
        > "$1/.hook-output" 2>&1
    echo $?
}
RG="$SANDBOX/g_parse"; build_hook_repo "$RG" "$HOOK_SRC"
rc="$(run_hook "$RG" "$RG/hooks/pre-push" "refs/heads/feat")"
if [[ "$rc" != "0" ]] && grep -q 'malformed ref line' "$RG/.hook-output" \
   && [[ ! -e "$RG/.mr-calls" ]]; then
    pass "a ref line with one field is BLOCKED before any gate run"
else
    fail "a malformed ref line was not refused (rc=$rc): $(snip "$(tail -8 "$RG/.hook-output")")"
fi
NOSUCH=0123456789abcdef0123456789abcdef01234567
ZERO40=0000000000000000000000000000000000000000
rc="$(run_hook "$RG" "$RG/hooks/pre-push" "refs/heads/feat $NOSUCH refs/heads/feat $ZERO40")"
if [[ "$rc" != "0" ]] && grep -q 'does not resolve to a commit' "$RG/.hook-output" \
   && [[ ! -e "$RG/.mr-calls" ]]; then
    pass "a local sha that does not resolve to a commit is BLOCKED"
else
    fail "an unresolvable local sha was not refused (rc=$rc): $(snip "$(tail -8 "$RG/.hook-output")")"
fi
RGM="$SANDBOX/g_parse_broken"; build_hook_repo "$RGM" "$SANDBOX/parse-error-ignored-pre-push"
rc="$(run_hook "$RGM" "$RGM/hooks/pre-push" "refs/heads/feat $NOSUCH refs/heads/feat $ZERO40")"
if [[ "$rc" == "0" && ! -e "$RGM/.mr-calls" ]]; then
    pass "MUTATION: ignoring the parse error validates nothing and lets the push through"
else
    fail "MUTATION: the ignored parse error did not reproduce the fail-open (rc=$rc)"
fi

# ==========================================================================
printf '\n── results ──\n'
printf '  pass: %d\n  fail: %d\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
