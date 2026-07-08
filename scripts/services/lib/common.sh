#!/bin/bash
# Prismatic Platform Service Management
# Shared functions library for service scripts
#
# Usage: source "$(dirname "$0")/lib/common.sh"

# NOTE: This is a sourced library — do NOT set "set -euo pipefail" here.
# Doing so would mutate the calling shell's error-handling options. Strict mode
# is owned by the executable entry-point scripts (prismatic-service, run-*.sh).

# ============================================================================
# ANSI COLOR CODES (for readable output)
# ============================================================================
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# ============================================================================
# CORE OUTPUT FUNCTIONS
# ============================================================================

info() {
    echo -e "${BLUE}ℹ ${NC}$*" >&2
}

success() {
    echo -e "${GREEN}✓ ${NC}$*" >&2
}

warn() {
    echo -e "${YELLOW}⚠ ${NC}$*" >&2
}

error() {
    echo -e "${RED}✗ ${NC}$*" >&2
}

die() {
    error "$@"
    exit 1
}

# ============================================================================
# REPOSITORY PATH DETECTION
# ============================================================================

# Find repo root by looking for mix.exs
find_repo_root() {
    local dir="${1:-.}"

    # Check if we're already in the repo root
    if [[ -f "$dir/mix.exs" ]]; then
        echo "$dir"
        return 0
    fi

    # Search up the directory tree
    while [[ "$dir" != "/" ]]; do
        if [[ -f "$dir/mix.exs" ]]; then
            echo "$dir"
            return 0
        fi
        dir="$(dirname "$dir")"
    done

    return 1
}

# Get repo root or die
repo_root() {
    if ! find_repo_root "$@"; then
        die "Could not find repository root (mix.exs not found)"
    fi
}

# ============================================================================
# ENVIRONMENT LOADING
# ============================================================================

# Load service environment.
#
# Precedence (later sources override earlier ones):
#   1. --env-file PATH  → loaded as the SOLE source (explicit override)
#   2. otherwise:        .env.service.example (defaults) THEN
#                        .env.service.local  (local overrides)
#
# Layering example-then-local means a .local file may set only the values it
# wants to change while still inheriting documented defaults (e.g. port 4100).
load_env() {
    local explicit_env=""

    # Parse for --env-file flag
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --env-file)
                explicit_env="$2"
                shift 2
                ;;
            *)
                shift
                ;;
        esac
    done

    # Explicit env file is the sole source when provided.
    if [[ -n "$explicit_env" ]]; then
        if [[ -f "$explicit_env" ]]; then
            # shellcheck source=/dev/null
            source "$explicit_env"
            info "Loaded environment from: $explicit_env"
            return 0
        fi
        die "Specified env file not found: $explicit_env"
    fi

    # Layer defaults first, then local overrides.
    local loaded=false
    if [[ -f ".env.service.example" ]]; then
        # shellcheck source=/dev/null
        source ".env.service.example"
        loaded=true
        info "Loaded defaults from: .env.service.example"
    fi
    if [[ -f ".env.service.local" ]]; then
        # shellcheck source=/dev/null
        source ".env.service.local"
        loaded=true
        info "Loaded local overrides from: .env.service.local"
    fi

    if [[ "$loaded" = false ]]; then
        warn "No .env file found; using process environment only"
    fi
}

# Check if required env var is set and non-empty
require_env() {
    local var_name="$1"
    local var_value="${!var_name:-}"

    if [[ -z "$var_value" ]]; then
        die "Required environment variable not set: $var_name"
    fi
}

# Get env var with optional default
get_env() {
    local var_name="$1"
    local default="${2:-}"
    echo "${!var_name:-$default}"
}

# ============================================================================
# SECRET REDACTION (for safe logging)
# ============================================================================

# Redact sensitive strings from output
redact_secrets() {
    local text="$*"

    # Redact common secret patterns (entire value if key matches)
    text="${text//DATABASE_URL=*/DATABASE_URL=***REDACTED***}"
    text="${text//SECRET_KEY_BASE=*/SECRET_KEY_BASE=***REDACTED***}"
    text="${text//LIVE_VIEW_SIGNING_SALT=*/LIVE_VIEW_SIGNING_SALT=***REDACTED***}"
    text="${text//JWT_SECRET=*/JWT_SECRET=***REDACTED***}"
    text="${text//MEILISEARCH_API_KEY=*/MEILISEARCH_API_KEY=***REDACTED***}"
    text="${text//MEILISEARCH_MASTER_KEY=*/MEILISEARCH_MASTER_KEY=***REDACTED***}"
    text="${text//REDIS_PASSWORD=*/REDIS_PASSWORD=***REDACTED***}"
    text="${text//DB_PASSWORD=*/DB_PASSWORD=***REDACTED***}"
    text="${text//password=*/password=***REDACTED***}"
    text="${text//:password@/:***REDACTED***@}"  # ecto://user:password@host

    echo "$text"
}

