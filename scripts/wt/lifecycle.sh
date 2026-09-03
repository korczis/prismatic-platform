#!/usr/bin/env bash
# scripts/wt/lifecycle.sh — Worktree OS lifecycle: audit, sweep, reconcile, metrics.
#
# Sourced by scripts/wt/wt after lib.sh and operations.sh. Adds the operator view
# that the registry alone cannot give: `git worktree list --porcelain` is the truth
# for WHAT exists, git history against the merge target is the truth for WHAT
# LANDED, live process cwds are the truth for WHAT IS IN USE. The registry JSON is
# reconciled against those, never trusted over them.
#
# Why this file exists (measured 2026-09-01, issue #2075): 46 registered worktrees,
# 13 of them unknown to the registry, 33 registry entries all still "active"
# although 24 of their branches had landed through GitLab MRs weeks earlier.
# `wt clean` only ever saw registry status merged/abandoned, and nothing ever
# set "merged" for an MR landing, so nothing was ever a cleanup candidate.
#
# Lifecycle STATE (first match wins, see wt_lifecycle_state):
#   BROKEN              path missing, gitfile unreadable, or HEAD unresolvable
#   GENERATED           merge-result gate worktree under tmp/ci-local (owned by
#                       scripts/ci/quality-merge-result.sh GC, only reported here)
#   ACTIVE              live process cwd inside the tree, rebase/merge in progress,
#                       or a commit / dirty edit younger than WT_ACTIVE_WINDOW_S
#   DIRTY_ABANDONED     uncommitted work (ledgers excluded) and no activity signal
#   UNLANDED            commits whose patches are absent from the merge target
#   LANDED_RETIRABLE    clean, inactive, every patch already in the merge target
#
# Only LANDED_RETIRABLE is ever eligible for `wt sweep --apply`, and only when
# every independent deletion signal is positive (see _wt_sweep_eligible). Any
# unknown answer means skip. `git worktree prune` is never run here.

WT_ACTIVE_WINDOW_S="${WT_ACTIVE_WINDOW_S:-86400}"
WT_SWEEP_MIN_AGE_S="${WT_SWEEP_MIN_AGE_S:-86400}"

# ──────────────────────────────────────────────────────────────────────────
# Primary sources
# ──────────────────────────────────────────────────────────────────────────

_wt_lc_base() {
  # Merge target for landed/unlanded decisions. origin/main when it resolves
  # (the canonical remote branch), else main. Override with --base.
  local repo_root="$1" base="${2:-}"
  if [[ -n "$base" ]]; then printf '%s' "$base"; return 0; fi
  if git -C "$repo_root" rev-parse --verify --quiet origin/main >/dev/null 2>&1; then
    printf 'origin/main'
  else
    printf 'main'
  fi
}

_wt_lc_live_cwds() {
  # Every live process cwd, one absolute path per line. `lsof -F n` prints
  # "n<path>" records; a missing lsof yields nothing, which the caller treats
  # as "unknown" (fail closed) rather than "no process".
  if ! command -v lsof >/dev/null 2>&1; then return 1; fi
  lsof -a -d cwd -F n 2>/dev/null | sed -n 's/^n//p' | sort -u
}

_wt_lc_git_worktrees() {
  # path<TAB>head<TAB>branch(or empty)<TAB>flags for every LINKED worktree.
  # flags: "detached", "prunable", "locked" joined by ",".
  local repo_root="$1"
  git -C "$repo_root" worktree list --porcelain 2>/dev/null | awk -v root="$repo_root" '
    function flush() {
      if (p != "" && p != root) printf "%s\t%s\t%s\t%s\n", p, h, b, f
      p = ""; h = ""; b = ""; f = ""
    }
    /^worktree /   { flush(); p = substr($0, 10) }
    /^HEAD /       { h = substr($0, 6) }
    /^branch /     { b = substr($0, 8); sub("^refs/heads/", "", b) }
    /^detached/    { f = (f == "" ? "detached" : f ",detached") }
    /^prunable/    { f = (f == "" ? "prunable" : f ",prunable") }
    /^locked/      { f = (f == "" ? "locked" : f ",locked") }
    END            { flush() }'
}

_wt_lc_owning_gitdir_ok() {
  # 0 when <path>/.git is a gitfile whose gitdir lives under THIS repo's
  # .git/worktrees. Anything else (directory .git = another repository,
  # unreadable file, foreign gitdir) is 1: ownership unproven.
  local path="$1" repo_root="$2" gitfile gitdir common
  gitfile="$path/.git"
  [[ -f "$gitfile" ]] || return 1
  gitdir="$(sed -n 's/^gitdir: //p' "$gitfile" 2>/dev/null | head -n 1)"
  [[ -n "$gitdir" ]] || return 1
  common="$(_wt_canon "$repo_root")/.git/worktrees/"
  case "$(_wt_canon "$(dirname "$gitdir")")/" in
    "$common"*) return 0 ;;
  esac
  # Canonicalising a missing gitdir returns the raw string; compare that too.
  case "$gitdir" in
    "$repo_root/.git/worktrees/"*) return 0 ;;
  esac
  return 1
}

