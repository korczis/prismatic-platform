#!/usr/bin/env bash

# ==============================================================================
# PRISMATIC PLATFORM - GIT HISTORY CLEANUP SCRIPT
# ==============================================================================
#
# Purpose: Remove Apple metadata from git history permanently
# Doctrine: NO MERCY, NO DOUBTS, NO WAY BACK
# Author: Claude Code + Tomáš Korcak
# Version: 1.0.0
# Created: 2026-03-12
#
# WARNING: This script rewrites git history. USE WITH EXTREME CAUTION.
# This operation is IRREVERSIBLE and follows NO WAY BACK doctrine.
#
# CRITICAL: Only run this script when you have:
# 1. Full team consensus
# 2. Complete backup of the repository
# 3. Understanding that this will force-push and rewrite history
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
readonly SCRIPT_NAME="git_history_cleanup.sh"
readonly VERSION="1.0.0"
readonly LOG_FILE="$(dirname "$0")/git_history_cleanup_$(date +%Y%m%d_%H%M%S).log"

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
# SAFETY AND VALIDATION FUNCTIONS
# ==============================================================================

validate_git_repo() {
    if ! git rev-parse --show-toplevel >/dev/null 2>&1; then
        log_error "Not in a git repository"
        exit 1
    fi

    # Check if we're on main/master branch
    local current_branch
    current_branch=$(git branch --show-current)

    log_info "Current branch: ${current_branch}"

    if [[ "${current_branch}" != "main" && "${current_branch}" != "master" ]]; then
        log_warning "Not on main/master branch. History cleanup should typically be done from the main branch."
        echo -e "${YELLOW}Continue anyway? [y/N]${NC}"
        read -r response
        if [[ ! "${response}" =~ ^[Yy]$ ]]; then
            log_info "Operation cancelled by user"
            exit 0
        fi
    fi
}

check_working_directory() {
    if ! git diff --quiet; then
        log_error "Working directory is not clean. Please commit or stash changes first."
        git status
        exit 1
    fi

    if ! git diff --cached --quiet; then
        log_error "Index is not clean. Please commit or reset staged changes first."
        git status
        exit 1
    fi

    log_success "✅ Working directory is clean"
}

check_remote_status() {
    local remote_url
    remote_url=$(git remote get-url origin 2>/dev/null || echo "No remote configured")

    log_info "Remote origin: ${remote_url}"

    # Check if local is ahead/behind remote
    if git remote show origin >/dev/null 2>&1; then
        git fetch origin >/dev/null 2>&1 || true

        local ahead_behind
        ahead_behind=$(git rev-list --left-right --count origin/$(git branch --show-current)...HEAD 2>/dev/null || echo "0 0")
        local behind=$(echo "${ahead_behind}" | cut -f1)
        local ahead=$(echo "${ahead_behind}" | cut -f2)

        if [[ ${behind} -gt 0 ]]; then
            log_warning "Local branch is ${behind} commits behind remote"
        fi

        if [[ ${ahead} -gt 0 ]]; then
            log_warning "Local branch is ${ahead} commits ahead of remote"
        fi
    fi
}

create_backup_branch() {
    local backup_branch="backup-before-history-cleanup-$(date +%Y%m%d-%H%M%S)"

    log_info "Creating backup branch: ${backup_branch}"
    git branch "${backup_branch}"

    log_success "✅ Backup branch created: ${backup_branch}"
    echo "${backup_branch}"
}

# ==============================================================================
# CONTAMINATION DETECTION IN HISTORY
# ==============================================================================

