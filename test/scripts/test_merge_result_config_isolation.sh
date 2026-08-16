#!/usr/bin/env bash
#
# Regression guard: the merge-result gate must not re-stamp the identity of the
# repository it validates.
#
# scripts/ci/quality-merge-result.sh sets a CI identity so its simulated merge
# can produce a commit. It does that inside a linked worktree, and a linked
# worktree is easy to mistake for an isolation boundary. It is not one for
# `git config`: without --worktree the write lands in the SHARED .git/config and
# every later commit made anywhere in the repository is attributed to the CI
# fixture. The real repository was attributed to "merge-result-validator" this
# way, and repairing .git/config by hand did not hold because the next push
# rewrote it.
#
# The interesting assertion here is the mutation one. Asserting only that the
# fixed script uses --worktree would pass just as happily against a script that
# never wrote config at all, so each case also demonstrates that the UNFIXED
# form really does reach the shared file — otherwise this test proves nothing
# about whether the fix is load-bearing.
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
# 1. The unfixed form leaks. Establishes that the hazard is real, so the
#    --worktree assertions below are meaningful rather than vacuous.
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
# 2. The fixed form confines the identity to the worktree.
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
    pass "the CI identity still applies inside the merge worktree, where it is needed"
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
# 3. The shipped gate carries the fix. Guards against a future edit quietly
#    dropping --worktree and reintroducing the leak.
# ---------------------------------------------------------------------------
if [[ -r "$GATE" ]]; then
    bare_writes="$(grep -nE '^[[:space:]]*git config[[:space:]]+user\.' "$GATE" || true)"
    if [[ -z "$bare_writes" ]]; then
        pass "quality-merge-result.sh contains no bare 'git config user.*' write"
    else
        fail "quality-merge-result.sh still writes user identity without --worktree: $bare_writes"
    fi

    if grep -qE 'git config --worktree user\.(name|email)' "$GATE"; then
        pass "quality-merge-result.sh sets its identity with --worktree"
    else
        fail "quality-merge-result.sh does not use 'git config --worktree' for identity"
    fi

    # --worktree silently falls back to the shared file when the extension is
    # off, so enabling it is part of the fix rather than an assumed precondition.
    if grep -q 'extensions.worktreeConfig true' "$GATE"; then
        pass "quality-merge-result.sh enables extensions.worktreeConfig rather than assuming it"
    else
        fail "quality-merge-result.sh relies on extensions.worktreeConfig already being set"
    fi

    # Ordering is load-bearing. Neither a bare nor a --worktree-scoped write
    # targets $MERGE_WT literally: both resolve against whatever repository git
    # sees via GIT_DIR and cwd. Writing before the WT_HEAD == BASE_SHA guard
    # would stamp the LEAKED worktree in the exact scenario this gate exists to
    # catch. Line numbers are compared rather than the text alone, because a
    # correct-looking write in the wrong place reintroduces the defect while
    # every content assertion above still passes.
    guard_line="$(grep -n 'WT_HEAD="\$(git rev-parse HEAD)"' "$GATE" | head -1 | cut -d: -f1)"

    if [[ -z "$guard_line" ]]; then
        fail "cannot find the WT_HEAD leak guard in quality-merge-result.sh"
    else
        # EVERY identity write must sit after the guard, not merely the first
        # one found. Checking only the first would pass a script that writes
        # once before the guard and once after — which is strictly worse than
        # the defect, since the early write still leaks and the late one makes
        # it look handled.
        early=0
        while IFS= read -r ln; do
            [[ -z "$ln" ]] && continue
            n="${ln%%:*}"
            if [[ "$n" -lt "$guard_line" ]]; then
                early=$((early + 1))
                fail "identity write at line $n precedes the leak guard at line $guard_line"
            fi
        done < <(grep -nE '^[[:space:]]*git config (--worktree )?user\.(name|email)' "$GATE" || true)

        total_writes="$(grep -cE '^[[:space:]]*git config (--worktree )?user\.(name|email)' "$GATE" || true)"

        if [[ "$early" -eq 0 && "$total_writes" -gt 0 ]]; then
            pass "all $total_writes identity writes are sequenced after the leak guard (line $guard_line)"
        elif [[ "$total_writes" -eq 0 ]]; then
            fail "no identity write found at all — the gate cannot commit its merge"
        fi

        # extensions.worktreeConfig must also be enabled after the guard: it is
        # a repository-level write and lands wherever git is currently pointed.
        ext_early=0
        while IFS= read -r ln; do
            [[ -z "$ln" ]] && continue
            n="${ln%%:*}"
            [[ "$n" -lt "$guard_line" ]] && ext_early=$((ext_early + 1))
        done < <(grep -n 'git config extensions.worktreeConfig' "$GATE" || true)

        if [[ "$ext_early" -eq 0 ]]; then
            pass "extensions.worktreeConfig is enabled after the guard, not before"
        else
            fail "extensions.worktreeConfig enabled at $ext_early site(s) before the leak guard"
        fi
    fi
fi

if [[ -r "$GATE" ]]; then
    :
else
    fail "cannot read $GATE"
fi

printf '\n  %d passed, %d failed\n\n' "$PASS" "$FAIL"
[[ "$FAIL" -eq 0 ]]
