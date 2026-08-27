#!/usr/bin/env bash
# scripts/wt/lib.sh — Prismatic Git Worktree Operating System (core library)
#
# 🇨🇿 Sdílená knihovna pro `scripts/wt/wt` dispatcher.
# Žádné side-effects při sourcování. Žádné globální stavy mimo konstanty.
# Všechny funkce vrací nenulový exit code při chybě a logují přes wt_warn/wt_error.
#
# Pillar mapping:
#   - TEAM   (no bypass)        → emergency override pouze přes PRISMATIC_EMERGENCY_WORKTREE_OVERRIDE=1 + audit
#   - GITL   (traceability)     → každá operace zapíše JSONL event
#   - HYGIENE (clean repo)      → metadata izolovaná v .claude/worktrees/, build v tmp/
#   - SEAL   (security)         → fail-fast, žádné `eval`, žádné neauditované exec
#
# Konvence:
#   wt_*  — public funkce volané dispatcherem
#   _wt_* — interní helpery
#
# set strict mode pouze v dispatcheru, ne při sourcování (testy potřebují mock-friendly env).

# ──────────────────────────────────────────────────────────────────────────
# Constants
# ──────────────────────────────────────────────────────────────────────────

WT_SCHEMA_VERSION=1

WT_VALID_AGENTS=(human claude codex chatgpt autoheal ci release emergency)

WT_PROTECTED_BRANCHES=(main master develop)

# High-risk paths: claim overlap = HARD FAIL bez --allow-overlap.
# Důvod: změna těchto cest paralelně vede k merge konfliktům s vysokou
# pravděpodobností a k zablokování CI/buildu.
WT_HIGH_RISK_PATHS=(
  "mix.exs"
  "mix.lock"
  "config/"
  "justfile"
  "Makefile"
  "CLAUDE.md"
  "AGENTS.md"
  ".claude/"
  ".aiad/"
  "apps/prismatic_web/lib/prismatic_web/router.ex"
  "apps/prismatic_web/lib/prismatic_web/endpoint.ex"
  "apps/prismatic_api/lib/prismatic_api/endpoint.ex"
  "priv/repo/migrations/"
  "assets/package.json"
  "assets/package-lock.json"
  ".githooks/"
)

# Worktree parent root (sourcable / overridable via env).
: "${WT_PARENT_ROOT:=}"

# Port allocation strategy:
#   PHX_PORT       = 4100 + hash(id) % 800   → 4100..4899
#   LIVE_RELOAD    = 5100 + hash(id) % 800   → 5100..5899
# Důvod: vyhne se default 4000 (PHX_PORT main worktree), 4002 (Conductor),
# 4005 (Perimeter), 4006 (PerimeterWeb), 4007 (IDE).
WT_PORT_PHX_BASE=4100
WT_PORT_PHX_RANGE=800
WT_PORT_LR_BASE=5100
WT_PORT_LR_RANGE=800

# Stale threshold (days)
: "${WT_STALE_DAYS:=14}"

# ──────────────────────────────────────────────────────────────────────────
# Colors (skip if NO_COLOR=1)
# ──────────────────────────────────────────────────────────────────────────

if [[ "${NO_COLOR:-}" == "1" || ! -t 2 ]]; then
  WT_RED=''; WT_GREEN=''; WT_YELLOW=''; WT_CYAN=''; WT_DIM=''; WT_NC=''
else
  WT_RED=$'\033[0;31m'
  WT_GREEN=$'\033[0;32m'
  WT_YELLOW=$'\033[1;33m'
  WT_CYAN=$'\033[0;36m'
  WT_DIM=$'\033[2m'
  WT_NC=$'\033[0m'
fi

# ──────────────────────────────────────────────────────────────────────────
# Logging
# ──────────────────────────────────────────────────────────────────────────

