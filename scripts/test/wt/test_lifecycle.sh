#!/usr/bin/env bash
# scripts/test/wt/test_lifecycle.sh — `wt audit` / `wt sweep` / `wt reconcile` /
# `wt metrics` against a throwaway repository. Every dangerous path is covered:
# dirty, untracked, unmerged, foreign-owned, broken, generated, live-process,
# locked, current-directory and dry-run trees must never be removed; only a
# clean, inactive, fully-landed tree may be, and its ledger lines survive.
set -uo pipefail

GREEN=$'\033[0;32m'
RED=$'\033[0;31m'
NC=$'\033[0m'
PASS=0
FAIL=0

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ORIG_REPO="$(cd "$SCRIPT_DIR/../../.." && pwd)"
WT="$ORIG_REPO/scripts/wt/wt"

ok()   { printf '  %s✓%s %s\n' "$GREEN" "$NC" "$1"; PASS=$((PASS + 1)); }
bad()  { printf '  %s✗%s %s\n' "$RED" "$NC" "$1" >&2; FAIL=$((FAIL + 1)); }
assert_eq()   { [[ "$2" == "$3" ]] && ok "$1" || bad "$1 (expected='$2' actual='$3')"; }
assert_rc()   { [[ "$2" == "$3" ]] && ok "$1" || bad "$1 (expected rc=$2 got rc=$3)"; }
assert_grep() { grep -q -- "$2" <<<"$3" && ok "$1" || bad "$1 (pattern '$2' not found)"; }
assert_nogrep() { grep -q -- "$2" <<<"$3" && bad "$1 (pattern '$2' unexpectedly found)" || ok "$1"; }

TMP="$(mktemp -d -t prismatic-wt-lifecycle-XXXXXX)"
TMP="$(cd "$TMP" && pwd -P)"
cleanup() {
  pkill -f "sleep 3600.*wt-lifecycle-busy" 2>/dev/null || true
  [[ -n "${BUSY_PID:-}" ]] && kill "$BUSY_PID" 2>/dev/null
  rm -rf "$TMP"
}
trap cleanup EXIT

REPO="$TMP/repo"
export WT_PARENT_ROOT="$TMP/worktrees"
export WT_ASSUME_YES=1
export WT_ACTIVE_WINDOW_S=0
export WT_SWEEP_MIN_AGE_S=0
mkdir -p "$WT_PARENT_ROOT"

git init -q -b main "$REPO"
git -C "$REPO" config user.email test@example.com
git -C "$REPO" config user.name Test
mkdir -p "$REPO/.aiad/audit"
printf 'base\n' > "$REPO/base.txt"
printf '{"type":"gate_passed","n":1}\n' > "$REPO/.aiad/audit/commit-gate-passed.jsonl"
printf 'tmp/\n' > "$REPO/.gitignore"
git -C "$REPO" add -A && git -C "$REPO" commit -q -m "base"
cd "$REPO" || exit 1

state_of() { # id -> STATE from audit --json
  "$WT" audit --json 2>/dev/null | jq -r --arg id "$1" '.[] | select(.id==$id) | .state'
}
listed() { git -C "$REPO" worktree list --porcelain | grep -qx "worktree $WT_PARENT_ROOT/$1"; }

# ── fixtures ──────────────────────────────────────────────────────────────
git -C "$REPO" worktree add -q -b landed    "$WT_PARENT_ROOT/landed"    main
git -C "$REPO" worktree add -q -b hidden    "$WT_PARENT_ROOT/hidden"    main
git -C "$REPO" worktree add -q -b dirty     "$WT_PARENT_ROOT/dirty"     main
git -C "$REPO" worktree add -q -b untracked "$WT_PARENT_ROOT/untracked" main
git -C "$REPO" worktree add -q -b ahead     "$WT_PARENT_ROOT/ahead"     main
git -C "$REPO" worktree add -q -b pe        "$WT_PARENT_ROOT/pe"        main
git -C "$REPO" worktree add -q -b ledger    "$WT_PARENT_ROOT/ledger"    main
git -C "$REPO" worktree add -q -b busy      "$WT_PARENT_ROOT/busy"      main
git -C "$REPO" worktree add -q -b foreign   "$WT_PARENT_ROOT/foreign"   main
git -C "$REPO" worktree add -q -b broken    "$WT_PARENT_ROOT/broken"    main
git -C "$REPO" worktree add -q -b mrname    "$WT_PARENT_ROOT/merge-result-lookalike" main
mkdir -p "$REPO/tmp/ci-local"
git -C "$REPO" worktree add -q --detach "$REPO/tmp/ci-local/merge-result-20260101T000000" main

