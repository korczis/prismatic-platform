#!/usr/bin/env bash
# test/scripts/test_sweep_integrate.sh — end-to-end check of scripts/wt/sweep-integrate.sh
# on a throwaway repo. Asserts the property the push sentinel needs: after integration the
# merge commit M2 has an EMPTY `git diff-tree -c`, the pre-resolve commit C is a normal
# single-parent commit, and main fast-forwards to the branch. Never touches the real repo.
set -euo pipefail

HERE="$(cd "$(dirname "$0")/../.." && pwd)"
SCRIPT="$HERE/scripts/wt/sweep-integrate.sh"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/sweep-it.XXXXXX")"
trap 'rm -rf "$TMP"' EXIT

fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { echo "ok: $*"; }

export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t
R="$TMP/repo"; W="$TMP/wt"
git init -q -b main "$R"
cd "$R"
mkdir -p .aiad/audit
printf 'base\n' > shared.txt; printf 'only-main\n' > main.txt; printf '{"ts":"1"}\n' > .aiad/audit/ledger.jsonl
printf 'x\n' > deleted-on-main.txt
git add -A && git commit -qm "base"
git worktree add -q -b feature "$W"

# branch side: touches shared.txt (conflicting hunk), ledger (append), deleted-on-main.txt
( cd "$W"
  printf 'branch-version\n' > shared.txt; printf '{"ts":"2b"}\n' >> .aiad/audit/ledger.jsonl
  printf 'y\n' >> deleted-on-main.txt; printf 'feat\n' > feature.txt
  git add -A && git commit -qm "feat: branch work" )
# main side: conflicting change to shared.txt, ledger append, main.txt edit, delete a file
printf 'main-version\n' > shared.txt; printf '{"ts":"2m"}\n' >> .aiad/audit/ledger.jsonl
printf 'edited\n' >> main.txt; git rm -q deleted-on-main.txt
git add -A && git commit -qm "main moved"

# --- case 1: conflicts -> exit 3, operator resolves, --resume
set +e; "$SCRIPT" "$W" >/dev/null 2>"$TMP/err1"; rc=$?; set -e
[[ "$rc" == "3" ]] || { cat "$TMP/err1"; fail "expected exit 3 on conflicts, got $rc"; }
pass "conflicts reported with exit 3"
( cd "$W"
  printf 'resolved\n' > shared.txt
  printf '{"ts":"1"}\n{"ts":"2b"}\n{"ts":"2m"}\n' > .aiad/audit/ledger.jsonl   # union
  git rm -q deleted-on-main.txt                                                 # accept main's deletion
  git add -A && git commit -qm "throwaway: M1 resolution" )
"$SCRIPT" "$W" --resume 2>"$TMP/err2" || { cat "$TMP/err2"; fail "resume run failed"; }

M2="$(git -C "$W" rev-parse HEAD)"
[[ "$(git -C "$W" rev-parse "$M2^@" | wc -l | tr -d ' ')" == "2" ]] || fail "M2 is not a merge"
[[ -z "$(git -C "$W" diff-tree -c --no-commit-id --name-only -r "$M2")" ]] || fail "M2 diff-tree -c not empty: $(git -C "$W" diff-tree -c --no-commit-id --name-only -r "$M2")"
pass "M2 is a clean merge (diff-tree -c empty)"
C="$(git -C "$W" rev-parse "$M2^1")"
[[ "$(git -C "$W" rev-parse "$C^@" | wc -l | tr -d ' ')" == "1" ]] || fail "C is not single-parent"
git -C "$W" log -1 --format=%s "$C" | grep -q '^chore(integration): pre-resolve' || fail "C subject wrong"
pass "C is a normal single-parent gated commit"
[[ "$(git -C "$W" show "$M2:shared.txt")" == "resolved" ]] || fail "resolution lost"
[[ "$(git -C "$W" show "$M2:.aiad/audit/ledger.jsonl" | wc -l | tr -d ' ')" == "3" ]] || fail "ledger not union"
git -C "$W" cat-file -e "$M2:deleted-on-main.txt" 2>/dev/null && fail "deleted file resurrected"
[[ "$(git -C "$W" show "$M2:main.txt")" == $'only-main\nedited' ]] || fail "main-only change lost"
[[ "$(git -C "$W" show "$M2:feature.txt")" == "feat" ]] || fail "branch-only file lost"
pass "content: resolution kept, ledger union, deletion honoured, one-sided changes intact"
[[ "$(git -C "$R" rev-parse main)" == "$M2" ]] || fail "main not fast-forwarded to M2"
pass "main fast-forwarded"
[[ ! -d "$(git -C "$W" rev-parse --absolute-git-dir)/sweep" ]] || fail "state dir not cleaned"
git -C "$W" show --stat "$C" | grep -q "git-sweep" && fail "state dir leaked into C"

