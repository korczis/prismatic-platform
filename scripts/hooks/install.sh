#!/bin/bash
set -euo pipefail
# =============================================================================
# AIAD SIX SIGMA Git Hooks Installation Script
# =============================================================================
#
# Installs repo-managed git hooks with idempotent operation.
# Supports both core.hooksPath and .git/hooks installation methods.
#
# Usage:
#   ./scripts/hooks/install.sh [OPTIONS]
#
# Options:
#   --method=PATH|COPY    Installation method (default: PATH)
#   --force               Force reinstallation even if already installed
#   --verify              Verify installation only, don't install
#   --uninstall           Remove installed hooks
#   --help                Show this help message
#
# Environment:
#   AIAD_HOOKS_METHOD     Override installation method (PATH or COPY)
#
# =============================================================================
# Version: 1.0.0
# Author: AIAD SIX SIGMA Enforcement System
# =============================================================================

set -Eeuo pipefail

# -----------------------------------------------------------------------------
# Configuration
# -----------------------------------------------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
GITHOOKS_DIR="${REPO_ROOT}/.githooks"
GIT_HOOKS_DIR="${REPO_ROOT}/.git/hooks"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

# Hook files to install
HOOKS=(
    "pre-commit"
    "pre-push"
    "commit-msg"
)

# Default installation method
INSTALL_METHOD="${AIAD_HOOKS_METHOD:-PATH}"

# -----------------------------------------------------------------------------
# Helper Functions
# -----------------------------------------------------------------------------

log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[OK]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

show_help() {
    cat << 'EOF'
AIAD SIX SIGMA Git Hooks Installation

Usage:
  ./scripts/hooks/install.sh [OPTIONS]

Options:
  --method=PATH|COPY    Installation method
                        PATH: Use git core.hooksPath (recommended)
                        COPY: Copy hooks to .git/hooks (legacy)
  --force               Force reinstallation
  --verify              Verify installation only
  --uninstall           Remove installed hooks
  --help                Show this help

Environment Variables:
  AIAD_HOOKS_METHOD     Override installation method

Examples:
  # Install with default method (core.hooksPath)
  ./scripts/hooks/install.sh

  # Install by copying to .git/hooks
  ./scripts/hooks/install.sh --method=COPY

  # Verify installation
  ./scripts/hooks/install.sh --verify

  # Force reinstall
  ./scripts/hooks/install.sh --force
EOF
}

check_prerequisites() {
    local errors=0

    # Check git
    if ! command -v git &> /dev/null; then
        log_error "git is not installed"
        errors=$((errors + 1))
    fi

    # Check we're in a git repository
    if ! git rev-parse --is-inside-work-tree &> /dev/null; then
        log_error "Not inside a git repository"
        errors=$((errors + 1))
    fi

    # Check hooks directory exists
    if [[ ! -d "${GITHOOKS_DIR}" ]]; then
        log_error "Hooks directory not found: ${GITHOOKS_DIR}"
        errors=$((errors + 1))
    fi

    # Check Elixir (for mix commands)
    if ! command -v elixir &> /dev/null; then
        log_warn "Elixir not installed - hook execution may fail"
    fi

    # Check mix
    if ! command -v mix &> /dev/null; then
        log_warn "mix not found - hook execution may fail"
    fi

    return $errors
}

make_hooks_executable() {
    log_info "Making hooks executable..."

    for hook in "${HOOKS[@]}"; do
        local hook_file="${GITHOOKS_DIR}/${hook}"
        local six_sigma_hook="${GITHOOKS_DIR}/${hook}-six-sigma"

        if [[ -f "${hook_file}" ]]; then
            chmod +x "${hook_file}"
        fi

        if [[ -f "${six_sigma_hook}" ]]; then
            chmod +x "${six_sigma_hook}"
        fi
    done

    # Also make the main six sigma hooks executable
    if [[ -f "${GITHOOKS_DIR}/pre-commit-six-sigma" ]]; then
        chmod +x "${GITHOOKS_DIR}/pre-commit-six-sigma"
    fi
    if [[ -f "${GITHOOKS_DIR}/pre-push-six-sigma" ]]; then
        chmod +x "${GITHOOKS_DIR}/pre-push-six-sigma"
    fi

    log_success "Hooks are executable"
}

