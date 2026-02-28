#!/bin/bash

# GitLab Automation Validation Script
# Purpose: Comprehensive validation of GitLab automation system
# Version: 1.0.0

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

# Validation status
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0

# Logging functions
log_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

log_success() {
    echo -e "${GREEN}✅ $1${NC}"
    ((PASSED_CHECKS++))
}

log_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

log_error() {
    echo -e "${RED}❌ $1${NC}"
    ((FAILED_CHECKS++))
}

check() {
    ((TOTAL_CHECKS++))
    if $1; then
        log_success "$2"
        return 0
    else
        log_error "$2"
        return 1
    fi
}

# Banner
echo -e "${BLUE}"
cat << "EOF"
╔══════════════════════════════════════════════════════════╗
║           GitLab Automation Validation Suite            ║
║              AIAD Ecosystem Integration                  ║
╚══════════════════════════════════════════════════════════╝
EOF
echo -e "${NC}"

# Validation functions
validate_directory_structure() {
    [[ -d "${AIAD_ROOT}/agents" ]] && \
    [[ -d "${AIAD_ROOT}/commands" ]] && \
    [[ -d "${AIAD_ROOT}/workflows" ]] && \
    [[ -d "${AIAD_ROOT}/pipelines" ]] && \
    [[ -d "${AIAD_ROOT}/automation" ]]
}

validate_agents() {
    [[ -f "${AIAD_ROOT}/agents/gitlab-auto-sync-orchestrator.agent.md" ]] && \
    [[ -f "${AIAD_ROOT}/agents/session-to-issue-automator.agent.md" ]] && \
    [[ -f "${AIAD_ROOT}/agents/brainstorm-to-wiki-automator.agent.md" ]]
}

validate_workflows() {
    [[ -f "${AIAD_ROOT}/workflows/gitlab-auto-sync-master-workflow.workflow.md" ]]
}

validate_pipelines() {
    [[ -f "${AIAD_ROOT}/pipelines/session-to-gitlab-pipeline.pipe.md" ]] && \
    [[ -f "${AIAD_ROOT}/pipelines/brainstorm-to-wiki-pipeline.pipe.md" ]]
}

validate_commands() {
    [[ -f "${AIAD_ROOT}/commands/gitlab-auto-sync.cmd.md" ]]
}

validate_environment() {
    [[ -n "${GITLAB_TOKEN:-}" ]] && [[ -n "${GITLAB_PROJECT_ID:-}" ]]
}

validate_tools() {
    command -v git >/dev/null 2>&1 && \
    command -v curl >/dev/null 2>&1 && \
    command -v jq >/dev/null 2>&1
}

validate_gitlab_connectivity() {
    if [[ -n "${GITLAB_TOKEN:-}" ]]; then
        curl -s --header "PRIVATE-TOKEN: ${GITLAB_TOKEN}" \
            "https://gitlab.com/api/v4/user" >/dev/null 2>&1
    else
        return 1
    fi
}

validate_session_context_monitoring() {
    [[ -d "${PROJECT_ROOT}/.claude/session-context" ]]
}

validate_automation_directories() {
    [[ -d "${AIAD_ROOT}/automation/templates" ]] && \
    [[ -d "${AIAD_ROOT}/automation/scripts" ]] && \
    [[ -d "${AIAD_ROOT}/automation/logs" ]] && \
    [[ -d "${AIAD_ROOT}/automation/queue" ]] && \
    [[ -d "${AIAD_ROOT}/automation/config" ]]
}

# Run validation checks
log_info "Starting GitLab automation validation..."
echo

log_info "🏗️  Infrastructure Validation"
check validate_directory_structure "AIAD directory structure exists"
check validate_automation_directories "Automation directories created"
check validate_session_context_monitoring "Session context directory exists"
echo

log_info "🤖 Agent Validation"
check validate_agents "All GitLab automation agents present"
echo

log_info "⚡ Workflow Validation"
check validate_workflows "Master workflow defined"
check validate_pipelines "Session-to-GitLab and Brainstorm-to-Wiki pipelines defined"
echo

log_info "📝 Command Validation"
check validate_commands "GitLab auto-sync command defined"
echo

log_info "🔧 Environment Validation"
check validate_tools "Required tools (git, curl, jq) available"
if check validate_environment "GitLab environment variables set"; then
    check validate_gitlab_connectivity "GitLab API connectivity confirmed"
else
    log_warning "GITLAB_TOKEN and GITLAB_PROJECT_ID not set - manual configuration required"
fi
echo

# Summary
log_info "📊 Validation Summary"
echo -e "${BLUE}Total Checks: ${TOTAL_CHECKS}${NC}"
echo -e "${GREEN}Passed: ${PASSED_CHECKS}${NC}"
echo -e "${RED}Failed: ${FAILED_CHECKS}${NC}"

SUCCESS_RATE=$(( (PASSED_CHECKS * 100) / TOTAL_CHECKS ))
echo -e "${BLUE}Success Rate: ${SUCCESS_RATE}%${NC}"

echo
if [[ $FAILED_CHECKS -eq 0 ]]; then
    log_success "🎉 GitLab automation system validation PASSED!"
    log_info "System is ready for production deployment"

    echo
    log_info "🚀 Next Steps:"
    echo "1. Configure environment variables (if not done):"
    echo "   export GITLAB_TOKEN='***REMOVED***'"
    echo "   export GITLAB_PROJECT_ID='your-project'"
    echo
    echo "2. Test automation:"
    echo "   /gitlab-auto-sync status"
    echo "   /gitlab-auto-sync validate"
    echo
    echo "3. Start automation:"
    echo "   /gitlab-auto-sync start"

    exit 0
else
    log_error "🚨 GitLab automation system validation FAILED!"
    log_info "Please address the failed checks above before proceeding"
    exit 1
fi