#!/usr/bin/env bash
set -Eeuo pipefail

# ═══════════════════════════════════════════════════════════════════════════════
# 📦 Prismatic Platform Source Packer for AI/LLM Analysis
# ═══════════════════════════════════════════════════════════════════════════════
#
# Creates optimized source archives for AI assistants (ChatGPT, Claude, etc.)
# Maximizes context value while staying under upload limits.
#
# Usage:
#   ./pack-sources.sh                    # Full pack with git (5000 commits)
#   ./pack-sources.sh --fast             # Quick pack, no git, minimal docs
#   ./pack-sources.sh --full             # Everything including archives
#   ./pack-sources.sh --depth 200        # Less git history
#   ./pack-sources.sh --no-git           # Skip git entirely
#
# Target: <512MB for ChatGPT, optimized for AI context understanding
# ═══════════════════════════════════════════════════════════════════════════════

# Colors for better DX
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color
BOLD='\033[1m'

# Configuration
MAX_SIZE_MB=512
TIMESTAMP=$(date +%Y%m%d-%H%M)
GIT_DEPTH="${GIT_DEPTH:-5000}"

# Defaults
INCLUDE_GIT=true
INCLUDE_ARCHIVES=false
INCLUDE_DOCS=true
FAST_MODE=false
VERBOSE=false
DRY_RUN=false

# ─────────────────────────────────────────────────────────────────────────────
# Helper functions
# ─────────────────────────────────────────────────────────────────────────────

log() { echo -e "${CYAN}▸${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; }
log_warn() { echo -e "${YELLOW}⚠${NC} $1"; }
log_error() { echo -e "${RED}✗${NC} $1"; }
log_header() { echo -e "\n${BOLD}${BLUE}═══ $1 ═══${NC}\n"; }

show_help() {
  cat << 'EOF'
╔══════════════════════════════════════════════════════════════════════════════╗
║  📦 Prismatic Platform Source Packer                                         ║
║  Creates optimized archives for AI/LLM analysis                              ║
╚══════════════════════════════════════════════════════════════════════════════╝

USAGE:
  ./pack-sources.sh [OPTIONS]

PRESETS:
  --fast              Quick pack: no git, essential files only (~50MB)
  --full              Everything: git + archives + all docs (~400MB)
  (default)           Balanced: git history + docs (~250MB)

OPTIONS:
  --no-git            Exclude git history (saves ~180MB)
  --include-archives  Include .claude/archives (adds ~400MB)
  --depth N           Git history depth (default: 5000 commits)
  --no-docs           Skip documentation files
  --verbose, -v       Show detailed progress
  --dry-run           Show what would be packed without creating archive
  -h, --help          Show this help

EXAMPLES:
  # Standard pack for ChatGPT (recommended)
  ./pack-sources.sh

  # Quick pack for rapid iteration
  ./pack-sources.sh --fast

  # Full context with all history
  ./pack-sources.sh --full

  # Custom: more git history, no archives
  ./pack-sources.sh --depth 200

OUTPUT:
  prismatic-platform-src-YYYYMMDD-HHMM.zip

INCLUDED FOR AI CONTEXT:
  ✓ CLAUDE.md, AGENTS.md, README.md    - AI instructions & overview
  ✓ .aiad/                              - AIAD standard (agents, commands)
  ✓ .claude/                            - Claude-specific configs & agents
  ✓ apps/*/lib, apps/*/test             - All source code
  ✓ config/                             - Configuration files
  ✓ mix.exs, mix.lock                   - Dependencies
  ✓ .github/, .gitlab-ci*               - CI/CD configs
  ✓ Docker*, docker-compose*            - Container configs
  ✓ Git history (optional)              - Recent commit context

EXCLUDED (saves space):
  ✗ _build/, deps/, node_modules/       - Build artifacts
  ✗ *.beam, *.ez, *.plt                 - Compiled files
  ✗ *.log, *.dump, tmp/                 - Temporary files
  ✗ .claude/prismatic-knowledge.duckdb  - Large database
  ✗ .claude/backups/                    - Backup files

EOF
  exit 0
}

human_size() {
  local bytes=$1
  if [ "$bytes" -gt 1073741824 ]; then
    echo "$(( bytes / 1073741824 ))GB"
  elif [ "$bytes" -gt 1048576 ]; then
    echo "$(( bytes / 1048576 ))MB"
  elif [ "$bytes" -gt 1024 ]; then
    echo "$(( bytes / 1024 ))KB"
  else
    echo "${bytes}B"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Parse arguments
# ─────────────────────────────────────────────────────────────────────────────

while [[ $# -gt 0 ]]; do
  case $1 in
    --fast)
      FAST_MODE=true
      INCLUDE_GIT=false
      INCLUDE_DOCS=false
      shift
      ;;
    --full)
      INCLUDE_GIT=true
      INCLUDE_ARCHIVES=true
      INCLUDE_DOCS=true
      GIT_DEPTH=200
      shift
      ;;
    --no-git)
      INCLUDE_GIT=false
      shift
      ;;
    --include-archives)
      INCLUDE_ARCHIVES=true
      shift
      ;;
    --no-docs)
      INCLUDE_DOCS=false
      shift
      ;;
    --depth)
      GIT_DEPTH="$2"
      shift 2
      ;;
    --verbose|-v)
      VERBOSE=true
      shift
      ;;
    --dry-run)
      DRY_RUN=true
      shift
      ;;
    -h|--help)
      show_help
      ;;
    *)
      log_error "Unknown option: $1"
      echo "Use --help for usage information"
      exit 1
      ;;
  esac
