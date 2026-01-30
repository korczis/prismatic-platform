#!/usr/bin/env bash
set -Eeuo pipefail

# ═══════════════════════════════════════════════════════════════════════════════
# 📦 Prismatic Platform Source Packer for AI/LLM Analysis
# ═══════════════════════════════════════════════════════════════════════════════
#
# Version: 2.1.0
# Last Updated: 2026-01-30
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
#
# Exit codes:
#   0 - Success
#   1 - General error (invalid arguments, missing dependencies)
#   2 - Archive creation failed
#   3 - Size limit exceeded
#   4 - Upload failed
#   5 - Git operation failed
# ═══════════════════════════════════════════════════════════════════════════════

readonly PACK_SOURCES_VERSION="2.1.0"

# Get script directory and change to project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Validate we can access the project root
if [[ ! -d "$PROJECT_ROOT" ]]; then
  echo "ERROR: Cannot access project root: $PROJECT_ROOT" >&2
  exit 1
fi

cd "$PROJECT_ROOT"

# Colors for better DX (with terminal detection)
if [[ -t 1 ]]; then
  RED='\033[0;31m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  BLUE='\033[0;34m'
  CYAN='\033[0;36m'
  NC='\033[0m'
  BOLD='\033[1m'
else
  RED=''
  GREEN=''
  YELLOW=''
  BLUE=''
  CYAN=''
  NC=''
  BOLD=''
fi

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
UPLOAD_CHATGPT=false
SHOW_CONTENTS=false
OUTPUT_DIR="."
PARALLEL_JOBS=4
GENERATE_MANIFEST=false
SPLIT_ARCHIVE=false
SPLIT_SIZE_MB=450
ESTIMATE_ONLY=false
COMPRESSION_LEVEL=9
INCLUDE_GARDEN=false
INCLUDE_SESSION=true
INCLUDE_MYCELIAL=false
INCLUDE_OSINT=false
FOCUS_MODE=""

# ─────────────────────────────────────────────────────────────────────────────
# Helper functions
# ─────────────────────────────────────────────────────────────────────────────

log() { echo -e "${CYAN}▸${NC} $1"; }
log_success() { echo -e "${GREEN}✓${NC} $1"; }
log_warn() { echo -e "${YELLOW}⚠${NC} $1" >&2; }
log_error() { echo -e "${RED}✗${NC} $1" >&2; }
log_header() { echo -e "\n${BOLD}${BLUE}═══ $1 ═══${NC}\n"; }
log_debug() { [[ "${DEBUG:-}" == "1" ]] && echo -e "${CYAN}[DEBUG]${NC} $1" >&2 || true; }

# Die with error message and exit code
die() {
  local msg="${1:-Unknown error}"
  local code="${2:-1}"
  log_error "$msg"
  exit "$code"
}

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

ADVANCED OPTIONS:
  --upload              Upload to ChatGPT API (requires OPENAI_API_KEY)
  --output-dir DIR      Save archive to specific directory
  --list                Show archive contents after creation
  --parallel N          Parallel compression jobs (default: 4)
  --manifest            Generate JSON manifest with checksums
  --split               Split archive into 450MB parts for upload limits
  --split-size N        Custom split size in MB (default: 450)
  --estimate            Estimate size without creating archive
  --compress N          Compression level 0-9 (default: 9, best)

MYCELIAL EVOLUTION OPTIONS:
  --garden              Include Garden legacy repositories (22 repos)
  --session             Include latest session context (default: on)
  --no-session          Exclude session context
  --mycelial            Include mycelial network patterns and evolution data
  --osint               Include OSINT sources and adapters metadata
  --focus MODE          Focus mode: source, docs, agents, osint, architecture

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
  local bytes="${1:-0}"
  if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then
    echo "0B"
    return
  fi
  if [ "$bytes" -gt 1073741824 ]; then
    printf "%.1fGB" "$(echo "scale=1; $bytes / 1073741824" | bc)"
  elif [ "$bytes" -gt 1048576 ]; then
    printf "%.1fMB" "$(echo "scale=1; $bytes / 1048576" | bc)"
  elif [ "$bytes" -gt 1024 ]; then
    printf "%.1fKB" "$(echo "scale=1; $bytes / 1024" | bc)"
  else
    echo "${bytes}B"
  fi
}

