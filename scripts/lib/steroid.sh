#!/usr/bin/env bash
set -euo pipefail
# ═══════════════════════════════════════════════════════════════════════════════
# STEROID CORE LIBRARY v1.0.0
# ═══════════════════════════════════════════════════════════════════════════════
#
# Ultimate performance-enhanced shell library for Prismatic Platform scripts.
# Provides parallel execution, caching, monitoring, and self-healing capabilities.
#
# Source this file in any script to enable STEROID MODE:
#   source "$(dirname "${BASH_SOURCE[0]}")/lib/steroid.sh"
#   steroid_init "script-name" "mission-critical"
#
# Features:
#   - Parallel task execution with job control
#   - Intelligent caching with TTL
#   - Real-time progress dashboards
#   - Performance benchmarking
#   - Resource monitoring (CPU, memory, disk)
#   - Self-healing and retry mechanisms
#   - Notification integration (terminal, sound)
#   - Comprehensive audit logging
#   - Security hardening
#
# Version: 1.0.0
# ═══════════════════════════════════════════════════════════════════════════════

# Source common library first
STEROID_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ -f "$STEROID_LIB_DIR/common.sh" ]]; then
  source "$STEROID_LIB_DIR/common.sh"
fi

# ─────────────────────────────────────────────────────────────────────────────
# STEROID CONFIGURATION
# ─────────────────────────────────────────────────────────────────────────────

STEROID_VERSION="1.0.0"
STEROID_CACHE_DIR="${STEROID_CACHE_DIR:-${PROJECT_ROOT:-.}/.cache/steroid}"
STEROID_LOG_DIR="${STEROID_LOG_DIR:-${PROJECT_ROOT:-.}/.logs/steroid}"
STEROID_AUDIT_FILE="${STEROID_AUDIT_FILE:-$STEROID_LOG_DIR/audit.log}"
STEROID_BENCHMARK_FILE="${STEROID_BENCHMARK_FILE:-$STEROID_LOG_DIR/benchmarks.jsonl}"

# Parallel execution settings
STEROID_MAX_PARALLEL="${STEROID_MAX_PARALLEL:-$(nproc 2>/dev/null || sysctl -n hw.ncpu 2>/dev/null || echo 4)}"
STEROID_JOB_TIMEOUT="${STEROID_JOB_TIMEOUT:-300}"  # 5 minutes default

# Cache settings
STEROID_CACHE_TTL="${STEROID_CACHE_TTL:-3600}"  # 1 hour default
STEROID_CACHE_ENABLED="${STEROID_CACHE_ENABLED:-true}"

# Monitoring settings
STEROID_MONITOR_INTERVAL="${STEROID_MONITOR_INTERVAL:-5}"
STEROID_NOTIFY_ON_COMPLETE="${STEROID_NOTIFY_ON_COMPLETE:-true}"

# Security settings
STEROID_SECURE_MODE="${STEROID_SECURE_MODE:-true}"
STEROID_AUDIT_ENABLED="${STEROID_AUDIT_ENABLED:-true}"

# ─────────────────────────────────────────────────────────────────────────────
# ENHANCED COLOR PALETTE
# ─────────────────────────────────────────────────────────────────────────────

