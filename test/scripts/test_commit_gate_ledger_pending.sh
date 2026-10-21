#!/usr/bin/env bash
#
# Regression suite for #2099: a gate pass is staged until its commit exists.
#
# Before the fix the pre-commit gate appended `"resulting_commit":"pending"` to
# the TRACKED ledger .aiad/audit/commit-gate-passed.jsonl. commit-msg (or a
# later pre-commit layer) could still refuse the commit, so every refused
# attempt left a row behind and dirtied the tree; the post-commit resolver gave
# up as soon as two pending rows were fresh; and the pre-push sentinel accepted
# any gate_passed row within ±30 min, so an abandoned attempt could authorise a
# different commit.
#
# Each scenario runs real `git commit` in a temp repo whose core.hooksPath is a
# MINIMAL hooks directory, never the repository's .githooks (whose pre-commit
# and commit-msg run mix tasks):
#   pre-commit   mirrors the skip rules of .githooks/pre-commit (merge/rebase in
#                progress, nothing staged; asserted below to still exist there),
#                then runs the REAL scripts/hooks/aiad-commit-gate.sh against a
#                stub reviewer, then an optional refusing "later layer";
#   commit-msg   refuses a subject over 72 characters, like .githooks/commit-msg
#                (the real hook is run at the 72/73 boundary to keep them equal);
#   post-commit  runs the REAL .githooks/post-commit-ai-review.
# The push side runs the REAL .githooks/pre-push-aiad-gate-marker.
#
# No mix, no network, no shared state: every repo, key and log lives under one
# mktemp directory that is removed on exit.

set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"

GATE="$PROJECT_ROOT/scripts/hooks/aiad-commit-gate.sh"
POST_COMMIT="$PROJECT_ROOT/.githooks/post-commit-ai-review"
MARKER="$PROJECT_ROOT/.githooks/pre-push-aiad-gate-marker"
REAL_PRE_COMMIT="$PROJECT_ROOT/.githooks/pre-commit"

for f in "$GATE" "$POST_COMMIT" "$MARKER" "$REAL_PRE_COMMIT"; do
  [[ -f "$f" ]] || { printf 'FATAL: missing %s\n' "$f" >&2; exit 2; }
done

# Nothing from the caller's environment may reach the hooks: an inherited git
# location would point every command at the caller's repository, and the
# AIAD/SKIP variables change what the gate and the sentinel do.
unset GIT_DIR GIT_INDEX_FILE GIT_WORK_TREE GIT_OBJECT_DIRECTORY GIT_REFLOG_ACTION
unset AIAD_ALLOW_COMMIT_OVERRIDE AIAD_NO_VERIFY_SUSPECTED AIAD_PUSH_MARKER_BOOTSTRAP
unset AIAD_REVIEWER_BIN AIAD_REVIEW_NO_CACHE AIAD_GATE_AI_TIMEOUT AIAD_GATE_AI_ATTEMPT_TIMEOUT
unset AIAD_PUSH_MARKER_WINDOW_S LATER_LAYER_REFUSES
while IFS='=' read -r name _; do
  [[ "$name" == SKIP_* ]] && unset "$name"
done < <(env)

SANDBOX="$(mktemp -d -t gate-ledger-pending.XXXXXX)"
trap 'rm -rf "$SANDBOX"' EXIT
export AIAD_REVIEW_HMAC_KEY_FILE="$SANDBOX/hmac-key"
export AIAD_GATE_DOCTRINE=skip
export GIT_CONFIG_NOSYSTEM=1
export HOME="$SANDBOX/home"
mkdir -p "$HOME"

failures=0
passes=0
pass() { passes=$((passes + 1)); printf '  ✅ %s\n' "$1"; }
fail() { failures=$((failures + 1)); printf '  ❌ %s\n' "$1" >&2; }

ZERO=0000000000000000000000000000000000000000

# --------------------------------------------------------------------------
# The mirrored skip rules must still be the real pre-commit's rules, or this
# suite would test a pre-commit that no longer exists.
# --------------------------------------------------------------------------
printf '\n== fixture: mirrored pre-commit skip rules still exist in .githooks/pre-commit ==\n'
if grep -qF 'git rev-parse --git-path MERGE_HEAD' "$REAL_PRE_COMMIT" \
  && grep -qF 'git rev-parse --git-path REBASE_HEAD' "$REAL_PRE_COMMIT" \
  && grep -qF 'STAGED_FILES=$(git diff --cached --name-only)' "$REAL_PRE_COMMIT" \
  && grep -qF '.githooks/pre-commit.d/03-ai-review-gate' "$REAL_PRE_COMMIT"; then
  pass "merge/rebase skip, nothing-staged skip and the gate dispatch are all present"
else
  fail "the real pre-commit no longer has the skip rules this suite mirrors; update the fixture"
fi

# --------------------------------------------------------------------------
# Minimal hooks directory, shared by every scenario repo.
# --------------------------------------------------------------------------
HOOKS="$SANDBOX/hooks"
mkdir -p "$HOOKS"
cat > "$HOOKS/pre-commit" <<EOF
#!/usr/bin/env bash
# Mirrors .githooks/pre-commit: skip on merge/rebase, skip when nothing is staged.
if [ -f "\$(git rev-parse --git-path MERGE_HEAD)" ] || [ -f "\$(git rev-parse --git-path REBASE_HEAD)" ]; then
  exit 0
fi
[ -n "\$(git diff --cached --name-only)" ] || exit 0
"$GATE" pre-commit || exit 1
if [ -n "\${LATER_LAYER_REFUSES:-}" ]; then
  echo "later pre-commit layer: refused" >&2
  exit 1
fi
exit 0
EOF
cat > "$HOOKS/commit-msg" <<'EOF'
#!/usr/bin/env bash
subject="$(head -n1 "$1")"
if [ "${#subject}" -gt 72 ]; then
  echo "commit-msg: subject is ${#subject} characters (max 72)" >&2
  exit 1
