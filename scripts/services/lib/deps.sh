#!/bin/bash
# Prismatic Platform Service Management
# Dependency Checking and Status Reporting
#
# Usage: source "$(dirname "$0")/lib/deps.sh"

# NOTE: This is a sourced library — do NOT set "set -euo pipefail" here.
# Doing so would mutate the calling shell's error-handling options. Strict mode
# is owned by the executable entry-point scripts (prismatic-service, run-*.sh).

# Requires common.sh, os.sh to be loaded first

# ============================================================================
# POSTGRESQL / DATABASE CHECKING
# ============================================================================

# Check if PostgreSQL is installed
has_postgresql() {
    command_exists psql || command_exists postgres
}

# Check if PostgreSQL server is running
is_postgresql_running() {
    # Try to connect with pg_isready
    if command_exists pg_isready; then
        local db_host="${1:-localhost}"
        local db_port="${2:-5432}"

        pg_isready -h "$db_host" -p "$db_port" -t 2 >/dev/null 2>&1
    else
        # Fallback: try to connect and run a simple query
        psql -h "${1:-localhost}" -p "${2:-5432}" -U postgres -c "SELECT 1" >/dev/null 2>&1
    fi
}

# Check PostgreSQL connection with full config
check_postgresql_connection() {
    local db_host="${DB_HOST:-localhost}"
    local db_port="${DB_PORT:-5432}"
    local db_user="${DB_USER:-postgres}"
    local db_password="${DB_PASSWORD:-}"
    local db_name="${DB_NAME:-postgres}"

    info "PostgreSQL Connection Check"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info "Host: $db_host"
    info "Port: $db_port"
    info "User: $db_user"
    info "Database: $db_name"

    # Try pg_isready first (fastest)
    if command_exists pg_isready; then
        if pg_isready -h "$db_host" -p "$db_port" -t 2 >/dev/null; then
            success "PostgreSQL is reachable"
            return 0
        else
            error "PostgreSQL is not reachable"
            return 1
        fi
    fi

    # Fallback: try psql connection (pass args safely, no eval, no shell interpolation)
    if command_exists psql; then
        if PGPASSWORD="$db_password" psql \
            -h "$db_host" \
            -p "$db_port" \
            -U "$db_user" \
            -d "$db_name" \
            -c "SELECT 1" >/dev/null 2>&1; then
            success "PostgreSQL is reachable"
            return 0
        else
            error "PostgreSQL connection failed"
            return 1
        fi
    fi

    error "Neither pg_isready nor psql available for testing"
    return 1
}

# ============================================================================
# TIMESCALEDB EXTENSION CHECKING
# ============================================================================

# Check if TimescaleDB extension is installed in a database
is_timescaledb_installed() {
    local db_host="${1:-localhost}"
    local db_port="${2:-5432}"
    local db_user="${3:-postgres}"
    local db_name="${4:-postgres}"

    if ! command_exists psql; then
        warn "psql not available; cannot check TimescaleDB"
        return 1
    fi

    # Query PostgreSQL for TimescaleDB extension
    PGPASSWORD="${DB_PASSWORD:-}" psql \
        -h "$db_host" \
        -p "$db_port" \
        -U "$db_user" \
        -d "$db_name" \
        -tAc "SELECT extname FROM pg_extension WHERE extname = 'timescaledb';" 2>/dev/null | \
        grep -q "timescaledb"
}

# Get TimescaleDB version if installed
get_timescaledb_version() {
    local db_host="${1:-localhost}"
    local db_port="${2:-5432}"
    local db_user="${3:-postgres}"
    local db_name="${4:-postgres}"

    if ! command_exists psql; then
        return 1
    fi

    PGPASSWORD="${DB_PASSWORD:-}" psql \
        -h "$db_host" \
        -p "$db_port" \
        -U "$db_user" \
        -d "$db_name" \
        -tAc "SELECT extversion FROM pg_extension WHERE extname = 'timescaledb';" 2>/dev/null
}

