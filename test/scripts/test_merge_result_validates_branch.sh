#!/usr/bin/env bash
# test_merge_result_validates_branch.sh — proves the pre-push merge-result gate
# hands the BRANCH's content to the quality gates, not the base branch's.
#
# The gate promises "merged code passes gates, not just my branch passes gates".
# For two hours on 2026-08-16 it proved neither: it validated a pristine checkout
# of origin/main and reported main's own violations against an innocent branch.
#
# Git exports GIT_DIR to hooks when — and only when — the push originates from a
# linked worktree. GIT_DIR overrides repository discovery, so it survives the cd
# into the throwaway merge worktree, every git command keeps reading HEAD from
# the pushing worktree, and `git merge <branch tip>` merges the tip into itself:
# "Already up to date." — which exits 0.
#
# Three properties of this test are load-bearing:
#
#   It runs the REAL scripts/ci/quality-merge-result.sh. An earlier version
#   reimplemented the merge simulation inline and checked the real file with two
#   greps for literal text; a wrong comparison, swapped variables or a guard that
#   never fires would have left both greps intact and the suite green. Only the
#   expensive tail (mix, quality-full.sh) is stubbed, and the stub is what
#   records the evidence.
#
#   It asserts on TREE CONTENT, never on the merge's exit status. The broken
#   merge and the working merge both exit 0, so only the tree distinguishes them
#   and an exit-code test would pass against the defect unchanged.
#
#   It drives the push from a LINKED WORKTREE. From an ordinary clone the defect
#   cannot occur at all, so a test that skips the worktree passes against broken
#   code and proves nothing about the case that fails.
#
# Everything happens in a mktemp sandbox with its own bare remote. Nothing here
# reads or writes the real repository, and the real script is only ever copied.
#
# See GitLab #1929.

set -uo pipefail

# This test builds a throwaway repository, and every git command that builds it
# must land inside the sandbox. GIT_DIR is set whenever this runs from a git
# hook — the AI review inside pre-commit is one — and it overrides repository
# discovery, so a command that resolves its repository from the environment
# operates on the REAL one.
#
# Only some commands are protected by the arguments they already take. Measured
# on git 2.54.0:
#
#   GIT_DIR=<victim> git init --bare <explicit path>   -> victim untouched
#   GIT_DIR=<victim> git init --bare                   -> victim marked bare
#
# The inits below pass explicit paths and are safe on their own. Nothing else
# here is: `git remote add`, `git push`, `git commit` and `git worktree add`
# take no repository argument, so under a leaked GIT_DIR every one of them acts
# on the shared repository — including a push aimed at its real origin.
#
# So the unset is not belt-and-braces for the inits, it is the only thing
# standing between this test and the production remote. It belongs at the top of
# anything that shells out to git, not only in the gate this test exercises.
#
# See GitLab #1935 for the environment this defends against, and #1929 for the
# same leak in the script under test.
unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GATE="$PROJECT_ROOT/scripts/ci/quality-merge-result.sh"