printf 'edit\n' >> "$WT_PARENT_ROOT/dirty/base.txt"
printf 'new\n' > "$WT_PARENT_ROOT/untracked/new.txt"
printf 'ahead\n' > "$WT_PARENT_ROOT/ahead/ahead.txt"
git -C "$WT_PARENT_ROOT/ahead" add -A && git -C "$WT_PARENT_ROOT/ahead" commit -q -m "unmerged work"
# patch-equivalent: same diff lands on main under a different commit
printf 'pe\n' > "$WT_PARENT_ROOT/pe/pe.txt"
git -C "$WT_PARENT_ROOT/pe" add -A && git -C "$WT_PARENT_ROOT/pe" commit -q -m "feature pe"
printf 'pe\n' > "$REPO/pe.txt"
git -C "$REPO" add pe.txt && git -C "$REPO" commit -q -m "feature pe (squash-landed with another message)"
# hidden dirt: a nested untracked file under .aiad/audit/ is invisible to the
# ledger-excluded status (pathspec glob spans "/") but visible to git's full
# status, so sweep must KEEP it via the rc=2 branch and carry on with the loop.
mkdir -p "$WT_PARENT_ROOT/hidden/.aiad/audit/nested"
printf '{"stray":true}\n' > "$WT_PARENT_ROOT/hidden/.aiad/audit/nested/stray.jsonl"
# ledger-only dirt
printf '{"type":"gate_passed","n":2,"from":"ledger-wt"}\n' >> "$WT_PARENT_ROOT/ledger/.aiad/audit/commit-gate-passed.jsonl"
# foreign owner: gitfile points at another repository's worktree metadata
OTHER="$TMP/other"; git clone -q "$REPO" "$OTHER"
git -C "$OTHER" worktree add -q --detach "$TMP/other-wt" main
printf 'gitdir: %s\n' "$(git -C "$TMP/other-wt" rev-parse --absolute-git-dir)" > "$WT_PARENT_ROOT/foreign/.git"
cp "$REPO/pe.txt" "$WT_PARENT_ROOT/foreign/pe.txt"   # clean against the foreign index: only ownership differs
# broken: gitfile gone
rm -f "$WT_PARENT_ROOT/broken/.git"
# live process
( cd "$WT_PARENT_ROOT/busy" && exec sleep 3600 ) &
BUSY_PID=$!
sleep 1

# ── audit ─────────────────────────────────────────────────────────────────
echo "── wt audit ──"
assert_eq "landed tree is LANDED_RETIRABLE"          "LANDED_RETIRABLE" "$(state_of landed)"
assert_eq "hidden nested dirt is LANDED_RETIRABLE by the excluded status" "LANDED_RETIRABLE" "$(state_of hidden)"
assert_eq "dirty tracked file is DIRTY_ABANDONED"    "DIRTY_ABANDONED"  "$(state_of dirty)"
assert_eq "untracked file is DIRTY_ABANDONED"        "DIRTY_ABANDONED"  "$(state_of untracked)"
assert_eq "unmerged commit is UNLANDED"              "UNLANDED"         "$(state_of ahead)"
assert_eq "patch-equivalent commit is LANDED_RETIRABLE" "LANDED_RETIRABLE" "$(state_of pe)"
assert_eq "ledger-only dirt still counts as landed"  "LANDED_RETIRABLE" "$(state_of ledger)"
assert_eq "live process makes ACTIVE"                "ACTIVE"           "$(state_of busy)"
assert_eq "gitfile gone is BROKEN"                   "BROKEN"           "$(state_of broken)"
assert_eq "merge-result under tmp/ci-local is GENERATED" "GENERATED"    "$(state_of merge-result-20260101T000000)"
assert_eq "merge-result name elsewhere is not GENERATED" "LANDED_RETIRABLE" "$(state_of merge-result-lookalike)"
foreign_owner="$("$WT" audit --json 2>/dev/null | jq -r '.[] | select(.id=="foreign") | .owner_ok')"
assert_eq "foreign gitfile: owner_ok=false"          "false" "$foreign_owner"
"$WT" audit --check >/dev/null 2>&1; assert_rc "audit --check exits 2 with a broken tree" 2 $?
table="$("$WT" audit 2>&1)"
assert_grep "table shows STATE column"  "LANDED_RETIRABLE" "$table"
assert_grep "table summary line"        "summary:" "$table"

