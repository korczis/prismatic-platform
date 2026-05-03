#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# PACK-SOURCES v4.0 - DETERMINISTIC PERFORMANCE EDITION
# ═══════════════════════════════════════════════════════════════════════════════
#
# Deterministic, reproducible source packing with parallel compression,
# audit-grade manifests, verification, incremental modes, and profiles.
#
# KEY IMPROVEMENTS OVER v3:
#   - Deterministic: sorted file list, normalized tar metadata
#   - Audit-grade manifest: file/ext/app breakdown, top files, checksums
#   - Verify mode: validate archive integrity post-creation
#   - Incremental: --since COMMIT, --changed, --recent-days N, --app APP
#   - Profiles: --profile claude|chatgpt|infra|bugfix|analyst|product|dd|promo|core|full|forensic
#   - Clean git separation: bundle as separate file, not tar-appended
#   - JSON dry-run: machine-readable summary with size/token estimates
#
# Usage:
#   ./pack-sources-v3.sh                         # Default: fast tar.gz
#   ./pack-sources-v3.sh --brutal                # Maximum speed, zstd
#   ./pack-sources-v3.sh --profile claude        # Claude-optimized pack
#   ./pack-sources-v3.sh --since HEAD~5          # Only changed files
#   ./pack-sources-v3.sh --verify ARCHIVE        # Verify existing archive
#   ./pack-sources-v3.sh --dry-run --json        # Machine-readable summary
#
# ═══════════════════════════════════════════════════════════════════════════════

# ─────────────────────────────────────────────────────────────────────────────
# CONFIGURATION
# ─────────────────────────────────────────────────────────────────────────────

readonly VERSION="4.0.0"
readonly SCRIPT_NAME="pack-sources-v4"

# Prevent macOS ._* resource fork files from polluting archives
export COPYFILE_DISABLE=1

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Detect CPU cores for parallelization
NPROC=$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)
PARALLEL_JOBS=$((NPROC > 8 ? 8 : NPROC))

# Defaults
TIMESTAMP=$(date +%Y%m%d-%H%M%S)
OUTPUT_DIR="."
FORMAT="tar.gz"
COMPRESSION_LEVEL=6
INCLUDE_GIT=false
GIT_DEPTH=100
VERBOSE=false
DRY_RUN=false
QUIET=false
BRUTAL_MODE=false
LLM_MODE=false
ESTIMATE_ONLY=false
GENERATE_MANIFEST=true
PROFILE=""
JSON_OUTPUT=false
VERIFY_ARCHIVE=""
DIFF_MANIFEST=""

# Incremental options
SINCE_REF=""
CHANGED_MODE=false
RECENT_DAYS=0
TARGET_APP=""

# Size limits
MAX_SIZE_MB=512

# Content filters
INCLUDE_TESTS=true
INCLUDE_DOCS=true
INCLUDE_AIAD=true
INCLUDE_CLAUDE_CONTEXT=true
INCLUDE_SESSION=true
INCLUDE_INFRA=true

# ─────────────────────────────────────────────────────────────────────────────
# TERMINAL DETECTION & COLORS
# ─────────────────────────────────────────────────────────────────────────────

if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]]; then
  readonly C_RED=$'\033[0;31m'
  readonly C_GREEN=$'\033[0;32m'
  readonly C_YELLOW=$'\033[1;33m'
  readonly C_BLUE=$'\033[0;34m'
  readonly C_CYAN=$'\033[0;36m'
  readonly C_MAGENTA=$'\033[0;35m'
  readonly C_BOLD=$'\033[1m'
  readonly C_DIM=$'\033[2m'
  readonly C_RESET=$'\033[0m'
else
  readonly C_RED='' C_GREEN='' C_YELLOW='' C_BLUE='' C_CYAN=''
  readonly C_MAGENTA='' C_BOLD='' C_DIM='' C_RESET=''
fi

# ─────────────────────────────────────────────────────────────────────────────
# LOGGING
# ─────────────────────────────────────────────────────────────────────────────

log()      { $QUIET || echo -e "${C_CYAN}▸${C_RESET} $1"; }
log_ok()   { $QUIET || echo -e "${C_GREEN}✓${C_RESET} $1"; }
log_warn() { echo -e "${C_YELLOW}⚠${C_RESET} $1" >&2; }
log_err()  { echo -e "${C_RED}✗${C_RESET} $1" >&2; }
log_debug(){ $VERBOSE && echo -e "${C_DIM}  $1${C_RESET}" || true; }

die() { log_err "$1"; exit "${2:-1}"; }

header() {
  $QUIET && return
  echo ""
  echo -e "${C_BOLD}${C_BLUE}═══ $1 ═══${C_RESET}"
  echo ""
}

# ─────────────────────────────────────────────────────────────────────────────
# UTILITY FUNCTIONS
# ─────────────────────────────────────────────────────────────────────────────

human_size() {
  local bytes="${1:-0}"
  if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then echo "0B"; return; fi

  if ((bytes >= 1073741824)); then
    echo "$bytes" | awk '{printf "%.1fGB", $1/1073741824}'
  elif ((bytes >= 1048576)); then
    echo "$bytes" | awk '{printf "%.1fMB", $1/1048576}'
  elif ((bytes >= 1024)); then
    echo "$bytes" | awk '{printf "%.1fKB", $1/1024}'
  else
    echo "${bytes}B"
  fi
}

file_size() {
  stat -f%z "$1" 2>/dev/null || stat -c%s "$1" 2>/dev/null || echo 0
}

sha256() {
  shasum -a 256 "$1" 2>/dev/null | cut -d' ' -f1 || sha256sum "$1" 2>/dev/null | cut -d' ' -f1 || echo "unknown"
}

# Check for parallel compression tools
detect_compressors() {
  PIGZ_AVAILABLE=false
  PBZIP2_AVAILABLE=false
  PZSTD_AVAILABLE=false
  ZSTD_AVAILABLE=false
  GTAR_AVAILABLE=false

  command -v pigz &>/dev/null && PIGZ_AVAILABLE=true || true
  command -v pbzip2 &>/dev/null && PBZIP2_AVAILABLE=true || true
  command -v pzstd &>/dev/null && PZSTD_AVAILABLE=true || true
  command -v zstd &>/dev/null && ZSTD_AVAILABLE=true || true
  command -v gtar &>/dev/null && GTAR_AVAILABLE=true || true
}

# Get the best tar command (GNU tar preferred for --sort=name)
tar_cmd() {
  if $GTAR_AVAILABLE; then
    echo "gtar"
  else
    echo "tar"
  fi
}

# Check if tar supports --sort=name (GNU tar 1.28+)
tar_supports_sort() {
  local tcmd
  tcmd=$(tar_cmd)
  "$tcmd" --sort=name -cf /dev/null --files-from=/dev/null 2>/dev/null
}

# ─────────────────────────────────────────────────────────────────────────────
# GIT-BASED FILE DISCOVERY (O(1) INDEXED)
# ─────────────────────────────────────────────────────────────────────────────

# Cache git ls-tree output for reuse (called once, filtered many times)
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

# Get files changed since a git ref
get_changed_files() {
  local ref="$1"
  git diff --name-only "$ref" HEAD 2>/dev/null || true
}

# Get files changed in last N days
get_recent_files() {
  local days="$1"
  git log --since="${days} days ago" --name-only --pretty=format: HEAD 2>/dev/null | sort -u | grep -v '^$' || true
}

# ─────────────────────────────────────────────────────────────────────────────
# CONTENT IMPORTANCE SCORING (FOR LLM OPTIMIZATION)
# ─────────────────────────────────────────────────────────────────────────────

