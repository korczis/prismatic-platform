#!/bin/bash
set -euo pipefail
# =============================================================================
# AIAD Quality Gates - Git Hooks Installation Script
# =============================================================================
#
# Part of the Mycelial Quality Organism (MQO) - Phase 5 Integration
#
# This script installs the quality gate hooks into .git/hooks/
# It supports both installation and uninstallation.
#
# Usage:
#   ./.githooks/install-quality-hooks.sh              # Install hooks
#   ./.githooks/install-quality-hooks.sh --uninstall  # Remove hooks
#   ./.githooks/install-quality-hooks.sh --status     # Check installation status
#   ./.githooks/install-quality-hooks.sh --force      # Force reinstall
#
# Authority: AIAD Six Sigma PSYCHO MODE
# Doctrine: NO MERCY, NO DOUBTS
#
# =============================================================================

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
NC='\033[0m'

# Configuration
HOOKS_SRC_DIR=".githooks"
GIT_HOOKS_DIR=".git/hooks"
QUALITY_HOOKS_PREFIX="quality-gates"

# Hook mappings (source -> target)
declare -A HOOK_MAPPINGS=(
    ["pre-commit-quality-gates"]="pre-commit"
    ["pre-push-quality-gates"]="pre-push"
)

# =============================================================================
# Banner
# =============================================================================

show_banner() {
    echo ""
    echo -e "${MAGENTA}============================================================================${NC}"
    echo -e "${MAGENTA}AIAD QUALITY GATES | GIT HOOKS INSTALLER${NC}"
    echo -e "${MAGENTA}============================================================================${NC}"
    echo -e "${CYAN}Mycelial Quality Organism - Phase 5 Integration${NC}"
    echo ""
}

# =============================================================================
# Parse Arguments
# =============================================================================

COMMAND="install"
FORCE=false

while [[ $# -gt 0 ]]; do
    case $1 in
        --uninstall)
            COMMAND="uninstall"
            shift
            ;;
        --status)
            COMMAND="status"
            shift
            ;;
        --force)
            FORCE=true
            shift
            ;;
        --help|-h)
            COMMAND="help"
            shift
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            exit 1
            ;;
    esac
done

# =============================================================================
# Verification
# =============================================================================

verify_project_root() {
    if [ ! -f "mix.exs" ]; then
        echo -e "${RED}ERROR: Run this script from the project root directory${NC}"
        echo -e "${RED}       (where mix.exs is located)${NC}"
        exit 1
    fi
}

verify_git_repo() {
    if [ ! -d ".git" ]; then
        echo -e "${RED}ERROR: Not a git repository (.git directory not found)${NC}"
        exit 1
    fi
}

verify_hooks_exist() {
    for hook in "${!HOOK_MAPPINGS[@]}"; do
        if [ ! -f "$HOOKS_SRC_DIR/$hook" ]; then
            echo -e "${RED}ERROR: Source hook not found: $HOOKS_SRC_DIR/$hook${NC}"
            exit 1
        fi
    done
}

# =============================================================================
# Hook Operations
# =============================================================================

