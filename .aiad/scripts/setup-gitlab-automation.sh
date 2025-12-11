#!/bin/bash

# GitLab Automation Setup Script
# Version: 1.0.0
# Purpose: Setup automatic GitLab integration for AIAD workflows

set -euo pipefail

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/../../.." && pwd)"
AIAD_ROOT="${PROJECT_ROOT}/.aiad"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

log_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

log_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Banner
echo -e "${BLUE}"
cat << "EOF"
╔═══════════════════════════════════════════════════════╗
║              GitLab Automation Setup                 ║
║         AIAD Ecosystem Integration v1.0.0            ║
╚═══════════════════════════════════════════════════════╝
EOF
echo -e "${NC}"

# Environment validation
validate_environment() {
    log_info "Validating environment..."

    # Check if in correct directory
    if [[ ! -f "${PROJECT_ROOT}/mix.exs" ]]; then
        log_error "Must be run from Prismatic Platform root directory"
        exit 1
    fi

    # Check for required tools
    for tool in mix git curl jq; do
        if ! command -v "$tool" &> /dev/null; then
            log_error "Required tool '$tool' not found"
            exit 1
        fi
    done

    # Check GitLab configuration
    if [[ -z "${GITLAB_TOKEN:-}" ]]; then
        log_warning "GITLAB_TOKEN not set - will need manual configuration"
    fi

    if [[ -z "${GITLAB_PROJECT_ID:-}" ]]; then
        log_warning "GITLAB_PROJECT_ID not set - will need manual configuration"
    fi

    log_success "Environment validation complete"
}

# Create automation directories
setup_directories() {
    log_info "Setting up automation directories..."

    local dirs=(
        "${AIAD_ROOT}/automation"
        "${AIAD_ROOT}/automation/templates"
        "${AIAD_ROOT}/automation/scripts"
        "${AIAD_ROOT}/automation/logs"
        "${AIAD_ROOT}/automation/queue"
        "${AIAD_ROOT}/automation/config"
    )

    for dir in "${dirs[@]}"; do
        if [[ ! -d "$dir" ]]; then
            mkdir -p "$dir"
            log_success "Created directory: $dir"
        fi
    done
}

# Main setup function
main() {
    echo
    log_info "Starting GitLab automation setup..."

    validate_environment
    setup_directories

    echo
    log_success "GitLab automation setup complete!"
    echo
    echo -e "${BLUE}Next Steps:${NC}"
    echo "1. Configure environment variables:"
    echo "   export GITLAB_TOKEN='***REMOVED***'"
    echo "   export GITLAB_PROJECT_ID='your-project'"
    echo
    echo "2. Start automation:"
    echo "   .aiad/automation/start-automation.sh"
    echo
    echo "3. Test with:"
    echo "   /gitlab-auto-sync status"
    echo
    log_info "Documentation: .aiad/agents/gitlab-auto-sync-orchestrator.agent.md"
    echo
}

# Run main function
main "$@"