# Check required commands
check_dependencies() {
  local missing=()
  local optional_missing=()

  # Required commands
  for cmd in zip unzip git bc; do
    if ! command -v "$cmd" &>/dev/null; then
      missing+=("$cmd")
    fi
  done

  # Optional commands (warn only)
  for cmd in curl pigz pzstd; do
    if ! command -v "$cmd" &>/dev/null; then
      optional_missing+=("$cmd")
    fi
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    die "Missing required commands: ${missing[*]}. Install with: brew install ${missing[*]}" 1
  fi

  if [[ ${#optional_missing[@]} -gt 0 ]] && [[ "$VERBOSE" == "true" ]]; then
    log_warn "Optional commands not found (for better performance): ${optional_missing[*]}"
  fi
}

# Validate numeric argument
validate_numeric() {
  local name="$1"
  local value="$2"
  local min="${3:-0}"
  local max="${4:-999999}"

  if [[ ! "$value" =~ ^[0-9]+$ ]]; then
    die "--$name must be a positive integer, got: $value" 1
  fi

  if [[ "$value" -lt "$min" ]] || [[ "$value" -gt "$max" ]]; then
    die "--$name must be between $min and $max, got: $value" 1
  fi
}

# Validate directory exists or can be created
validate_directory() {
  local dir="$1"
  if [[ -e "$dir" ]] && [[ ! -d "$dir" ]]; then
    die "Path exists but is not a directory: $dir" 1
  fi
}

# Progress bar helper
show_progress() {
  local current=$1
  local total=$2
  local width=40
  local percent=$((current * 100 / total))
  local filled=$((current * width / total))
  local empty=$((width - filled))

  printf "\r  [${GREEN}"
  printf "%${filled}s" | tr ' ' '█'
  printf "${NC}"
  printf "%${empty}s" | tr ' ' '░'
  printf "] %3d%% (%d/%d)" "$percent" "$current" "$total"
}

# Spinner for long operations
spinner() {
  local pid=$1
  local delay=0.1
  local spinstr='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'
  while ps -p "$pid" &>/dev/null; do
    for (( i=0; i<${#spinstr}; i++ )); do
      printf "\r  ${CYAN}${spinstr:$i:1}${NC} "
      sleep $delay
    done
  done
  printf "\r    \r"
}

# Calculate directory size quickly
dir_size() {
  local dir="$1"
  if [[ -d "$dir" ]]; then
    du -sk "$dir" 2>/dev/null | cut -f1 || echo "0"
  else
    echo "0"
  fi
}

# Generate archive manifest
generate_manifest() {
  local target="$1"
  local manifest="${target%.zip}.manifest.json"

  log "Generating manifest..."

  local file_count
  file_count=$(unzip -l "$target" 2>/dev/null | tail -1 | awk '{print $2}')
  local size
  size=$(stat -f%z "$target" 2>/dev/null || stat -c%s "$target" 2>/dev/null)
  local checksum
  checksum=$(shasum -a 256 "$target" | cut -d' ' -f1)

  # Get git info if available
  local git_branch git_commit git_author
  git_branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
  git_commit=$(git rev-parse --short HEAD 2>/dev/null || echo "unknown")
  git_author=$(git log -1 --format='%an' 2>/dev/null || echo "unknown")

  cat > "$manifest" << EOF
{
  "name": "$(basename "$target")",
  "version": "2.0.0",
  "created": "$(date -u +"%Y-%m-%dT%H:%M:%SZ")",
  "platform": "prismatic-platform",
  "generator": "pack-sources.sh (mycelial-evolved)",
  "stats": {
    "file_count": $file_count,
    "size_bytes": $size,
    "size_human": "$(human_size "$size")",
    "checksum_sha256": "$checksum"
  },
  "git": {
    "branch": "$git_branch",
    "commit": "$git_commit",
    "author": "$git_author",
    "depth": $GIT_DEPTH
  },
  "options": {
    "include_git": $INCLUDE_GIT,
    "include_archives": $INCLUDE_ARCHIVES,
    "include_docs": $INCLUDE_DOCS,
    "git_depth": $GIT_DEPTH,
    "fast_mode": $FAST_MODE
  },
  "mycelial_evolution": {
    "garden": $INCLUDE_GARDEN,
    "session_context": $INCLUDE_SESSION,
    "mycelial_patterns": $INCLUDE_MYCELIAL,
    "osint_sources": $INCLUDE_OSINT,
    "focus_mode": "${FOCUS_MODE:-null}"
  },
  "contents": {
    "source_code": ["apps/*/lib", "apps/*/test", "config/"],
    "ai_context": ["CLAUDE.md", "AGENTS.md", ".aiad/", ".claude/"],
    "infrastructure": [".github/", ".gitlab/", "Dockerfile*", "fly.toml"],
    "mycelial": ["session-context/", "fragments/", "protocols/"]
  },
  "ai_compatibility": {
    "chatgpt": true,
    "claude": true,
    "gemini": true,
    "target_size_mb": $MAX_SIZE_MB
  }
}
EOF

  log_success "Manifest saved: $(basename "$manifest")"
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
      if [[ -z "${2:-}" ]] || [[ "$2" =~ ^- ]]; then
        die "--depth requires a numeric argument" 1
      fi
      validate_numeric "depth" "$2" 1 100000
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
    --upload)
      UPLOAD_CHATGPT=true
      shift
      ;;
    --list)
      SHOW_CONTENTS=true
      shift
      ;;
    --output-dir)
      if [[ -z "${2:-}" ]] || [[ "$2" =~ ^- ]]; then
        die "--output-dir requires a directory path" 1
      fi
      validate_directory "$2"
      OUTPUT_DIR="$2"
      shift 2
      ;;
    --parallel)
      if [[ -z "${2:-}" ]] || [[ "$2" =~ ^- ]]; then
        die "--parallel requires a positive integer" 1
      fi
      validate_numeric "parallel" "$2" 1 64
      PARALLEL_JOBS="$2"
      shift 2
      ;;
    --manifest)
      GENERATE_MANIFEST=true
      shift
      ;;
    --split)
      SPLIT_ARCHIVE=true
      shift
      ;;
    --split-size)
      if [[ -z "${2:-}" ]] || [[ "$2" =~ ^- ]]; then
        die "--split-size requires a positive integer (MB)" 1
      fi
      validate_numeric "split-size" "$2" 10 10000
      SPLIT_SIZE_MB="$2"
      SPLIT_ARCHIVE=true
      shift 2
      ;;
    --estimate)
      ESTIMATE_ONLY=true
      shift
      ;;
    --compress)
      if [[ -z "${2:-}" ]] || [[ "$2" =~ ^- ]]; then
        die "--compress requires a value 0-9" 1
      fi
      validate_numeric "compress" "$2" 0 9
      COMPRESSION_LEVEL="$2"
      shift 2
      ;;
    --garden)
      INCLUDE_GARDEN=true
      shift
      ;;
    --session)
      INCLUDE_SESSION=true
      shift
      ;;
    --no-session)
      INCLUDE_SESSION=false
      shift
      ;;
    --mycelial)
      INCLUDE_MYCELIAL=true
      shift
      ;;
    --osint)
      INCLUDE_OSINT=true
      shift
      ;;
    --focus)
      if [[ -z "${2:-}" ]] || [[ "$2" =~ ^- ]]; then
        die "--focus requires a mode: source, docs, agents, osint, architecture" 1
      fi
      case "$2" in
        source|docs|agents|osint|architecture)
          FOCUS_MODE="$2"
          ;;
        *)
          die "--focus mode must be one of: source, docs, agents, osint, architecture" 1
          ;;
      esac
      shift 2
      ;;
    -h|--help)
      show_help
      ;;
    --version)
      echo "pack-sources.sh version $PACK_SOURCES_VERSION"
      exit 0
      ;;
    *)
      die "Unknown option: $1. Use --help for usage information." 1
      ;;
  esac
