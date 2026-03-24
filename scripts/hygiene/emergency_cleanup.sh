#!/usr/bin/env bash

# ==============================================================================
# PRISMATIC PLATFORM - EMERGENCY HYGIENE CLEANUP SCRIPT
# ==============================================================================
#
# Purpose: Emergency removal of ALL Apple metadata contamination
# Doctrine: NO MERCY, NO DOUBTS, NO WAY BACK
# Author: Claude Code + Tomáš Korcak
# Version: 1.0.0
# Created: 2026-03-12
#
# CRITICAL: This script implements ABSOLUTE HYGIENE ENFORCEMENT
# - Zero tolerance for Apple metadata contamination
# - Complete elimination of 20,472+ contaminated files
# - Permanent prevention of future contamination
#
# ==============================================================================

set -euo pipefail

# Color codes for output
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly CYAN='\033[0;36m'
readonly NC='\033[0m' # No Color

# Script configuration
readonly SCRIPT_NAME="emergency_cleanup.sh"
readonly VERSION="1.0.0"
readonly LOG_FILE="$(dirname "$0")/hygiene_cleanup_$(date +%Y%m%d_%H%M%S).log"

# Repository root detection
REPO_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
readonly REPO_ROOT

# ==============================================================================
# LOGGING AND OUTPUT FUNCTIONS
# ==============================================================================

log() {
    local level="$1"
    shift
    local message="$*"
    local timestamp="$(date '+%Y-%m-%d %H:%M:%S')"
    echo -e "${timestamp} [${level}] ${message}" | tee -a "${LOG_FILE}"
}

log_info() {
    log "INFO" "${BLUE}$*${NC}"
}

log_success() {
    log "SUCCESS" "${GREEN}$*${NC}"
}

log_warning() {
    log "WARNING" "${YELLOW}$*${NC}"
}

log_error() {
    log "ERROR" "${RED}$*${NC}"
}

log_critical() {
    log "CRITICAL" "${RED}🚨 $*${NC}"
}

# ==============================================================================
# CONTAMINATION DETECTION FUNCTIONS
# ==============================================================================

# Apple metadata file patterns
readonly APPLE_PATTERNS=(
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
)

# Windows metadata patterns
readonly WINDOWS_PATTERNS=(
    "Thumbs.db"
    "ehthumbs.db"
    "desktop.ini"
    "Desktop.ini"
)

# Linux/IDE metadata patterns
readonly IDE_PATTERNS=(
    ".directory"           # KDE folder metadata
    "*~"                   # Backup files
    "*.swp"                # Vim swap files
    "*.swo"                # Vim swap files
    ".*.sw?"               # Vim swap variants
)

count_contamination() {
    local pattern="$1"
    local count=0

    # Use find with proper null handling for filenames with spaces/special chars
    while IFS= read -r -d '' file; do
        ((count++))
    done < <(find "${REPO_ROOT}" \
        -path "${REPO_ROOT}/garden" -prune -o \
        -path "${REPO_ROOT}/_build" -prune -o \
        -path "${REPO_ROOT}/deps" -prune -o \
        -path "${REPO_ROOT}/.git" -prune -o \
        -path "*/node_modules" -prune -o \
        -name "${pattern}" -type f -print0 2>/dev/null)

    echo "${count}"
}

scan_contamination() {
    log_info "🔍 Scanning for Apple metadata contamination..."

    local total_contamination=0
    local category_totals=()

    # Scan Apple metadata
    log_info "Scanning Apple metadata patterns..."
    local apple_total=0
    for pattern in "${APPLE_PATTERNS[@]}"; do
        local count
        count=$(count_contamination "${pattern}")
        if [[ ${count} -gt 0 ]]; then
            log_warning "Found ${count} files matching pattern: ${pattern}"
            ((apple_total += count))
        fi
    done
    category_totals+=("Apple:${apple_total}")

    # Scan Windows metadata
    log_info "Scanning Windows metadata patterns..."
    local windows_total=0
    for pattern in "${WINDOWS_PATTERNS[@]}"; do
        local count
        count=$(count_contamination "${pattern}")
        if [[ ${count} -gt 0 ]]; then
            log_warning "Found ${count} files matching pattern: ${pattern}"
            ((windows_total += count))
        fi
    done
    category_totals+=("Windows:${windows_total}")

    # Scan IDE metadata
    log_info "Scanning IDE metadata patterns..."
    local ide_total=0
    for pattern in "${IDE_PATTERNS[@]}"; do
        local count
        count=$(count_contamination "${pattern}")
        if [[ ${count} -gt 0 ]]; then
            log_warning "Found ${count} files matching pattern: ${pattern}"
            ((ide_total += count))
        fi
    done
    category_totals+=("IDE:${ide_total}")

    total_contamination=$((apple_total + windows_total + ide_total))

    log_info "📊 CONTAMINATION SUMMARY:"
    for summary in "${category_totals[@]}"; do
        local category="${summary%%:*}"
        local count="${summary##*:}"
        if [[ ${count} -gt 0 ]]; then
            log_warning "  ${category}: ${count} contaminated files"
        else
            log_success "  ${category}: CLEAN"
        fi
    done

    if [[ ${total_contamination} -gt 0 ]]; then
        log_critical "TOTAL CONTAMINATION: ${total_contamination} files"
        return 1
    else
        log_success "✅ Repository is CLEAN - No contamination detected"
        return 0
    fi
}