# Print startup banner with redacted info
print_banner() {
    local instance_name="${1:-local-service}"
    local service_port="${2:-4100}"
    local service_url="http://127.0.0.1:$service_port"
    local runtime_mode="${3:-prod}"

    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info "🎯 Prismatic Platform Always-On Service"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info "Instance: $instance_name"
    info "Port: $service_port"
    info "URL: $service_url"
    info "Mode: $runtime_mode"
    info "DB: $(redact_secrets "DATABASE_URL=${DATABASE_URL:-not set}")"
    info "Meilisearch: $(redact_secrets "MEILISEARCH_URL=${MEILISEARCH_URL:-not set}")"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# ============================================================================
# COMMAND EXISTENCE CHECKS
# ============================================================================

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Check if command exists or die
require_command() {
    local cmd="$1"
    local hint="${2:-}"

    if ! command_exists "$cmd"; then
        if [[ -n "$hint" ]]; then
            die "Required command not found: $cmd\nHint: $hint"
        else
            die "Required command not found: $cmd"
        fi
    fi
}

# Check optional command availability
check_optional() {
    local cmd="$1"

    if command_exists "$cmd"; then
        echo "✓ $cmd"
        return 0
    else
        echo "✗ $cmd"
        return 1
    fi
}

# ============================================================================
# TEMPORARY FILE MANAGEMENT
# ============================================================================

# Create temp directory
create_temp_dir() {
    local prefix="${1:-prismatic-service}"
    mktemp -d -t "$prefix.XXXXXX"
}

# Cleanup trap handler
cleanup_on_exit() {
    local temp_dir="$1"

    if [[ -n "${temp_dir:-}" && -d "$temp_dir" ]]; then
        rm -rf "$temp_dir"
    fi
}

# ============================================================================
# DRY RUN SUPPORT
# ============================================================================

# Check if running in dry-run mode
is_dry_run() {
    [[ "${DRY_RUN:-false}" == "true" ]]
}

# Execute command or print if dry-run
dry_run_exec() {
    if is_dry_run; then
        info "[DRY RUN] $*"
        return 0
    else
        "$@"
    fi
}

# Print command with context (useful for dry-run output)
print_command() {
    local description="$1"
    shift

    if is_dry_run; then
        info "[DRY RUN] $description:"
        info "  $ $*"
    else
        info "$description:"
        info "  $ $*"
    fi
}

# ============================================================================
# FILE OPERATIONS WITH SAFETY CHECKS
# ============================================================================

# Create directory safely
safe_mkdir() {
    local dir="$1"
    local perms="${2:-755}"

    if [[ ! -d "$dir" ]]; then
        dry_run_exec mkdir -p "$dir" && \
        dry_run_exec chmod "$perms" "$dir" && \
        success "Created directory: $dir"
    else
        info "Directory already exists: $dir"
    fi
}

# Install file with permissions check
safe_install_file() {
    local src="$1"
    local dst="$2"
    local perms="${3:-644}"

    if [[ ! -f "$src" ]]; then
        die "Source file not found: $src"
    fi

    if [[ -f "$dst" && ! -w "$dst" ]]; then
        die "Destination file not writable: $dst"
    fi

    dry_run_exec cp "$src" "$dst" && \
    dry_run_exec chmod "$perms" "$dst" && \
    success "Installed: $dst"
}

# Remove file safely
safe_remove_file() {
    local file="$1"

    if [[ ! -f "$file" ]]; then
        info "File does not exist: $file"
        return 0
    fi

    if [[ ! -w "$(dirname "$file")" ]]; then
        die "Cannot remove file (permission denied): $file"
    fi

    dry_run_exec rm "$file" && \
    success "Removed: $file"
}

# ============================================================================
# PROCESS MANAGEMENT
# ============================================================================

# Check if PID is running
is_running() {
    local pid="$1"
    kill -0 "$pid" 2>/dev/null
}

# Get PID of process listening on port
get_port_pid() {
    local port="$1"

    # Try lsof first (macOS/Linux)
    if command_exists lsof; then
        lsof -nP -iTCP:"$port" -sTCP:LISTEN -t 2>/dev/null | head -1
        return 0
    fi

    # Fallback to ss (Linux)
    if command_exists ss; then
        ss -ltnp 2>/dev/null | grep ":$port " | awk '{print $NF}' | cut -d'/' -f1 | head -1
        return 0
    fi

    return 1
}

# Get process name for PID
get_process_name() {
    local pid="$1"

    if command_exists ps; then
        ps -p "$pid" -o comm= 2>/dev/null || echo "unknown"
        return 0
    fi

    return 1
}

# Wait for condition with timeout
wait_for() {
    local condition="$1"
    local timeout="${2:-30}"
    local check_interval="${3:-1}"

    local elapsed=0
    while [[ $elapsed -lt $timeout ]]; do
        if eval "$condition"; then
            return 0
        fi
        sleep "$check_interval"
        elapsed=$((elapsed + check_interval))
    done

    return 1
}

# ============================================================================
# CURL HEALTH CHECK HELPERS
# ============================================================================

# Check HTTP endpoint with timeout
check_http_endpoint() {
    local url="$1"
    local timeout="${2:-5}"

    if ! command_exists curl; then
        warn "curl not found; cannot check endpoint"
        return 1
    fi

    curl --silent --max-time "$timeout" --output /dev/null --write-out "%{http_code}" "$url" 2>/dev/null
}

# Wait for HTTP endpoint to be healthy
wait_for_http_endpoint() {
    local url="$1"
    local timeout="${2:-60}"
    local check_interval="${3:-2}"

    local elapsed=0
    while [[ $elapsed -lt $timeout ]]; do
        if check_http_endpoint "$url" "$((timeout - elapsed))" | grep -q "^200"; then
            return 0
        fi
        sleep "$check_interval"
        elapsed=$((elapsed + check_interval))
    done

    return 1
}

# ============================================================================
# LOGGING UTILITIES
# ============================================================================

# Follow log file (like tail -f, but safer)
follow_log() {
    local log_file="$1"

    if [[ ! -f "$log_file" ]]; then
        die "Log file not found: $log_file"
    fi

    if command_exists tail; then
        tail -f "$log_file"
    else
        cat "$log_file"
    fi
}

# Get last N lines of log
get_recent_logs() {
    local log_file="$1"
    local lines="${2:-50}"

    if [[ ! -f "$log_file" ]]; then
        warn "Log file not found: $log_file"
        return 1
    fi

    if command_exists tail; then
        tail -n "$lines" "$log_file"
    elif command_exists awk; then
        # Portable last-N-lines without tail: ring buffer in awk.
        awk -v n="$lines" '{ buf[NR % n] = $0 } END {
            start = (NR > n) ? NR - n + 1 : 1
            for (i = start; i <= NR; i++) print buf[i % n]
        }' "$log_file"
    else
        # Last resort: show whole file (cannot bound without tail/awk).
        warn "Neither tail nor awk available; showing full log"
        cat "$log_file"
    fi
}