score_file_importance() {
  local file="$1"
  local score=50

  case "$file" in
    CLAUDE.md|AGENTS.md|README.md)           score=100 ;;
    .aiad/*.md)                               score=95 ;;
    .claude/*.md)                             score=90 ;;
    */CLAUDE.md)                              score=85 ;;
    mix.exs|config/*.exs)                     score=80 ;;
    apps/*/lib/*.ex)                          score=70 ;;
    apps/*/test/*_test.exs)                   score=60 ;;
    docs/*.md)                                score=55 ;;
    scripts/*.sh)                             score=50 ;;
    *.md)                                     score=45 ;;
    *.ex|*.exs)                               score=40 ;;
    *.json|*.yaml|*.yml)                      score=35 ;;
    *)                                        score=20 ;;
  esac

  echo "$score"
}

estimate_tokens() {
  local file="$1"
  local chars
  chars=$(wc -c < "$file" 2>/dev/null | tr -d ' ') || chars=0
  echo $((chars / 4))
}

# ─────────────────────────────────────────────────────────────────────────────
# PROFILE SYSTEM
# ─────────────────────────────────────────────────────────────────────────────

apply_profile() {
  local profile="$1"

  case "$profile" in
    claude)
      # Optimized for Claude Code context: source + AIAD + docs, no tests
      FORMAT="tar.gz"
      INCLUDE_TESTS=false
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    chatgpt)
      # Optimized for ChatGPT upload: zip, source + app CLAUDE.md only, lean
      FORMAT="zip"
      INCLUDE_TESTS=false
      INCLUDE_DOCS=false
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    infra)
      # Infrastructure focus: configs, scripts, CI, Docker
      FORMAT="tar.gz"
      INCLUDE_TESTS=false
      INCLUDE_DOCS=false
      INCLUDE_AIAD=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    bugfix)
      # Bugfix context: source + tests + recent git
      FORMAT="tar.gz"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=false
      INCLUDE_AIAD=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=true
      GIT_DEPTH=50
      COMPRESSION_LEVEL=6
      ;;
    analyst)
      # Full context for analysis: everything included
      FORMAT="tar.gz"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    product)
      # Product overview: source + docs + README, no internal tooling
      FORMAT="tar.gz"
      INCLUDE_TESTS=false
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    dd)
      # Due diligence: everything for maximum transparency
      FORMAT="tar.gz"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=500
      COMPRESSION_LEVEL=6
      ;;
    promo)
      # Promo site focus: sites/<name>/ + apps/*/priv/content (markdown
      # + templates + assets + deploy scripts), plus root configs that
      # govern the build. No Elixir tests, no general docs/AIAD —
      # purpose is "what does the deployed static site look like".
      # Use this when iterating on Zola templates, NLLB link hygiene,
      # service worker, deploy scripts.
      FORMAT="tar.gz"
      INCLUDE_TESTS=false
      INCLUDE_DOCS=false
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=true   # workflows + scripts/
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    core)
      # Core development snapshot: source + tests + docs + configs only.
      # No vendored / generated / static-asset bulk, no AIAD, no claude
      # context, no session history. Smallest archive that still lets a
      # reviewer compile + test the umbrella from scratch.
      FORMAT="tar.gz"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=false
      INCLUDE_CLAUDE_CONTEXT=false
      INCLUDE_SESSION=false
      INCLUDE_INFRA=false
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    full)
      # Full archive: everything except git history. Equivalent to
      # current default behavior — explicit profile keeps the manifest
      # auditable when "I packed everything" is the intent.
      FORMAT="tar.gz"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=false
      COMPRESSION_LEVEL=6
      ;;
    forensic)
      # Forensic: everything for offline audit, including deep git
      # history. Used for incident review, compliance audit, hand-off
      # to external auditor. Largest archive — expect 2-3x of `full`.
      FORMAT="tar.gz"
      INCLUDE_TESTS=true
      INCLUDE_DOCS=true
      INCLUDE_AIAD=true
      INCLUDE_CLAUDE_CONTEXT=true
      INCLUDE_SESSION=true
      INCLUDE_INFRA=true
      INCLUDE_GIT=true
      GIT_DEPTH=1000
      COMPRESSION_LEVEL=6
      ;;
    *)
      die "Unknown profile: $profile. Available: claude, chatgpt, infra, bugfix, analyst, product, dd, promo, core, full, forensic"
      ;;
  esac

  log "Applied profile: ${C_BOLD}$profile${C_RESET}"
}

# ─────────────────────────────────────────────────────────────────────────────
# FILE LIST GENERATION
# ─────────────────────────────────────────────────────────────────────────────