done

# ─────────────────────────────────────────────────────────────────────────────
# Setup
# ─────────────────────────────────────────────────────────────────────────────

# Determine output filename
if $FAST_MODE; then
  TARGET="prismatic-platform-fast-${TIMESTAMP}.zip"
elif ! $INCLUDE_GIT; then
  TARGET="prismatic-platform-src-${TIMESTAMP}.zip"
else
  TARGET="prismatic-platform-full-${TIMESTAMP}.zip"
fi

TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# ─────────────────────────────────────────────────────────────────────────────
# Display configuration
# ─────────────────────────────────────────────────────────────────────────────

log_header "Prismatic Platform Source Packer"

echo -e "${BOLD}Configuration:${NC}"
echo -e "  Output:     ${CYAN}$TARGET${NC}"
echo -e "  Git:        $($INCLUDE_GIT && echo -e "${GREEN}yes${NC} ($GIT_DEPTH commits)" || echo -e "${YELLOW}no${NC}")"
echo -e "  Archives:   $($INCLUDE_ARCHIVES && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Docs:       $($INCLUDE_DOCS && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Fast mode:  $($FAST_MODE && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo ""

if $DRY_RUN; then
  log_warn "DRY RUN - no archive will be created"
  echo ""
fi

# ─────────────────────────────────────────────────────────────────────────────
# Prepare git history
# ─────────────────────────────────────────────────────────────────────────────

if $INCLUDE_GIT && ! $DRY_RUN; then
  log "Creating shallow git clone (last $GIT_DEPTH commits)..."

  if $VERBOSE; then
    git clone --depth "$GIT_DEPTH" --single-branch "file://$(pwd)" "$TEMP_DIR/repo"
  else
    git clone --depth "$GIT_DEPTH" --single-branch "file://$(pwd)" "$TEMP_DIR/repo" 2>/dev/null
  fi

  log "Optimizing git objects..."
  pushd "$TEMP_DIR/repo" > /dev/null
  git gc --aggressive --prune=now 2>/dev/null || true
  popd > /dev/null

  GIT_SIZE=$(du -s "$TEMP_DIR/repo/.git" 2>/dev/null | cut -f1)
  log_success "Git prepared ($(human_size $((GIT_SIZE * 1024))))"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Build file lists
# ─────────────────────────────────────────────────────────────────────────────

log "Building file list..."

# Core AI context files (always included)
CORE_FILES=(
  "CLAUDE.md"
  "AGENTS.md"
  "README.md"
  "mix.exs"
  "mix.lock"
  "justfile"
  ".tool-versions"
)

# Configuration
CONFIG_DIRS=(
  "config/"
)

# Source code
SOURCE_PATTERNS=(
  "apps/*/mix.exs"
  "apps/*/lib"
  "apps/*/test"
  "apps/*/priv"
  "apps/*/CLAUDE.md"
)

# AIAD ecosystem (critical for AI understanding)
AIAD_DIRS=(
  ".aiad/"
)

# Claude-specific
CLAUDE_DIRS=(
  ".claude/agents"
  ".claude/commands"
  ".claude/workflows"
  ".claude/protocols"
  ".claude/session-context"
  ".claude/reports"
  ".claude/fragments"
  ".claude/mcp"
)

# Documentation (optional)
DOC_DIRS=(
  ".claude/documentation"
  ".claude/docs"
  "docs/"
)

# Infrastructure
INFRA_FILES=(
  ".github/"
  ".gitlab-ci*.yml"
  "docker-compose*.yml"
  "Dockerfile*"
  "fly.toml"
  "fly.*.toml"
)

# Scripts
SCRIPT_DIRS=(
  "scripts/"
  "priv/"
  "rel/"
)

# Build exclusion list
EXCLUDES=(
  -x "*/_build/*"
  -x "*/deps/*"
  -x "*/node_modules/*"
  -x "*.dump"
  -x "*.log"
  -x "*/tmp/*"
  -x "*.DS_Store"
  -x ".elixir_ls/*"
  -x "*.beam"
  -x "*.ez"
  -x "*.plt"
  -x "*.duckdb"
  -x "*.duckdb.wal"
  -x ".claude/prismatic-knowledge.duckdb"
  -x ".claude/backups/*"
  -x "*.swp"
  -x "*~"
  -x ".git/*"
)