# Check TimescaleDB installation and report
check_timescaledb() {
    local db_host="${DB_HOST:-localhost}"
    local db_port="${DB_PORT:-5432}"
    local db_user="${DB_USER:-postgres}"
    local db_name="${DB_NAME:-postgres}"

    info "TimescaleDB Extension Check"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if ! is_postgresql_running "$db_host" "$db_port"; then
        error "PostgreSQL is not running; cannot check TimescaleDB"
        return 1
    fi

    if is_timescaledb_installed "$db_host" "$db_port" "$db_user" "$db_name"; then
        local version
        version=$(get_timescaledb_version "$db_host" "$db_port" "$db_user" "$db_name")

        success "TimescaleDB is installed (version: $version)"
        return 0
    else
        warn "TimescaleDB extension is NOT installed"
        info ""
        info "To install TimescaleDB extension, run:"
        info "  psql -U $db_user -d $db_name -c 'CREATE EXTENSION IF NOT EXISTS timescaledb;'"
        info ""

        return 1
    fi
}

# ============================================================================
# MEILISEARCH CHECKING
# ============================================================================

# Check if Meilisearch server is reachable
is_meilisearch_reachable() {
    local meili_url="${1:-http://127.0.0.1:7700}"

    if ! command_exists curl; then
        warn "curl not available; cannot check Meilisearch"
        return 1
    fi

    curl --silent --max-time 5 "$meili_url/health" >/dev/null 2>&1
}

# Get Meilisearch health status
get_meilisearch_health() {
    local meili_url="${1:-http://127.0.0.1:7700}"

    if ! command_exists curl; then
        return 1
    fi

    curl --silent --max-time 5 "$meili_url/health" 2>/dev/null
}

# Get Meilisearch version
get_meilisearch_version() {
    local meili_url="${1:-http://127.0.0.1:7700}"

    if ! command_exists curl; then
        return 1
    fi

    curl --silent --max-time 5 "$meili_url/" 2>/dev/null | \
        grep -o '"version":"[^"]*' | cut -d'"' -f4
}

# Check Meilisearch connection and authentication
check_meilisearch() {
    local meili_url="${MEILISEARCH_URL:-http://127.0.0.1:7700}"
    local meili_key="${MEILISEARCH_API_KEY:-}"

    info "Meilisearch Server Check"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info "URL: $meili_url"
    info "API Key: $(redact_secrets "MEILISEARCH_API_KEY=$meili_key")"

    if ! is_meilisearch_reachable "$meili_url"; then
        error "Meilisearch is not reachable at $meili_url"
        return 1
    fi

    local health
    health=$(get_meilisearch_health "$meili_url")

    if echo "$health" | grep -q '"status":"available"'; then
        local version
        version=$(get_meilisearch_version "$meili_url")

        success "Meilisearch is available (version: $version)"
        return 0
    else
        warn "Meilisearch responded but status is not 'available'"
        info "Response: $health"
        return 1
    fi
}

# ============================================================================
# REDIS CHECKING (OPTIONAL)
# ============================================================================

# Check if Redis server is reachable
is_redis_reachable() {
    local redis_host="${1:-127.0.0.1}"
    local redis_port="${2:-6379}"

    # Try redis-cli first; return its actual exit status
    if command_exists redis-cli; then
        redis-cli -h "$redis_host" -p "$redis_port" ping >/dev/null 2>&1
        return $?
    fi

    # Fallback: try to connect via netcat; return the PONG-match status
    if command_exists nc; then
        # -w 1 (connect/idle timeout) is supported by both BSD nc (macOS) and
        # GNU nc; -q is GNU-only and errors out on macOS, so avoid it.
        echo "PING" | nc -w 1 "$redis_host" "$redis_port" 2>/dev/null | grep -q "PONG"
        return $?
    fi

    return 1
}

# Get Redis info
get_redis_info() {
    local redis_host="${1:-127.0.0.1}"
    local redis_port="${2:-6379}"

    if ! command_exists redis-cli; then
        return 1
    fi

    redis-cli -h "$redis_host" -p "$redis_port" INFO server 2>/dev/null
}