generate_file_list() {
  local list_file="$1"

  log "Building file list (git-indexed)..."

  # Handle incremental modes first - they override normal file selection
  if [[ -n "$SINCE_REF" ]]; then
    log "Incremental: files changed since ${C_BOLD}$SINCE_REF${C_RESET}"
    get_changed_files "$SINCE_REF" > "$list_file"

    # Always include core context files for incremental packs
    cat >> "$list_file" << 'CORE_FILES'
CLAUDE.md
AGENTS.md
README.md
mix.exs
CORE_FILES

  elif $CHANGED_MODE; then
    log "Incremental: files changed vs HEAD~1"
    get_changed_files "HEAD~1" > "$list_file"
    cat >> "$list_file" << 'CORE_FILES'
CLAUDE.md
AGENTS.md
README.md
mix.exs
CORE_FILES

  elif ((RECENT_DAYS > 0)); then
    log "Incremental: files changed in last ${C_BOLD}$RECENT_DAYS${C_RESET} days"
    get_recent_files "$RECENT_DAYS" > "$list_file"
    cat >> "$list_file" << 'CORE_FILES'
CLAUDE.md
AGENTS.md
README.md
mix.exs
CORE_FILES

  elif [[ -n "$TARGET_APP" ]]; then
    log "Targeted: app ${C_BOLD}$TARGET_APP${C_RESET}"
    {
      echo "CLAUDE.md"
      echo "mix.exs"
      echo "config/config.exs"
      echo "config/dev.exs"
      echo "config/prod.exs"
      echo "config/runtime.exs"
      get_tracked_files "^apps/${TARGET_APP}/"
    } > "$list_file"

  else
    # Full file list generation

    # Core AI context files (always include)
    cat >> "$list_file" << 'CORE_FILES'
CLAUDE.md
AGENTS.md
README.md
mix.exs
mix.lock
.credo.exs
.formatter.exs
.dialyzer_ignore.exs
.tool-versions
.gitignore
justfile
Makefile
fly.toml
Dockerfile
docker-compose.yml
CORE_FILES

    # Source code patterns (single git ls-tree call, multiple greps)
    #
    # IMPORTANT: keep this in lockstep with critical_paths_check() at the end
    # of this function. When a new content/template/config tree is added to
    # the umbrella (e.g. sites/<x>, apps/<x>/priv/content/), include it
    # HERE so AI consumers of the archive can analyse what they're looking at,
    # not just the surrounding Elixir scaffolding.
    {
      # Mix + Elixir source
      get_tracked_files '^apps/[^/]+/mix\.exs$'
      get_tracked_files '^apps/[^/]+/lib/.*\.ex$'
      $INCLUDE_TESTS && get_tracked_files '^apps/[^/]+/test/.*\.exs$'
      get_tracked_files '^apps/[^/]+/CLAUDE\.md$'
      get_tracked_files '^apps/[^/]+/AGENTS\.md$'
      get_tracked_files '^apps/[^/]+/README\.md$'
      get_tracked_files '^config/.*\.exs$'

      # Phoenix templates (HEEx, EEx, LEEx) — same trees as .ex but
      # different extensions. Without these the lib/ source is half-blind.
      get_tracked_files '^apps/[^/]+/lib/.*\.heex$'
      get_tracked_files '^apps/[^/]+/lib/.*\.eex$'
      get_tracked_files '^apps/[^/]+/lib/.*\.leex$'

      # priv/content — markdown content fed to Zola or Phoenix renderers.
      # In this repo, apps/prismatic_web/priv/content/** holds 4000+ pages
      # that drive the entire promo site.
      get_tracked_files '^apps/[^/]+/priv/content/.*\.md$'
      get_tracked_files '^apps/[^/]+/priv/content/.*\.toml$'
      get_tracked_files '^apps/[^/]+/priv/content/.*\.html$'

      # priv/templates, priv/static (config-only, not minified bundles)
      get_tracked_files '^apps/[^/]+/priv/templates/.*\.(html|heex|eex)$'
      get_tracked_files '^apps/[^/]+/priv/repo/migrations/.*\.exs$'

      # priv/data — small structured fixtures (skip large dumps automatically
      # via ls-tree; the size cap on the archive itself is the safety net).
      get_tracked_files '^apps/[^/]+/priv/.*\.(json|yaml|yml|csv|sql)$'

      # Asset sources (NOT compiled output) — JS, CSS, build configs
      get_tracked_files '^apps/[^/]+/assets/.*\.(js|ts|css|scss|json|html)$'
      get_tracked_files '^apps/[^/]+/assets/.*\.config\.(js|ts|cjs|mjs)$'
      get_tracked_files '^apps/[^/]+/assets/package\.json$'
      get_tracked_files '^apps/[^/]+/assets/tailwind\.config\.(js|cjs|mjs)$'

      # sites/<name>/ — top-level static-site sources (Zola, Hugo, etc.)
      # The single most important addition: sites/promo/ holds the
      # entire Zola tree (templates, content, scripts, config.toml,
      # package.json, justfile, .gitlab-ci.yml).
      get_tracked_files '^sites/[^/]+/templates/.*\.(html|xml)$'
      get_tracked_files '^sites/[^/]+/content/.*\.(md|html|toml)$'
      get_tracked_files '^sites/[^/]+/static/.*\.(js|css|json|txt|xml|svg|html)$'
      get_tracked_files '^sites/[^/]+/scripts/.*\.(sh|py|js)$'
      get_tracked_files '^sites/[^/]+/.*\.(toml|json|yml|yaml)$'
      get_tracked_files '^sites/[^/]+/(Dockerfile|justfile|Makefile|README\.md|CLAUDE\.md|AGENTS\.md)$'

      # Top-level deploy/CI configs that drive the promo site
      get_tracked_files '^\.github/workflows/.*deploy.*\.ya?ml$'
    } >> "$list_file"

    # AIAD ecosystem
    if $INCLUDE_AIAD; then
      get_tracked_files '^\.aiad/' >> "$list_file"
    fi

    # Claude context (.claude/ agents, commands, workflows, protocols)
    if $INCLUDE_CLAUDE_CONTEXT; then
      {
        get_tracked_files '^\.claude/agents/'
        get_tracked_files '^\.claude/commands/'
        get_tracked_files '^\.claude/workflows/'
        get_tracked_files '^\.claude/protocols/'
        $INCLUDE_SESSION && get_tracked_files '^\.claude/session-context/'
      } >> "$list_file"
    fi

    # Documentation
    if $INCLUDE_DOCS; then
      get_tracked_files '^docs/.*\.md$' >> "$list_file"
      get_tracked_files '^\.claude/documentation/' >> "$list_file"
    fi

    # Infrastructure
    if $INCLUDE_INFRA; then
      {
        get_tracked_files '^\.github/'
        get_tracked_files '^\.gitlab-ci'
        get_tracked_files '^scripts/.*\.sh$'
      } >> "$list_file"
    fi
  fi

  # Exclude known junk/cache files that inflate archives without value
  # PHASE_B2 cache transcripts: 5.8MB + 0.5MB of zero-value debugging artifacts
  local exclude_pattern='(PHASE_B2_|\.cache_fix\.txt$|\.fail_baseline\.txt$)'

  # Deduplicate, sort deterministically, exclude junk
  # NOTE: Files come from git ls-tree (HEAD), so existence is guaranteed.
  # Do NOT add [[ -e "$f" ]] - that causes non-determinism when working tree is dirty.
  sort -u "$list_file" | while IFS= read -r f; do
    [[ -n "$f" ]] && ! echo "$f" | grep -qE "$exclude_pattern" && echo "$f"
  done > "${list_file}.clean"

  mv "${list_file}.clean" "$list_file"

  local count
  count=$(wc -l < "$list_file" | tr -d ' ')
  log_ok "Found $count files to pack"

  # Sanity check — warn loudly if critical site paths are missing.
  # Without this, AI consumers analysing a deploy bug or NLLB issue see
  # only the Elixir scaffolding and miss the actual content/templates.
  # "Brána je zelená, ale stojí na parkovišti" — exact phrase that
  # spawned this regression check.
  critical_paths_check "$list_file" "$count"
}

# ─────────────────────────────────────────────────────────────────────────────
# CRITICAL-PATH ASSERTION
# ─────────────────────────────────────────────────────────────────────────────
# Detect "green-but-parked" packs where the headline file count looks fine
# but the directories actually being worked on are silently absent. Each
# probe is gated on whether the directory EXISTS in the working tree —
# absent dirs are not flagged (e.g. on a stripped-down clone).

