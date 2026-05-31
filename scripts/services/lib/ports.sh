#!/bin/bash
# Prismatic Platform Service Management
# Port Availability and Ownership Detection
#
# Usage: source "$(dirname "$0")/lib/ports.sh"

# NOTE: This is a sourced library — do NOT set "set -euo pipefail" here.
# Doing so would mutate the calling shell's error-handling options. Strict mode
# is owned by the executable entry-point scripts (prismatic-service, run-*.sh).

# Requires common.sh and os.sh to be loaded first

# ============================================================================
# PORT AVAILABILITY CHECKING
# ============================================================================

# Check if port is available (not in use)
is_port_available() {
    local port="$1"

    if ! is_valid_port "$port"; then
        error "Invalid port number: $port"
        return 1
    fi

    # Try to connect to the port; if connection fails, it's available
    if command_exists nc; then
        # Use nc (netcat) if available
        ! nc -z 127.0.0.1 "$port" 2>/dev/null
    else
        # Fallback using /dev/tcp (bash builtin)
        ! bash -c "</dev/tcp/127.0.0.1/$port" 2>/dev/null
    fi
}

# Check if port is in use
is_port_in_use() {
    local port="$1"
    ! is_port_available "$port"
}

# ============================================================================
# PORT OWNERSHIP DETECTION
# ============================================================================

# Get PID of process using a specific port
get_port_listener_pid() {
    local port="$1"

    if ! is_valid_port "$port"; then
        return 1
    fi

    # Try lsof first (macOS and most Linux systems)
    if command_exists lsof; then
        lsof -nP -iTCP:"$port" -sTCP:LISTEN -t 2>/dev/null | head -1
        return 0
    fi

    # Fallback to ss (Linux, doesn't work on macOS)
    if command_exists ss; then
        ss -ltnp 2>/dev/null | grep ":$port " | awk '{print $NF}' | cut -d'/' -f1 | head -1
        return 0
    fi

    # Last resort: netstat (deprecated on newer systems)
    if command_exists netstat; then
        netstat -an 2>/dev/null | grep "LISTEN.*:$port" | head -1
        return 0
    fi

    return 1
}

# Get process name and command for a PID
get_process_info() {
    local pid="$1"

    if ! is_integer "$pid"; then
        return 1
    fi

    if ! is_running "$pid"; then
        return 1
    fi

    # Get process name
    local proc_name proc_cmd

    if command_exists ps; then
        proc_name=$(ps -p "$pid" -o comm= 2>/dev/null || echo "unknown")
        proc_cmd=$(ps -p "$pid" -o args= 2>/dev/null || echo "")

        echo "PID: $pid"
        echo "Process: $proc_name"
        echo "Command: $proc_cmd"
    fi
}

# Check if port is listening (with full details)
check_port_usage() {
    local port="$1"

    if ! is_valid_port "$port"; then
        error "Invalid port number: $port"
        return 1
    fi

    if is_port_available "$port"; then
        success "Port $port is available"
        return 0
    fi

    local pid
    pid=$(get_port_listener_pid "$port" || echo "")

    if [[ -z "$pid" ]]; then
        warn "Port $port is in use, but process information unavailable"
        return 1
    fi

    error "Port $port is in use:"
    get_process_info "$pid" | sed 's/^/  /'

    return 1
}

# ============================================================================
# PORT CONFLICT REMEDIATION
# ============================================================================

# Find an available port starting from base_port
find_available_port() {
    local base_port="$1"
    local max_attempts="${2:-100}"

    if ! is_valid_port "$base_port"; then
        error "Invalid base port: $base_port"
        return 1
    fi

    local port="$base_port"
    local attempts=0

    while [[ $attempts -lt $max_attempts ]]; do
        if is_port_available "$port"; then
            echo "$port"
            return 0
        fi

        port=$((port + 1))
        attempts=$((attempts + 1))

        # Wrap around at port 65535
        if [[ $port -gt 65535 ]]; then
            port=1024
        fi
    done

    error "Could not find available port starting from $base_port"
    return 1
}