setup_steroid_colors() {
  if [[ -t 1 ]] && [[ "${NO_COLOR:-}" != "1" ]] && [[ "${TERM:-}" != "dumb" ]]; then
    # Standard colors (extended from common.sh)
    S_RED='\033[0;31m'
    S_GREEN='\033[0;32m'
    S_YELLOW='\033[1;33m'
    S_BLUE='\033[0;34m'
    S_CYAN='\033[0;36m'
    S_MAGENTA='\033[0;35m'
    S_WHITE='\033[1;37m'
    S_GRAY='\033[0;90m'

    # Bold variants
    S_BOLD='\033[1m'
    S_DIM='\033[2m'
    S_ITALIC='\033[3m'
    S_UNDERLINE='\033[4m'
    S_BLINK='\033[5m'
    S_REVERSE='\033[7m'

    # Background colors
    S_BG_RED='\033[41m'
    S_BG_GREEN='\033[42m'
    S_BG_YELLOW='\033[43m'
    S_BG_BLUE='\033[44m'
    S_BG_MAGENTA='\033[45m'
    S_BG_CYAN='\033[46m'

    # Reset
    S_NC='\033[0m'

    # Compound styles
    S_SUCCESS="${S_BOLD}${S_GREEN}"
    S_ERROR="${S_BOLD}${S_RED}"
    S_WARNING="${S_BOLD}${S_YELLOW}"
    S_INFO="${S_BOLD}${S_CYAN}"
    S_HIGHLIGHT="${S_BOLD}${S_MAGENTA}"
  else
    S_RED='' S_GREEN='' S_YELLOW='' S_BLUE='' S_CYAN='' S_MAGENTA='' S_WHITE='' S_GRAY=''
    S_BOLD='' S_DIM='' S_ITALIC='' S_UNDERLINE='' S_BLINK='' S_REVERSE=''
    S_BG_RED='' S_BG_GREEN='' S_BG_YELLOW='' S_BG_BLUE='' S_BG_MAGENTA='' S_BG_CYAN=''
    S_NC='' S_SUCCESS='' S_ERROR='' S_WARNING='' S_INFO='' S_HIGHLIGHT=''
  fi
}

setup_steroid_colors

# ─────────────────────────────────────────────────────────────────────────────
# STEROID LOGGING (Enhanced)
# ─────────────────────────────────────────────────────────────────────────────

# Epic header with ASCII art
steroid_header() {
  local title="$1"
  local subtitle="${2:-}"

  echo ""
  echo -e "${S_CYAN}${S_BOLD}"
  echo "  ╔═══════════════════════════════════════════════════════════════════════╗"
  echo "  ║                                                                       ║"
  printf "  ║  %-69s ║\n" "$title"
  if [[ -n "$subtitle" ]]; then
    printf "  ║  ${S_DIM}%-69s${S_BOLD} ║\n" "$subtitle"
  fi
  echo "  ║                                                                       ║"
  echo "  ╚═══════════════════════════════════════════════════════════════════════╝"
  echo -e "${S_NC}"
}

# Section divider
steroid_section() {
  local title="$1"
  echo ""
  echo -e "${S_YELLOW}${S_BOLD}━━━ $title ━━━${S_NC}"
}

# Phase indicator for multi-phase scripts
steroid_phase() {
  local current="$1"
  local total="$2"
  local name="$3"
  local status="${4:-running}"

  local icon
  case "$status" in
    running)  icon="${S_YELLOW}" ;;
    complete) icon="${S_GREEN}" ;;
    failed)   icon="${S_RED}" ;;
    skipped)  icon="${S_GRAY}" ;;
    *)        icon="${S_CYAN}" ;;
  esac

  echo -e "${icon}${S_BOLD}[PHASE ${current}/${total}]${S_NC} ${name}"
}

# Task with spinner (non-blocking)
steroid_task() {
  local message="$1"
  echo -e "${S_CYAN}  ${S_BOLD}>${S_NC} ${message}..."
}

# Task result
steroid_result() {
  local status="$1"
  local message="$2"
  local duration="${3:-}"

  local icon suffix
  case "$status" in
    success|pass|ok)
      icon="${S_GREEN}"
      suffix="${S_NC}"
      ;;
    fail|error)
      icon="${S_RED}"
      suffix="${S_NC}"
      ;;
    warn|warning)
      icon="${S_YELLOW}"
      suffix="${S_NC}"
      ;;
    skip|skipped)
      icon="${S_GRAY}"
      suffix="${S_NC}"
      ;;
    *)
      icon="${S_CYAN}"
      suffix="${S_NC}"
      ;;
  esac

  if [[ -n "$duration" ]]; then
    echo -e "  ${icon}${S_NC} ${message} ${S_DIM}(${duration})${S_NC}"
  else
    echo -e "  ${icon}${S_NC} ${message}"
  fi
}