if ! $INCLUDE_ARCHIVES; then
  EXCLUDES+=(-x ".claude/archives/*")
fi

# ─────────────────────────────────────────────────────────────────────────────
# Create archive
# ─────────────────────────────────────────────────────────────────────────────

if $DRY_RUN; then
  log_header "Files that would be included"

  echo "Core files:"
  for f in "${CORE_FILES[@]}"; do
    [ -e "$f" ] && echo "  $f"
  done

  echo ""
  echo "Directories:"
  for d in "${CONFIG_DIRS[@]}" "${AIAD_DIRS[@]}" "${CLAUDE_DIRS[@]}" "${SCRIPT_DIRS[@]}"; do
    [ -d "$d" ] && echo "  $d"
  done

  if $INCLUDE_DOCS; then
    echo ""
    echo "Documentation:"
    for d in "${DOC_DIRS[@]}"; do
      [ -d "$d" ] && echo "  $d"
    done
  fi

  echo ""
  log_success "Dry run complete"
  exit 0
fi

log "Packing source files..."

# Build the include list
INCLUDE_LIST=()

# Add core files
for f in "${CORE_FILES[@]}"; do
  [ -e "$f" ] && INCLUDE_LIST+=("$f")
done

# Add directories
for d in "${CONFIG_DIRS[@]}" "${SOURCE_PATTERNS[@]}" "${AIAD_DIRS[@]}" "${CLAUDE_DIRS[@]}" "${SCRIPT_DIRS[@]}" "${INFRA_FILES[@]}"; do
  INCLUDE_LIST+=("$d")
done

# Add docs if enabled
if $INCLUDE_DOCS; then
  for d in "${DOC_DIRS[@]}"; do
    INCLUDE_LIST+=("$d")
  done
fi

# Create zip (suppress glob warnings, they're expected)
if $VERBOSE; then
  zip -r -9 "$TARGET" "${INCLUDE_LIST[@]}" "${EXCLUDES[@]}" 2>&1 | grep -v "zip warning: name not matched"
else
  zip -r -9 "$TARGET" "${INCLUDE_LIST[@]}" "${EXCLUDES[@]}" 2>/dev/null || true
fi

log_success "Source files packed"

# ─────────────────────────────────────────────────────────────────────────────
# Add optimized git
# ─────────────────────────────────────────────────────────────────────────────

if $INCLUDE_GIT && [ -d "$TEMP_DIR/repo/.git" ]; then
  log "Adding git history ($GIT_DEPTH commits)..."

  pushd "$TEMP_DIR/repo" > /dev/null
  if $VERBOSE; then
    zip -r -9 "$OLDPWD/$TARGET" .git
  else
    zip -r -9 "$OLDPWD/$TARGET" .git 2>/dev/null || true
  fi
  popd > /dev/null

  log_success "Git history added"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Final report
# ─────────────────────────────────────────────────────────────────────────────

FINAL_SIZE=$(stat -f%z "$TARGET" 2>/dev/null || stat -c%s "$TARGET" 2>/dev/null)
FINAL_SIZE_MB=$((FINAL_SIZE / 1024 / 1024))
FILE_COUNT=$(unzip -l "$TARGET" 2>/dev/null | tail -1 | awk '{print $2}')

log_header "Archive Complete"

echo -e "${BOLD}Result:${NC}"
echo -e "  File:       ${CYAN}$TARGET${NC}"
echo -e "  Size:       ${BOLD}${FINAL_SIZE_MB}MB${NC} / ${MAX_SIZE_MB}MB limit"
echo -e "  Files:      ${FILE_COUNT} files"
echo -e "  Git:        $($INCLUDE_GIT && echo "$GIT_DEPTH commits" || echo "excluded")"
echo ""

# Size check
if [ "$FINAL_SIZE_MB" -gt "$MAX_SIZE_MB" ]; then
  log_error "Archive exceeds ${MAX_SIZE_MB}MB limit!"
  echo ""
  echo "Try reducing size with:"
  echo "  $0 --no-git          # Remove git history"
  echo "  $0 --fast            # Minimal pack"
  echo "  $0 --depth 50        # Less git history"
  exit 1
fi

# Success message with usage hint
if [ "$FINAL_SIZE_MB" -lt 100 ]; then
  echo -e "${GREEN}${BOLD}✓ Compact archive ready!${NC}"
elif [ "$FINAL_SIZE_MB" -lt 300 ]; then
  echo -e "${GREEN}${BOLD}✓ Balanced archive ready!${NC}"
else
  echo -e "${YELLOW}${BOLD}✓ Full archive ready${NC} (large, may need --fast for some AI tools)"
fi

echo ""
echo -e "Upload to: ${CYAN}ChatGPT, Claude, or any AI assistant${NC}"
echo -e "The archive contains full context for AI code analysis."