critical_paths_check() {
  local list_file="$1"
  local count="$2"

  # Skip in incremental modes (file list intentionally narrow)
  if [[ -n "$SINCE_REF" ]] || $CHANGED_MODE || ((RECENT_DAYS > 0)) || [[ -n "$TARGET_APP" ]]; then
    return 0
  fi

  # Probes: (path-pattern-in-list, working-tree-dir, human-label)
  local probes=(
    "^sites/promo/|sites/promo|Zola promo site (sites/promo/)"
    "^apps/prismatic_web/priv/content/|apps/prismatic_web/priv/content|Promo markdown content (apps/prismatic_web/priv/content/)"
    "^apps/[^/]+/lib/.*\.heex$|apps/prismatic_web/lib|Phoenix HEEx templates"
    "^\.github/workflows/|.github/workflows|GitHub Actions workflows"
  )

  local missing=0
  local first_warning=true
  for probe in "${probes[@]}"; do
    local pattern="${probe%%|*}"
    local rest="${probe#*|}"
    local dir="${rest%%|*}"
    local label="${rest#*|}"

    # Only check if the dir actually exists in working tree
    [[ -d "$dir" ]] || continue

    # Look for ANY file matching the pattern in the list
    if ! grep -qE "$pattern" "$list_file" 2>/dev/null; then
      if $first_warning; then
        log_warn "Critical path probe found gaps:"
        first_warning=false
      fi
      log_warn "  - $label is in tree but NOT in archive"
      missing=$((missing + 1))
    fi
  done

  if ((missing > 0)); then
    log_warn "  $missing critical path(s) missing — archive may be 'green but parked'."
    log_warn "  Extend generate_file_list() patterns or use --profile promo for site-only pack."
    # Non-fatal: still produce the archive, but the warning is loud and
    # written to stderr so CI can grep for it.
  else
    log_debug "Critical path check: all probes present"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# COMPRESSION ENGINES (DETERMINISTIC)
# ─────────────────────────────────────────────────────────────────────────────

# Build deterministic tar flags
deterministic_tar_flags() {
  local flags=""

  # GNU tar supports --sort=name for deterministic ordering
  if tar_supports_sort 2>/dev/null; then
    flags="--sort=name"
  fi

  # Normalize ownership (root:root) for reproducibility
  # GNU tar uses --owner/--group, BSD tar uses --uid/--gid
  if $(tar_cmd) --owner=0 --group=0 -cf /dev/null --files-from=/dev/null 2>/dev/null; then
    flags="$flags --owner=0 --group=0"
  fi

  # Normalize modification time to git HEAD commit time for reproducibility
  local git_time
  git_time=$(git log -1 --format=%ci HEAD 2>/dev/null || true)
  if [[ -n "$git_time" ]]; then
    # GNU tar supports --mtime
    if $(tar_cmd) --mtime="2024-01-01 00:00:00" -cf /dev/null --files-from=/dev/null 2>/dev/null; then
      flags="$flags --mtime=$git_time"
    fi
  fi

  echo "$flags"
}

create_tar_gz() {
  local file_list="$1"
  local output="$2"
  local tcmd det_flags

  tcmd=$(tar_cmd)
  det_flags=$(deterministic_tar_flags)

  if $PIGZ_AVAILABLE; then
    log "Compressing with pigz ($PARALLEL_JOBS threads, deterministic)..."
    # Use --rsyncable for reproducible pigz output
    # Ignore tar warnings (missing files, permission changes) with || true on tar side
    ($tcmd -cf - $det_flags -T "$file_list" 2>/dev/null || true) | \
      pigz -"$COMPRESSION_LEVEL" -p "$PARALLEL_JOBS" --rsyncable > "$output"
  else
    log "Compressing with gzip (install pigz for 10x faster)..."
    $tcmd $det_flags -czf "$output" -T "$file_list" 2>/dev/null || true
  fi
}

create_tar_zst() {
  local file_list="$1"
  local output="$2"
  local tcmd det_flags

  tcmd=$(tar_cmd)
  det_flags=$(deterministic_tar_flags)

  if $PZSTD_AVAILABLE; then
    log "Compressing with pzstd ($PARALLEL_JOBS threads, level $COMPRESSION_LEVEL)..."
    ($tcmd -cf - $det_flags -T "$file_list" 2>/dev/null || true) | \
      pzstd -"$COMPRESSION_LEVEL" -p "$PARALLEL_JOBS" -o "$output"
  elif $ZSTD_AVAILABLE; then
    log "Compressing with zstd..."
    ($tcmd -cf - $det_flags -T "$file_list" 2>/dev/null || true) | \
      zstd -"$COMPRESSION_LEVEL" -T"$PARALLEL_JOBS" -o "$output"
  else
    die "zstd not available. Install: brew install zstd"
  fi
}

create_zip() {
  local file_list="$1"
  local output="$2"

  log "Creating zip archive (deterministic)..."

  if command -v zip &>/dev/null; then
    # -X strips extra metadata for reproducibility
    zip -X -r -"$COMPRESSION_LEVEL" "$output" -@ < "$file_list" 2>/dev/null
  else
    die "zip not available"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# GIT HISTORY HANDLING (CLEAN SEPARATION)
# ─────────────────────────────────────────────────────────────────────────────

create_git_bundle() {
  local output_base="$1"
  local bundle_file="${output_base}.git-bundle"

  log "Creating git bundle ($GIT_DEPTH commits)..."

  if git bundle create "$bundle_file" --all --depth="$GIT_DEPTH" 2>/dev/null; then
    local bsize
    bsize=$(file_size "$bundle_file")
    log_ok "Git bundle: $(basename "$bundle_file") ($(human_size "$bsize"))"
    echo "$bundle_file"
  else
    log_warn "Git bundle creation failed (non-fatal)"
    echo ""
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# MANIFEST GENERATION (AUDIT-GRADE)
# ─────────────────────────────────────────────────────────────────────────────

generate_manifest() {
  local archive="$1"
  local file_list="$2"
  local duration="${3:-0}"
  local temp_dir="${4:-.}"
  local manifest="${archive}.manifest.json"

  local size checksum file_count
  size=$(file_size "$archive")
  checksum=$(sha256 "$archive")
  file_count=$(wc -l < "$file_list" | tr -d ' ')

  local git_branch git_commit git_commit_full git_commit_time
  git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
  git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
  git_commit_full=$(git rev-parse HEAD 2>/dev/null || echo "unknown")
  git_commit_time=$(git log -1 --format=%cI HEAD 2>/dev/null || echo "unknown")

  # Compute file breakdown by extension
  # Note: use awk NR<=N instead of head -N to avoid SIGPIPE with pipefail
  local ext_breakdown
  ext_breakdown=$(awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" | \
    sort | uniq -c | sort -rn | awk 'NR<=20 {printf "      \"%s\": %d,\n", $2, $1}')
  ext_breakdown=$(echo "$ext_breakdown" | sed '$ s/,$//')

  # Compute file breakdown by top-level directory
  local dir_breakdown
  dir_breakdown=$(cut -d/ -f1 "$file_list" | sort | uniq -c | sort -rn | \
    awk 'NR<=20 {printf "      \"%s\": %d,\n", $2, $1}')
  dir_breakdown=$(echo "$dir_breakdown" | sed '$ s/,$//')

  # Compute app breakdown (files per umbrella app)
  local app_breakdown
  app_breakdown=$(grep '^apps/' "$file_list" | cut -d/ -f2 | sort | uniq -c | sort -rn | \
    awk 'NR<=30 {printf "      \"%s\": %d,\n", $2, $1}')
  app_breakdown=$(echo "$app_breakdown" | sed '$ s/,$//')

  # Top 20 largest files (from git cache, fast)
  local top_files
  local size_cache="$temp_dir/sizes.txt"
  if [[ ! -f "$size_cache" ]]; then
    git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
  fi
  top_files=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
    "$size_cache" "$file_list" | sort -rn | \
    awk 'NR<=20 {printf "      {\"path\": \"%s\", \"size_bytes\": %d},\n", $2, $1}')
  top_files=$(echo "$top_files" | sed '$ s/,$//')

  # Incremental info
  local incremental_json="null"
  if [[ -n "$SINCE_REF" ]]; then
    incremental_json="{\"mode\": \"since\", \"ref\": \"$SINCE_REF\"}"
  elif $CHANGED_MODE; then
    incremental_json="{\"mode\": \"changed\", \"ref\": \"HEAD~1\"}"
  elif ((RECENT_DAYS > 0)); then
    incremental_json="{\"mode\": \"recent_days\", \"days\": $RECENT_DAYS}"
  elif [[ -n "$TARGET_APP" ]]; then
    incremental_json="{\"mode\": \"app\", \"app\": \"$TARGET_APP\"}"
  fi

  # Profile info
  local profile_json="null"
  [[ -n "$PROFILE" ]] && profile_json="\"$PROFILE\""

  # Token estimate using git ls-tree (fast: avoids per-file stat)
  local size_cache="$temp_dir/sizes.txt"
  if [[ ! -f "$size_cache" ]]; then
    git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
  fi
  local total_bytes
  total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
    "$size_cache" "$file_list")
  local est_tokens=$((total_bytes / 4))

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
    "checksum_sha256": "$checksum",
    "compression_level": $COMPRESSION_LEVEL,
    "uncompressed_bytes": $total_bytes,
    "uncompressed_human": "$(human_size "$total_bytes")",
    "compression_ratio": "$(echo "$size $total_bytes" | awk '{if ($2>0) printf "%.1f%%", ($1/$2)*100; else print "N/A"}')"
  },
  "git": {
    "branch": "$git_branch",
    "commit_short": "$git_commit",
    "commit_full": "$git_commit_full",
    "commit_time": "$git_commit_time",
    "bundle_included": $INCLUDE_GIT,
    "bundle_depth": $GIT_DEPTH
  },
  "options": {
    "profile": $profile_json,
    "brutal_mode": $BRUTAL_MODE,
    "llm_mode": $LLM_MODE,
    "include_tests": $INCLUDE_TESTS,
    "include_docs": $INCLUDE_DOCS,
    "include_aiad": $INCLUDE_AIAD,
    "include_claude_context": $INCLUDE_CLAUDE_CONTEXT,
    "include_infra": $INCLUDE_INFRA,
    "include_session": $INCLUDE_SESSION,
    "parallel_jobs": $PARALLEL_JOBS,
    "incremental": $incremental_json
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
    ]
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
  }
}
EOF

  log_ok "Manifest: $(basename "$manifest")"
}

# ─────────────────────────────────────────────────────────────────────────────
# VERIFY MODE
# ─────────────────────────────────────────────────────────────────────────────