# Audit log entry
steroid_audit() {
  [[ "$STEROID_AUDIT_ENABLED" != "true" ]] && return 0

  local action="$1"
  local details="${2:-}"
  local timestamp
  timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

  mkdir -p "$(dirname "$STEROID_AUDIT_FILE")"
  echo "{\"timestamp\": \"$timestamp\", \"script\": \"${STEROID_SCRIPT_NAME:-unknown}\", \"action\": \"$action\", \"details\": \"$details\"}" >> "$STEROID_AUDIT_FILE"
}

# ─────────────────────────────────────────────────────────────────────────────
# PARALLEL EXECUTION ENGINE
# ─────────────────────────────────────────────────────────────────────────────

# Array to track parallel jobs
declare -a STEROID_PARALLEL_JOBS=()
declare -a STEROID_PARALLEL_PIDS=()
declare -a STEROID_PARALLEL_RESULTS=()
STEROID_PARALLEL_FAILED=0

# Start a parallel job
steroid_parallel_add() {
  local name="$1"
  shift
  local cmd="$*"

  STEROID_PARALLEL_JOBS+=("$name")

  # Create temp file for output
  local output_file
  output_file=$(mktemp)

  # Run in background
  (
    if eval "$cmd" > "$output_file" 2>&1; then
      echo "SUCCESS" > "${output_file}.status"
    else
      echo "FAILED" > "${output_file}.status"
    fi
  ) &

  local pid=$!
  STEROID_PARALLEL_PIDS+=("$pid:$output_file")
}

