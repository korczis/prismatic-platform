#!/bin/bash
# Prismatic Platform Service Management
# OS Detection and Platform-Specific Functions
#
# Usage: source "$(dirname "$0")/lib/os.sh"

# NOTE: This is a sourced library — do NOT set "set -euo pipefail" here.
# Doing so would mutate the calling shell's error-handling options. Strict mode
# is owned by the executable entry-point scripts (prismatic-service, run-*.sh).

# Requires common.sh to be loaded first
# (No explicit check here to avoid circular dependencies)

# ============================================================================
# OS DETECTION
# ============================================================================

# Detect operating system
detect_os() {
    case "$(uname -s)" in
        Darwin*)
            echo "macos"
            ;;
        Linux*)
            echo "linux"
            ;;
        MINGW*|MSYS*)
            echo "windows"
            ;;
        *)
            echo "unknown"
            ;;
    esac
}

# Get OS or die if unsupported
get_os() {
    local os
    os=$(detect_os)

    if [[ "$os" == "unknown" ]]; then
        die "Unsupported operating system: $(uname -s)"
    fi

    echo "$os"
}

# Check if running on macOS
is_macos() {
    [[ "$(detect_os)" == "macos" ]]
}

# Check if running on Linux
is_linux() {
    [[ "$(detect_os)" == "linux" ]]
}

# ============================================================================
# ARCHITECTURE DETECTION
# ============================================================================

# Detect CPU architecture
detect_arch() {
    case "$(uname -m)" in
        x86_64|amd64)
            echo "x86_64"
            ;;
        aarch64|arm64)
            echo "arm64"
            ;;
        *)
            uname -m
            ;;
    esac
}

# Get architecture
get_arch() {
    detect_arch
}

# Check if running on ARM64
is_arm64() {
    [[ "$(detect_arch)" == "arm64" ]]
}

# Check if running on Intel x86_64
is_x86_64() {
    [[ "$(detect_arch)" == "x86_64" ]]
}

# ============================================================================
# MACOS-SPECIFIC FUNCTIONS
# ============================================================================

# Get Homebrew prefix (Intel or Apple Silicon)
get_homebrew_prefix() {
    if command_exists brew; then
        brew --prefix
    elif [[ -d /opt/homebrew ]]; then
        # Apple Silicon default
        echo "/opt/homebrew"
    elif [[ -d /usr/local ]]; then
        # Intel default
        echo "/usr/local"
    else
        return 1
    fi
}

# Check if running under Rosetta 2 (Apple Silicon running Intel binaries)
is_rosetta2() {
    if ! is_macos; then
        return 1
    fi

    # Check for Rosetta 2 indicator
    if sysctl -a 2>/dev/null | grep -q "sysctl.proc_translated = 1"; then
        return 0
    fi

    return 1
}

# Get macOS version
get_macos_version() {
    if is_macos; then
        sw_vers -productVersion
    fi
}

# Check if Homebrew is installed
has_homebrew() {
    command_exists brew
}

# Check if a Homebrew formula is installed
is_homebrew_installed() {
    local formula="$1"

    if ! has_homebrew; then
        return 1
    fi

    brew list "$formula" >/dev/null 2>&1
}

# Check if a Homebrew service is running
is_homebrew_service_running() {
    local service="$1"

    if ! has_homebrew; then
        return 1
    fi

    brew services list 2>/dev/null | grep "^$service" | grep -q "started"
}

# ============================================================================
# LINUX-SPECIFIC FUNCTIONS
# ============================================================================

# Detect Linux distribution
detect_distro() {
    if [[ -f /etc/os-release ]]; then
        # freedesktop.org standard
        . /etc/os-release
        echo "${ID:-unknown}"
    elif [[ -f /etc/redhat-release ]]; then
        echo "rhel"
    elif [[ -f /etc/debian_version ]]; then
        echo "debian"
    else
        echo "unknown"
    fi
}

# Check if running on Debian/Ubuntu
is_debian_based() {
    [[ "$(detect_distro)" =~ ^(debian|ubuntu)$ ]]
}

# Check if running on RedHat-based distro
is_redhat_based() {
    [[ "$(detect_distro)" =~ ^(rhel|fedora|centos)$ ]]
}

# Check if running on Arch
is_arch_linux() {
    [[ "$(detect_distro)" == "arch" ]]
}

# Check if systemd is available
has_systemd() {
    command_exists systemctl
}

# Check if a systemd service is installed
is_systemd_service_installed() {
    local service="$1"

    systemctl list-unit-files 2>/dev/null | grep -q "^$service"
}

# Check if a systemd service is running
is_systemd_service_running() {
    local service="$1"
    local scope="${2:-system}"

    if [[ "$scope" == "user" ]]; then
        systemctl --user is-active "$service" >/dev/null 2>&1
    else
        systemctl is-active "$service" >/dev/null 2>&1
    fi
}

