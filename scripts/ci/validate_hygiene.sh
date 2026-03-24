#!/usr/bin/env bash

# ==============================================================================
# PRISMATIC PLATFORM - CI/CD HYGIENE VALIDATION SCRIPT
# ==============================================================================
#
# Purpose: Validate repository hygiene in CI/CD pipelines
# Doctrine: NO MERCY, NO DOUBTS, NO WAY BACK
# Author: Claude Code + Tomáš Korcak
# Version: 1.0.0
# Created: 2026-03-12
#
# This script ensures CI/CD builds fail if ANY Apple metadata contamination
# is detected, implementing zero-tolerance policy for contaminated builds.
#
# EXIT CODES:
# 0 - Clean repository (no contamination)
# 1 - Contamination detected (fail build)
# 2 - Script error or missing dependencies
#
# ==============================================================================

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m'

# Script configuration
readonly SCRIPT_NAME="validate_hygiene.sh"
readonly VERSION="1.0.0"
readonly CI_LOG_PREFIX="[HYGIENE-CI]"

# Environment detection
readonly CI_ENVIRONMENT="${CI:-false}"
readonly GITHUB_ACTIONS="${GITHUB_ACTIONS:-false}"
readonly GITLAB_CI="${GITLAB_CI:-false}"

# Repository root detection
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
readonly REPO_ROOT

# ==============================================================================
# CI/CD LOGGING FUNCTIONS
# ==============================================================================

ci_log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp="$(date '+%Y-%m-%d %H:%M:%S UTC')"

    # Format for different CI systems
    if [[ "${GITHUB_ACTIONS}" == "true" ]]; then
        case "${level}" in
            "ERROR")
                echo "::error::${message}"
                ;;
            "WARNING")
                echo "::warning::${message}"
                ;;
            "NOTICE")
                echo "::notice::${message}"
                ;;
            *)
                echo "${CI_LOG_PREFIX} [${level}] ${message}"
                ;;
        esac
    elif [[ "${GITLAB_CI}" == "true" ]]; then
        # GitLab CI format
        echo -e "\e[0K${CI_LOG_PREFIX} [${level}] ${message}"
    else
        # Standard format
        echo -e "${timestamp} ${CI_LOG_PREFIX} [${level}] ${message}"
    fi
}

ci_info() {
    ci_log "INFO" "${BLUE}$*${NC}"
}

ci_success() {
    ci_log "SUCCESS" "${GREEN}$*${NC}"
}

ci_warning() {
    ci_log "WARNING" "${YELLOW}$*${NC}"
}

ci_error() {
    ci_log "ERROR" "${RED}$*${NC}"
}

ci_critical() {
    ci_log "CRITICAL" "${RED}🚨 $*${NC}"
}

# ==============================================================================
# CI/CD ENVIRONMENT DETECTION
# ==============================================================================

detect_ci_environment() {
    ci_info "🔍 Detecting CI/CD environment..."

    if [[ "${GITHUB_ACTIONS}" == "true" ]]; then
        ci_info "Environment: GitHub Actions"
        ci_info "  Workflow: ${GITHUB_WORKFLOW:-unknown}"
        ci_info "  Job: ${GITHUB_JOB:-unknown}"
        ci_info "  Run ID: ${GITHUB_RUN_ID:-unknown}"
    elif [[ "${GITLAB_CI}" == "true" ]]; then
        ci_info "Environment: GitLab CI"
        ci_info "  Pipeline ID: ${CI_PIPELINE_ID:-unknown}"
        ci_info "  Job ID: ${CI_JOB_ID:-unknown}"
        ci_info "  Stage: ${CI_JOB_STAGE:-unknown}"
    elif [[ "${CI_ENVIRONMENT}" == "true" ]]; then
        ci_info "Environment: Generic CI"
    else
        ci_info "Environment: Local development"
    fi

    ci_info "Repository: ${REPO_ROOT}"
}

# ==============================================================================
# CONTAMINATION PATTERNS AND DETECTION
# ==============================================================================