install_with_path() {
    log_info "Installing hooks using core.hooksPath method..."

    # Set git hooks path
    git config core.hooksPath .githooks

    # Verify
    local configured_path
    configured_path=$(git config --get core.hooksPath 2>/dev/null || echo "")

    if [[ "${configured_path}" == ".githooks" ]]; then
        log_success "core.hooksPath set to .githooks"
        return 0
    else
        log_error "Failed to set core.hooksPath"
        return 1
    fi
}

install_with_copy() {
    log_info "Installing hooks using copy method..."

    # Ensure .git/hooks exists
    mkdir -p "${GIT_HOOKS_DIR}"

    for hook in "${HOOKS[@]}"; do
        local source_hook="${GITHOOKS_DIR}/${hook}"
        local target_hook="${GIT_HOOKS_DIR}/${hook}"

        if [[ -f "${source_hook}" ]]; then
            # Backup existing hook if it's not a symlink/copy of ours
            if [[ -f "${target_hook}" ]] && ! grep -q "AIAD SIX SIGMA" "${target_hook}" 2>/dev/null; then
                local backup="${target_hook}.backup.$(date +%Y%m%d%H%M%S)"
                mv "${target_hook}" "${backup}"
                log_warn "Backed up existing ${hook} to ${backup}"
            fi

            # Copy hook
            cp "${source_hook}" "${target_hook}"
            chmod +x "${target_hook}"
            log_success "Installed ${hook}"
        fi
    done

    return 0
}

verify_installation() {
    log_info "Verifying hook installation..."

    local errors=0
    local method=""

    # Check if using core.hooksPath
    local hooks_path
    hooks_path=$(git config --get core.hooksPath 2>/dev/null || echo "")

    if [[ "${hooks_path}" == ".githooks" ]]; then
        method="PATH"
        log_success "Using core.hooksPath: .githooks"

        # Verify hooks exist
        for hook in "${HOOKS[@]}"; do
            local hook_file="${GITHOOKS_DIR}/${hook}"
            if [[ -f "${hook_file}" ]]; then
                if [[ -x "${hook_file}" ]]; then
                    log_success "${hook}: installed and executable"
                else
                    log_warn "${hook}: exists but not executable"
                    errors=$((errors + 1))
                fi
            else
                log_warn "${hook}: not found"
            fi
        done
    else
        # Check .git/hooks
        method="COPY"

        for hook in "${HOOKS[@]}"; do
            local hook_file="${GIT_HOOKS_DIR}/${hook}"
            if [[ -f "${hook_file}" ]]; then
                if [[ -x "${hook_file}" ]]; then
                    log_success "${hook}: installed in .git/hooks"
                else
                    log_warn "${hook}: exists but not executable"
                    errors=$((errors + 1))
                fi
            else
                log_warn "${hook}: not installed"
                errors=$((errors + 1))
            fi
        done
    fi

    # Check for SIX SIGMA hooks
    if [[ -f "${GITHOOKS_DIR}/pre-commit-six-sigma" ]]; then
        log_success "SIX SIGMA pre-commit hook: available"
    else
        log_warn "SIX SIGMA pre-commit hook: not found"
    fi

    if [[ -f "${GITHOOKS_DIR}/pre-push-six-sigma" ]]; then
        log_success "SIX SIGMA pre-push hook: available"
    else
        log_warn "SIX SIGMA pre-push hook: not found"
    fi

    echo ""
    echo -e "${CYAN}Installation Method: ${method}${NC}"
    echo -e "${CYAN}Hooks Directory: ${GITHOOKS_DIR}${NC}"

    return $errors
}