# ── sweep dry-run never mutates ───────────────────────────────────────────
echo "── wt sweep (dry-run) ──"
before="$(git -C "$REPO" worktree list --porcelain | git hash-object --stdin)"
dry="$("$WT" sweep 2>&1)"
after="$(git -C "$REPO" worktree list --porcelain | git hash-object --stdin)"
assert_eq "dry-run leaves git worktree list unchanged" "$before" "$after"
assert_grep "dry-run marks landed tree RETIRE"        "RETIRE  landed" "$dry"
assert_grep "dry-run keeps dirty (reason)"            "KEEP    dirty.*DIRTY_ABANDONED" "$dry"
assert_grep "dry-run keeps untracked"                 "KEEP    untracked" "$dry"
assert_grep "dry-run keeps unmerged"                  "KEEP    ahead.*UNLANDED" "$dry"
assert_grep "dry-run keeps busy (live process)"       "KEEP    busy.*ACTIVE" "$dry"
assert_grep "dry-run keeps broken"                    "KEEP    broken.*BROKEN" "$dry"
assert_grep "dry-run keeps generated"                 "KEEP    merge-result-20260101T000000.*GENERATED" "$dry"
assert_grep "dry-run keeps foreign owner"             "KEEP    foreign.*owning repository unproven" "$dry"
listed dirty && ok "dirty tree still present after dry-run" || bad "dry-run removed dirty tree"
listed landed && ok "landed tree still present after dry-run" || bad "dry-run removed landed tree"

# ── sweep lock ─────────────────────────────────────────────────────────────
echo "── wt sweep lock ──"
mkdir -p "$REPO/.claude/worktrees/.sweep.lock"; printf '%s' "$$" > "$REPO/.claude/worktrees/.sweep.lock/pid"
"$WT" sweep --apply >/dev/null 2>&1; assert_rc "live lock holder: sweep --apply exits 3" 3 $?
listed landed && ok "locked sweep removed nothing" || bad "locked sweep removed a tree"
printf '999999' > "$REPO/.claude/worktrees/.sweep.lock/pid"

# ── sweep --apply ─────────────────────────────────────────────────────────
echo "── wt sweep --apply ──"
# registry entries for landed + pe so archive/status can be asserted
# shellcheck source=../../wt/lib.sh
source "$ORIG_REPO/scripts/wt/lib.sh"
wt_meta_init landed "$WT_PARENT_ROOT/landed" landed main "$(git -C "$REPO" rev-parse main)" claude landed
wt_meta_init dirty  "$WT_PARENT_ROOT/dirty"  dirty  main "$(git -C "$REPO" rev-parse main)" claude dirty
out="$("$WT" sweep --apply --delete-landed-branches 2>&1)"
[[ -n "${WT_TEST_DEBUG:-}" ]] && printf '%s\n' "$out" >&2
assert_grep "landed tree retired"                     "RETIRED landed" "$out"
assert_grep "hidden non-ledger dirt is KEPT (rc=2 branch reachable under set -e)" "\[hidden\] git sees non-ledger changes" "$out"
listed hidden && ok "hidden tree survived --apply" || bad "hidden tree was removed"
assert_grep "landed branch deleted (ancestor of main)" "RETIRED landed.*deleted-local" "$out"
assert_grep "patch-equivalent tree retired"           "RETIRED pe" "$out"
assert_grep "patch-equivalent branch kept (not an ancestor)" "RETIRED pe.*kept" "$out"
assert_grep "ledger-only tree retired"                "RETIRED ledger" "$out"
assert_grep "lookalike retired (not generated)"       "RETIRED merge-result-lookalike" "$out"
listed landed && bad "landed tree still listed after --apply" || ok "landed tree removed from git"
[[ -d "$WT_PARENT_ROOT/landed" ]] && bad "landed directory still on disk" || ok "landed directory removed"
listed dirty && ok "dirty tree survived --apply" || bad "dirty tree was removed"
listed untracked && ok "untracked tree survived --apply" || bad "untracked tree was removed"
listed ahead && ok "unmerged tree survived --apply" || bad "unmerged tree was removed"
listed busy && ok "busy tree survived --apply" || bad "busy tree was removed"
listed foreign && ok "foreign-owned tree survived --apply" || bad "foreign-owned tree was removed"
[[ -d "$REPO/tmp/ci-local/merge-result-20260101T000000" ]] && ok "generated tree survived --apply" || bad "generated tree was removed"
git -C "$REPO" show-ref --verify --quiet refs/heads/landed; assert_rc "landed branch gone" 1 $?
git -C "$REPO" show-ref --verify --quiet refs/heads/pe;     assert_rc "pe branch kept" 0 $?
git -C "$REPO" show-ref --verify --quiet refs/heads/ahead;  assert_rc "ahead branch kept" 0 $?
[[ -f "$REPO/.claude/worktrees/archive/landed.json" ]] && ok "registry entry archived" || bad "registry entry not archived"
assert_eq "archived status is merged" "merged" "$(jq -r .status "$REPO/.claude/worktrees/archive/landed.json" 2>/dev/null)"
[[ -f "$REPO/.claude/worktrees/active/dirty.json" ]] && ok "dirty registry entry untouched" || bad "dirty registry entry vanished"
ledger_copy="$(ls "$REPO"/.claude/worktrees/predelete/ledger.*.ledger.jsonl 2>/dev/null | head -n 1)"
[[ -n "$ledger_copy" ]] && ok "ledger lines preserved to predelete" || bad "ledger lines not preserved"
assert_grep "preserved ledger contains the added line" '"from":"ledger-wt"' "$(cat "${ledger_copy:-/dev/null}")"
assert_grep "swept event logged" '"event":"worktree.swept"' "$(cat "$REPO/.claude/worktrees/events.jsonl")"
[[ -d "$REPO/.claude/worktrees/.sweep.lock" ]] && bad "sweep lock left behind" || ok "sweep lock released"
git -C "$REPO" worktree list --porcelain | grep -q "^worktree $WT_PARENT_ROOT/broken" && ok "broken metadata NOT pruned" || bad "broken metadata was pruned"

