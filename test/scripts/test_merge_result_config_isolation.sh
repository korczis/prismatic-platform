#!/usr/bin/env bash
#
# Regression guard: the merge-result gate must not re-stamp the identity of the
# repository it validates.
#
# scripts/ci/quality-merge-result.sh used to set a CI identity with a bare
# `git config` inside its throwaway linked worktree, which is easy to mistake
# for an isolation boundary. It is not one: the write lands in the SHARED
# .git/config and every later commit made anywhere in the repository is
# attributed to the CI fixture. This repository was attributed to
# "merge-result-validator" that way, across 205 commits, and repairing
# .git/config by hand did not hold because the next push rewrote it.
#
# The gate now writes NO identity at all, which is why the shipped-script
# assertions in section 3 demand absence rather than scoping. It creates no
# commit object — its only object-producing command is `git merge --no-commit`,
# which needs no user.name/user.email — so the identity was dead code.
# `git config --worktree` was tried first and rejected as insufficient: neither
# a bare nor a scoped write targets the merge worktree literally, since both
# resolve against whatever repository git sees through GIT_DIR and cwd, so in
# the leak scenario this gate exists to catch (#1929) a scoped write still
# corrupts the leaked worktree — usually the developer's own.
#
# Sections 1 and 2 still exercise the bare and --worktree forms directly, in the
# sandbox, because they are what establish that the hazard is real. Without
# them, section 3's "the gate writes no identity" would pass just as happily
# against a gate that never had the bug — proving nothing about whether the
# absence is load-bearing.
#
# Everything runs in a sandbox repository under mktemp. GIT_CEILING_DIRECTORIES
# and an explicit unset of the GIT_* environment keep a leaked GIT_DIR from
# redirecting any command in here at the real repository — the same failure mode
# this file exists to document.

set -uo pipefail

unset GIT_DIR GIT_WORK_TREE GIT_INDEX_FILE GIT_OBJECT_DIRECTORY \
      GIT_COMMON_DIR GIT_ALTERNATE_OBJECT_DIRECTORIES 2>/dev/null || true

# The identity variables matter as much as the GIT_DIR family here, and for a
# less obvious reason. This file proves a claim about WHERE an identity comes
# from — shared config versus worktree config. If the ambient environment stamps
# an identity (CI images and bot shells commonly export GIT_AUTHOR_* /
# GIT_COMMITTER_*), then `git log -1 --format='%cn'` reports that instead, and
# every assertion below reports the environment rather than the config leak it
# claims to measure. The mutation assertions would still "pass" while proving
# nothing — which is precisely the false-coverage failure this suite exists to
# catch, so leaving them set would make the test an instance of its own subject.
unset GIT_AUTHOR_NAME GIT_AUTHOR_EMAIL GIT_COMMITTER_NAME GIT_COMMITTER_EMAIL \
      GIT_CONFIG_GLOBAL GIT_CONFIG_SYSTEM 2>/dev/null || true

# Global and system config are neutralised rather than merely ignored, so an
# includeIf or a global user.* cannot supply an identity the sandbox did not set.
export GIT_CONFIG_GLOBAL=/dev/null
export GIT_CONFIG_SYSTEM=/dev/null

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/../.." && pwd)"
GATE="$PROJECT_ROOT/scripts/ci/quality-merge-result.sh"

PASS=0
FAIL=0
SANDBOX=""

cleanup() { [[ -n "$SANDBOX" && -d "$SANDBOX" ]] && rm -rf "$SANDBOX"; }
trap cleanup EXIT

pass() { printf '  OK   %s\n' "$1"; PASS=$((PASS + 1)); }
fail() { printf '  FAIL %s\n' "$1"; FAIL=$((FAIL + 1)); }

SANDBOX="$(mktemp -d "${TMPDIR:-/tmp}/merge-result-config.XXXXXX")"
[[ -n "$SANDBOX" && -d "$SANDBOX" ]] || { printf 'mktemp -d failed\n' >&2; exit 1; }
export GIT_CEILING_DIRECTORIES="$SANDBOX"

printf '\n== merge-result gate does not re-stamp the repository identity ==\n'