# Wait for all parallel jobs with progress
steroid_parallel_wait() {
  local show_progress="${1:-true}"
  local total=${#STEROID_PARALLEL_PIDS[@]}
  local completed=0

  if [[ $total -eq 0 ]]; then
    return 0
  fi

  if [[ "$show_progress" == "true" ]]; then
    echo -e "${S_CYAN}  Running $total parallel tasks...${S_NC}"
  fi

  # Track completion
  local start_time
  start_time=$(date +%s)

  while [[ $completed -lt $total ]]; do
    completed=0
    STEROID_PARALLEL_FAILED=0

    for entry in "${STEROID_PARALLEL_PIDS[@]}"; do
      local pid="${entry%%:*}"
      local output_file="${entry#*:}"

      if ! kill -0 "$pid" 2>/dev/null; then
        completed=$((completed + 1))
        if [[ -f "${output_file}.status" ]] && grep -q "FAILED" "${output_file}.status"; then
          STEROID_PARALLEL_FAILED=$((STEROID_PARALLEL_FAILED + 1))
        fi
      fi
    done

    if [[ "$show_progress" == "true" ]] && [[ $completed -lt $total ]]; then
      local elapsed=$(($(date +%s) - start_time))
      printf "\r  ${S_CYAN}Progress: %d/%d completed (%ds)${S_NC}    " "$completed" "$total" "$elapsed"
    fi

    sleep 0.5
  done

  if [[ "$show_progress" == "true" ]]; then
    printf "\r  ${S_GREEN}All $total tasks completed${S_NC}                    \n"
  fi

  # Collect results
  local idx=0
  for entry in "${STEROID_PARALLEL_PIDS[@]}"; do
    local output_file="${entry#*:}"
    local name="${STEROID_PARALLEL_JOBS[$idx]}"

    if [[ -f "${output_file}.status" ]]; then
      local status
      status=$(cat "${output_file}.status")
      if [[ "$status" == "SUCCESS" ]]; then
        steroid_result "success" "$name"
      else
        steroid_result "fail" "$name"
      fi
    fi

    # Cleanup temp files
    rm -f "$output_file" "${output_file}.status"
    idx=$((idx + 1))
  done

  # Reset arrays
  STEROID_PARALLEL_JOBS=()
  STEROID_PARALLEL_PIDS=()

  return $STEROID_PARALLEL_FAILED
}

# Run multiple commands in parallel with limit
steroid_parallel_run() {
  local max_jobs="${1:-$STEROID_MAX_PARALLEL}"
  shift
  local commands=("$@")

  local running=0
  local pids=()
  local results=()

  for cmd in "${commands[@]}"; do
    # Wait if at max parallel
    while [[ $running -ge $max_jobs ]]; do
      for i in "${!pids[@]}"; do
        if ! kill -0 "${pids[$i]}" 2>/dev/null; then
          wait "${pids[$i]}" || results+=("$i:failed")
          unset "pids[$i]"
          running=$((running - 1))
        fi
      done
      sleep 0.1
    done

    # Start new job
    eval "$cmd" &
    pids+=($!)
    running=$((running + 1))
  done

  # Wait for remaining
  wait
}

# ─────────────────────────────────────────────────────────────────────────────
# INTELLIGENT CACHING
# ─────────────────────────────────────────────────────────────────────────────

# Initialize cache directory
steroid_cache_init() {
  mkdir -p "$STEROID_CACHE_DIR"
}

# Generate cache key from command/data
steroid_cache_key() {
  local input="$*"
  echo "$input" | md5sum 2>/dev/null | cut -d' ' -f1 || echo "$input" | md5 2>/dev/null
}

# Get cached value
steroid_cache_get() {
  [[ "$STEROID_CACHE_ENABLED" != "true" ]] && return 1

  local key="$1"
  local cache_file="$STEROID_CACHE_DIR/$key"

  if [[ -f "$cache_file" ]]; then
    local age
    local now
    now=$(date +%s)

    if [[ "$OSTYPE" == "darwin"* ]]; then
      age=$(stat -f %m "$cache_file")
    else
      age=$(stat -c %Y "$cache_file")
    fi

    local diff=$((now - age))
    if [[ $diff -lt $STEROID_CACHE_TTL ]]; then
      cat "$cache_file"
      return 0
    fi
  fi

  return 1
}

# Set cached value
steroid_cache_set() {
  [[ "$STEROID_CACHE_ENABLED" != "true" ]] && return 0

  local key="$1"
  local value="$2"
  local cache_file="$STEROID_CACHE_DIR/$key"

  steroid_cache_init
  echo "$value" > "$cache_file"
}

# Run command with caching
steroid_cached_run() {
  local key
  key=$(steroid_cache_key "$*")

  local cached
  if cached=$(steroid_cache_get "$key" 2>/dev/null); then
    echo "$cached"
    return 0
  fi

  # This library turns on `set -e` in every script that sources it, and a bare
  # `result=$("$@")` aborted the caller at the assignment when the command
  # failed: its output was never echoed and the exit code never returned
  # (GitLab #2109).
  local result
  local exit_code=0
  result=$("$@") || exit_code=$?

  if [[ $exit_code -eq 0 ]]; then
    steroid_cache_set "$key" "$result"
  fi

  echo "$result"
  return $exit_code
}

# Clear all cache
steroid_cache_clear() {
  rm -rf "${STEROID_CACHE_DIR:?}/"*
  echo -e "${S_GREEN}Cache cleared${S_NC}"
}

# ─────────────────────────────────────────────────────────────────────────────
# PERFORMANCE BENCHMARKING
# ─────────────────────────────────────────────────────────────────────────────

STEROID_BENCH_START=0
STEROID_BENCH_MARKS=()

# Start benchmark
steroid_bench_start() {
  STEROID_BENCH_START=$(date +%s%N 2>/dev/null || echo "$(date +%s)000000000")
}

# Record a benchmark mark
steroid_bench_mark() {
  local name="$1"
  local now
  now=$(date +%s%N 2>/dev/null || echo "$(date +%s)000000000")
  local elapsed=$(( (now - STEROID_BENCH_START) / 1000000 ))  # milliseconds
  STEROID_BENCH_MARKS+=("$name:$elapsed")
}

# End benchmark and report
steroid_bench_end() {
  local name="${1:-operation}"
  local now
  now=$(date +%s%N 2>/dev/null || echo "$(date +%s)000000000")
  local total_ns=$((now - STEROID_BENCH_START))
  local total_ms=$((total_ns / 1000000))
  local total_s=$(echo "scale=2; $total_ms / 1000" | bc 2>/dev/null || echo "$((total_ms / 1000))")

  # Log benchmark
  if [[ -n "$STEROID_BENCHMARK_FILE" ]]; then
    mkdir -p "$(dirname "$STEROID_BENCHMARK_FILE")"
    local timestamp
    timestamp=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
    echo "{\"timestamp\": \"$timestamp\", \"name\": \"$name\", \"duration_ms\": $total_ms, \"marks\": [${STEROID_BENCH_MARKS[*]}]}" >> "$STEROID_BENCHMARK_FILE"
  fi

  echo "$total_s"
}

# Human-readable duration
steroid_duration_human() {
  local seconds="$1"

  if (( $(echo "$seconds < 1" | bc -l 2>/dev/null || echo 0) )); then
    local ms
    ms=$(echo "scale=0; $seconds * 1000 / 1" | bc 2>/dev/null || echo "0")
    echo "${ms}ms"
  elif (( $(echo "$seconds < 60" | bc -l 2>/dev/null || echo 0) )); then
    echo "${seconds}s"
  elif (( $(echo "$seconds < 3600" | bc -l 2>/dev/null || echo 0) )); then
    local mins secs
    mins=$(echo "scale=0; $seconds / 60" | bc 2>/dev/null || echo "0")
    secs=$(echo "scale=0; $seconds % 60" | bc 2>/dev/null || echo "0")
    echo "${mins}m ${secs}s"
  else
    local hours mins
    hours=$(echo "scale=0; $seconds / 3600" | bc 2>/dev/null || echo "0")
    mins=$(echo "scale=0; ($seconds % 3600) / 60" | bc 2>/dev/null || echo "0")
    echo "${hours}h ${mins}m"
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# RESOURCE MONITORING
# ─────────────────────────────────────────────────────────────────────────────

# Get current CPU usage
steroid_cpu_usage() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    top -l 1 | grep "CPU usage" | awk '{print $3}' | tr -d '%'
  else
    grep 'cpu ' /proc/stat | awk '{print ($2+$4)*100/($2+$4+$5)}' | cut -d. -f1
  fi
}

# Get memory usage percentage
steroid_memory_usage() {
  if [[ "$OSTYPE" == "darwin"* ]]; then
    vm_stat | awk '/Pages active/ {active=$3} /Pages wired/ {wired=$4} /Pages free/ {free=$3} END {print int((active+wired)/(active+wired+free)*100)}'
  else
    free | awk '/Mem:/ {print int($3/$2 * 100)}'
  fi
}

# Get disk usage for project
steroid_disk_usage() {
  local dir="${1:-$PROJECT_ROOT}"
  df -h "$dir" 2>/dev/null | awk 'NR==2 {print $5}' | tr -d '%'
}

# Full resource summary
steroid_resource_summary() {
  local cpu mem disk
  cpu=$(steroid_cpu_usage 2>/dev/null || echo "N/A")
  mem=$(steroid_memory_usage 2>/dev/null || echo "N/A")
  disk=$(steroid_disk_usage 2>/dev/null || echo "N/A")

  echo -e "${S_DIM}Resources: CPU ${cpu}% | Memory ${mem}% | Disk ${disk}%${S_NC}"
}

# ─────────────────────────────────────────────────────────────────────────────
# SELF-HEALING & RETRY
# ─────────────────────────────────────────────────────────────────────────────

# Smart retry with exponential backoff and healing
steroid_retry() {
  local max_attempts="${1:-3}"
  local delay="${2:-1}"
  local heal_cmd="${3:-}"
  shift 3
  local cmd=("$@")

  local attempt=1
  local exit_code
  while (( attempt <= max_attempts )); do
    # `if cmd; then ...; fi` left `$?` at 0 after a failed command, so an
    # exhausted retry returned 0 and a failure read as success (#2109).
    exit_code=0
    "${cmd[@]}" || exit_code=$?
    if (( exit_code == 0 )); then
      return 0
    fi

    if (( attempt == max_attempts )); then
      steroid_result "fail" "Command failed after $max_attempts attempts"
      steroid_audit "retry_exhausted" "Command: ${cmd[*]}"
      return $exit_code
    fi

    # Try healing if provided
    if [[ -n "$heal_cmd" ]]; then
      steroid_task "Attempting self-heal..."
      if eval "$heal_cmd"; then
        steroid_result "success" "Self-heal successful"
        steroid_audit "self_heal_success" "$heal_cmd"
      else
        steroid_result "warn" "Self-heal failed, continuing retry..."
        steroid_audit "self_heal_failed" "$heal_cmd"
      fi
    fi

    steroid_result "warn" "Attempt $attempt failed, retrying in ${delay}s..."
    sleep "$delay"
    delay=$((delay * 2))
    attempt=$((attempt + 1))
  done
}

# Auto-fix common issues
steroid_auto_heal() {
  local issue="$1"

  case "$issue" in
    deps)
      mix deps.get
      ;;
    compile)
      mix clean && mix deps.get && mix compile
      ;;
    cache)
      mix clean
      rm -rf _build deps
      mix deps.get
      ;;
    format)
      mix format
      ;;
    *)
      return 1
      ;;
  esac
}