_wt_lc_registry_id_for_path() {
  # Prints the id of the active registry entry whose path equals the given path
  # (canonicalised), or nothing.
  local path="$1" want f p
  want="$(_wt_canon "$path")"
  shopt -s nullglob
  for f in "$(wt_active_dir)"/*.json; do
    p="$(jq -r '.path' "$f" 2>/dev/null)"
    if [[ "$p" == "$path" || "$(_wt_canon "$p")" == "$want" ]]; then
      jq -r '.id' "$f"; return 0
    fi
  done
  return 0
}

_wt_lc_registry_status() {
  # Registry status for an id: active-file status, "archived", or "none".
  local id="$1" f
  f="$(wt_meta_path "$id")"
  if [[ -f "$f" ]]; then jq -r '.status // "unknown"' "$f" 2>/dev/null; return 0; fi
  f="$(wt_meta_archive_path "$id")"
  if [[ -f "$f" ]]; then printf 'archived'; return 0; fi
  printf 'none'
}

_wt_lc_op_state() {
  # rebase / merge / cherry-pick / bisect in progress inside the worktree's git dir.
  local path="$1" gd
  gd="$(git -C "$path" rev-parse --absolute-git-dir 2>/dev/null)" || return 0
  local s=""
  [[ -d "$gd/rebase-merge" || -d "$gd/rebase-apply" ]] && s="rebase"
  [[ -f "$gd/MERGE_HEAD" ]] && s="${s:+$s,}merge"
  [[ -f "$gd/CHERRY_PICK_HEAD" ]] && s="${s:+$s,}cherry-pick"
  [[ -f "$gd/BISECT_LOG" ]] && s="${s:+$s,}bisect"
  printf '%s' "$s"
}

_wt_lc_newest_dirty_epoch() {
  # Newest mtime among dirty (tracked-modified or untracked) paths, ledgers
  # excluded. Empty when the tree is clean.
  local path="$1" newest=0 p m
  while IFS= read -r p; do
    [[ -z "$p" ]] && continue
    m="$(stat -f '%m' "$path/$p" 2>/dev/null || stat -c '%Y' "$path/$p" 2>/dev/null || printf '0')"
    (( m > newest )) && newest="$m"
  done < <(wt_dirty_status "$path" | awk '{print $NF}')
  (( newest > 0 )) && printf '%s' "$newest"
}

# ──────────────────────────────────────────────────────────────────────────
# Row builder + state machine
# ──────────────────────────────────────────────────────────────────────────

wt_lifecycle_state() {
  # Args: exists head_ok generated active dirty cherry_unique ahead
  local exists="$1" head_ok="$2" generated="$3" active="$4" dirty="$5" cherry_unique="$6" ahead="$7"
  if [[ "$exists" != "1" || "$head_ok" != "1" ]]; then printf 'BROKEN'; return; fi
  if [[ "$generated" == "1" ]]; then printf 'GENERATED'; return; fi
  if [[ "$active" == "1" ]]; then printf 'ACTIVE'; return; fi
  if [[ "$dirty" -gt 0 ]]; then printf 'DIRTY_ABANDONED'; return; fi
  if [[ "$cherry_unique" == "?" || "$ahead" == "?" ]]; then printf 'BROKEN'; return; fi
  if [[ "$cherry_unique" -gt 0 ]]; then printf 'UNLANDED'; return; fi
  printf 'LANDED_RETIRABLE'
}

_wt_lc_row() {
  # Emits one JSON object for a linked worktree. Args: repo_root base path head branch flags live_cwds_file
  local repo_root="$1" base="$2" path="$3" head="$4" branch="$5" flags="$6" cwds_file="$7"
  local id exists=0 head_ok=0 generated=0 dirty=0 ahead="?" behind="?" cherry_unique="?" cherry_equiv="?"
  local live_proc=0 live_unknown=0 op_state="" last_commit_epoch="" dirty_epoch="" age_s="" active=0 reg owner_ok=0
  id="$(basename "$path")"
  [[ -d "$path" ]] && exists=1
  case "$path" in */tmp/ci-local/merge-result-*) generated=1 ;; esac
  reg="$(_wt_lc_registry_status "$id")"
  if [[ "$reg" == "none" ]]; then
    local alias_id; alias_id="$(_wt_lc_registry_id_for_path "$path")"
    [[ -n "$alias_id" ]] && reg="$(_wt_lc_registry_status "$alias_id")"
  fi
  if [[ "$exists" == "1" ]]; then
    _wt_lc_owning_gitdir_ok "$path" "$repo_root" && owner_ok=1
    if git -C "$path" rev-parse --verify --quiet HEAD >/dev/null 2>&1; then head_ok=1; fi
  fi
  if [[ "$head_ok" == "1" ]]; then
    dirty="$(wt_dirty_count "$path")"
    op_state="$(_wt_lc_op_state "$path")"
    last_commit_epoch="$(git -C "$path" log -1 --format=%ct HEAD 2>/dev/null || printf '')"
    dirty_epoch="$(_wt_lc_newest_dirty_epoch "$path")"
    if read -r behind ahead < <(git -C "$repo_root" rev-list --left-right --count "$base...$head" 2>/dev/null); then
      :
    else
      behind="?"; ahead="?"
    fi
    if [[ "$ahead" == "0" ]]; then
      cherry_unique=0; cherry_equiv=0
    elif [[ "$ahead" != "?" ]]; then
      local cherry
      if cherry="$(git -C "$repo_root" cherry "$base" "$head" 2>/dev/null)"; then
        cherry_unique="$(printf '%s\n' "$cherry" | grep -c '^+' || true)"
        cherry_equiv="$(printf '%s\n' "$cherry" | grep -c '^-' || true)"
      fi
    fi
  fi
  if [[ -s "$cwds_file" ]]; then
    if grep -qF -- "$(_wt_canon "$path")" "$cwds_file" 2>/dev/null || grep -qF -- "$path" "$cwds_file" 2>/dev/null; then
      live_proc=1
    fi
  else
    live_unknown=1
  fi
  local now; now="$(date +%s)"
  local newest="${last_commit_epoch:-0}"
  [[ -n "$dirty_epoch" ]] && (( dirty_epoch > newest )) && newest="$dirty_epoch"
  if (( newest > 0 )); then age_s=$(( now - newest )); fi
  if [[ "$live_proc" == "1" || -n "$op_state" ]]; then active=1
  elif [[ -n "$age_s" ]] && (( age_s < WT_ACTIVE_WINDOW_S )); then active=1
  fi
  local state
  state="$(wt_lifecycle_state "$exists" "$head_ok" "$generated" "$active" "$dirty" "$cherry_unique" "$ahead")"
  jq -nc \
    --arg id "$id" --arg path "$path" --arg branch "$branch" --arg head "$head" --arg flags "$flags" \
    --arg base "$base" --arg state "$state" --arg registry "$reg" --arg op_state "$op_state" \
    --arg ahead "$ahead" --arg behind "$behind" --arg cherry_unique "$cherry_unique" --arg cherry_equiv "$cherry_equiv" \
    --argjson dirty "$dirty" --argjson exists "$exists" --argjson head_ok "$head_ok" --argjson owner_ok "$owner_ok" \
    --argjson live_proc "$live_proc" --argjson live_unknown "$live_unknown" --argjson generated "$generated" \
    --arg age_s "${age_s:-}" --arg last_commit_epoch "${last_commit_epoch:-}" \
    '{id:$id, path:$path, branch:$branch, head:$head, flags:$flags, base:$base, state:$state,
      registry:$registry, op_state:$op_state,
      ahead:($ahead|tonumber? // $ahead), behind:($behind|tonumber? // $behind),
      cherry_unique:($cherry_unique|tonumber? // $cherry_unique), cherry_equiv:($cherry_equiv|tonumber? // $cherry_equiv),
      dirty:$dirty, exists:($exists==1), head_ok:($head_ok==1), owner_ok:($owner_ok==1),
      live_process:($live_proc==1), live_process_unknown:($live_unknown==1), generated:($generated==1),
      age_s:($age_s|tonumber? // null), last_commit_epoch:($last_commit_epoch|tonumber? // null)}'
}

wt_lifecycle_rows() {
  # All linked worktrees as JSON lines. Args: repo_root base
  local repo_root="$1" base="$2" cwds_file
  cwds_file="$(mktemp -t wt-cwds-XXXXXX)"
  _wt_lc_live_cwds > "$cwds_file" || : > "$cwds_file"
  local path head branch flags
  while IFS=$'\t' read -r path head branch flags; do
    [[ -z "$path" ]] && continue
    _wt_lc_row "$repo_root" "$base" "$path" "$head" "$branch" "$flags" "$cwds_file"
  done < <(_wt_lc_git_worktrees "$repo_root")
  rm -f "$cwds_file"
}

_wt_lc_age_human() {
  local s="$1"
  [[ -z "$s" || "$s" == "null" ]] && { printf '?'; return; }
  if (( s < 3600 )); then printf '%dm' $(( s / 60 ))
  elif (( s < 86400 )); then printf '%dh' $(( s / 3600 ))
  else printf '%dd' $(( s / 86400 )); fi
}

# ──────────────────────────────────────────────────────────────────────────
# wt audit
# ──────────────────────────────────────────────────────────────────────────

wt_audit() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt audit [--json] [--check] [--base <ref>]

Lifecycle view of every linked git worktree (the registry is NOT the source):
  WORKTREE  AGE  DIRTY  AHEAD  ACTIVE  STATE  REGISTRY

AGE    = time since the newest of (HEAD commit, newest dirty edit)
DIRTY  = uncommitted paths, append-only ledgers excluded
AHEAD  = commits ahead of the merge target / patches not in it (e.g. 3/1)
ACTIVE = live process cwd inside the tree, or an in-progress rebase/merge, or
         edits younger than WT_ACTIVE_WINDOW_S (default 86400)
STATE  = BROKEN | GENERATED | ACTIVE | DIRTY_ABANDONED | UNLANDED | LANDED_RETIRABLE

--json   one JSON array with every field
--check  exit 1 when any LANDED_RETIRABLE or DIRTY_ABANDONED tree exists,
         exit 2 when any BROKEN tree or unregistered tree exists (0 = converged)
--base   merge target (default: origin/main when it resolves, else main)
EOF
    return 0
  fi
  _wt_require_jq
  local as_json=0 check=0 base="" a
  while [[ $# -gt 0 ]]; do
    a="$1"; shift
    case "$a" in
      --json) as_json=1 ;;
      --check) check=1 ;;
      --base) base="${1:-}"; shift || true ;;
      *) wt_error "wt audit: unknown argument $a"; return 64 ;;
    esac
  done
  local repo_root; repo_root="$(wt_repo_root)" || wt_die "not a git repository"
  base="$(_wt_lc_base "$repo_root" "$base")"
  git -C "$repo_root" rev-parse --verify --quiet "$base" >/dev/null 2>&1 || wt_die "merge target '$base' does not resolve"

  local rows; rows="$(wt_lifecycle_rows "$repo_root" "$base")"
  if [[ "$as_json" == "1" ]]; then
    printf '%s\n' "$rows" | jq -s '.'
  else
    printf '%s%-58s %-5s %-6s %-7s %-7s %-17s %s%s\n' "$WT_CYAN" "WORKTREE" "AGE" "DIRTY" "AHEAD" "ACTIVE" "STATE" "REGISTRY" "$WT_NC" >&2
    printf '%s\n' "$rows" | jq -r '[.id, (.age_s // "null"|tostring), (.dirty|tostring), ((.ahead|tostring) + "/" + (.cherry_unique|tostring)), (if .live_process then "proc" elif .state=="ACTIVE" then "yes" else "no" end), .state, .registry] | @tsv' \
      | while IFS=$'\t' read -r id age dirty ahead active state reg; do
          printf '%-58s %-5s %-6s %-7s %-7s %-17s %s\n' "${id:0:58}" "$(_wt_lc_age_human "$age")" "$dirty" "$ahead" "$active" "$state" "$reg"
        done
    printf '\n%ssummary:%s %s   base=%s\n' "$WT_CYAN" "$WT_NC" \
      "$(printf '%s\n' "$rows" | jq -rs 'group_by(.state) | map("\(.[0].state)=\(length)") | join(" ")')" "$base" >&2
  fi

  if [[ "$check" == "1" ]]; then
    local broken unreg leaked
    broken="$(printf '%s\n' "$rows" | jq -s '[.[] | select(.state=="BROKEN")] | length')"
    unreg="$(printf '%s\n' "$rows" | jq -s '[.[] | select(.registry=="none" and .generated==false)] | length')"
    leaked="$(printf '%s\n' "$rows" | jq -s '[.[] | select(.state=="LANDED_RETIRABLE" or .state=="DIRTY_ABANDONED")] | length')"
    if (( broken > 0 || unreg > 0 )); then
      wt_error "audit --check: broken=$broken unregistered=$unreg (run: wt reconcile)"; return 2
    fi
    if (( leaked > 0 )); then
      wt_warn "audit --check: $leaked leaked worktree(s) (run: wt sweep)"; return 1
    fi
    wt_ok "audit --check: converged"
  fi
  return 0
}