install_hooks() {
    echo -e "${BLUE}Installing quality gate hooks...${NC}"
    echo ""

    # Create hooks directory if it doesn't exist
    mkdir -p "$GIT_HOOKS_DIR"

    local INSTALLED=0
    local SKIPPED=0
    local BACKED_UP=0

    for hook in "${!HOOK_MAPPINGS[@]}"; do
        local SOURCE="$HOOKS_SRC_DIR/$hook"
        local TARGET="$GIT_HOOKS_DIR/${HOOK_MAPPINGS[$hook]}"

        echo -e "${CYAN}Processing: $hook -> ${HOOK_MAPPINGS[$hook]}${NC}"

        # Check if target already exists
        if [ -f "$TARGET" ]; then
            # Check if it's our hook
            if grep -q "AIAD QUALITY GATES" "$TARGET" 2>/dev/null; then
                if [ "$FORCE" = true ]; then
                    echo -e "  ${YELLOW}Replacing existing AIAD hook (--force)${NC}"
                else
                    echo -e "  ${GREEN}AIAD hook already installed, skipping${NC}"
                    ((SKIPPED++))
                    continue
                fi
            else
                # Backup existing non-AIAD hook
                local BACKUP="${TARGET}.backup.$(date +%Y%m%d-%H%M%S)"
                cp "$TARGET" "$BACKUP"
                echo -e "  ${YELLOW}Backed up existing hook to: $BACKUP${NC}"
                ((BACKED_UP++))
            fi
        fi

        # Install the hook
        cp "$SOURCE" "$TARGET"
        chmod +x "$TARGET"
        echo -e "  ${GREEN}Installed: $TARGET${NC}"
        ((INSTALLED++))
    done

    echo ""
    echo -e "${GREEN}============================================================================${NC}"
    echo -e "${GREEN}INSTALLATION COMPLETE${NC}"
    echo -e "${GREEN}============================================================================${NC}"
    echo ""
    echo -e "${CYAN}Summary:${NC}"
    echo -e "  Installed: ${INSTALLED}"
    echo -e "  Skipped:   ${SKIPPED}"
    echo -e "  Backed up: ${BACKED_UP}"
    echo ""
    echo -e "${BLUE}Installed hooks:${NC}"
    echo -e "  pre-commit: ${MODE:-precommit} mode (< 30s timeout)"
    echo -e "  pre-push:   ${MODE:-prepush} mode (< 3min timeout)"
    echo ""
    echo -e "${YELLOW}NO MERCY, NO DOUBTS enforcement is now active.${NC}"
    echo ""
}

uninstall_hooks() {
    echo -e "${BLUE}Uninstalling quality gate hooks...${NC}"
    echo ""

    local REMOVED=0
    local NOT_FOUND=0

    for hook in "${!HOOK_MAPPINGS[@]}"; do
        local TARGET="$GIT_HOOKS_DIR/${HOOK_MAPPINGS[$hook]}"

        if [ -f "$TARGET" ]; then
            # Only remove if it's our hook
            if grep -q "AIAD QUALITY GATES" "$TARGET" 2>/dev/null; then
                rm "$TARGET"
                echo -e "  ${GREEN}Removed: $TARGET${NC}"
                ((REMOVED++))

                # Check for backup to restore
                local LATEST_BACKUP=$(ls -t "${TARGET}.backup."* 2>/dev/null | head -1)
                if [ -n "$LATEST_BACKUP" ]; then
                    echo -e "  ${CYAN}Found backup: $LATEST_BACKUP${NC}"
                    read -p "  Restore backup? (y/N) " -n 1 -r
                    echo
                    if [[ $REPLY =~ ^[Yy]$ ]]; then
                        mv "$LATEST_BACKUP" "$TARGET"
                        echo -e "  ${GREEN}Restored from backup${NC}"
                    fi
                fi
            else
                echo -e "  ${YELLOW}Skipped: $TARGET (not an AIAD hook)${NC}"
            fi
        else
            echo -e "  ${YELLOW}Not found: $TARGET${NC}"
            ((NOT_FOUND++))
        fi
    done

    echo ""
    echo -e "${GREEN}============================================================================${NC}"
    echo -e "${GREEN}UNINSTALLATION COMPLETE${NC}"
    echo -e "${GREEN}============================================================================${NC}"
    echo ""
    echo -e "${CYAN}Summary:${NC}"
    echo -e "  Removed:   ${REMOVED}"
    echo -e "  Not found: ${NOT_FOUND}"
    echo ""
    echo -e "${RED}WARNING: Quality enforcement is now disabled!${NC}"
    echo ""
}