# ─────────────────────────────────────────────────────────────────────────────
# PROGRESS DASHBOARD
# ─────────────────────────────────────────────────────────────────────────────

# Real-time progress bar with ETA
steroid_progress() {
  local current="$1"
  local total="$2"
  local width="${3:-50}"
  local label="${4:-Progress}"

  local percent=$((current * 100 / total))
  local filled=$((current * width / total))
  local empty=$((width - filled))

  # Calculate ETA if we have timing data
  local eta=""
  if [[ -n "$STEROID_PROGRESS_START" ]]; then
    local elapsed=$(($(date +%s) - STEROID_PROGRESS_START))
    if [[ $current -gt 0 ]]; then
      local remaining=$((elapsed * (total - current) / current))
      eta=" ETA: $(steroid_duration_human $remaining)"
    fi
  fi

  printf "\r  ${S_CYAN}%s${S_NC} [${S_GREEN}" "$label"
  printf "%${filled}s" | tr ' ' ''
  printf "${S_NC}"
  printf "%${empty}s" | tr ' ' ''
  printf "] ${S_BOLD}%3d%%${S_NC} (%d/%d)%s" "$percent" "$current" "$total" "$eta"
}

# Start progress tracking
steroid_progress_start() {
  STEROID_PROGRESS_START=$(date +%s)
}