# ── sweep --apply from inside a candidate ─────────────────────────────────
echo "── wt sweep --apply (current directory guard) ──"
git -C "$REPO" worktree add -q -b landed3 "$WT_PARENT_ROOT/landed3" main
# the test shell's own cwd is a live process inside the tree, so the tree is
# ACTIVE before the explicit cwd guard is even consulted; the guard is defence
# in depth for environments without lsof. Either reason must keep the tree.
out="$(cd "$WT_PARENT_ROOT/landed3" && "$WT" sweep --apply 2>&1)"
assert_grep "current directory is kept" "KEEP    landed3" "$out"
listed landed3 && ok "current-directory tree survived" || bad "current-directory tree was removed"

# ── retire (dirty tree with a rescue ref) ─────────────────────────────────
echo "── wt retire ──"
# snapshot dirty's state into refs/heads/rescue/dirty exactly as scripts do: HEAD + add -A
RIDX="$(mktemp -t wt-test-ridx-XXXXXX)"; rm -f "$RIDX"
( cd "$WT_PARENT_ROOT/dirty" && GIT_INDEX_FILE="$RIDX" git read-tree HEAD && GIT_INDEX_FILE="$RIDX" git add -A -- . )
RTREE="$(cd "$WT_PARENT_ROOT/dirty" && GIT_INDEX_FILE="$RIDX" git write-tree)"; rm -f "$RIDX"
RCOMMIT="$(git -C "$REPO" commit-tree "$RTREE" -p "$(git -C "$WT_PARENT_ROOT/dirty" rev-parse HEAD)" -m rescue)"
git -C "$REPO" update-ref refs/heads/rescue/dirty "$RCOMMIT"
"$WT" retire dirty >/dev/null 2>&1; assert_rc "retire without --rescued-as is refused" 64 $?
timeout 10 "$WT" retire dirty --rescued-as >/dev/null 2>&1; assert_rc "trailing --rescued-as without a value is refused (64), not an infinite loop" 64 $?
timeout 10 "$WT" retire dirty --rescued-as refs/heads/rescue/dirty --reason >/dev/null 2>&1; assert_rc "trailing --reason without a value is refused (64), not an infinite loop" 64 $?
"$WT" retire dirty --rescued-as refs/heads/rescue/untracked >/dev/null 2>&1; assert_rc "retire with an unknown ref is refused" 1 $?
"$WT" retire dirty --rescued-as main >/dev/null 2>&1; assert_rc "retire against a ref that lacks the dirty state is refused" 1 $?
ORPHAN="$(git -C "$REPO" commit-tree "$RTREE" -m "same tree, no history")"   # tree matches, HEAD not contained
git -C "$REPO" update-ref refs/heads/rescue/orphan "$ORPHAN"
"$WT" retire dirty --rescued-as refs/heads/rescue/orphan >/dev/null 2>&1; assert_rc "retire against a same-tree ref that does not contain HEAD is refused" 1 $?
listed dirty && ok "refused retire left the tree in place" || bad "refused retire removed the tree"
"$WT" retire dirty --rescued-as refs/heads/rescue/dirty --dry-run >/dev/null 2>&1; assert_rc "retire --dry-run succeeds" 0 $?
listed dirty && ok "dry-run retire removed nothing" || bad "dry-run retire removed the tree"
printf 'later edit\n' >> "$WT_PARENT_ROOT/dirty/base.txt"
"$WT" retire dirty --rescued-as refs/heads/rescue/dirty >/dev/null 2>&1; assert_rc "retire refuses when the tree drifted after the rescue" 1 $?
listed dirty && ok "drifted tree kept" || bad "drifted tree removed"
printf 'base\nedit\n' > "$WT_PARENT_ROOT/dirty/base.txt"
"$WT" retire dirty --rescued-as refs/heads/rescue/dirty --reason "test" >/dev/null 2>&1; assert_rc "retire succeeds once tree == rescue ref" 0 $?
listed dirty && bad "retired tree still listed" || ok "retired tree removed"
git -C "$REPO" show-ref --verify --quiet refs/heads/dirty; assert_rc "retire keeps the branch" 0 $?
git -C "$REPO" show-ref --verify --quiet refs/heads/rescue/dirty; assert_rc "retire keeps the rescue ref" 0 $?
assert_eq "retired registry entry archived as abandoned" "abandoned" "$(jq -r .status "$REPO/.claude/worktrees/archive/dirty.json" 2>/dev/null)"
assert_eq "retired registry entry records rescue_ref" "refs/heads/rescue/dirty" "$(jq -r .rescue_ref "$REPO/.claude/worktrees/archive/dirty.json" 2>/dev/null)"
assert_grep "retired event logged" '"event":"worktree.retired"' "$(cat "$REPO/.claude/worktrees/events.jsonl")"
"$WT" retire busy --rescued-as refs/heads/rescue/dirty >/dev/null 2>&1; assert_rc "retire refuses a tree with a live process" 1 $?
listed busy && ok "busy tree survived retire" || bad "busy tree removed by retire"

