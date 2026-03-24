#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

# Prevent macOS ._* resource fork files from polluting archives
export COPYFILE_DISABLE=1

# =============================================================================
# Prismatic Platform Source Packer v3.0 - Aggressive Source-Only Mode
# =============================================================================
#
# Creates minimal source-only archives for AI analysis (ChatGPT, Claude, etc.)
# Contains ONLY actual source code, configuration, and essential documentation.
#
# Usage:
#   ./pack-sources.sh                # Source-only tar.gz (recommended)
#   ./pack-sources.sh --with-tests   # Include test files too
#   ./pack-sources.sh --with-docs    # Include app-level CLAUDE.md/README.md
#   ./pack-sources.sh --all          # Source + tests + docs + scripts
#   ./pack-sources.sh --list         # Show archive contents after creation
#   ./pack-sources.sh --dry-run      # Show what would be included
#   ./pack-sources.sh --format zip   # Output as .zip instead of .tar.gz
#
# Estimated sizes:
#   Source-only:  ~5-8 MB compressed (lib/ only)
#   With tests:   ~10-15 MB compressed
#   All:          ~15-20 MB compressed
#
# Exit codes: 0=success, 1=error, 2=archive failed
# =============================================================================

readonly VERSION="3.0.0"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
cd "$PROJECT_ROOT"

# Terminal colors
if [[ -t 1 ]]; then
  RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
  BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'; BOLD='\033[1m'
else
  RED=''; GREEN=''; YELLOW=''; BLUE=''; CYAN=''; NC=''; BOLD=''
fi

# Defaults
INCLUDE_TESTS=false
INCLUDE_DOCS=false
INCLUDE_SCRIPTS=false
INCLUDE_INFRA=false
INCLUDE_LEAN=false
DRY_RUN=false
SHOW_CONTENTS=false
VERBOSE=false
OUTPUT_DIR="."
OUTPUT_FORMAT="tar.gz"  # tar.gz or zip
TIMESTAMP=$(date +%Y%m%d-%H%M)

# Logging
log()         { echo -e "${CYAN}>>>${NC} $1"; }
log_success() { echo -e "${GREEN} ok${NC} $1"; }
log_warn()    { echo -e "${YELLOW}  !${NC} $1" >&2; }
log_error()   { echo -e "${RED}err${NC} $1" >&2; }
log_header()  { echo -e "\n${BOLD}${BLUE}=== $1 ===${NC}\n"; }

die() { log_error "$1"; exit "${2:-1}"; }

human_size() {
  local bytes="${1:-0}"
  if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then echo "0B"; return; fi
  if (( bytes > 1073741824 )); then
    printf "%.1fGB" "$(echo "scale=1; $bytes / 1073741824" | bc)"
  elif (( bytes > 1048576 )); then
    printf "%.1fMB" "$(echo "scale=1; $bytes / 1048576" | bc)"
  elif (( bytes > 1024 )); then
    printf "%.1fKB" "$(echo "scale=1; $bytes / 1024" | bc)"
  else
    echo "${bytes}B"
  fi
}

show_help() {
  cat << 'HELP'
Prismatic Platform Source Packer v3.0 - Aggressive Source-Only Mode

USAGE:
  ./pack-sources.sh [OPTIONS]

PRESETS:
  (default)          Source code only: apps/*/lib/**/*.{ex,exs,heex} + config + mix
  --with-tests       Also include apps/*/test/**/*.{ex,exs}
  --with-docs        Also include CLAUDE.md, README.md, AGENTS.md (root + app level)
  --with-scripts     Also include scripts/*.sh
  --with-infra       Also include Dockerfile, fly.toml, .gitlab-ci.yml
  --with-lean        Also include Lean4 proof files (*.lean)
  --all              All of the above combined

OPTIONS:
  --format FORMAT    Output format: tar.gz (default) or zip
  --output-dir DIR   Save archive to specific directory
  --list             Show archive contents after creation
  --dry-run          Show what would be packed without creating archive
  --verbose, -v      Show detailed progress
  -h, --help         Show this help
  --version          Show version

WHAT IS INCLUDED (source-only default):
  + apps/*/lib/**/*.{ex,exs,heex,eex,leex}    Our Elixir source code
  + apps/*/mix.exs                             App build configs
  + config/**/*.exs                            Platform configuration
  + mix.exs, mix.lock                          Root build config

WHAT IS ALWAYS EXCLUDED:
  - _build/, deps/, node_modules/              Build artifacts
  - .git/                                      Git history
  - .aiad/                                     Agent definitions (not source)
  - .claude/                                   Session state, archives
  - docs/                                      Generated documentation
  - sites/                                     External sites
  - garden/                                    Legacy repos
  - benchmarks/, bench/, cover/                Benchmark data
  - *.html (benchmark results)                 Huge benchmark HTML files
  - vendor/, package-lock.json                 Vendored dependencies
  - priv/static/assets/                        Generated static assets
  - *.enc, *.pem, *.key                        Encrypted/secret files
  - *.beam, *.plt, *.ez, *.o                   Compiled artifacts
  - *.duckdb, *.sqlite, *.db                   Database files
  - *.dump, *.log, *.tmp                       Temporary files
  - erl_crash.dump                             Crash dumps
  - All root-level report .md files            One-off reports

EXAMPLES:
  # Minimal source for ChatGPT analysis
  ./pack-sources.sh

  # Source + tests as zip
  ./pack-sources.sh --with-tests --format zip

  # Everything meaningful
  ./pack-sources.sh --all --list
HELP
  exit 0
}

# -----------------------------------------------------------------------------
# Parse arguments
# -----------------------------------------------------------------------------

while [[ $# -gt 0 ]]; do
  case $1 in
    --with-tests)    INCLUDE_TESTS=true; shift ;;
    --with-docs)     INCLUDE_DOCS=true; shift ;;
    --with-scripts)  INCLUDE_SCRIPTS=true; shift ;;
    --with-infra)    INCLUDE_INFRA=true; shift ;;
    --with-lean)     INCLUDE_LEAN=true; shift ;;
    --all)
      INCLUDE_TESTS=true; INCLUDE_DOCS=true; INCLUDE_SCRIPTS=true
      INCLUDE_INFRA=true; INCLUDE_LEAN=true; shift ;;
    --format)
      [[ -z "${2:-}" ]] && die "--format requires: tar.gz or zip"
      case "$2" in
        tar.gz|zip) OUTPUT_FORMAT="$2" ;;
        *) die "Unknown format: $2. Use tar.gz or zip" ;;
      esac
      shift 2 ;;
    --output-dir)
      [[ -z "${2:-}" ]] && die "--output-dir requires a path"
      OUTPUT_DIR="$2"; shift 2 ;;
    --list)      SHOW_CONTENTS=true; shift ;;
    --dry-run)   DRY_RUN=true; shift ;;
    --verbose|-v) VERBOSE=true; shift ;;
    -h|--help)   show_help ;;
    --version)   echo "pack-sources.sh v${VERSION}"; exit 0 ;;
    *) die "Unknown option: $1. Use --help for usage." ;;
  esac
