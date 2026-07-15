#!/usr/bin/env bash
# scripts/wt/operations.sh — Prismatic Worktree OS operations.
#
# 🇨🇿 Implementace všech `wt_*` příkazů. Importováno z dispatcheru.
# Závislosti: scripts/wt/lib.sh (musí být sourcováno před tímto souborem).

# ──────────────────────────────────────────────────────────────────────────
# wt new
# ──────────────────────────────────────────────────────────────────────────

wt_new() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt new <agent> <purpose> [base-branch]

Creates a new worktree at ../prismatic-worktrees/<agent>-<purpose>-<ts> on
branch wt/<agent>/<purpose>/<ts>, branched from base-branch (default: main).

Arguments:
  agent         One of: human claude codex chatgpt autoheal ci release emergency
  purpose       Lowercase slug, [a-z0-9-], 1..64 chars
  base-branch   Branch to base from (default: main)

Examples:
  wt new claude api-shield-fix
  wt new human refactor-router main
EOF
    return 0
  fi

  local agent="${1:-}" purpose="${2:-}" base_branch="${3:-main}"
  [[ -n "$agent" && -n "$purpose" ]] || { wt_error "wt new: agent + purpose required (see 'wt new --help')"; return 64; }

  wt_is_valid_agent "$agent" || { wt_error "invalid agent: '$agent' — allowed: ${WT_VALID_AGENTS[*]}"; return 64; }
  wt_is_valid_slug  "$purpose" || { wt_error "invalid purpose slug: '$purpose'"; return 64; }

  # Verify we're in a repo and base_branch resolves.
  local repo_root
  repo_root="$(wt_repo_root)" || wt_die "not a git repository"

  local base_commit
  base_commit="$(git -C "$repo_root" rev-parse --verify "$base_branch" 2>/dev/null)" \
    || wt_die "base branch '$base_branch' does not exist (run 'git fetch' first?)"

  local ts id branch path
  ts="$(wt_timestamp)"
  id="$(wt_make_id "$agent" "$purpose" "$ts")"
  branch="$(wt_make_branch "$agent" "$purpose" "$ts")"
  path="$(wt_make_path "$id")"

  # Check branch doesn't exist already.
  if git -C "$repo_root" show-ref --verify --quiet "refs/heads/$branch"; then
    wt_die "branch '$branch' already exists (highly unlikely — try again in a second)"
  fi

  # Check parent dir / target path.
  local parent_root
  parent_root="$(wt_parent_root)"
  mkdir -p "$parent_root"
  if [[ -e "$path" ]]; then
    wt_die "target path already exists: $path"
  fi

  wt_info "creating worktree:"
  wt_log  "  id      = $id"
  wt_log  "  branch  = $branch"
  wt_log  "  path    = $path"
  wt_log  "  base    = $base_branch ($base_commit)"

  if ! git -C "$repo_root" worktree add -b "$branch" "$path" "$base_branch" >/dev/null; then
    wt_error "git worktree add failed"
    return 1
  fi

  wt_meta_init "$id" "$path" "$branch" "$base_branch" "$base_commit" "$agent" "$purpose"

  wt_event "worktree.created" "$id" "$branch" "$agent" "wt new" "ok" \
    "$(jq -nc --arg p "$path" --arg b "$base_branch" '{path:$p,base_branch:$b}')"

  wt_ok "worktree created"
  printf '\n%sNext steps:%s\n' "$WT_GREEN" "$WT_NC" >&2
  printf '  cd %s\n' "$path" >&2
  printf "  source scripts/worktree-env.sh\n" >&2
  printf "  just wt-claim <paths>\n" >&2
}

# ──────────────────────────────────────────────────────────────────────────
# wt list
# ──────────────────────────────────────────────────────────────────────────

wt_list() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt list [--all] [--json]