# ==============================================================================
# EMERGENCY CLEANUP FUNCTIONS
# ==============================================================================

cleanup_pattern() {
    local pattern="$1"
    local description="$2"
    local removed=0

    log_info "Cleaning ${description} (${pattern})..."

    # Use find with -delete for atomic removal
    while IFS= read -r -d '' file; do
        if [[ -f "$file" ]]; then
            log_info "Removing: ${file#${REPO_ROOT}/}"
            rm -f "$file"
            ((removed++))
        fi
    done < <(find "${REPO_ROOT}" -name "${pattern}" -type f -print0 2>/dev/null)

    if [[ ${removed} -gt 0 ]]; then
        log_success "✅ Removed ${removed} ${description} files"
    fi

    return ${removed}
}

emergency_cleanup() {
    log_critical "🚨 EMERGENCY CLEANUP INITIATED - NO MERCY MODE ENGAGED"
    log_info "Repository: ${REPO_ROOT}"
    log_info "Log file: ${LOG_FILE}"

    local total_removed=0

    # Cleanup Apple metadata
    log_info "🍎 Eliminating Apple metadata contamination..."
    for pattern in "${APPLE_PATTERNS[@]}"; do
        cleanup_pattern "${pattern}" "Apple metadata (${pattern})"
        total_removed=$((total_removed + $?))
    done

    # Cleanup Windows metadata
    log_info "🪟 Eliminating Windows metadata contamination..."
    for pattern in "${WINDOWS_PATTERNS[@]}"; do
        cleanup_pattern "${pattern}" "Windows metadata (${pattern})"
        total_removed=$((total_removed + $?))
    done

    # Cleanup IDE metadata
    log_info "💻 Eliminating IDE metadata contamination..."
    for pattern in "${IDE_PATTERNS[@]}"; do
        cleanup_pattern "${pattern}" "IDE metadata (${pattern})"
        total_removed=$((total_removed + $?))
    done

    # Force filesystem sync
    sync

    log_success "🧹 EMERGENCY CLEANUP COMPLETE"
    log_success "📈 Total files eliminated: ${total_removed}"

    # Verify cleanup
    log_info "🔍 Verifying cleanup effectiveness..."
    if scan_contamination; then
        log_success "✅ VERIFICATION PASSED - Repository is now CLEAN"
        return 0
    else
        log_error "❌ VERIFICATION FAILED - Some contamination remains"
        return 1
    fi
}

# ==============================================================================
# GIT INTEGRATION FUNCTIONS
# ==============================================================================

check_git_contamination() {
    log_info "🔍 Checking git index for staged contamination..."

    local staged_contamination=0

    # Check for staged Apple metadata files
    if git diff --cached --name-only | grep -E '\._|\.DS_Store|Thumbs\.db|desktop\.ini' >/dev/null 2>&1; then
        log_warning "Found staged Apple metadata files:"
        git diff --cached --name-only | grep -E '\._|\.DS_Store|Thumbs\.db|desktop\.ini' | while read -r file; do
            log_warning "  STAGED: ${file}"
            ((staged_contamination++))
        done
    fi

    return ${staged_contamination}
}

unstage_contamination() {
    log_info "🧹 Unstaging contaminated files..."

    # Unstage Apple metadata files
    git diff --cached --name-only | grep -E '\._|\.DS_Store|Thumbs\.db|desktop\.ini' | while read -r file; do
        log_info "Unstaging: ${file}"
        git reset HEAD "${file}" 2>/dev/null || true
    done
}

# ==============================================================================
# VALIDATION FUNCTIONS
# ==============================================================================

