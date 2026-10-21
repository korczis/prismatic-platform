#!/usr/bin/env bash
# scripts/wt/operations.sh — Prismatic Worktree OS operations.
#
# Implementation of all `wt_*` commands. Sourced by the dispatcher.
# Dependencies: scripts/wt/lib.sh (must be sourced before this file).

# ──────────────────────────────────────────────────────────────────────────
# Substrate delegation (EPIC 4)
#
# The worktree environment is OWNED by apps/prismatic_dev (`Prismatic.Dev.Env`);
# bash only renders what the substrate answers. The launcher
# scripts/dev/prismatic-dev runs `mix <task>` inside apps/prismatic_dev so the
# umbrella is never compiled for these calls (warm: ~0.6 s).
# ──────────────────────────────────────────────────────────────────────────

_wt_launcher() {
  # Resolve the substrate launcher. Override: PRISMATIC_DEV_LAUNCHER (tests use
  # it to shadow the launcher with a failing stub and prove there is no hidden
  # bash fallback). Otherwise prefer the launcher of the current checkout, then
  # the one in the main repository.
  if [[ -n "${PRISMATIC_DEV_LAUNCHER:-}" ]]; then
    printf '%s' "$PRISMATIC_DEV_LAUNCHER"
    return 0
  fi
  local toplevel main_root
  toplevel="$(git rev-parse --show-toplevel 2>/dev/null || true)"
  if [[ -n "$toplevel" && -f "$toplevel/scripts/dev/prismatic-dev" ]]; then
    printf '%s/scripts/dev/prismatic-dev' "$toplevel"
    return 0
  fi
  main_root="$(wt_repo_root 2>/dev/null || true)"
  printf '%s/scripts/dev/prismatic-dev' "${main_root:-$toplevel}"
}

_wt_substrate() {
  # Run `<launcher> "$@"`; print ONLY the task's stdout payload, never Mix
  # compile chatter ("==> prismatic_dev", "Compiling 3 files", ...), which Mix
  # writes to stdout and which would otherwise be eval'd by worktree-env.sh.
  # Payload lines are either JSON (`{...}`) or KEY=value / `export KEY=value`.
  # On failure: the launcher's last stderr lines are reported and the function
  # returns non-zero. There is deliberately NO bash re-implementation to fall
  # back to — that second implementation is what EPIC 4 removed.
  local launcher out err rc
  launcher="$(_wt_launcher)"
  if [[ ! -f "$launcher" ]]; then
    wt_error "substrate launcher missing: $launcher (apps/prismatic_dev not checked out?)"
    return 1
  fi
  if [[ ! -x "$launcher" ]]; then
    wt_error "substrate launcher not executable: $launcher (chmod +x it)"
    return 1
  fi
  err="$(mktemp)"
  # An inherited MIX_BUILD_ROOT is honoured by the launcher only as the place
  # to compile the substrate itself (an inherited MIX_BUILD_PATH is dropped,
  # #2077); the env it REPORTS is always derived.
  # WT_SUBSTRATE_TIMEOUT=<seconds> bounds the call when coreutils `timeout`
  # exists (doctor uses 5 s); without `timeout` the call runs unbounded.
  local -a cmd=("$launcher" "$@")
  if [[ -n "${WT_SUBSTRATE_TIMEOUT:-}" ]] && command -v timeout >/dev/null 2>&1; then
    cmd=(timeout "${WT_SUBSTRATE_TIMEOUT}s" "${cmd[@]}")
  fi
  if out="$("${cmd[@]}" 2>"$err")"; then
    rc=0
  else
    rc=$?
  fi
  if [[ "$rc" -eq 124 && -n "${WT_SUBSTRATE_TIMEOUT:-}" ]]; then
    wt_error "substrate call timed out after ${WT_SUBSTRATE_TIMEOUT}s: $launcher $*"
    rm -f "$err"
    return "$rc"
  fi
  if [[ "$rc" -ne 0 ]]; then
    wt_error "substrate call failed (rc=$rc): $launcher $*"
    if [[ -s "$err" ]]; then
      tail -n 5 "$err" | sed 's/^/  | /' >&2
    else
      printf '  | (no stderr; last stdout line: %s)\n' "$(printf '%s\n' "$out" | tail -n 1)" >&2
    fi
    rm -f "$err"
    return "$rc"
  fi
  rm -f "$err"
  printf '%s\n' "$out" | grep -E '^(\{|(export )?[A-Z_][A-Z0-9_]*=)' || true
}

_wt_private_build_path() {
  # Private build ROOT for a worktree id — the same rule the launcher and
  # Prismatic.Dev.Env use: <main repo>/tmp/worktrees/<id>/_build, exported as
  # MIX_BUILD_ROOT, so Mix compiles into <root>/dev and <root>/test (#2077).
  # Used where mix must not run (fresh worktree without deps, sub-second
  # `wt status`).
  local id="$1"
  printf '%s/tmp/worktrees/%s/_build' "$(wt_repo_root)" "$id"
}