done

# -----------------------------------------------------------------------------
# Check dependencies
# -----------------------------------------------------------------------------

for cmd in git tar bc; do
  command -v "$cmd" &>/dev/null || die "Missing required command: $cmd"
done

if [[ "$OUTPUT_FORMAT" == "zip" ]]; then
  command -v zip &>/dev/null || die "Missing required command: zip (for --format zip)"
fi

# Create output directory
if [[ "$OUTPUT_DIR" != "." ]] && [[ ! -d "$OUTPUT_DIR" ]]; then
  mkdir -p "$OUTPUT_DIR" || die "Cannot create output directory: $OUTPUT_DIR"
fi

# Determine output filename
LABEL="src"
$INCLUDE_TESTS && LABEL="src-tests"
($INCLUDE_TESTS && $INCLUDE_DOCS) && LABEL="src-full"
($INCLUDE_TESTS && $INCLUDE_DOCS && $INCLUDE_SCRIPTS && $INCLUDE_INFRA) && LABEL="all"

if [[ "$OUTPUT_FORMAT" == "zip" ]]; then
  TARGET="${OUTPUT_DIR}/prismatic-${LABEL}-${TIMESTAMP}.zip"
else
  TARGET="${OUTPUT_DIR}/prismatic-${LABEL}-${TIMESTAMP}.tar.gz"
fi