uninstall_hooks() {
    log_info "Uninstalling hooks..."

    # Remove core.hooksPath if set
    local hooks_path
    hooks_path=$(git config --get core.hooksPath 2>/dev/null || echo "")

    if [[ "${hooks_path}" == ".githooks" ]]; then
        git config --unset core.hooksPath
        log_success "Removed core.hooksPath configuration"
    fi

    # Remove copied hooks
    for hook in "${HOOKS[@]}"; do
        local hook_file="${GIT_HOOKS_DIR}/${hook}"
        if [[ -f "${hook_file}" ]] && grep -q "AIAD SIX SIGMA\|prismatic" "${hook_file}" 2>/dev/null; then
            rm -f "${hook_file}"
            log_success "Removed ${hook} from .git/hooks"
        fi
    done

    log_success "Hooks uninstalled"
}

create_audit_directory() {
    local audit_dir="${REPO_ROOT}/.aiad/audit"

    if [[ ! -d "${audit_dir}" ]]; then
        mkdir -p "${audit_dir}"
        log_info "Created audit directory: ${audit_dir}"
    fi

    # Create bypass log if it doesn't exist
    local bypass_log="${audit_dir}/bypass.log"
    if [[ ! -f "${bypass_log}" ]]; then
        touch "${bypass_log}"
        log_info "Created bypass log: ${bypass_log}"
    fi
}

# -----------------------------------------------------------------------------
# Main Script
# -----------------------------------------------------------------------------

main() {
    local force=false
    local verify_only=false
    local uninstall=false

    # Parse arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            --method=*)
                INSTALL_METHOD="${1#*=}"
                shift
                ;;
            --force)
                force=true
                shift
                ;;
            --verify)
                verify_only=true
                shift
                ;;
            --uninstall)
                uninstall=true
                shift
                ;;
            --help|-h)
                show_help
                exit 0
                ;;
            *)
                log_error "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done

    echo ""
    echo -e "${CYAN}============================================================${NC}"
    echo -e "${CYAN}   AIAD SIX SIGMA Git Hooks Installation${NC}"
    echo -e "${CYAN}============================================================${NC}"
    echo ""

    # Change to repo root
    cd "${REPO_ROOT}"

    # Check prerequisites
    if ! check_prerequisites; then
        log_error "Prerequisites check failed"
        exit 1
    fi

    # Handle uninstall
    if [[ "${uninstall}" == true ]]; then
        uninstall_hooks
        exit 0
    fi

    # Handle verify only
    if [[ "${verify_only}" == true ]]; then
        if verify_installation; then
            log_success "Installation verified"
            exit 0
        else
            log_error "Installation verification failed"
            exit 1
        fi
    fi

    # Check if already installed (unless force)
    if [[ "${force}" != true ]]; then
        local hooks_path
        hooks_path=$(git config --get core.hooksPath 2>/dev/null || echo "")

        if [[ "${hooks_path}" == ".githooks" ]]; then
            log_info "Hooks already installed (use --force to reinstall)"
            verify_installation
            exit 0
        fi
    fi

    # Make hooks executable
    make_hooks_executable

    # Create audit directory
    create_audit_directory

    # Install based on method
    case "${INSTALL_METHOD^^}" in
        PATH)
            install_with_path
            ;;
        COPY)
            install_with_copy
            ;;
        *)
            log_error "Unknown installation method: ${INSTALL_METHOD}"
            log_info "Valid methods: PATH, COPY"
            exit 1
            ;;
    esac

    # Verify installation
    echo ""
    verify_installation

    echo ""
    echo -e "${GREEN}============================================================${NC}"
    echo -e "${GREEN}   AIAD SIX SIGMA Hooks Installation Complete${NC}"
    echo -e "${GREEN}============================================================${NC}"
    echo ""
    echo "The following enforcement is now active:"
    echo "  - pre-commit: Fast quality checks before commit"
    echo "  - pre-push: Full SIX SIGMA enforcement before push"
    echo ""
    echo "Bypass Policy:"
    echo "  - Set AIAD_SIX_SIGMA_BYPASS=1 to bypass (audit logged)"
    echo "  - All bypasses are logged to .aiad/audit/bypass.log"
    echo "  - CI will FAIL if bypass was used (unless whitelisted)"
    echo ""
    echo "To verify installation:"
    echo "  ./scripts/hooks/install.sh --verify"
    echo ""
}

main "$@"