wt_log()   { printf '%s\n' "$*" >&2; }
wt_info()  { printf '%s[wt]%s %s\n' "$WT_CYAN"  "$WT_NC" "$*" >&2; }
wt_ok()    { printf '%s[ok]%s %s\n' "$WT_GREEN" "$WT_NC" "$*" >&2; }
wt_warn()  { printf '%s[warn]%s %s\n' "$WT_YELLOW" "$WT_NC" "$*" >&2; }
wt_error() { printf '%s[err]%s %s\n' "$WT_RED"   "$WT_NC" "$*" >&2; }
wt_die()   { wt_error "$*"; exit 1; }

# ──────────────────────────────────────────────────────────────────────────
# Repo discovery
# ──────────────────────────────────────────────────────────────────────────

wt_repo_root() {
  # Returns absolute path to MAIN repo root (not worktree root).
  # Strategy: git rev-parse --git-common-dir → strip /.git, fallback to toplevel.
  local common_dir toplevel
  if ! common_dir="$(git rev-parse --git-common-dir 2>/dev/null)"; then
    return 1
  fi
  # When called from a worktree, --git-common-dir returns the MAIN .git path.
  if [[ "$common_dir" == /* ]]; then
    dirname "$common_dir"
  else
    toplevel="$(git rev-parse --show-toplevel 2>/dev/null)" || return 1
    # If git-common-dir is relative, it's relative to current dir or worktree.
    # Easiest: realpath.
    (cd "$toplevel" && cd "$common_dir" 2>/dev/null && cd .. && pwd)
  fi
}

wt_metadata_dir()  { printf '%s/.claude/worktrees' "$(wt_repo_root)"; }
wt_active_dir()    { printf '%s/active'  "$(wt_metadata_dir)"; }
wt_archive_dir()   { printf '%s/archive' "$(wt_metadata_dir)"; }
wt_reports_dir()   { printf '%s/reports' "$(wt_metadata_dir)"; }
wt_events_log()    { printf '%s/events.jsonl' "$(wt_metadata_dir)"; }

wt_parent_root() {
  # Default: sibling of repo root.
  if [[ -n "$WT_PARENT_ROOT" ]]; then
    printf '%s' "$WT_PARENT_ROOT"
  else
    printf '%s/../prismatic-worktrees' "$(wt_repo_root)"
  fi
}

# ──────────────────────────────────────────────────────────────────────────
# ID / slug / branch / path generators
# ──────────────────────────────────────────────────────────────────────────

wt_timestamp()  { date -u +'%Y%m%d-%H%M%S'; }
wt_iso8601()    { date -u +'%Y-%m-%dT%H:%M:%SZ'; }

wt_is_valid_agent() {
  local agent="$1"
  local a
  for a in "${WT_VALID_AGENTS[@]}"; do
    [[ "$a" == "$agent" ]] && return 0
  done
  return 1
}

wt_is_valid_slug() {
  # Lowercase alphanumeric + dash, length 1..64, no leading/trailing dash, no double-dash.
  local slug="$1"
  [[ -n "$slug" ]] || return 1
  [[ ${#slug} -le 64 ]] || return 1
  [[ "$slug" =~ ^[a-z0-9]([a-z0-9-]*[a-z0-9])?$ ]] || return 1
  [[ "$slug" != *--* ]] || return 1
  return 0
}

wt_make_id() {
  # agent purpose [timestamp] → agent-purpose-timestamp
  local agent="$1" purpose="$2" ts="${3:-$(wt_timestamp)}"
  wt_is_valid_agent "$agent" || { wt_error "invalid agent: $agent (allowed: ${WT_VALID_AGENTS[*]})"; return 64; }
  wt_is_valid_slug "$purpose" || { wt_error "invalid purpose slug: '$purpose' (lowercase a-z0-9-, max 64, no leading/trailing/double dashes)"; return 64; }
  printf '%s-%s-%s' "$agent" "$purpose" "$ts"
}

wt_make_branch() {
  # agent purpose timestamp → wt/agent/purpose/timestamp
  local agent="$1" purpose="$2" ts="$3"
  printf 'wt/%s/%s/%s' "$agent" "$purpose" "$ts"
}

wt_make_path() {
  # id → ${WT_PARENT_ROOT}/id  (concatenated; caller creates parent dir).
  # We don't normalize symlinks/.. because:
  #   (a) git worktree add accepts both absolute + relative paths;
  #   (b) python3/realpath dependency would add fragility for marginal benefit.
  local id="$1"
  local parent
  parent="$(wt_parent_root)"
  printf '%s/%s' "$parent" "$id"
}

# ──────────────────────────────────────────────────────────────────────────
# Deterministic port hash
# ──────────────────────────────────────────────────────────────────────────

_wt_hash_uint() {
  # FNV-1a 32-bit unsigned, pure bash. Stable across platforms (no md5/sha varia).
  local s="$1"
  local hash=2166136261 prime=16777619
  local i c byte
  for (( i=0; i<${#s}; i++ )); do
    c="${s:$i:1}"
    byte=$(printf '%d' "'$c")
    hash=$(( (hash ^ byte) * prime & 0xFFFFFFFF ))
  done
  printf '%u' "$hash"
}

wt_port_phx() {
  local id="$1"
  local h
  h="$(_wt_hash_uint "$id")"
  printf '%d' $(( WT_PORT_PHX_BASE + (h % WT_PORT_PHX_RANGE) ))
}

wt_port_live_reload() {
  local id="$1"
  local h
  h="$(_wt_hash_uint "$id")"
  printf '%d' $(( WT_PORT_LR_BASE + (h % WT_PORT_LR_RANGE) ))
}

# ──────────────────────────────────────────────────────────────────────────
# High-risk path detection
# ──────────────────────────────────────────────────────────────────────────

wt_is_high_risk_path() {
  # Returns 0 if path matches any high-risk pattern (file or dir prefix).
  local p="$1"
  # Normalize: strip leading ./ and trailing /.
  p="${p#./}"
  local hr
  for hr in "${WT_HIGH_RISK_PATHS[@]}"; do
    if [[ "$hr" == */ ]]; then
      # Directory prefix match.
      [[ "$p" == "${hr}"* || "$p" == "${hr%/}" ]] && return 0
    else
      [[ "$p" == "$hr" ]] && return 0
    fi
  done
  return 1
}