# Temp directory for file list
TEMP_DIR=$(mktemp -d)
cleanup() { rm -rf "$TEMP_DIR"; }
trap cleanup EXIT INT TERM

FILE_LIST="$TEMP_DIR/files.txt"
MANIFEST="$TEMP_DIR/MANIFEST.txt"

# -----------------------------------------------------------------------------
# Display configuration
# -----------------------------------------------------------------------------

log_header "Prismatic Source Packer v${VERSION}"

echo -e "${BOLD}Mode:${NC}"
echo -e "  Source (lib/):    ${GREEN}always${NC}"
echo -e "  Tests (test/):    $($INCLUDE_TESTS && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Docs (*.md):      $($INCLUDE_DOCS && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Scripts (*.sh):   $($INCLUDE_SCRIPTS && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Infra (Docker):   $($INCLUDE_INFRA && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Lean4 (*.lean):   $($INCLUDE_LEAN && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Format:           ${CYAN}${OUTPUT_FORMAT}${NC}"
echo -e "  Output:           ${CYAN}$(basename "$TARGET")${NC}"
echo ""

# -----------------------------------------------------------------------------
# Build file list using git ls-tree (fast, respects .gitignore, no untracked)
# -----------------------------------------------------------------------------

log "Building file list from git tree..."

# Use git ls-tree for tracked files only - this is the fastest approach
# and automatically excludes _build, deps, node_modules, .git etc.

: > "$FILE_LIST"

# ---- ALWAYS INCLUDED: Source code ----

# 1. Elixir source code in apps/*/lib/ (the actual product)
git ls-tree -r HEAD --name-only | grep -E '^apps/[^/]+/lib/.*\.(ex|exs|heex|eex|leex)$' >> "$FILE_LIST"

# 2. App-level mix.exs files
git ls-tree -r HEAD --name-only | grep -E '^apps/[^/]+/mix\.exs$' >> "$FILE_LIST"

# 3. Root mix.exs and mix.lock
git ls-tree HEAD --name-only | grep -E '^mix\.(exs|lock)$' >> "$FILE_LIST"

# 4. Config files (all .exs in config/)
git ls-tree -r HEAD --name-only | grep -E '^config/.*\.exs$' >> "$FILE_LIST"

# 5. App-level .formatter.exs and .credo.exs
git ls-tree -r HEAD --name-only | grep -E '^apps/[^/]+/\.(formatter|credo)\.exs$' >> "$FILE_LIST"

# 6. Root code quality configs
for f in .credo.exs .formatter.exs .dialyzer_ignore.exs .doctor.exs .tool-versions; do
  git ls-tree HEAD --name-only | grep -E "^${f}$" >> "$FILE_LIST" 2>/dev/null || true
done

# 7. priv/ migrations, seeds, templates (but NOT static/assets, NOT benchmark results)
git ls-tree -r HEAD --name-only \
  | grep -E '^apps/[^/]+/priv/.*\.(exs|ex|eex|heex|sql)$' \
  | grep -v 'static/assets' \
  | grep -v 'benchmark' \
  >> "$FILE_LIST" || true

# 8. Web assets - OUR code only (JS/TS/CSS), not vendor/node_modules
git ls-tree -r HEAD --name-only \
  | grep -E '^apps/[^/]+/assets/.*\.(js|ts|tsx|jsx|css|svelte|vue)$' \
  | grep -v 'node_modules' \
  | grep -v 'vendor/' \
  | grep -v 'plotly' \
  | grep -v 'package-lock' \
  | grep -v 'daisyui' \
  >> "$FILE_LIST" || true

# ---- OPTIONAL: Tests ----

if $INCLUDE_TESTS; then
  git ls-tree -r HEAD --name-only \
    | grep -E '^apps/[^/]+/test/.*\.(ex|exs|heex)$' \
    | grep -v 'benchmark' \
    | grep -v '\.html$' \
    >> "$FILE_LIST" || true

  # Root test/ directory if exists
  git ls-tree -r HEAD --name-only \
    | grep -E '^test/.*\.(ex|exs)$' \
    >> "$FILE_LIST" || true
fi

# ---- OPTIONAL: Documentation ----