# --- case 2: no conflicts but both-sides-touched path (auto-merge) still needs C
git -C "$R" worktree add -q -b feature2 "$TMP/wt2" main
( cd "$TMP/wt2"; printf '{"ts":"3b"}\n' >> .aiad/audit/ledger.jsonl; git commit -qam "feat2" )
( cd "$R"; printf '{"ts":"3m"}\n' >> .aiad/audit/ledger.jsonl; printf 'z\n' > z.txt; git add -A; git commit -qm "main again" )
"$SCRIPT" "$TMP/wt2" 2>"$TMP/err3" || { cat "$TMP/err3"; fail "case 2 failed"; }
M2b="$(git -C "$TMP/wt2" rev-parse HEAD)"
[[ -z "$(git -C "$TMP/wt2" diff-tree -c --no-commit-id --name-only -r "$M2b")" ]] || fail "case 2: M2 not clean"
[[ "$(git -C "$R" rev-parse main)" == "$M2b" ]] || fail "case 2: main not ff"
pass "auto-mergeable both-sides path handled without operator step"


# --- case 3: --dry-run never mutates, reports conflicts
git -C "$R" worktree add -q -b feature3 "$TMP/wt3" main
( cd "$TMP/wt3"; printf 'f3\n' > shared.txt; git commit -qam "feat3" )
( cd "$R"; printf 'm3\n' > shared.txt; git commit -qam "main 3" )
before="$(git -C "$TMP/wt3" rev-parse HEAD)"; mbefore="$(git -C "$R" rev-parse main)"
"$SCRIPT" "$TMP/wt3" --dry-run 2>"$TMP/err4" || fail "dry-run exited non-zero"
grep -q "conflicts:" "$TMP/err4" && grep -q "shared.txt" "$TMP/err4" || fail "dry-run did not list the conflict"
[[ "$(git -C "$TMP/wt3" rev-parse HEAD)" == "$before" && "$(git -C "$R" rev-parse main)" == "$mbefore" ]] || fail "dry-run mutated refs"
[[ ! -d "$(git -C "$TMP/wt3" rev-parse --absolute-git-dir)/sweep" ]] || fail "dry-run left state"
pass "dry-run is read-only and lists conflicts"

# --- case 4: no commits ahead -> refuse
git -C "$R" worktree add -q -b feature4 "$TMP/wt4" main
set +e; "$SCRIPT" "$TMP/wt4" 2>"$TMP/err5"; rc=$?; set -e
[[ "$rc" != "0" ]] && grep -q "no commits ahead" "$TMP/err5" || fail "no-ahead branch not refused"
pass "branch with nothing ahead is refused"

# --- case 5: main already ancestor -> plain ff
( cd "$TMP/wt4"; printf 'ff\n' > ff.txt; git add ff.txt; git commit -qm "ff-able" )
"$SCRIPT" "$TMP/wt4" 2>"$TMP/err6" || fail "ancestor ff failed"
[[ "$(git -C "$R" rev-parse main)" == "$(git -C "$TMP/wt4" rev-parse HEAD)" ]] || fail "ancestor case did not ff main"
pass "main-is-ancestor takes the plain fast-forward path"