done

# ─────────────────────────────────────────────────────────────────────────────
# Setup
# ─────────────────────────────────────────────────────────────────────────────

# Check dependencies first
check_dependencies

# Validate upload requirements
if $UPLOAD_CHATGPT && [[ -z "${OPENAI_API_KEY:-}" ]]; then
  log_error "OPENAI_API_KEY environment variable required for --upload"
  echo "Set it with: export OPENAI_API_KEY='your-key'"
  exit 1
fi

# Create output directory if needed
if [[ "$OUTPUT_DIR" != "." ]] && [[ ! -d "$OUTPUT_DIR" ]]; then
  mkdir -p "$OUTPUT_DIR" || {
    log_error "Cannot create output directory: $OUTPUT_DIR"
    exit 1
  }
fi

# Determine output filename
if $FAST_MODE; then
  TARGET="${OUTPUT_DIR}/prismatic-platform-fast-${TIMESTAMP}.zip"
elif ! $INCLUDE_GIT; then
  TARGET="${OUTPUT_DIR}/prismatic-platform-src-${TIMESTAMP}.zip"
else
  TARGET="${OUTPUT_DIR}/prismatic-platform-full-${TIMESTAMP}.zip"
fi

TEMP_DIR=$(mktemp -d)
cleanup() {
  rm -rf "$TEMP_DIR"
}
trap cleanup EXIT INT TERM

# ─────────────────────────────────────────────────────────────────────────────
# Display configuration
# ─────────────────────────────────────────────────────────────────────────────

log_header "Prismatic Platform Source Packer"

echo -e "${BOLD}Configuration:${NC}"
echo -e "  Output:     ${CYAN}$(basename "$TARGET")${NC}"
if [[ "$OUTPUT_DIR" != "." ]]; then
  echo -e "  Directory:  ${CYAN}$OUTPUT_DIR${NC}"