# ── reconcile ─────────────────────────────────────────────────────────────
echo "── wt reconcile ──"
wt_meta_init gone "$WT_PARENT_ROOT/gone" gone main "$(git -C "$REPO" rev-parse main)" claude gone
git -C "$REPO" worktree add -q -b landed2 "$WT_PARENT_ROOT/landed2" main
git -C "$REPO" worktree add -q -b aliased "$WT_PARENT_ROOT/aliased-dir" main
wt_meta_init aliased-id "$WT_PARENT_ROOT/aliased-dir" aliased main "$(git -C "$REPO" rev-parse main)" claude aliased
dry="$("$WT" reconcile 2>&1)"
assert_nogrep "no second id for an aliased path" "would register aliased-dir" "$dry"
assert_eq "audit shows the aliased tree as registered" "active" "$("$WT" audit --json 2>/dev/null | jq -r '.[] | select(.id=="aliased-dir") | .registry')"
assert_grep "dry-run would register unlisted tree"   "would register landed2" "$dry"
assert_grep "dry-run would archive gone entry"       "would archive stale gone" "$dry"
[[ -f "$REPO/.claude/worktrees/active/landed2.json" ]] && bad "dry-run created metadata" || ok "dry-run created nothing"
"$WT" reconcile --apply >/dev/null 2>&1
[[ -f "$REPO/.claude/worktrees/active/landed2.json" ]] && ok "apply registered landed2" || bad "apply did not register landed2"
assert_eq "registered id equals directory name" "landed2" "$(jq -r .id "$REPO/.claude/worktrees/active/landed2.json")"
[[ -f "$REPO/.claude/worktrees/archive/gone.json" ]] && ok "apply archived gone entry" || bad "gone entry not archived"
assert_eq "gone entry status stale" "stale" "$(jq -r .status "$REPO/.claude/worktrees/archive/gone.json")"
"$WT" reconcile --apply >/dev/null 2>&1
assert_eq "landed2 marked merged on next apply" "merged" "$(jq -r .status "$REPO/.claude/worktrees/active/landed2.json")"
clean_out="$("$WT" clean --dry-run 2>&1)"
assert_grep "wt clean now sees the merged tree" "landed2.*merged" "$clean_out"

# ── metrics ───────────────────────────────────────────────────────────────
echo "── wt metrics ──"
m="$("$WT" metrics --json 2>/dev/null)"
assert_eq "metrics removed count" "4" "$(jq -r .removed <<<"$m")"
assert_eq "metrics current_total matches git" "$(git -C "$REPO" worktree list --porcelain | grep -c '^worktree ' | awk '{print $1-1}')" "$(jq -r .current_total <<<"$m")"

# ── audit --check after convergence ───────────────────────────────────────
echo "── wt audit --check ──"
"$WT" audit --check >/dev/null 2>&1; assert_rc "still 2: broken + unregistered remain" 2 $?

printf '\n%d passed, %d failed\n' "$PASS" "$FAIL"
[[ "$FAIL" == "0" ]]