# ──────────────────────────────────────────────────────────────────────────
# wt sweep
# ──────────────────────────────────────────────────────────────────────────

_wt_sweep_eligible() {
  # Prints "ok" or the first failing reason. Every signal must be positive;
  # an unknown is a failure. Args: row_json repo_root cwd_canon
  local row="$1" repo_root="$2" cwd_canon="$3"
  local v
  v="$(printf '%s' "$row" | jq -r '.state')";            [[ "$v" == "LANDED_RETIRABLE" ]] || { printf 'state=%s' "$v"; return; }
  v="$(printf '%s' "$row" | jq -r '.exists')";           [[ "$v" == "true" ]] || { printf 'path missing'; return; }
  v="$(printf '%s' "$row" | jq -r '.head_ok')";          [[ "$v" == "true" ]] || { printf 'HEAD unresolvable'; return; }
  v="$(printf '%s' "$row" | jq -r '.owner_ok')";         [[ "$v" == "true" ]] || { printf 'owning repository unproven'; return; }
  v="$(printf '%s' "$row" | jq -r '.live_process_unknown')"; [[ "$v" == "false" ]] || { printf 'live-process check unavailable'; return; }
  v="$(printf '%s' "$row" | jq -r '.live_process')";     [[ "$v" == "false" ]] || { printf 'live process'; return; }
  v="$(printf '%s' "$row" | jq -r '.op_state')";         [[ -z "$v" ]] || { printf 'operation in progress: %s' "$v"; return; }
  v="$(printf '%s' "$row" | jq -r '.dirty')";            [[ "$v" == "0" ]] || { printf 'dirty=%s' "$v"; return; }
  v="$(printf '%s' "$row" | jq -r '.cherry_unique')";    [[ "$v" == "0" ]] || { printf 'unlanded patches=%s' "$v"; return; }
  v="$(printf '%s' "$row" | jq -r '.generated')";        [[ "$v" == "false" ]] || { printf 'generated (merge-result GC owns it)'; return; }
  v="$(printf '%s' "$row" | jq -r '.age_s // empty')";   [[ -n "$v" ]] || { printf 'age unknown'; return; }
  (( v >= WT_SWEEP_MIN_AGE_S )) || { printf 'younger than WT_SWEEP_MIN_AGE_S (%ss)' "$v"; return; }
  v="$(printf '%s' "$row" | jq -r '.flags')";            [[ "$v" != *locked* ]] || { printf 'locked'; return; }
  v="$(printf '%s' "$row" | jq -r '.path')"
  local path_canon; path_canon="$(_wt_canon "$v")"
  [[ "$path_canon" != "$cwd_canon" && "$cwd_canon" != "$path_canon/"* ]] || { printf 'is the current directory'; return; }
  local parent_canon repo_canon
  parent_canon="$(_wt_canon "$(wt_parent_root)")"; repo_canon="$(_wt_canon "$repo_root")"
  case "$path_canon/" in
    "$parent_canon/"*|"$repo_canon/.claude/worktrees/"*) ;;
    *) printf 'outside the worktree roots'; return ;;
  esac
  printf 'ok'
}