scan_git_history() {
    log_info "🔍 Scanning git history for Apple metadata contamination..."

    local contaminated_files=()

    # Patterns to search for in git history
    local patterns=(
        '\._.*'                    # AppleDouble files
        '\.DS_Store'              # Finder metadata
        'Thumbs\.db'              # Windows thumbnails
        'desktop\.ini'            # Windows folder config
        '\.AppleDouble'           # AppleDouble directory
        '\.LSOverride'            # Launch Services
        '\.Spotlight-.*'          # Spotlight metadata
        '\.VolumeIcon\.icns'      # Volume icons
        '\.Trashes'               # Trash folders
        '\.fseventsd'             # File system events
        '\.DocumentRevisions-V100' # Document revisions
        '\.com\.apple\.timemachine\.donotpresent'
    )

    log_info "Checking for contaminated files in git history..."

    for pattern in "${patterns[@]}"; do
        log_info "Scanning for pattern: ${pattern}"

        # Use git log to find files matching the pattern
        while IFS= read -r file; do
            if [[ -n "${file}" ]]; then
                contaminated_files+=("${file}")
                log_warning "Found in history: ${file}"
            fi
        done < <(git log --all --name-only --pretty=format: | grep -E "${pattern}" | sort | uniq)
    done

    if [[ ${#contaminated_files[@]} -eq 0 ]]; then
        log_success "✅ No Apple metadata contamination found in git history"
        return 0
    else
        log_critical "CONTAMINATION DETECTED: ${#contaminated_files[@]} files found in git history"
        log_info "Contaminated files:"
        for file in "${contaminated_files[@]}"; do
            log_warning "  ${file}"
        done
        return 1
    fi
}

# ==============================================================================
# GIT HISTORY CLEANUP FUNCTIONS
# ==============================================================================

cleanup_git_history() {
    log_critical "🚨 INITIATING GIT HISTORY CLEANUP - NO WAY BACK"

    # Create the filter script for git-filter-repo
    local filter_script="${REPO_ROOT}/.git/apple-metadata-filter.py"

    cat > "${filter_script}" <<'EOF'
#!/usr/bin/env python3
"""
Git filter-repo script to remove Apple metadata files from git history.
This implements the NO MERCY, NO DOUBTS doctrine for metadata contamination.
"""

import re
import os

def should_exclude_file(filename):
    """
    Determine if a file should be excluded from the repository.
    Returns True if the file is Apple metadata that should be removed.
    """
    # Convert bytes to string if necessary
    if isinstance(filename, bytes):
        filename = filename.decode('utf-8', errors='ignore')

    # Get the base filename
    basename = os.path.basename(filename)

    # Apple metadata patterns
    apple_patterns = [
        r'^\.\_.*',                    # AppleDouble resource fork files
        r'^\.DS_Store$',               # Finder metadata
        r'^\.DS_Store\?$',             # Finder metadata variants
        r'^\.AppleDouble$',            # AppleDouble directory
        r'^\.LSOverride$',             # Launch Services override
        r'^Icon$',                     # Custom folder icons
        r'^Icon\?$',                   # Icon variants
        r'^\.VolumeIcon\.icns$',       # Volume icons
        r'^\.Spotlight-V100$',         # Spotlight metadata
        r'^\.Spotlight-.*$',           # Spotlight variants
        r'^\.fseventsd$',              # File system events
        r'^\.Trashes$',                # Trash metadata
        r'^\.apdisk$',                 # Network disk images
        r'^\.com\.apple\.timemachine\.donotpresent$',  # Time Machine
        r'^\.DocumentRevisions-V100$',                 # Document versions
        r'^\.FBCIndex$',               # Folder attributes
        r'^\.FBCLockFolder$',          # Folder lock
        r'^\.localized$',              # Localization markers
        # Windows patterns
        r'^Thumbs\.db$',               # Windows thumbnails
        r'^ehthumbs\.db$',             # Windows extended thumbnails
        r'^desktop\.ini$',             # Windows folder config
        r'^Desktop\.ini$',             # Windows folder config (alt case)
    ]

    # Check if filename matches any exclusion pattern
    for pattern in apple_patterns:
        if re.match(pattern, basename, re.IGNORECASE):
            return True

    # Check for AppleDouble files (._filename pattern anywhere in path)
    if '/._' in filename or filename.startswith('._'):
        return True

    return False

# This is the callback function for git-filter-repo
def filter_blob_callback(blob, metadata):
    """Filter blobs to remove Apple metadata files."""
    # This function is called for each blob, but we want to filter at the file level
    pass

def filter_commit_callback(commit, metadata):
    """Filter commits to remove Apple metadata files."""
    if commit.file_changes:
        # Filter out file changes for Apple metadata files
        filtered_changes = []
        for change in commit.file_changes:
            if change.filename and not should_exclude_file(change.filename):
                filtered_changes.append(change)
            else:
                # Log the exclusion for debugging
                if change.filename:
                    print(f"Excluding from history: {change.filename}")

        commit.file_changes = filtered_changes

        # If all changes were filtered out, skip this commit
        if not commit.file_changes and commit.parents:
            # This is an empty commit after filtering, mark it for removal
            commit.parents = []

# Register the callback
# Note: The actual registration depends on how git-filter-repo is invoked
EOF

    chmod +x "${filter_script}"

    # Check if git-filter-repo is available
    if ! command -v git-filter-repo >/dev/null 2>&1; then
        log_error "git-filter-repo is not installed. Please install it first:"
        log_error "  pip3 install git-filter-repo"
        log_error "  or: brew install git-filter-repo"
        exit 1
    fi

    # Alternative approach using git filter-branch (more widely available)
    log_info "Using git filter-branch to clean history..."

    # Build the pattern for git filter-branch
    local index_filter="git rm -rf --cached --ignore-unmatch"

    # Add each pattern
    index_filter="${index_filter} ._* .DS_Store* Thumbs.db desktop.ini Desktop.ini"
    index_filter="${index_filter} .AppleDouble .LSOverride Icon 'Icon?' .VolumeIcon.icns"
    index_filter="${index_filter} .Spotlight-* .fseventsd .Trashes .apdisk"
    index_filter="${index_filter} .com.apple.timemachine.donotpresent .DocumentRevisions-V100"
    index_filter="${index_filter} .FBCIndex .FBCLockFolder .localized ehthumbs.db"

    log_warning "This operation will rewrite the entire git history. This is IRREVERSIBLE."
    log_warning "A backup branch has been created. Continue?"

    read -r -p "Type 'YES' to proceed with history rewrite: " confirmation
    if [[ "${confirmation}" != "YES" ]]; then
        log_info "Operation cancelled by user"
        exit 0
    fi

    log_info "🧹 Rewriting git history to remove Apple metadata..."

    # Execute the filter-branch operation
    if git filter-branch --index-filter "${index_filter}" --prune-empty --tag-name-filter cat -- --all; then
        log_success "✅ Git history rewrite completed successfully"
    else
        log_error "❌ Git history rewrite failed"
        exit 1
    fi

    # Clean up filter-branch backup refs
    log_info "Cleaning up filter-branch backup references..."
    git for-each-ref --format="%(refname)" refs/original/ | xargs -n 1 git update-ref -d

    # Expire reflog and garbage collect
    log_info "Expiring reflog and garbage collecting..."
    git reflog expire --expire=now --all
    git gc --prune=now --aggressive

    # Clean up temporary files
    rm -f "${filter_script}"

    log_success "✅ Git history cleanup completed"

    # Show statistics
    local repo_size_before repo_size_after
    repo_size_before=$(du -sh "${REPO_ROOT}/.git" | cut -f1)
    log_info "Repository .git directory size: ${repo_size_before}"

    # Verify cleanup
    if scan_git_history; then
        log_success "✅ History cleanup verification PASSED"
    else
        log_warning "⚠️ Some contamination may still exist in history"
    fi
}

force_push_warning() {
    log_critical "🚨 CRITICAL: Force push required to update remote repository"
    log_warning "This will OVERWRITE the remote git history permanently"
    log_warning "All team members will need to re-clone or reset their local copies"

    echo -e "${RED}"
    cat <<EOF
╔══════════════════════════════════════════════════════════════════════════════╗
║                              ⚠️  WARNING ⚠️                                  ║
║                                                                              ║
║  Force pushing rewritten history is DANGEROUS and IRREVERSIBLE!             ║
║                                                                              ║
║  Before proceeding, ensure:                                                  ║
║  1. All team members are notified                                           ║
║  2. All important branches are backed up                                    ║
║  3. You have permission to force push to main/master                       ║
║                                                                              ║
║  Command to execute:                                                         ║
║    git push --force-with-lease --all                                        ║
║    git push --force-with-lease --tags                                       ║
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝
EOF
    echo -e "${NC}"

    read -r -p "Do you want to force push now? [y/N]: " push_confirmation
    if [[ "${push_confirmation}" =~ ^[Yy]$ ]]; then
        log_info "Force pushing to remote..."
        if git push --force-with-lease --all && git push --force-with-lease --tags; then
            log_success "✅ Force push completed successfully"
        else
            log_error "❌ Force push failed"
            exit 1
        fi
    else
        log_info "Skipping force push. Remember to push manually when ready."
    fi
}

# ==============================================================================
# MAIN EXECUTION FLOW
# ==============================================================================

show_banner() {
    cat <<EOF
${CYAN}
╔══════════════════════════════════════════════════════════════════════════════╗
║                    PRISMATIC PLATFORM - GIT HISTORY                         ║
║                              CLEANUP SCRIPT v${VERSION}                              ║
╠══════════════════════════════════════════════════════════════════════════════╣
║                                                                              ║
║  🚨 NO MERCY, NO DOUBTS, NO WAY BACK                                        ║
║  🧹 Complete Apple metadata history elimination                              ║
║  🔒 Irreversible git history rewrite operation                              ║
║                                                                              ║
║  ⚠️  WARNING: This script rewrites git history permanently!                 ║
║                                                                              ║
╚══════════════════════════════════════════════════════════════════════════════╝
${NC}
EOF
}

show_help() {
    cat <<EOF
Usage: ${SCRIPT_NAME} [OPTIONS]

CRITICAL WARNING: This script rewrites git history permanently.
Only use this script if you fully understand the consequences.

OPTIONS:
    -h, --help          Show this help message
    -v, --version       Show version information
    -s, --scan          Scan git history for contamination only
    -c, --cleanup       Perform git history cleanup (DANGEROUS)
    --force-push        Automatically force push after cleanup
    --backup-branch     Custom backup branch name
    --dry-run          Show what would be cleaned without execution

EXAMPLES:
    ${SCRIPT_NAME} --scan                    # Scan git history only
    ${SCRIPT_NAME} --cleanup                 # Clean git history (interactive)
    ${SCRIPT_NAME} --cleanup --force-push    # Clean and force push

SAFETY REQUIREMENTS:
    1. Clean working directory (no uncommitted changes)
    2. Team notification before execution
    3. Full repository backup
    4. Understanding of git history rewrite consequences

NMND COMPLIANCE:
    This script enforces NO WAY BACK doctrine for git history cleanup.
    All Apple metadata will be permanently removed from all commits.
EOF
}

main() {
    local scan_only=false
    local cleanup=false
    local force_push=false
    local dry_run=false
    local backup_branch=""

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
            -c|--cleanup)
                cleanup=true
                shift
                ;;
            --force-push)
                force_push=true
                shift
                ;;
            --backup-branch)
                backup_branch="$2"
                shift 2
                ;;
            --dry-run)
                dry_run=true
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

    # Create log directory if needed
    mkdir -p "$(dirname "${LOG_FILE}")"
    log_info "🚀 Git history cleanup initiated"

    # Validate environment
    validate_git_repo
    check_working_directory
    check_remote_status

    # Execute based on options
    if [[ "${scan_only}" == true ]]; then
        log_info "🔍 Scanning git history for contamination..."
        scan_git_history

    elif [[ "${cleanup}" == true ]]; then
        # Full cleanup operation
        log_info "🔄 Executing git history cleanup operation..."

        # Step 1: Scan first
        log_info "Step 1: Pre-cleanup contamination scan"
        if scan_git_history; then
            log_success "No contamination found in git history"
            exit 0
        fi

        # Step 2: Create backup
        log_info "Step 2: Creating backup branch"
        if [[ -z "${backup_branch}" ]]; then
            backup_branch=$(create_backup_branch)
        else
            git branch "${backup_branch}"
            log_success "✅ Backup branch created: ${backup_branch}"
        fi

        # Step 3: Cleanup (if not dry run)
        if [[ "${dry_run}" == false ]]; then
            log_info "Step 3: Git history cleanup"
            cleanup_git_history

            # Step 4: Force push (if requested)
            if [[ "${force_push}" == true ]]; then
                log_info "Step 4: Force pushing to remote"
                force_push_warning
            else
                log_info "Step 4: Manual force push required"
                force_push_warning
            fi
        else
            log_info "Step 3: Dry run - skipping actual cleanup"
        fi

    else
        log_error "No operation specified. Use --help for usage information."
        log_error "For safety, you must explicitly specify --scan or --cleanup"
        exit 1
    fi

    log_success "✅ Git history cleanup operation completed"
    log_info "📝 Log file: ${LOG_FILE}"

    if [[ -n "${backup_branch}" ]]; then
        log_info "🔒 Backup branch: ${backup_branch}"
        log_info "   To restore: git reset --hard ${backup_branch}"
    fi
}

# Error handling
trap 'log_error "Script interrupted"; exit 130' INT TERM

# Execute main function
main "$@"