# ──────────────────────────────────────────────────────────────────────────
# JSON helpers (jq required)
# ──────────────────────────────────────────────────────────────────────────

_wt_require_jq() {
  command -v jq >/dev/null 2>&1 || wt_die "jq is required for worktree operations (install via 'brew install jq')"
}

wt_meta_path() {
  local id="$1"
  printf '%s/%s.json' "$(wt_active_dir)" "$id"
}

wt_meta_archive_path() {
  local id="$1"
  printf '%s/%s.json' "$(wt_archive_dir)" "$id"
}

wt_meta_exists() {
  [[ -f "$(wt_meta_path "$1")" ]]
}

wt_meta_init() {
  # Args: id path branch base_branch base_commit owner_agent purpose
  _wt_require_jq
  local id="$1" path="$2" branch="$3" base_branch="$4" base_commit="$5" owner_agent="$6" purpose="$7"
  local now meta_path
  now="$(wt_iso8601)"
  meta_path="$(wt_meta_path "$id")"
  mkdir -p "$(dirname "$meta_path")"
  jq -n \
    --argjson schema_version "$WT_SCHEMA_VERSION" \
    --arg id "$id" \
    --arg path "$path" \
    --arg branch "$branch" \
    --arg base_branch "$base_branch" \
    --arg base_commit "$base_commit" \
    --arg created_at "$now" \
    --arg updated_at "$now" \
    --arg owner_agent "$owner_agent" \
    --arg purpose "$purpose" \
    --arg status "active" \
    --arg merge_target "$base_branch" \
    --arg last_known_head "$base_commit" \
    '{
      schema_version: $schema_version,
      id: $id,
      path: $path,
      branch: $branch,
      base_branch: $base_branch,
      base_commit: $base_commit,
      created_at: $created_at,
      updated_at: $updated_at,
      owner_agent: $owner_agent,
      purpose: $purpose,
      status: $status,
      claimed_paths: [],
      blocked_paths: [],
      merge_target: $merge_target,
      quality_last_run: null,
      quality_status: "unknown",
      last_known_head: $last_known_head,
      notes: [],
      emergency_override: false
    }' > "$meta_path"
}