# Comprehensive contamination patterns
declare -ra CONTAMINATION_PATTERNS=(
    # Apple metadata
    "._*"                    # AppleDouble resource fork files
    ".DS_Store"             # Finder metadata
    ".DS_Store?"            # Finder metadata variants
    ".AppleDouble"          # AppleDouble directory
    ".LSOverride"           # Launch Services override
    "Icon"                  # Custom folder icons
    "Icon?"                 # Icon variants
    ".VolumeIcon.icns"      # Volume icons
    ".Spotlight-V100"       # Spotlight metadata
    ".Spotlight-*"          # Spotlight variants
    ".fseventsd"           # File system events
    ".Trashes"             # Trash metadata
    ".apdisk"              # Network disk images
    ".com.apple.timemachine.donotpresent"  # Time Machine
    ".DocumentRevisions-V100"              # Document versions
    ".FBCIndex"            # Folder attributes
    ".FBCLockFolder"       # Folder lock
    ".localized"           # Localization markers
    # Windows metadata
    "Thumbs.db"
    "ehthumbs.db"
    "desktop.ini"
    "Desktop.ini"
    "thumbcache*.db"
    # IDE/Editor metadata
    ".directory"           # KDE folder metadata
    "*~"                   # Backup files
    "*.swp"                # Vim swap files
    "*.swo"                # Vim swap files
    ".*.sw?"               # Vim swap variants
)

scan_contamination_ci() {
    ci_info "🔍 Scanning repository for contamination..."

    local total_contamination=0
    local contamination_details=()

    # Use find with specific patterns for CI efficiency
    for pattern in "${CONTAMINATION_PATTERNS[@]}"; do
        local count=0
        local files=()

        # Use find with proper null handling
        # Exclude git submodules (garden/), build artifacts (_build/, deps/), and node_modules
        while IFS= read -r -d '' file; do
            files+=("${file}")
            ((count++))
            ((total_contamination++))
        done < <(find "${REPO_ROOT}" \
            -path "${REPO_ROOT}/garden" -prune -o \
            -path "${REPO_ROOT}/_build" -prune -o \
            -path "${REPO_ROOT}/deps" -prune -o \
            -path "${REPO_ROOT}/.git" -prune -o \
            -path "*/node_modules" -prune -o \
            -name "${pattern}" -type f -print0 2>/dev/null)

        if [[ ${count} -gt 0 ]]; then
            ci_warning "Found ${count} files matching pattern: ${pattern}"
            contamination_details+=("${pattern}:${count}")

            # In CI, show first few examples
            local shown=0
            for file in "${files[@]}"; do
                if [[ ${shown} -lt 3 ]]; then
                    relative_path="${file#${REPO_ROOT}/}"
                    ci_error "  CONTAMINATED: ${relative_path}"
                    ((shown++))
                elif [[ ${shown} -eq 3 && ${count} -gt 3 ]]; then
                    ci_error "  ... and $((count - 3)) more files"
                    break
                fi
            done
        fi
    done

    # Generate CI artifact with contamination details
    if [[ ${total_contamination} -gt 0 ]]; then
        generate_contamination_report "${contamination_details[@]}"
    fi

    return ${total_contamination}
}

# ==============================================================================
# CI ARTIFACT GENERATION
# ==============================================================================

generate_contamination_report() {
    local contamination_details=("$@")
    local report_file="${REPO_ROOT}/hygiene_contamination_report.json"

    ci_info "📝 Generating contamination report: ${report_file}"

    # Create JSON report
    cat > "${report_file}" <<EOF
{
  "timestamp": "$(date -u '+%Y-%m-%dT%H:%M:%S.%3NZ')",
  "repository": "${REPO_ROOT}",
  "ci_environment": {
    "github_actions": ${GITHUB_ACTIONS},
    "gitlab_ci": ${GITLAB_CI},
    "generic_ci": ${CI_ENVIRONMENT},
    "workflow": "${GITHUB_WORKFLOW:-}",
    "job": "${GITHUB_JOB:-}${CI_JOB_NAME:-}",
    "run_id": "${GITHUB_RUN_ID:-}${CI_PIPELINE_ID:-}"
  },
  "contamination": {
EOF

    local first=true
    for detail in "${contamination_details[@]}"; do
        local pattern="${detail%%:*}"
        local count="${detail##*:}"

        if [[ "${first}" == "true" ]]; then
            first=false
        else
            echo "," >> "${report_file}"
        fi

        echo "    \"${pattern}\": ${count}" >> "${report_file}"
    done

    cat >> "${report_file}" <<EOF
  },
  "total_contaminated_files": ${total_contamination:-0},
  "remediation": {
    "emergency_cleanup": "./scripts/hygiene/emergency_cleanup.sh --all --force",
    "mix_task": "mix hygiene.clean --all --force",
    "prevention": "Configure .gitignore and pre-commit hooks"
  },
  "doctrine": "NO MERCY, NO DOUBTS, NO WAY BACK"
}
EOF

    # Make report available as CI artifact
    if [[ "${GITHUB_ACTIONS}" == "true" ]]; then
        echo "HYGIENE_REPORT_PATH=${report_file}" >> "${GITHUB_ENV}"
        echo "::set-output name=contamination_report::${report_file}"
    elif [[ "${GITLAB_CI}" == "true" ]]; then
        # GitLab CI artifacts are handled via .gitlab-ci.yml
        echo "Generated contamination report at: ${report_file}"
    fi
}