fi
echo -e "  Git:        $($INCLUDE_GIT && echo -e "${GREEN}yes${NC} ($GIT_DEPTH commits)" || echo -e "${YELLOW}no${NC}")"
echo -e "  Archives:   $($INCLUDE_ARCHIVES && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Docs:       $($INCLUDE_DOCS && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Fast mode:  $($FAST_MODE && echo -e "${GREEN}yes${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Upload:     $($UPLOAD_CHATGPT && echo -e "${GREEN}ChatGPT API${NC}" || echo -e "${YELLOW}no${NC}")"
echo -e "  Parallel:   ${CYAN}$PARALLEL_JOBS${NC} jobs"
echo -e "  Compress:   ${CYAN}level $COMPRESSION_LEVEL${NC}"
$GENERATE_MANIFEST && echo -e "  Manifest:   ${GREEN}yes${NC}"
$SPLIT_ARCHIVE && echo -e "  Split:      ${GREEN}${SPLIT_SIZE_MB}MB${NC} parts"

echo -e "\n${BOLD}Mycelial Evolution:${NC}"
echo -e "  Garden:     $($INCLUDE_GARDEN && echo -e "${GREEN}yes${NC} (22 legacy repos)" || echo -e "${YELLOW}no${NC}")"
echo -e "  Session:    $($INCLUDE_SESSION && echo -e "${GREEN}yes${NC} (real-time context)" || echo -e "${YELLOW}no${NC}")"
echo -e "  Mycelial:   $($INCLUDE_MYCELIAL && echo -e "${GREEN}yes${NC} (network patterns)" || echo -e "${YELLOW}no${NC}")"
echo -e "  OSINT:      $($INCLUDE_OSINT && echo -e "${GREEN}yes${NC} (adapters + sources)" || echo -e "${YELLOW}no${NC}")"
[[ -n "$FOCUS_MODE" ]] && echo -e "  Focus:      ${CYAN}$FOCUS_MODE${NC}"
echo ""

# Estimate mode - calculate sizes without creating archive
if $ESTIMATE_ONLY; then
  log_header "Size Estimation"

  log "Calculating directory sizes..."

  # Calculate each category
  declare -A CATEGORY_SIZES
  TOTAL_EST=0

  for category in "apps" "config" ".aiad" ".claude" "docs" "scripts" "test"; do
    if [[ -d "$category" ]]; then
      size=$(dir_size "$category")
      CATEGORY_SIZES["$category"]=$size
      TOTAL_EST=$((TOTAL_EST + size))
      echo -e "  ${CYAN}$category/${NC}: $(human_size $((size * 1024)))"
    fi
  done

  echo ""
  echo -e "${BOLD}Estimated uncompressed:${NC} $(human_size $((TOTAL_EST * 1024)))"
  echo -e "${BOLD}Estimated compressed:${NC}   ~$(human_size $((TOTAL_EST * 1024 * 35 / 100))) (35% compression)"

  EST_COMPRESSED_MB=$((TOTAL_EST * 35 / 100 / 1024))
  if [ "$EST_COMPRESSED_MB" -gt "$MAX_SIZE_MB" ]; then
    log_warn "Archive may exceed ${MAX_SIZE_MB}MB limit. Consider --fast or --no-git"
  else
    log_success "Within ${MAX_SIZE_MB}MB limit"
  fi
  exit 0
fi

if $DRY_RUN; then
  log_warn "DRY RUN - no archive will be created"
  echo ""
fi

# ─────────────────────────────────────────────────────────────────────────────
# Prepare git history
# ─────────────────────────────────────────────────────────────────────────────

if $INCLUDE_GIT && ! $DRY_RUN; then
  log "Creating shallow git clone (last $GIT_DEPTH commits)..."

  if ! git rev-parse --git-dir &>/dev/null; then
    log_error "Not in a git repository"
    exit 1
  fi

  if $VERBOSE; then
    git clone --depth "$GIT_DEPTH" --single-branch "file://$PROJECT_ROOT" "$TEMP_DIR/repo"
  else
    if ! git clone --depth "$GIT_DEPTH" --single-branch "file://$PROJECT_ROOT" "$TEMP_DIR/repo" 2>/dev/null; then
      log_error "Failed to clone git repository"
      exit 1
    fi
  fi

  log "Optimizing git objects..."
  pushd "$TEMP_DIR/repo" > /dev/null
  git gc --aggressive --prune=now 2>/dev/null || true
  popd > /dev/null

  GIT_SIZE=$(du -sk "$TEMP_DIR/repo/.git" 2>/dev/null | cut -f1 || echo "0")
  log_success "Git prepared ($(human_size $((GIT_SIZE * 1024))))"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Build file lists
# ─────────────────────────────────────────────────────────────────────────────

log "Building file list..."

# Core AI context files (always included - CRITICAL for AI understanding)
CORE_FILES=(
  # Primary AI instructions
  "CLAUDE.md"
  "AGENTS.md"
  "README.md"
  # Build system
  "mix.exs"
  "mix.lock"
  "justfile"
  "Makefile"
  # Version management
  ".tool-versions"
  ".nvmrc"
  ".ruby-version"
  ".python-version"
  # Code quality
  ".credo.exs"
  ".formatter.exs"
  ".dialyzer_ignore.exs"
  ".doctor.exs"
  # Editor config
  ".editorconfig"
  # Git config
  ".gitignore"
  ".gitattributes"
)

# Configuration (COMPLETE - all config files)
CONFIG_DIRS=(
  "config/"
)

# Source code (COMPREHENSIVE - all code artifacts)
SOURCE_PATTERNS=(
  "apps/*/mix.exs"
  "apps/*/lib"
  "apps/*/test"
  "apps/*/priv"
  "apps/*/support"
  "apps/*/native"
  "apps/*/assets"
  "apps/*/CLAUDE.md"
  "apps/*/README.md"
  "apps/*/.formatter.exs"
  "apps/*/.credo.exs"
)

# AIAD ecosystem (critical for AI understanding - FULL)
AIAD_DIRS=(
  ".aiad/"
)

# Claude-specific (COMPLETE ecosystem)
CLAUDE_DIRS=(
  ".claude/agents"
  ".claude/commands"
  ".claude/workflows"
  ".claude/protocols"
  ".claude/session-context"
  ".claude/reports"
  ".claude/fragments"
  ".claude/mcp"
  ".claude/prompts"
  ".claude/templates"
  ".claude/todos"
  ".claude/quality-debt-eliminations"
  ".claude/scripts"
)

# Documentation (FULL docs for context)
DOC_DIRS=(
  ".claude/documentation"
  ".claude/docs"
  "docs/"
  "guides/"
)

# Infrastructure (COMPLETE DevOps context)
INFRA_FILES=(
  ".github/"
  ".gitlab/"
  ".gitlab-ci*.yml"
  "docker-compose*.yml"
  "Dockerfile*"
  "fly.toml"
  "fly.*.toml"
  ".dockerignore"
  "nginx*.conf"
  "Procfile"
  "runtime.txt"
  "elixir_buildpack.config"
  "phoenix_static_buildpack.config"
)

# Scripts (COMPREHENSIVE automation)
SCRIPT_DIRS=(
  "scripts/"
  "priv/"
  "rel/"
  "bin/"
  ".githooks/"
)

# Test support (CRITICAL for understanding test patterns)
TEST_SUPPORT=(
  "test/"
)

# Additional valuable files
EXTRA_FILES=(
  # Zed integration
  ".zed/"
  # VS Code settings
  ".vscode/"
  # Livebook notebooks
  "*.livemd"
  "livebooks/"
  # Database schemas
  "*.sql"
  "migrations/"
  # API specs
  "openapi*.yaml"
  "openapi*.json"
  "swagger*.yaml"
  "swagger*.json"
  # Proto definitions
  "*.proto"
  "protos/"
)

# ═══════════════════════════════════════════════════════════════════════════════
# MYCELIAL EVOLUTION: Garden, Session, OSINT, and Mycelial Network Patterns
# ═══════════════════════════════════════════════════════════════════════════════

# Garden legacy repositories (22 repos of cultivatable knowledge)
GARDEN_DIRS=(
  "garden/"
  ".aiad/guides/GARDEN-MASTER-INTEGRATION-GUIDE.md"
  ".aiad/philosophy/GARDENING-PHILOSOPHY.md"
  ".aiad/patterns/garden-patterns.library.md"
  ".aiad/knowledge/garden-knowledge-base.kb.md"
)

# Session context (real-time platform state)
SESSION_DIRS=(
  ".claude/session-context/"
  ".claude/LATEST_SESSION.md"
)

# Mycelial network patterns
MYCELIAL_DIRS=(
  ".aiad/agents/"
  ".aiad/commands/"
  ".aiad/pipelines/"
  ".aiad/policies/"
  ".aiad/adapters/"
  ".claude/fragments/"
  ".claude/protocols/"
)

# OSINT sources and adapters
OSINT_DIRS=(
  "apps/prismatic_osint_sources/lib/prismatic_osint_sources/adapters/"
  "apps/prismatic_osint_core/lib/"
  ".claude/documentation/OSINT*.md"
  ".aiad/guides/*osint*.md"
)

# Build exclusion list (COMPREHENSIVE - exclude all build artifacts)
EXCLUDES=(
  # Build artifacts
  -x "*/_build/*"
  -x "*/deps/*"
  -x "*/node_modules/*"
  -x "*/.fetch/*"
  # Compiled files
  -x "*.beam"
  -x "*.ez"
  -x "*.plt"
  -x "*.o"
  -x "*.a"
  -x "*.so"
  -x "*.dylib"
  # Caches
  -x ".elixir_ls/*"
  -x ".lexical/*"
  -x "*/.cache/*"
  -x "*/__pycache__/*"
  -x "*.pyc"
  -x ".pytest_cache/*"
  -x ".rspec/*"
  # Large data files
  -x "*.duckdb"
  -x "*.duckdb.wal"
  -x "*.sqlite"
  -x "*.sqlite3"
  -x "*.db"
  -x ".claude/prismatic-knowledge.duckdb"
  # Temporary files
  -x "*.dump"
  -x "*.log"
  -x "*/tmp/*"
  -x "*.tmp"
  -x "*.temp"
  -x "*.swp"
  -x "*~"
  -x ".#*"
  # OS files
  -x "*.DS_Store"
  -x "Thumbs.db"
  # Git (handled separately)
  -x ".git/*"
  # Backups
  -x ".claude/backups/*"
  -x "*.bak"
  -x "*.backup"
  # Coverage and test artifacts
  -x "cover/*"
  -x "coverage/*"
  -x ".coverage"
  -x "htmlcov/*"
  # Secrets (safety)
  -x "*.pem"
  -x "*.key"
  -x ".env.local"
  -x ".env.*.local"
  -x "secrets/*"
  -x "credentials/*"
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

# Add all directories and patterns (COMPREHENSIVE inclusion)
for d in "${CONFIG_DIRS[@]}" "${SOURCE_PATTERNS[@]}" "${AIAD_DIRS[@]}" "${CLAUDE_DIRS[@]}" "${SCRIPT_DIRS[@]}" "${INFRA_FILES[@]}" "${TEST_SUPPORT[@]}" "${EXTRA_FILES[@]}"; do
  INCLUDE_LIST+=("$d")
done

# Add docs if enabled
if $INCLUDE_DOCS; then
  for d in "${DOC_DIRS[@]}"; do
    INCLUDE_LIST+=("$d")
  done
fi

# ═══════════════════════════════════════════════════════════════════════════════
# MYCELIAL EVOLUTION: Add enhanced knowledge sources
# ═══════════════════════════════════════════════════════════════════════════════

# Add Garden repositories if enabled
if $INCLUDE_GARDEN; then
  for d in "${GARDEN_DIRS[@]}"; do
    INCLUDE_LIST+=("$d")
  done
fi

# Add session context if enabled (default: on)
if $INCLUDE_SESSION; then
  for d in "${SESSION_DIRS[@]}"; do
    INCLUDE_LIST+=("$d")
  done
fi

# Add mycelial network patterns if enabled
if $INCLUDE_MYCELIAL; then
  for d in "${MYCELIAL_DIRS[@]}"; do
    INCLUDE_LIST+=("$d")
  done
fi

# Add OSINT sources if enabled
if $INCLUDE_OSINT; then
  for d in "${OSINT_DIRS[@]}"; do
    INCLUDE_LIST+=("$d")
  done
fi

# Handle focus modes
if [[ -n "$FOCUS_MODE" ]]; then
  case "$FOCUS_MODE" in
    source)
      log "Focus: Source code only"
      INCLUDE_LIST=("${CORE_FILES[@]}" "${CONFIG_DIRS[@]}" "${SOURCE_PATTERNS[@]}")
      ;;
    docs)
      log "Focus: Documentation only"
      INCLUDE_LIST=("${CORE_FILES[@]}" "${DOC_DIRS[@]}" ".aiad/")
      ;;
    agents)
      log "Focus: Agent ecosystem"
      INCLUDE_LIST=("${CORE_FILES[@]}" ".aiad/" ".claude/agents" ".claude/commands" ".claude/workflows")
      ;;
    osint)
      log "Focus: OSINT intelligence"
      INCLUDE_LIST=("${CORE_FILES[@]}" "apps/prismatic_osint_*/" ".aiad/guides/*osint*")
      ;;
    architecture)
      log "Focus: Architecture documentation"
      INCLUDE_LIST=("${CORE_FILES[@]}" "docs/architecture/" ".aiad/" "apps/*/CLAUDE.md")
      ;;
  esac