wt_meta_read() {
  _wt_require_jq
  local id="$1"
  local mp
  mp="$(wt_meta_path "$id")"
  [[ -f "$mp" ]] || { wt_error "no metadata for worktree '$id' at $mp"; return 1; }
  cat "$mp"
}

wt_meta_set() {
  # args: id key json_value
  _wt_require_jq
  local id="$1" key="$2" value="$3"
  local mp tmp
  mp="$(wt_meta_path "$id")"
  [[ -f "$mp" ]] || { wt_error "no metadata for worktree '$id'"; return 1; }
  tmp="$(mktemp)"
  jq --arg k "$key" --argjson v "$value" \
     --arg ts "$(wt_iso8601)" \
     '. + { ($k): $v, updated_at: $ts }' "$mp" > "$tmp" \
     || { rm -f "$tmp"; return 1; }
  mv "$tmp" "$mp"
}

wt_meta_set_string() {
  # args: id key string_value
  _wt_require_jq
  local id="$1" key="$2" value="$3"
  local mp tmp
  mp="$(wt_meta_path "$id")"
  [[ -f "$mp" ]] || { wt_error "no metadata for worktree '$id'"; return 1; }
  tmp="$(mktemp)"
  jq --arg k "$key" --arg v "$value" --arg ts "$(wt_iso8601)" \
     '. + { ($k): $v, updated_at: $ts }' "$mp" > "$tmp" \
     || { rm -f "$tmp"; return 1; }
  mv "$tmp" "$mp"
}

wt_meta_archive() {
  _wt_require_jq
  local id="$1"
  local active archive
  active="$(wt_meta_path "$id")"
  archive="$(wt_meta_archive_path "$id")"
  [[ -f "$active" ]] || { wt_error "cannot archive: no active metadata for $id"; return 1; }
  mkdir -p "$(dirname "$archive")"
  if [[ -f "$archive" ]]; then
    # Backup existing archive.
    mv "$archive" "${archive}.$(date -u +%s).bak"
  fi
  mv "$active" "$archive"
}

# ──────────────────────────────────────────────────────────────────────────
# Event log (JSONL append)
# ──────────────────────────────────────────────────────────────────────────

wt_event() {
  # args: event worktree_id branch actor command result details_json
  _wt_require_jq
  local event="$1" id="$2" branch="$3" actor="${4:-${USER:-unknown}}" command="$5" result="$6" details="${7:-{\}}"
  local log_path
  log_path="$(wt_events_log)"
  mkdir -p "$(dirname "$log_path")"
  jq -nc \
    --arg ts "$(wt_iso8601)" \
    --arg event "$event" \
    --arg id "$id" \
    --arg branch "$branch" \
    --arg actor "$actor" \
    --arg cmd "$command" \
    --arg result "$result" \
    --argjson details "$details" \
    '{timestamp:$ts,event:$event,worktree_id:$id,branch:$branch,actor:$actor,command:$cmd,result:$result,details:$details}' \
    >> "$log_path"
}

# ──────────────────────────────────────────────────────────────────────────
# Worktree introspection
# ──────────────────────────────────────────────────────────────────────────