# Has Mix built anything Mix will reuse under build root $1? That is an env
# tree with compiled apps, <root>/<env>/lib (#2077 layout). The root alone
# (a bare `mkdir -p`, or the facade creating it) and a legacy flat <root>/lib
# from before #2077 do not count: the next compile is cold, so `wt status`
# must report NEEDS_FULL_VALIDATION instead of reading them as built (#2131).
_wt_build_tree_exists() {
  local root="$1" d
  for d in "$root"/*/lib; do
    [[ -d "$d" ]] && return 0
  done
  return 1
}

_wt_private_tmp_dir() {
  local id="$1"
  printf '%s/tmp/worktrees/%s' "$(wt_repo_root)" "$id"
}

_wt_evidence_dir() {
  # Where Prismatic.Dev.Validation.Evidence writes: $PRISMATIC_LOG_DIR/dev-validate
  # (PRISMATIC_LOG_DIR = <tmp_dir>/logs), fallback <worktree>/tmp/dev-validate.
  local id="$1" path="$2"
  local primary
  primary="$(_wt_private_tmp_dir "$id")/logs/dev-validate"
  if [[ -d "$primary" ]]; then
    printf '%s' "$primary"
  else
    printf '%s/tmp/dev-validate' "$path"
  fi
}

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

  # Readiness JSON (fast-path design E29, schema prismatic.dev.worktree-readiness/1).
  # `build_seed_key` excludes source_tree (Fingerprint.build_seed_key/1), so it
  # is computable in the fresh worktree even though `deps/`/`_build/` don't
  # exist yet — mix.lock, mix.exs and config are already there from checkout.
  # A restore attempt is best-effort: substrate failure or cache miss must
  # never fail `wt new` itself, only report why the build stays cold.
  local tmp_dir build_path tree_sha readiness_path readiness
  tmp_dir="$(_wt_private_tmp_dir "$id")"
  build_path="$(_wt_private_build_path "$id")"
  tree_sha="$(git -C "$path" rev-parse 'HEAD^{tree}' 2>/dev/null || printf '')"
  readiness_path="$tmp_dir/readiness.json"
  mkdir -p "$tmp_dir"

  local cache_status="miss" cache_artifact="null" cache_reason="no seed key computed"
  local cache_materialization="none" cache_materialization_ms=0 build_ready=false
  local fp_json restore_json restore_rc seed_key seed_env materialize_start materialize_ms

  # The launcher resolves `apps/prismatic_dev` and MIX_BUILD_ROOT from the
  # repo it is invoked FROM (`git rev-parse --show-toplevel` at launcher
  # start) — `dev.fingerprint --cwd` only steers what Fingerprint.compute
  # reads, not which repo the launcher itself runs in. Must `cd "$path"`
  # before calling `_wt_substrate`, not pass `--cwd` from the main worktree.
  if fp_json="$(cd "$path" && _wt_substrate dev.fingerprint --format json 2>/dev/null)" \
     && seed_key="$(printf '%s' "$fp_json" | jq -r '.build_seed_key // empty' 2>/dev/null)" \
     && [[ -n "$seed_key" ]]; then
    # A seed holds one env's tree (`lib/...`, Provenance.build_dir/1); restore
    # it into that env's directory under the build root, where Mix reads it
    # with MIX_BUILD_ROOT. Restoring into the root itself left `<root>/lib`,
    # the old flat layout that merged dev and test (#2077).
    seed_env="$(printf '%s' "$fp_json" | jq -r '.components.mix_env // "dev"' 2>/dev/null || printf 'dev')"
    # Second-resolution, not millisecond: `date +%s%3N` is GNU-only — BSD/macOS
    # date silently emits a literal "N" suffix instead of milliseconds, which
    # then fails bash arithmetic. Materialization is typically sub-second to a
    # few seconds; second resolution is precise enough for evidence, and this
    # avoids adding a python3/gdate dependency just for a timing field.
    materialize_start="$(date +%s 2>/dev/null || printf '0')"
    if restore_json="$(cd "$path" && _wt_substrate dev.cache restore \
        --kind beam-build-seed --key "$seed_key" --dest "$build_path/$seed_env" \
        --format json 2>/dev/null)"; then
      restore_rc=0
    else
      restore_rc=$?
    fi
    materialize_ms=$(( ( $(date +%s 2>/dev/null || printf '0') - materialize_start ) * 1000 ))

    # dev.cache restore --format json: on success {result: "restored",
    # materialize: {strategy: ..., ...}}; on failure {result: "error",
    # reason: <inspected term>} for BOTH a real error and a plain cache miss
    # (Store.restore/4 returns {:error, :miss} on no match) — distinguish by
    # the reason text rather than treating every failure as noteworthy.
    if [[ "$restore_rc" -eq 0 ]] \
       && printf '%s' "$restore_json" | jq -e '.result == "restored"' >/dev/null 2>&1; then
      cache_status="hit"
      cache_artifact="$(printf '%s' "$restore_json" | jq -c '{kind: "beam-build-seed", key: $key}' --arg key "$seed_key" 2>/dev/null || printf 'null')"
      cache_reason="restored from content-addressed store"
      cache_materialization="$(printf '%s' "$restore_json" | jq -r '.materialize.strategy // "copy"' 2>/dev/null || printf 'copy')"
      cache_materialization_ms="$materialize_ms"
      build_ready=true
    else
      local restore_reason
      restore_reason="$(printf '%s' "$restore_json" | jq -r '.reason // empty' 2>/dev/null)"
      if [[ "$restore_reason" == *miss* ]]; then
        cache_reason="cache miss for build_seed_key=${seed_key:0:12}… (no matching published baseline)"
      else
        cache_reason="cache restore failed: ${restore_reason:-unknown error (rc=$restore_rc)}"
      fi
    fi
  else
    cache_reason="fingerprint unavailable (substrate call failed) — build starts cold"
  fi

  readiness="$(jq -n \
    --arg id "$id" --arg path "$path" --arg branch "$branch" --arg base_branch "$base_branch" \
    --arg base_sha "$base_commit" --arg tree_sha "$tree_sha" \
    --arg build_path "$build_path" --arg created_at "$(wt_iso8601)" \
    --arg cache_status "$cache_status" --argjson cache_artifact "$cache_artifact" \
    --arg cache_reason "$cache_reason" --arg cache_materialization "$cache_materialization" \
    --argjson cache_materialization_ms "$cache_materialization_ms" --argjson build_ready "$build_ready" \
    '{
      schema: "prismatic.dev.worktree-readiness/1",
      generated_at: $created_at,
      worktree: {id: $id, path: $path, branch: $branch, base_branch: $base_branch},
      base_sha: $base_sha,
      tree_sha: $tree_sha,
      cache: {status: $cache_status, artifact: $cache_artifact, reason: $cache_reason,
              materialization: $cache_materialization, materialization_ms: $cache_materialization_ms},
      build: {private_path: $build_path, ready: $build_ready},
      validation: {reusable_nodes: 0},
      next: ["source scripts/worktree-env.sh", "wt test fast"]
    }')"
  printf '%s\n' "$readiness" > "$readiness_path"
  printf '%s\n' "$readiness"
  wt_info "readiness written: $readiness_path"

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
Usage: wt status [id] [--no-fingerprint] [--format json|text]

One-screen worktree status (fast-path design E30). Sub-second: reads persisted
metadata, readiness.json and the newest validation evidence; runs three git
plumbing calls; never compiles anything. The fingerprint key comes from
`dev.fingerprint` (~1 s warm) — skip it with --no-fingerprint.

STATE is one of:
  READY                   evidence passed for merge/full on exactly this tree, tree clean
  PARTIALLY_VALIDATED     only fast/standard evidence passed for this tree (merge/full never ran)
  STALE                   env build tree exists but evidence is missing or for another tree / tree dirty
  NEEDS_FULL_VALIDATION   no env build tree (<build root>/<env>/lib) yet
  CACHE_CORRUPT_RECOVERABLE  readiness.json reports a corrupt cache restore
EOF
    return 0
  fi

  local id="" with_fp=1 format="text"
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --no-fingerprint) with_fp=0 ;;
      --format) shift; format="${1:-text}" ;;
      --format=*) format="${1#--format=}" ;;
      --json) format="json" ;;
      -*) wt_die "wt status: unknown option $1" ;;
      *) id="$1" ;;
    esac
    shift
  done
  [[ "$format" == "json" || "$format" == "text" ]] || wt_die "wt status: --format must be json or text"

  _wt_require_jq
  if [[ -z "$id" ]]; then
    id="$(wt_current_id 2>/dev/null || true)"
    [[ -n "$id" ]] || wt_die "not in a registered worktree (provide id explicitly)"
  fi
  wt_meta_exists "$id" || wt_die "no metadata for worktree '$id'"

  local mp path branch base_sha claimed
  mp="$(wt_meta_path "$id")"
  path="$(jq -r '.path' "$mp")"
  branch="$(jq -r '.branch' "$mp")"
  base_sha="$(jq -r '.base_commit // ""' "$mp")"
  claimed="$(jq -c '.claimed_paths // []' "$mp")"
  [[ -d "$path" ]] || wt_die "worktree path does not exist: $path (stale or removed)"

  # ── cheap git facts (three plumbing calls) ──────────────────────────────
  local head_sha cur_branch changed tree_sha clean=false
  head_sha="$(git -C "$path" rev-parse --verify -q HEAD 2>/dev/null || printf '')"
  cur_branch="$(git -C "$path" symbolic-ref --short -q HEAD 2>/dev/null || printf 'HEAD')"
  changed="$(wt_dirty_count "$path")"
  [[ "$changed" == "0" ]] && clean=true
  # write-tree = the index; with a clean tree it equals HEAD^{tree}. Never touches
  # the real index file: GIT_INDEX_FILE points at a throwaway copy.
  tree_sha="$(_wt_status_write_tree "$path")"

  # ── build dir ───────────────────────────────────────────────────────────
  local build_path build_exists=false build_size="-"
  build_path="$(_wt_private_build_path "$id")"
  if _wt_build_tree_exists "$build_path"; then
    build_exists=true
    build_size="$(du -sh "$build_path" 2>/dev/null | cut -f1)"
  fi

  # ── readiness (provenance) ──────────────────────────────────────────────
  local readiness_path cache_status="unknown" cache_artifact="null"
  readiness_path="$(_wt_private_tmp_dir "$id")/readiness.json"
  if [[ -f "$readiness_path" ]]; then
    cache_status="$(jq -r '.cache.status // "unknown"' "$readiness_path" 2>/dev/null || printf 'unknown')"
    cache_artifact="$(jq -c '.cache.artifact // null' "$readiness_path" 2>/dev/null || printf 'null')"
  fi

  # ── fingerprint (optional, ~1 s warm, never compiles the umbrella) ──────
  local fp_key="skipped" fp_json
  if [[ "$with_fp" == "1" ]]; then
    if fp_json="$(cd "$path" && _wt_substrate dev.fingerprint --format json 2>/dev/null | tail -n 1)" \
       && [[ -n "$fp_json" ]]; then
      fp_key="$(printf '%s' "$fp_json" | jq -r '.key // "unavailable"' 2>/dev/null || printf 'unavailable')"
    else
      fp_key="unavailable"
    fi
  fi

  # ── last validation evidence ────────────────────────────────────────────
  local evidence_dir newest="" ev_profile="-" ev_result="-" ev_age="-" ev_at="" ev_exit=""
  local ev_count=0 ev_tree="" ev_head="" matching_profiles=""
  evidence_dir="$(_wt_evidence_dir "$id" "$path")"
  if [[ -d "$evidence_dir" ]]; then
    # File names start with the ISO timestamp, so lexical order == chronological.
    newest="$(find "$evidence_dir" -maxdepth 1 -name '*.json' -type f 2>/dev/null | sort | tail -n 1)"
    ev_count="$(find "$evidence_dir" -maxdepth 1 -name '*.json' -type f 2>/dev/null | wc -l | tr -d ' ')"
  fi
  if [[ -n "$newest" ]]; then
    ev_profile="$(jq -r '.profile // "?"' "$newest" 2>/dev/null || printf '?')"
    ev_exit="$(jq -r '.exit_status // empty' "$newest" 2>/dev/null || true)"
    ev_at="$(jq -r '.generated_at // ""' "$newest" 2>/dev/null || true)"
    ev_tree="$(jq -r '.tree_sha // .meta.tree_sha // ""' "$newest" 2>/dev/null || true)"
    ev_head="$(jq -r '.head_sha // .meta.head_sha // ""' "$newest" 2>/dev/null || true)"
    case "$ev_exit" in
      0) ev_result="passed" ;;
      "") ev_result="unknown" ;;
      *) ev_result="failed (exit $ev_exit)" ;;
    esac
    ev_age="$(_wt_status_age "$ev_at")"
    # Profiles with a PASSED record for the current tree (for the READY rule).
    matching_profiles="$(_wt_status_matching_profiles "$evidence_dir" "$tree_sha" "$head_sha" "$path")"
  fi

  # ── STATE (first match wins) ────────────────────────────────────────────
  # 1. no env build tree (<root>/<env>/lib)          -> NEEDS_FULL_VALIDATION
  # 2. readiness says the cache restore is corrupt   -> CACHE_CORRUPT_RECOVERABLE
  # 3. env build tree but no evidence at all         -> STALE
  # 4. tree dirty, or newest evidence is for another
  #    tree (tree_sha/head_sha mismatch)             -> STALE
  # 5. newest evidence for this tree failed          -> STALE
  #    (an older pass does not carry over a failure)
  # 6. a passed merge|full record exists for this
  #    exact tree                                    -> READY
  # 7. only fast|standard passed for this tree
  #    (merge/full never ran on it)                  -> PARTIALLY_VALIDATED
  # Records written before the substrate stored tree_sha/head_sha (schema /1)
  # are matched by time instead: generated_at must be newer than the HEAD
  # commit — see _wt_status_matching_profiles.
  local state
  if [[ "$build_exists" != "true" ]]; then
    state="NEEDS_FULL_VALIDATION"
  elif [[ "$cache_status" == "corrupt" ]]; then
    state="CACHE_CORRUPT_RECOVERABLE"
  elif [[ -z "$newest" ]]; then
    state="STALE"
  elif [[ "$clean" != "true" ]]; then
    state="STALE"
  elif ! _wt_status_evidence_matches "$newest" "$tree_sha" "$head_sha" "$path"; then
    state="STALE"
  elif [[ "$ev_exit" != "0" ]]; then
    state="STALE"
  elif printf '%s\n' "$matching_profiles" | grep -qxE 'merge|full'; then
    state="READY"
  elif printf '%s\n' "$matching_profiles" | grep -qxE 'fast|standard'; then
    state="PARTIALLY_VALIDATED"
  else
    state="STALE"
  fi

  # ── render ──────────────────────────────────────────────────────────────
  if [[ "$format" == "json" ]]; then
    jq -n \
      --arg id "$id" --arg path "$path" --arg branch "$cur_branch" --arg meta_branch "$branch" \
      --arg base_sha "$base_sha" --arg head_sha "$head_sha" --arg tree_sha "$tree_sha" \
      --argjson changed "$changed" --argjson clean "$clean" \
      --arg build_path "$build_path" --argjson build_exists "$build_exists" --arg build_size "$build_size" \
      --arg fp_key "$fp_key" \
      --arg cache_status "$cache_status" --argjson cache_artifact "$cache_artifact" \
      --argjson claimed "$claimed" \
      --arg ev_path "${newest:-}" --arg ev_profile "$ev_profile" --arg ev_result "$ev_result" \
      --arg ev_at "$ev_at" --arg ev_age "$ev_age" --argjson ev_count "${ev_count:-0}" \
      --arg matching "$matching_profiles" \
      --arg state "$state" \
      '{
        schema: "prismatic.dev.worktree-status/1",
        worktree: {id: $id, path: $path, branch: $branch, metadata_branch: $meta_branch},
        base_sha: $base_sha, head_sha: $head_sha, tree_sha: $tree_sha,
        changed_files: $changed, clean: $clean,
        build: {private_path: $build_path, exists: $build_exists, size: $build_size},
        fingerprint: {key: $fp_key},
        cache: {status: $cache_status, artifact: $cache_artifact},
        claimed_paths: $claimed,
        last_validation: (if $ev_path == "" then null else
          {path: $ev_path, profile: $ev_profile, result: $ev_result, generated_at: $ev_at,
           age: $ev_age, records: $ev_count,
           passed_profiles_for_this_tree: ($matching | split("\n") | map(select(. != "")))}
          end),
        state: $state
      }'
    return 0
  fi

  local claimed_text
  claimed_text="$(printf '%s' "$claimed" | jq -r 'if length == 0 then "(none)" else join(", ") end')"
  printf 'Worktree:        %s\n' "$id"
  printf 'Base:            %s\n' "${base_sha:0:10}"
  printf 'Branch:          %s\n' "$cur_branch"
  [[ "$cur_branch" != "$branch" ]] && printf '                 (metadata says %s — branch drift)\n' "$branch"
  printf 'HEAD:            %s\n' "${head_sha:0:10}"
  if [[ "$build_exists" == "true" ]]; then
    printf 'Build path:      %s (exists, %s)\n' "$build_path" "$build_size"
  else
    printf 'Build path:      %s (no <env>/lib build tree yet)\n' "$build_path"
  fi
  printf 'Fingerprint key: %s\n' "${fp_key:0:16}"
  printf 'Cache:           %s\n' "$cache_status"
  printf 'Changed files:   %s\n' "$changed"
  printf 'Claimed paths:   %s\n' "$claimed_text"
  if [[ -n "$newest" ]]; then
    printf 'Last validation: %s %s, %s ago (%s records)\n' "$ev_profile" "$ev_result" "$ev_age" "$ev_count"
  else
    printf 'Last validation: none (%s)\n' "$evidence_dir"
  fi
  printf 'STATE:           %s\n' "$state"
}

_wt_status_write_tree() {
  # `git write-tree` against a throwaway copy of the index so the real index
  # is never rewritten by a status command. Empty string on failure.
  #
  # AI-review P1: every failure path here used to return the exact same empty
  # string a genuinely-treeless repo would produce — the caller's tree_sha
  # comparison (`_wt_status_evidence_matches`) then reads an empty tree_sha
  # as "doesn't match anything", surfacing as plain STALE with no hint that
  # the write-tree machinery itself broke (a missing git dir, a corrupt or
  # unreadable index, `write-tree` erroring on a broken index/objects dir).
  # That is a materially different situation from an up-to-date worktree
  # correctly showing STALE, and worth a diagnostic — not a caller-visible
  # behavior change, since `wt status`'s output format doesn't carry a
  # separate "why" column and this function's contract (empty string on any
  # failure) stays load-bearing for every existing caller.
  local path="$1" git_dir idx tmp_idx
  git_dir="$(git -C "$path" rev-parse --git-dir 2>/dev/null)" || {
    wt_warn "write-tree: cannot resolve .git dir for $path (not a git worktree?)"
    printf ''
    return 0
  }
  [[ "$git_dir" == /* ]] || git_dir="$path/$git_dir"
  idx="$git_dir/index"
  if [[ ! -f "$idx" ]]; then
    git -C "$path" rev-parse -q --verify 'HEAD^{tree}' 2>/dev/null || {
      wt_warn "write-tree: no index and no HEAD^{tree} for $path (unborn branch?)"
      printf ''
    }
    return 0
  fi
  tmp_idx="$(mktemp)"
  if ! cp "$idx" "$tmp_idx"; then
    wt_warn "write-tree: could not copy index $idx to a scratch file"
    rm -f "$tmp_idx"
    printf ''
    return 0
  fi
  if ! GIT_INDEX_FILE="$tmp_idx" git -C "$path" write-tree 2>/dev/null; then
    wt_warn "write-tree: git write-tree failed for $path (corrupt index or object store?)"
    printf ''
  fi
  rm -f "$tmp_idx"
}

_wt_status_age() {
  # Human age of an ISO-8601 UTC timestamp (fractional seconds allowed).
  local at="$1" secs
  [[ -n "$at" ]] || { printf '?'; return 0; }
  secs="$(printf '%s' "$at" | jq -Rr 'sub("\\.[0-9]+"; "") | try (now - fromdateiso8601 | floor) catch empty' 2>/dev/null || true)"
  [[ -n "$secs" ]] || { printf '?'; return 0; }
  if (( secs < 60 )); then printf '%ds' "$secs"
  elif (( secs < 3600 )); then printf '%dm' $((secs / 60))
  elif (( secs < 86400 )); then printf '%dh' $((secs / 3600))
  else printf '%dd' $((secs / 86400))
  fi
}

_wt_status_head_epoch() {
  git -C "$1" log -1 --format=%ct 2>/dev/null || printf '0'
}

_wt_status_evidence_matches() {
  # Does this evidence record describe the CURRENT tree?
  #   schema /2 records: tree_sha (preferred) or head_sha equality;
  #   schema /1 records (no tree/head recorded): generated_at newer than HEAD.
  local file="$1" tree_sha="$2" head_sha="$3" path="$4"
  local ev_tree ev_head ev_at ev_epoch head_epoch
  ev_tree="$(jq -r '.tree_sha // .meta.tree_sha // ""' "$file" 2>/dev/null || true)"
  ev_head="$(jq -r '.head_sha // .meta.head_sha // ""' "$file" 2>/dev/null || true)"
  if [[ -n "$ev_tree" ]]; then
    [[ -n "$tree_sha" && "$ev_tree" == "$tree_sha" ]]
    return $?
  fi
  if [[ -n "$ev_head" ]]; then
    [[ -n "$head_sha" && "$ev_head" == "$head_sha" ]]
    return $?
  fi
  ev_at="$(jq -r '.generated_at // ""' "$file" 2>/dev/null || true)"
  ev_epoch="$(printf '%s' "$ev_at" | jq -Rr 'sub("\\.[0-9]+"; "") | try fromdateiso8601 catch empty' 2>/dev/null || true)"
  [[ -n "$ev_epoch" ]] || return 1
  head_epoch="$(_wt_status_head_epoch "$path")"
  [[ "$ev_epoch" -ge "$head_epoch" ]]
}

_wt_status_matching_profiles() {
  # Profiles (one per line) that have a PASSED record for the current tree.
  local dir="$1" tree_sha="$2" head_sha="$3" path="$4" f
  while IFS= read -r f; do
    [[ -n "$f" ]] || continue
    [[ "$(jq -r '.exit_status // 1' "$f" 2>/dev/null)" == "0" ]] || continue
    _wt_status_evidence_matches "$f" "$tree_sha" "$head_sha" "$path" || continue
    jq -r '.profile // empty' "$f" 2>/dev/null
  done < <(find "$dir" -maxdepth 1 -name '*.json' -type f 2>/dev/null | sort) | sort -u
}

# ──────────────────────────────────────────────────────────────────────────
# wt doctor
# ──────────────────────────────────────────────────────────────────────────

wt_doctor() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt doctor [--strict] [--no-substrate]

Health check across all registered worktrees:
  - metadata path mismatches
  - missing worktree directories (stale)
  - branch drift
  - claimed_paths overlaps between active worktrees
  - high-risk path overlap warnings
  - emergency_override flags
  - substrate: launcher present + executable, `dev.env` answers within 5 s,
    registered build path == `dev.env` build_path (current worktree),
    no stray `<worktree>/_build` or `apps/prismatic_dev/_build` beside the
    private build path (symptom of a hook that did not derive its env;
    reported, never deleted); a legacy flat `<private build root>/lib` left
    from before per-env builds is named as information only (#2077; it does
    not change the exit code and is never deleted)

Exit codes:
  0 = clean
  1 = warnings only
  2 = errors (fatal — overlap on same file or missing path with active status)

--strict treats warnings as errors.
--no-substrate skips the mix-backed checks (offline / no deps).
EOF
    return 0
  fi

  local strict=0 with_substrate=1
  for a in "$@"; do
    [[ "$a" == "--strict" ]] && strict=1
    [[ "$a" == "--no-substrate" ]] && with_substrate=0
  done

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

  # ── substrate checks (EPIC 4) ───────────────────────────────────────────
  local launcher
  launcher="$(_wt_launcher)"
  if [[ ! -f "$launcher" ]]; then
    wt_error "substrate launcher missing: $launcher"
    errors=$((errors + 1))
  elif [[ ! -x "$launcher" ]]; then
    wt_error "substrate launcher not executable: $launcher"
    errors=$((errors + 1))
  else
    wt_ok "substrate launcher present and executable: $launcher"
  fi

  if [[ "$with_substrate" == "1" && -x "$launcher" ]]; then
    local t0 t1 elapsed env_json reported_build expected_build cur_id
    t0="$(date +%s)"
    if env_json="$(WT_SUBSTRATE_TIMEOUT=5 _wt_substrate dev.env --format json | tail -n 1)" && [[ -n "$env_json" ]]; then
      t1="$(date +%s)"
      elapsed=$((t1 - t0))
      if [[ "$elapsed" -gt 5 ]]; then
        wt_warn "substrate answered dev.env in ${elapsed}s (budget 5 s — cold build? run it once more)"
        warnings=$((warnings + 1))
      else
        wt_ok "substrate answers dev.env (${elapsed}s)"
      fi
      reported_build="$(printf '%s' "$env_json" | jq -r '.build_path // ""')"
      cur_id="$(wt_current_id 2>/dev/null || true)"
      if [[ -n "$cur_id" ]]; then
        expected_build="$(_wt_private_build_path "$cur_id")"
      else
        expected_build="$(git rev-parse --show-toplevel 2>/dev/null)/_build"
      fi
      if [[ "$(_wt_canon "$reported_build")" == "$(_wt_canon "$expected_build")" ]]; then
        wt_ok "registered build path matches dev.env: $reported_build"
      else
        wt_error "build path mismatch: registry derives $expected_build, dev.env reports $reported_build"
        errors=$((errors + 1))
      fi
    else
      wt_error "substrate does not answer dev.env within 5 s (see cause above)"
      errors=$((errors + 1))
    fi
  elif [[ "$with_substrate" == "0" ]]; then
    wt_info "substrate checks skipped (--no-substrate)"
  fi

  # Stray build dirs: a `_build` inside a linked worktree (or inside
  # apps/prismatic_dev) means some process ran mix there WITHOUT the derived
  # MIX_BUILD_ROOT — a second cold build beside the private one. Report only.
  # A `lib/` directly under the private root is the pre-#2077 flat layout,
  # where dev and test shared one tree; Mix no longer reads it.
  for f in "$active_dir"/*.json; do
    local sid spath sstatus stray
    sid="$(jq -r '.id' "$f")"
    sstatus="$(jq -r '.status' "$f")"
    spath="$(jq -r '.path' "$f")"
    [[ "$sstatus" == "active" && -d "$spath" ]] || continue
    for stray in "$spath/_build" "$spath/apps/prismatic_dev/_build"; do
      if [[ -d "$stray" ]]; then
        wt_warn "[$sid] stray build dir beside the private build path: $stray (private: $(_wt_private_build_path "$sid")) — a hook ran mix without deriving its env; inspect, then remove by hand"
        warnings=$((warnings + 1))
      fi
    done
    # Informational, not a warning: every worktree that built before #2077
    # has one, so counting it would turn doctor non-zero machine-wide (and
    # stop `just wt-doctor && just wt-test fast`) until someone deleted them.
    local legacy
    legacy="$(_wt_private_build_path "$sid")/lib"
    if [[ -d "$legacy" ]]; then
      wt_info "[$sid] legacy flat build tree: $legacy (dev and test merged, unused since #2077; builds now go to <root>/dev and <root>/test) — remove it by hand to reclaim the space"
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

Prints worktree-isolated env vars for the current worktree.
With --export, prepends `export ` (so output can be eval'd or sourced).
Use scripts/worktree-env.sh as `source scripts/worktree-env.sh` for a complete shell setup.

The values are computed by the canonical substrate (`mix dev.env`, owned by
apps/prismatic_dev, invoked through scripts/dev/prismatic-dev). There is no
bash re-implementation: if the substrate cannot answer, this command fails
and names the cause.
EOF
    return 0
  fi

  local with_export=0 a
  for a in "$@"; do [[ "$a" == "--export" ]] && with_export=1; done

  _wt_require_jq
  local id
  id="$(wt_current_id 2>/dev/null || true)"
  [[ -n "$id" ]] || wt_die "not in a registered worktree"

  local -a args=(dev.env)
  [[ "$with_export" == "1" ]] && args+=(--export)

  local out
  if ! out="$(_wt_substrate "${args[@]}")"; then
    wt_die "wt env: the substrate (mix dev.env) could not resolve the environment for '$id' — see the cause above; no fallback exists"
  fi
  [[ -n "$out" ]] || wt_die "wt env: the substrate returned no KEY=value lines for '$id'"
  printf '%s\n' "$out"
}

# ──────────────────────────────────────────────────────────────────────────
# wt test (quality gate layers)
# ──────────────────────────────────────────────────────────────────────────

wt_test() {
  if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
    cat <<'EOF'
Usage: wt test [layer]

Run quality gate at given layer:
  fast      mix format --check-formatted + mix compile.strict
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

  # Delegates to the canonical validation graph (EPIC 1, apps/prismatic_dev):
  # `wt test` no longer owns the layer definitions. Mapping (exact, never weaker):
  #   fast     -> mix dev.validate fast
  #   standard -> mix dev.validate standard      (superset of the old fast+stale)
  #   strict   -> mix dev.validate standard --with credo_strict
  #   full     -> mix dev.validate full
  # The ui layer stays a worktree-specific smoke test (no validation semantics).
  if [[ "$layer" != "ui" ]]; then
    local -a canon_args
    case "$layer" in
      fast)     canon_args=(fast) ;;
      standard) canon_args=(standard) ;;
      strict)   canon_args=(standard --with credo_strict) ;;
      full)     canon_args=(full) ;;
    esac
    _step "canonical validation (mix dev.validate ${canon_args[*]})" \
      mix dev.validate "${canon_args[@]}" --context worktree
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
  dirty_count="$(wt_dirty_count "$source_path")"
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
    dirty_count="$(wt_dirty_count "$path")"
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
      dirty_count="$(wt_dirty_count "$cpath")"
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
  status [id] [--format json]    One-screen status + STATE (default: current)
         [--no-fingerprint]      READY|STALE|PARTIALLY_VALIDATED|NEEDS_FULL_VALIDATION|CACHE_CORRUPT_RECOVERABLE
  doctor [--strict]              Health check across all worktrees (+ substrate checks)
         [--no-substrate]

SCOPE
  claim [--allow-overlap] <p>... Claim paths for current worktree
  unclaim <p>...                 Release paths

LIFECYCLE
  sync [--no-rebase]             Fetch + rebase from merge_target
  env [--export]                 Print isolated env vars (delegates to mix dev.env)
  test [layer]                   Run quality gates: fast|standard|strict|full|ui
  merge <id> <target>            Rebase, validate, merge worktree to target
  abandon <id> [--force]         Mark abandoned (preserves files)
  clean [--dry-run] [--force]    Remove merged/abandoned/missing-path worktrees
  prune                          git worktree prune
  audit [--json] [--check]       Lifecycle view of every linked worktree from git truth:
        [--base <ref>]           AGE DIRTY AHEAD ACTIVE STATE (BROKEN|GENERATED|ACTIVE|
                                 DIRTY_ABANDONED|UNLANDED|LANDED_RETIRABLE)
  sweep [--apply] [--base <ref>] Dry-run by default; --apply retires only LANDED_RETIRABLE
        [--delete-landed-branches] trees with every deletion signal positive (never prune)
  retire <id> --rescued-as <ref> Remove ONE dirty tree only when its full state equals <ref>
  reconcile [--apply]            Registry <-> git: register unlisted, archive gone, mark landed
  metrics [--json] [--since D]   created vs retired, net growth, lifetimes, current states

DIAGNOSTICS
  open-conflicts                 Show overlap conflicts
  repair-metadata [--dry-run]    Reconstruct missing metadata from git
  help                           This help

ENV
  WT_PARENT_ROOT      Override default ../prismatic-worktrees parent
  WT_ASSUME_YES=1     Skip confirmation prompts
  WT_STALE_DAYS       Days until worktree marked stale (default 14)
  WT_ACTIVE_WINDOW_S  Seconds since last commit/edit that still count as ACTIVE (86400)
  WT_SWEEP_MIN_AGE_S  Minimum age before `wt sweep --apply` may retire a tree (86400)
  PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1
                      Allow non-trivial edits in main repo root (audit logged)

DOCS
  docs/development/git-worktree-operating-system.md
  docs/development/tooling-consolidation/epic7-fastpath-design.md
  .aiad/policies/wos-worktree-os-doctrine.policy.md
EOF
}