if $INCLUDE_DOCS; then
  # Root-level essential docs only
  for f in CLAUDE.md README.md AGENTS.md CHANGELOG.md LICENSE.md SECURITY.md; do
    git ls-tree HEAD --name-only | grep -E "^${f}$" >> "$FILE_LIST" 2>/dev/null || true
  done

  # App-level CLAUDE.md and README.md
  git ls-tree -r HEAD --name-only | grep -E '^apps/[^/]+/(CLAUDE|README)\.md$' >> "$FILE_LIST" || true

  # Config README
  git ls-tree -r HEAD --name-only | grep -E '^config/README\.md$' >> "$FILE_LIST" || true
fi

# ---- OPTIONAL: Scripts ----

if $INCLUDE_SCRIPTS; then
  git ls-tree -r HEAD --name-only | grep -E '^scripts/.*\.sh$' >> "$FILE_LIST" || true

  # Root-level build files
  for f in justfile Makefile; do
    git ls-tree HEAD --name-only | grep -E "^${f}$" >> "$FILE_LIST" 2>/dev/null || true
  done

  # Githooks
  git ls-tree -r HEAD --name-only | grep -E '^\.githooks/' >> "$FILE_LIST" || true
fi

# ---- OPTIONAL: Infrastructure ----

if $INCLUDE_INFRA; then
  git ls-tree -r HEAD --name-only | grep -E '^(Dockerfile|\.dockerignore|docker-compose)' >> "$FILE_LIST" || true
  git ls-tree -r HEAD --name-only | grep -E '^fly(\..+)?\.toml$' >> "$FILE_LIST" || true
  git ls-tree -r HEAD --name-only | grep -E '^\.gitlab-ci.*\.yml$' >> "$FILE_LIST" || true
  git ls-tree -r HEAD --name-only | grep -E '^\.github/' >> "$FILE_LIST" || true
  for f in Procfile runtime.txt elixir_buildpack.config .editorconfig .gitignore; do
    git ls-tree HEAD --name-only | grep -E "^${f}$" >> "$FILE_LIST" 2>/dev/null || true
  done
fi

# ---- OPTIONAL: Lean4 proofs ----

if $INCLUDE_LEAN; then
  git ls-tree -r HEAD --name-only | grep -E '\.lean$' >> "$FILE_LIST" || true
fi

# ---- POST-PROCESSING: Remove any lines that slipped through ----

# Aggressive exclusion filter applied to the final file list
FILTERED_LIST="$TEMP_DIR/filtered.txt"
grep -v -E '(_build/|deps/|node_modules/|\.git/|\.aiad/|\.claude/|/vendor/|/benchmarks?/|/cover/|/doc/|/\.elixir_ls/|/\.lexical/|/\.pack/|/\.zed/|erl_crash\.dump|\.enc$|\.pem$|\.key$|\.beam$|\.plt$|\.ez$|\.duckdb|\.sqlite|\.dump$|\.log$|\.DS_Store|/\._|\.AppleDouble|/sites/|/garden/|/data/|/bin/|/e2e-playwright/|cascade_violations\.json|\.aiad-backup|\.aiad\.backup|package-lock\.json|\.html$)' "$FILE_LIST" > "$FILTERED_LIST" 2>/dev/null || true

# Deduplicate and sort
sort -u "$FILTERED_LIST" > "$FILE_LIST"

# Count results
TOTAL_FILES=$(wc -l < "$FILE_LIST" | tr -d ' ')

log_success "Found ${TOTAL_FILES} source files to pack"

# -----------------------------------------------------------------------------
# Show file breakdown
# -----------------------------------------------------------------------------

echo ""
echo -e "${BOLD}File breakdown:${NC}"

count_ext() {
  local ext="$1"
  local label="$2"
  local count
  count=$(grep -cE "\.${ext}\$" "$FILE_LIST" 2>/dev/null || true)
  count="${count:-0}"
  count=$(echo "$count" | tr -d '[:space:]')
  [[ "$count" == "0" ]] && return
  printf "  %-18s %6s files\n" "$label" "$count"
}

count_ext "ex"   "Elixir (.ex)"
count_ext "exs"  "Elixir (.exs)"
count_ext "heex" "HEEx templates"
count_ext "eex"  "EEx templates"
count_ext "leex" "LEEx templates"
count_ext "js"   "JavaScript"
count_ext "ts"   "TypeScript"
count_ext "tsx"  "TypeScript JSX"
count_ext "css"  "CSS"
count_ext "sql"  "SQL"
count_ext "lean" "Lean4"
count_ext "sh"   "Shell scripts"
count_ext "md"   "Markdown"
count_ext "yml"  "YAML"
count_ext "toml" "TOML"