# Check Redis connection (optional service)
check_redis() {
    local redis_host="${REDIS_HOST:-127.0.0.1}"
    local redis_port="${REDIS_PORT:-6379}"

    info "Redis Cache Check (Optional)"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    info "Host: $redis_host"
    info "Port: $redis_port"

    if is_redis_reachable "$redis_host" "$redis_port"; then
        success "Redis is reachable"
        return 0
    else
        warn "Redis is not reachable (optional service, continuing)"
        return 1
    fi
}

# ============================================================================
# COMPREHENSIVE DEPENDENCY CHECK
# ============================================================================

# Run full dependency doctor
dependency_doctor() {
    local exit_code=0

    info "🏥 DEPENDENCY DOCTOR REPORT"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    # PostgreSQL
    info ""
    if check_postgresql_connection; then
        :
    else
        exit_code=$((exit_code + 1))
    fi

    # TimescaleDB
    info ""
    if check_timescaledb; then
        :
    else
        exit_code=$((exit_code + 1))
    fi

    # Meilisearch
    info ""
    if check_meilisearch; then
        :
    else
        exit_code=$((exit_code + 1))
    fi

    # Redis (optional)
    info ""
    check_redis || warn "Redis check skipped or failed (optional service)"

    # Summary
    info ""
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if [[ $exit_code -eq 0 ]]; then
        success "All critical dependencies are available ✓"
        return 0
    else
        error "Critical dependencies are missing or unreachable ✗"
        return 1
    fi
}

# ============================================================================
# DEPENDENCY INSTALLATION HINTS
# ============================================================================

# Print macOS installation hints
print_macos_install_hints() {
    info ""
    info "📦 macOS Installation (via Homebrew)"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if ! has_homebrew; then
        warn "Homebrew is not installed. Install from https://brew.sh"
        return 1
    fi

    local prefix
    prefix=$(get_homebrew_prefix 2>/dev/null || echo "/opt/homebrew")

    info "To install dependencies:"
    info "  brew install postgresql@16"
    info "  brew tap timescale/tap && brew install timescaledb-suite"
    info "  brew install meilisearch"
    info "  brew install redis"
    info ""
    info "To start services:"
    info "  brew services start postgresql@16"
    info "  brew services start meilisearch"
    info "  brew services start redis"
    info ""
}

# Print Linux installation hints
print_linux_install_hints() {
    info ""
    info "📦 Linux Installation"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    local distro
    distro=$(detect_distro)

    case "$distro" in
        debian|ubuntu)
            info "Debian/Ubuntu installation:"
            info "  sudo apt-get install postgresql postgresql-contrib"
            info "  # For TimescaleDB: https://docs.timescale.com/install/latest/self-hosted/linux/debian/"
            info "  curl https://packagecloud.io/install/repositories/timescale/timescaledb/script.deb.sh | sudo bash"
            info "  sudo apt-get install timescaledb-postgresql-16"
            info "  sudo apt-get install meilisearch redis-server"
            ;;
        rhel|fedora|centos)
            info "RHEL/Fedora installation:"
            info "  sudo dnf install postgresql postgresql-server postgresql-contrib"
            info "  # For TimescaleDB: https://docs.timescale.com/install/latest/self-hosted/linux/rhel-based/"
            info "  sudo dnf install meilisearch redis"
            ;;
        arch)
            info "Arch Linux installation:"
            info "  sudo pacman -S postgresql postgresql-libs timescaledb meilisearch redis"
            ;;
        *)
            warn "Unknown distribution: $distro"
            return 1
            ;;
    esac

    info ""
    info "To enable services:"
    info "  sudo systemctl enable postgresql redis"
    info "  sudo systemctl start postgresql redis"
    info ""
}

# ============================================================================
# EXPORT FOR SUBSHELLS
# ============================================================================

export -f has_postgresql is_postgresql_running check_postgresql_connection
export -f is_timescaledb_installed get_timescaledb_version check_timescaledb
export -f is_meilisearch_reachable get_meilisearch_health get_meilisearch_version check_meilisearch
export -f is_redis_reachable get_redis_info check_redis
export -f dependency_doctor
export -f print_macos_install_hints print_linux_install_hints