# --- case 6: M2 not clean -> rollback to C, non-zero exit (forced via test-only hook)
# wide.txt gets NON-overlapping edits (line 1 on the branch, line 10 on main): git auto-merges
# it into content that differs from both parents, which is exactly what makes M2 unclean when
# the path is left out of C. shared.txt keeps an overlapping edit so M1 needs the operator.
( cd "$R"; seq 1 10 > wide.txt; git add wide.txt; git commit -qm "wide" )
git -C "$R" worktree add -q -b feature6 "$TMP/wt6" main
( cd "$TMP/wt6"; printf 'b6\n' >> shared.txt; awk 'NR==1{$0="branch-line"}1' wide.txt > wide.tmp && mv wide.tmp wide.txt; git commit -qam "feat6" )
( cd "$R"; printf 'm6\n' >> shared.txt; awk 'NR==10{$0="main-line"}1' wide.txt > wide.tmp && mv wide.tmp wide.txt; git commit -qam "main 6" )
set +e; "$SCRIPT" "$TMP/wt6" >/dev/null 2>&1; rc=$?; set -e; [[ "$rc" == "3" ]] || fail "case 6 expected exit 3"
( cd "$TMP/wt6"; printf 'r6\n' > shared.txt; git add -A; git commit -qm "throwaway: M1 resolution" )
set +e; SWEEP_INTEGRATE_TEST_DROP_PATH=wide.txt "$SCRIPT" "$TMP/wt6" --resume 2>"$TMP/err7"; rc=$?; set -e
[[ "$rc" != "0" ]] && grep -q "not a clean merge" "$TMP/err7" || { cat "$TMP/err7"; fail "unclean M2 not detected"; }
head6="$(git -C "$TMP/wt6" rev-parse HEAD)"
[[ "$(git -C "$TMP/wt6" rev-parse "$head6^@" | wc -l | tr -d ' ')" == "1" ]] || fail "rollback did not land on single-parent C"
git -C "$TMP/wt6" log -1 --format=%s | grep -q '^chore(integration): pre-resolve' || fail "rollback tip is not C"
[[ -z "$(git -C "$TMP/wt6" status --porcelain)" ]] || fail "rollback left worktree dirty"
[[ "$(git -C "$R" rev-parse main)" != "$head6" ]] || fail "main advanced despite unclean M2"
pass "unclean M2 rolls back to C with non-zero exit; main untouched"

# --- case 7: type change (file on branch, directory on main) in F
git -C "$R" worktree add -q -b feature7 "$TMP/wt7" main
( cd "$TMP/wt7"; printf 'branch\n' > thing; git add thing; git commit -qm "thing as file" )
( cd "$R"; mkdir thing; printf 'main\n' > thing/inner; git add thing; git commit -qm "thing as dir" )
set +e; "$SCRIPT" "$TMP/wt7" >/dev/null 2>&1; rc=$?; set -e; [[ "$rc" == "3" ]] || fail "case 7 expected exit 3"
( cd "$TMP/wt7"; git rm -q --cached thing 2>/dev/null || true; rm -rf thing; mkdir thing; printf 'resolved\n' > thing/inner; git add -A; git commit -qm "throwaway: M1 resolution" )
"$SCRIPT" "$TMP/wt7" --resume 2>"$TMP/err8" || { cat "$TMP/err8"; fail "type-change case failed"; }
M7="$(git -C "$TMP/wt7" rev-parse HEAD)"
[[ -z "$(git -C "$TMP/wt7" diff-tree -c --no-commit-id --name-only -r "$M7")" ]] || fail "type-change: M2 not clean"
[[ "$(git -C "$TMP/wt7" show "$M7:thing/inner")" == "resolved" ]] || fail "type-change resolution lost"
pass "file->directory type change in F handled"

echo "ALL PASSED"