# Get systemd service status
get_systemd_service_status() {
    local service="$1"
    local scope="${2:-system}"

    if [[ "$scope" == "user" ]]; then
        systemctl --user status "$service" 2>/dev/null || echo "inactive"
    else
        systemctl status "$service" 2>/dev/null || echo "inactive"
    fi
}

# ============================================================================
# PATH & ENVIRONMENT SETUP
# ============================================================================

# Enhance PATH for development tools
enhance_path_for_dev_tools() {
    local new_path="$PATH"

    # asdf (version manager)
    if [[ -d ~/.asdf/shims ]]; then
        new_path="$HOME/.asdf/shims:$new_path"
    fi

    # mise (modern version manager)
    if [[ -d ~/.local/share/mise/shims ]]; then
        new_path="$HOME/.local/share/mise/shims:$new_path"
    fi

    # Homebrew paths (macOS)
    if is_macos; then
        local homebrew_prefix
        homebrew_prefix=$(get_homebrew_prefix 2>/dev/null || echo "")

        if [[ -n "$homebrew_prefix" ]]; then
            new_path="$homebrew_prefix/bin:$homebrew_prefix/sbin:$new_path"
        fi
    fi

    # Local bin
    if [[ -d ~/.local/bin ]]; then
        new_path="$HOME/.local/bin:$new_path"
    fi

    echo "$new_path"
}

# Set up development environment
setup_dev_environment() {
    export PATH="$(enhance_path_for_dev_tools)"

    # Add any other environment setup needed
    if is_macos; then
        # macOS-specific setup
        :
    elif is_linux; then
        # Linux-specific setup
        :
    fi
}

# ============================================================================
# SHELL DETECTION
# ============================================================================

# Detect current shell
detect_shell() {
    basename "$SHELL"
}

# Check if running in Bash
is_bash() {
    [[ -n "${BASH_VERSION:-}" ]]
}

# Check if running in Zsh
is_zsh() {
    [[ -n "${ZSH_VERSION:-}" ]]
}

# ============================================================================
# XDEBUG / FILE PATH UTILITIES
# ============================================================================

# Expand tilde in path
expand_tilde() {
    local path="$1"
    path="${path/#\~/$HOME}"
    path="${path/#\~+/$PWD}"
    echo "$path"
}

# Get absolute path
absolute_path() {
    local path="$1"

    # Expand tilde first
    path=$(expand_tilde "$path")

    # Use Python if available (most portable). Pass the path as argv[1] — never
    # interpolate it into the program text, or a single quote in the path becomes
    # a shell/Python injection vector.
    if command_exists python3; then
        python3 -c 'import os, sys; print(os.path.abspath(sys.argv[1]))' "$path"
    elif command_exists python; then
        python -c 'import os, sys; print(os.path.abspath(sys.argv[1]))' "$path"
    else
        # Fallback: basic implementation
        if [[ "$path" = /* ]]; then
            echo "$path"
        else
            echo "$PWD/$path"
        fi
    fi
}

# Check if path is accessible
is_path_accessible() {
    local path="$1"
    local mode="${2:-r}"  # r=readable, w=writable, x=executable

    case "$mode" in
        r) [[ -r "$path" ]] ;;
        w) [[ -w "$path" ]] ;;
        x) [[ -x "$path" ]] ;;
        *) [[ -e "$path" ]] ;;
    esac
}

# ============================================================================
# PERMISSION UTILITIES
# ============================================================================

# Check if running as root/admin
is_root() {
    [[ "$EUID" -eq 0 ]]
}

# Require root/sudo for current operation
require_root() {
    if ! is_root; then
        die "This operation requires root/sudo privileges"
    fi
}

# Check if user has permission to write to directory
can_write_dir() {
    local dir="$1"

    if [[ ! -d "$dir" ]]; then
        # Check parent directory
        dir="$(dirname "$dir")"
    fi

    [[ -w "$dir" ]]
}

# ============================================================================
# EXPORT FOR SUBSHELLS
# ============================================================================

export -f detect_os get_os is_macos is_linux
export -f detect_arch get_arch is_arm64 is_x86_64
export -f get_homebrew_prefix is_rosetta2 get_macos_version
export -f has_homebrew is_homebrew_installed is_homebrew_service_running
export -f detect_distro is_debian_based is_redhat_based is_arch_linux
export -f has_systemd is_systemd_service_installed is_systemd_service_running get_systemd_service_status
export -f enhance_path_for_dev_tools setup_dev_environment
export -f detect_shell is_bash is_zsh
export -f expand_tilde absolute_path is_path_accessible
export -f is_root require_root can_write_dir