_wt_sweep_ledger_only_dirt() {
  # Prints the ADDED lines of dirty append-only ledgers. Exit 0 when git's full
  # status shows nothing but .aiad/audit/*.jsonl modifications (or nothing at
  # all), exit 2 when any other path is dirty by git's account.
  local path="$1" full other
  full="$(git -C "$path" status --porcelain --untracked-files=all 2>/dev/null)"
  [[ -z "$full" ]] && return 0
  other="$(printf '%s\n' "$full" | awk '{print $NF}' | grep -vE '^\.aiad/audit/[^/]+\.jsonl$' || true)"
  [[ -z "$other" ]] || return 2
  git -C "$path" diff --no-color -- '.aiad/audit/*.jsonl' 2>/dev/null | grep -E '^\+[^+]' | sed 's/^+//'
  return 0
}

_wt_sweep_lock_acquire() {
  local lock="$1"
  if mkdir "$lock" 2>/dev/null; then printf '%s' "$$" > "$lock/pid"; return 0; fi
  local pid; pid="$(cat "$lock/pid" 2>/dev/null || true)"
  if [[ -n "$pid" ]] && ! kill -0 "$pid" 2>/dev/null; then
    wt_warn "reclaiming sweep lock from dead pid $pid"
    rm -rf "$lock"; mkdir "$lock" 2>/dev/null && { printf '%s' "$$" > "$lock/pid"; return 0; }
  fi
  return 1
}

