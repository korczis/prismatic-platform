#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# 📚 Prismatic Platform - Common Shell Library
# ═══════════════════════════════════════════════════════════════════════════════
#
# Shared functions for all Prismatic shell scripts.
# Source this file at the beginning of any script:
#   source "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

# Strict mode - fail fast
set -Eeuo pipefail

# ─────────────────────────────────────────────────────────────────────────────
# Constants
# ─────────────────────────────────────────────────────────────────────────────

# Get script directory and project root
COMMON_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPTS_DIR="$(cd "${COMMON_LIB_DIR}/.." && pwd)"
PROJECT_ROOT="${PROJECT_ROOT:-$(cd "${SCRIPTS_DIR}/.." && pwd)}"

# Version
COMMON_LIB_VERSION="2.0.0"

# ─────────────────────────────────────────────────────────────────────────────
# Color Support
# ─────────────────────────────────────────────────────────────────────────────

# Detect color support and set variables
setup_colors() {
  if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]] && [[ "${TERM:-}" != "dumb" ]]; then
    RED='\033[0;31m'
    GREEN='\033[0;32m'
    YELLOW='\033[1;33m'
    BLUE='\033[0;34m'
    CYAN='\033[0;36m'
    MAGENTA='\033[0;35m'
    BOLD='\033[1m'
    DIM='\033[2m'
    NC='\033[0m'  # No Color / Reset
  else
    RED=''
    GREEN=''
    YELLOW=''
    BLUE=''
    CYAN=''
    MAGENTA=''
    BOLD=''
    DIM=''
    NC=''
  fi
}

# Initialize colors by default
setup_colors

# ─────────────────────────────────────────────────────────────────────────────
# Logging Functions
# ─────────────────────────────────────────────────────────────────────────────

# Standard log message
log() {
  echo -e "${CYAN}▸${NC} $1"
}

# Success message with checkmark
log_success() {
  echo -e "${GREEN}✓${NC} $1"
}

# Warning message
log_warn() {
  echo -e "${YELLOW}⚠${NC} $1" >&2
}

# Error message (to stderr)
log_error() {
  echo -e "${RED}✗${NC} $1" >&2
}

# Info message (dimmed)
log_info() {
  echo -e "${BLUE}ℹ${NC} $1"
}

# Debug message (only if DEBUG=1)
log_debug() {
  if [[ "${DEBUG:-0}" == "1" ]]; then
    echo -e "${DIM}[DEBUG]${NC} $1" >&2
  fi
}

# Header with decorative border
log_header() {
  echo ""
  echo -e "${BOLD}${BLUE}═══ $1 ═══${NC}"
  echo ""
}

# Sub-header (smaller)
log_subheader() {
  echo -e "${BOLD}${CYAN}─── $1 ───${NC}"
}

# Step indicator (for multi-step processes)
log_step() {
  local current="$1"
  local total="$2"
  local message="$3"
  echo -e "${YELLOW}[${current}/${total}]${NC} ${message}"
}

# ─────────────────────────────────────────────────────────────────────────────
# Validation Functions
# ─────────────────────────────────────────────────────────────────────────────

# Check if command exists
command_exists() {
  command -v "$1" &>/dev/null
}