# ==============================================================================
# GITIGNORE VALIDATION
# ==============================================================================

validate_gitignore_ci() {
    local gitignore_file="${REPO_ROOT}/.gitignore"

    ci_info "🔍 Validating .gitignore Apple metadata coverage..."

    if [[ ! -f "${gitignore_file}" ]]; then
        ci_error ".gitignore file not found"
        return 1
    fi

    local missing_patterns=()
    local essential_patterns=(
        "._*"
        ".DS_Store"
        "Thumbs.db"
        ".AppleDouble"
        ".LSOverride"
    )

    for pattern in "${essential_patterns[@]}"; do
        # Use exact match or wildcard match
        if ! grep -qE "^${pattern}$|^\*\*/${pattern}$|^${pattern//\*/.*}$" "${gitignore_file}" 2>/dev/null; then
            missing_patterns+=("${pattern}")
        fi
    done

    if [[ ${#missing_patterns[@]} -gt 0 ]]; then
        ci_warning ".gitignore missing essential Apple metadata patterns:"
        for pattern in "${missing_patterns[@]}"; do
            ci_warning "  MISSING: ${pattern}"
        done
        return 1
    else
        ci_success "✅ .gitignore has proper Apple metadata coverage"
        return 0
    fi
}

# ==============================================================================
# CI/CD FAILURE HANDLING
# ==============================================================================

fail_build_with_contamination() {
    local total_contamination="$1"

    ci_critical "BUILD FAILED - Apple metadata contamination detected"
    ci_critical "Total contaminated files: ${total_contamination}"

    # Show CI-specific remediation
    show_ci_remediation()

    # Set CI failure indicators
    if [[ "${GITHUB_ACTIONS}" == "true" ]]; then
        echo "::set-output name=hygiene_status::failed"
        echo "::set-output name=contaminated_files::${total_contamination}"
        # Fail the step
        echo "::error::Repository hygiene validation failed with ${total_contamination} contaminated files"
    elif [[ "${GITLAB_CI}" == "true" ]]; then
        # GitLab CI will fail based on exit code
        echo "HYGIENE_STATUS=failed" >> hygiene.env
        echo "CONTAMINATED_FILES=${total_contamination}" >> hygiene.env
    fi

    return 1
}

show_ci_remediation() {
    cat <<EOF

${RED}╔══════════════════════════════════════════════════════════════════════════════╗
║                         🚨 CI BUILD FAILURE - CONTAMINATION 🚨              ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  Repository hygiene validation FAILED!                                      ║
║  Apple metadata contamination detected in CI build.                         ║
║                                                                              ║
║  IMMEDIATE ACTIONS REQUIRED:                                                ║
║                                                                              ║
║  1. Download contamination report artifact                                  ║
║  2. Run emergency cleanup locally:                                          ║
║     ./scripts/hygiene/emergency_cleanup.sh --all --force                    ║
║  3. Commit and push cleanup results                                         ║
║  4. Re-run CI pipeline                                                      ║
║                                                                              ║
║  PREVENTION:                                                                ║
║  - Ensure pre-commit hooks are installed and working                        ║
║  - Configure .gitignore with comprehensive Apple metadata patterns          ║
║  - Set up developer environment with Apple metadata prevention              ║
║                                                                              ║
║  NO MERCY, NO DOUBTS, NO WAY BACK                                          ║
║  This build CANNOT proceed with contaminated files.                         ║
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝${NC}

EOF
}

# ==============================================================================
# MAIN CI VALIDATION FLOW
# ==============================================================================

show_ci_banner() {
    cat <<EOF
${CYAN}
╔══════════════════════════════════════════════════════════════════════════════╗
║                    PRISMATIC PLATFORM - CI HYGIENE                          ║
║                              VALIDATION v${VERSION}                                ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  🚨 NO MERCY, NO DOUBTS, NO WAY BACK                                        ║
║  🧹 Zero tolerance for Apple metadata in CI builds                          ║
║  🔒 Enforcing repository hygiene compliance                                 ║
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝
${NC}
EOF
}

main_ci_validation() {
    local exit_code=0

    # Show banner
    show_ci_banner

    # Detect CI environment
    detect_ci_environment

    # Step 1: Validate .gitignore
    ci_info "Step 1: .gitignore validation"
    if ! validate_gitignore_ci; then
        ci_warning ".gitignore validation failed but continuing with contamination scan"
        exit_code=1
    fi

    # Step 2: Scan for contamination
    ci_info "Step 2: Repository contamination scan"
    local contamination_count
    if ! contamination_count=$(scan_contamination_ci); then
        # Contamination detected
        fail_build_with_contamination "${contamination_count}"
        exit_code=1
    else
        ci_success "✅ Repository is CLEAN - No contamination detected"
    fi

    # Step 3: Validate git history (optional, expensive operation)
    if [[ "${VALIDATE_GIT_HISTORY:-false}" == "true" ]]; then
        ci_info "Step 3: Git history validation (optional)"
        validate_git_history_ci
    fi

    # Final result
    if [[ ${exit_code} -eq 0 ]]; then
        ci_success "✅ CI hygiene validation PASSED"

        # Set success indicators
        if [[ "${GITHUB_ACTIONS}" == "true" ]]; then
            echo "::set-output name=hygiene_status::passed"
            echo "::set-output name=contaminated_files::0"
        elif [[ "${GITLAB_CI}" == "true" ]]; then
            echo "HYGIENE_STATUS=passed" >> hygiene.env
            echo "CONTAMINATED_FILES=0" >> hygiene.env
        fi
    else
        ci_critical "❌ CI hygiene validation FAILED"
    fi

    return ${exit_code}
}

validate_git_history_ci() {
    ci_info "🔍 Validating git history for contamination (this may take time)..."

    # Quick check for common AppleDouble patterns in git log
    if git log --all --name-only --pretty=format: | grep -qE "\._|\.DS_Store|Thumbs\.db"; then
        ci_warning "⚠️ Apple metadata detected in git history"
        ci_warning "Consider running git history cleanup: ./scripts/hygiene/git_history_cleanup.sh"
        return 1
    else
        ci_success "✅ Git history is clean"
        return 0
    fi
}

# ==============================================================================
# MAIN EXECUTION
# ==============================================================================

show_help() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [OPTIONS]

CI/CD hygiene validation for Prismatic Platform.
Validates repository cleanliness and fails builds on contamination.

OPTIONS:
    -h, --help               Show this help message
    -v, --version           Show version information
    --validate-history      Also validate git history (slow)
    --report-format FORMAT  Report format: json, junit, text (default: json)

ENVIRONMENT VARIABLES:
    CI                      Set to 'true' in CI environment
    GITHUB_ACTIONS          Set to 'true' in GitHub Actions
    GITLAB_CI              Set to 'true' in GitLab CI
    VALIDATE_GIT_HISTORY    Set to 'true' to enable git history validation

EXIT CODES:
    0 - Repository is clean (validation passed)
    1 - Contamination detected (validation failed)
    2 - Script error

EXAMPLES:
    ${SCRIPT_NAME}                           # Basic CI validation
    ${SCRIPT_NAME} --validate-history        # Include git history check

NMND COMPLIANCE:
    This script enforces NO MERCY, NO DOUBTS doctrine in CI/CD.
    Any contamination will fail the build with NO WAY BACK.
EOF
}

main() {
    local validate_history=false

    # Parse command line arguments
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                show_help
                exit 0
                ;;
            -v|--version)
                echo "${SCRIPT_NAME} version ${VERSION}"
                exit 0
                ;;
            --validate-history)
                validate_history=true
                shift
                ;;
            --report-format)
                # Future enhancement for different report formats
                shift 2
                ;;
            *)
                ci_error "Unknown option: $1"
                show_help
                exit 2
                ;;
        esac
    done

    # Set git history validation from flag
    if [[ "${validate_history}" == "true" ]]; then
        export VALIDATE_GIT_HISTORY=true
    fi

    # Execute main validation
    main_ci_validation
}

# Error handling for CI
trap 'ci_error "Script interrupted"; exit 130' INT TERM

# Execute main function
main "$@"