# Complete progress bar
steroid_progress_complete() {
  local label="${1:-Complete}"
  echo ""
  steroid_result "success" "$label"
  unset STEROID_PROGRESS_START
}

# Multi-line dashboard
steroid_dashboard() {
  local -n tasks=$1

  echo ""
  echo -e "${S_CYAN}${S_BOLD}EXECUTION DASHBOARD${S_NC}"
  echo -e "${S_CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${S_NC}"

  for task in "${!tasks[@]}"; do
    local status="${tasks[$task]}"
    local icon
    case "$status" in
      running)  icon="${S_YELLOW}" ;;
      complete) icon="${S_GREEN}" ;;
      failed)   icon="${S_RED}" ;;
      pending)  icon="${S_GRAY}" ;;
      *)        icon="${S_CYAN}" ;;
    esac
    echo -e "  ${icon}${S_NC} $task: $status"
  done

  echo -e "${S_CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${S_NC}"
}

# ─────────────────────────────────────────────────────────────────────────────
# NOTIFICATIONS
# ─────────────────────────────────────────────────────────────────────────────

# Terminal bell
steroid_bell() {
  printf '\a'
}

# macOS notification
steroid_notify() {
  local title="$1"
  local message="$2"
  local sound="${3:-default}"

  if [[ "$OSTYPE" == "darwin"* ]] && command -v osascript &>/dev/null; then
    osascript -e "display notification \"$message\" with title \"$title\" sound name \"$sound\"" 2>/dev/null
  elif command -v notify-send &>/dev/null; then
    notify-send "$title" "$message" 2>/dev/null
  fi
}

