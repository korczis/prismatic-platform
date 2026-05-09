#!/usr/bin/env bash
set -Eeuo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# pack-sources.sh — canonical Prismatic Platform source/context packer (v6)
# ═══════════════════════════════════════════════════════════════════════════════
#
# Single source of truth. Replaces:
#   - scripts/pack-sources-v3.sh (deterministic packer, v4 logic)
#   - scripts/pack-sources-v5.sh (DX/CI snapshot wrapper)
#
# Goals:
#   - Default = "balanced LLM source snapshot" — real code/tests/configs/docs,
#     no _build/deps/node_modules, no minified vendor JS, no generated reports.
#   - Audit-grade JSON manifest: member-type counts, breakdowns, exclusion
#     telemetry (top 50 excluded candidates >64KB with reason categorization),
#     duplicate detection, dirty-tree metadata.
#   - Snapshot mode (--snapshot / --ci) writes INTENT/FOCUS/AI_README/REPORT/
#     UPLOAD_INSTRUCTIONS/summary.json + optional CI artifact bundle.
#   - Deterministic: sorted file list, normalized tar metadata (when GNU tar),
#     stable owners, pinned mtime, COPYFILE_DISABLE=1.
#   - Real archive creation FAILS on dirty tree unless --allow-dirty.
#
# Quick start:
#   ./scripts/pack-sources.sh                    # balanced LLM snapshot
#   ./scripts/pack-sources.sh --profile core     # smallest reviewable
#   ./scripts/pack-sources.sh --dry-run --json   # machine-readable preview
#   ./scripts/pack-sources.sh --snapshot         # snapshot folder
#   ./scripts/pack-sources.sh --ci --since main  # CI artifact bundle
#   ./scripts/pack-sources.sh --verify ARCHIVE   # post-creation audit
#
# ═══════════════════════════════════════════════════════════════════════════════

readonly VERSION="6.0.0"
readonly SCRIPT_NAME="pack-sources"

export COPYFILE_DISABLE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

NPROC=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)
PARALLEL_JOBS=$((NPROC > 8 ? 8 : NPROC))

# ─────────────────────────────────────────────────────────────────────────────
# DEFAULTS — "balanced LLM source snapshot"
# ─────────────────────────────────────────────────────────────────────────────

TIMESTAMP=$(date +%Y%m%d-%H%M%S)
OUTPUT_DIR="."
OUTPUT_DIR_EXPLICIT=false
FORMAT="tar.gz"
COMPRESSION_LEVEL=6
INCLUDE_GIT=false
GIT_DEPTH=100
VERBOSE=false
DRY_RUN=false
QUIET=false
LIST_ARCHIVE=false
GENERATE_MANIFEST=true
PROFILE=""
JSON_OUTPUT=false
ESTIMATE_ONLY=false
VERIFY_ARCHIVE=""
DIFF_MANIFEST=""

# Incremental
SINCE_REF=""
CHANGED_MODE=false
RECENT_DAYS=0
TARGET_APP=""

# Content toggles (defaults: balanced LLM snapshot)
INCLUDE_TESTS=true
INCLUDE_DOCS=true
INCLUDE_AIAD=true
INCLUDE_CLAUDE_CONTEXT=true
INCLUDE_SESSION=false
INCLUDE_INFRA=true

# Low-signal toggles (default OFF — keeps archives lean)
INCLUDE_LOCKFILES=false
INCLUDE_VENDOR=false
INCLUDE_GENERATED=false
INCLUDE_STATIC=false
INCLUDE_LARGE_DATA=false
INCLUDE_REPORTS=false

# Size guards
MAX_FILE_MB=10
MAX_ARCHIVE_MB=512
WARN_LARGE_FILES=1
EXCLUDED_THRESHOLD_BYTES=${EXCLUDED_THRESHOLD_BYTES:-65536}

EXTRA_INCLUDE_PATTERNS=()
EXTRA_EXCLUDE_PATTERNS=()

# Snapshot / CI / DX
SNAPSHOT_MODE=false
CI_MODE=false
NAME_TAG=""
INTENT_TEXT=""
FOCUS_LIST=""
PREV_MANIFEST=""
ARTIFACT_BUNDLE=true
KEEP_ROOT_OUTPUTS=false
ALLOW_DIRTY=false
NON_INTERACTIVE=false

# Track which content toggles were explicitly set (so profile cannot clobber them)
declare -A EXPLICIT_TOGGLES=()

# Captured git state (filled by main()).
GIT_STATUS_PORCELAIN=""
GIT_DIRTY_CHANGED=0
GIT_DIRTY_UNTRACKED=0
GIT_DIRTY=false

# ─────────────────────────────────────────────────────────────────────────────
# COLORS / LOGGING
# ─────────────────────────────────────────────────────────────────────────────

if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]]; then
  C_RED=$'\033[0;31m'
  C_GREEN=$'\033[0;32m'
  C_YELLOW=$'\033[1;33m'
  C_BLUE=$'\033[0;34m'
  C_CYAN=$'\033[0;36m'
  C_MAGENTA=$'\033[0;35m'
  C_BOLD=$'\033[1m'
  C_DIM=$'\033[2m'
  C_RESET=$'\033[0m'
else
  C_RED='' C_GREEN='' C_YELLOW='' C_BLUE='' C_CYAN=''
  C_MAGENTA='' C_BOLD='' C_DIM='' C_RESET=''
fi

log()      { $QUIET || printf '%b\n' "${C_CYAN}▸${C_RESET} $1"; }
log_ok()   { $QUIET || printf '%b\n' "${C_GREEN}✓${C_RESET} $1"; }
log_warn() { printf '%b\n' "${C_YELLOW}⚠${C_RESET} $1" >&2; }
log_err()  { printf '%b\n' "${C_RED}✗${C_RESET} $1" >&2; }
log_debug(){ $VERBOSE && printf '%b\n' "${C_DIM}  $1${C_RESET}" || true; }

die() { log_err "$1"; exit "${2:-1}"; }

header() {
  $QUIET && return
  printf '\n%b\n\n' "${C_BOLD}${C_BLUE}═══ $1 ═══${C_RESET}"
}

# ─────────────────────────────────────────────────────────────────────────────
# UTILITIES
# ─────────────────────────────────────────────────────────────────────────────

human_size() {
  local bytes="${1:-0}"
  if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then echo "0B"; return; fi
  if   ((bytes >= 1073741824)); then awk -v b="$bytes" 'BEGIN{printf "%.1fGB", b/1073741824}'
  elif ((bytes >= 1048576));    then awk -v b="$bytes" 'BEGIN{printf "%.1fMB", b/1048576}'
  elif ((bytes >= 1024));       then awk -v b="$bytes" 'BEGIN{printf "%.1fKB", b/1024}'
  else echo "${bytes}B"
  fi
}

file_size() {
  stat -f%z "$1" 2>/dev/null || stat -c%s "$1" 2>/dev/null || echo 0
}

sha256() {
  if command -v shasum >/dev/null 2>&1; then
    shasum -a 256 "$1" 2>/dev/null | cut -d' ' -f1
  elif command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" 2>/dev/null | cut -d' ' -f1
  else
    echo "unknown"
  fi
}

detect_compressors() {
  PIGZ_AVAILABLE=false
  PZSTD_AVAILABLE=false
  ZSTD_AVAILABLE=false
  GTAR_AVAILABLE=false
  command -v pigz   >/dev/null 2>&1 && PIGZ_AVAILABLE=true || true
  command -v pzstd  >/dev/null 2>&1 && PZSTD_AVAILABLE=true || true
  command -v zstd   >/dev/null 2>&1 && ZSTD_AVAILABLE=true || true
  command -v gtar   >/dev/null 2>&1 && GTAR_AVAILABLE=true || true
}

tar_cmd() {
  if $GTAR_AVAILABLE; then echo "gtar"; else echo "tar"; fi
}

tar_supports_sort() {
  local tcmd
  tcmd=$(tar_cmd)
  "$tcmd" --sort=name -cf /dev/null --files-from=/dev/null 2>/dev/null
}

mark_explicit() { EXPLICIT_TOGGLES["$1"]=1; }

# ─────────────────────────────────────────────────────────────────────────────
# GIT HELPERS
# ─────────────────────────────────────────────────────────────────────────────

GIT_LS_CACHE=""
ensure_git_cache() {
  if [[ -z "$GIT_LS_CACHE" ]]; then
    GIT_LS_CACHE=$(git ls-tree -r --name-only HEAD 2>/dev/null || true)
  fi
}

get_tracked_files() {
  local pattern="${1:-}"
  ensure_git_cache
  if [[ -n "$pattern" ]]; then
    echo "$GIT_LS_CACHE" | grep -E "$pattern" || true
  else
    echo "$GIT_LS_CACHE"
  fi
}

get_changed_files() {
  git diff --name-only "$1" HEAD 2>/dev/null || true
}

get_recent_files() {
  git log --since="$1 days ago" --name-only --pretty=format: HEAD 2>/dev/null \
    | sort -u | grep -v '^$' || true
}

# ─────────────────────────────────────────────────────────────────────────────
# EXCLUSION CATEGORIES — single source of truth for path → reason mapping.
#
# Categories (in priority order):
#   build       — _build, deps, node_modules, .elixir_ls, .lexical, .pack, cover, .git*
#   binary      — *.beam *.so *.dylib *.o *.a *.plt *.ez *.class *.jar *.exe *.dll *.wasm
#   archive     — *.tar.{gz,zst} *.tgz *.zip *.7z *.dmg *.duckdb *.sqlite *.dump
#   junk        — macOS .DS_Store/._ resource forks, erl_crash.dump, repo-junk patterns
#   secret      — .env, .pem, .key, id_rsa, id_ed25519, credentials.json, kubeconfig
#   submodule   — garden/, data/reference/  (managed by /garden-* skills)
#   lockfile    — package-lock, yarn.lock, pnpm-lock, Cargo.lock — gated by --include-lockfiles
#   vendor      — /vendor/, plotly, daisyui — gated by --include-vendor
#   minified    — *.min.js, *.min.css, *.min.map — gated by --include-vendor
#   generated   — /_generated/, /generated/, /rendered/, /dist/, /build/, /out/, /_site/,
#                 graph-store.js, md-store.js, .graph.json — gated by --include-generated
#   static      — /priv/static/(assets|cache|uploads)/, sites/*/static/.../_assets,
#                 sites/*/static/cases/*/(rendered|_assets) — gated by --include-static
#   large-data  — /priv/data/*.{json,csv,sql,xml}, /data/*.{json,csv,sql,xml}
#                 — gated by --include-large-data
#   report      — docs/reports/, /reports/, *_report.json, phase*report*, *report*.{md,csv}
#                 — gated by --include-reports.  Catches sites/promo/scripts/phase1_report.json.
#   size_limit  — file > MAX_FILE_MB
# ─────────────────────────────────────────────────────────────────────────────