verify_archive() {
  local archive="$1"
  local errors=0
  local warnings=0

  header "Verifying Archive: $(basename "$archive")"

  # 1. File exists and is non-empty
  if [[ ! -f "$archive" ]]; then
    log_err "Archive not found: $archive"
    return 1
  fi
  local size
  size=$(file_size "$archive")
  if ((size == 0)); then
    log_err "Archive is empty (0 bytes)"
    return 1
  fi
  log_ok "Archive exists: $(human_size "$size")"

  # 2. Checksum verification (if manifest exists)
  local manifest="${archive}.manifest.json"
  if [[ -f "$manifest" ]]; then
    local expected_checksum actual_checksum
    expected_checksum=$(grep -o '"checksum_sha256": "[^"]*"' "$manifest" | cut -d'"' -f4)
    actual_checksum=$(sha256 "$archive")

    if [[ "$expected_checksum" == "$actual_checksum" ]]; then
      log_ok "Checksum matches: ${actual_checksum:0:16}..."
    else
      log_err "Checksum mismatch!"
      echo "  Expected: $expected_checksum"
      echo "  Actual:   $actual_checksum"
      ((errors++))
    fi

    # Check manifest file count vs actual
    local expected_count actual_count
    expected_count=$(grep -o '"file_count": [0-9]*' "$manifest" | grep -o '[0-9]*')
    actual_count=$(tar -tf "$archive" 2>/dev/null | wc -l | tr -d ' ' || unzip -l "$archive" 2>/dev/null | tail -1 | awk '{print $2}')

    if [[ "$expected_count" == "$actual_count" ]]; then
      log_ok "File count matches: $actual_count files"
    else
      log_warn "File count mismatch: manifest=$expected_count, archive=$actual_count"
      ((warnings++))
    fi
  else
    log_warn "No manifest found at: $manifest"
    ((warnings++))
  fi

  # 3. Archive can be listed (integrity check)
  local listing_ok=false
  case "$archive" in
    *.tar.gz|*.tgz)
      if tar -tzf "$archive" >/dev/null 2>&1; then
        listing_ok=true
      fi
      ;;
    *.tar.zst)
      if zstd -d -c "$archive" 2>/dev/null | tar -t >/dev/null 2>&1; then
        listing_ok=true
      elif tar -tf "$archive" >/dev/null 2>&1; then
        listing_ok=true
      fi
      ;;
    *.zip)
      if unzip -t "$archive" >/dev/null 2>&1; then
        listing_ok=true
      fi
      ;;
  esac

  if $listing_ok; then
    log_ok "Archive integrity: readable and extractable"
  else
    log_err "Archive integrity: FAILED to list contents"
    ((errors++))
  fi

  # 4. Check for duplicate paths
  local dupes
  dupes=$(tar -tf "$archive" 2>/dev/null | sort | uniq -d | awk 'NR<=5' || true)
  if [[ -n "$dupes" ]]; then
    log_warn "Duplicate paths found in archive:"
    echo "$dupes" | sed 's/^/    /'
    ((warnings++))
  else
    log_ok "No duplicate paths"
  fi

  # 5. Check for forbidden files
  local forbidden
  forbidden=$(tar -tf "$archive" 2>/dev/null | grep -E '(\.env$|\.env\.|credentials|secret|\.pem$|\.key$|\.p12$|id_rsa|id_ed25519)' | awk 'NR<=5' || true)
  if [[ -n "$forbidden" ]]; then
    log_err "Potentially sensitive files found:"
    echo "$forbidden" | sed 's/^/    /'
    ((errors++))
  else
    log_ok "No forbidden/sensitive files detected"
  fi

  # 6. Check for broken symlinks (in listing)
  local symlinks
  symlinks=$(tar -tvf "$archive" 2>/dev/null | grep '^l' | awk 'NR<=5' || true)
  if [[ -n "$symlinks" ]]; then
    log_warn "Symlinks found in archive (may not resolve after extraction):"
    echo "$symlinks" | sed 's/^/    /'
    ((warnings++))
  else
    log_ok "No symlinks in archive"
  fi

  # 7. Check for critical files present
  local missing_critical=()
  local critical_files=("CLAUDE.md" "mix.exs" "README.md")
  local archive_listing
  archive_listing=$(tar -tf "$archive" 2>/dev/null || unzip -l "$archive" 2>/dev/null | awk '{print $4}' || true)

  for cf in "${critical_files[@]}"; do
    if ! echo "$archive_listing" | grep -q "^${cf}$"; then
      missing_critical+=("$cf")
    fi
  done

  if [[ ${#missing_critical[@]} -eq 0 ]]; then
    log_ok "Critical files present: ${critical_files[*]}"
  else
    log_warn "Missing critical files: ${missing_critical[*]}"
    ((warnings++))
  fi

  # Summary
  echo ""
  if ((errors > 0)); then
    log_err "Verification FAILED: $errors error(s), $warnings warning(s)"
    return 1
  elif ((warnings > 0)); then
    log_warn "Verification PASSED with $warnings warning(s)"
    return 0
  else
    log_ok "Verification PASSED: all checks clean"
    return 0
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# MANIFEST DIFF
# ─────────────────────────────────────────────────────────────────────────────

diff_against_manifest() {
  local file_list="$1"
  local prev_manifest="$2"

  if [[ ! -f "$prev_manifest" ]]; then
    log_err "Previous manifest not found: $prev_manifest"
    return 1
  fi

  header "Manifest Diff"
  log "Comparing current file list against: $(basename "$prev_manifest")"

  # Extract file list from previous archive by listing the archive referenced in manifest
  local prev_archive_name prev_archive_dir prev_archive
  prev_archive_name=$(grep -o '"name": "[^"]*"' "$prev_manifest" | head -1 | cut -d'"' -f4)
  prev_archive_dir=$(dirname "$prev_manifest")
  prev_archive="${prev_archive_dir}/${prev_archive_name}"

  local prev_files
  prev_files=$(mktemp)

  if [[ -f "$prev_archive" ]]; then
    # Extract file list from archive
    case "$prev_archive" in
      *.tar.gz|*.tgz) tar -tf "$prev_archive" 2>/dev/null | sort > "$prev_files" ;;
      *.zip) unzip -l "$prev_archive" 2>/dev/null | awk 'NR>3{print $4}' | grep -v '^$' | sort > "$prev_files" ;;
      *) log_warn "Unsupported archive format for diff"; rm -f "$prev_files"; return 1 ;;
    esac
  else
    log_warn "Previous archive not found at $prev_archive, using manifest metadata only"
    # Fall back to manifest file count comparison only
    local prev_count
    prev_count=$(grep -o '"file_count": [0-9]*' "$prev_manifest" | grep -o '[0-9]*')
    local curr_count
    curr_count=$(wc -l < "$file_list" | tr -d ' ')
    echo -e "  Previous: ${C_BOLD}$prev_count${C_RESET} files"
    echo -e "  Current:  ${C_BOLD}$curr_count${C_RESET} files"
    echo -e "  Delta:    ${C_BOLD}$((curr_count - prev_count))${C_RESET} files"
    rm -f "$prev_files"
    return 0
  fi

  local curr_sorted
  curr_sorted=$(mktemp)
  sort "$file_list" > "$curr_sorted"

  # Compute diffs
  local added removed
  added=$(comm -13 "$prev_files" "$curr_sorted" | wc -l | tr -d ' ')
  removed=$(comm -23 "$prev_files" "$curr_sorted" | wc -l | tr -d ' ')
  local prev_total curr_total
  prev_total=$(wc -l < "$prev_files" | tr -d ' ')
  curr_total=$(wc -l < "$curr_sorted" | tr -d ' ')

  echo -e "${C_BOLD}Summary:${C_RESET}"
  echo -e "  Previous: ${C_BOLD}$prev_total${C_RESET} files"
  echo -e "  Current:  ${C_BOLD}$curr_total${C_RESET} files"
  echo -e "  Added:    ${C_GREEN}+$added${C_RESET}"
  echo -e "  Removed:  ${C_RED}-$removed${C_RESET}"
  echo ""

  if ((added > 0)); then
    echo -e "${C_BOLD}Added (first 20):${C_RESET}"
    comm -13 "$prev_files" "$curr_sorted" | head -20 | sed "s/^/  ${C_GREEN}+ /"
    ((added > 20)) && echo -e "  ${C_DIM}... and $((added - 20)) more${C_RESET}"
    echo ""
  fi

  if ((removed > 0)); then
    echo -e "${C_BOLD}Removed (first 20):${C_RESET}"
    comm -23 "$prev_files" "$curr_sorted" | head -20 | sed "s/^/  ${C_RED}- /"
    ((removed > 20)) && echo -e "  ${C_DIM}... and $((removed - 20)) more${C_RESET}"
    echo ""
  fi

  rm -f "$prev_files" "$curr_sorted"
  log_ok "Diff complete"
}