fi
exit 0
EOF
cat > "$HOOKS/post-commit" <<EOF
#!/usr/bin/env bash
exec "$POST_COMMIT"
EOF
chmod +x "$HOOKS"/*

# new_repo <name>: repo with a stub reviewer, one base commit made with plumbing
# (no hooks), and refs/remotes/origin/main at that base so the push scope is
# exactly what the scenario adds.
new_repo() {
  local d="$SANDBOX/$1"
  mkdir -p "$d"
  git -C "$d" init -q -b main
  git -C "$d" config user.email test@example.invalid
  git -C "$d" config user.name 'Gate Ledger Test'
  git -C "$d" config commit.gpgsign false
  git -C "$d" config core.hooksPath "$HOOKS"
  git -C "$d" config remote.origin.url 'file:///dev/null/fake-remote.git'
  mkdir -p "$d/scripts" "$d/.aiad/audit"
  cat > "$d/scripts/ai_review.sh" <<'EOS'
#!/usr/bin/env bash
if [ "${1:-}" = "--print-model" ]; then echo stub-model; exit 0; fi
exit 0
EOS
  chmod +x "$d/scripts/ai_review.sh"
  if [[ "${2:-}" != "empty" ]]; then
    printf 'base\n' > "$d/a.txt"
    git -C "$d" add a.txt
    local tree base
    tree="$(git -C "$d" write-tree)"
    base="$(printf 'base\n' | git -C "$d" commit-tree "$tree")"
    git -C "$d" update-ref refs/heads/main "$base"
    git -C "$d" update-ref refs/remotes/origin/main "$base"
  fi
  printf '%s' "$d"
}

ledger()   { printf '%s/.aiad/audit/commit-gate-passed.jsonl' "$1"; }
breaches() { printf '%s/.aiad/audit/enforcement-breach.jsonl' "$1"; }
pending()  { git -C "$1" rev-parse --path-format=absolute --git-path aiad/gate-pending.jsonl; }
count_gate_passed() { # <file>
  if [[ -f "$1" ]]; then grep -c '"type":"gate_passed"' "$1"; else echo 0; fi
}
count_lines() { if [[ -f "$1" ]]; then grep -c . "$1"; else echo 0; fi; }

# do_commit <repo> <args...>: real `git commit` through the minimal hooks.
# Combined hook output goes to $SANDBOX/commit.log; returns git's exit code.
do_commit() {
  local repo="$1"; shift
  git -C "$repo" commit -q "$@" > "$SANDBOX/commit.log" 2>&1
}

# push_check <repo> <sha>: run the real sentinel for a push of <sha> to main.
# Output in $SANDBOX/push.log; returns the sentinel's exit code.
push_check() {
  local repo="$1" sha="$2" remote_sha
  remote_sha="$(git -C "$repo" rev-parse --verify -q refs/remotes/origin/main 2>/dev/null)" \
    || remote_sha="$ZERO"
  printf 'refs/heads/main %s refs/heads/main %s\n' "$sha" "$remote_sha" \
    | (cd "$repo" && "$MARKER" origin 'file:///dev/null/fake-remote.git') > "$SANDBOX/push.log" 2>&1
}

# expect_refused <repo> <sha> <label>: the sentinel must refuse the push with
# rc=16 (missing marker) AND list <sha> as the commit without one. Any other
# non-zero exit (a crash under set -u, a malformed-line 18, an empty-stdin 17)
# is a failure of the case, not the refusal it is meant to prove.
expect_refused() {
  local repo="$1" sha="$2" label="$3" rc=0
  push_check "$repo" "$sha" || rc=$?
  if [[ "$rc" == "16" ]] && grep -qF -- "  - $sha " "$SANDBOX/push.log"; then
    pass "$label (rc=16, names the commit)"
  elif [[ "$rc" == "0" ]]; then
    fail "$label: the push was ACCEPTED"
  else
    fail "$label: rc=$rc, expected 16 naming $sha: $(cat "$SANDBOX/push.log")"
  fi
}

# plumbing_commit <repo> <file> <content> <msg>: a commit that ran no hook at
# all (what `--no-verify` produces), returned on stdout; HEAD moves to it.
plumbing_commit() {
  local repo="$1" tree parent sha
  printf '%s\n' "$3" > "$repo/$2"
  git -C "$repo" add "$2"
  tree="$(git -C "$repo" write-tree)"
  parent="$(git -C "$repo" rev-parse HEAD)"
  sha="$(printf '%s\n' "$4" | git -C "$repo" commit-tree "$tree" -p "$parent")"
  git -C "$repo" update-ref HEAD "$sha"
  printf '%s' "$sha"
}

iso_ago() { # <seconds ago> -> ISO-8601 UTC
  local e=$(( $(date -u +%s) - $1 ))
  date -u -r "$e" +%Y-%m-%dT%H:%M:%SZ 2>/dev/null || date -u -d "@$e" +%Y-%m-%dT%H:%M:%SZ
}

# record_line <ts> <parent> <resulting> <tree>: a gate_passed row in the
# producer's exact format.
record_line() {
  printf '{"ts":"%s","type":"gate_passed","parent_at_gate_time":"%s","resulting_commit":"%s","staged_for_commit":"%s","branch":"main","user":"t","hostname":"h","diff_sha":"","tree_sha":"%s"}\n' \
    "$1" "$2" "$3" "$2" "$4"
}

LONG_SUBJECT="feat(gate): this subject line is deliberately longer than seventy-two characters"

# --------------------------------------------------------------------------
# The commit-msg stub stands in for .githooks/commit-msg in scenarios 1-2. It
# must still refuse exactly what the real hook refuses on length, or those
# scenarios test a rule the repository no longer has (#2132). Both hooks judge
# a conventional subject of 72 and of 73 characters; the real one runs from its
# own directory (it calls pre-commit.d/46-team-no-bypass-check beside itself)
# against a scratch repository, so nothing it logs lands in this checkout.
# --------------------------------------------------------------------------
printf '\n== fixture: the commit-msg stub agrees with .githooks/commit-msg on subject length ==\n'
REAL_COMMIT_MSG="$PROJECT_ROOT/.githooks/commit-msg"
SUBJECT_72="feat(gate): $(printf 'x%.0s' $(seq 1 60))"
SUBJECT_73="${SUBJECT_72}y"
MSG_REPO="$(new_repo commit-msg-drift)"
# commit_msg_verdict <hook> <subject>: "accept" or "refuse", from the hook's exit.
commit_msg_verdict() {
  local hook="$1" subject="$2" msg="$SANDBOX/drift-msg.txt"
  printf '%s\n\nRefs: #2132\n' "$subject" > "$msg"
  if (cd "$MSG_REPO" && "$hook" "$msg") > "$SANDBOX/drift.log" 2>&1; then
    echo accept
  else
    echo refuse
  fi
}
# stub_agrees <real hook>: 0 when the stub and <real hook> give the same verdict
# on both subjects, and the 73-character one is refused for its length.
stub_agrees() {
  local real="$1" s r
  for s in "$SUBJECT_72" "$SUBJECT_73"; do
    r="$(commit_msg_verdict "$real" "$s")"
    cp "$SANDBOX/drift.log" "$SANDBOX/drift-real.log"
    if [[ "$s" == "$SUBJECT_73" ]]; then
      grep -q 'COMMIT MESSAGE TOO LONG' "$SANDBOX/drift-real.log" || return 1
    fi
    [[ "$r" == "$(commit_msg_verdict "$HOOKS/commit-msg" "$s")" ]] || return 1
  done
}
if [[ "${#SUBJECT_72}" == "72" && "${#SUBJECT_73}" == "73" ]] \
  && [[ "$(commit_msg_verdict "$HOOKS/commit-msg" "$SUBJECT_72")" == "accept" ]] \
  && [[ "$(commit_msg_verdict "$HOOKS/commit-msg" "$SUBJECT_73")" == "refuse" ]]; then
  pass "the stub accepts a 72-character subject and refuses a 73-character one"
else
  fail "the stub's own boundary moved; it no longer refuses only subjects over 72 characters"
fi
if stub_agrees "$REAL_COMMIT_MSG"; then
  pass "the real commit-msg gives the same verdicts at 72 and 73 characters"
else
  fail "the real commit-msg disagrees with the stub at the 72/73 boundary: $(tail -5 "$SANDBOX/drift-real.log")"
fi
# Positive control: a real hook whose limit moved to 80 must be caught.
DRIFTED="$SANDBOX/drifted-hooks"
mkdir -p "$DRIFTED/pre-commit.d"
cp "$PROJECT_ROOT/.githooks/pre-commit.d/46-team-no-bypass-check" "$DRIFTED/pre-commit.d/"
sed 's/if \[ "\$FIRST_LINE_LEN" -gt 72 \]; then/if [ "$FIRST_LINE_LEN" -gt 80 ]; then/' \
  "$REAL_COMMIT_MSG" > "$DRIFTED/commit-msg"
chmod +x "$DRIFTED/commit-msg" "$DRIFTED/pre-commit.d/46-team-no-bypass-check"
if cmp -s "$REAL_COMMIT_MSG" "$DRIFTED/commit-msg"; then
  fail "positive control: the length check of .githooks/commit-msg has a shape this surgery no longer finds"
elif stub_agrees "$DRIFTED/commit-msg"; then
  fail "positive control: a commit-msg that allows 80 characters was not told apart from the stub"
else
  pass "positive control: a commit-msg whose limit drifted to 80 is caught"
fi

# --------------------------------------------------------------------------
printf '\n== 1. commit-msg refuses after the gate passed: nothing reaches the ledger ==\n'
R1="$(new_repo r1)"
printf 'one\n' >> "$R1/a.txt"; git -C "$R1" add a.txt
head_before="$(git -C "$R1" rev-parse HEAD)"
staged_tree="$(git -C "$R1" write-tree)"
if do_commit "$R1" -m "$LONG_SUBJECT"; then
  fail "fixture: commit-msg did not refuse an ${#LONG_SUBJECT}-char subject"
else
  pass "commit-msg refused the over-long subject"
fi
[[ "$(git -C "$R1" rev-parse HEAD)" == "$head_before" ]] \
  && pass "no commit was created" || fail "a commit was created despite the refusal"
n="$(count_gate_passed "$(ledger "$R1")")"
[[ "$n" == "0" ]] && pass "the tracked ledger holds no gate_passed row for the refused attempt" \
  || fail "the refused attempt left $n gate_passed row(s) in the tracked ledger"
if grep -qF "\"tree_sha\":\"$staged_tree\"" "$(pending "$R1")" 2>/dev/null \
  && grep -qF '"resulting_commit":"pending"' "$(pending "$R1")"; then
  pass "the pass is staged in the git directory, tied to the staged tree"
else
  fail "no staged record for tree $staged_tree in $(pending "$R1")"
fi

printf '\n== 2. the retried commit promotes exactly one row, bound to HEAD ==\n'
if do_commit "$R1" -m "feat(gate): short subject"; then
  pass "the retried commit succeeded"
else
  fail "the retried commit failed: $(tail -5 "$SANDBOX/commit.log")"
fi
head_sha="$(git -C "$R1" rev-parse HEAD)"
head_tree="$(git -C "$R1" rev-parse 'HEAD^{tree}')"
n="$(count_gate_passed "$(ledger "$R1")")"
[[ "$n" == "1" ]] && pass "exactly one gate_passed row in the ledger" \
  || fail "expected 1 gate_passed row, found $n"
row="$(grep '"type":"gate_passed"' "$(ledger "$R1")" 2>/dev/null | tail -1)"
[[ "$row" == *"\"resulting_commit\":\"$head_sha\""* ]] \
  && pass "resulting_commit is the new HEAD" || fail "row does not name HEAD: $row"
[[ "$row" == *"\"tree_sha\":\"$head_tree\""* ]] \
  && pass "tree_sha is HEAD^{tree}" || fail "row tree is not HEAD^{tree}: $row"
n="$(count_gate_passed "$(pending "$R1")")"
[[ "$n" == "0" ]] && pass "both staged attempts for this commit were removed" \
  || fail "$n staged record(s) left behind for a promoted commit"
[[ "$(count_lines "$(breaches "$R1")")" == "0" ]] \
  && pass "no enforcement breach recorded" || fail "a breach was recorded for a gated commit"
if push_check "$R1" "$head_sha"; then
  pass "pre-push accepts the promoted commit"
else
  fail "pre-push refused the promoted commit: $(cat "$SANDBOX/push.log")"
fi

# --------------------------------------------------------------------------
printf '\n== 3. a later pre-commit layer refuses after the gate passed ==\n'
R3="$(new_repo r3)"
printf 'three\n' >> "$R3/a.txt"; git -C "$R3" add a.txt
if LATER_LAYER_REFUSES=1 do_commit "$R3" -m "feat: refused by a later layer"; then
  fail "fixture: the later layer did not refuse"
else
  pass "the later pre-commit layer refused"
fi
n="$(count_gate_passed "$(ledger "$R3")")"
[[ "$n" == "0" ]] && pass "no ledger row for a commit a later layer refused" \
  || fail "the refused attempt left $n ledger row(s)"
[[ "$(count_gate_passed "$(pending "$R3")")" == "1" ]] \
  && pass "the pass stays staged only" || fail "expected exactly one staged record"

# --------------------------------------------------------------------------
printf '\n== 4. an abandoned record never authorises a different commit ==\n'
R4="$(new_repo r4)"
base4="$(git -C "$R4" rev-parse HEAD)"
base_tree4="$(git -C "$R4" rev-parse 'HEAD^{tree}')"
x4="$(plumbing_commit "$R4" a.txt 'unreviewed' 'feat: never gated')"
# Current-format pending row, timed NOW (inside the old ±30 min window), for a
# different tree: what a commit-msg refusal used to leave in the ledger.
record_line "$(iso_ago 60)" "$base4" pending "$base_tree4" > "$(ledger "$R4")"
expect_refused "$R4" "$x4" "an abandoned pending ledger row matched only by time is not evidence"
mkdir -p "$(dirname "$(pending "$R4")")"
record_line "$(iso_ago 60)" "$base4" pending "$base_tree4" > "$(pending "$R4")"
expect_refused "$R4" "$x4" "an abandoned staged record for another tree does not authorise it"

# --------------------------------------------------------------------------
printf '\n== 5. cut-over: pending rows written before #2099 still authorise their commit ==\n'
R5="$(new_repo r5)"
base5="$(git -C "$R5" rev-parse HEAD)"
x5="$(plumbing_commit "$R5" a.txt 'gated before the fix' 'feat: in-flight')"
tree5="$(git -C "$R5" rev-parse "${x5}^{tree}")"
# Three days old: far outside the time window, so only the tree binding can match.
record_line "$(iso_ago 259200)" "$base5" pending "$tree5" > "$(ledger "$R5")"
if push_check "$R5" "$x5"; then
  pass "a pending row with the commit's tree and parent authorises it"
else
  fail "an in-flight commit with a matching pending row became unpushable: $(cat "$SANDBOX/push.log")"
fi
record_line "$(iso_ago 259200)" "${base5}-override" pending "$tree5" > "$(ledger "$R5")"
if push_check "$R5" "$x5"; then
  pass "an override row (parent labelled <sha>-override) binds the same way"
else
  fail "an override row did not bind: $(cat "$SANDBOX/push.log")"
fi
# An unrelated parent: a root commit with the same tree, outside x5's history.
unrelated5="$(printf 'unrelated\n' | git -C "$R5" commit-tree "$tree5")"
record_line "$(iso_ago 259200)" "$unrelated5" pending "$tree5" > "$(ledger "$R5")"
expect_refused "$R5" "$x5" "same tree, unrelated parent: refused"

printf '\n== 5b. amend shape: a reviewed delta never vouches for an ungated amended commit ==\n'
# p5 was made with no gate at all. A gate pass taken with HEAD = p5 reviewed
# only the delta on top of p5. A commit with that tree on p5's parent has the
# shape of `commit --amend` of p5, but carries p5's unreviewed content too.
R5B="$(new_repo r5b)"
base5b="$(git -C "$R5B" rev-parse HEAD)"
p5="$(plumbing_commit "$R5B" a.txt 'ungated content' 'feat: never gated')"
printf 'delta\n' > "$R5B/d.txt"; git -C "$R5B" add d.txt
tree5b="$(git -C "$R5B" write-tree)"
c5="$(printf 'feat: amend-shaped\n' | git -C "$R5B" commit-tree "$tree5b" -p "$base5b")"
mkdir -p "$(dirname "$(pending "$R5B")")"
record_line "$(iso_ago 30)" "$p5" pending "$tree5b" > "$(pending "$R5B")"
expect_refused "$R5B" "$c5" "amend shape over an ungated, unpushed commit: refused"
# Positive control: once p5 has a pass of its own, the same record binds.
record_line "$(iso_ago 60)" "$base5b" "$p5" "$(git -C "$R5B" rev-parse "${p5}^{tree}")" \
  > "$(ledger "$R5B")"
if push_check "$R5B" "$c5"; then
  pass "with the amended commit gated, the amend-shaped commit binds"
else
  fail "a genuine amend of a gated commit was refused: $(cat "$SANDBOX/push.log")"
fi

printf '\n== 5c. amend with content of an --allow-empty commit: gated, promoted, pushable ==\n'
# The empty commit never ran the gate (nothing staged), so it carries no pass;
# it adds no content either, so the delta the gate reviews on top of it is the
# whole content of the amended commit over its parent.
R5C="$(new_repo r5c)"
do_commit "$R5C" --allow-empty -m "chore: wip" \
  || fail "fixture empty commit failed: $(tail -5 "$SANDBOX/commit.log")"
printf 'real content\n' > "$R5C/f.txt"; git -C "$R5C" add f.txt
if do_commit "$R5C" --amend -m "feat: f"; then
  pass "the content amend of the empty commit succeeded"
else
  fail "the content amend failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x5c="$(git -C "$R5C" rev-parse HEAD)"
[[ "$(count_lines "$(breaches "$R5C")")" == "0" ]] \
  && pass "no breach: the amended empty commit adds no content of its own" \
  || fail "an amend of an empty commit was recorded as a breach: $(cat "$SANDBOX/commit.log")"
grep -qF "\"resulting_commit\":\"$x5c\"" "$(ledger "$R5C")" 2>/dev/null \
  && pass "the amend's record was promoted" || fail "the amend of an empty commit was not promoted"
push_check "$R5C" "$x5c" && pass "pre-push accepts it" \
  || fail "the amend of an empty commit is unpushable: $(cat "$SANDBOX/push.log")"

printf '\n== 5d. amend of a commit already on the remote, gated in another checkout ==\n'
# p5d reached origin from another worktree or clone; its promoted ledger row
# lives there, not here. Its content already left this checkout, so the
# delta reviewed here on top of it binds the amend.
R5D="$(new_repo r5d)"
p5d="$(plumbing_commit "$R5D" a.txt 'pushed elsewhere' 'feat: gated in another checkout')"
git -C "$R5D" update-ref refs/remotes/origin/main "$p5d"
printf 'fix\n' > "$R5D/g.txt"; git -C "$R5D" add g.txt
if do_commit "$R5D" --amend -m "feat: gated in another checkout, fixed"; then
  pass "the amend succeeded"
else
  fail "the amend failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x5d="$(git -C "$R5D" rev-parse HEAD)"
[[ "$(count_lines "$(breaches "$R5D")")" == "0" ]] \
  && pass "no breach: the amended commit is reachable from a remote-tracking ref" \
  || fail "an amend of a pushed commit was recorded as a breach: $(cat "$SANDBOX/commit.log")"
# A force-push replaces origin/main; the scope is what x5d adds over the base.
git -C "$R5D" update-ref refs/remotes/origin/main "$(git -C "$R5D" rev-parse "${p5d}^")"
git -C "$R5D" update-ref refs/remotes/origin/old "$p5d"
push_check "$R5D" "$x5d" && pass "pre-push accepts the amend for a force-push" \
  || fail "the amend of a pushed commit is unpushable: $(cat "$SANDBOX/push.log")"
# Negative control: the same amend once the amended commit is on no remote ref.
git -C "$R5D" update-ref -d refs/remotes/origin/old
: > "$(ledger "$R5D")"
expect_refused "$R5D" "$x5d" "the same amend with the amended commit on no remote ref and no record"

# --------------------------------------------------------------------------
printf '\n== 6. staged records cover a push before (or after a failed) promotion ==\n'
R6="$(new_repo r6)"
base6="$(git -C "$R6" rev-parse HEAD)"
x6="$(plumbing_commit "$R6" a.txt 'staged only' 'feat: not yet promoted')"
tree6="$(git -C "$R6" rev-parse "${x6}^{tree}")"
mkdir -p "$(dirname "$(pending "$R6")")"
record_line "$(iso_ago 30)" "$base6" pending "$tree6" > "$(pending "$R6")"
if push_check "$R6" "$x6"; then
  pass "a fresh staged record with the commit's tree and parent authorises it"
else
  fail "a matching staged record was not accepted: $(cat "$SANDBOX/push.log")"
fi
record_line "$(iso_ago 691200)" "$base6" pending "$tree6" > "$(pending "$R6")"
expect_refused "$R6" "$x6" "a staged record past the TTL does not count"

# --------------------------------------------------------------------------
printf '\n== 7. lock timeout is not a breach; the record stays staged ==\n'
R7="$(new_repo r7)"
printf 'seven\n' >> "$R7/a.txt"; git -C "$R7" add a.txt
lock7="$(pending "$R7").lock"
# The gate waits up to 5s for this lock before appending without it; the
# post-commit hook waits up to 5s and then defers. Both are exercised.
mkdir -p "$lock7"
if do_commit "$R7" -m "feat: committed while the lock is held"; then
  pass "the commit succeeded while the lock was held"
else
  fail "the commit failed under a held lock: $(tail -5 "$SANDBOX/commit.log")"
fi
rmdir "$lock7"
x7="$(git -C "$R7" rev-parse HEAD)"
[[ "$(count_lines "$(breaches "$R7")")" == "0" ]] \
  && pass "no breach recorded for a lock timeout" || fail "a lock timeout was recorded as a breach"
[[ "$(count_gate_passed "$(ledger "$R7")")" == "0" ]] \
  && pass "nothing promoted while the lock was held" || fail "promotion ignored the held lock"
grep -q 'deferred' "$SANDBOX/commit.log" \
  && pass "post-commit says the promotion was deferred" || fail "no deferral message: $(cat "$SANDBOX/commit.log")"
if push_check "$R7" "$x7"; then
  pass "pre-push accepts it through the staged record"
else
  fail "the deferred commit is unpushable: $(cat "$SANDBOX/push.log")"
fi

# --------------------------------------------------------------------------
printf '\n== 7b. the next post-commit retries a promotion the lock deferred ==\n'
# Before #2132 a deferred record stayed staged until the TTL sweep dropped it,
# and from then on the commit was unpushable: the tracked ledger never got it.
tree7="$(git -C "$R7" rev-parse "${x7}^{tree}")"
printf 'seven b\n' >> "$R7/a.txt"; git -C "$R7" add a.txt
if do_commit "$R7" -m "feat: the commit after a deferred promotion"; then
  pass "the next commit succeeded"
else
  fail "the next commit failed: $(tail -5 "$SANDBOX/commit.log")"
fi
y7="$(git -C "$R7" rev-parse HEAD)"
row7="$(grep -F "\"resulting_commit\":\"$x7\"" "$(ledger "$R7")" 2>/dev/null || true)"
[[ -n "$row7" && "$row7" == *"\"tree_sha\":\"$tree7\""* ]] \
  && pass "the deferred commit was promoted, bound to its own tree" \
  || fail "the deferred commit $x7 is still missing from the ledger"
grep -qF "\"resulting_commit\":\"$y7\"" "$(ledger "$R7")" 2>/dev/null \
  && pass "the new commit was promoted as usual" || fail "the new commit was not promoted"
[[ "$(count_gate_passed "$(ledger "$R7")")" == "2" ]] \
  && pass "exactly two ledger rows, one per commit" \
  || fail "expected 2 ledger rows, found $(count_gate_passed "$(ledger "$R7")")"
[[ "$(count_gate_passed "$(pending "$R7")")" == "0" ]] \
  && pass "no staged record is left for either commit" \
  || fail "$(count_gate_passed "$(pending "$R7")") staged record(s) left behind"
[[ "$(count_lines "$(breaches "$R7")")" == "0" ]] \
  && pass "no breach recorded" || fail "a breach was recorded: $(cat "$(breaches "$R7")")"
grep -q "promoted the deferred record of $x7" "$SANDBOX/commit.log" \
  && pass "post-commit names the retried promotion" \
  || fail "no retry message: $(cat "$SANDBOX/commit.log")"

# --------------------------------------------------------------------------
printf '\n== 7c. a deferred commit that reaches the branch as a merge parent ==\n'
# `git merge` runs no post-commit, and the deferred commit is the merge's second
# parent: a first-parent-only retry never reached it, so its record expired.
R7C="$(new_repo r7c)"
git -C "$R7C" checkout -q -b topic
printf 'topic\n' > "$R7C/t.txt"; git -C "$R7C" add t.txt
lock7c="$(pending "$R7C").lock"
mkdir -p "$lock7c"
do_commit "$R7C" -m "feat: topic commit while the lock is held" \
  || fail "fixture topic commit failed: $(tail -5 "$SANDBOX/commit.log")"
rmdir "$lock7c"
x7c="$(git -C "$R7C" rev-parse HEAD)"
tree7c="$(git -C "$R7C" rev-parse "${x7c}^{tree}")"
[[ "$(count_gate_passed "$(ledger "$R7C")")" == "0" ]] \
  || fail "fixture: the topic commit was promoted under a held lock"
git -C "$R7C" checkout -q main
git -C "$R7C" merge -q --no-ff -m "Merge branch topic" topic > /dev/null 2>&1 \
  || fail "fixture: merging topic failed"
[[ "$(git -C "$R7C" rev-parse "HEAD^2" 2>/dev/null)" == "$x7c" ]] \
  || fail "fixture: the deferred commit is not the merge's second parent"
printf 'main after merge\n' > "$R7C/m.txt"; git -C "$R7C" add m.txt
if do_commit "$R7C" -m "feat: commit on main after the merge"; then
  pass "the commit after the merge succeeded"
else
  fail "the commit after the merge failed: $(tail -5 "$SANDBOX/commit.log")"
fi
row7c="$(grep -F "\"resulting_commit\":\"$x7c\"" "$(ledger "$R7C")" 2>/dev/null || true)"
[[ -n "$row7c" && "$row7c" == *"\"tree_sha\":\"$tree7c\""* ]] \
  && pass "the deferred second-parent commit was promoted, bound to its own tree" \
  || fail "the deferred second-parent commit $x7c is still missing from the ledger"
grep -q "promoted the deferred record of $x7c" "$SANDBOX/commit.log" \
  && pass "post-commit names the retried second-parent promotion" \
  || fail "no retry message for $x7c: $(cat "$SANDBOX/commit.log")"
[[ "$(count_lines "$(breaches "$R7C")")" == "0" ]] \
  && pass "no breach recorded" || fail "a breach was recorded: $(cat "$(breaches "$R7C")")"

# --------------------------------------------------------------------------
printf '\n== 8. the TTL sweep runs on every post-commit, match or not ==\n'
R8="$(new_repo r8)"
base8="$(git -C "$R8" rev-parse HEAD)"
mkdir -p "$(dirname "$(pending "$R8")")"
{
  record_line "$(iso_ago 691200)" "$base8" pending "1111111111111111111111111111111111111111"
  record_line "$(iso_ago 60)" "$base8" pending "2222222222222222222222222222222222222222"
} > "$(pending "$R8")"
plumbing_commit "$R8" a.txt 'no gate ran' 'feat: no gate' >/dev/null
(cd "$R8" && "$POST_COMMIT") > "$SANDBOX/post.log" 2>&1
grep -q '1111111111111111111111111111111111111111' "$(pending "$R8")" \
  && fail "an expired staged record survived the post-commit sweep" \
  || pass "the expired staged record was swept"
grep -q '2222222222222222222222222222222222222222' "$(pending "$R8")" \
  && pass "an unexpired record for another tree is kept" \
  || fail "the sweep removed an unexpired record"
[[ "$(count_lines "$(breaches "$R8")")" == "1" ]] \
  && pass "the ungated commit is still recorded as a breach" \
  || fail "expected one breach for a commit no record binds to"

# --------------------------------------------------------------------------
printf '\n== 9. message-only amend: no gate run, no breach, still pushable ==\n'
R9="$(new_repo r9)"
printf 'nine\n' >> "$R9/a.txt"; git -C "$R9" add a.txt
do_commit "$R9" -m "feat: original message" || fail "fixture commit failed: $(tail -5 "$SANDBOX/commit.log")"
orig9="$(git -C "$R9" rev-parse HEAD)"
if do_commit "$R9" --amend -m "feat: reworded message"; then
  pass "the reword succeeded"
else
  fail "the reword failed: $(tail -5 "$SANDBOX/commit.log")"
fi
new9="$(git -C "$R9" rev-parse HEAD)"
[[ "$new9" != "$orig9" ]] || fail "fixture: the amend did not create a new commit"
[[ "$(count_lines "$(breaches "$R9")")" == "0" ]] \
  && pass "no breach: the amended commit's record has the same tree and parent" \
  || fail "a reword was recorded as a breach"
if push_check "$R9" "$new9"; then
  pass "pre-push accepts the reworded commit"
else
  fail "a reworded commit is unpushable: $(cat "$SANDBOX/push.log")"
fi

# --------------------------------------------------------------------------
printf '\n== 10. amend with staged changes: gated against the amended commit, promoted ==\n'
R10="$(new_repo r10)"
printf 'ten\n' >> "$R10/a.txt"; git -C "$R10" add a.txt
do_commit "$R10" -m "feat: first version" || fail "fixture commit failed"
printf 'ten again\n' >> "$R10/a.txt"; git -C "$R10" add a.txt
if do_commit "$R10" --amend --no-edit; then
  pass "the content amend succeeded"
else
  fail "the content amend failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x10="$(git -C "$R10" rev-parse HEAD)"
row="$(grep '"type":"gate_passed"' "$(ledger "$R10")" | tail -1)"
[[ "$row" == *"\"resulting_commit\":\"$x10\""* && "$row" == *"\"tree_sha\":\"$(git -C "$R10" rev-parse 'HEAD^{tree}')\""* ]] \
  && pass "the amend's own record was promoted with its real tree" \
  || fail "the amend was not promoted: $row"
[[ "$(count_lines "$(breaches "$R10")")" == "0" ]] && pass "no breach" || fail "breach recorded for a gated amend"
push_check "$R10" "$x10" && pass "pre-push accepts the amended commit" \
  || fail "the amended commit is unpushable: $(cat "$SANDBOX/push.log")"

# --------------------------------------------------------------------------
printf '\n== 11. commit -a: the gate sees the tree of the commit, not the stale index ==\n'
R11="$(new_repo r11)"
printf 'eleven\n' >> "$R11/a.txt"          # modified, NOT staged
if do_commit "$R11" -a -m "feat: commit -a"; then
  pass "commit -a succeeded"
else
  fail "commit -a failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x11="$(git -C "$R11" rev-parse HEAD)"
grep -qF "\"resulting_commit\":\"$x11\"" "$(ledger "$R11")" 2>/dev/null \
  && pass "promoted: write-tree read the commit's index (GIT_INDEX_FILE)" \
  || fail "commit -a was not promoted; ledger: $(cat "$(ledger "$R11")" 2>/dev/null)"

# --------------------------------------------------------------------------
printf '\n== 12. --allow-empty: no content, no breach, pushable ==\n'
R12="$(new_repo r12)"
if do_commit "$R12" --allow-empty -m "chore: empty"; then
  pass "the empty commit succeeded"
else
  fail "the empty commit failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x12="$(git -C "$R12" rev-parse HEAD)"
[[ "$(count_lines "$(breaches "$R12")")" == "0" ]] && pass "no breach for an empty commit" \
  || fail "an empty commit was recorded as a breach"
if push_check "$R12" "$x12" && grep -q 'empty commit' "$SANDBOX/push.log"; then
  pass "pre-push accepts it as an empty commit"
else
  fail "pre-push did not accept the empty commit: $(cat "$SANDBOX/push.log")"
fi

# --------------------------------------------------------------------------
printf '\n== 13. merge commit concluded by git commit: no breach; the merge rules decide ==\n'
R13="$(new_repo r13)"
git -C "$R13" checkout -q -b side
printf 'side\n' > "$R13/s.txt"; git -C "$R13" add s.txt
do_commit "$R13" -m "feat: side change" || fail "fixture side commit failed"
git -C "$R13" checkout -q main
printf 'main\n' > "$R13/m.txt"; git -C "$R13" add m.txt
do_commit "$R13" -m "feat: main change" || fail "fixture main commit failed"
git -C "$R13" merge -q --no-ff --no-commit side > /dev/null 2>&1
if do_commit "$R13" -m "Merge branch side"; then
  pass "the merge commit was concluded through git commit"
else
  fail "concluding the merge failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x13="$(git -C "$R13" rev-parse HEAD)"
[[ "$(git -C "$R13" rev-parse "${x13}^@" | wc -l | tr -d ' ')" == "2" ]] || fail "fixture: HEAD is not a merge"
[[ "$(count_lines "$(breaches "$R13")")" == "0" ]] && pass "no breach for a merge commit" \
  || fail "a merge was recorded as a breach"
if push_check "$R13" "$x13"; then
  pass "pre-push accepts the clean merge and both gated parents"
else
  fail "pre-push refused a clean merge of gated commits: $(cat "$SANDBOX/push.log")"
fi

printf '\n== 13b. merge with a hand-written resolution: no breach, refused at push ==\n'
R13B="$(new_repo r13b)"
git -C "$R13B" checkout -q -b side
printf 'side edit\n' > "$R13B/a.txt"; git -C "$R13B" add a.txt
do_commit "$R13B" -m "feat: side edits a" || fail "fixture side commit failed"
git -C "$R13B" checkout -q main
printf 'main edit\n' > "$R13B/a.txt"; git -C "$R13B" add a.txt
do_commit "$R13B" -m "feat: main edits a" || fail "fixture main commit failed"
git -C "$R13B" merge -q side > /dev/null 2>&1
printf 'hand-written resolution\n' > "$R13B/a.txt"; git -C "$R13B" add a.txt
if do_commit "$R13B" -m "Merge branch side"; then
  pass "the conflicted merge was concluded through git commit"
else
  fail "concluding the conflicted merge failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x13b="$(git -C "$R13B" rev-parse HEAD)"
[[ "$(git -C "$R13B" rev-parse "${x13b}^@" | wc -l | tr -d ' ')" == "2" ]] \
  || fail "fixture: HEAD is not a merge"
[[ "$(count_lines "$(breaches "$R13B")")" == "0" ]] \
  && pass "no post-commit breach: a merge is judged at push" \
  || fail "post-commit recorded a breach for a merge"
expect_refused "$R13B" "$x13b" "pre-push refuses the evil merge"

# --------------------------------------------------------------------------
printf '\n== 14. rebase pick onto a new base: the old pass no longer binds ==\n'
R14="$(new_repo r14)"
git -C "$R14" checkout -q -b topic
printf 'topic\n' > "$R14/t.txt"; git -C "$R14" add t.txt
do_commit "$R14" -m "feat: topic change" || fail "fixture topic commit failed"
git -C "$R14" checkout -q main
printf 'mainline\n' > "$R14/m.txt"; git -C "$R14" add m.txt
do_commit "$R14" -m "feat: mainline change" || fail "fixture mainline commit failed"
git -C "$R14" checkout -q topic
breach_before="$(count_lines "$(breaches "$R14")")"
if git -C "$R14" rebase -q main > "$SANDBOX/rebase.log" 2>&1; then
  pass "the rebase succeeded"
else
  fail "fixture rebase failed: $(cat "$SANDBOX/rebase.log")"
fi
x14="$(git -C "$R14" rev-parse HEAD)"
breach_after="$(count_lines "$(breaches "$R14")")"
[[ "$breach_after" -gt "$breach_before" ]] \
  && pass "post-commit recorded the rebased pick as a breach (no record binds)" \
  || fail "the rebased pick was not recorded as a breach"
expect_refused "$R14" "$x14" "pre-push refuses the rebased pick until it is re-gated"

printf '\n== 14b. cherry-pick onto a new base: breach, refused at push ==\n'
R14B="$(new_repo r14b)"
git -C "$R14B" checkout -q -b topic
printf 'picked\n' > "$R14B/p.txt"; git -C "$R14B" add p.txt
do_commit "$R14B" -m "feat: to be picked" || fail "fixture topic commit failed"
pick14b="$(git -C "$R14B" rev-parse HEAD)"
git -C "$R14B" checkout -q main
printf 'mainline\n' > "$R14B/m.txt"; git -C "$R14B" add m.txt
do_commit "$R14B" -m "feat: mainline change" || fail "fixture mainline commit failed"
breach_before="$(count_lines "$(breaches "$R14B")")"
if git -C "$R14B" cherry-pick "$pick14b" > "$SANDBOX/pick.log" 2>&1; then
  pass "the cherry-pick succeeded"
else
  fail "fixture cherry-pick failed: $(cat "$SANDBOX/pick.log")"
fi
x14b="$(git -C "$R14B" rev-parse HEAD)"
[[ "$(count_lines "$(breaches "$R14B")")" -gt "$breach_before" ]] \
  && pass "post-commit recorded the pick as a breach (new tree and parent)" \
  || fail "the cherry-pick was not recorded as a breach"
expect_refused "$R14B" "$x14b" "pre-push refuses the cherry-pick until it is re-gated"

printf '\n== 14c. forced rebase onto the same base: same tree and parent, still bound ==\n'
R14C="$(new_repo r14c)"
git -C "$R14C" checkout -q -b topic
printf 'topic\n' > "$R14C/t.txt"; git -C "$R14C" add t.txt
do_commit "$R14C" -m "feat: topic change" || fail "fixture topic commit failed"
t14c="$(git -C "$R14C" rev-parse HEAD)"
# A later committer date: within one second a forced rebase could recreate
# the identical sha, and the case would prove nothing.
if GIT_COMMITTER_DATE='2030-01-01T00:00:00Z' \
  git -C "$R14C" rebase -q --force-rebase main > "$SANDBOX/rebase.log" 2>&1; then
  pass "the forced rebase succeeded"
else
  fail "fixture forced rebase failed: $(cat "$SANDBOX/rebase.log")"
fi
x14c="$(git -C "$R14C" rev-parse HEAD)"
[[ "$x14c" != "$t14c" ]] || fail "fixture: the forced rebase kept the sha"
[[ "$(count_lines "$(breaches "$R14C")")" == "0" ]] \
  && pass "no breach: the rewritten pick has the reviewed tree and parent" \
  || fail "a tree- and parent-preserving rebase was recorded as a breach"
push_check "$R14C" "$x14c" && pass "pre-push accepts it" \
  || fail "a tree- and parent-preserving rebase is unpushable: $(cat "$SANDBOX/push.log")"

# --------------------------------------------------------------------------
printf '\n== 15. producer path: a HEAD-reviewed pass (mix aiad.commit_gate --phase pre-push) ==\n'
R15="$(new_repo r15)"
base15="$(git -C "$R15" rev-parse HEAD)"
x15="$(plumbing_commit "$R15" a.txt 'reviewed as HEAD' 'feat: reviewed at push time')"
printf 'unrelated staged edit\n' > "$R15/b.txt"; git -C "$R15" add b.txt
if (cd "$R15" && "$GATE" pre-push) > "$SANDBOX/gate15.log" 2>&1; then
  pass "the gate passes in pre-push mode"
else
  fail "the gate failed in pre-push mode: $(tail -5 "$SANDBOX/gate15.log")"
fi
row="$(grep '"type":"gate_passed"' "$(ledger "$R15")" 2>/dev/null | tail -1)"
[[ "$row" == *"\"resulting_commit\":\"$x15\""* ]] \
  && pass "written straight to the ledger with resulting_commit = HEAD" \
  || fail "pre-push-mode pass does not name HEAD: $row"
[[ "$row" == *"\"tree_sha\":\"$(git -C "$R15" rev-parse "${x15}^{tree}")\""* ]] \
  && pass "tree_sha is HEAD^{tree}, not the unrelated staged index" \
  || fail "pre-push-mode pass recorded the wrong tree: $row"
[[ "$row" == *"\"parent_at_gate_time\":\"$base15\""* ]] \
  && pass "parent_at_gate_time is HEAD's real parent" || fail "wrong parent: $row"
[[ "$(count_gate_passed "$(pending "$R15")")" == "0" ]] \
  && pass "nothing staged for a pass whose commit is already known" \
  || fail "a HEAD-reviewed pass was staged"

printf '\n== 15b. HEAD-reviewed pass on a merge never binds a single-parent commit ==\n'
# The review of a merge sees only its combined diff (empty for a clean merge),
# not HEAD^1 -> HEAD^{tree}, so its row must not vouch for a squash with the
# same tree on the same first parent.
R15B="$(new_repo r15b)"
base15b="$(git -C "$R15B" rev-parse HEAD)"
git -C "$R15B" checkout -q -b side
side15b="$(plumbing_commit "$R15B" s.txt 'side content' 'feat: side, never gated')"
git -C "$R15B" checkout -q main
merge_tree15b="$(git -C "$R15B" rev-parse "${side15b}^{tree}")"
m15b="$(printf 'Merge side\n' | git -C "$R15B" commit-tree "$merge_tree15b" -p "$base15b" -p "$side15b")"
git -C "$R15B" update-ref refs/heads/main "$m15b"
git -C "$R15B" reset -q --hard "$m15b"
if (cd "$R15B" && "$GATE" pre-push) > "$SANDBOX/gate15b.log" 2>&1; then
  pass "the gate passes in pre-push mode on a merge"
else
  fail "the gate failed in pre-push mode on a merge: $(tail -5 "$SANDBOX/gate15b.log")"
fi
row="$(grep '"type":"gate_passed"' "$(ledger "$R15B")" 2>/dev/null | tail -1)"
[[ "$row" == *"\"resulting_commit\":\"$m15b\""* && "$row" == *'"parent_at_gate_time":"merge-commit"'* ]] \
  && pass "the row names the merge, with a parent label that binds to no commit" \
  || fail "unexpected row for a HEAD-reviewed merge: $row"
s15b="$(printf 'squash\n' | git -C "$R15B" commit-tree "$merge_tree15b" -p "$base15b")"
expect_refused "$R15B" "$s15b" "a squash with the merge's tree and first parent is not authorised"

# --------------------------------------------------------------------------
printf '\n== 16. root commit: parent "pre-initial" binds ==\n'
R16="$(new_repo r16 empty)"
printf 'root\n' > "$R16/a.txt"; git -C "$R16" add a.txt
if do_commit "$R16" -m "feat: root commit"; then
  pass "the root commit succeeded"
else
  fail "the root commit failed: $(tail -5 "$SANDBOX/commit.log")"
fi
x16="$(git -C "$R16" rev-parse HEAD)"
grep -qF "\"resulting_commit\":\"$x16\"" "$(ledger "$R16")" 2>/dev/null \
  && pass "the root commit was promoted" || fail "the root commit was not promoted"
push_check "$R16" "$x16" && pass "pre-push accepts the root commit" \
  || fail "the root commit is unpushable: $(cat "$SANDBOX/push.log")"

printf '\n'
if (( failures == 0 )); then
  printf '✅ gate ledger pending: %d checks passed\n\n' "$passes"
  exit 0
fi
printf '❌ gate ledger pending: %d of %d checks failed\n\n' "$failures" "$((passes + failures))"
exit 1