echo ""

# Count by app
echo -e "${BOLD}Top 15 apps by file count:${NC}"
grep -oE '^apps/[^/]+' "$FILE_LIST" | sort | uniq -c | sort -rn | head -15 | while read -r count app; do
  printf "  %-45s %5d files\n" "$app" "$count"
done
echo ""

# -----------------------------------------------------------------------------
# Dry run - just show file list
# -----------------------------------------------------------------------------

if $DRY_RUN; then
  log_header "Dry Run - Files that would be included"

  if $VERBOSE; then
    cat "$FILE_LIST"
  else
    echo "First 50 files:"
    head -50 "$FILE_LIST"
    echo ""
    echo "... (${TOTAL_FILES} total files, use --verbose to see all)"
  fi

  echo ""
  log_success "Dry run complete. No archive created."
  exit 0
fi

# -----------------------------------------------------------------------------
# Generate manifest
# -----------------------------------------------------------------------------

log "Generating manifest..."

GIT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
GIT_COMMIT=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
GIT_DATE=$(git log -1 --format='%ci' 2>/dev/null || echo "unknown")

{
  echo "# Prismatic Platform Source Archive"
  echo "# Generated: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
  echo "# Generator: pack-sources.sh v${VERSION}"
  echo "# Git Branch: ${GIT_BRANCH}"
  echo "# Git Commit: ${GIT_COMMIT}"
  echo "# Git Date: ${GIT_DATE}"
  echo "# Total Files: ${TOTAL_FILES}"
  echo "#"
  echo "# Options:"
  echo "#   tests=${INCLUDE_TESTS}"
  echo "#   docs=${INCLUDE_DOCS}"
  echo "#   scripts=${INCLUDE_SCRIPTS}"
  echo "#   infra=${INCLUDE_INFRA}"
  echo "#   lean=${INCLUDE_LEAN}"
  echo "#"
  echo "# File List:"
  echo "# ==========="
  cat "$FILE_LIST"
} > "$MANIFEST"

# -----------------------------------------------------------------------------
# Create archive
# -----------------------------------------------------------------------------

log "Creating ${OUTPUT_FORMAT} archive..."
START_TIME=$(date +%s)

# Add manifest to the file list for inclusion
cp "$MANIFEST" "$PROJECT_ROOT/.pack-manifest.txt" 2>/dev/null || true
MANIFEST_IN_ARCHIVE=true

if [[ "$OUTPUT_FORMAT" == "zip" ]]; then
  # Create zip from file list
  zip -q -9 "$TARGET" -@ < "$FILE_LIST" 2>/dev/null || true
  # Add manifest
  if [[ -f "$PROJECT_ROOT/.pack-manifest.txt" ]]; then
    zip -q -9 "$TARGET" ".pack-manifest.txt" 2>/dev/null || true
  fi
else
  # Create tar.gz from file list
  tar czf "$TARGET" -T "$FILE_LIST" 2>/dev/null || {
    # Fallback: some files might not exist on disk (only in git)
    # Use git archive approach
    log_warn "Some files not on disk, using git archive fallback..."

    # Create tar from git, then filter
    git archive HEAD --format=tar | tar -t | sort > "$TEMP_DIR/git_all.txt"
    comm -12 "$FILE_LIST" "$TEMP_DIR/git_all.txt" > "$TEMP_DIR/intersection.txt"

    if [[ -s "$TEMP_DIR/intersection.txt" ]]; then
      git archive HEAD --format=tar $(cat "$TEMP_DIR/intersection.txt" | while read f; do echo "--add-file=$f"; done 2>/dev/null) | gzip -9 > "$TARGET" 2>/dev/null || {
        # Final fallback: use git archive with pathspec
        git archive HEAD --format=tar.gz -9 -- $(cat "$FILE_LIST" | head -500) > "$TARGET" 2>/dev/null || die "Failed to create archive" 2
      }
    fi
  }
  # Add manifest
  if [[ -f "$PROJECT_ROOT/.pack-manifest.txt" ]]; then
    # Append manifest to tar.gz
    TEMP_TAR="$TEMP_DIR/repack.tar"
    gunzip -c "$TARGET" > "$TEMP_TAR" 2>/dev/null || true
    tar rf "$TEMP_TAR" -C "$PROJECT_ROOT" ".pack-manifest.txt" 2>/dev/null || true
    gzip -9 -c "$TEMP_TAR" > "$TARGET" 2>/dev/null || true
  fi