wt_sweep() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt sweep [--apply] [--base <ref>] [--delete-landed-branches]

Dry run by default: prints, per worktree, RETIRE / KEEP and the reason.

--apply   retire every eligible worktree. Eligible means ALL of:
            state LANDED_RETIRABLE (clean, inactive, no unlanded patch),
            HEAD resolvable, gitfile owned by this repository, no live process,
            live-process check available, no rebase/merge in progress,
            older than WT_SWEEP_MIN_AGE_S (default 86400), not locked,
            not the current directory, inside the worktree roots.
          Retirement = registry backup to predelete/, `git worktree remove` (--force
          only when the sole difference git sees is an append-only .aiad/audit
          ledger, whose added lines are first copied to predelete/<id>.<ts>.ledger.jsonl),
          registry status "merged" + archive, event worktree.swept.
          `git worktree prune` is NOT run.
--delete-landed-branches
          after a successful retirement, `git branch -d` the local branch only
          when its head is an ancestor of the merge target (squash-landed
          branches are reported, not deleted).
--base    merge target (default: origin/main when it resolves, else main)
EOF
    return 0
  fi
  _wt_require_jq
  local apply=0 del_branches=0 base="" a
  while [[ $# -gt 0 ]]; do
    a="$1"; shift
    case "$a" in
      --apply) apply=1 ;;
      --dry-run) apply=0 ;;
      --delete-landed-branches) del_branches=1 ;;
      --base) base="${1:-}"; shift || true ;;
      *) wt_error "wt sweep: unknown argument $a"; return 64 ;;
    esac
  done
  local repo_root; repo_root="$(wt_repo_root)" || wt_die "not a git repository"
  base="$(_wt_lc_base "$repo_root" "$base")"
  git -C "$repo_root" rev-parse --verify --quiet "$base" >/dev/null 2>&1 || wt_die "merge target '$base' does not resolve"
  local cwd_canon; cwd_canon="$(_wt_canon "$PWD")"

  local lock="$(wt_metadata_dir)/.sweep.lock"
  if [[ "$apply" == "1" ]]; then
    mkdir -p "$(wt_metadata_dir)"
    _wt_sweep_lock_acquire "$lock" || { wt_error "another sweep holds $lock (pid $(cat "$lock/pid" 2>/dev/null || echo '?')); skipping"; return 3; }
    trap 'rm -rf "$lock"' RETURN
    cd "$repo_root" 2>/dev/null || true
  fi

  local rows retired=0 kept=0 row reason id path branch head
  rows="$(wt_lifecycle_rows "$repo_root" "$base")"
  while IFS= read -r row; do
    [[ -z "$row" ]] && continue
    id="$(printf '%s' "$row" | jq -r '.id')"; path="$(printf '%s' "$row" | jq -r '.path')"
    branch="$(printf '%s' "$row" | jq -r '.branch')"; head="$(printf '%s' "$row" | jq -r '.head')"
    reason="$(_wt_sweep_eligible "$row" "$repo_root" "$cwd_canon")"
    if [[ "$reason" != "ok" ]]; then
      printf 'KEEP    %-58s %s\n' "$id" "$reason"; kept=$((kept + 1)); continue
    fi
    if [[ "$apply" != "1" ]]; then
      printf 'RETIRE  %-58s would remove (dry-run)\n' "$id"; retired=$((retired + 1)); continue
    fi
    if wt_meta_exists "$id"; then
      mkdir -p "$(wt_metadata_dir)/predelete"
      cp "$(wt_meta_path "$id")" "$(wt_metadata_dir)/predelete/${id}.$(date -u +%s).json" 2>/dev/null || true
    fi
    # Append-only audit ledgers (.aiad/audit/*.jsonl) are dirty in almost every
    # worktree that ever ran the commit gate; wt_dirty_status excludes them on
    # purpose. git itself still counts them as modifications and refuses a plain
    # `worktree remove`. Their added lines are gate evidence, so they are copied
    # to predelete/<id>.<ts>.ledger.jsonl first; only then is --force used, and
    # only when the ledgers are the sole difference git can see.
    local force_flag=() ledger_lines ledger_rc=0
    # `wt` runs under set -e: a bare `x="$(f)"` with f returning 2 would abort
    # the whole sweep here instead of reaching the KEEP branch below.
    ledger_lines="$(_wt_sweep_ledger_only_dirt "$path")" || ledger_rc=$?
    if [[ "$ledger_rc" -eq 2 ]]; then
      wt_warn "[$id] git sees non-ledger changes the ledger-excluded status did not; kept"
      kept=$((kept + 1)); continue
    elif [[ "$ledger_rc" -eq 0 && -n "$ledger_lines" ]]; then
      mkdir -p "$(wt_metadata_dir)/predelete"
      printf '%s\n' "$ledger_lines" > "$(wt_metadata_dir)/predelete/${id}.$(date -u +%s).ledger.jsonl"
      force_flag=(--force)
    fi
    if ! git -C "$repo_root" worktree remove "${force_flag[@]}" "$path" 2>&1; then
      wt_warn "[$id] git worktree remove refused (tree not clean by git's own account); kept"
      wt_event "worktree.swept" "$id" "$branch" "${USER:-unknown}" "wt sweep" "fail" "$(jq -nc --arg r 'git worktree remove refused' '{reason:$r}')"
      kept=$((kept + 1)); continue
    fi
    if wt_meta_exists "$id"; then
      wt_meta_set_string "$id" "status" "merged"
      wt_meta_archive "$id"
    fi
    local branch_disposition="kept"
    if [[ "$del_branches" == "1" && -n "$branch" ]]; then
      if git -C "$repo_root" merge-base --is-ancestor "$head" "$base" 2>/dev/null \
         && git -C "$repo_root" branch -d "$branch" >/dev/null 2>&1; then
        branch_disposition="deleted-local"
      else
        branch_disposition="kept (not an ancestor of $base; landed by patch, delete by hand)"
      fi
    fi
    wt_event "worktree.swept" "$id" "$branch" "${USER:-unknown}" "wt sweep" "ok" \
      "$(jq -nc --arg h "$head" --arg b "$base" --arg d "$branch_disposition" '{head:$h,base:$b,branch:$d}')"
    printf 'RETIRED %-58s branch: %s\n' "$id" "$branch_disposition"; retired=$((retired + 1))
  done <<< "$rows"
  printf '\n%ssweep:%s %s=%d kept=%d base=%s\n' "$WT_CYAN" "$WT_NC" "$([[ "$apply" == "1" ]] && echo retired || echo would-retire)" "$retired" "$kept" "$base" >&2
  return 0
}