awk_categorize_function() {
  cat <<'AWK'
function categorize(p,    inc_lock, inc_vendor, inc_gen, inc_static, inc_ld, inc_reports) {
  inc_lock    = ENVIRON["INCLUDE_LOCKFILES"]
  inc_vendor  = ENVIRON["INCLUDE_VENDOR"]
  inc_gen     = ENVIRON["INCLUDE_GENERATED"]
  inc_static  = ENVIRON["INCLUDE_STATIC"]
  inc_ld      = ENVIRON["INCLUDE_LARGE_DATA"]
  inc_reports = ENVIRON["INCLUDE_REPORTS"]

  if (p ~ /(^|\/)(_build|deps|node_modules|\.git|\.elixir_ls|\.lexical|\.pack|cover|\.lsp|\.idea|\.vscode|\.fleet|\.zed)\//) return "build"

  if (p ~ /\.(beam|so|dylib|o|a|plt|ez|class|jar|war|pyc|pyo|exe|dll|lib|wasm|pdb)$/) return "binary"
  if (p ~ /\.dSYM(\/|$)/) return "binary"

  if (p ~ /\.(tar|tar\.gz|tar\.zst|tgz|tbz|tbz2|zip|7z|rar|dmg|iso)$/) return "archive"
  if (p ~ /\.(duckdb|sqlite|sqlite3|db|dump|bak|swp)$/) return "archive"
  if (p ~ /(^|\/)erl_crash\.dump$/) return "archive"

  if (p ~ /(^|\/)\.DS_Store$/) return "junk"
  if (p ~ /(^|\/)\._/) return "junk"
  if (p ~ /\.AppleDouble(\/|$)/) return "junk"
  if (p ~ /(^|\/)PHASE_B2_/) return "junk"
  if (p ~ /(^|\/)\.cache_fix\.txt$/) return "junk"
  if (p ~ /(^|\/)\.fail_baseline\.txt$/) return "junk"
  if (p ~ /(^|\/)\.aiad-backup/) return "junk"
  if (p ~ /(^|\/)\.aiad\.backup/) return "junk"
  if (p ~ /(^|\/)cascade_violations\.json$/) return "junk"

  if (p ~ /(^|\/)\.env(\.|$)/) return "secret"
  if (p ~ /(^|\/)credentials\.json$/) return "secret"
  if (p ~ /\.(pem|key|p12|kubeconfig)$/) return "secret"
  if (p ~ /(^|\/)(id_rsa|id_ed25519)(\.|$)/) return "secret"

  if (p ~ /(^|\/)garden\//) return "submodule"
  if (p ~ /(^|\/)data\/reference\//) return "submodule"

  if (inc_lock != "true") {
    if (p ~ /(^|\/)(package-lock\.json|yarn\.lock|pnpm-lock\.yaml|composer\.lock|Gemfile\.lock|poetry\.lock|Cargo\.lock)$/) return "lockfile"
  }

  if (inc_vendor != "true") {
    if (p ~ /\.min\.(js|css|map)$/) return "minified"
    if (p ~ /(^|\/)vendor\//) return "vendor"
    if (p ~ /(^|\/)assets\/vendor\//) return "vendor"
    if (p ~ /(^|\/)(plotly|daisyui|d3|chartjs|jquery|bootstrap)[\/\.]/) return "vendor"
  }

  if (inc_gen != "true") {
    if (p ~ /(^|\/)_generated\//) return "generated"
    if (p ~ /(^|\/)generated\//) return "generated"
    if (p ~ /(^|\/)rendered\//) return "generated"
    if (p ~ /\.generated\.(json|md|html|xml|csv)$/) return "generated"
    if (p ~ /(^|\/)(dist|build|out|_site|public\/build)\//) return "generated"
    if (p ~ /(^|\/)(graph|md|node|network)-store\.(js|json)$/) return "generated"
    if (p ~ /(^|\/)\.graph\.json$/) return "generated"
    if (p ~ /(^|\/)graph-?store\.json$/) return "generated"
  }

  if (inc_reports != "true") {
    # Top-level reports trees only — narrow to `docs/reports/` and a top-level
    # `reports/` directory to avoid false positives like
    # `apps/foo/lib/reports/query.ex` (a legit source module named "reports").
    if (p ~ /(^|\/)docs\/reports\//) return "report"
    if (p ~ /^reports\//) return "report"
    # Any "*report*.{json,md,html,csv,tsv}" basename (catches phase1_report.json etc).
    if (p ~ /(^|\/)phase[0-9]+[_-]?report[^\/]*\.(json|md|html|csv|tsv)$/) return "report"
    if (p ~ /(^|\/)[^\/]*report[^\/]*\.(json|md|html|csv|tsv)$/) return "report"
    if (p ~ /(^|\/)summary[_-]?report\.(json|md|html|csv|tsv)$/) return "report"
  }

  if (inc_static != "true") {
    if (p ~ /(^|\/)priv\/static\/(assets|cache|uploads)\//) return "static"
    if (p ~ /(^|\/)static\/build\//) return "static"
    if (p ~ /(^|\/)sites\/[^\/]+\/static\/[^\/]+\/_assets\//) return "static"
    if (p ~ /(^|\/)sites\/[^\/]+\/static\/cases\/[^\/]+\/(rendered|_assets)\//) return "static"
  }

  if (inc_ld != "true") {
    if (p ~ /(^|\/)priv\/data\/.+\.(json|jsonl|csv|tsv|sql|xml)$/) return "large-data"
    if (p ~ /(^|\/)data\/.+\.(json|jsonl|csv|tsv|sql|xml)$/) return "large-data"
    # GeoIP / MaxMind binary databases — large, opaque, never useful in source pack.
    if (p ~ /\.mmdb$/) return "large-data"
    # Binary test fixtures — large media not part of source review.
    if (p ~ /(^|\/)test\/fixtures\/.+\.(jpg|jpeg|png|gif|mp4|mkv|webm|bin|pdf|zip)$/) return "large-data"
  }

  if (inc_gen != "true") {
    # Benchmark output (HTML/JSON/CSV inside benchmark/results/ trees).
    if (p ~ /(^|\/)benchmark(s)?\/results\/.+\.(html|json|csv|tsv)$/) return "generated"
  }

  return ""
}
AWK
}

apply_default_excludes() {
  local list_file="$1"
  local tmp="${list_file}.f"
  INCLUDE_LOCKFILES="$INCLUDE_LOCKFILES" \
  INCLUDE_VENDOR="$INCLUDE_VENDOR" \
  INCLUDE_GENERATED="$INCLUDE_GENERATED" \
  INCLUDE_STATIC="$INCLUDE_STATIC" \
  INCLUDE_LARGE_DATA="$INCLUDE_LARGE_DATA" \
  INCLUDE_REPORTS="$INCLUDE_REPORTS" \
  awk "$(awk_categorize_function)
{ if (categorize(\$0) == \"\") print \$0 }" "$list_file" > "$tmp" || true
  mv "$tmp" "$list_file"
}

# ─────────────────────────────────────────────────────────────────────────────
# PROFILE SYSTEM
# ─────────────────────────────────────────────────────────────────────────────

apply_profile() {
  local profile="$1"
  case "$profile" in
    core)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_LOCKFILES=false
      INCLUDE_VENDOR=false
      INCLUDE_GENERATED=false
      INCLUDE_STATIC=false
      INCLUDE_LARGE_DATA=false
      INCLUDE_REPORTS=false
      INCLUDE_GIT=false
      ;;
    claude)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      ;;
    chatgpt)
      FORMAT="zip"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_VENDOR=false
      INCLUDE_GENERATED=false
      INCLUDE_STATIC=false
      ;;
    bugfix)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=50
      ;;
    infra)
      INCLUDE_TESTS=false
      INCLUDE_DOCS=false
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      ;;
    product)
      INCLUDE_TESTS=false
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=false
      ;;
    dd)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=500
      INCLUDE_STATIC=true
      ;;
    promo)
      INCLUDE_TESTS=false
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_STATIC=true
      ;;
    analyst)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_STATIC=true
      INCLUDE_GENERATED=true
      INCLUDE_REPORTS=true
      ;;
    full)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      INCLUDE_STATIC=true
      INCLUDE_REPORTS=true
      ;;
    forensic)
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=1000
      INCLUDE_LOCKFILES=true
      INCLUDE_VENDOR=true
      INCLUDE_GENERATED=true
      INCLUDE_STATIC=true
      INCLUDE_LARGE_DATA=true
      INCLUDE_REPORTS=true
      ;;
    default|balanced|"")
      :
      ;;
    *)
      die "Unknown profile: $profile. Available: default (alias for balanced), balanced, core, claude, chatgpt, bugfix, infra, product, dd, promo, analyst, full, forensic"
      ;;
  esac
}

# ─────────────────────────────────────────────────────────────────────────────
# FILE LIST GENERATION
# ─────────────────────────────────────────────────────────────────────────────

generate_file_list() {
  local list_file="$1"

  log "Building file list (git-indexed)..."
  : > "$list_file"

  if [[ -n "$SINCE_REF" ]]; then
    log "Incremental: files changed since ${C_BOLD}$SINCE_REF${C_RESET}"
    get_changed_files "$SINCE_REF" >> "$list_file"
    add_core_files "$list_file"
  elif $CHANGED_MODE; then
    log "Incremental: files changed vs HEAD~1"
    get_changed_files "HEAD~1" >> "$list_file"
    add_core_files "$list_file"
  elif ((RECENT_DAYS > 0)); then
    log "Incremental: files changed in last ${C_BOLD}$RECENT_DAYS${C_RESET} days"
    get_recent_files "$RECENT_DAYS" >> "$list_file"
    add_core_files "$list_file"
  elif [[ -n "$TARGET_APP" ]]; then
    log "Targeted: app ${C_BOLD}$TARGET_APP${C_RESET}"
    {
      echo "CLAUDE.md"
      echo "AGENTS.md"
      echo "README.md"
      echo "mix.exs"
      echo "mix.lock"
      echo "config/config.exs"
      echo "config/dev.exs"
      echo "config/prod.exs"
      echo "config/runtime.exs"
      get_tracked_files "^apps/${TARGET_APP}/"
    } >> "$list_file"
  else
    select_all_relevant_files "$list_file"
  fi

  apply_default_excludes "$list_file"
  apply_size_filter "$list_file"
  apply_custom_filters "$list_file"

  sort -u "$list_file" | grep -v '^$' > "${list_file}.sorted" || true
  mv "${list_file}.sorted" "$list_file"

  local count
  count=$(wc -l < "$list_file" | tr -d ' ')
  log_ok "Selected $count files"

  critical_paths_check "$list_file"
  compute_member_breakdown "$list_file"
  compute_excluded_telemetry "$list_file"
  compute_large_duplicates "$list_file"
}

add_core_files() {
  local list_file="$1"
  cat >> "$list_file" << 'EOF'
CLAUDE.md
AGENTS.md
README.md
mix.exs
mix.lock
EOF
}

select_all_relevant_files() {
  local list_file="$1"

  cat >> "$list_file" << 'EOF'
CLAUDE.md
AGENTS.md
README.md
LICENSE
LICENSE.md
SECURITY.md
CHANGELOG.md
mix.exs
mix.lock
.credo.exs
.formatter.exs
.dialyzer_ignore.exs
.tool-versions
.gitignore
justfile
Justfile
Makefile
fly.toml
Dockerfile
.dockerignore
docker-compose.yml
docker-compose.yaml
EOF

  {
    get_tracked_files '^apps/[^/]+/mix\.exs$'
    get_tracked_files '^apps/[^/]+/lib/.*\.ex$'
    get_tracked_files '^apps/[^/]+/lib/.*\.heex$'
    get_tracked_files '^apps/[^/]+/lib/.*\.eex$'
    get_tracked_files '^apps/[^/]+/lib/.*\.leex$'
    get_tracked_files '^apps/[^/]+/CLAUDE\.md$'
    get_tracked_files '^apps/[^/]+/AGENTS\.md$'
    get_tracked_files '^apps/[^/]+/README\.md$'
    get_tracked_files '^apps/[^/]+/\.formatter\.exs$'
    get_tracked_files '^apps/[^/]+/\.credo\.exs$'
    get_tracked_files '^config/.*\.exs$'
  } >> "$list_file"

  if $INCLUDE_TESTS; then
    {
      get_tracked_files '^apps/[^/]+/test/.*\.exs$'
      get_tracked_files '^test/.*\.(ex|exs)$'
      get_tracked_files '^apps/[^/]+/test/.*\.ex$'
    } >> "$list_file"
  fi

  {
    get_tracked_files '^apps/[^/]+/priv/repo/migrations/.*\.exs$'
    get_tracked_files '^apps/[^/]+/priv/.*\.(exs|ex|eex|heex|sql|toml)$'
  } >> "$list_file"

  {
    get_tracked_files '^apps/[^/]+/assets/js/.*\.(js|ts|tsx|jsx)$'
    get_tracked_files '^apps/[^/]+/assets/css/.*\.(css|scss)$'
    get_tracked_files '^apps/[^/]+/assets/.*\.config\.(js|ts|cjs|mjs)$'
    get_tracked_files '^apps/[^/]+/assets/package\.json$'
    get_tracked_files '^apps/[^/]+/assets/tailwind\.config\.(js|cjs|mjs)$'
  } >> "$list_file"

  {
    get_tracked_files '^sites/[^/]+/templates/.*\.(html|xml)$'
    get_tracked_files '^sites/[^/]+/.*\.(toml|json|yml|yaml)$'
    get_tracked_files '^sites/[^/]+/scripts/.*\.(sh|py|js)$'
    get_tracked_files '^sites/[^/]+/(Dockerfile|justfile|Makefile|README\.md|CLAUDE\.md|AGENTS\.md)$'
    if $INCLUDE_STATIC; then
      get_tracked_files '^sites/[^/]+/content/.*\.(md|html|toml)$'
      get_tracked_files '^sites/[^/]+/static/.*\.(js|css|json|txt|xml|svg|html)$'
    fi
    if $INCLUDE_GENERATED; then
      get_tracked_files '^sites/[^/]+/static/'
    fi
  } >> "$list_file"

  if $INCLUDE_STATIC; then
    {
      get_tracked_files '^apps/[^/]+/priv/content/.*\.md$'
      get_tracked_files '^apps/[^/]+/priv/content/.*\.toml$'
      get_tracked_files '^apps/[^/]+/priv/content/.*\.html$'
      get_tracked_files '^apps/[^/]+/priv/templates/.*\.(html|heex|eex)$'
    } >> "$list_file"
  fi

  if $INCLUDE_AIAD; then
    {
      get_tracked_files '^\.aiad/(README|SPEC|STRUCTURE|QUICKSTART|GITLAB_INTEGRATION|AI-TOOLING-INDEX)\.md$'
      get_tracked_files '^\.aiad/manifest\.toml$'
      get_tracked_files '^\.aiad/aiad_(llm_backends|runtime_policy)\.json$'
      get_tracked_files '^\.aiad/policies/.*\.md$'
      get_tracked_files '^\.aiad/commands/.*\.md$'
      get_tracked_files '^\.aiad/pipelines/.*\.md$'
    } >> "$list_file"
    case "$PROFILE" in
      analyst|full|forensic|claude)
        {
          get_tracked_files '^\.aiad/agents/.*\.(md|yaml|json)$'
          get_tracked_files '^\.aiad/providers/.*\.(md|yaml|json)$'
        } >> "$list_file"
        ;;
    esac
  fi

  if $INCLUDE_CLAUDE_CONTEXT; then
    {
      get_tracked_files '^\.claude/CLAUDE\.md$'
      get_tracked_files '^\.claude/AGENT_REGISTRY\.md$'
      get_tracked_files '^\.claude/COMMAND_REGISTRY\.md$'
      get_tracked_files '^\.claude/KNOWLEDGE_INDEX\.md$'
      get_tracked_files '^\.claude/commands/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/workflows/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/protocols/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/modules/.*\.(md|yaml|json)$'
      get_tracked_files '^\.claude/skills/.*\.(md|yaml|json)$'
      $INCLUDE_SESSION && get_tracked_files '^\.claude/session-context/'
    } >> "$list_file"
    case "$PROFILE" in
      analyst|full|forensic|claude)
        get_tracked_files '^\.claude/agents/.*\.(md|yaml|json)$' >> "$list_file"
        ;;
    esac
  fi

  if $INCLUDE_DOCS; then
    {
      get_tracked_files '^docs/.*\.md$'
      get_tracked_files '^docs/.*\.(yml|yaml|json|toml)$'
      $INCLUDE_CLAUDE_CONTEXT && get_tracked_files '^\.claude/documentation/'
    } >> "$list_file"
  fi

  if $INCLUDE_INFRA; then
    {
      get_tracked_files '^\.github/'
      get_tracked_files '^\.gitlab-ci'
      get_tracked_files '^scripts/.*\.(sh|exs|py)$'
      get_tracked_files '^\.githooks/'
    } >> "$list_file"
  fi

  if $INCLUDE_STATIC; then
    {
      get_tracked_files '^apps/[^/]+/priv/static/.*\.(html|json|svg|xml|txt|css|js)$'
      get_tracked_files '^sites/[^/]+/static/'
    } >> "$list_file"
  fi

  if $INCLUDE_GENERATED || $INCLUDE_REPORTS; then
    {
      get_tracked_files '^docs/reports/'
      get_tracked_files '^reports/'
    } >> "$list_file"
  fi

  if $INCLUDE_LARGE_DATA; then
    {
      get_tracked_files '^apps/[^/]+/priv/.*\.(json|jsonl|csv|tsv|sql|xml)$'
      get_tracked_files '^data/.*\.(json|jsonl|csv|tsv|sql|xml)$'
    } >> "$list_file"
  fi
}

apply_size_filter() {
  local list_file="$1"
  [[ "$MAX_FILE_MB" -le 0 ]] && return 0

  local size_cache="${list_file}.sizes"
  git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true

  local max_bytes=$((MAX_FILE_MB * 1024 * 1024))
  local tmp="${list_file}.s"

  awk -v max="$max_bytes" '
    NR==FNR { sizes[$2]=$1; next }
    { s = (($0 in sizes) ? sizes[$0] : 0); if (s <= max) print $0 }
  ' "$size_cache" "$list_file" > "$tmp" || true

  awk -v max="$max_bytes" '
    NR==FNR { sizes[$2]=$1; next }
    { s = (($0 in sizes) ? sizes[$0] : 0); if (s > max) print s, $0 }
  ' "$size_cache" "$list_file" | sort -rn > "${list_file}.dropped" || true

  mv "$tmp" "$list_file"
  rm -f "$size_cache"
}

apply_custom_filters() {
  local list_file="$1"
  local pattern tmp

  for pattern in "${EXTRA_EXCLUDE_PATTERNS[@]}"; do
    [[ -z "$pattern" ]] && continue
    tmp="${list_file}.x"
    grep -vE "$pattern" "$list_file" > "$tmp" 2>/dev/null || true
    mv "$tmp" "$list_file"
  done

  if ((${#EXTRA_INCLUDE_PATTERNS[@]} > 0)); then
    ensure_git_cache
    tmp="${list_file}.i"
    cp "$list_file" "$tmp"
    for pattern in "${EXTRA_INCLUDE_PATTERNS[@]}"; do
      [[ -z "$pattern" ]] && continue
      echo "$GIT_LS_CACHE" | grep -E "$pattern" >> "$tmp" || true
    done
    sort -u "$tmp" > "$list_file"
    rm -f "$tmp"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# CRITICAL-PATH ASSERTION
# ─────────────────────────────────────────────────────────────────────────────

critical_paths_check() {
  local list_file="$1"
  if [[ -n "$SINCE_REF" ]] || $CHANGED_MODE || ((RECENT_DAYS > 0)) || [[ -n "$TARGET_APP" ]]; then
    return 0
  fi

  local probes=(
    "^apps/[^/]+/lib/.*\.heex$|apps/prismatic_web/lib|Phoenix HEEx templates"
  )
  if $INCLUDE_INFRA; then
    probes+=(
      "^\.github/workflows/|.github/workflows|GitHub Actions workflows"
      "^scripts/.*\.sh$|scripts|Shell scripts"
    )
  fi
  if $INCLUDE_STATIC; then
    probes+=(
      "^sites/promo/content/|sites/promo/content|Zola promo content"
      "^apps/prismatic_web/priv/content/|apps/prismatic_web/priv/content|Promo markdown content"
    )
  fi

  local missing=0 first=true
  for probe in "${probes[@]}"; do
    local pattern="${probe%%|*}" rest="${probe#*|}"
    local dir="${rest%%|*}" label="${rest#*|}"
    [[ -d "$dir" ]] || continue
    if ! grep -qE "$pattern" "$list_file" 2>/dev/null; then
      if $first; then log_warn "Critical path probe found gaps:"; first=false; fi
      log_warn "  - $label is in tree but NOT in archive"
      missing=$((missing + 1))
    fi
  done

  if ((missing > 0)); then
    log_warn "  $missing critical path(s) missing — archive may be 'green but parked'."
  else
    log_debug "Critical path check: all probes present"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# TELEMETRY: member type counts, excluded candidates, large duplicates
# ─────────────────────────────────────────────────────────────────────────────

GIT_TREE_CACHE=""
ensure_git_tree_cache() {
  if [[ -z "$GIT_TREE_CACHE" ]] && [[ -n "${TEMP_DIR:-}" ]]; then
    GIT_TREE_CACHE="$TEMP_DIR/git-tree.tsv"
    git ls-tree -r -l HEAD 2>/dev/null \
      | awk -F'\t' '{
          n = split($1, hdr, /[ ]+/)
          mode=hdr[1]; type=hdr[2]; sha=hdr[3]; size=hdr[4]
          path=$2
          printf "%s\t%s\t%s\t%s\t%s\n", mode, type, sha, size, path
        }' > "$GIT_TREE_CACHE" || true
  fi
}

compute_member_breakdown() {
  local list_file="$1"
  ensure_git_tree_cache
  local out="${list_file}.member-counts"
  if [[ ! -s "$GIT_TREE_CACHE" ]]; then
    {
      echo "PACK_REGULAR_FILE_COUNT=0"
      echo "PACK_SYMLINK_COUNT=0"
      echo "PACK_DIRECTORY_COUNT=0"
      echo "PACK_MEMBER_COUNT=0"
    } > "$out"
    return 0
  fi

  awk -F'\t' '
    NR==FNR { mode_of[$5]=$1; next }
    {
      m = ($0 in mode_of) ? mode_of[$0] : ""
      if      (m == "120000") sym++
      else if (m == "040000") dir++
      else                    reg++
    }
    END {
      printf "PACK_REGULAR_FILE_COUNT=%d\n", reg+0
      printf "PACK_SYMLINK_COUNT=%d\n",      sym+0
      printf "PACK_DIRECTORY_COUNT=%d\n",    dir+0
      printf "PACK_MEMBER_COUNT=%d\n",       (reg+0)+(sym+0)+(dir+0)
    }
  ' "$GIT_TREE_CACHE" "$list_file" > "$out"
}

compute_excluded_telemetry() {
  local list_file="$1"
  ensure_git_tree_cache
  local out_excluded="${list_file}.excluded-large.tsv"
  local out_counts="${list_file}.exclusion-counts.tsv"
  : > "$out_excluded"
  : > "$out_counts"
  [[ -s "$GIT_TREE_CACHE" ]] || return 0

  local incl_set="${list_file}.incl-set"
  sort -u "$list_file" > "$incl_set"

  local thresh="$EXCLUDED_THRESHOLD_BYTES"
  INCLUDE_LOCKFILES="$INCLUDE_LOCKFILES" \
  INCLUDE_VENDOR="$INCLUDE_VENDOR" \
  INCLUDE_GENERATED="$INCLUDE_GENERATED" \
  INCLUDE_STATIC="$INCLUDE_STATIC" \
  INCLUDE_LARGE_DATA="$INCLUDE_LARGE_DATA" \
  INCLUDE_REPORTS="$INCLUDE_REPORTS" \
  awk -F'\t' -v thresh="$thresh" "
    $(awk_categorize_function)
    NR==FNR { incl[\$0]=1; next }
    {
      size=\$4+0; path=\$5
      if (path in incl) next
      if (size <= thresh) next
      r = categorize(path)
      if (r == \"\") r = \"other\"
      printf \"%s\t%d\t%s\n\", path, size, r
    }
  " "$incl_set" "$GIT_TREE_CACHE" \
    | sort -t $'\t' -k2,2 -nr > "$out_excluded" || true

  if [[ -s "${list_file}.dropped" ]]; then
    awk '{ printf "%s\t%d\tsize_limit\n", $2, $1 }' "${list_file}.dropped" >> "$out_excluded"
    sort -t $'\t' -k2,2 -nr -o "$out_excluded" "$out_excluded" || true
  fi

  awk -F'\t' '{ c[$3]++ } END { for (k in c) printf "%s\t%d\n", k, c[k] }' \
    "$out_excluded" | sort -t $'\t' -k2,2 -nr > "$out_counts" || true

  rm -f "$incl_set"
}

compute_large_duplicates() {
  local list_file="$1"
  ensure_git_tree_cache
  local out="${list_file}.duplicates.tsv"
  : > "$out"
  [[ -s "$GIT_TREE_CACHE" ]] || return 0

  local thresh="$EXCLUDED_THRESHOLD_BYTES"
  awk -F'\t' -v thresh="$thresh" '
    NR==FNR { incl[$0]=1; next }
    {
      sha=$3; size=$4+0; path=$5
      if (!(path in incl)) next
      if (size <= thresh) next
      if (sha in seen) {
        groups[sha] = (groups[sha] == "" ? path : groups[sha] "\t" path)
        gsize[sha]  = size
      } else {
        seen[sha]   = path
        gsize[sha]  = size
      }
    }
    END {
      for (sha in groups) {
        printf "%s\t%d\t%s\t%s\n", sha, gsize[sha], seen[sha], groups[sha]
      }
    }
  ' "$list_file" "$GIT_TREE_CACHE" > "$out" || true
}

# ─────────────────────────────────────────────────────────────────────────────
# COMPRESSION
# ─────────────────────────────────────────────────────────────────────────────

deterministic_tar_flags() {
  local flags=""
  local tcmd
  tcmd=$(tar_cmd)

  if "$tcmd" --sort=name -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="--sort=name"
  fi
  if "$tcmd" --owner=0 --group=0 -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="$flags --owner=0 --group=0"
  fi
  local git_time
  # %cI = strict ISO 8601 (no internal spaces) — prevents word-splitting when
  # `$flags` is intentionally split inside create_tar_gz/create_tar_zst.
  git_time=$(git log -1 --format=%cI HEAD 2>/dev/null || true)
  if [[ -n "$git_time" ]] && "$tcmd" --mtime="2024-01-01T00:00:00Z" -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="$flags --mtime=$git_time"
  fi
  echo "$flags"
}

create_tar_gz() {
  local file_list="$1" output="$2" tcmd det
  tcmd=$(tar_cmd)
  det=$(deterministic_tar_flags)

  if $PIGZ_AVAILABLE; then
    log "Compressing with pigz ($PARALLEL_JOBS threads, deterministic)..."
    # shellcheck disable=SC2086
    ($tcmd -cf - $det -T "$file_list" 2>/dev/null || true) | \
      pigz -"$COMPRESSION_LEVEL" -p "$PARALLEL_JOBS" --rsyncable > "$output"
  else
    log "Compressing with gzip..."
    # shellcheck disable=SC2086
    $tcmd $det -czf "$output" -T "$file_list" 2>/dev/null || true
  fi
}

create_tar_zst() {
  local file_list="$1" output="$2" tcmd det
  tcmd=$(tar_cmd)
  det=$(deterministic_tar_flags)

  if $PZSTD_AVAILABLE; then
    log "Compressing with pzstd ($PARALLEL_JOBS threads, level $COMPRESSION_LEVEL)..."
    # shellcheck disable=SC2086
    ($tcmd -cf - $det -T "$file_list" 2>/dev/null || true) | \
      pzstd -"$COMPRESSION_LEVEL" -p "$PARALLEL_JOBS" -o "$output"
  elif $ZSTD_AVAILABLE; then
    log "Compressing with zstd..."
    # shellcheck disable=SC2086
    ($tcmd -cf - $det -T "$file_list" 2>/dev/null || true) | \
      zstd -"$COMPRESSION_LEVEL" -T"$PARALLEL_JOBS" -o "$output"
  else
    die "zstd not available. Install: brew install zstd"
  fi
}

create_zip() {
  local file_list="$1" output="$2"
  log "Creating zip archive (deterministic)..."
  command -v zip >/dev/null 2>&1 || die "zip not available"
  zip -X -r -"$COMPRESSION_LEVEL" "$output" -@ < "$file_list" >/dev/null 2>&1
}

create_git_bundle() {
  local output_base="$1"
  local bundle="${output_base}.git-bundle"
  log "Creating git bundle ($GIT_DEPTH commits)..."
  if git bundle create "$bundle" --all --depth="$GIT_DEPTH" 2>/dev/null; then
    log_ok "Git bundle: $(basename "$bundle") ($(human_size "$(file_size "$bundle")"))"
    echo "$bundle"
  else
    log_warn "Git bundle creation failed (non-fatal)"
    echo ""
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# MANIFEST
# ─────────────────────────────────────────────────────────────────────────────

generate_manifest() {
  local archive="$1" file_list="$2" duration="${3:-0}" temp_dir="${4:-.}"
  local manifest="${archive}.manifest.json"

  local size checksum file_count
  size=$(file_size "$archive")
  checksum=$(sha256 "$archive")

  # Count actual archive members. On a dirty tree, file_list may reference
  # paths that no longer exist on disk → tar silently drops them. Source the
  # actual count from the archive so the manifest reflects reality.
  local actual_listing="$temp_dir/archive-listing.txt"
  case "$archive" in
    *.tar.gz|*.tgz)  tar -tzf "$archive" 2>/dev/null > "$actual_listing" || true ;;
    *.tar.zst)       zstd -d -c "$archive" 2>/dev/null | tar -t > "$actual_listing" || true ;;
    *.zip)           unzip -Z1 "$archive" 2>/dev/null > "$actual_listing" || true ;;
  esac

  if [[ -s "$actual_listing" ]]; then
    file_count=$(wc -l < "$actual_listing" | tr -d ' ')
  else
    file_count=$(wc -l < "$file_list" | tr -d ' ')
  fi

  # Member counts (regular/symlink/directory/member) — from git tree, but
  # narrowed to the actual archive listing when available.
  local PACK_REGULAR_FILE_COUNT=0 PACK_SYMLINK_COUNT=0 PACK_DIRECTORY_COUNT=0 PACK_MEMBER_COUNT=0
  if [[ -s "$actual_listing" ]] && [[ -s "${GIT_TREE_CACHE:-/dev/null}" ]]; then
    # Recompute counts from actual archive listing (dirty-tree-correct).
    local member_recount
    member_recount=$(awk -F'\t' '
      NR==FNR { mode_of[$5]=$1; next }
      {
        m = ($0 in mode_of) ? mode_of[$0] : ""
        if      (m == "120000") sym++
        else if (m == "040000") dir++
        else                    reg++
      }
      END {
        printf "PACK_REGULAR_FILE_COUNT=%d\nPACK_SYMLINK_COUNT=%d\nPACK_DIRECTORY_COUNT=%d\nPACK_MEMBER_COUNT=%d\n", reg+0, sym+0, dir+0, (reg+0)+(sym+0)+(dir+0)
      }
    ' "$GIT_TREE_CACHE" "$actual_listing")
    eval "$member_recount"
  elif [[ -f "${file_list}.member-counts" ]]; then
    # shellcheck disable=SC1090
    source "${file_list}.member-counts"
  fi

  local git_branch git_commit git_commit_full git_commit_time
  git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
  git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
  git_commit_full=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
  git_commit_time=$(git log -1 --format=%cI HEAD 2>/dev/null || echo "unknown")

  local size_cache="$temp_dir/sizes.txt"
  if [[ ! -s "$size_cache" ]]; then
    git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
  fi

  local total_bytes
  total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
    "$size_cache" "$file_list")

  # Extension breakdown (top 20)
  local ext_breakdown
  ext_breakdown=$(awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" \
    | sort | uniq -c | sort -rn \
    | awk 'NR<=20 {printf "      \"%s\": %d,\n", $2, $1}')
  ext_breakdown=$(printf '%s' "$ext_breakdown" | sed '$ s/,$//')

  # Directory breakdown (top 20)
  local dir_breakdown
  dir_breakdown=$(cut -d/ -f1 "$file_list" | sort | uniq -c | sort -rn \
    | awk 'NR<=20 {printf "      \"%s\": %d,\n", $2, $1}')
  dir_breakdown=$(printf '%s' "$dir_breakdown" | sed '$ s/,$//')

  # App breakdown (handles zero-match without breaking pipefail)
  local app_breakdown
  app_breakdown=$( { grep '^apps/' "$file_list" 2>/dev/null || true; } \
    | cut -d/ -f2 | sort | uniq -c | sort -rn \
    | awk 'NR<=30 {printf "      \"%s\": %d,\n", $2, $1}')
  app_breakdown=$(printf '%s' "$app_breakdown" | sed '$ s/,$//')

  # Top 20 largest INCLUDED files. Escape backslash + double-quote in paths
  # before embedding in JSON (git-tracked paths cannot contain `"`, but
  # backslashes are legal on macOS/Linux checkouts and would corrupt JSON).
  local top_files
  top_files=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
    "$size_cache" "$file_list" | sort -rn \
    | awk 'NR<=20 {
        path=$0; sub(/^[^ ]+ /, "", path)
        gsub(/\\/, "\\\\", path); gsub(/"/, "\\\"", path)
        printf "      {\"path\": \"%s\", \"size_bytes\": %d},\n", path, $1
      }')
  top_files=$(printf '%s' "$top_files" | sed '$ s/,$//')

  # Top 50 excluded large candidates with reason (same JSON escape).
  local excluded_top="[]"
  if [[ -s "${file_list}.excluded-large.tsv" ]]; then
    excluded_top=$(awk -F'\t' 'NR<=50 {
        path=$1; gsub(/\\/, "\\\\", path); gsub(/"/, "\\\"", path)
        printf "      {\"path\": \"%s\", \"size_bytes\": %d, \"reason\": \"%s\"},\n", path, $2, $3
      }' "${file_list}.excluded-large.tsv")
    excluded_top="[
$(printf '%s' "$excluded_top" | sed '$ s/,$//')
    ]"
  fi

  # Exclusion reason counts
  local reason_counts="{}"
  if [[ -s "${file_list}.exclusion-counts.tsv" ]]; then
    reason_counts=$(awk -F'\t' '{printf "      \"%s\": %d,\n", $1, $2}' "${file_list}.exclusion-counts.tsv")
    reason_counts="{
$(printf '%s' "$reason_counts" | sed '$ s/,$//')
    }"
  fi

  # Large duplicates (JSON-escape each path element).
  local duplicates="[]"
  if [[ -s "${file_list}.duplicates.tsv" ]]; then
    duplicates=$(awk -F'\t' 'NR<=20 {
      sha=$1; size=$2;
      paths=""
      for (i=3; i<=NF; i++) {
        path=$i; gsub(/\\/, "\\\\", path); gsub(/"/, "\\\"", path)
        if (paths != "") paths=paths","; paths=paths"\""path"\""
      }
      printf "      {\"sha\": \"%s\", \"size_bytes\": %d, \"paths\": [%s]},\n", sha, size, paths
    }' "${file_list}.duplicates.tsv")
    duplicates="[
$(printf '%s' "$duplicates" | sed '$ s/,$//')
    ]"
  fi

  # Incremental info
  local incremental_json="null"
  if   [[ -n "$SINCE_REF" ]]; then incremental_json="{\"mode\": \"since\", \"ref\": \"$SINCE_REF\"}"
  elif $CHANGED_MODE;             then incremental_json="{\"mode\": \"changed\", \"ref\": \"HEAD~1\"}"
  elif ((RECENT_DAYS > 0));       then incremental_json="{\"mode\": \"recent_days\", \"days\": $RECENT_DAYS}"
  elif [[ -n "$TARGET_APP" ]];    then incremental_json="{\"mode\": \"app\", \"app\": \"$TARGET_APP\"}"
  fi

  local profile_json="null"
  [[ -n "$PROFILE" ]] && profile_json="\"$PROFILE\""

  local est_tokens=$((total_bytes / 4))
  local dirty_porcelain_escaped
  dirty_porcelain_escaped=$(printf '%s' "$GIT_STATUS_PORCELAIN" \
    | awk '{ gsub(/\\/, "\\\\"); gsub(/"/, "\\\""); printf "%s\\n", $0 }')

  local warnings_json="[]"
  if $GIT_DIRTY; then
    warnings_json="[\"working tree dirty at archive time — manifest contains git.dirty_files snapshot\"]"
  fi

  cat > "$manifest" << EOF
{
  "version": "$VERSION",
  "generator": "$SCRIPT_NAME",
  "created": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "platform": "prismatic-platform",
  "archive": {
    "name": "$(basename "$archive")",
    "format": "$FORMAT",
    "size_bytes": $size,
    "size_human": "$(human_size "$size")",
    "file_count": $file_count,
    "regular_file_count": $PACK_REGULAR_FILE_COUNT,
    "symlink_count": $PACK_SYMLINK_COUNT,
    "directory_count": $PACK_DIRECTORY_COUNT,
    "member_count": $PACK_MEMBER_COUNT,
    "checksum_sha256": "$checksum",
    "compression_level": $COMPRESSION_LEVEL,
    "uncompressed_bytes": $total_bytes,
    "uncompressed_human": "$(human_size "$total_bytes")",
    "compression_ratio": "$(awk -v s="$size" -v u="$total_bytes" 'BEGIN{ if (u>0) printf "%.1f%%", (s/u)*100; else print "N/A" }')"
  },
  "git": {
    "branch": "$git_branch",
    "commit_short": "$git_commit",
    "commit_full": "$git_commit_full",
    "commit_time": "$git_commit_time",
    "dirty": $GIT_DIRTY,
    "dirty_changed_count": $GIT_DIRTY_CHANGED,
    "dirty_untracked_count": $GIT_DIRTY_UNTRACKED,
    "dirty_porcelain": "$dirty_porcelain_escaped",
    "bundle_included": $INCLUDE_GIT,
    "bundle_depth": $GIT_DEPTH
  },
  "options": {
    "profile": $profile_json,
    "include_tests": $INCLUDE_TESTS,
    "include_docs": $INCLUDE_DOCS,
    "include_aiad": $INCLUDE_AIAD,
    "include_claude_context": $INCLUDE_CLAUDE_CONTEXT,
    "include_session": $INCLUDE_SESSION,
    "include_infra": $INCLUDE_INFRA,
    "include_lockfiles": $INCLUDE_LOCKFILES,
    "include_vendor": $INCLUDE_VENDOR,
    "include_generated": $INCLUDE_GENERATED,
    "include_static": $INCLUDE_STATIC,
    "include_large_data": $INCLUDE_LARGE_DATA,
    "include_reports": $INCLUDE_REPORTS,
    "max_file_mb": $MAX_FILE_MB,
    "max_archive_mb": $MAX_ARCHIVE_MB,
    "excluded_threshold_bytes": $EXCLUDED_THRESHOLD_BYTES,
    "parallel_jobs": $PARALLEL_JOBS,
    "incremental": $incremental_json,
    "allow_dirty": $ALLOW_DIRTY
  },
  "breakdown": {
    "by_extension": {
$ext_breakdown
    },
    "by_directory": {
$dir_breakdown
    },
    "by_app": {
$app_breakdown
    },
    "top_largest_files": [
$top_files
    ],
    "excluded_large_candidates": $excluded_top,
    "exclusion_reason_counts": $reason_counts,
    "large_duplicates": $duplicates
  },
  "analysis": {
    "estimated_tokens": $est_tokens,
    "estimated_tokens_human": "~$((est_tokens / 1000))K",
    "pack_duration_seconds": $duration
  },
  "reproducibility": {
    "deterministic_tar": $(tar_supports_sort 2>/dev/null && echo "true" || echo "false"),
    "normalized_ownership": true,
    "normalized_timestamps": true,
    "sorted_file_list": true,
    "copyfile_disabled": true
  },
  "tools": {
    "pigz": $PIGZ_AVAILABLE,
    "zstd": $ZSTD_AVAILABLE,
    "pzstd": $PZSTD_AVAILABLE,
    "gtar": $GTAR_AVAILABLE,
    "cpu_cores": $NPROC
  },
  "warnings": $warnings_json
}
EOF

  log_ok "Manifest: $(basename "$manifest")"
}

# ─────────────────────────────────────────────────────────────────────────────
# VERIFY
# ─────────────────────────────────────────────────────────────────────────────

verify_archive() {
  local archive="$1" errors=0 warnings=0
  header "Verifying Archive: $(basename "$archive")"

  if [[ ! -f "$archive" ]]; then
    log_err "Archive not found: $archive"; return 1
  fi
  local size
  size=$(file_size "$archive")
  ((size == 0)) && { log_err "Archive is empty (0 bytes)"; return 1; }
  log_ok "Archive exists: $(human_size "$size")"

  local manifest="${archive}.manifest.json"
  local manifest_dirty=false
  local manifest_include_vendor=false
  local manifest_include_lockfiles=false
  local manifest_profile=""
  local manifest_member_count=0

  if [[ -f "$manifest" ]]; then
    local expected actual
    expected=$(grep -o '"checksum_sha256": "[^"]*"' "$manifest" | cut -d'"' -f4)
    actual=$(sha256 "$archive")
    if [[ "$expected" == "$actual" ]]; then
      log_ok "Checksum matches: ${actual:0:16}..."
    else
      log_err "Checksum mismatch! manifest=$expected actual=$actual"
      errors=$((errors + 1))
    fi
    grep -q '"dirty": true' "$manifest" && manifest_dirty=true
    grep -q '"include_vendor": true' "$manifest" && manifest_include_vendor=true
    grep -q '"include_lockfiles": true' "$manifest" && manifest_include_lockfiles=true
    manifest_profile=$(grep -o '"profile": "[^"]*"' "$manifest" | head -1 | cut -d'"' -f4 || true)
    manifest_member_count=$(grep -o '"member_count": [0-9]*' "$manifest" | head -1 | grep -o '[0-9]*' || echo 0)

    if $manifest_dirty; then
      log_warn "Manifest reports dirty=true (archive was made on a dirty working tree)"
      warnings=$((warnings + 1))
    fi
  else
    log_warn "No manifest at: $manifest"
    warnings=$((warnings + 1))
  fi

  # Use a tempfile for the listing to avoid pipefail+SIGPIPE issues on huge
  # archives, and to allow grep -q to use the file directly.
  local listing_file
  listing_file=$(mktemp)
  # shellcheck disable=SC2064
  trap "rm -f '$listing_file'" RETURN
  case "$archive" in
    *.tar.gz|*.tgz)
      tar -tzf "$archive" 2>/dev/null > "$listing_file" \
        || { log_err "tar.gz integrity FAILED"; return 1; }
      log_ok "tar.gz integrity: ok"
      ;;
    *.tar.zst)
      if zstd -d -c "$archive" 2>/dev/null | tar -t >/dev/null 2>&1; then
        zstd -d -c "$archive" 2>/dev/null | tar -t > "$listing_file"
        log_ok "tar.zst integrity: ok"
      else
        log_err "tar.zst integrity FAILED"
        return 1
      fi
      ;;
    *.zip)
      if unzip -t "$archive" >/dev/null 2>&1; then
        unzip -Z1 "$archive" 2>/dev/null > "$listing_file"
        log_ok "zip integrity: ok"
      else
        log_err "zip integrity FAILED"
        return 1
      fi
      ;;
    *)
      log_err "Unknown archive format: $archive"; return 1 ;;
  esac

  local sensitive
  # Anchor each pattern to a path-segment boundary. Avoid matching every file
  # whose name happens to contain "credentials" / "id_rsa" as a substring
  # (we want the actual `credentials.json`, not e.g. `…credentials_property_test.exs`).
  sensitive=$(grep -E '(^|/)(\.env|\.env\..+|credentials\.json|id_rsa(\.pub)?|id_ed25519(\.pub)?|kubeconfig)$|\.(pem|key|p12)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$sensitive" ]]; then
    log_err "Potentially sensitive files in archive:"
    printf '%s\n' "$sensitive" | sed 's/^/    /'
    errors=$((errors + 1))
  else
    log_ok "No forbidden/sensitive files detected"
  fi

  local leakage
  leakage=$(grep -E '(^|/)(_build|deps|node_modules)/' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$leakage" ]]; then
    log_err "Build/dep directory leakage:"
    printf '%s\n' "$leakage" | sed 's/^/    /'
    errors=$((errors + 1))
  else
    log_ok "No _build/deps/node_modules leakage"
  fi

  local binouts
  binouts=$(grep -E '\.(beam|so|dylib|a|o|ez|plt|class|jar|wasm|exe|dll)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$binouts" ]]; then
    log_err "Compiled binary outputs in archive:"
    printf '%s\n' "$binouts" | sed 's/^/    /'
    errors=$((errors + 1))
  else
    log_ok "No compiled binary outputs"
  fi

  local archives
  archives=$(grep -E '\.(tar|tar\.gz|tar\.zst|tgz|zip|7z|dmg|duckdb|sqlite|db)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$archives" ]]; then
    log_warn "Archive/database files inside archive:"
    printf '%s\n' "$archives" | sed 's/^/    /'
    warnings=$((warnings + 1))
  fi

  local forks
  forks=$(grep -E '(^|/)\._' "$listing_file" 2>/dev/null | head -3 || true)
  if [[ -n "$forks" ]]; then
    log_warn "macOS resource forks (._) present:"
    printf '%s\n' "$forks" | sed 's/^/    /'
    warnings=$((warnings + 1))
  else
    log_ok "No macOS resource forks"
  fi

  local mins
  mins=$(grep -E '\.min\.(js|css)$' "$listing_file" 2>/dev/null | head -5 || true)
  if [[ -n "$mins" ]] && ! $manifest_include_vendor; then
    if [[ "$manifest_profile" != "forensic" && "$manifest_profile" != "analyst" && "$manifest_profile" != "full" ]]; then
      log_warn "Minified vendor assets present (manifest does not allow vendor):"
      printf '%s\n' "$mins" | sed 's/^/    /'
      warnings=$((warnings + 1))
    fi
  else
    log_ok "No unauthorised minified vendor assets"
  fi

  local dupes
  dupes=$(sort "$listing_file" | uniq -d | head -5 || true)
  if [[ -n "$dupes" ]]; then
    log_warn "Duplicate paths in archive:"
    printf '%s\n' "$dupes" | sed 's/^/    /'
    warnings=$((warnings + 1))
  else
    log_ok "No duplicate paths"
  fi

  if [[ "$manifest_profile" != "infra" ]]; then
    local missing=()
    for cf in CLAUDE.md mix.exs README.md; do
      if ! grep -qx "$cf" "$listing_file" 2>/dev/null; then
        missing+=("$cf")
      fi
    done
    if [[ ${#missing[@]} -eq 0 ]]; then
      log_ok "Critical files present: CLAUDE.md mix.exs README.md"
    else
      log_warn "Missing critical files: ${missing[*]}"
      warnings=$((warnings + 1))
    fi
  fi

  if [[ -f "$manifest" ]]; then
    local m_count a_count
    m_count=$(grep -o '"file_count": [0-9]*' "$manifest" | grep -o '[0-9]*' | head -1)
    a_count=$(wc -l < "$listing_file" | tr -d ' ')
    if [[ "$m_count" -gt 0 ]] && [[ "$a_count" -gt 0 ]]; then
      local diff=$((a_count - m_count))
      if [[ ${diff#-} -le 2 ]]; then
        log_ok "Manifest/archive file count consistent ($a_count vs $m_count)"
      else
        log_warn "Manifest/archive count drift: manifest=$m_count archive=$a_count"
        warnings=$((warnings + 1))
      fi
    fi
    if [[ "$manifest_member_count" -gt 0 ]] && [[ "$a_count" -gt 0 ]]; then
      local mdiff=$((a_count - manifest_member_count))
      if [[ ${mdiff#-} -le 2 ]]; then
        log_ok "Manifest member_count consistent with archive listing"
      else
        log_warn "member_count drift: manifest=$manifest_member_count archive=$a_count"
        warnings=$((warnings + 1))
      fi
    fi
  fi

  echo ""
  if   ((errors > 0));   then log_err  "Verification FAILED: $errors error(s), $warnings warning(s)"; return 1
  elif ((warnings > 0)); then log_warn "Verification PASSED with $warnings warning(s)"; return 0
  else                        log_ok   "Verification PASSED: all checks clean"; return 0
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# MANIFEST DIFF
# ─────────────────────────────────────────────────────────────────────────────

diff_against_manifest() {
  local file_list="$1" prev_manifest="$2"

  if [[ ! -f "$prev_manifest" ]]; then
    log_err "Previous manifest not found: $prev_manifest"; return 1
  fi

  header "Manifest Diff"
  log "Comparing current file list against: $(basename "$prev_manifest")"

  local prev_archive_name prev_archive_dir prev_archive
  prev_archive_name=$(grep -o '"name": "[^"]*"' "$prev_manifest" | head -1 | cut -d'"' -f4)
  prev_archive_dir=$(dirname "$prev_manifest")
  prev_archive="${prev_archive_dir}/${prev_archive_name}"

  local prev_files curr_sorted
  prev_files=$(mktemp)
  curr_sorted=$(mktemp)

  if [[ -f "$prev_archive" ]]; then
    case "$prev_archive" in
      *.tar.gz|*.tgz) tar -tf "$prev_archive" 2>/dev/null | sort > "$prev_files" ;;
      *.tar.zst)     zstd -d -c "$prev_archive" 2>/dev/null | tar -t | sort > "$prev_files" ;;
      *.zip)         unzip -Z1 "$prev_archive" 2>/dev/null | sort > "$prev_files" ;;
      *)             log_warn "Unsupported archive format for diff"; rm -f "$prev_files" "$curr_sorted"; return 1 ;;
    esac
  else
    local prev_count curr_count
    prev_count=$(grep -o '"file_count": [0-9]*' "$prev_manifest" | grep -o '[0-9]*' | head -1)
    curr_count=$(wc -l < "$file_list" | tr -d ' ')
    printf "  Previous: %s files\n  Current:  %s files\n  Delta:    %s files\n" \
      "$prev_count" "$curr_count" "$((curr_count - prev_count))"
    rm -f "$prev_files" "$curr_sorted"
    return 0
  fi

  sort "$file_list" > "$curr_sorted"

  local added removed prev_total curr_total
  added=$(comm -13 "$prev_files" "$curr_sorted" | wc -l | tr -d ' ')
  removed=$(comm -23 "$prev_files" "$curr_sorted" | wc -l | tr -d ' ')
  prev_total=$(wc -l < "$prev_files" | tr -d ' ')
  curr_total=$(wc -l < "$curr_sorted" | tr -d ' ')

  printf '%bSummary:%b\n' "$C_BOLD" "$C_RESET"
  printf "  Previous: %s\n  Current:  %s\n  Added:    +%s\n  Removed:  -%s\n" \
    "$prev_total" "$curr_total" "$added" "$removed"

  if ((added > 0)); then
    printf '\n%bAdded (first 20):%b\n' "$C_BOLD" "$C_RESET"
    comm -13 "$prev_files" "$curr_sorted" | head -20 | sed 's/^/  + /'
  fi
  if ((removed > 0)); then
    printf '\n%bRemoved (first 20):%b\n' "$C_BOLD" "$C_RESET"
    comm -23 "$prev_files" "$curr_sorted" | head -20 | sed 's/^/  - /'
  fi

  rm -f "$prev_files" "$curr_sorted"
  log_ok "Diff complete"
}

# ─────────────────────────────────────────────────────────────────────────────
# DRY RUN REPORT
# ─────────────────────────────────────────────────────────────────────────────

dry_run_report() {
  local file_list="$1" temp_dir="$2"
  local total
  total=$(wc -l < "$file_list" | tr -d ' ')

  local size_cache="$temp_dir/sizes.txt"
  if [[ ! -s "$size_cache" ]]; then
    git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
  fi

  local total_bytes
  total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
    "$size_cache" "$file_list")
  local total_tokens=$((total_bytes / 4))
  local est_compressed=$((total_bytes * 30 / 100))

  # Member counts (sourced if present)
  local PACK_REGULAR_FILE_COUNT=0 PACK_SYMLINK_COUNT=0 PACK_DIRECTORY_COUNT=0 PACK_MEMBER_COUNT=0
  if [[ -f "${file_list}.member-counts" ]]; then
    # shellcheck disable=SC1090
    source "${file_list}.member-counts"
  fi

  if $JSON_OUTPUT; then
    local ext_json app_json top_json excluded_json="[]" reason_counts_json="{}"

    ext_json=$(awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" \
      | sort | uniq -c | sort -rn \
      | awk 'NR<=15 {if(NR>1) printf ","; printf "\"%s\":%d", $2, $1}')

    app_json=$( { grep '^apps/' "$file_list" 2>/dev/null || true; } \
      | cut -d/ -f2 | sort | uniq -c | sort -rn \
      | awk 'NR<=15 {if(NR>1) printf ","; printf "\"%s\":%d", $2, $1}')

    top_json=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
      "$size_cache" "$file_list" | sort -rn \
      | awk 'NR<=10 {if(NR>1) printf ","; printf "{\"path\":\"%s\",\"size\":%d}", $2, $1}')

    if [[ -s "${file_list}.excluded-large.tsv" ]]; then
      excluded_json=$(awk -F'\t' 'NR<=10 {if(NR>1) printf ","; printf "{\"path\":\"%s\",\"size\":%d,\"reason\":\"%s\"}", $1, $2, $3}' "${file_list}.excluded-large.tsv")
      excluded_json="[$excluded_json]"
    fi

    if [[ -s "${file_list}.exclusion-counts.tsv" ]]; then
      reason_counts_json=$(awk -F'\t' 'BEGIN{first=1} {if(!first) printf ","; printf "\"%s\":%d", $1, $2; first=0}' "${file_list}.exclusion-counts.tsv")
      reason_counts_json="{$reason_counts_json}"
    fi

    cat << EOF
{
  "dry_run": true,
  "file_count": $total,
  "regular_file_count": $PACK_REGULAR_FILE_COUNT,
  "symlink_count": $PACK_SYMLINK_COUNT,
  "directory_count": $PACK_DIRECTORY_COUNT,
  "member_count": $PACK_MEMBER_COUNT,
  "uncompressed_bytes": $total_bytes,
  "uncompressed_human": "$(human_size "$total_bytes")",
  "estimated_compressed_bytes": $est_compressed,
  "estimated_compressed_human": "$(human_size "$est_compressed")",
  "estimated_tokens": $total_tokens,
  "estimated_tokens_human": "~$((total_tokens / 1000))K",
  "format": "$FORMAT",
  "profile": "${PROFILE:-balanced}",
  "git": {
    "dirty": $GIT_DIRTY,
    "dirty_changed_count": $GIT_DIRTY_CHANGED,
    "dirty_untracked_count": $GIT_DIRTY_UNTRACKED
  },
  "options": {
    "tests": $INCLUDE_TESTS,
    "docs": $INCLUDE_DOCS,
    "aiad": $INCLUDE_AIAD,
    "claude_context": $INCLUDE_CLAUDE_CONTEXT,
    "session": $INCLUDE_SESSION,
    "infra": $INCLUDE_INFRA,
    "lockfiles": $INCLUDE_LOCKFILES,
    "vendor": $INCLUDE_VENDOR,
    "generated": $INCLUDE_GENERATED,
    "static": $INCLUDE_STATIC,
    "large_data": $INCLUDE_LARGE_DATA,
    "reports": $INCLUDE_REPORTS,
    "git": $INCLUDE_GIT,
    "max_file_mb": $MAX_FILE_MB,
    "excluded_threshold_bytes": $EXCLUDED_THRESHOLD_BYTES,
    "allow_dirty": $ALLOW_DIRTY
  },
  "breakdown_by_extension": {$ext_json},
  "breakdown_by_app": {$app_json},
  "top_largest_included": [$top_json],
  "top_excluded_large": $excluded_json,
  "exclusion_reason_counts": $reason_counts_json
}
EOF
  else
    header "Dry Run — Files to Pack ($total files would be included)"

    printf '%bMember counts:%b\n' "$C_BOLD" "$C_RESET"
    printf "  regular_file_count: %d\n  symlink_count:      %d\n  directory_count:    %d\n  member_count:       %d\n\n" \
      "$PACK_REGULAR_FILE_COUNT" "$PACK_SYMLINK_COUNT" "$PACK_DIRECTORY_COUNT" "$PACK_MEMBER_COUNT"

    printf '%bBy extension:%b\n' "$C_BOLD" "$C_RESET"
    awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" \
      | sort | uniq -c | sort -rn \
      | awk 'NR<=10 {printf "  %6d  %s\n", $1, $2}'
    echo ""

    local app_count
    app_count=$(awk '/^apps\// {n++} END{print n+0}' "$file_list")
    if ((app_count > 0)); then
      printf '%bBy app:%b (top 10)\n' "$C_BOLD" "$C_RESET"
      grep '^apps/' "$file_list" | cut -d/ -f2 | sort | uniq -c | sort -rn \
        | awk 'NR<=10 {printf "  %6d  %s\n", $1, $2}'
      echo ""
    fi

    printf '%bSize estimate:%b\n' "$C_BOLD" "$C_RESET"
    printf "  Uncompressed: %s\n  Compressed:   ~%s (est. 30%%)\n  Tokens:       ~%dK\n\n" \
      "$(human_size "$total_bytes")" "$(human_size "$est_compressed")" "$((total_tokens / 1000))"

    printf '%bTop 10 largest INCLUDED files:%b\n' "$C_BOLD" "$C_RESET"
    awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
      "$size_cache" "$file_list" | sort -rn | awk 'NR<=10' \
      | while read -r fsize fpath; do
          printf "  %8s  %s\n" "$(human_size "$fsize")" "$fpath"
        done

    if [[ -s "${file_list}.excluded-large.tsv" ]]; then
      echo ""
      printf '%bTop 10 EXCLUDED large files (>%dKB) with reason:%b\n' "$C_BOLD" "$((EXCLUDED_THRESHOLD_BYTES/1024))" "$C_RESET"
      awk -F'\t' 'NR<=10 {printf "  %s [%s] %s\n", $2, $3, $1}' "${file_list}.excluded-large.tsv" \
        | while read -r line; do
            printf "  %s\n" "$line"
          done
    fi

    if [[ -s "${file_list}.exclusion-counts.tsv" ]]; then
      echo ""
      printf '%bExclusion reason counts:%b\n' "$C_BOLD" "$C_RESET"
      awk -F'\t' '{printf "  %-12s %d\n", $1, $2}' "${file_list}.exclusion-counts.tsv"
    fi

    echo ""
    printf '%bFirst 50 included files:%b\n' "$C_BOLD" "$C_RESET"
    awk 'NR<=50' "$file_list" | sed 's/^/  /'
    if ((total > 50)); then
      printf '  %s... and %d more%s\n' "$C_DIM" "$((total - 50))" "$C_RESET"
    fi

    local warnings=()
    if grep -qE '\.min\.(js|css)$' "$file_list" 2>/dev/null && ! $INCLUDE_VENDOR; then
      warnings+=("minified vendor assets included unexpectedly")
    fi
    if grep -qE '/(_build|deps|node_modules)/' "$file_list" 2>/dev/null; then
      warnings+=("build/dep directories leaked into selection")
    fi
    if $GIT_DIRTY && ! $ALLOW_DIRTY; then
      warnings+=("working tree dirty — real archive creation will FAIL without --allow-dirty")
    fi
    if ((${#warnings[@]} > 0)); then
      echo ""
      log_warn "Selection sanity warnings:"
      for w in "${warnings[@]}"; do log_warn "  - $w"; done
    fi

    echo ""
    log_ok "Dry run complete ($total files, ~$(human_size "$total_bytes") uncompressed)"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# SNAPSHOT WRITER (DX/CI deliverables)
# ─────────────────────────────────────────────────────────────────────────────

write_snapshot_files() {
  local snap_dir="$1" archive_path="$2" manifest_path="$3"
  local archive_name archive_size archive_sha
  archive_name="$(basename "$archive_path")"
  archive_size=$(file_size "$archive_path")
  archive_sha=$(sha256 "$archive_path")

  local git_branch git_sha
  git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
  git_sha=$(git rev-parse --short=10 HEAD 2>/dev/null || echo "unknown")

  if [[ -n "$INTENT_TEXT" ]]; then
    cat > "$snap_dir/INTENT.md" <<EOF
# INTENT

$INTENT_TEXT
EOF
  else
    cat > "$snap_dir/INTENT.md" <<'EOF'
# INTENT

Purpose:
- Provide an LLM-friendly snapshot of the Prismatic Platform repository
  for analysis, review, due-diligence, or cross-session continuity.

Current pain (typical):
- Context drift between sessions
- AI inferring state from logs instead of source
- Repeated re-explanation of the same architecture

Desired outcome:
- Stable shared context
- Faster convergence to actionable answers
- Lower frustration

Override this file via `--intent "..."` or by editing it before upload.
EOF
  fi

  local focus_render
  if [[ -n "$FOCUS_LIST" ]]; then
    focus_render=$(printf '%s' "$FOCUS_LIST" | tr ',' '\n' | sed 's/^/- /')
  else
    focus_render=$(cat <<'EOF'
- apps/
- config/
- scripts/
- docs/
- .claude/
- .aiad/
EOF
)
  fi
  cat > "$snap_dir/FOCUS.md" <<EOF
# FOCUS

Primary focus paths:
$focus_render

Secondary:
- test/
- sites/

Ignore unless evidence requires otherwise:
- _build/
- deps/
- node_modules/
- tmp/
- .pack/
EOF

  cat > "$snap_dir/AI_README.md" <<'EOF'
# AI README

This snapshot contains a deterministic source archive plus context guides.

Rules:
- Treat the archive in this snapshot as the source of truth.
- Prefer reading actual source files over inferring behaviour from logs.
- Avoid speculation: if something is not in the snapshot, say so explicitly.
- AI-generated code should be treated as medium-trust until verified.
- Stay within the FOCUS areas unless evidence requires otherwise.
EOF

  cat > "$snap_dir/SNAPSHOT_REPORT.md" <<EOF
# SNAPSHOT_REPORT

## Snapshot
- Timestamp (UTC): $(date -u +"%Y-%m-%dT%H:%M:%SZ")
- Repo: $(basename "$PROJECT_ROOT")
- Branch: $git_branch
- Commit: $git_sha
- Profile: ${PROFILE:-balanced}
- CI mode: $CI_MODE
- Dirty: $GIT_DIRTY (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED)

## Archive
- File: $archive_name
- Size: $(human_size "$archive_size") ($archive_size bytes)
- SHA256: $archive_sha
- Manifest: $(basename "$manifest_path" 2>/dev/null || echo "(none)")

## Logs
- packer log: pack-sources.log

## Next action
Open UPLOAD_INSTRUCTIONS.md for upload steps.
EOF

  {
    echo "# UPLOAD_INSTRUCTIONS"
    echo
    echo "Upload these files to: ChatGPT → Project → Project files (or Claude Project knowledge)."
    echo
    echo "- $archive_name"
    [[ -n "$manifest_path" ]] && echo "- $(basename "$manifest_path")"
    echo "- INTENT.md"
    echo "- FOCUS.md"
    echo "- AI_README.md"
    echo "- SNAPSHOT_REPORT.md"
    [[ -f "$snap_dir/CHANGELOG_SINCE.md" ]] && echo "- CHANGELOG_SINCE.md"
    [[ -f "$snap_dir/MANIFEST_DIFF.md"  ]] && echo "- MANIFEST_DIFF.md"
    echo
    echo "First message to the AI:"
    echo
    echo "> Project files contain a full deterministic snapshot + INTENT and FOCUS."
    echo "> Work strictly from those sources and prefer code over logs."
  } > "$snap_dir/UPLOAD_INSTRUCTIONS.md"

  if [[ -n "$SINCE_REF" ]] && git rev-parse "$SINCE_REF" >/dev/null 2>&1; then
    {
      echo "# CHANGELOG_SINCE"
      echo
      echo "From: $SINCE_REF"
      echo "To:   HEAD ($git_sha)"
      echo
      echo "## Diffstat"
      echo
      git diff --stat "$SINCE_REF"...HEAD
      echo
      echo "## Files changed"
      echo
      git diff --name-only "$SINCE_REF"...HEAD
    } > "$snap_dir/CHANGELOG_SINCE.md"
  fi

  if [[ -n "$PREV_MANIFEST" ]] && [[ -f "$PREV_MANIFEST" ]] && [[ -f "$manifest_path" ]]; then
    {
      echo "# MANIFEST_DIFF"
      echo
      echo "Prev: $PREV_MANIFEST"
      echo "Curr: $manifest_path"
      echo
      echo "## Unified diff"
      echo
      diff -u "$PREV_MANIFEST" "$manifest_path" || true
    } > "$snap_dir/MANIFEST_DIFF.md"
  fi

  local total_secs="${SNAP_TOTAL_SECS:-0}"
  cat > "$snap_dir/summary.json" <<EOF
{
  "snapshot_dir": "$snap_dir",
  "repo": "$(basename "$PROJECT_ROOT")",
  "branch": "$git_branch",
  "commit": "$git_sha",
  "profile": "${PROFILE:-balanced}",
  "ci_mode": $CI_MODE,
  "dirty": $GIT_DIRTY,
  "archive": {
    "path": "$archive_path",
    "file": "$archive_name",
    "bytes": $archive_size,
    "size_human": "$(human_size "$archive_size")",
    "sha256": "$archive_sha"
  },
  "manifest": {
    "path": "${manifest_path:-}"
  },
  "timing": {
    "total_seconds": $total_secs
  }
}
EOF

  log_ok "Snapshot files in $snap_dir"

  if [[ -n "${GITHUB_STEP_SUMMARY:-}" ]]; then
    {
      echo "## pack-sources snapshot"
      echo
      echo "- Repo: \`$(basename "$PROJECT_ROOT")\`"
      echo "- Branch: \`$git_branch\`"
      echo "- Commit: \`$git_sha\`"
      echo "- Profile: \`${PROFILE:-balanced}\`"
      echo "- Archive: \`$archive_name\` ($(human_size "$archive_size"))"
      echo "- SHA256: \`$archive_sha\`"
      echo "- Snapshot dir: \`$snap_dir\`"
      echo
      echo "Open \`UPLOAD_INSTRUCTIONS.md\` in the snapshot folder."
    } >> "$GITHUB_STEP_SUMMARY"
  fi
}

create_artifact_bundle() {
  local snap_dir="$1" outdir="$2" label="$3"
  local bundle="${outdir}/snapshot-${label}.tar.gz"
  log "Creating CI artifact bundle..."
  ( cd "$outdir" && tar -czf "snapshot-${label}.tar.gz" "snapshot-${label}" ) \
    || { log_warn "Failed to create artifact bundle"; return 1; }
  log_ok "Bundle: $bundle ($(human_size "$(file_size "$bundle")"))"
  echo "$bundle"
}

# ─────────────────────────────────────────────────────────────────────────────
# HELP
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
pack-sources.sh — canonical Prismatic Platform source packer (v6)

USAGE:
  ./scripts/pack-sources.sh [OPTIONS]

PROFILES:
  --profile default    Balanced LLM source snapshot (alias for balanced).
  --profile core       Smallest reviewable snapshot: source + tests + configs.
  --profile claude     Source + tests + .claude + .aiad + docs.
  --profile chatgpt    ChatGPT-friendly zip, lean.
  --profile bugfix     Source + tests + recent git history.
  --profile infra      Scripts, CI, Docker, configs only.
  --profile product    Product-facing source + docs.
  --profile dd         Due diligence: source + docs + selected static.
  --profile promo      Static-site focus: sites/promo + priv/content + templates.
  --profile analyst    Broad analysis (everything except binaries/build).
  --profile full       Source-full minus build/deps/node_modules/binaries.
  --profile forensic   Almost everything (reports, vendor, static, generated).

CORE OPTIONS:
  --dry-run                Show what would be packed (no archive).
  --dry-run --json         Machine-readable JSON summary.
  --json                   JSON output.
  --estimate               Size/token estimate only.
  --output-dir DIR         Output directory (alias: --outdir).
  --format FMT             tar.gz (default), tar.zst, zip.
  --compress N             Compression level 1-9 (default: 6).
  --parallel N             Parallel compression jobs.
  --manifest               Write JSON manifest (default: on).
  --no-manifest            Skip manifest.
  --verify ARCHIVE         Audit an existing archive.
  --diff-manifest PATH     Compare current selection to a prior manifest.
  -v, --verbose            Verbose output.
  -q, --quiet              Minimal output.
  -h, --help               Show this help.
  --version                Show version.

INCREMENTAL:
  --since REF              Only files changed since REF (commit/branch/tag).
  --changed                Files changed vs HEAD~1.
  --recent-days N          Files changed in last N days.
  --app NAME               Single umbrella app.

GIT BUNDLE:
  --git                    Include separate git bundle.
  --no-git                 No git bundle (default).
  --depth N                Git bundle depth (default: 100).

CONTENT TOGGLES:
  --no-tests --no-docs --no-aiad --no-claude-context --no-session --no-infra
  --tests --docs --aiad --claude-context --session --infra

LOW-SIGNAL TOGGLES (default OFF):
  --include-lockfiles      Include package-lock.json/yarn.lock/etc.
  --include-vendor         Include minified vendor JS/CSS, /vendor/.
  --include-generated      Include generated reports/dist/build.
  --include-static         Include priv/static rendered assets.
  --include-large-data     Include /data/*.{json,csv,sql,xml}.
  --include-reports        Include docs/reports/.

SIZE GUARDS:
  --max-file-mb N          Drop files larger than N MB (default: 10).
  --max-archive-mb N       Warn if archive exceeds N MB (default: 512).
  --warn-large-files N     Show top N largest files (default: 1).

CUSTOM PATTERNS (extended regex, applied after default filters):
  --include PATTERN        Re-add files matching PATTERN.
  --exclude PATTERN        Drop files matching PATTERN.

DIRTY TREE:
  By default, real archive creation FAILS on a dirty working tree.
  Use --allow-dirty to override (manifest will record dirty=true with the
  porcelain status snapshot). --dry-run, --estimate, --verify do not check.

SNAPSHOT / CI / DX:
  --snapshot               Write full snapshot folder under .pack/.
  --ci                     CI mode: snapshot + artifact bundle, non-interactive.
  --name TAG               Append TAG to snapshot id.
  --intent TEXT            Custom INTENT.md body.
  --focus LIST             Comma-separated focus paths for FOCUS.md.
  --prev-manifest PATH     Diff against prior manifest, write MANIFEST_DIFF.md.
  --artifact-bundle        Create snapshot-*.tar.gz (default in --ci).
  --no-artifact-bundle     Skip artifact bundle.
  --keep-root-outputs      Don't move archive/manifest into snapshot dir.
  --allow-dirty            Allow dirty working tree.

LEGACY ALIASES (preserved for compatibility):
  --fast / --brutal        Quick lean pack (≈ profile core).
  --full                   Equivalent to --profile full.
  --upload                 DEPRECATED, no-op.
  --garden / --mycelial    DEPRECATED, no-op.
  --osint                  DEPRECATED, no-op.
  --split / --split-size   DEPRECATED, no-op.
  --with-tests/--with-docs/--with-scripts/--with-infra/--with-lean
                           Map to equivalent --include flags.
  --all                    Map to --profile analyst.
  --list                   Show archive contents after creation.

EXAMPLES:
  ./scripts/pack-sources.sh                              # default
  ./scripts/pack-sources.sh --profile core               # smallest
  ./scripts/pack-sources.sh --dry-run --json | jq .      # preview
  ./scripts/pack-sources.sh --snapshot --name handoff    # snapshot
  ./scripts/pack-sources.sh --ci --since origin/main     # CI bundle
  ./scripts/pack-sources.sh --app prismatic_web          # single app
  ./scripts/pack-sources.sh --verify .pack/snapshot-*/*.tar.gz
EOF
  exit 0
}

# ─────────────────────────────────────────────────────────────────────────────
# ARGUMENT PARSING
# ─────────────────────────────────────────────────────────────────────────────

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --profile)
        [[ -z "${2:-}" ]] && die "--profile requires argument"
        PROFILE="$2"; shift 2 ;;

      --output-dir|--outdir)
        [[ -z "${2:-}" ]] && die "--output-dir requires path"
        OUTPUT_DIR="$2"; OUTPUT_DIR_EXPLICIT=true; shift 2 ;;
      --format)
        [[ -z "${2:-}" ]] && die "--format requires argument"
        case "$2" in tar.gz|tar.zst|zip) FORMAT="$2" ;; *) die "Unknown format: $2" ;; esac
        mark_explicit FORMAT; shift 2 ;;
      --compress)
        [[ -z "${2:-}" || ! "$2" =~ ^[1-9]$ ]] && die "--compress requires a value 1-9"
        COMPRESSION_LEVEL="$2"; mark_explicit COMPRESSION_LEVEL; shift 2 ;;
      --parallel)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--parallel requires a positive integer"
        PARALLEL_JOBS="$2"; shift 2 ;;

      --dry-run)    DRY_RUN=true; shift ;;
      --json)       JSON_OUTPUT=true; shift ;;
      --estimate)   ESTIMATE_ONLY=true; shift ;;
      --manifest)   GENERATE_MANIFEST=true;  shift ;;
      --no-manifest) GENERATE_MANIFEST=false; shift ;;
      --verbose|-v) VERBOSE=true; shift ;;
      --quiet|-q)   QUIET=true;  shift ;;
      --list)       LIST_ARCHIVE=true; shift ;;
      --version)    echo "pack-sources $VERSION"; exit 0 ;;
      -h|--help)    show_help ;;

      --verify)
        [[ -z "${2:-}" ]] && die "--verify requires archive path"
        VERIFY_ARCHIVE="$2"; shift 2 ;;
      --diff-manifest)
        [[ -z "${2:-}" ]] && die "--diff-manifest requires path"
        DIFF_MANIFEST="$2"; shift 2 ;;

      --since)
        [[ -z "${2:-}" ]] && die "--since requires a git ref"
        SINCE_REF="$2"; shift 2 ;;
      --changed)        CHANGED_MODE=true; shift ;;
      --recent-days)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--recent-days requires a number"
        RECENT_DAYS="$2"; shift 2 ;;
      --app)
        [[ -z "${2:-}" ]] && die "--app requires app name"
        TARGET_APP="$2"; shift 2 ;;

      --git)        INCLUDE_GIT=true; mark_explicit INCLUDE_GIT; shift ;;
      --no-git)     INCLUDE_GIT=false; mark_explicit INCLUDE_GIT; shift ;;
      --depth)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--depth requires a positive integer"
        GIT_DEPTH="$2"; mark_explicit GIT_DEPTH; shift 2 ;;

      --tests)               INCLUDE_TESTS=true;  mark_explicit INCLUDE_TESTS;  shift ;;
      --no-tests)            INCLUDE_TESTS=false; mark_explicit INCLUDE_TESTS;  shift ;;
      --docs)                INCLUDE_DOCS=true;   mark_explicit INCLUDE_DOCS;   shift ;;
      --no-docs)             INCLUDE_DOCS=false;  mark_explicit INCLUDE_DOCS;   shift ;;
      --aiad)                INCLUDE_AIAD=true;   mark_explicit INCLUDE_AIAD;   shift ;;
      --no-aiad)             INCLUDE_AIAD=false;  mark_explicit INCLUDE_AIAD;   shift ;;
      --claude-context)      INCLUDE_CLAUDE_CONTEXT=true;  mark_explicit INCLUDE_CLAUDE_CONTEXT; shift ;;
      --no-claude-context)   INCLUDE_CLAUDE_CONTEXT=false; mark_explicit INCLUDE_CLAUDE_CONTEXT; shift ;;
      --session)             INCLUDE_SESSION=true;  mark_explicit INCLUDE_SESSION; shift ;;
      --no-session)          INCLUDE_SESSION=false; mark_explicit INCLUDE_SESSION; shift ;;
      --infra)               INCLUDE_INFRA=true;  mark_explicit INCLUDE_INFRA; shift ;;
      --no-infra)            INCLUDE_INFRA=false; mark_explicit INCLUDE_INFRA; shift ;;

      --include-lockfiles)   INCLUDE_LOCKFILES=true;  mark_explicit INCLUDE_LOCKFILES; shift ;;
      --include-vendor)      INCLUDE_VENDOR=true;     mark_explicit INCLUDE_VENDOR;    shift ;;
      --include-generated)   INCLUDE_GENERATED=true;  mark_explicit INCLUDE_GENERATED; shift ;;
      --include-static)      INCLUDE_STATIC=true;     mark_explicit INCLUDE_STATIC;    shift ;;
      --include-large-data)  INCLUDE_LARGE_DATA=true; mark_explicit INCLUDE_LARGE_DATA; shift ;;
      --include-reports)     INCLUDE_REPORTS=true;    mark_explicit INCLUDE_REPORTS;   shift ;;

      --max-file-mb)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--max-file-mb requires a number"
        MAX_FILE_MB="$2"; shift 2 ;;
      --max-archive-mb)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--max-archive-mb requires a number"
        MAX_ARCHIVE_MB="$2"; shift 2 ;;
      --warn-large-files)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--warn-large-files requires a number"
        WARN_LARGE_FILES="$2"; shift 2 ;;

      --include)
        [[ -z "${2:-}" ]] && die "--include requires a regex pattern"
        EXTRA_INCLUDE_PATTERNS+=("$2"); shift 2 ;;
      --exclude)
        [[ -z "${2:-}" ]] && die "--exclude requires a regex pattern"
        EXTRA_EXCLUDE_PATTERNS+=("$2"); shift 2 ;;

      --snapshot)             SNAPSHOT_MODE=true; shift ;;
      --ci)                   CI_MODE=true; SNAPSHOT_MODE=true; NON_INTERACTIVE=true; shift ;;
      --name)
        [[ -z "${2:-}" ]] && die "--name requires a tag"
        NAME_TAG="$2"; shift 2 ;;
      --intent)
        [[ -z "${2:-}" ]] && die "--intent requires text"
        INTENT_TEXT="$2"; shift 2 ;;
      --focus)
        [[ -z "${2:-}" ]] && die "--focus requires a value"
        FOCUS_LIST="$2"; shift 2 ;;
      --prev-manifest)
        [[ -z "${2:-}" ]] && die "--prev-manifest requires path"
        PREV_MANIFEST="$2"; shift 2 ;;
      --artifact-bundle)      ARTIFACT_BUNDLE=true;  shift ;;
      --no-artifact-bundle)   ARTIFACT_BUNDLE=false; shift ;;
      --keep-root-outputs)    KEEP_ROOT_OUTPUTS=true; shift ;;
      --allow-dirty)          ALLOW_DIRTY=true; shift ;;
      --non-interactive)      NON_INTERACTIVE=true; shift ;;
      --debug)                VERBOSE=true; shift ;;

      # Legacy presets
      --fast|--brutal)
        [[ -z "$PROFILE" ]] && PROFILE="core"; shift ;;
      --full)
        [[ -z "$PROFILE" ]] && PROFILE="full"; shift ;;
      --llm)
        shift ;;

      --with-tests)    INCLUDE_TESTS=true;          mark_explicit INCLUDE_TESTS;   shift ;;
      --with-docs)     INCLUDE_DOCS=true;           mark_explicit INCLUDE_DOCS;    shift ;;
      --with-scripts)  INCLUDE_INFRA=true;          mark_explicit INCLUDE_INFRA;   shift ;;
      --with-infra)    INCLUDE_INFRA=true;          mark_explicit INCLUDE_INFRA;   shift ;;
      --with-lean)
        EXTRA_INCLUDE_PATTERNS+=('\.lean$'); shift ;;
      --all)
        [[ -z "$PROFILE" ]] && PROFILE="analyst"; shift ;;

      --upload)
        log_warn "--upload is deprecated. Use scripts/chatgpt-project-sync.sh."
        shift ;;
      --garden|--mycelial|--osint)
        log_warn "$1 is deprecated and ignored (legacy mycelial-evolved flag)."
        shift ;;
      --split)
        log_warn "--split is deprecated and ignored. Use --max-archive-mb instead."
        shift ;;
      --split-size)
        log_warn "--split-size is deprecated and ignored."
        shift 2 ;;
      --quality)
        log_warn "--quality is deprecated; quality data lives in .claude/quality-dna/."
        shift ;;

      *)
        die "Unknown option: $1. Use --help for usage." ;;
    esac
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# MAIN
# ─────────────────────────────────────────────────────────────────────────────