fi

# Display what we're including (verbose mode)
if $VERBOSE; then
  log "Including categories:"
  echo -e "  ${CYAN}Core files:${NC} ${#CORE_FILES[@]} items"
  echo -e "  ${CYAN}Config:${NC} ${#CONFIG_DIRS[@]} dirs"
  echo -e "  ${CYAN}Source:${NC} ${#SOURCE_PATTERNS[@]} patterns"
  echo -e "  ${CYAN}AIAD:${NC} ${#AIAD_DIRS[@]} dirs"
  echo -e "  ${CYAN}Claude:${NC} ${#CLAUDE_DIRS[@]} dirs"
  echo -e "  ${CYAN}Infra:${NC} ${#INFRA_FILES[@]} patterns"
  echo -e "  ${CYAN}Scripts:${NC} ${#SCRIPT_DIRS[@]} dirs"
  echo -e "  ${CYAN}Tests:${NC} ${#TEST_SUPPORT[@]} dirs"
  echo -e "  ${CYAN}Extra:${NC} ${#EXTRA_FILES[@]} patterns"
  $INCLUDE_DOCS && echo -e "  ${CYAN}Docs:${NC} ${#DOC_DIRS[@]} dirs"
  echo ""
fi

# Create zip with progress indicator
log "Creating archive..."
START_TIME=$(date +%s)