# ──────────────────────────────────────────────────────────────────────────
# wt retire — a dirty tree whose uncommitted state is already preserved
# ──────────────────────────────────────────────────────────────────────────

wt_retire() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt retire <id> --rescued-as <ref> [--reason <text>] [--dry-run]

Removes ONE worktree that `wt sweep` refuses because it is dirty, after proving
that nothing would be lost: the tree built from the worktree's index and
working files (tracked modifications + untracked non-ignored files, ledgers
included) must equal <ref>'s tree, and <ref> must contain HEAD. Only then is
`git worktree remove --force` run; the registry entry (if any) is archived
with status "abandoned" and rescue_ref recorded, and worktree.retired is logged.

A live process inside the tree, a rebase/merge in progress, a foreign gitfile,
or any difference between the tree and <ref> keeps the worktree. Never prunes,
never deletes branches.
EOF
    return 0
  fi
  _wt_require_jq
  local id="${1:-}" ref="" reason="" dry=0
  [[ -n "$id" ]] || { wt_error "wt retire: id required"; return 64; }
  shift
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --rescued-as|--reason)
        # A trailing flag with no value must fail with the usage code, never
        # loop: `shift 2` on a single remaining argument shifts nothing.
        [[ $# -ge 2 ]] || { wt_error "wt retire: $1 requires a value"; return 64; }
        if [[ "$1" == "--rescued-as" ]]; then ref="$2"; else reason="$2"; fi
        shift 2 ;;
      --dry-run) dry=1; shift ;;
      *) wt_error "wt retire: unknown argument $1"; return 64 ;;
    esac
  done
  [[ -n "$ref" ]] || { wt_error "wt retire: --rescued-as <ref> is required"; return 64; }
  local repo_root; repo_root="$(wt_repo_root)" || wt_die "not a git repository"
  git -C "$repo_root" rev-parse --verify --quiet "$ref^{commit}" >/dev/null 2>&1 || { wt_error "rescue ref '$ref' does not resolve to a commit"; return 1; }

  local path=""
  path="$(_wt_lc_git_worktrees "$repo_root" | awk -F'\t' -v id="$id" '{ n=$1; sub(".*/", "", n); if (n == id) print $1 }' | head -n 1)"
  [[ -n "$path" && -d "$path" ]] || { wt_error "no linked worktree named $id"; return 1; }
  _wt_lc_owning_gitdir_ok "$path" "$repo_root" || { wt_error "[$id] gitfile is not owned by this repository; refusing"; return 1; }
  local op; op="$(_wt_lc_op_state "$path")"
  [[ -z "$op" ]] || { wt_error "[$id] operation in progress ($op); refusing"; return 1; }
  local cwds; cwds="$(_wt_lc_live_cwds)" || { wt_error "live-process check unavailable; refusing"; return 1; }
  if grep -qF -- "$(_wt_canon "$path")" <<<"$cwds"; then wt_error "[$id] a live process has its cwd inside the tree; refusing"; return 1; fi
  local cwd_canon path_canon; cwd_canon="$(_wt_canon "$PWD")"; path_canon="$(_wt_canon "$path")"
  [[ "$cwd_canon" != "$path_canon" && "$cwd_canon" != "$path_canon/"* ]] || { wt_error "[$id] is the current directory; refusing"; return 1; }

  local head; head="$(git -C "$path" rev-parse HEAD 2>/dev/null)" || { wt_error "[$id] HEAD unresolvable"; return 1; }
  git -C "$repo_root" merge-base --is-ancestor "$head" "$ref" 2>/dev/null || { wt_error "[$id] $ref does not contain the worktree HEAD $head; refusing"; return 1; }

  # Build the tree exactly as `wt sweep` would see it lost: HEAD + every tracked
  # modification + every untracked non-ignored file, via a throwaway index.
  local tmpidx work_tree ref_tree
  tmpidx="$(mktemp -t wt-retire-idx-XXXXXX)"; rm -f "$tmpidx"
  ( cd "$path" && GIT_INDEX_FILE="$tmpidx" git read-tree "$head" && GIT_INDEX_FILE="$tmpidx" git add -A -- . ) >/dev/null 2>&1 \
    || { rm -f "$tmpidx"; wt_error "[$id] could not build the working-tree snapshot"; return 1; }
  work_tree="$(cd "$path" && GIT_INDEX_FILE="$tmpidx" git write-tree 2>/dev/null)"; rm -f "$tmpidx"
  ref_tree="$(git -C "$repo_root" rev-parse "$ref^{tree}")"
  if [[ -z "$work_tree" || "$work_tree" != "$ref_tree" ]]; then
    wt_error "[$id] working tree ($work_tree) differs from $ref ($ref_tree); refusing. Diff:"
    git -C "$repo_root" diff --stat "$ref_tree" "$work_tree" 2>/dev/null | tail -n 20 >&2
    return 1
  fi
  local branch; branch="$(git -C "$path" branch --show-current 2>/dev/null)"
  if [[ "$dry" == "1" ]]; then
    wt_info "[dry-run] would retire $id (tree == $ref, branch ${branch:-detached} kept)"; return 0
  fi
  if wt_meta_exists "$id"; then
    mkdir -p "$(wt_metadata_dir)/predelete"
    cp "$(wt_meta_path "$id")" "$(wt_metadata_dir)/predelete/${id}.$(date -u +%s).json" 2>/dev/null || true
  fi
  cd "$repo_root" 2>/dev/null || true
  git -C "$repo_root" worktree remove --force "$path" || { wt_error "[$id] git worktree remove failed"; return 1; }
  if wt_meta_exists "$id"; then
    wt_meta_set_string "$id" "status" "abandoned"
    wt_meta_set_string "$id" "rescue_ref" "$ref"
    wt_meta_archive "$id"
  fi
  wt_event "worktree.retired" "$id" "$branch" "${USER:-unknown}" "wt retire" "ok" \
    "$(jq -nc --arg r "$ref" --arg t "$ref_tree" --arg h "$head" --arg why "$reason" '{rescue_ref:$r,tree:$t,head:$h,reason:$why}')"
  wt_ok "retired $id (state preserved at $ref, branch ${branch:-detached} kept)"
}