Lists active worktrees. With --all, also shows archived. With --json, raw JSON output.
EOF
    return 0
  fi

  local show_all=0 as_json=0
  for arg in "$@"; do
    case "$arg" in
      --all) show_all=1 ;;
      --json) as_json=1 ;;
    esac
  done

  _wt_require_jq
  local active_dir archive_dir f
  active_dir="$(wt_active_dir)"
  archive_dir="$(wt_archive_dir)"

  if [[ "$as_json" == "1" ]]; then
    local items=()
    shopt -s nullglob
    for f in "$active_dir"/*.json; do items+=("$f"); done
    if [[ "$show_all" == "1" ]]; then
      for f in "$archive_dir"/*.json; do items+=("$f"); done
    fi
    if [[ ${#items[@]} -eq 0 ]]; then
      printf '[]\n'
      return 0
    fi
    jq -s '.' "${items[@]}"
    return 0
  fi

  printf '%s%-50s %-10s %-20s %-10s%s\n' "$WT_CYAN" "ID" "AGENT" "BRANCH" "STATUS" "$WT_NC" >&2
  printf '%s%s%s\n' "$WT_DIM" "$(printf '─%.0s' {1..100})" "$WT_NC" >&2

  shopt -s nullglob
  local count=0
  for f in "$active_dir"/*.json; do
    local id agent branch status
    id="$(jq -r '.id' "$f")"
    agent="$(jq -r '.owner_agent' "$f")"
    branch="$(jq -r '.branch' "$f")"
    status="$(jq -r '.status' "$f")"
    printf '%-50s %-10s %-20s %-10s\n' "$id" "$agent" "${branch:0:20}" "$status"
    count=$((count + 1))
  done

  if [[ "$show_all" == "1" ]]; then
    for f in "$archive_dir"/*.json; do
      local id agent branch status
      id="$(jq -r '.id' "$f")"
      agent="$(jq -r '.owner_agent' "$f")"
      branch="$(jq -r '.branch' "$f")"
      status="$(jq -r '.status' "$f")"
      printf '%s%-50s %-10s %-20s %-10s%s\n' "$WT_DIM" "$id" "$agent" "${branch:0:20}" "$status" "$WT_NC"
      count=$((count + 1))
    done
  fi

  printf '%s\n' "" >&2
  if [[ $count -eq 0 ]]; then
    wt_info "no worktrees found"
  else
    wt_info "$count worktree(s)"
  fi
}

# ──────────────────────────────────────────────────────────────────────────
# wt current
# ──────────────────────────────────────────────────────────────────────────

wt_current() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt current

Prints the worktree id for the current directory, or 'ROOT' if in main repo,
or empty + nonzero exit if not in any registered worktree.
EOF
    return 0
  fi

  if wt_is_repo_root_main; then
    printf 'ROOT\n'
    return 0
  fi

  local id
  if id="$(wt_current_id 2>/dev/null)" && [[ -n "$id" ]]; then
    printf '%s\n' "$id"
    return 0
  fi

  wt_warn "current dir is in a worktree but has no Prismatic metadata"
  printf 'UNREGISTERED\n'
  return 2
}

# ──────────────────────────────────────────────────────────────────────────
# wt status
# ──────────────────────────────────────────────────────────────────────────

wt_status() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt status [id]

Detailed status for a worktree. Default: current worktree.
Shows: metadata, branch, dirty state, claimed paths, last quality run, drift.
EOF
    return 0
  fi

  local id="${1:-}"
  if [[ -z "$id" ]]; then
    id="$(wt_current_id 2>/dev/null || true)"
    [[ -n "$id" ]] || wt_die "not in a registered worktree (provide id explicitly)"
  fi

  wt_meta_exists "$id" || wt_die "no metadata for worktree '$id'"

  local mp
  mp="$(wt_meta_path "$id")"

  printf '%s%s%s\n' "$WT_CYAN" "── worktree: $id ──" "$WT_NC" >&2
  jq '.' "$mp" >&2

  # Live state.
  local path branch
  path="$(jq -r '.path' "$mp")"
  branch="$(jq -r '.branch' "$mp")"

  if [[ ! -d "$path" ]]; then
    wt_warn "path does not exist: $path  (worktree is stale or removed)"
    return 0
  fi

  printf '\n%s── live state ──%s\n' "$WT_CYAN" "$WT_NC" >&2
  local cur_branch cur_head dirty_count
  cur_branch="$(git -C "$path" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
  cur_head="$(git -C "$path" rev-parse HEAD 2>/dev/null || echo unknown)"
  dirty_count="$(git -C "$path" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"

  printf '  current branch:  %s\n' "$cur_branch" >&2
  printf '  current HEAD:    %s\n' "$cur_head" >&2
  printf '  dirty files:     %s\n' "$dirty_count" >&2

  if [[ "$cur_branch" != "$branch" ]]; then
    wt_warn "branch drift: metadata=$branch, actual=$cur_branch"
  fi
}

# ──────────────────────────────────────────────────────────────────────────
# wt doctor
# ──────────────────────────────────────────────────────────────────────────

wt_doctor() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt doctor [--strict]

Health check across all registered worktrees:
  - metadata path mismatches
  - missing worktree directories (stale)
  - branch drift
  - claimed_paths overlaps between active worktrees
  - high-risk path overlap warnings
  - emergency_override flags

Exit codes:
  0 = clean
  1 = warnings only
  2 = errors (fatal — overlap on same file or missing path with active status)

--strict treats warnings as errors.
EOF
    return 0
  fi

  local strict=0
  for a in "$@"; do [[ "$a" == "--strict" ]] && strict=1; done

  _wt_require_jq

  local active_dir errors=0 warnings=0
  active_dir="$(wt_active_dir)"

  # Build claimed_paths map: path -> "id1 id2"
  local -A claim_owners=()
  shopt -s nullglob
  local f
  for f in "$active_dir"/*.json; do
    local id status path branch claimed
    id="$(jq -r '.id' "$f")"
    status="$(jq -r '.status' "$f")"
    path="$(jq -r '.path' "$f")"
    branch="$(jq -r '.branch' "$f")"

    # Path existence.
    if [[ "$status" == "active" && ! -d "$path" ]]; then
      wt_error "[$id] active but path missing: $path"
      errors=$((errors + 1))
    fi

    # Branch drift (only if path exists).
    if [[ -d "$path" ]]; then
      local cur_branch
      cur_branch="$(git -C "$path" rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)"
      if [[ "$cur_branch" != "$branch" && "$status" == "active" ]]; then
        wt_warn "[$id] branch drift: metadata=$branch, actual=$cur_branch"
        warnings=$((warnings + 1))
      fi
    fi

    # Emergency override audit.
    local override
    override="$(jq -r '.emergency_override' "$f")"
    if [[ "$override" == "true" ]]; then
      wt_warn "[$id] emergency_override flag set"
      warnings=$((warnings + 1))
    fi

    # Build claim map.
    while IFS= read -r cp; do
      [[ -z "$cp" ]] && continue
      local owners="${claim_owners[$cp]:-}"
      if [[ -n "$owners" ]]; then
        claim_owners[$cp]="$owners $id"
      else
        claim_owners[$cp]="$id"
      fi
    done < <(jq -r '.claimed_paths[]?' "$f")
  done

  # Detect overlaps.
  local cp owners owner_count
  for cp in "${!claim_owners[@]}"; do
    owners="${claim_owners[$cp]}"
    owner_count=$(echo "$owners" | wc -w | tr -d ' ')
    if [[ "$owner_count" -gt 1 ]]; then
      if wt_is_high_risk_path "$cp"; then
        wt_error "OVERLAP-HIGH-RISK: '$cp' claimed by: $owners"
        errors=$((errors + 1))
      else
        wt_warn "OVERLAP: '$cp' claimed by: $owners"
        warnings=$((warnings + 1))
      fi
    fi
  done

  printf '\n%sdoctor summary:%s errors=%d warnings=%d\n' "$WT_CYAN" "$WT_NC" "$errors" "$warnings" >&2

  if [[ "$errors" -gt 0 ]]; then
    return 2
  elif [[ "$warnings" -gt 0 && "$strict" == "1" ]]; then
    return 2
  elif [[ "$warnings" -gt 0 ]]; then
    return 1
  fi
  return 0
}

# ──────────────────────────────────────────────────────────────────────────
# wt claim / unclaim
# ──────────────────────────────────────────────────────────────────────────

wt_claim() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt claim [--allow-overlap] <path> [<path>...]

Add paths to the current worktree's claimed_paths metadata. Detects overlap
with active worktrees and refuses to claim high-risk paths without --allow-overlap.

Paths are recorded as-is (relative to repo root). Use directory paths with trailing /
to claim a subtree (e.g. apps/prismatic_web/).
EOF
    return 0
  fi

  local allow_overlap=0
  local args=()
  for arg in "$@"; do
    case "$arg" in
      --allow-overlap) allow_overlap=1 ;;
      *) args+=("$arg") ;;
    esac
  done

  [[ ${#args[@]} -gt 0 ]] || { wt_error "wt claim: at least one path required"; return 64; }

  local id
  id="$(wt_current_id 2>/dev/null || true)"
  [[ -n "$id" ]] || wt_die "not in a registered worktree"

  _wt_require_jq

  # Detect overlap with other active worktrees BEFORE writing.
  local cp other_id violations=()
  for cp in "${args[@]}"; do
    while read -r other_id; do
      [[ "$other_id" == "$id" || -z "$other_id" ]] && continue
      local other_meta
      other_meta="$(wt_meta_path "$other_id")"
      [[ -f "$other_meta" ]] || continue
      if jq -e --arg p "$cp" '.claimed_paths | index($p)' "$other_meta" >/dev/null; then
        if wt_is_high_risk_path "$cp"; then
          violations+=("HIGH-RISK '$cp' already claimed by $other_id")
        elif [[ "$allow_overlap" == "0" ]]; then
          violations+=("OVERLAP '$cp' already claimed by $other_id")
        else
          wt_warn "[allow-overlap] '$cp' also claimed by $other_id"
        fi
      fi
    done < <(wt_list_active_ids)
  done

  if [[ ${#violations[@]} -gt 0 ]]; then
    local v
    for v in "${violations[@]}"; do wt_error "$v"; done
    wt_error "claim refused (use --allow-overlap for non-high-risk overlap)"
    return 1
  fi

  # Append claims.
  local mp tmp
  mp="$(wt_meta_path "$id")"
  tmp="$(mktemp)"
  jq --argjson new "$(printf '%s\n' "${args[@]}" | jq -R . | jq -s .)" \
     --arg ts "$(wt_iso8601)" \
     '.claimed_paths = ((.claimed_paths + $new) | unique) | .updated_at = $ts' \
     "$mp" > "$tmp"
  mv "$tmp" "$mp"

  wt_event "worktree.claimed" "$id" "$(jq -r '.branch' "$mp")" "${USER:-unknown}" "wt claim" "ok" \
    "$(jq -nc --argjson paths "$(printf '%s\n' "${args[@]}" | jq -R . | jq -s .)" '{paths:$paths}')"

  wt_ok "claimed ${#args[@]} path(s) on worktree $id"
}

wt_unclaim() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt unclaim <path> [<path>...]

Remove paths from the current worktree's claimed_paths.
EOF
    return 0
  fi

  [[ $# -gt 0 ]] || { wt_error "wt unclaim: at least one path required"; return 64; }

  local id
  id="$(wt_current_id 2>/dev/null || true)"
  [[ -n "$id" ]] || wt_die "not in a registered worktree"

  _wt_require_jq

  local mp tmp
  mp="$(wt_meta_path "$id")"
  tmp="$(mktemp)"
  jq --argjson rm "$(printf '%s\n' "$@" | jq -R . | jq -s .)" \
     --arg ts "$(wt_iso8601)" \
     '.claimed_paths = (.claimed_paths - $rm) | .updated_at = $ts' \
     "$mp" > "$tmp"
  mv "$tmp" "$mp"

  wt_event "worktree.unclaimed" "$id" "$(jq -r '.branch' "$mp")" "${USER:-unknown}" "wt unclaim" "ok" \
    "$(jq -nc --argjson paths "$(printf '%s\n' "$@" | jq -R . | jq -s .)" '{paths:$paths}')"

  wt_ok "unclaimed $# path(s) from $id"
}

# ──────────────────────────────────────────────────────────────────────────
# wt sync — fetch + rebase merge_target onto current
# ──────────────────────────────────────────────────────────────────────────

wt_sync() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt sync [--no-rebase]

Fetch upstream and update merge_target into current worktree branch via rebase.
With --no-rebase, only fetches (does not modify branch).
EOF
    return 0
  fi

  local no_rebase=0
  for a in "$@"; do [[ "$a" == "--no-rebase" ]] && no_rebase=1; done

  local id
  id="$(wt_current_id 2>/dev/null || true)"
  [[ -n "$id" ]] || wt_die "not in a registered worktree"

  _wt_require_jq
  local mp target
  mp="$(wt_meta_path "$id")"
  target="$(jq -r '.merge_target' "$mp")"

  if wt_is_dirty; then
    wt_die "working tree dirty — commit or stash before sync"
  fi

  wt_info "fetching origin..."
  git fetch origin "$target" || wt_die "git fetch failed"

  if [[ "$no_rebase" == "1" ]]; then
    wt_ok "fetch only (skip rebase)"
    return 0
  fi

  wt_info "rebasing onto origin/$target..."
  if git rebase "origin/$target"; then
    wt_meta_set_string "$id" "last_known_head" "$(git rev-parse HEAD)"
    wt_event "worktree.synced" "$id" "$(jq -r '.branch' "$mp")" "${USER:-unknown}" "wt sync" "ok" \
      "$(jq -nc --arg t "$target" '{target:$t}')"
    wt_ok "rebase complete"
  else
    wt_event "worktree.synced" "$id" "$(jq -r '.branch' "$mp")" "${USER:-unknown}" "wt sync" "fail" \
      "$(jq -nc --arg t "$target" '{target:$t,error:"rebase conflict"}')"
    wt_error "rebase failed — resolve conflicts and run: git rebase --continue"
    return 1
  fi
}

# ──────────────────────────────────────────────────────────────────────────
# wt env
# ──────────────────────────────────────────────────────────────────────────

wt_env() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt env [--export]

Prints worktree-isolated env vars for current worktree.
With --export, prepends `export ` (so output can be eval'd or sourced).
Use scripts/worktree-env.sh as `source scripts/worktree-env.sh` for a complete shell setup.
EOF
    return 0
  fi

  local with_export=0
  for a in "$@"; do [[ "$a" == "--export" ]] && with_export=1; done

  local id
  id="$(wt_current_id 2>/dev/null || true)"
  [[ -n "$id" ]] || wt_die "not in a registered worktree"

  _wt_require_jq
  local mp path branch
  mp="$(wt_meta_path "$id")"
  path="$(jq -r '.path' "$mp")"
  branch="$(jq -r '.branch' "$mp")"

  local repo_root tmp_dir log_dir cache_dir build_path phx_port lr_port db_suffix
  repo_root="$(wt_repo_root)"
  tmp_dir="$repo_root/tmp/worktrees/$id"
  log_dir="$tmp_dir/logs"
  cache_dir="$tmp_dir/cache"
  build_path="$tmp_dir/_build"
  phx_port="$(wt_port_phx "$id")"
  lr_port="$(wt_port_live_reload "$id")"
  db_suffix="_$(printf '%s' "$id" | tr -c 'a-zA-Z0-9' '_' | cut -c1-32)"

  local prefix=""
  [[ "$with_export" == "1" ]] && prefix="export "

  cat <<EOF
${prefix}PRISMATIC_WORKTREE_ID=$id
${prefix}PRISMATIC_WORKTREE_PATH=$path
${prefix}PRISMATIC_WORKTREE_BRANCH=$branch
${prefix}PRISMATIC_LOG_DIR=$log_dir
${prefix}PRISMATIC_TMP_DIR=$tmp_dir
${prefix}PRISMATIC_CACHE_DIR=$cache_dir
${prefix}PRISMATIC_TEST_DB_SUFFIX=$db_suffix
${prefix}MIX_BUILD_PATH=$build_path
${prefix}PORT=$phx_port
${prefix}PHX_PORT=$phx_port
${prefix}LIVE_RELOAD_PORT=$lr_port
EOF
}

# ──────────────────────────────────────────────────────────────────────────
# wt test (quality gate layers)
# ──────────────────────────────────────────────────────────────────────────

wt_test() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt test [layer]

Run quality gate at given layer:
  fast      mix format --check-formatted + mix compile --warnings-as-errors
  standard  fast + targeted tests on changed apps (default)
  strict    standard + mix credo --strict
  full      strict + mix test (whole umbrella)
  ui        Phoenix routes + LiveView smoke (if available)

Updates metadata: quality_last_run, quality_status.
EOF
    return 0
  fi

  local layer="${1:-standard}"
  local id
  id="$(wt_current_id 2>/dev/null || true)"
  [[ -n "$id" ]] || wt_die "not in a registered worktree"

  _wt_require_jq

  local fail=0 step_name=""
  _step() {
    step_name="$1"; shift
    wt_info "→ $step_name"
    if "$@"; then
      wt_ok "$step_name"
    else
      wt_error "$step_name FAILED"
      fail=1
    fi
  }

  case "$layer" in
    fast|standard|strict|full|ui) ;;
    *) wt_die "unknown layer: $layer (use: fast|standard|strict|full|ui)" ;;
  esac

  _step "format check"  mix format --check-formatted
  if [[ "$fail" == "0" ]]; then
    _step "compile (warnings-as-errors)" mix compile --warnings-as-errors
  fi

  if [[ "$layer" != "fast" && "$fail" == "0" ]]; then
    if [[ "$layer" == "full" ]]; then
      _step "mix test (full umbrella)" mix test
    else
      _step "mix test --stale" mix test --stale
    fi
  fi

  if [[ ( "$layer" == "strict" || "$layer" == "full" ) && "$fail" == "0" ]]; then
    _step "credo --strict" mix credo --strict
  fi

  if [[ "$layer" == "ui" && "$fail" == "0" ]]; then
    if mix help 2>/dev/null | grep -q '^mix routes'; then
      _step "phx.routes" mix phx.routes
    else
      wt_warn "skip ui: mix phx.routes not available"
    fi
  fi

  local status
  if [[ "$fail" == "0" ]]; then
    status="passed"
  else
    status="failed"
  fi

  wt_meta_set_string "$id" "quality_last_run" "$(wt_iso8601)"
  wt_meta_set_string "$id" "quality_status" "$status"

  wt_event "worktree.tested" "$id" "$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo unknown)" \
    "${USER:-unknown}" "wt test $layer" "$status" \
    "$(jq -nc --arg layer "$layer" '{layer:$layer}')"

  if [[ "$fail" != "0" ]]; then
    return 1
  fi

  wt_ok "wt test $layer: PASSED"
}

# ──────────────────────────────────────────────────────────────────────────
# wt merge
# ──────────────────────────────────────────────────────────────────────────

wt_merge() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt merge <source-id> <target-branch>

Merge worktree branch into target using rebase strategy:
  1. Validate source worktree + target branch exist
  2. Validate source clean
  3. Run wt doctor (must pass or warn-only)
  4. Fetch target
  5. Rebase source onto target
  6. Run wt test standard
  7. Generate report at .claude/worktrees/reports/<id>-merge-report.md
  8. Fast-forward target to source HEAD
  9. Mark metadata as merged + archive

On failure, leaves source intact and writes recovery instructions.
EOF
    return 0
  fi

  local source_id="${1:-}" target_branch="${2:-}"
  [[ -n "$source_id" && -n "$target_branch" ]] || { wt_error "wt merge: source-id + target-branch required"; return 64; }

  _wt_require_jq

  wt_meta_exists "$source_id" || wt_die "no metadata for source worktree '$source_id'"

  local mp source_path source_branch
  mp="$(wt_meta_path "$source_id")"
  source_path="$(jq -r '.path' "$mp")"
  source_branch="$(jq -r '.branch' "$mp")"

  [[ -d "$source_path" ]] || wt_die "source worktree path missing: $source_path"

  # Validate source clean.
  local dirty_count
  dirty_count="$(git -C "$source_path" status --porcelain | wc -l | tr -d ' ')"
  [[ "$dirty_count" == "0" ]] || wt_die "source worktree dirty ($dirty_count files) — commit or stash first"

  # Validate target.
  local repo_root
  repo_root="$(wt_repo_root)"
  git -C "$repo_root" show-ref --verify --quiet "refs/heads/$target_branch" \
    || wt_die "target branch '$target_branch' does not exist locally"

  # Doctor (warn-only allowed).
  if ! wt_doctor; then
    local rc=$?
    if [[ "$rc" == "2" ]]; then
      wt_die "wt doctor reported errors — fix before merging"
    fi
  fi

  # Fetch.
  wt_info "fetching origin/$target_branch..."
  git -C "$source_path" fetch origin "$target_branch" || wt_die "git fetch failed"

  # Rebase source onto target.
  wt_info "rebasing $source_branch onto origin/$target_branch..."
  if ! git -C "$source_path" rebase "origin/$target_branch"; then
    wt_error "rebase failed — resolve conflicts in $source_path and run: cd $source_path && git rebase --continue && wt merge $source_id $target_branch"
    wt_event "worktree.merged" "$source_id" "$source_branch" "${USER:-unknown}" "wt merge" "fail" \
      "$(jq -nc --arg t "$target_branch" '{target:$t,reason:"rebase-conflict"}')"
    return 1
  fi

  # Quality gate (run inside source worktree).
  wt_info "running wt test standard inside source worktree..."
  if ! ( cd "$source_path" && wt_test standard ); then
    wt_error "quality gate failed — merge aborted"
    wt_event "worktree.merged" "$source_id" "$source_branch" "${USER:-unknown}" "wt merge" "fail" \
      "$(jq -nc --arg t "$target_branch" '{target:$t,reason:"quality-fail"}')"
    return 1
  fi

  # Generate merge report.
  local report
  report="$(wt_reports_dir)/${source_id}-merge-report.md"
  mkdir -p "$(dirname "$report")"
  local source_head target_head_before
  source_head="$(git -C "$source_path" rev-parse HEAD)"
  target_head_before="$(git -C "$repo_root" rev-parse "$target_branch")"

  cat > "$report" <<EOF
# Merge Report — $source_id

- **Source branch**: \`$source_branch\`
- **Source path**: \`$source_path\`
- **Source HEAD (post-rebase)**: \`$source_head\`
- **Target branch**: \`$target_branch\`
- **Target HEAD (before merge)**: \`$target_head_before\`
- **Merger**: ${USER:-unknown}
- **Timestamp**: $(wt_iso8601)
- **Strategy**: rebase + fast-forward

## Commits being merged

$(git -C "$source_path" log --oneline "origin/$target_branch..HEAD" | sed 's/^/- /')

## Quality gate

- wt test standard: PASSED at $(wt_iso8601)
EOF

  # Fast-forward target.
  wt_info "fast-forwarding $target_branch → $source_head..."
  if ! git -C "$repo_root" branch -f "$target_branch" "$source_head"; then
    wt_error "failed to fast-forward $target_branch"
    return 1
  fi

  wt_meta_set_string "$source_id" "status" "merged"
  wt_event "worktree.merged" "$source_id" "$source_branch" "${USER:-unknown}" "wt merge" "ok" \
    "$(jq -nc --arg t "$target_branch" --arg s "$source_head" --arg th "$target_head_before" \
       '{target:$t,source_head:$s,target_head_before:$th}')"

  # Archive metadata.
  wt_meta_archive "$source_id"

  wt_ok "merged $source_branch → $target_branch (report: $report)"
}

# ──────────────────────────────────────────────────────────────────────────
# wt abandon / clean / prune / open-conflicts / repair-metadata
# ──────────────────────────────────────────────────────────────────────────

wt_abandon() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt abandon <id> [--force]

Mark worktree as abandoned. Does NOT delete files (use wt clean for that).
With dirty worktree, requires --force.
EOF
    return 0
  fi

  local id="${1:-}" force=0
  [[ -n "$id" ]] || { wt_error "wt abandon: id required"; return 64; }
  for a in "$@"; do [[ "$a" == "--force" ]] && force=1; done

  wt_meta_exists "$id" || wt_die "no metadata for $id"

  local mp path
  mp="$(wt_meta_path "$id")"
  path="$(jq -r '.path' "$mp")"

  if [[ -d "$path" ]]; then
    local dirty_count
    dirty_count="$(git -C "$path" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
    if [[ "$dirty_count" -gt 0 && "$force" == "0" ]]; then
      wt_die "worktree dirty ($dirty_count files) — commit/stash or pass --force"
    fi
  fi

  wt_meta_set_string "$id" "status" "abandoned"
  wt_event "worktree.abandoned" "$id" "$(jq -r '.branch' "$mp")" "${USER:-unknown}" "wt abandon" "ok" "{}"
  wt_ok "marked $id as abandoned (files preserved at $path)"
}

wt_clean() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt clean [--dry-run] [--force]

Identify cleanup candidates:
  - status = merged or abandoned
  - status = active but path missing
  - status = stale

By default, prints candidates and asks for confirmation per worktree.
With --dry-run, only prints candidates.
With --force, no confirmation (still refuses dirty worktrees).
EOF
    return 0
  fi

  local dry_run=0 force=0
  for a in "$@"; do
    case "$a" in
      --dry-run) dry_run=1 ;;
      --force)   force=1 ;;
    esac
  done

  _wt_require_jq

  # Pin repo_root + active_dir BEFORE any git worktree remove, so we can
  # cd to a stable place if our cwd happens to be a worktree being cleaned.
  local repo_root_pinned active_dir candidates=()
  repo_root_pinned="$(wt_repo_root)"
  active_dir="$(wt_active_dir)"
  cd "$repo_root_pinned" 2>/dev/null || true
  shopt -s nullglob
  local f
  for f in "$active_dir"/*.json; do
    local id status path
    id="$(jq -r '.id' "$f")"
    status="$(jq -r '.status' "$f")"
    path="$(jq -r '.path' "$f")"
    case "$status" in
      merged|abandoned)
        candidates+=("$id|$status|$path")
        ;;
      active)
        if [[ ! -d "$path" ]]; then
          candidates+=("$id|missing-path|$path")
        fi
        ;;
      stale)
        candidates+=("$id|$status|$path")
        ;;
    esac
  done

  if [[ ${#candidates[@]} -eq 0 ]]; then
    wt_info "no cleanup candidates"
    return 0
  fi

  printf '%scleanup candidates:%s\n' "$WT_CYAN" "$WT_NC" >&2
  local c
  for c in "${candidates[@]}"; do
    local cid cstatus cpath
    IFS='|' read -r cid cstatus cpath <<<"$c"
    printf '  %-50s [%s] %s\n' "$cid" "$cstatus" "$cpath" >&2
  done

  if [[ "$dry_run" == "1" ]]; then
    return 0
  fi

  for c in "${candidates[@]}"; do
    local cid cstatus cpath
    IFS='|' read -r cid cstatus cpath <<<"$c"
    if [[ -d "$cpath" ]]; then
      local dirty_count
      dirty_count="$(git -C "$cpath" status --porcelain 2>/dev/null | wc -l | tr -d ' ')"
      if [[ "$dirty_count" -gt 0 ]]; then
        wt_warn "[$cid] DIRTY ($dirty_count files) — refusing to clean (commit/stash first)"
        continue
      fi
    fi

    if [[ "$force" != "1" ]]; then
      wt_confirm "remove worktree $cid?" || { wt_info "skip $cid"; continue; }
    fi

    # Backup before delete (NOT in active/ — would pollute wt-list).
    local backup_dir backup
    backup_dir="$(wt_metadata_dir)/predelete"
    mkdir -p "$backup_dir"
    backup="$backup_dir/${cid}.$(date -u +%s).json"
    cp "$(wt_meta_path "$cid")" "$backup" 2>/dev/null || true

    if [[ -d "$cpath" ]]; then
      git -C "$(wt_repo_root)" worktree remove "$cpath" --force 2>&1 \
        || wt_warn "git worktree remove failed for $cpath (you may need: rm -rf $cpath && git worktree prune)"
    fi
    wt_meta_set_string "$cid" "status" "archived"
    wt_meta_archive "$cid"
    wt_event "worktree.cleaned" "$cid" "?" "${USER:-unknown}" "wt clean" "ok" \
      "$(jq -nc --arg s "$cstatus" '{prior_status:$s}')"
    wt_ok "cleaned $cid"
  done
}

wt_prune() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt prune

Run `git worktree prune` for stale git worktree references that have already
been removed from disk. Safe to run any time.
EOF
    return 0
  fi
  git -C "$(wt_repo_root)" worktree prune -v
  wt_ok "git worktree prune complete"
}

wt_open_conflicts() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt open-conflicts

Show all known overlap conflicts across active worktrees (file-level + directory-level).
EOF
    return 0
  fi
  wt_doctor || true  # doctor already prints overlaps
}

wt_repair_metadata() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt repair-metadata [--dry-run]

Reconstruct missing metadata files from `git worktree list --porcelain`.
NEVER overwrites existing metadata without backup.
EOF
    return 0
  fi

  local dry_run=0
  for a in "$@"; do [[ "$a" == "--dry-run" ]] && dry_run=1; done

  _wt_require_jq

  local repo_root
  repo_root="$(wt_repo_root)"

  local current_path="" current_branch="" current_head=""
  local id agent purpose ts

  git -C "$repo_root" worktree list --porcelain | while read -r line; do
    case "$line" in
      worktree*) current_path="${line#worktree }" ;;
      HEAD*)     current_head="${line#HEAD }" ;;
      branch*)
        current_branch="${line#branch }"
        current_branch="${current_branch#refs/heads/}"

        # Only repair wt/* branches.
        if [[ "$current_branch" == wt/* ]]; then
          # Parse: wt/agent/purpose/ts
          IFS='/' read -r _ agent purpose ts <<<"$current_branch"
          id="${agent}-${purpose}-${ts}"
          local mp
          mp="$(wt_meta_path "$id")"
          if [[ -f "$mp" ]]; then
            wt_info "metadata exists: $id (skip)"
          else
            if [[ "$dry_run" == "1" ]]; then
              wt_info "[dry-run] would create: $id (path=$current_path branch=$current_branch)"
            else
              wt_meta_init "$id" "$current_path" "$current_branch" "main" "$current_head" "$agent" "$purpose"
              wt_event "worktree.repaired" "$id" "$current_branch" "${USER:-unknown}" "wt repair-metadata" "ok" "{}"
              wt_ok "repaired metadata: $id"
            fi
          fi
        fi
        current_path=""; current_branch=""; current_head=""
        ;;
    esac
  done
}

# ──────────────────────────────────────────────────────────────────────────
# wt help
# ──────────────────────────────────────────────────────────────────────────

wt_help() {
  cat <<'EOF'
Prismatic Worktree OS — manage parallel work without collisions.

USAGE
  wt <subcommand> [args]

CORE
  new <agent> <purpose> [base]   Create new worktree on wt/<agent>/<purpose>/<ts>
  list [--all] [--json]          List worktrees (active by default)
  current                        Print current worktree id (or ROOT)
  status [id]                    Detailed status (default: current)
  doctor [--strict]              Health check across all worktrees

SCOPE
  claim [--allow-overlap] <p>... Claim paths for current worktree
  unclaim <p>...                 Release paths

LIFECYCLE
  sync [--no-rebase]             Fetch + rebase from merge_target
  env [--export]                 Print isolated env vars
  test [layer]                   Run quality gates: fast|standard|strict|full|ui
  merge <id> <target>            Rebase, validate, merge worktree to target
  abandon <id> [--force]         Mark abandoned (preserves files)
  clean [--dry-run] [--force]    Remove merged/abandoned/missing-path worktrees
  prune                          git worktree prune

DIAGNOSTICS
  open-conflicts                 Show overlap conflicts
  repair-metadata [--dry-run]    Reconstruct missing metadata from git
  help                           This help

ENV
  WT_PARENT_ROOT      Override default ../prismatic-worktrees parent
  WT_ASSUME_YES=1     Skip confirmation prompts
  WT_STALE_DAYS       Days until worktree marked stale (default 14)
  PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1
                      Allow non-trivial edits in main repo root (audit logged)

DOCS
  docs/development/git-worktree-operating-system.md
  .aiad/policies/wos-worktree-os-doctrine.policy.md
EOF
}