PASS=0
FAIL=0
pass() { printf '  OK   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX=""
cleanup() { [ -n "$SANDBOX" ] && [ -d "$SANDBOX" ] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

printf '\n== merge-result gate validates the pushed branch ==\n'

if [ ! -r "$GATE" ]; then
  fail "gate script not found: $GATE"
  exit 1
fi

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/merge-result-test.XXXXXX")" || {
  fail "could not create sandbox"
  exit 1
}
# Canonicalise: on macOS mktemp hands back /var/... while git reports the
# resolved /private/var/..., and the containment check below compares strings.
SANDBOX="$(cd "$SANDBOX" && pwd -P)"

PROBE="$SANDBOX/probe.txt"

# --- a sandbox repository mirroring the production topology ------------------
# bare remote + clone on `main` + a LINKED WORKTREE holding the branch. The
# remote branch must be called `main`: the gate hardcodes origin/main.
build_repo() { # build_repo <branch-setup-fn>
  rm -rf "$SANDBOX/remote.git" "$SANDBOX/repo" "$SANDBOX/wt" "$PROBE"
  git init -q --bare "$SANDBOX/remote.git"
  git init -q -b main "$SANDBOX/repo"

  # Belt and braces: the unset above is one line away from being deleted as
  # redundant, and the cost of it being wrong is damage to the real repository
  # rather than a failed test. Prove the sandbox is a sandbox before anything
  # writes to it — a git that resolved elsewhere would show it here.
  local resolved
  resolved="$(git -C "$SANDBOX/repo" rev-parse --absolute-git-dir 2>/dev/null)"
  case "$resolved" in
    "$SANDBOX"/*) : ;;
    *)
      fail "sandbox git resolved outside the sandbox: '$resolved' — refusing to continue"
      return 1
      ;;
  esac
  (
    cd "$SANDBOX/repo" || exit 1
    git config user.email "test@prismatic.local"
    git config user.name "merge-result-test"
    echo "MAIN-CONTENT" > f.txt
    mkdir -p scripts/ci
    # Stub standing in for the expensive tail. It runs with cwd set to the merge
    # worktree, so what it records IS the tree the real gate would validate.
    cat > scripts/ci/quality-full.sh <<'STUB'
#!/usr/bin/env bash
printf '%s' "$(cat ./f.txt)" > "$PROBE_FILE"
exit 0
STUB
    chmod 755 scripts/ci/quality-full.sh
    git add f.txt scripts/ci/quality-full.sh
    git commit -qm "base"
    git remote add origin "$SANDBOX/remote.git"
    git push -q origin main
    git worktree add -q "$SANDBOX/wt" -b feat
  ) || return 1
  ( cd "$SANDBOX/wt" && "$1" ) || return 1
}

branch_changes_tree() {
  echo "BRANCH-CONTENT" > f.txt
  git add f.txt
  git commit -qm "the change under test"
}

branch_cancels_out() {
  # Ahead of base by two commits, yet the tree is byte-identical to base.
  echo "TEMPORARY" > f.txt
  git add f.txt
  git commit -qm "a change"
  git revert --no-edit HEAD >/dev/null
}

branch_already_on_base() {
  # The case that breaks a "staged nothing means the merge failed" heuristic,
  # and the one that happens every time somebody cherry-picks your fix while
  # your branch is open. The branch makes a change; base independently acquires
  # the same change AND one of its own. So the branch's tree differs from base's,
  # a genuine three-way merge still resolves to base's tree, and the staged diff
  # is empty for entirely legitimate reasons.
  echo "SHARED-FIX" > f.txt
  git add f.txt
  git commit -qm "the fix, on the branch"

  (
    cd "$SANDBOX/repo" || exit 1
    echo "SHARED-FIX" > f.txt          # same content, unrelated commit
    echo "EXTRA" > g.txt               # and something the branch does not have
    git add f.txt g.txt
    git commit -qm "the same fix, landed upstream by another path"
    git push -q origin main
  )
}

# --- run the real gate from the linked worktree ------------------------------
# LEAK=1 exports GIT_DIR the way git does for a hook on a worktree push.
# STRIP=1 removes the script's `unset` line, so the leak reaches the merge —
# a mutation of the real code rather than a reimplementation of it.
run_gate() { # run_gate <LEAK> <STRIP>  -> prints exit status; writes $PROBE
  local leak="$1" strip="$2"
  local gate_copy="$SANDBOX/repo/scripts/ci/quality-merge-result.sh"
  cp "$GATE" "$gate_copy"
  if [ "$strip" = "1" ]; then
    perl -0pi -e 's/^unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE$/: "mutation: unset removed"/m' "$gate_copy"
  fi
  chmod 755 "$gate_copy"

  # A `mix` that does nothing, so `mix deps.get` cannot reach the network.
  mkdir -p "$SANDBOX/bin"
  printf '#!/usr/bin/env bash\nexit 0\n' > "$SANDBOX/bin/mix"
  chmod 755 "$SANDBOX/bin/mix"

  (
    cd "$SANDBOX/wt" || exit 99
    export PATH="$SANDBOX/bin:$PATH"
    export PROBE_FILE="$PROBE"
    if [ "$leak" = "1" ]; then
      export GIT_DIR="$SANDBOX/repo/.git/worktrees/wt"
    fi
    bash "$gate_copy" --skip-tests
  ) > "$SANDBOX/gate.log" 2>&1
  echo $?
}

probe_content() { [ -r "$PROBE" ] && cat "$PROBE" || echo "<no probe — gate never reached quality-full>"; }

# --- 1. the fix: the validated tree holds the branch's content ---------------
# The assertion this whole exercise exists for. Note the leak IS exported here:
# the script must neutralise it, which is the difference between this and case 2.
build_repo branch_changes_tree || { fail "sandbox setup failed"; exit 1; }
status="$(run_gate 1 0)"
content="$(probe_content)"

if [ "$content" = "BRANCH-CONTENT" ]; then
  pass "the tree handed to the quality gates holds the branch's content"
else
  fail "the quality gates were handed '$content', not the branch's content"
  sed 's/^/       /' "$SANDBOX/gate.log" | tail -15
fi

if [ "$status" = "0" ]; then
  pass "the gate completes when the merge is real"
else
  fail "the gate exited $status on a branch that should pass"
  sed 's/^/       /' "$SANDBOX/gate.log" | tail -15
fi

# --- 2. the defect is reproducible, and the assertion catches it -------------
# Same repository, same branch — only the script's `unset` is mutated away. If
# the assertion were removed, this case would silently validate MAIN-CONTENT.
build_repo branch_changes_tree || { fail "sandbox setup failed"; exit 1; }
status="$(run_gate 1 1)"
content="$(probe_content)"

if [ "$status" != "0" ]; then
  pass "with the unset mutated away, the gate blocks instead of validating base"
else
  fail "the gate accepted a merge that never happened (validated '$content')"
fi

if grep -q "not operating on the merge worktree" "$SANDBOX/gate.log"; then
  pass "the block names the actual condition (git reading another repository)"
else
  fail "the block does not explain itself"
  sed 's/^/       /' "$SANDBOX/gate.log" | tail -15
fi

if [ "$content" = "MAIN-CONTENT" ]; then
  fail "quality-full.sh ran on base content — the assertion let it through"
else
  pass "quality-full.sh was never reached with base content"
fi

# --- 3. no false positive when the branch's history cancels out --------------
# A branch ahead of base whose tree matches base exactly. The merge correctly
# stages nothing, so a naive "staged nothing" check would block it and blame
# GIT_DIR for something GIT_DIR did not do.
build_repo branch_cancels_out || { fail "sandbox setup failed"; exit 1; }
status="$(run_gate 1 0)"
content="$(probe_content)"

if [ "$status" = "0" ]; then
  pass "a branch whose history cancels out is not blocked"
else
  fail "blocked a legitimate branch with an empty net diff (exit $status)"
  sed 's/^/       /' "$SANDBOX/gate.log" | tail -15
fi

if [ "$content" = "MAIN-CONTENT" ]; then
  pass "and its validated tree matches base, as it should"
else
  fail "expected base content for a cancelled-out branch, got '$content'"
fi

# --- 4. no false positive when the branch's change already reached base ------
# The boundary case: branch tree differs from base, the three-way merge still
# resolves to base's tree, staged diff empty — all legitimate. An assertion that
# inferred the leak from an empty result would block this and blame GIT_DIR.
build_repo branch_already_on_base || { fail "sandbox setup failed"; exit 1; }
status="$(run_gate 1 0)"
content="$(probe_content)"

if [ "$status" = "0" ]; then
  pass "a branch whose change already landed upstream is not blocked"
else
  fail "blocked a branch already represented in base (exit $status)"
  sed 's/^/       /' "$SANDBOX/gate.log" | tail -20
fi

if [ "$content" = "SHARED-FIX" ]; then
  pass "and the merge result it validates is base's tree, correctly"
else
  fail "expected the merged tree to carry the shared fix, got '$content'"
fi

if grep -q "identical to base" "$SANDBOX/gate.log"; then
  pass "the empty result is reported rather than passed over in silence"
else
  fail "an empty merge result is indistinguishable from an ordinary one in the log"
fi

printf '\n  %d passed, %d failed\n\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ] || exit 1