# Notify on completion
steroid_notify_complete() {
  local success="${1:-true}"
  local script="${STEROID_SCRIPT_NAME:-Script}"
  local duration="${2:-}"

  [[ "$STEROID_NOTIFY_ON_COMPLETE" != "true" ]] && return 0

  if [[ "$success" == "true" ]]; then
    steroid_notify "$script Complete" "Finished successfully${duration:+ in $duration}" "Glass"
    steroid_bell
  else
    steroid_notify "$script Failed" "Check terminal for errors" "Basso"
    steroid_bell
    steroid_bell
  fi
}

# ─────────────────────────────────────────────────────────────────────────────
# SECURITY HARDENING
# ─────────────────────────────────────────────────────────────────────────────

# Validate input (prevent injection)
steroid_validate_input() {
  local input="$1"
  local type="${2:-string}"

  case "$type" in
    path)
      # No path traversal
      if [[ "$input" == *".."* ]]; then
        return 1
      fi
      ;;
    command)
      # No shell metacharacters
      if [[ "$input" =~ [';''|''&''`''$''('')''{''}''>''<'] ]]; then
        return 1
      fi
      ;;
    alphanum)
      if [[ ! "$input" =~ ^[a-zA-Z0-9_-]+$ ]]; then
        return 1
      fi
      ;;
  esac

  return 0
}

# Safe eval (only for known-safe commands)
steroid_safe_eval() {
  if [[ "$STEROID_SECURE_MODE" == "true" ]]; then
    local cmd="$1"
    # Whitelist of safe commands
    local -a safe_commands=(mix elixir git ls cat grep awk sed head tail wc sort uniq)

    local first_word="${cmd%% *}"
    local is_safe=false
    for safe in "${safe_commands[@]}"; do
      if [[ "$first_word" == "$safe" ]]; then
        is_safe=true
        break
      fi
    done

    if [[ "$is_safe" != "true" ]]; then
      steroid_audit "unsafe_command_blocked" "$cmd"
      return 1
    fi
  fi

  eval "$@"
}

# ─────────────────────────────────────────────────────────────────────────────
# STEROID INITIALIZATION
# ─────────────────────────────────────────────────────────────────────────────

steroid_init() {
  local script_name="${1:-$(basename "$0")}"
  local mode="${2:-standard}"

  export STEROID_SCRIPT_NAME="$script_name"
  export STEROID_MODE="$mode"
  export STEROID_START_TIME
  STEROID_START_TIME=$(date +%s)

  # Initialize directories
  mkdir -p "$STEROID_CACHE_DIR" "$STEROID_LOG_DIR"

  # Set up error handling
  set -Eeuo pipefail
  trap 'steroid_error_handler $? $LINENO' ERR
  trap 'steroid_cleanup' EXIT

  # Start benchmark
  steroid_bench_start

  # Audit log
  steroid_audit "script_started" "mode=$mode"

  # Show header in verbose mode
  if [[ "${STEROID_VERBOSE:-false}" == "true" ]]; then
    steroid_header "$script_name" "STEROID MODE: $mode"
  fi
}

# Error handler
steroid_error_handler() {
  local exit_code=$1
  local line_no=$2

  steroid_audit "error" "exit_code=$exit_code line=$line_no"
  echo -e "${S_ERROR}Error at line $line_no (exit code: $exit_code)${S_NC}" >&2
}

# Cleanup handler
steroid_cleanup() {
  local exit_code=$?

  # Calculate duration
  local duration=0
  if [[ -n "$STEROID_START_TIME" ]]; then
    duration=$(($(date +%s) - STEROID_START_TIME))
  fi

  # Clean up parallel jobs
  for entry in "${STEROID_PARALLEL_PIDS[@]:-}"; do
    local pid="${entry%%:*}"
    kill "$pid" 2>/dev/null || true
  done

  # Notify on completion
  if [[ $exit_code -eq 0 ]]; then
    steroid_notify_complete "true" "$(steroid_duration_human $duration)"
  else
    steroid_notify_complete "false"
  fi

  steroid_audit "script_completed" "exit_code=$exit_code duration=${duration}s"
}