fi

# Clean up temp manifest
rm -f "$PROJECT_ROOT/.pack-manifest.txt"

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

# -----------------------------------------------------------------------------
# Final report
# -----------------------------------------------------------------------------

FINAL_SIZE=$(stat -f%z "$TARGET" 2>/dev/null || stat -c%s "$TARGET" 2>/dev/null || echo "0")
FINAL_SIZE_MB=$((FINAL_SIZE / 1024 / 1024))

log_header "Archive Complete"

echo -e "${BOLD}Result:${NC}"
echo -e "  File:     ${CYAN}$(basename "$TARGET")${NC}"
echo -e "  Path:     ${CYAN}$(cd "$(dirname "$TARGET")" && pwd)/$(basename "$TARGET")${NC}"
echo -e "  Size:     ${BOLD}$(human_size "$FINAL_SIZE")${NC}"
echo -e "  Files:    ${TOTAL_FILES} source files"
echo -e "  Time:     ${DURATION}s"
echo -e "  Git:      ${GIT_BRANCH}@${GIT_COMMIT}"
echo ""

# Size assessment
if (( FINAL_SIZE_MB < 20 )); then
  echo -e "${GREEN}${BOLD}Excellent!${NC} Archive is compact and ready for AI upload."
elif (( FINAL_SIZE_MB < 50 )); then
  echo -e "${GREEN}${BOLD}Good.${NC} Archive is within typical AI upload limits."
elif (( FINAL_SIZE_MB < 512 )); then
  echo -e "${YELLOW}${BOLD}Warning:${NC} Archive is $(human_size "$FINAL_SIZE"). Some AI tools may have upload limits."
else
  echo -e "${RED}${BOLD}Too large:${NC} $(human_size "$FINAL_SIZE") exceeds 512MB. Try without --all."
fi
echo ""

# Show contents if requested
if $SHOW_CONTENTS; then
  log_header "Archive Contents (first 100 entries)"
  if [[ "$OUTPUT_FORMAT" == "zip" ]]; then
    unzip -l "$TARGET" 2>/dev/null | head -105
  else
    tar tzf "$TARGET" 2>/dev/null | head -100
  fi
  echo ""
  echo -e "  Full listing: ${CYAN}tar tzf $(basename "$TARGET") | less${NC}"
  echo ""
fi

# Verbose statistics
if $VERBOSE; then
  log_header "Size by App (top 15)"
  if [[ "$OUTPUT_FORMAT" == "zip" ]]; then
    unzip -l "$TARGET" 2>/dev/null | grep -oE 'apps/[^/]+' | sort | uniq -c | sort -rn | head -15 | while read -r count app; do
      printf "  %-45s %5d entries\n" "$app" "$count"
    done
  else
    tar tzf "$TARGET" 2>/dev/null | grep -oE '^apps/[^/]+' | sort | uniq -c | sort -rn | head -15 | while read -r count app; do
      printf "  %-45s %5d entries\n" "$app" "$count"
    done
  fi
  echo ""
fi

# Usage hints
echo -e "${BOLD}Next steps:${NC}"
echo -e "  Upload to ChatGPT/Claude as project files"
if [[ "$OUTPUT_FORMAT" == "tar.gz" ]]; then
  echo -e "  Extract:  ${CYAN}tar xzf $(basename "$TARGET")${NC}"
  echo -e "  List:     ${CYAN}tar tzf $(basename "$TARGET") | less${NC}"
else
  echo -e "  Extract:  ${CYAN}unzip $(basename "$TARGET")${NC}"
  echo -e "  List:     ${CYAN}unzip -l $(basename "$TARGET") | less${NC}"
fi
echo ""
echo -e "  More files: ${CYAN}$0 --with-tests --with-docs${NC}"
echo -e "  Everything: ${CYAN}$0 --all${NC}"