# ──────────────────────────────────────────────────────────────────────────
# wt reconcile
# ──────────────────────────────────────────────────────────────────────────

wt_reconcile() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt reconcile [--apply] [--base <ref>]

Registry <-> git reconciliation. Dry run by default.
  1. linked worktree without registry entry      -> create metadata (id = directory name)
  2. active registry entry whose path is gone
     and which git no longer lists                -> status "stale", archived
  3. active registry entry whose branch has landed
     (0 patches missing from the merge target)    -> status "merged" (wt clean then sees it)
Never deletes files or worktrees; only registry JSON changes.
EOF
    return 0
  fi
  _wt_require_jq
  local apply=0 base="" a
  while [[ $# -gt 0 ]]; do
    a="$1"; shift
    case "$a" in
      --apply) apply=1 ;;
      --dry-run) apply=0 ;;
      --base) base="${1:-}"; shift || true ;;
      *) wt_error "wt reconcile: unknown argument $a"; return 64 ;;
    esac
  done
  local repo_root; repo_root="$(wt_repo_root)" || wt_die "not a git repository"
  base="$(_wt_lc_base "$repo_root" "$base")"
  local rows; rows="$(wt_lifecycle_rows "$repo_root" "$base")"
  local changes=0 row id path branch head reg state agent purpose ts

  # 1. unregistered linked worktrees
  while IFS= read -r row; do
    [[ -z "$row" ]] && continue
    reg="$(printf '%s' "$row" | jq -r '.registry')"; [[ "$reg" == "none" ]] || continue
    id="$(printf '%s' "$row" | jq -r '.id')"; path="$(printf '%s' "$row" | jq -r '.path')"
    branch="$(printf '%s' "$row" | jq -r '.branch')"; head="$(printf '%s' "$row" | jq -r '.head')"
    [[ "$(printf '%s' "$row" | jq -r '.generated')" == "false" ]] || continue
    # A registry entry can already own this path under a different id (repair-metadata
    # derived ids from the branch name, e.g. claude-dev-delta-* for directory
    # claude-devdelta-*). Registering a second id would double-count the tree.
    local owner_id
    owner_id="$(_wt_lc_registry_id_for_path "$path")"
    if [[ -n "$owner_id" ]]; then
      wt_info "$id is registered under id $owner_id (same path); leaving as is"
      continue
    fi
    agent="unknown"; purpose="$id"; ts=""
    if [[ "$branch" == wt/*/*/* ]]; then IFS='/' read -r _ agent purpose ts <<<"$branch"; fi
    wt_is_valid_agent "$agent" || agent="human"
    if [[ "$apply" == "1" ]]; then
      wt_meta_init "$id" "$path" "$branch" "$base" "$head" "$agent" "$purpose"
      wt_event "worktree.repaired" "$id" "$branch" "${USER:-unknown}" "wt reconcile" "ok" '{"reason":"unregistered"}'
      wt_ok "registered $id"
    else
      wt_info "[dry-run] would register $id (branch=${branch:-detached})"
    fi
    changes=$((changes + 1))
  done <<< "$rows"

  # 2./3. registry entries
  local f listed
  shopt -s nullglob
  for f in "$(wt_active_dir)"/*.json; do
    id="$(jq -r '.id' "$f")"; path="$(jq -r '.path' "$f")"; branch="$(jq -r '.branch' "$f")"
    reg="$(jq -r '.status' "$f")"
    [[ "$reg" == "active" ]] || continue
    listed="$(printf '%s\n' "$rows" | jq -r --arg p "$(_wt_canon "$path")" --arg raw "$path" 'select(.path==$p or .path==$raw) | .id' | head -n 1)"
    if [[ -z "$listed" && ! -d "$path" ]]; then
      if [[ "$apply" == "1" ]]; then
        wt_meta_set_string "$id" "status" "stale"; wt_meta_archive "$id"
        wt_event "worktree.reconciled" "$id" "$branch" "${USER:-unknown}" "wt reconcile" "ok" '{"reason":"path gone, not listed by git"}'
        wt_ok "archived stale $id"
      else
        wt_info "[dry-run] would archive stale $id (path gone: $path)"
      fi
      changes=$((changes + 1)); continue
    fi
    if [[ -n "$listed" ]]; then
      state="$(printf '%s\n' "$rows" | jq -r --arg id "$listed" 'select(.id==$id) | .state' | head -n 1)"
      if [[ "$state" == "LANDED_RETIRABLE" ]]; then
        if [[ "$apply" == "1" ]]; then
          wt_meta_set_string "$id" "status" "merged"
          wt_event "worktree.reconciled" "$id" "$branch" "${USER:-unknown}" "wt reconcile" "ok" "$(jq -nc --arg b "$base" '{reason:"landed",base:$b}')"
          wt_ok "marked merged $id"
        else
          wt_info "[dry-run] would mark merged $id (every patch is in $base)"
        fi
        changes=$((changes + 1))
      fi
    fi
  done
  printf '\n%sreconcile:%s %s=%d base=%s\n' "$WT_CYAN" "$WT_NC" "$([[ "$apply" == "1" ]] && echo applied || echo would-change)" "$changes" "$base" >&2
  return 0
}

# ──────────────────────────────────────────────────────────────────────────
# wt metrics
# ──────────────────────────────────────────────────────────────────────────

wt_metrics() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt metrics [--json] [--since YYYY-MM-DD]

Creation vs retirement from .claude/worktrees/events.jsonl:
  created, retired (cleaned+swept+merged), abandoned, net growth,
  median lifetime of retired worktrees, and the current wt audit state counts.
The health metric is `created - retired`; positive for weeks means a leak.
EOF
    return 0
  fi
  _wt_require_jq
  local as_json=0 since="1970-01-01" a
  while [[ $# -gt 0 ]]; do
    a="$1"; shift
    case "$a" in
      --json) as_json=1 ;;
      --since) since="${1:-1970-01-01}"; shift || true ;;
      *) wt_error "wt metrics: unknown argument $a"; return 64 ;;
    esac
  done
  local log; log="$(wt_events_log)"
  [[ -f "$log" ]] || { wt_warn "no event log at $log"; log=/dev/null; }
  local repo_root base rows
  repo_root="$(wt_repo_root)"; base="$(_wt_lc_base "$repo_root" "")"
  rows="$(wt_lifecycle_rows "$repo_root" "$base" | jq -s '.')"
  jq -s --arg since "$since" --argjson rows "$rows" '
    [ .[] | select(.timestamp >= $since) ] as $ev
    | ($ev | map(select(.event=="worktree.created")) | length) as $created
    | ($ev | map(select(.event=="worktree.cleaned" or .event=="worktree.swept") | select(.result=="ok")) | length) as $removed
    | ($ev | map(select(.event=="worktree.merged" and .result=="ok")) | length) as $merged
    | ($ev | map(select(.event=="worktree.abandoned")) | length) as $abandoned
    | ($ev | map(select(.event=="worktree.created") | {id: .worktree_id, t: (.timestamp|fromdateiso8601)})) as $c
    | ($ev | map(select((.event=="worktree.cleaned" or .event=="worktree.swept") and .result=="ok") | {id: .worktree_id, t: (.timestamp|fromdateiso8601)})) as $r
    | ([ $r[] as $x | ($c | map(select(.id==$x.id)) | first) as $y | select($y != null) | ($x.t - $y.t) ] | sort) as $lifetimes
    | {
        since: $since,
        created: $created, removed: $removed, merged_via_wt: $merged, abandoned: $abandoned,
        net_growth: ($created - $removed),
        median_lifetime_days: (if ($lifetimes|length) > 0 then (($lifetimes[($lifetimes|length)/2|floor]) / 86400 * 10 | round / 10) else null end),
        p95_lifetime_days: (if ($lifetimes|length) > 0 then (($lifetimes[(($lifetimes|length) * 0.95)|floor] // $lifetimes[-1]) / 86400 * 10 | round / 10) else null end),
        current: ($rows | group_by(.state) | map({(.[0].state): length}) | add // {}),
        current_total: ($rows | length),
        unregistered: ($rows | map(select(.registry=="none" and .generated==false)) | length)
      }' "$log" | if [[ "$as_json" == "1" ]]; then cat; else
        jq -r '"since:              \(.since)\ncreated:            \(.created)\nremoved:            \(.removed)\nmerged via wt:      \(.merged_via_wt)\nabandoned:          \(.abandoned)\nnet growth:         \(.net_growth)\nmedian lifetime:    \(.median_lifetime_days // "n/a") days\np95 lifetime:       \(.p95_lifetime_days // "n/a") days\ncurrent worktrees:  \(.current_total) \(.current)\nunregistered:       \(.unregistered)"'
      fi
}