# Check for common port conflicts and suggest alternatives
suggest_port_alternatives() {
    local port="$1"

    if is_port_available "$port"; then
        return 0
    fi

    info "Attempting to find alternative ports..."

    # Suggest nearby available ports
    local test_port alt_ports

    for offset in 1 2 5 10 50 100; do
        test_port=$((port + offset))
        if is_valid_port "$test_port" && is_port_available "$test_port"; then
            alt_ports="$alt_ports $test_port"
        fi
    done

    if [[ -n "${alt_ports:-}" ]]; then
        warn "Suggested alternative ports:$alt_ports"
    else
        warn "Could not find nearby available ports"
    fi
}

# ============================================================================
# MULTI-PORT CHECKING (for multi-endpoint services)
# ============================================================================

# Check multiple ports at once.
# Pass ports as positional args (avoids bash 4.3+ nameref; macOS ships bash 3.2):
#   check_ports 4100 4104 7700
# Returns the number of conflicts as the exit status (capped at 255).
check_ports() {
    local conflicts=0
    local port

    for port in "$@"; do
        if ! check_port_usage "$port"; then
            conflicts=$((conflicts + 1))
        fi
    done

    return $(( conflicts > 255 ? 255 : conflicts ))
}

# Find available ports for a service with multiple endpoints
find_available_ports() {
    local base_port="$1"
    local num_ports="${2:-1}"
    local available_ports=()

    for ((i = 0; i < num_ports; i++)); do
        local test_port=$((base_port + i))

        if is_port_available "$test_port"; then
            available_ports+=("$test_port")
        fi
    done

    if [[ ${#available_ports[@]} -ne $num_ports ]]; then
        error "Could not find $num_ports consecutive available ports starting from $base_port"
        return 1
    fi

    printf '%s\n' "${available_ports[@]}"
}

# ============================================================================
# PORT-SPECIFIC PREDICATES
# ============================================================================

# Check if a port looks like it's running a web service
is_web_service_port() {
    local port="$1"

    if ! is_port_in_use "$port"; then
        return 1
    fi

    # Try to detect web service by checking HTTP response
    if command_exists curl; then
        local http_code
        http_code=$(curl --silent --max-time 2 -o /dev/null -w "%{http_code}" "http://127.0.0.1:$port/" 2>/dev/null || echo "000")

        # HTTP response codes 200-599 indicate a web service
        [[ "$http_code" =~ ^[2345][0-9]{2}$ ]]
    else
        # Can't determine without curl
        return 1
    fi
}

# Check if port is likely running Prismatic service
is_prismatic_port() {
    local port="$1"

    if ! is_port_in_use "$port"; then
        return 1
    fi

    # Try to hit /health.json endpoint. Capture the body once, then match
    # both markers against that string (piping into two greps would feed the
    # second grep from stdin, not from curl's output).
    if command_exists curl; then
        local response
        response=$(curl --silent --max-time 2 "http://127.0.0.1:$port/health.json" 2>/dev/null) || return 1
        [[ "$response" == *'"status"'* && "$response" == *'"instance_name"'* ]]
    else
        return 1
    fi
}

# ============================================================================
# PORT STATUS REPORTING
# ============================================================================

# Print port status in human-readable format
print_port_status() {
    local port="$1"
    local name="${2:-Service}"

    info "Port Status Report for $name (port $port)"
    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

    if is_port_available "$port"; then
        success "Port is available ✓"
    else
        error "Port is in use ✗"

        local pid
        pid=$(get_port_listener_pid "$port" || echo "")

        if [[ -n "$pid" ]]; then
            info ""
            info "Listening process details:"
            get_process_info "$pid" | sed 's/^/  /'
        fi

        info ""
        suggest_port_alternatives "$port"
    fi

    info "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# ============================================================================
# EXPORT FOR SUBSHELLS
# ============================================================================

export -f is_port_available is_port_in_use
export -f get_port_listener_pid get_process_info check_port_usage
export -f find_available_port suggest_port_alternatives
export -f check_ports find_available_ports
export -f is_web_service_port is_prismatic_port
export -f print_port_status