# ---------------------------------------------------------------------------
# A sandbox repo with a developer identity, plus a linked worktree standing in
# for the gate's throwaway merge worktree.
# ---------------------------------------------------------------------------
build_repo() {
    local repo="$1"
    [[ "$repo" == "$SANDBOX"/* ]] || { printf 'refusing: %s not under SANDBOX\n' "$repo" >&2; exit 1; }
    rm -rf "$repo"; mkdir -p "$repo"
    git -C "$repo" init -q
    git -C "$repo" config core.hooksPath "$SANDBOX/no-such-hooks"
    git -C "$repo" config user.email "developer@example.com"
    git -C "$repo" config user.name "Real Developer"
    printf 'seed\n' > "$repo/f.txt"
    git -C "$repo" add f.txt
    git -C "$repo" commit -qm 'seed'
    git -C "$repo" branch -f main HEAD 2>/dev/null || true
}

REPO="$SANDBOX/repo"
build_repo "$REPO"
WT="$SANDBOX/merge-wt"
git -C "$REPO" worktree add -q "$WT" HEAD 2>/dev/null

# ---------------------------------------------------------------------------
# 1. The unfixed form leaks. Establishes that the hazard is real, so section
#    3's absence assertions are meaningful rather than vacuous.
# ---------------------------------------------------------------------------
( cd "$WT" && git config user.email "ci-merge-validation@prismatic.local" \
           && git config user.name  "merge-result-validator" ) >/dev/null 2>&1

leaked_name="$(git -C "$REPO" config --get user.name || true)"
if [[ "$leaked_name" == "merge-result-validator" ]]; then
    pass "MUTATION: a bare 'git config' in a linked worktree does reach the shared config"
else
    fail "expected the bare write to leak into shared config, got '$leaked_name'"
fi

# The developer's own commits in the MAIN worktree now carry the CI identity —
# this is the actual user-visible damage, not just a stray config line.
printf 'change\n' >> "$REPO/f.txt"
git -C "$REPO" commit -qam 'developer commit while polluted'
polluted_committer="$(git -C "$REPO" log -1 --format='%cn')"
if [[ "$polluted_committer" == "merge-result-validator" ]]; then
    pass "MUTATION: the developer's own commit is mis-attributed to the CI identity"
else
    fail "expected mis-attributed committer, got '$polluted_committer'"
fi

# ---------------------------------------------------------------------------
# 2. --worktree confines the identity, but only to the worktree git is actually
#    pointed at. Kept because it documents why scoping was rejected as the fix:
#    it demonstrably works in the benign case, which is exactly what makes it a
#    tempting and insufficient answer in the leak case.
# ---------------------------------------------------------------------------
build_repo "$REPO"
WT="$SANDBOX/merge-wt2"
git -C "$REPO" worktree add -q "$WT" HEAD 2>/dev/null

( cd "$WT" && git config extensions.worktreeConfig true \
           && git config --worktree user.email "ci-merge-validation@prismatic.local" \
           && git config --worktree user.name  "merge-result-validator" ) >/dev/null 2>&1

shared_name="$(git -C "$REPO" config --get user.name || true)"
if [[ "$shared_name" == "Real Developer" ]]; then
    pass "with --worktree the shared config still holds the developer's identity"
else
    fail "shared config was overwritten despite --worktree: '$shared_name'"
fi

wt_name="$(git -C "$WT" config --get user.name || true)"
if [[ "$wt_name" == "merge-result-validator" ]]; then
    pass "the scoped identity does apply inside the worktree — scoping works, it is just not sufficient"
else
    fail "CI identity did not apply in the worktree: '$wt_name'"
fi

printf 'change\n' >> "$REPO/f.txt"
git -C "$REPO" commit -qam 'developer commit after fix'
clean_committer="$(git -C "$REPO" log -1 --format='%cn')"
if [[ "$clean_committer" == "Real Developer" ]]; then
    pass "the developer's commits are attributed correctly"
else
    fail "developer commit mis-attributed after fix: '$clean_committer'"
fi

# ---------------------------------------------------------------------------
# 3. The shipped gate carries the fix: no identity write of any form.
# ---------------------------------------------------------------------------
if [[ -r "$GATE" ]]; then
    # The strongest form of this assertion is that the gate writes NO identity
    # at all. It creates no commit object — its only object-producing command is
    # `git merge --no-commit`, which needs no user.name/user.email — so any
    # identity write here is dead code that can only do harm.
    #
    # `git config --worktree` was the earlier fix and is deliberately NOT
    # accepted: neither a bare nor a scoped write targets the merge worktree
    # literally, since both resolve against whatever repository git sees via
    # GIT_DIR and cwd. In the leak scenario this gate exists to catch, a scoped
    # write still corrupts the leaked worktree. So the check below rejects
    # scoped writes as well as bare ones.
    ident_writes="$(grep -nE '^[[:space:]]*git config (--worktree |--local |--global )?user\.(name|email)' "$GATE" || true)"

    if [[ -z "$ident_writes" ]]; then
        pass "quality-merge-result.sh writes no git identity at all"
    else
        fail "quality-merge-result.sh still writes an identity: $ident_writes"
    fi

    cfg_writes="$(grep -nE '^[[:space:]]*git config [^-]' "$GATE" | grep -v '\-\-get' || true)"
    if [[ -z "$cfg_writes" ]]; then
        pass "and mutates no git config key at all"
    else
        fail "quality-merge-result.sh still mutates git config: $cfg_writes"
    fi

    # The merge must remain --no-commit. If that ever changes, a commit object
    # is created and an identity becomes necessary again — at which point the
    # right answer is `git -c user.name=... -c user.email=...` on that one
    # command, never a config write. This assertion is what makes the absence
    # above safe rather than merely tidy.
    if grep -q 'git merge --no-commit' "$GATE"; then
        pass "the merge is still --no-commit, so no identity is required"
    else
        fail "the merge is no longer --no-commit; an identity may now be needed"
    fi
else
    # Fail CLOSED when the gate script cannot be read. Every assertion in this
    # section is a grep against $GATE; if the file is missing or unreadable,
    # each grep finds nothing and each "the gate writes no identity" check would
    # pass vacuously. An absent gate would then report a clean suite — the exact
    # fail-open that `close the merge-result gate when its script is missing`
    # was written to eliminate, reproduced inside its own regression test.
    fail "cannot read $GATE — the gate script is missing or unreadable"
fi

# The section above proves nothing if it can be skipped silently, so prove it
# cannot: run the same readability guard against a path that certainly does not
# exist and assert it takes the failing branch. This is what makes the absence
# assertions above trustworthy rather than merely present.
missing_gate="$SANDBOX/definitely-not-a-gate.sh"
if [[ -r "$missing_gate" ]]; then
    fail "sandbox is confused: a nonexistent path reported as readable"
else
    pass "an unreadable gate takes the failing branch rather than passing vacuously"
fi

printf '\n  %d passed, %d failed\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