main() {
  parse_args "$@"
  detect_compressors

  if [[ -n "$VERIFY_ARCHIVE" ]]; then
    verify_archive "$VERIFY_ARCHIVE"
    exit $?
  fi

  $JSON_OUTPUT && QUIET=true

  # Capture git dirty state once.
  GIT_STATUS_PORCELAIN=$(git status --porcelain 2>/dev/null || true)
  if [[ -n "$GIT_STATUS_PORCELAIN" ]]; then
    GIT_DIRTY=true
    GIT_DIRTY_CHANGED=$(printf '%s\n' "$GIT_STATUS_PORCELAIN" | grep -cE '^[ MADRCU]' || true)
    GIT_DIRTY_UNTRACKED=$(printf '%s\n' "$GIT_STATUS_PORCELAIN" | grep -cE '^\?\?' || true)
  fi

  # Apply profile (defaults), explicit flags already overrode in parse loop.
  if [[ -n "$PROFILE" ]]; then
    local _t="$INCLUDE_TESTS" _d="$INCLUDE_DOCS" _a="$INCLUDE_AIAD" _c="$INCLUDE_CLAUDE_CONTEXT"
    local _s="$INCLUDE_SESSION" _i="$INCLUDE_INFRA" _l="$INCLUDE_LOCKFILES" _v="$INCLUDE_VENDOR"
    local _g="$INCLUDE_GENERATED" _st="$INCLUDE_STATIC" _ld="$INCLUDE_LARGE_DATA" _r="$INCLUDE_REPORTS"
    local _git="$INCLUDE_GIT" _gd="$GIT_DEPTH" _f="$FORMAT" _cl="$COMPRESSION_LEVEL"

    apply_profile "$PROFILE"

    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_TESTS]:-}"           ]] && INCLUDE_TESTS="$_t"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_DOCS]:-}"            ]] && INCLUDE_DOCS="$_d"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_AIAD]:-}"            ]] && INCLUDE_AIAD="$_a"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_CLAUDE_CONTEXT]:-}"  ]] && INCLUDE_CLAUDE_CONTEXT="$_c"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_SESSION]:-}"         ]] && INCLUDE_SESSION="$_s"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_INFRA]:-}"           ]] && INCLUDE_INFRA="$_i"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_LOCKFILES]:-}"       ]] && INCLUDE_LOCKFILES="$_l"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_VENDOR]:-}"          ]] && INCLUDE_VENDOR="$_v"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_GENERATED]:-}"       ]] && INCLUDE_GENERATED="$_g"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_STATIC]:-}"          ]] && INCLUDE_STATIC="$_st"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_LARGE_DATA]:-}"      ]] && INCLUDE_LARGE_DATA="$_ld"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_REPORTS]:-}"         ]] && INCLUDE_REPORTS="$_r"
    [[ -n "${EXPLICIT_TOGGLES[INCLUDE_GIT]:-}"             ]] && INCLUDE_GIT="$_git"
    [[ -n "${EXPLICIT_TOGGLES[GIT_DEPTH]:-}"               ]] && GIT_DEPTH="$_gd"
    [[ -n "${EXPLICIT_TOGGLES[FORMAT]:-}"                  ]] && FORMAT="$_f"
    [[ -n "${EXPLICIT_TOGGLES[COMPRESSION_LEVEL]:-}"       ]] && COMPRESSION_LEVEL="$_cl"
  fi

  if [[ -n "$TARGET_APP" ]] && [[ ! -d "apps/$TARGET_APP" ]]; then
    die "App not found: apps/$TARGET_APP"
  fi
  if [[ -n "$SINCE_REF" ]]; then
    git rev-parse "$SINCE_REF" >/dev/null 2>&1 || die "Invalid git ref: $SINCE_REF"
  fi

  # Snapshot mode → output goes under .pack/snapshot-*/ unless overridden.
  local snap_dir=""
  local snap_label=""
  if $SNAPSHOT_MODE; then
    snap_label="$TIMESTAMP"
    [[ -n "$NAME_TAG" ]] && snap_label="${snap_label}-${NAME_TAG}"
    if ! $OUTPUT_DIR_EXPLICIT; then
      OUTPUT_DIR=".pack"
    fi
    mkdir -p "$OUTPUT_DIR" || die "Cannot create $OUTPUT_DIR"
    snap_dir="${OUTPUT_DIR}/snapshot-${snap_label}"
    mkdir -p "$snap_dir" || die "Cannot create snapshot dir: $snap_dir"
  fi

  # Default fail-on-dirty for REAL archive creation (not dry-run/estimate/verify).
  if ! $DRY_RUN && ! $ESTIMATE_ONLY && [[ -z "$VERIFY_ARCHIVE" ]] \
     && $GIT_DIRTY && ! $ALLOW_DIRTY; then
    die "Working tree is dirty (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED). Commit/stash, or pass --allow-dirty."
  fi

  if $GIT_DIRTY && $ALLOW_DIRTY && ! $DRY_RUN && ! $JSON_OUTPUT; then
    log_warn "Working tree is dirty (--allow-dirty active). Manifest will record dirty=true."
  fi

  if [[ "$OUTPUT_DIR" != "." ]]; then
    mkdir -p "$OUTPUT_DIR" || die "Cannot create output dir: $OUTPUT_DIR"
  fi

  local mode_suffix=""
  [[ -n "$PROFILE"     ]] && mode_suffix="-${PROFILE}"
  [[ -n "$SINCE_REF"   ]] && mode_suffix="${mode_suffix}-incremental"
  $CHANGED_MODE         && mode_suffix="${mode_suffix}-changed"
  ((RECENT_DAYS > 0))   && mode_suffix="${mode_suffix}-recent${RECENT_DAYS}d"
  [[ -n "$TARGET_APP"  ]] && mode_suffix="${mode_suffix}-${TARGET_APP}"

  local archive_dir="$OUTPUT_DIR"
  $SNAPSHOT_MODE && archive_dir="$snap_dir"

  local output_file
  case "$FORMAT" in
    tar.gz)  output_file="${archive_dir}/prismatic-platform${mode_suffix}-${TIMESTAMP}.tar.gz" ;;
    tar.zst) output_file="${archive_dir}/prismatic-platform${mode_suffix}-${TIMESTAMP}.tar.zst" ;;
    zip)     output_file="${archive_dir}/prismatic-platform${mode_suffix}-${TIMESTAMP}.zip" ;;
    *)       die "Unknown format: $FORMAT" ;;
  esac

  if ! $JSON_OUTPUT; then
    local title="PACK-SOURCES v${VERSION}"
    [[ -n "$PROFILE" ]] && title+=" [$PROFILE]"
    $SNAPSHOT_MODE && title+=" [snapshot]"
    $CI_MODE && title+=" [ci]"
    header "$title"
  fi

  if ! $QUIET && ! $JSON_OUTPUT; then
    printf '%bConfiguration:%b\n' "$C_BOLD" "$C_RESET"
    printf '  Output:      %s\n' "$(basename "$output_file")"
    printf '  Format:      %s (level %s)\n' "$FORMAT" "$COMPRESSION_LEVEL"
    printf '  Parallel:    %s threads\n' "$PARALLEL_JOBS"
    [[ -n "$PROFILE" ]] && printf '  Profile:     %s\n' "$PROFILE"
    printf '  Git:         %s\n'    "$($INCLUDE_GIT && echo "bundle ($GIT_DEPTH commits)" || echo "no")"
    printf '  Tests:       %s\n'    "$($INCLUDE_TESTS && echo yes || echo no)"
    printf '  Docs:        %s\n'    "$($INCLUDE_DOCS && echo yes || echo no)"
    printf '  AIAD:        %s\n'    "$($INCLUDE_AIAD && echo yes || echo no)"
    printf '  Claude ctx:  %s\n'    "$($INCLUDE_CLAUDE_CONTEXT && echo yes || echo no)"
    printf '  Session:     %s\n'    "$($INCLUDE_SESSION && echo yes || echo no)"
    printf '  Infra:       %s\n'    "$($INCLUDE_INFRA && echo yes || echo no)"
    printf '  Lockfiles:   %s\n'    "$($INCLUDE_LOCKFILES && echo yes || echo no)"
    printf '  Vendor:      %s\n'    "$($INCLUDE_VENDOR && echo yes || echo no)"
    printf '  Generated:   %s\n'    "$($INCLUDE_GENERATED && echo yes || echo no)"
    printf '  Static:      %s\n'    "$($INCLUDE_STATIC && echo yes || echo no)"
    printf '  Reports:     %s\n'    "$($INCLUDE_REPORTS && echo yes || echo no)"
    printf '  Max file:    %s MB\n' "$MAX_FILE_MB"
    printf '  Dirty:       %s\n'    "$($GIT_DIRTY && echo "yes (changed=$GIT_DIRTY_CHANGED untracked=$GIT_DIRTY_UNTRACKED)" || echo no)"
    [[ -n "$SINCE_REF"   ]] && printf '  Since:       %s\n' "$SINCE_REF"
    $CHANGED_MODE         && printf '  Changed:     vs HEAD~1\n'
    ((RECENT_DAYS > 0))   && printf '  Recent:      %s days\n' "$RECENT_DAYS"
    [[ -n "$TARGET_APP"  ]] && printf '  App:         %s\n' "$TARGET_APP"
    $SNAPSHOT_MODE        && printf '  Snapshot:    %s\n' "$snap_dir"
    echo ""
  fi

  TEMP_DIR=$(mktemp -d)
  trap 'rm -rf "${TEMP_DIR:-/dev/null/nonexistent}"' EXIT INT TERM
  local temp_dir="$TEMP_DIR"
  local file_list="$temp_dir/files.txt"

  local start_time end_time duration
  start_time=$(date +%s)
  generate_file_list "$file_list"

  if [[ -n "$DIFF_MANIFEST" ]]; then
    diff_against_manifest "$file_list" "$DIFF_MANIFEST"
  fi

  if $DRY_RUN; then
    dry_run_report "$file_list" "$temp_dir"
    exit 0
  fi

  if $ESTIMATE_ONLY; then
    if ! $JSON_OUTPUT; then header "Size Estimation"; fi
    local size_cache="$temp_dir/sizes.txt"
    git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
    local total_bytes
    total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
      "$size_cache" "$file_list")
    local file_count
    file_count=$(wc -l < "$file_list" | tr -d ' ')
    if $JSON_OUTPUT; then
      printf '{"uncompressed_bytes":%d,"estimated_compressed_bytes":%d,"file_count":%d,"tokens":%d}\n' \
        "$total_bytes" "$((total_bytes*30/100))" "$file_count" "$((total_bytes/4))"
    else
      printf "  Files:        %d\n" "$file_count"
      printf "  Uncompressed: %s\n" "$(human_size "$total_bytes")"
      printf "  Estimated:    %s (30%% est.)\n" "$(human_size $((total_bytes*30/100)))"
      printf "  Tokens:       ~%dK\n" "$((total_bytes/4/1000))"
    fi
    exit 0
  fi

  header "Creating Archive"
  case "$FORMAT" in
    tar.gz)  create_tar_gz "$file_list" "$output_file" ;;
    tar.zst) create_tar_zst "$file_list" "$output_file" ;;
    zip)     create_zip "$file_list" "$output_file" ;;
  esac

  local bundle_file=""
  if $INCLUDE_GIT; then
    bundle_file=$(create_git_bundle "${output_file%.*}")
  fi

  end_time=$(date +%s)
  duration=$((end_time - start_time))
  local size
  size=$(file_size "$output_file")

  local manifest_path=""
  if $GENERATE_MANIFEST; then
    generate_manifest "$output_file" "$file_list" "$duration" "$temp_dir"
    manifest_path="${output_file}.manifest.json"
  fi

  if $GENERATE_MANIFEST; then
    log "Auto-verifying archive..."
    if verify_archive "$output_file" >/dev/null 2>&1; then
      log_ok "Auto-verification passed"
    else
      log_warn "Auto-verification had issues (run --verify for details)"
    fi
  fi

  local bundle_path=""
  if $SNAPSHOT_MODE; then
    SNAP_TOTAL_SECS="$duration"
    write_snapshot_files "$snap_dir" "$output_file" "$manifest_path"
    if $ARTIFACT_BUNDLE && $CI_MODE; then
      bundle_path=$(create_artifact_bundle "$snap_dir" "$OUTPUT_DIR" "$snap_label")
    fi
  fi

  header "Complete"
  printf '%bResult:%b\n' "$C_BOLD" "$C_RESET"
  printf '  Archive:  %s\n' "$(basename "$output_file")"
  printf '  Size:     %s\n' "$(human_size "$size")"
  printf '  Files:    %s\n' "$(wc -l < "$file_list" | tr -d ' ')"
  printf '  Time:     %ss\n' "$duration"
  printf '  SHA256:   %s...\n' "$(sha256 "$output_file" | head -c 16)"
  [[ -n "$bundle_file" ]] && printf '  GitBundle: %s\n' "$(basename "$bundle_file")"
  [[ -n "$bundle_path" ]] && printf '  CI Bundle: %s\n' "$(basename "$bundle_path")"
  $SNAPSHOT_MODE && printf '  Snapshot: %s\n' "$snap_dir"
  $GIT_DIRTY && printf '  Dirty:    yes (manifest records dirty=true)\n'

  local size_mb=$((size / 1024 / 1024))
  if ((size_mb > MAX_ARCHIVE_MB)); then
    log_warn "Archive exceeds ${MAX_ARCHIVE_MB}MB (got ${size_mb}MB)"
  fi

  if $LIST_ARCHIVE; then
    header "Archive Contents (first 100)"
    case "$FORMAT" in
      tar.gz)  tar -tzf "$output_file" 2>/dev/null | head -100 ;;
      tar.zst) zstd -d -c "$output_file" 2>/dev/null | tar -t | head -100 ;;
      zip)     unzip -Z1 "$output_file" 2>/dev/null | head -100 ;;
    esac
  fi

  if $JSON_OUTPUT && ! $SNAPSHOT_MODE; then
    printf '{"archive":"%s","size_bytes":%d,"file_count":%s,"manifest":"%s","duration_seconds":%d,"dirty":%s}\n' \
      "$output_file" "$size" "$(wc -l < "$file_list" | tr -d ' ')" "$manifest_path" "$duration" "$GIT_DIRTY"
  fi
}

main "$@"