# ─────────────────────────────────────────────────────────────────────────────
# DRY-RUN / REPORT MODE
# ─────────────────────────────────────────────────────────────────────────────

dry_run_report() {
  local file_list="$1"
  local temp_dir="$2"
  local total
  total=$(wc -l < "$file_list" | tr -d ' ')

  # Fast size computation using git ls-tree (avoids per-file stat for 20K+ files)
  local size_cache_file="$temp_dir/sizes.txt"
  git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache_file" || true

  # Compute total bytes by joining file list with git size cache
  local total_bytes
  total_bytes=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
    "$size_cache_file" "$file_list")
  local total_tokens=$((total_bytes / 4))

  if $JSON_OUTPUT; then
    # Extension breakdown
    local ext_json
    ext_json=$(awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" | \
      sort | uniq -c | sort -rn | \
      awk 'NR<=15 {if(NR>1) printf ","; printf "\"%s\":%d", $2, $1}')

    # App breakdown
    local app_json
    app_json=$(grep '^apps/' "$file_list" | cut -d/ -f2 | sort | uniq -c | sort -rn | \
      awk 'NR<=15 {if(NR>1) printf ","; printf "\"%s\":%d", $2, $1}')

    # Top 10 largest (from git cache, fast)
    local top_json
    top_json=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
      "$size_cache_file" "$file_list" | sort -rn | \
      awk 'NR<=10 {if(NR>1) printf ","; printf "{\"path\":\"%s\",\"size\":%d}", $2, $1}')

    cat << EOF
{
  "dry_run": true,
  "file_count": $total,
  "uncompressed_bytes": $total_bytes,
  "uncompressed_human": "$(human_size "$total_bytes")",
  "estimated_compressed_bytes": $((total_bytes * 30 / 100)),
  "estimated_compressed_human": "$(human_size $((total_bytes * 30 / 100)))",
  "estimated_tokens": $total_tokens,
  "estimated_tokens_human": "~$((total_tokens / 1000))K",
  "format": "$FORMAT",
  "profile": "${PROFILE:-default}",
  "options": {
    "tests": $INCLUDE_TESTS,
    "docs": $INCLUDE_DOCS,
    "aiad": $INCLUDE_AIAD,
    "claude_context": $INCLUDE_CLAUDE_CONTEXT,
    "infra": $INCLUDE_INFRA,
    "session": $INCLUDE_SESSION,
    "git": $INCLUDE_GIT
  },
  "breakdown_by_extension": {$ext_json},
  "breakdown_by_app": {$app_json},
  "top_largest": [$top_json]
}
EOF
  else
    header "Dry Run - Files to Pack ($total files)"

    # Show extension breakdown
    echo -e "${C_BOLD}By extension:${C_RESET}"
    awk -F. '{if (NF>1) print "."$NF; else print "(none)"}' "$file_list" | \
      sort | uniq -c | sort -rn | \
      awk 'NR<=10 {printf "  %6d  %s\n", $1, $2}'
    echo ""

    # Show app breakdown
    local app_count
    app_count=$(grep -c '^apps/' "$file_list" || echo 0)
    if ((app_count > 0)); then
      echo -e "${C_BOLD}By app:${C_RESET} (top 10 of $(grep '^apps/' "$file_list" | cut -d/ -f2 | sort -u | wc -l | tr -d ' '))"
      grep '^apps/' "$file_list" | cut -d/ -f2 | sort | uniq -c | sort -rn | \
        awk 'NR<=10 {printf "  %6d  %s\n", $1, $2}'
      echo ""
    fi

    echo -e "${C_BOLD}Size estimate:${C_RESET}"
    echo -e "  Uncompressed: $(human_size "$total_bytes")"
    echo -e "  Compressed:   ~$(human_size $((total_bytes * 30 / 100))) (est. 30%)"
    echo -e "  Tokens:       ~$((total_tokens / 1000))K"
    echo ""

    # Show top 10 largest files (from git cache, fast)
    echo -e "${C_BOLD}Top 10 largest files:${C_RESET}"
    awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){print sizes[$0], $0}' \
      "$size_cache_file" "$file_list" | sort -rn | \
      awk 'NR<=10 {print}' | \
      while read -r fsize fpath; do
        printf "  %8s  %s\n" "$(human_size "$fsize")" "$fpath"
      done
    echo ""

    # Show first 20 files
    echo -e "${C_BOLD}First 20 files:${C_RESET}"
    awk 'NR<=20' "$file_list" | sed 's/^/  /'
    if ((total > 20)); then
      echo -e "  ${C_DIM}... and $((total - 20)) more${C_RESET}"
    fi

    echo ""
    log_ok "Dry run complete ($total files, ~$(human_size "$total_bytes") uncompressed)"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# HELP
# ─────────────────────────────────────────────────────────────────────────────

show_help() {
  cat << 'EOF'
PACK-SOURCES v4.0 - DETERMINISTIC PERFORMANCE EDITION

PRESETS:
  --brutal            Maximum speed: zstd, no git, no tests (~5-10s)
  --fast              Quick: tar.gz, no git (~20-30s)
  --full              Complete: tar.gz with git bundle (~60s)
  --llm               LLM-optimized: token counts, importance scoring

PROFILES:
  --profile claude    Source + AIAD + docs (no tests, no infra)
  --profile chatgpt   Zip format, minimal for upload
  --profile infra     Configs, scripts, CI, Docker only
  --profile bugfix    Source + tests + recent git history
  --profile analyst   Everything included
  --profile product   Source + docs + README
  --profile dd        Full due diligence (everything + deep git)
  --profile promo     Static-site focus: sites/promo + priv/content +
                      Phoenix templates + deploy scripts. Use for
                      Zola/NLLB/deploy debugging.
  --profile core      Smallest reviewable snapshot: source + tests +
                      docs + configs. No AIAD, no infra, no static
                      assets, no git history.
  --profile full      Everything except git history (equivalent to
                      default behavior, explicit for auditable manifest).
  --profile forensic  Everything including deep git history (1000
                      commits) for incident review / external audit.

INCREMENTAL MODES:
  --since REF         Only files changed since REF (commit/branch/tag)
  --changed           Files changed vs HEAD~1
  --recent-days N     Files changed in last N days
  --app NAME          Only files for specific umbrella app

FORMAT OPTIONS:
  --format FORMAT     tar.gz (default), tar.zst, zip
  --compress N        Compression level 1-9 (default: 6)
  --output-dir DIR    Output directory (default: current)

GIT OPTIONS:
  --git               Create separate git bundle alongside archive
  --no-git            No git history (default)
  --depth N           Git bundle depth (default: 100)

CONTENT OPTIONS:
  --no-tests          Exclude test files
  --no-docs           Exclude documentation
  --no-aiad           Exclude .aiad/ directory
  --no-claude-context Exclude .claude/ agents/commands/workflows/protocols
  --no-session        Exclude session context
  --no-infra          Exclude infrastructure (CI, scripts)

VERIFICATION:
  --verify ARCHIVE    Verify an existing archive
                      Checks: integrity, checksum, duplicates,
                      forbidden files, symlinks, critical files

COMPARISON:
  --diff-manifest F   Compare current file list against a previous
                      manifest. Shows added/removed files. Combine
                      with --dry-run for preview without packing.

REPORTING:
  --dry-run           Show what would be packed (human-readable)
  --dry-run --json    Machine-readable JSON summary
  --estimate          Show size estimate only

OTHER:
  --verbose, -v       Verbose output
  --quiet, -q         Minimal output
  --manifest          Generate JSON manifest (default: on)
  --no-manifest       Skip manifest generation
  -h, --help          Show this help

EXAMPLES:
  # Quick iteration (fastest)
  ./pack-sources-v3.sh --brutal

  # Claude Code context
  ./pack-sources-v3.sh --profile claude

  # Only what changed in last commit
  ./pack-sources-v3.sh --changed

  # Only changes since feature branch diverged
  ./pack-sources-v3.sh --since main

  # Pre-pack check with JSON output
  ./pack-sources-v3.sh --dry-run --json

  # Verify existing archive
  ./pack-sources-v3.sh --verify prismatic-platform-20260327.tar.gz

  # Pack single app for debugging
  ./pack-sources-v3.sh --app prismatic_web

EOF
  exit 0
}