# Use a temp file list for better handling
FILE_LIST="$TEMP_DIR/files.txt"
: > "$FILE_LIST"

# Collect existing files/dirs
for item in "${INCLUDE_LIST[@]}"; do
  # Handle glob patterns
  if [[ "$item" == *"*"* ]]; then
    # shellcheck disable=SC2086
    for expanded in $item; do
      [ -e "$expanded" ] && echo "$expanded" >> "$FILE_LIST"
    done
  elif [ -e "$item" ]; then
    echo "$item" >> "$FILE_LIST"
  fi
done

FILE_COUNT_ESTIMATE=$(wc -l < "$FILE_LIST" | tr -d ' ')
log "Found $FILE_COUNT_ESTIMATE top-level items to pack..."

if $VERBOSE; then
  zip -r -9 "$TARGET" -@ < "$FILE_LIST" "${EXCLUDES[@]}" 2>&1 | \
    grep -v "zip warning: name not matched" | \
    while IFS= read -r line; do
      echo -e "  ${CYAN}+${NC} $line"
    done
else
  zip -r -9 "$TARGET" -@ < "$FILE_LIST" "${EXCLUDES[@]}" 2>/dev/null || {
    log_error "Failed to create zip archive"
    exit 1
  }
fi

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))
log_success "Source files packed in ${DURATION}s"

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