# ============================================================================
# VALIDATION HELPERS
# ============================================================================

# Validate email-like pattern
is_valid_email() {
    local email="$1"
    [[ "$email" =~ ^[a-zA-Z0-9._-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$ ]]
}

# Validate integer
is_integer() {
    local value="$1"
    [[ "$value" =~ ^[0-9]+$ ]]
}

# Validate port number (1-65535)
is_valid_port() {
    local port="$1"

    if ! is_integer "$port"; then
        return 1
    fi

    [[ $port -ge 1 && $port -le 65535 ]]
}

# Validate URL format
is_valid_url() {
    local url="$1"
    # Very basic URL validation
    [[ "$url" =~ ^https?:// ]]
}

# ============================================================================
# CONFIRMATION PROMPTS
# ============================================================================

# Confirm action (yes/no)
confirm() {
    local prompt="$1"
    local response

    read -r -p "$prompt (yes/no): " response
    [[ "$response" =~ ^[yY] ]]
}

# Confirm with confirmation string (for dangerous operations)
confirm_dangerous() {
    local operation="$1"
    local confirmation_string="$2"
    local actual

    info "⚠️  DANGEROUS OPERATION: $operation"
    read -r -p "Type '$confirmation_string' to confirm: " actual

    [[ "$actual" == "$confirmation_string" ]]
}

# ============================================================================
# UTILITY: JSON-like output (minimal, no jq required)
# ============================================================================

# Print key-value as JSON-like output
json_output() {
    local key="$1"
    local value="$2"

    # Simple escaping (not full JSON escape, but good enough for most cases)
    value="${value//\\/\\\\}"
    value="${value//\"/\\\"}"
    value="${value//$'\n'/\\n}"

    echo "{\"$key\": \"$value\"}"
}

# ============================================================================
# EXPORT FOR SUBSHELLS
# ============================================================================

export -f info success warn error die
export -f find_repo_root repo_root
export -f load_env require_env get_env
export -f redact_secrets print_banner
export -f command_exists require_command check_optional
export -f create_temp_dir cleanup_on_exit
export -f is_dry_run dry_run_exec print_command
export -f safe_mkdir safe_install_file safe_remove_file
export -f is_running get_port_pid get_process_name wait_for
export -f check_http_endpoint wait_for_http_endpoint
export -f follow_log get_recent_logs
export -f is_valid_email is_integer is_valid_port is_valid_url
export -f confirm confirm_dangerous
export -f json_output