show_status() {
    echo -e "${BLUE}Checking hook installation status...${NC}"
    echo ""

    local ALL_INSTALLED=true

    for hook in "${!HOOK_MAPPINGS[@]}"; do
        local SOURCE="$HOOKS_SRC_DIR/$hook"
        local TARGET="$GIT_HOOKS_DIR/${HOOK_MAPPINGS[$hook]}"

        echo -e "${CYAN}Hook: ${HOOK_MAPPINGS[$hook]}${NC}"

        # Check source exists
        if [ -f "$SOURCE" ]; then
            echo -e "  Source:    ${GREEN}OK${NC} ($SOURCE)"
        else
            echo -e "  Source:    ${RED}MISSING${NC} ($SOURCE)"
            ALL_INSTALLED=false
        fi

        # Check target exists and is our hook
        if [ -f "$TARGET" ]; then
            if grep -q "AIAD QUALITY GATES" "$TARGET" 2>/dev/null; then
                echo -e "  Installed: ${GREEN}YES (AIAD)${NC}"

                # Check if executable
                if [ -x "$TARGET" ]; then
                    echo -e "  Executable: ${GREEN}YES${NC}"
                else
                    echo -e "  Executable: ${RED}NO${NC}"
                    ALL_INSTALLED=false
                fi
            else
                echo -e "  Installed: ${YELLOW}OTHER HOOK${NC}"
                ALL_INSTALLED=false
            fi
        else
            echo -e "  Installed: ${RED}NO${NC}"
            ALL_INSTALLED=false
        fi

        echo ""
    done

    # Overall status
    echo -e "${CYAN}============================================================================${NC}"
    if [ "$ALL_INSTALLED" = true ]; then
        echo -e "${GREEN}STATUS: ALL AIAD QUALITY HOOKS INSTALLED${NC}"
        echo -e "${GREEN}NO MERCY, NO DOUBTS enforcement is ACTIVE${NC}"
    else
        echo -e "${YELLOW}STATUS: HOOKS REQUIRE ATTENTION${NC}"
        echo -e "${YELLOW}Run: ./.githooks/install-quality-hooks.sh${NC}"
    fi
    echo -e "${CYAN}============================================================================${NC}"
    echo ""
}

show_help() {
    echo -e "${BLUE}AIAD Quality Gates - Git Hooks Installer${NC}"
    echo ""
    echo -e "${CYAN}Usage:${NC}"
    echo "  ./.githooks/install-quality-hooks.sh [OPTIONS]"
    echo ""
    echo -e "${CYAN}Options:${NC}"
    echo "  (none)       Install quality gate hooks"
    echo "  --uninstall  Remove quality gate hooks"
    echo "  --status     Check installation status"
    echo "  --force      Force reinstall (overwrite existing AIAD hooks)"
    echo "  --help, -h   Show this help message"
    echo ""
    echo -e "${CYAN}Hooks Installed:${NC}"
    echo "  pre-commit   Runs quality gates before each commit (30s timeout)"
    echo "  pre-push     Runs quality gates before each push (3min timeout)"
    echo ""
    echo -e "${CYAN}Related Commands:${NC}"
    echo "  mix aiad.six_sigma --mode precommit  # Fast pre-commit check"
    echo "  mix aiad.six_sigma --mode prepush    # Standard pre-push check"
    echo "  mix aiad.six_sigma --mode ci         # Full CI check"
    echo "  mix aiad.gates.explain               # Gate remediation guidance"
    echo ""
    echo -e "${CYAN}Doctrine:${NC}"
    echo "  NO MERCY, NO DOUBTS - No bypass flags, fail fast, audit everything"
    echo ""
}

# =============================================================================
# Main Execution
# =============================================================================

main() {
    show_banner
    verify_project_root
    verify_git_repo

    case $COMMAND in
        install)
            verify_hooks_exist
            install_hooks
            ;;
        uninstall)
            uninstall_hooks
            ;;
        status)
            show_status
            ;;
        help)
            show_help
            ;;
    esac
}

main