# Check required commands and fail if any are missing
require_commands() {
  local missing=()
  for cmd in "$@"; do
    if ! command_exists "$cmd"; then
      missing+=("$cmd")
    fi
  done

  if [[ ${#missing[@]} -gt 0 ]]; then
    log_error "Missing required commands: ${missing[*]}"
    echo "Install with:"
    echo "  macOS: brew install ${missing[*]}"
    echo "  Ubuntu: sudo apt-get install ${missing[*]}"
    return 1
  fi
  return 0
}

# Check if we're in a git repository
require_git_repo() {
  if ! git rev-parse --git-dir &>/dev/null; then
    log_error "Not in a git repository"
    return 1
  fi
  return 0
}

# Check if file exists and is readable
require_file() {
  local file="$1"
  if [[ ! -f "$file" ]]; then
    log_error "Required file not found: $file"
    return 1
  fi
  if [[ ! -r "$file" ]]; then
    log_error "Cannot read file: $file"
    return 1
  fi
  return 0
}

# Check if directory exists
require_dir() {
  local dir="$1"
  if [[ ! -d "$dir" ]]; then
    log_error "Required directory not found: $dir"
    return 1
  fi
  return 0
}

# ─────────────────────────────────────────────────────────────────────────────
# Utility Functions
# ─────────────────────────────────────────────────────────────────────────────

# Convert bytes to human-readable format
human_size() {
  local bytes="${1:-0}"
  if [[ ! "$bytes" =~ ^[0-9]+$ ]]; then
    echo "0B"
    return
  fi

  if (( bytes >= 1073741824 )); then
    printf "%.1fGB" "$(echo "scale=1; $bytes / 1073741824" | bc)"
  elif (( bytes >= 1048576 )); then
    printf "%.1fMB" "$(echo "scale=1; $bytes / 1048576" | bc)"
  elif (( bytes >= 1024 )); then
    printf "%.1fKB" "$(echo "scale=1; $bytes / 1024" | bc)"
  else
    echo "${bytes}B"
  fi
}

# Get directory size in KB
dir_size_kb() {
  local dir="$1"
  if [[ -d "$dir" ]]; then
    du -sk "$dir" 2>/dev/null | cut -f1 || echo "0"
  else
    echo "0"
  fi
}

# Create temp directory with cleanup trap
create_temp_dir() {
  local temp_dir
  temp_dir=$(mktemp -d)

  # Set up cleanup trap if not already set
  if [[ -z "${_COMMON_TEMP_DIRS:-}" ]]; then
    _COMMON_TEMP_DIRS=()
    trap '_cleanup_temp_dirs' EXIT INT TERM
  fi

  _COMMON_TEMP_DIRS+=("$temp_dir")
  echo "$temp_dir"
}

# Cleanup all temp directories
_cleanup_temp_dirs() {
  for dir in "${_COMMON_TEMP_DIRS[@]:-}"; do
    if [[ -d "$dir" ]]; then
      rm -rf "$dir"
    fi
  done
}

# Retry a command with exponential backoff
retry_with_backoff() {
  local max_attempts="${1:-3}"
  local delay="${2:-1}"
  shift 2
  local cmd=("$@")

  local attempt=1
  while (( attempt <= max_attempts )); do
    if "${cmd[@]}"; then
      return 0
    fi

    if (( attempt == max_attempts )); then
      log_error "Command failed after $max_attempts attempts: ${cmd[*]}"
      return 1
    fi

    log_warn "Attempt $attempt failed, retrying in ${delay}s..."
    sleep "$delay"
    delay=$((delay * 2))
    attempt=$((attempt + 1))
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# Git Helpers
# ─────────────────────────────────────────────────────────────────────────────

# Get current git branch
git_current_branch() {
  git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown"
}

# Get short commit hash
git_short_hash() {
  git rev-parse --short HEAD 2>/dev/null || echo "unknown"
}

# Check if working directory is clean
git_is_clean() {
  [[ -z "$(git status --porcelain 2>/dev/null)" ]]
}

# Get number of uncommitted changes
git_uncommitted_count() {
  git status --porcelain 2>/dev/null | wc -l | tr -d ' '
}

# ─────────────────────────────────────────────────────────────────────────────
# Progress Indicators
# ─────────────────────────────────────────────────────────────────────────────

# Show progress bar
show_progress() {
  local current="$1"
  local total="$2"
  local width="${3:-40}"

  local percent=$((current * 100 / total))
  local filled=$((current * width / total))
  local empty=$((width - filled))

  printf "\r  [${GREEN}"
  printf "%${filled}s" | tr ' ' '█'
  printf "${NC}"
  printf "%${empty}s" | tr ' ' '░'
  printf "] %3d%% (%d/%d)" "$percent" "$current" "$total"
}

# Complete progress bar
complete_progress() {
  echo ""  # New line after progress bar
}

# Simple spinner for background operations
# Usage: long_command & spinner $!
spinner() {
  local pid="$1"
  local delay="${2:-0.1}"
  local spinstr='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏'

  while ps -p "$pid" &>/dev/null; do
    for (( i=0; i<${#spinstr}; i++ )); do
      printf "\r  ${CYAN}${spinstr:$i:1}${NC} "
      sleep "$delay"
    done
  done
  printf "\r    \r"
}

# ─────────────────────────────────────────────────────────────────────────────
# Error Handling
# ─────────────────────────────────────────────────────────────────────────────

# Default error handler
_default_error_handler() {
  local exit_code=$?
  local line_no="${1:-unknown}"
  log_error "Script failed at line $line_no with exit code $exit_code"
  exit "$exit_code"
}

# Set up error handler (call this to enable line number tracking)
setup_error_handler() {
  trap '_default_error_handler $LINENO' ERR
}

# ─────────────────────────────────────────────────────────────────────────────
# Elixir/Mix Helpers
# ─────────────────────────────────────────────────────────────────────────────

# Check if mix is available
require_mix() {
  if ! command_exists mix; then
    log_error "Elixir/Mix not installed"
    echo "Install with: brew install elixir"
    return 1
  fi
  return 0
}

# Run mix command with optional environment
run_mix() {
  local env="${MIX_ENV:-dev}"
  MIX_ENV="$env" mix "$@"
}

# Run mix compile with zero warnings. `mix compile.strict`, because a root
# `mix compile --warnings-as-errors --force` exits 0 while a child app prints a
# warning (#2070).
mix_compile_strict() {
  log "Compiling with mix compile.strict..."
  if mix compile.strict --force; then
    log_success "Compilation passed"
    return 0
  else
    log_error "Compilation failed with warnings or errors"
    return 1
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Array Helpers (Bash 3.2+ compatible)
# ─────────────────────────────────────────────────────────────────────────────

# Check if array contains element
array_contains() {
  local needle="$1"
  shift
  local element
  for element in "$@"; do
    if [[ "$element" == "$needle" ]]; then
      return 0
    fi
  done
  return 1
}

# Join array elements with delimiter
array_join() {
  local delimiter="$1"
  shift
  local first="$1"
  shift
  printf '%s' "$first" "${@/#/$delimiter}"
}

# ─────────────────────────────────────────────────────────────────────────────
# File Operations
# ─────────────────────────────────────────────────────────────────────────────

# Backup file with timestamp
backup_file() {
  local file="$1"
  local backup="${file}.backup.$(date +%Y%m%d-%H%M%S)"
  if [[ -f "$file" ]]; then
    cp "$file" "$backup"
    log_info "Backed up: $file -> $backup"
    echo "$backup"
  fi
}

# Safe file write (atomic via temp file)
safe_write() {
  local file="$1"
  local content="$2"
  local temp_file
  temp_file=$(mktemp)

  echo "$content" > "$temp_file"
  mv "$temp_file" "$file"
}

# ─────────────────────────────────────────────────────────────────────────────
# Interactive Helpers
# ─────────────────────────────────────────────────────────────────────────────

# Ask yes/no question (default: no)
confirm() {
  local prompt="${1:-Continue?}"
  local default="${2:-n}"

  local yn_prompt
  if [[ "$default" == "y" ]]; then
    yn_prompt="[Y/n]"
  else
    yn_prompt="[y/N]"
  fi

  read -r -p "$prompt $yn_prompt " response
  response="${response:-$default}"

  [[ "$response" =~ ^[Yy]$ ]]
}

# Ask for input with default value
ask() {
  local prompt="$1"
  local default="${2:-}"
  local result

  if [[ -n "$default" ]]; then
    read -r -p "$prompt [$default]: " result
    echo "${result:-$default}"
  else
    read -r -p "$prompt: " result
    echo "$result"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Timing Helpers
# ─────────────────────────────────────────────────────────────────────────────

# Start timer
timer_start() {
  _TIMER_START=$(date +%s)
}

# Get elapsed time in seconds
timer_elapsed() {
  local start="${_TIMER_START:-$(date +%s)}"
  local now
  now=$(date +%s)
  echo $((now - start))
}

# Format elapsed time as human-readable
timer_elapsed_human() {
  local seconds
  seconds=$(timer_elapsed)

  if (( seconds < 60 )); then
    echo "${seconds}s"
  elif (( seconds < 3600 )); then
    local mins=$((seconds / 60))
    local secs=$((seconds % 60))
    echo "${mins}m ${secs}s"
  else
    local hours=$((seconds / 3600))
    local mins=$(( (seconds % 3600) / 60 ))
    echo "${hours}h ${mins}m"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# Script Initialization
# ─────────────────────────────────────────────────────────────────────────────

# Standard initialization for scripts
init_script() {
  local script_name="${1:-$(basename "$0")}"

  # Set up error handling
  setup_error_handler

  # Ensure we're in project root
  cd "$PROJECT_ROOT"

  # Start timer
  timer_start

  log_debug "Initialized: $script_name (common.sh v${COMMON_LIB_VERSION})"
}

# Standard script completion
finish_script() {
  local exit_code="${1:-0}"
  local message="${2:-Script completed}"

  if [[ "$exit_code" -eq 0 ]]; then
    log_success "$message ($(timer_elapsed_human))"
  else
    log_error "$message ($(timer_elapsed_human))"
  fi

  exit "$exit_code"
}

# ─────────────────────────────────────────────────────────────────────────────
# Argument Parsing Helpers (v2.0)
# ─────────────────────────────────────────────────────────────────────────────

# Standard --help flag detection. Call early in main().
# Usage: check_help_flag "$@" "script-name" "Brief description" "  --flag  Description"
check_help_flag() {
  local args=("$@")
  # Last 3 args are script_name, description, usage_lines
  local n=${#args[@]}
  local usage_extra="${args[$((n-1))]}"
  local description="${args[$((n-2))]}"
  local script_name="${args[$((n-3))]}"

  for arg in "${args[@]:0:$((n-3))}"; do
    if [[ "$arg" == "--help" || "$arg" == "-h" ]]; then
      echo "Usage: $script_name [OPTIONS]"
      echo ""
      echo "$description"
      echo ""
      echo "Options:"
      echo "  -h, --help     Show this help message"
      echo "  --verbose      Enable verbose output"
      echo "  --quiet        Suppress non-essential output"
      if [[ -n "$usage_extra" ]]; then
        echo "$usage_extra"
      fi
      exit 0
    fi
  done
}

# Parse common flags (--verbose, --quiet, --json, --fix)
# Sets global variables: VERBOSE, QUIET, JSON_OUTPUT, AUTO_FIX
parse_common_flags() {
  VERBOSE="${VERBOSE:-0}"
  QUIET="${QUIET:-0}"
  JSON_OUTPUT="${JSON_OUTPUT:-0}"
  AUTO_FIX="${AUTO_FIX:-0}"

  for arg in "$@"; do
    case "$arg" in
      --verbose|-v) VERBOSE=1 ;;
      --quiet|-q) QUIET=1 ;;
      --json) JSON_OUTPUT=1 ;;
      --fix) AUTO_FIX=1 ;;
    esac
  done
}

# ─────────────────────────────────────────────────────────────────────────────
# Safe Directory Operations (v2.0)
# ─────────────────────────────────────────────────────────────────────────────

# Change directory with error handling
safe_cd() {
  local dir="$1"
  local context="${2:-}"
  if ! cd "$dir" 2>/dev/null; then
    if [[ -n "$context" ]]; then
      log_error "Failed to cd to '$dir' ($context)"
    else
      log_error "Failed to cd to '$dir'"
    fi
    return 1
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# JSON Output Helpers (v2.0)
# ─────────────────────────────────────────────────────────────────────────────

# Output a JSON key-value pair (for --json mode)
json_kv() {
  local key="$1"
  local value="$2"
  printf '"%s": "%s"' "$key" "$value"
}

# Output a JSON number
json_num() {
  local key="$1"
  local value="$2"
  printf '"%s": %s' "$key" "$value"
}

# ─────────────────────────────────────────────────────────────────────────────
# Platform Helpers (v2.0)
# ─────────────────────────────────────────────────────────────────────────────

# Detect OS
detect_os() {
  case "$(uname -s)" in
    Darwin) echo "macos" ;;
    Linux)  echo "linux" ;;
    *)      echo "unknown" ;;
  esac
}

# Check if running in CI
is_ci() {
  [[ -n "${CI:-}" || -n "${GITHUB_ACTIONS:-}" || -n "${GITLAB_CI:-}" ]]
}

# Count files matching a pattern (safe for large repos)
count_files() {
  local pattern="$1"
  local dir="${2:-.}"
  find "$dir" -name "$pattern" -type f 2>/dev/null | wc -l | tr -d ' '
}

# ─────────────────────────────────────────────────────────────────────────────
# Colima Helpers (Docker daemon backend — replaces Docker Desktop)
# ─────────────────────────────────────────────────────────────────────────────
#
# WHY: The platform's local Docker backend is Colima, not Docker Desktop. The
# `docker`/`docker-compose` CLI usage everywhere else in the repo is unchanged —
# Colima just runs the daemon Colima exposes via a docker-compatible socket/context.
# These helpers are the single place that knows how to detect/start/report on it,
# so no script hand-rolls Docker-Desktop-specific restart logic (osascript, .app
# paths, etc.) again.

# Print install instructions for Colima + the Docker CLI tooling it needs.
colima_install_hint() {
  case "$(detect_os)" in
    macos)
      echo "  brew install colima docker docker-compose docker-buildx"
      ;;
    linux)
      echo "  Debian/Ubuntu: sudo apt-get install docker.io docker-compose-v2 && brew install colima"
      echo "  Or: see https://github.com/abiosoft/colima#installation"
      ;;
    *)
      echo "  See https://github.com/abiosoft/colima#installation"
      ;;
  esac
}

# True if the colima CLI is installed.
colima_installed() {
  command_exists colima
}

# True if the Colima VM is up (i.e. `colima status` reports Running).
colima_running() {
  colima_installed && colima status >/dev/null 2>&1
}

# Ensure Colima is installed and running, starting it if needed.
# Returns 0 if a docker-compatible daemon should now be reachable, 1 otherwise.
# Never fails the caller's script by itself — callers decide whether a missing
# daemon is fatal (some scripts have a Docker-optional path).
ensure_colima() {
  if ! colima_installed; then
    log_warn "colima not found — required to run the local Docker daemon backend"
    log_info "Install:"
    colima_install_hint
    return 1
  fi

  if colima_running; then
    log_debug "colima already running"
    return 0
  fi

  log_info "Starting Colima (Docker backend)..."
  if colima start; then
    log_success "Colima started"
    return 0
  fi

  log_error "colima start failed — check: colima status / colima start --very-verbose"
  return 1
}

# Fatal variant: ensure_colima but exits the calling script on failure.
require_colima() {
  ensure_colima || {
    log_error "Colima (Docker backend) is not available. Fix the above and retry."
    exit 1
  }
}