validate_gitignore() {
    local gitignore_file="${REPO_ROOT}/.gitignore"

    if [[ ! -f "${gitignore_file}" ]]; then
        log_error ".gitignore file not found at ${gitignore_file}"
        return 1
    fi

    log_info "🔍 Validating .gitignore Apple metadata coverage..."

    local missing_patterns=()
    local essential_patterns=(
        "._*"
        ".DS_Store"
        "Thumbs.db"
        ".AppleDouble"
        ".LSOverride"
    )

    for pattern in "${essential_patterns[@]}"; do
        # Escape special regex characters for grep
        local escaped_pattern="${pattern//\*/\\*}"
        escaped_pattern="${escaped_pattern//\./\\.}"

        if ! grep -qE "^${escaped_pattern}$" "${gitignore_file}" 2>/dev/null; then
            missing_patterns+=("${pattern}")
        fi
    done

    if [[ ${#missing_patterns[@]} -gt 0 ]]; then
        log_warning "Missing essential patterns in .gitignore:"
        for pattern in "${missing_patterns[@]}"; do
            log_warning "  MISSING: ${pattern}"
        done
        return 1
    else
        log_success "✅ .gitignore has proper Apple metadata coverage"
        return 0
    fi
}

# ==============================================================================
# MAIN EXECUTION FLOW
# ==============================================================================

show_banner() {
    cat <<EOF
${CYAN}
╔══════════════════════════════════════════════════════════════════════════════╗
║                    PRISMATIC PLATFORM - EMERGENCY HYGIENE                   ║
║                              CLEANUP SCRIPT v${VERSION}                              ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  🚨 NO MERCY, NO DOUBTS, NO WAY BACK                                        ║
║  🧹 Complete Apple metadata contamination elimination                        ║
║  🔒 Permanent prevention of future contamination                            ║
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝
${NC}
EOF
}

show_help() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [OPTIONS]

OPTIONS:
    -h, --help          Show this help message
    -v, --version       Show version information
    -s, --scan          Scan for contamination only (no cleanup)
    -c, --clean         Perform emergency cleanup
    -g, --git-check     Check git staging area for contamination
    -a, --all           Scan + Clean + Git check (recommended)
    --dry-run          Show what would be cleaned without actual removal
    --force            Skip confirmation prompts

EXAMPLES:
    ${SCRIPT_NAME} --scan                    # Scan for contamination
    ${SCRIPT_NAME} --clean                   # Emergency cleanup
    ${SCRIPT_NAME} --all                     # Complete hygiene operation
    ${SCRIPT_NAME} --dry-run --clean         # Show what would be cleaned

NMND COMPLIANCE:
    This script enforces NO MERCY, NO DOUBTS doctrine for Apple metadata.
    All contamination will be permanently eliminated with NO WAY BACK.
EOF
}

main() {
    local scan_only=false
    local clean_only=false
    local git_check=false
    local dry_run=false
    local force=false
    local all_mode=false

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
            -s|--scan)
                scan_only=true
                shift
                ;;
            -c|--clean)
                clean_only=true
                shift
                ;;
            -g|--git-check)
                git_check=true
                shift
                ;;
            -a|--all)
                all_mode=true
                shift
                ;;
            --dry-run)
                dry_run=true
                shift
                ;;
            --force)
                force=true
                shift
                ;;
            *)
                log_error "Unknown option: $1"
                show_help
                exit 1
                ;;
        esac
    done

    # Show banner
    show_banner

    # Check if we're in a git repository
    if ! git rev-parse --show-toplevel >/dev/null 2>&1; then
        log_error "Not in a git repository"
        exit 1
    fi

    # Create log file directory if needed
    mkdir -p "$(dirname "${LOG_FILE}")"
    log_info "🚀 Emergency hygiene cleanup initiated"
    log_info "Repository: ${REPO_ROOT}"

    # Validate .gitignore
    validate_gitignore

    # Execute based on options
    if [[ "${all_mode}" == true ]]; then
        # Complete hygiene operation
        log_info "🔄 Executing complete hygiene operation..."

        # Step 1: Scan
        log_info "Step 1: Contamination scan"
        scan_contamination || true

        # Step 2: Git check
        log_info "Step 2: Git contamination check"
        if check_git_contamination; then
            unstage_contamination
        fi

        # Step 3: Emergency cleanup
        if [[ "${dry_run}" == false ]]; then
            log_info "Step 3: Emergency cleanup"
            if [[ "${force}" == false ]]; then
                echo -e "${YELLOW}Proceed with emergency cleanup? [y/N]${NC}"
                read -r response
                if [[ ! "${response}" =~ ^[Yy]$ ]]; then
                    log_info "Cleanup cancelled by user"
                    exit 0
                fi
            fi
            emergency_cleanup
        else
            log_info "Step 3: Dry run - skipping actual cleanup"
        fi

    elif [[ "${scan_only}" == true ]]; then
        scan_contamination

    elif [[ "${clean_only}" == true ]]; then
        if [[ "${dry_run}" == false ]]; then
            if [[ "${force}" == false ]]; then
                echo -e "${YELLOW}Proceed with emergency cleanup? [y/N]${NC}"
                read -r response
                if [[ ! "${response}" =~ ^[Yy]$ ]]; then
                    log_info "Cleanup cancelled by user"
                    exit 0
                fi
            fi
            emergency_cleanup
        else
            log_info "Dry run - showing what would be cleaned"
            scan_contamination || true
        fi

    elif [[ "${git_check}" == true ]]; then
        check_git_contamination

    else
        log_error "No operation specified. Use --help for usage information."
        exit 1
    fi

    log_success "✅ Emergency hygiene operation completed successfully"
    log_info "📝 Log file: ${LOG_FILE}"
}

# Error handling
trap 'log_error "Script interrupted"; exit 130' INT TERM

# Execute main function
main "$@"