FINAL_SIZE=$(stat -f%z "$TARGET" 2>/dev/null || stat -c%s "$TARGET" 2>/dev/null || echo "0")
FINAL_SIZE_MB=$((FINAL_SIZE / 1024 / 1024))
FILE_COUNT=$(unzip -l "$TARGET" 2>/dev/null | tail -1 | awk '{print $2}' || echo "0")

log_header "Archive Complete"

echo -e "${BOLD}Result:${NC}"
echo -e "  File:       ${CYAN}$(basename "$TARGET")${NC}"
echo -e "  Path:       ${CYAN}$(realpath "$TARGET")${NC}"
echo -e "  Size:       ${BOLD}$(human_size "$FINAL_SIZE")${NC} / ${MAX_SIZE_MB}MB limit"
echo -e "  Files:      ${FILE_COUNT} files"
echo -e "  Git:        $($INCLUDE_GIT && echo "$GIT_DEPTH commits" || echo "excluded")"
echo ""

# Show contents if requested
if $SHOW_CONTENTS; then
  log_header "Archive Contents (Top 50)"
  unzip -l "$TARGET" 2>/dev/null | head -55 | tail -50
  echo ""
  echo -e "  ${CYAN}... use 'unzip -l $TARGET' for full listing${NC}"
  echo ""
fi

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

# ─────────────────────────────────────────────────────────────────────────────
# ChatGPT API Upload
# ─────────────────────────────────────────────────────────────────────────────

if $UPLOAD_CHATGPT; then
  log_header "Uploading to ChatGPT API"

  # Check file size limit (512MB for ChatGPT files API)
  if [ "$FINAL_SIZE_MB" -gt 512 ]; then
    log_error "File too large for ChatGPT API (max 512MB)"
    exit 1
  fi

  log "Uploading $(human_size "$FINAL_SIZE") to OpenAI Files API..."

  UPLOAD_RESPONSE=$(curl -s -X POST "https://api.openai.com/v1/files" \
    -H "Authorization: Bearer ${OPENAI_API_KEY}" \
    -F "purpose=assistants" \
    -F "file=@${TARGET}" 2>&1)

  # Check if upload was successful
  if echo "$UPLOAD_RESPONSE" | grep -q '"id"'; then
    FILE_ID=$(echo "$UPLOAD_RESPONSE" | grep -o '"id": "[^"]*"' | cut -d'"' -f4)
    FILE_BYTES=$(echo "$UPLOAD_RESPONSE" | grep -o '"bytes": [0-9]*' | cut -d' ' -f2)
    FILE_STATUS=$(echo "$UPLOAD_RESPONSE" | grep -o '"status": "[^"]*"' | cut -d'"' -f4)

    log_success "Upload successful!"
    echo ""
    echo -e "${BOLD}OpenAI File Details:${NC}"
    echo -e "  File ID:    ${GREEN}$FILE_ID${NC}"
    echo -e "  Size:       $(human_size "${FILE_BYTES:-0}")"
    echo -e "  Status:     ${FILE_STATUS:-uploaded}"
    echo ""
    echo -e "${BOLD}Usage:${NC}"
    echo -e "  1. Go to ChatGPT and create/open a conversation"
    echo -e "  2. Use the file ID with the Assistants API, or"
    echo -e "  3. Reference in Code Interpreter: ${CYAN}$FILE_ID${NC}"
    echo ""

    # Save file ID for later use
    echo "$FILE_ID" > "${TARGET%.zip}.file_id"
    log "File ID saved to: ${TARGET%.zip}.file_id"
  else
    ERROR_MSG=$(echo "$UPLOAD_RESPONSE" | grep -o '"message": "[^"]*"' | cut -d'"' -f4 || echo "Unknown error")
    log_error "Upload failed: $ERROR_MSG"
    if $VERBOSE; then
      echo "Full response: $UPLOAD_RESPONSE"
    fi
    exit 1
  fi
fi

# ─────────────────────────────────────────────────────────────────────────────
# Success Summary
# ─────────────────────────────────────────────────────────────────────────────