_wt_canon() {
  # Canonicalize a path: resolve symlinks via cd && pwd -P. Empty input → empty.
  local p="$1"
  [[ -z "$p" ]] && return 0
  if [[ -d "$p" ]]; then
    (cd "$p" && pwd -P)
  else
    # Path may not exist (e.g. metadata pointing to deleted worktree); just print.
    printf '%s' "$p"
  fi
}

wt_current_id() {
  # Detect worktree id from current directory.
  # Strategy: find metadata file whose `path` equals current toplevel.
  # Compare via canonicalized paths to handle macOS /var ↔ /private/var symlinks.
  _wt_require_jq
  local toplevel
  toplevel="$(git rev-parse --show-toplevel 2>/dev/null)" || return 1
  local toplevel_canon
  toplevel_canon="$(_wt_canon "$toplevel")"
  local active_dir f id path path_canon
  active_dir="$(wt_active_dir)"
  [[ -d "$active_dir" ]] || return 1
  shopt -s nullglob
  for f in "$active_dir"/*.json; do
    path="$(jq -r '.path' "$f" 2>/dev/null)"
    path_canon="$(_wt_canon "$path")"
    if [[ "$path" == "$toplevel" || "$path_canon" == "$toplevel_canon" ]]; then
      id="$(jq -r '.id' "$f")"
      printf '%s' "$id"
      return 0
    fi
  done
  return 1
}

wt_list_active_ids() {
  _wt_require_jq
  local active_dir f
  active_dir="$(wt_active_dir)"
  [[ -d "$active_dir" ]] || return 0
  shopt -s nullglob
  for f in "$active_dir"/*.json; do
    jq -r '.id' "$f" 2>/dev/null
  done
}

wt_is_repo_root_main() {
  # Returns 0 if current dir is the MAIN repo root (not a worktree).
  local toplevel main_root
  toplevel="$(git rev-parse --show-toplevel 2>/dev/null)" || return 1
  main_root="$(wt_repo_root)"
  [[ "$toplevel" == "$main_root" ]]
}

wt_current_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null || printf 'unknown'
}

wt_is_dirty() {
  # 0 = dirty, 1 = clean. Args: optional path (default: current dir).
  local out
  out="$(wt_dirty_status "${1:-.}")"
  [[ -n "$out" ]]
}

wt_dirty_status() {
  # Prints porcelain status excluding append-only audit ledgers
  # (.aiad/audit/*.jsonl), same exclusion as quality-merge-result.sh:142.
  # The pre-commit gate and bypass detector append lines to these tracked
  # files AFTER staging (commit-gate-passed.jsonl, bypass_attempts.jsonl),
  # so they are dirty immediately after every commit. Without this
  # exclusion, wt clean/abandon/status/merge/doctor would treat a
  # just-committed worktree as dirty and refuse to operate on it — a
  # catch-22 unrelated to any real uncommitted work.
  # Args: optional path (default: current dir).
  local path="${1:-.}"
  git -C "$path" status --porcelain -- . ':!.aiad/audit/*.jsonl' 2>/dev/null
}

wt_dirty_count() {
  local path="${1:-.}"
  wt_dirty_status "$path" | wc -l | tr -d ' '
}

# ──────────────────────────────────────────────────────────────────────────
# Confirmation prompt
# ──────────────────────────────────────────────────────────────────────────

wt_confirm() {
  # Args: prompt
  # Returns 0 if confirmed, 1 if not.
  # Honors --yes / WT_ASSUME_YES=1.
  if [[ "${WT_ASSUME_YES:-0}" == "1" ]]; then
    return 0
  fi
  local prompt="$1" reply
  printf '%s%s%s [y/N] ' "$WT_YELLOW" "$prompt" "$WT_NC" >&2
  read -r reply || return 1
  [[ "$reply" =~ ^[yY]([eE][sS])?$ ]]
}

# ──────────────────────────────────────────────────────────────────────────
# End of lib.sh — operations live in operations.sh (sourced by dispatcher)
# ──────────────────────────────────────────────────────────────────────────