# Finalize with summary
steroid_finalize() {
  local exit_code="${1:-0}"
  local message="${2:-Complete}"

  local duration
  duration=$(steroid_bench_end "${STEROID_SCRIPT_NAME:-script}")

  echo ""
  if [[ $exit_code -eq 0 ]]; then
    echo -e "${S_SUCCESS}$message${S_NC} ${S_DIM}($(steroid_duration_human "$duration"))${S_NC}"
  else
    echo -e "${S_ERROR}$message${S_NC} ${S_DIM}($(steroid_duration_human "$duration"))${S_NC}"
  fi

  steroid_resource_summary

  exit "$exit_code"
}

# ─────────────────────────────────────────────────────────────────────────────
# MIX/ELIXIR ENHANCED HELPERS
# ─────────────────────────────────────────────────────────────────────────────

# Run mix command with benchmarking
steroid_mix() {
  local cmd="$1"
  shift

  steroid_bench_start
  local result
  if mix "$cmd" "$@"; then
    result=0
  else
    result=$?
  fi
  local duration
  duration=$(steroid_bench_end "mix_$cmd")

  steroid_audit "mix_command" "cmd=$cmd duration=${duration}s result=$result"
  return $result
}

# Parallel mix compile for all envs
steroid_compile_all() {
  steroid_section "Parallel Compilation"

  steroid_parallel_add "dev" "MIX_ENV=dev mix compile --warnings-as-errors"
  steroid_parallel_add "test" "MIX_ENV=test mix compile --warnings-as-errors"
  steroid_parallel_add "prod" "MIX_ENV=prod mix compile --warnings-as-errors"

  if steroid_parallel_wait; then
    steroid_result "success" "All environments compiled successfully"
    return 0
  else
    steroid_result "fail" "Compilation failed in one or more environments"
    return 1
  fi
}

# Full quality check with parallel execution
steroid_quality_check() {
  steroid_section "Quality Gates (Parallel)"

  local start
  start=$(date +%s)

  # Phase 1: Fast checks (parallel)
  steroid_parallel_add "Format" "mix format --check-formatted"
  steroid_parallel_add "Compile" "mix compile --warnings-as-errors --force"
  steroid_parallel_wait

  # Phase 2: Analysis (parallel)
  steroid_parallel_add "Credo" "mix credo --strict"
  steroid_parallel_add "QualityGates" "mix quality.gates"
  steroid_parallel_wait

  # Phase 3: Tests
  steroid_task "Running test suite"
  if mix test --cover; then
    steroid_result "success" "Tests passed"
  else
    steroid_result "fail" "Tests failed"
    return 1
  fi

  local elapsed=$(($(date +%s) - start))
  steroid_result "success" "All quality gates passed" "$(steroid_duration_human $elapsed)"
}

# ─────────────────────────────────────────────────────────────────────────────
# EXPORTS
# ─────────────────────────────────────────────────────────────────────────────

export STEROID_VERSION
export -f steroid_init steroid_finalize
export -f steroid_header steroid_section steroid_phase steroid_task steroid_result
export -f steroid_parallel_add steroid_parallel_wait steroid_parallel_run
export -f steroid_cache_get steroid_cache_set steroid_cached_run steroid_cache_clear
export -f steroid_bench_start steroid_bench_mark steroid_bench_end steroid_duration_human
export -f steroid_cpu_usage steroid_memory_usage steroid_disk_usage steroid_resource_summary
export -f steroid_retry steroid_auto_heal
export -f steroid_progress steroid_progress_start steroid_progress_complete steroid_dashboard
export -f steroid_notify steroid_bell steroid_notify_complete
export -f steroid_validate_input steroid_safe_eval
export -f steroid_audit
export -f steroid_mix steroid_compile_all steroid_quality_check