TOTAL_TIME=$(($(date +%s) - START_TIME))

# Success message with usage hint
if [ "$FINAL_SIZE_MB" -lt 100 ]; then
  echo -e "${GREEN}${BOLD}✓ Compact archive ready!${NC} (${TOTAL_TIME}s)"
elif [ "$FINAL_SIZE_MB" -lt 300 ]; then
  echo -e "${GREEN}${BOLD}✓ Balanced archive ready!${NC} (${TOTAL_TIME}s)"
else
  echo -e "${YELLOW}${BOLD}✓ Full archive ready${NC} (large, may need --fast for some AI tools) (${TOTAL_TIME}s)"
fi

echo ""
echo -e "${BOLD}Next steps:${NC}"
if ! $UPLOAD_CHATGPT; then
  echo -e "  • Upload to ChatGPT: ${CYAN}$0 --upload${NC}"
fi
echo -e "  • View contents:     ${CYAN}unzip -l $(basename "$TARGET")${NC}"
echo -e "  • Extract:           ${CYAN}unzip $(basename "$TARGET")${NC}"
echo ""
echo -e "Upload to: ${CYAN}ChatGPT, Claude, or any AI assistant${NC}"
echo -e "The archive contains full context for AI code analysis."

# ─────────────────────────────────────────────────────────────────────────────
# Generate manifest
# ─────────────────────────────────────────────────────────────────────────────

if $GENERATE_MANIFEST; then
  generate_manifest "$TARGET"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Split archive if requested
# ─────────────────────────────────────────────────────────────────────────────

if $SPLIT_ARCHIVE && [ "$FINAL_SIZE_MB" -gt "$SPLIT_SIZE_MB" ]; then
  log_header "Splitting Archive"

  SPLIT_DIR="${TARGET%.zip}-parts"
  mkdir -p "$SPLIT_DIR"

  log "Splitting into ${SPLIT_SIZE_MB}MB parts..."

  # Split using built-in split command
  SPLIT_SIZE_BYTES=$((SPLIT_SIZE_MB * 1024 * 1024))
  split -b "$SPLIT_SIZE_BYTES" "$TARGET" "${SPLIT_DIR}/part-"

  # Rename to .zip.001, .zip.002, etc.
  PART_NUM=1
  for part in "${SPLIT_DIR}"/part-*; do
    PART_NAME=$(printf "prismatic-platform-%03d.zip" "$PART_NUM")
    mv "$part" "${SPLIT_DIR}/${PART_NAME}"
    PART_NUM=$((PART_NUM + 1))
  done

  TOTAL_PARTS=$((PART_NUM - 1))

  # Generate reassembly script
  cat > "${SPLIT_DIR}/reassemble.sh" << 'REASSEMBLE_EOF'
#!/bin/bash
# Reassemble split archive
cat prismatic-platform-*.zip > prismatic-platform-complete.zip
echo "Reassembled to: prismatic-platform-complete.zip"
echo "Verify with: unzip -t prismatic-platform-complete.zip"
REASSEMBLE_EOF
  chmod +x "${SPLIT_DIR}/reassemble.sh"

  log_success "Split into $TOTAL_PARTS parts in $SPLIT_DIR/"
  echo ""
  echo -e "${BOLD}Parts created:${NC}"
  ls -lh "${SPLIT_DIR}"/*.zip 2>/dev/null | while read -r line; do
    echo "  $line"
  done
  echo ""
  echo -e "To reassemble: ${CYAN}cd $SPLIT_DIR && ./reassemble.sh${NC}"
fi

# ─────────────────────────────────────────────────────────────────────────────
# Statistics summary
# ─────────────────────────────────────────────────────────────────────────────

if $VERBOSE; then
  log_header "Archive Statistics"

  # Count files by extension
  echo -e "${BOLD}Files by type:${NC}"
  unzip -l "$TARGET" 2>/dev/null | grep -E '\.(ex|exs)$' | wc -l | xargs printf "  Elixir:     %d files\n"
  unzip -l "$TARGET" 2>/dev/null | grep -E '\.md$' | wc -l | xargs printf "  Markdown:   %d files\n"
  unzip -l "$TARGET" 2>/dev/null | grep -E '\.(json|yaml|yml|toml)$' | wc -l | xargs printf "  Config:     %d files\n"
  unzip -l "$TARGET" 2>/dev/null | grep -E '\.(sh|bash)$' | wc -l | xargs printf "  Scripts:    %d files\n"
  echo ""

  # Largest directories
  echo -e "${BOLD}Largest directories:${NC}"
  unzip -l "$TARGET" 2>/dev/null | grep -v '^Archive:' | grep -v '^ ------' | grep -v '^  Length' | \
    awk '{print $4}' | cut -d'/' -f1-2 | sort | uniq -c | sort -rn | head -10 | \
    while read -r count dir; do
      printf "  %-40s %d files\n" "$dir" "$count"
    done
fi