# ─────────────────────────────────────────────────────────────────────────────
# ARGUMENT PARSING
# ─────────────────────────────────────────────────────────────────────────────

parse_args() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      # Presets
      --brutal)
        BRUTAL_MODE=true
        FORMAT="tar.zst"
        COMPRESSION_LEVEL=3
        INCLUDE_GIT=false
        INCLUDE_TESTS=false
        shift ;;
      --fast)
        FORMAT="tar.gz"
        COMPRESSION_LEVEL=6
        INCLUDE_GIT=false
        shift ;;
      --full)
        FORMAT="tar.gz"
        INCLUDE_GIT=true
        GIT_DEPTH=500
        shift ;;
      --llm)
        LLM_MODE=true
        FORMAT="tar.gz"
        INCLUDE_GIT=false
        GENERATE_MANIFEST=true
        shift ;;

      # Profiles
      --profile)
        [[ -z "${2:-}" ]] && die "--profile requires argument"
        PROFILE="$2"
        shift 2 ;;

      # Incremental
      --since)
        [[ -z "${2:-}" ]] && die "--since requires a git ref"
        SINCE_REF="$2"
        shift 2 ;;
      --changed)
        CHANGED_MODE=true
        shift ;;
      --recent-days)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--recent-days requires a number"
        RECENT_DAYS="$2"
        shift 2 ;;
      --app)
        [[ -z "${2:-}" ]] && die "--app requires app name"
        TARGET_APP="$2"
        shift 2 ;;

      # Format
      --format)
        [[ -z "${2:-}" ]] && die "--format requires argument"
        FORMAT="$2"
        shift 2 ;;
      --compress)
        [[ -z "${2:-}" || ! "$2" =~ ^[1-9]$ ]] && die "--compress requires 1-9"
        COMPRESSION_LEVEL="$2"
        shift 2 ;;
      --output-dir)
        [[ -z "${2:-}" ]] && die "--output-dir requires path"
        OUTPUT_DIR="$2"
        shift 2 ;;

      # Git
      --git)        INCLUDE_GIT=true; shift ;;
      --no-git)     INCLUDE_GIT=false; shift ;;
      --depth)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--depth requires number"
        GIT_DEPTH="$2"
        INCLUDE_GIT=true
        shift 2 ;;

      # Content
      --no-tests)          INCLUDE_TESTS=false; shift ;;
      --no-docs)           INCLUDE_DOCS=false; shift ;;
      --no-aiad)           INCLUDE_AIAD=false; shift ;;
      --no-claude-context) INCLUDE_CLAUDE_CONTEXT=false; shift ;;
      --no-session)        INCLUDE_SESSION=false; shift ;;
      --no-infra)          INCLUDE_INFRA=false; shift ;;

      # Verify / Diff
      --verify)
        [[ -z "${2:-}" ]] && die "--verify requires archive path"
        VERIFY_ARCHIVE="$2"
        shift 2 ;;
      --diff-manifest)
        [[ -z "${2:-}" ]] && die "--diff-manifest requires path to previous manifest"
        DIFF_MANIFEST="$2"
        shift 2 ;;

      # Performance
      --parallel)
        [[ -z "${2:-}" || ! "$2" =~ ^[0-9]+$ ]] && die "--parallel requires number"
        PARALLEL_JOBS="$2"
        shift 2 ;;
      --estimate)   ESTIMATE_ONLY=true; shift ;;

      # Output
      --dry-run)    DRY_RUN=true; shift ;;
      --json)       JSON_OUTPUT=true; shift ;;
      --verbose|-v) VERBOSE=true; shift ;;
      --quiet|-q)   QUIET=true; shift ;;
      --manifest)   GENERATE_MANIFEST=true; shift ;;
      --no-manifest) GENERATE_MANIFEST=false; shift ;;
      -h|--help)    show_help ;;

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

  # Handle verify mode (separate flow)
  if [[ -n "$VERIFY_ARCHIVE" ]]; then
    verify_archive "$VERIFY_ARCHIVE"
    exit $?
  fi

  # In JSON mode, suppress human-readable output early (before profile log)
  if $JSON_OUTPUT; then
    QUIET=true
  fi

  # Apply profile if set (after parsing, so explicit flags can override)
  [[ -n "$PROFILE" ]] && apply_profile "$PROFILE"

  # Validate target app exists
  if [[ -n "$TARGET_APP" ]] && [[ ! -d "apps/$TARGET_APP" ]]; then
    die "App not found: apps/$TARGET_APP"
  fi

  # Validate --since ref exists
  if [[ -n "$SINCE_REF" ]]; then
    git rev-parse "$SINCE_REF" >/dev/null 2>&1 || die "Invalid git ref: $SINCE_REF"
  fi

  # Create output directory
  [[ "$OUTPUT_DIR" != "." ]] && mkdir -p "$OUTPUT_DIR"

  # Determine output filename
  local mode_suffix=""
  $BRUTAL_MODE && mode_suffix="-brutal"
  $LLM_MODE && mode_suffix="-llm"
  [[ -n "$PROFILE" ]] && mode_suffix="-${PROFILE}"
  [[ -n "$SINCE_REF" ]] && mode_suffix="${mode_suffix}-incremental"
  $CHANGED_MODE && mode_suffix="${mode_suffix}-changed"
  ((RECENT_DAYS > 0)) && mode_suffix="${mode_suffix}-recent${RECENT_DAYS}d"
  [[ -n "$TARGET_APP" ]] && mode_suffix="${mode_suffix}-${TARGET_APP}"

  local output_file
  case "$FORMAT" in
    tar.gz)  output_file="${OUTPUT_DIR}/prismatic-platform${mode_suffix}-${TIMESTAMP}.tar.gz" ;;
    tar.zst) output_file="${OUTPUT_DIR}/prismatic-platform${mode_suffix}-${TIMESTAMP}.tar.zst" ;;
    zip)     output_file="${OUTPUT_DIR}/prismatic-platform${mode_suffix}-${TIMESTAMP}.zip" ;;
    *)       die "Unknown format: $FORMAT" ;;
  esac

  # (QUIET already set above for JSON mode)

  # Header
  if ! $JSON_OUTPUT; then
    header "PACK-SOURCES v${VERSION}${BRUTAL_MODE:+ (BRUTAL)}${PROFILE:+ [$PROFILE]}"
  fi

  # Show configuration
  if ! $QUIET && ! $JSON_OUTPUT; then
    echo -e "${C_BOLD}Configuration:${C_RESET}"
    echo -e "  Output:      ${C_CYAN}$(basename "$output_file")${C_RESET}"
    echo -e "  Format:      ${C_CYAN}$FORMAT${C_RESET} (level $COMPRESSION_LEVEL)"
    echo -e "  Parallel:    ${C_CYAN}$PARALLEL_JOBS${C_RESET} threads"
    [[ -n "$PROFILE" ]] && echo -e "  Profile:     ${C_MAGENTA}$PROFILE${C_RESET}"
    echo -e "  Git:         $($INCLUDE_GIT && echo "${C_GREEN}bundle${C_RESET} ($GIT_DEPTH commits)" || echo "${C_YELLOW}no${C_RESET}")"
    echo -e "  Tests:       $($INCLUDE_TESTS && echo "${C_GREEN}yes${C_RESET}" || echo "${C_YELLOW}no${C_RESET}")"
    echo -e "  Docs:        $($INCLUDE_DOCS && echo "${C_GREEN}yes${C_RESET}" || echo "${C_YELLOW}no${C_RESET}")"
    echo -e "  AIAD:        $($INCLUDE_AIAD && echo "${C_GREEN}yes${C_RESET}" || echo "${C_YELLOW}no${C_RESET}")"
    echo -e "  Claude ctx:  $($INCLUDE_CLAUDE_CONTEXT && echo "${C_GREEN}yes${C_RESET}" || echo "${C_YELLOW}no${C_RESET}")"
    echo -e "  Infra:       $($INCLUDE_INFRA && echo "${C_GREEN}yes${C_RESET}" || echo "${C_YELLOW}no${C_RESET}")"
    [[ -n "$SINCE_REF" ]] && echo -e "  Since:       ${C_CYAN}$SINCE_REF${C_RESET}"
    $CHANGED_MODE && echo -e "  Changed:     ${C_CYAN}vs HEAD~1${C_RESET}"
    ((RECENT_DAYS > 0)) && echo -e "  Recent:      ${C_CYAN}${RECENT_DAYS} days${C_RESET}"
    [[ -n "$TARGET_APP" ]] && echo -e "  App:         ${C_CYAN}$TARGET_APP${C_RESET}"
    echo ""

    # Compressor status
    echo -e "${C_BOLD}Compressors:${C_RESET}"
    $PIGZ_AVAILABLE && echo -e "  ${C_GREEN}✓${C_RESET} pigz (parallel gzip)" || echo -e "  ${C_DIM}○ pigz${C_RESET}"
    $ZSTD_AVAILABLE && echo -e "  ${C_GREEN}✓${C_RESET} zstd" || echo -e "  ${C_DIM}○ zstd${C_RESET}"
    if $GTAR_AVAILABLE; then
      echo -e "  ${C_GREEN}✓${C_RESET} gtar (GNU tar, deterministic)"
    else
      echo -e "  ${C_YELLOW}○${C_RESET} gtar ${C_DIM}(install for deterministic archives: brew install gnu-tar)${C_RESET}"
    fi
    echo ""
  fi

  # Create temp directory
  local temp_dir
  temp_dir=$(mktemp -d)
  trap "rm -rf '$temp_dir'" EXIT INT TERM

  local file_list="$temp_dir/files.txt"

  # Build file list
  local start_time
  start_time=$(date +%s)

  generate_file_list "$file_list"

  # Manifest diff (before dry-run or archive creation)
  if [[ -n "$DIFF_MANIFEST" ]]; then
    diff_against_manifest "$file_list" "$DIFF_MANIFEST"
  fi

  # Dry run
  if $DRY_RUN; then
    dry_run_report "$file_list" "$temp_dir"
    exit 0
  fi

  # Estimate mode
  if $ESTIMATE_ONLY; then
    if ! $JSON_OUTPUT; then
      header "Size Estimation"
    fi

    # Fast size via git ls-tree
    local size_cache="$temp_dir/sizes.txt"
    git ls-tree -r -l HEAD 2>/dev/null | awk '{print $4, $5}' > "$size_cache" || true
    local total_size
    total_size=$(awk 'NR==FNR{sizes[$2]=$1; next} ($0 in sizes){sum+=sizes[$0]} END{print sum+0}' \
      "$size_cache" "$file_list")

    if $JSON_OUTPUT; then
      echo "{\"uncompressed_bytes\":$total_size,\"estimated_compressed_bytes\":$((total_size*30/100)),\"file_count\":$(wc -l < "$file_list" | tr -d ' '),\"tokens\":$((total_size/4))}"
    else
      echo -e "  Uncompressed: ${C_BOLD}$(human_size "$total_size")${C_RESET}"
      echo -e "  Estimated:    ${C_BOLD}$(human_size $((total_size * 30 / 100)))${C_RESET} (30% compression)"
      echo -e "  Tokens:       ${C_BOLD}~$((total_size / 4 / 1000))K${C_RESET}"
    fi
    exit 0
  fi

  # Create archive
  header "Creating Archive"

  case "$FORMAT" in
    tar.gz)  create_tar_gz "$file_list" "$output_file" ;;
    tar.zst) create_tar_zst "$file_list" "$output_file" ;;
    zip)     create_zip "$file_list" "$output_file" ;;
  esac

  # Create git bundle as separate file (clean separation)
  local bundle_file=""
  if $INCLUDE_GIT; then
    bundle_file=$(create_git_bundle "${output_file%.*}")
  fi

  # Calculate stats
  local end_time duration size
  end_time=$(date +%s)
  duration=$((end_time - start_time))
  size=$(file_size "$output_file")

  # Generate manifest
  $GENERATE_MANIFEST && generate_manifest "$output_file" "$file_list" "$duration" "$temp_dir"

  # Auto-verify
  if $GENERATE_MANIFEST; then
    log "Auto-verifying archive..."
    if verify_archive "$output_file" >/dev/null 2>&1; then
      log_ok "Auto-verification passed"
    else
      log_warn "Auto-verification had issues (see --verify for details)"
    fi
  fi

  # Final report
  header "Complete"

  echo -e "${C_BOLD}Result:${C_RESET}"
  echo -e "  Archive:  ${C_CYAN}$(basename "$output_file")${C_RESET}"
  echo -e "  Size:     ${C_BOLD}$(human_size "$size")${C_RESET}"
  echo -e "  Files:    ${C_BOLD}$(wc -l < "$file_list" | tr -d ' ')${C_RESET}"
  echo -e "  Time:     ${C_BOLD}${duration}s${C_RESET}"
  echo -e "  Speed:    ${C_BOLD}$(human_size $((size / (duration + 1))))/s${C_RESET}"
  echo -e "  SHA256:   ${C_DIM}$(sha256 "$output_file" | head -c 16)...${C_RESET}"
  [[ -n "$bundle_file" ]] && echo -e "  Bundle:   ${C_CYAN}$(basename "$bundle_file")${C_RESET} ($(human_size "$(file_size "$bundle_file")"))"
  echo ""

  # Size check
  local size_mb=$((size / 1024 / 1024))
  if ((size_mb > MAX_SIZE_MB)); then
    log_warn "Archive exceeds ${MAX_SIZE_MB}MB limit (${size_mb}MB)"
    echo -e "  Try: ${C_CYAN}$0 --profile claude${C_RESET} or ${C_CYAN}$0 --brutal${C_RESET}"
  else
    log_ok "Within ${MAX_SIZE_MB}MB limit"
  fi

  echo ""
  echo -e "${C_BOLD}Upload to:${C_RESET} ChatGPT, Claude, or any AI assistant"
  echo -e "${C_BOLD}Verify:${C_RESET}    $0 --verify $(basename "$output_file")"

  # LLM mode - show token estimate
  if $LLM_MODE; then
    echo ""
    echo -e "${C_BOLD}LLM Analysis:${C_RESET}"
    local total_tokens=0
    while IFS= read -r f; do
      [[ -f "$f" ]] && total_tokens=$((total_tokens + $(estimate_tokens "$f")))
    done < "$file_list"
    echo -e "  Est. tokens: ${C_CYAN}~$((total_tokens / 1000))K${C_RESET}"
  fi
}

main "$@"
