#!/bin/bash
set -euo pipefail

# =============================================================================
# PRISMATIC PLATFORM: Git Hooks Installation System
# =============================================================================
#
# Version: 1.0.0
# Authority: ARCHER SUPREME ABSOLUTE
# Doctrine: NO MERCY, NO DOUBTS
#
# This script activates and configures the Git hooks system with support for:
# - Multiple enforcement profiles (minimal, standard, strict, paranoid)
# - Interactive hook selection
# - Automatic backup of existing hooks
# - Health verification
#
# Usage:
#   ./scripts/install-git-hooks.sh                 # Interactive mode
#   ./scripts/install-git-hooks.sh --profile=standard
#   ./scripts/install-git-hooks.sh --list          # List available hooks
#   ./scripts/install-git-hooks.sh --status        # Show current status
#   ./scripts/install-git-hooks.sh --uninstall     # Remove hooks
#
# =============================================================================

set -Eeuo pipefail

# =============================================================================
# Configuration
# =============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOKS_SOURCE="$PROJECT_ROOT/.githooks"
HOOKS_TARGET="$PROJECT_ROOT/.git/hooks"
BACKUP_DIR="$PROJECT_ROOT/.git/hooks-backup-$(date +%Y%m%d_%H%M%S)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
MAGENTA='\033[0;35m'
BOLD='\033[1m'
NC='\033[0m'

# =============================================================================
# Hook Definitions by Profile
# =============================================================================

# Core hooks (always installed)
HOOKS_CORE=(
    "pre-commit"
    "pre-push"
    "commit-msg"
    "post-commit"
)

# Standard profile additions
HOOKS_STANDARD=(
    "pre-commit-security"
    "pre-commit-cascade"
    "pre-commit-bypass-guard"
)

# Strict profile additions
HOOKS_STRICT=(
    "pre-commit-six-sigma"
    "pre-push-six-sigma"
    "pre-commit-quality-gates"
    "pre-push-quality-gates"
    "pre-commit-unified"
)

# Paranoid profile additions
HOOKS_PARANOID=(
    "pre-commit-absolute-enforcement-v7"
    "pre-commit-tamper-guard"
    "pre-push-bypass-guard"
    "post-checkout-trinity"
    "post-commit-dx-brutalist"
    "pre-commit-immunity-enhanced"
    "pre-commit-hbfs"
    "pre-push-hbfs"
    "formal-verify-pre-commit"
)

# Development aids (optional)
HOOKS_DEV=(
    "pre-commit-performance"
    "pre-commit-privacy"
    "pre-commit-todo-validation"
    "pre-commit-test-coverage"
    "pre-commit-agent-versioning"
)

# =============================================================================
# Functions
# =============================================================================

print_banner() {
    echo ""
    echo -e "${BLUE}╔═══════════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║${NC}          ${BOLD}PRISMATIC PLATFORM: Git Hooks Installation System${NC}            ${BLUE}║${NC}"
    echo -e "${BLUE}╠═══════════════════════════════════════════════════════════════════════════╣${NC}"
    echo -e "${BLUE}║${NC}  ${CYAN}Doctrine:${NC} NO MERCY, NO DOUBTS                                          ${BLUE}║${NC}"
    echo -e "${BLUE}║${NC}  ${CYAN}Version:${NC}  1.0.0                                                         ${BLUE}║${NC}"
    echo -e "${BLUE}╚═══════════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

list_available_hooks() {
    echo -e "${BOLD}Available Hooks in .githooks/:${NC}"
    echo ""

    local count=0
    for hook in "$HOOKS_SOURCE"/*; do
        if [[ -f "$hook" && ! "$hook" =~ \.md$ && ! "$hook" =~ \.sh$ ]]; then
            local name=$(basename "$hook")
            local active=""

            # Check if active
            if [[ -L "$HOOKS_TARGET/$name" ]] || [[ -f "$HOOKS_TARGET/$name" ]]; then
                active="${GREEN}[ACTIVE]${NC}"
            else
                active="${YELLOW}[INACTIVE]${NC}"
            fi

            # Categorize
            local category=""
            if [[ " ${HOOKS_CORE[*]} " =~ " $name " ]]; then
                category="${CYAN}[CORE]${NC}"
            elif [[ " ${HOOKS_STANDARD[*]} " =~ " $name " ]]; then
                category="${GREEN}[STANDARD]${NC}"
            elif [[ " ${HOOKS_STRICT[*]} " =~ " $name " ]]; then
                category="${YELLOW}[STRICT]${NC}"
            elif [[ " ${HOOKS_PARANOID[*]} " =~ " $name " ]]; then
                category="${RED}[PARANOID]${NC}"
            elif [[ " ${HOOKS_DEV[*]} " =~ " $name " ]]; then
                category="${MAGENTA}[DEV]${NC}"
            else
                category="${BLUE}[OTHER]${NC}"
            fi

            printf "  %-45s %s %s\n" "$name" "$category" "$active"
            ((count++))
        fi
    done

    echo ""
    echo -e "Total: ${BOLD}$count${NC} hooks available"
    echo ""
    echo -e "${BOLD}Profiles:${NC}"
    echo -e "  ${CYAN}minimal${NC}   - Core hooks only (pre-commit, pre-push, commit-msg)"
    echo -e "  ${GREEN}standard${NC}  - Core + security + cascade (recommended)"
    echo -e "  ${YELLOW}strict${NC}    - Standard + quality gates + six sigma"
    echo -e "  ${RED}paranoid${NC}  - All enforcement hooks (maximum protection)"
    echo -e "  ${MAGENTA}dev${NC}       - Standard + development aids"
    echo -e "  ${BOLD}full${NC}      - All available hooks"
}

show_status() {
    echo -e "${BOLD}Current Git Hooks Status:${NC}"
    echo ""

    # Check hooksPath config
    local hooks_path=$(git -C "$PROJECT_ROOT" config core.hooksPath 2>/dev/null || echo "")
    if [[ -n "$hooks_path" ]]; then
        echo -e "  ${CYAN}core.hooksPath:${NC} $hooks_path"
    else
        echo -e "  ${CYAN}core.hooksPath:${NC} ${YELLOW}not set (using .git/hooks)${NC}"
    fi
    echo ""

    # List active hooks
    echo -e "${BOLD}Active Hooks:${NC}"
    local active_count=0
    for hook in "$HOOKS_TARGET"/*; do
        if [[ -f "$hook" || -L "$hook" ]]; then
            local name=$(basename "$hook")
            # Skip .sample files
            if [[ ! "$name" =~ \.sample$ ]]; then
                if [[ -L "$hook" ]]; then
                    local target=$(readlink "$hook")
                    echo -e "  ${GREEN}✓${NC} $name ${BLUE}→ $target${NC}"
                elif [[ -x "$hook" ]]; then
                    echo -e "  ${GREEN}✓${NC} $name ${YELLOW}(standalone)${NC}"
                else
                    echo -e "  ${RED}✗${NC} $name ${RED}(not executable)${NC}"
                fi
                ((active_count++))
            fi
        fi
    done

    if [[ $active_count -eq 0 ]]; then
        echo -e "  ${YELLOW}No active hooks found${NC}"
    fi

    echo ""
    echo -e "Total active: ${BOLD}$active_count${NC}"
}

backup_existing_hooks() {
    local has_hooks=false

    for hook in "$HOOKS_TARGET"/*; do
        if [[ -f "$hook" && ! "$hook" =~ \.sample$ ]]; then
            has_hooks=true
            break
        fi
    done

    if $has_hooks; then
        echo -e "${YELLOW}Backing up existing hooks to:${NC} $BACKUP_DIR"
        mkdir -p "$BACKUP_DIR"

        for hook in "$HOOKS_TARGET"/*; do
            if [[ -f "$hook" && ! "$hook" =~ \.sample$ ]]; then
                cp -P "$hook" "$BACKUP_DIR/"
            fi
        done

        echo -e "${GREEN}✓${NC} Backup complete"
    fi
}

install_hook() {
    local hook_name="$1"
    local source_path="$HOOKS_SOURCE/$hook_name"
    local target_path="$HOOKS_TARGET/$hook_name"

    if [[ ! -f "$source_path" ]]; then
        echo -e "  ${RED}✗${NC} $hook_name - source not found"
        return 1
    fi

    # Remove existing if present
    rm -f "$target_path"

    # Create symlink
    ln -s "../../.githooks/$hook_name" "$target_path"

    # Ensure source is executable
    chmod +x "$source_path"

    echo -e "  ${GREEN}✓${NC} $hook_name"
}

install_profile() {
    local profile="$1"
    local hooks_to_install=()

    case "$profile" in
        minimal)
            hooks_to_install=("${HOOKS_CORE[@]}")
            ;;
        standard)
            hooks_to_install=("${HOOKS_CORE[@]}" "${HOOKS_STANDARD[@]}")
            ;;
        strict)
            hooks_to_install=("${HOOKS_CORE[@]}" "${HOOKS_STANDARD[@]}" "${HOOKS_STRICT[@]}")
            ;;
        paranoid)
            hooks_to_install=("${HOOKS_CORE[@]}" "${HOOKS_STANDARD[@]}" "${HOOKS_STRICT[@]}" "${HOOKS_PARANOID[@]}")
            ;;
        dev)
            hooks_to_install=("${HOOKS_CORE[@]}" "${HOOKS_STANDARD[@]}" "${HOOKS_DEV[@]}")
            ;;
        full)
            # Install all non-.sh, non-.md files
            for hook in "$HOOKS_SOURCE"/*; do
                if [[ -f "$hook" && ! "$hook" =~ \.md$ && ! "$hook" =~ \.sh$ ]]; then
                    hooks_to_install+=("$(basename "$hook")")
                fi
            done
            ;;
        *)
            echo -e "${RED}Unknown profile: $profile${NC}"
            return 1
            ;;
    esac

    echo -e "${BOLD}Installing profile: ${CYAN}$profile${NC}"
    echo -e "Hooks to install: ${#hooks_to_install[@]}"
    echo ""

    backup_existing_hooks
    echo ""

    echo -e "${BOLD}Installing hooks:${NC}"
    local installed=0
    local failed=0

    for hook in "${hooks_to_install[@]}"; do
        if install_hook "$hook"; then
            ((installed++))
        else
            ((failed++))
        fi
    done

    echo ""
    echo -e "${GREEN}Installed: $installed${NC} | ${RED}Failed: $failed${NC}"
}

configure_git() {
    echo -e "${BOLD}Configuring Git:${NC}"

    # Set hooks path
    git -C "$PROJECT_ROOT" config core.hooksPath .githooks
    echo -e "  ${GREEN}✓${NC} core.hooksPath = .githooks"

    # Make all hooks executable
    chmod +x "$HOOKS_SOURCE"/* 2>/dev/null || true
    echo -e "  ${GREEN}✓${NC} Made hooks executable"
}

verify_installation() {
    echo ""
    echo -e "${BOLD}Verifying installation:${NC}"

    local hooks_path=$(git -C "$PROJECT_ROOT" config core.hooksPath 2>/dev/null || echo "")
    if [[ "$hooks_path" == ".githooks" ]]; then
        echo -e "  ${GREEN}✓${NC} core.hooksPath configured correctly"
    else
        echo -e "  ${RED}✗${NC} core.hooksPath not set"
        return 1
    fi

    # Test pre-commit exists and is executable
    if [[ -x "$HOOKS_SOURCE/pre-commit" ]]; then
        echo -e "  ${GREEN}✓${NC} pre-commit hook is executable"
    else
        echo -e "  ${RED}✗${NC} pre-commit hook not executable"
        return 1
    fi

    echo -e "  ${GREEN}✓${NC} Installation verified successfully"
}

uninstall_hooks() {
    echo -e "${BOLD}Uninstalling hooks:${NC}"

    # Remove hooksPath config
    git -C "$PROJECT_ROOT" config --unset core.hooksPath 2>/dev/null || true
    echo -e "  ${GREEN}✓${NC} Removed core.hooksPath config"

    # Remove symlinks (preserve standalone hooks)
    for hook in "$HOOKS_TARGET"/*; do
        if [[ -L "$hook" ]]; then
            rm "$hook"
            echo -e "  ${GREEN}✓${NC} Removed $(basename "$hook")"
        fi
    done

    echo ""
    echo -e "${GREEN}Hooks uninstalled${NC}"
    echo -e "${YELLOW}Note: Standalone hooks in .git/hooks were preserved${NC}"
}

interactive_mode() {
    echo -e "${BOLD}Select installation profile:${NC}"
    echo ""
    echo -e "  ${CYAN}1)${NC} minimal   - Core hooks only (fastest commits)"
    echo -e "  ${GREEN}2)${NC} standard  - Core + security + cascade ${GREEN}(recommended)${NC}"
    echo -e "  ${YELLOW}3)${NC} strict    - Standard + quality gates + six sigma"
    echo -e "  ${RED}4)${NC} paranoid  - Maximum protection (slowest)"
    echo -e "  ${MAGENTA}5)${NC} dev       - Standard + development aids"
    echo -e "  ${BOLD}6)${NC} full      - All available hooks"
    echo -e "  ${BLUE}7)${NC} custom    - Select individual hooks"
    echo ""

    read -p "Enter choice [1-7] (default: 2): " choice
    choice=${choice:-2}

    case "$choice" in
        1) install_profile "minimal" ;;
        2) install_profile "standard" ;;
        3) install_profile "strict" ;;
        4) install_profile "paranoid" ;;
        5) install_profile "dev" ;;
        6) install_profile "full" ;;
        7) custom_selection ;;
        *)
            echo -e "${RED}Invalid choice${NC}"
            exit 1
            ;;
    esac
}

custom_selection() {
    echo ""
    echo -e "${BOLD}Custom Hook Selection:${NC}"
    echo -e "Enter hook names separated by spaces (or 'done' to finish):"
    echo ""

    # List available
    local available=()
    for hook in "$HOOKS_SOURCE"/*; do
        if [[ -f "$hook" && ! "$hook" =~ \.md$ && ! "$hook" =~ \.sh$ ]]; then
            available+=("$(basename "$hook")")
        fi
    done

    echo "Available: ${available[*]}"
    echo ""

    local selected=()
    while true; do
        read -p "Hook name (or 'done'): " hook_name

        if [[ "$hook_name" == "done" ]]; then
            break
        fi

        if [[ " ${available[*]} " =~ " $hook_name " ]]; then
            selected+=("$hook_name")
            echo -e "${GREEN}Added: $hook_name${NC}"
        else
            echo -e "${RED}Hook not found: $hook_name${NC}"
        fi
    done

    if [[ ${#selected[@]} -eq 0 ]]; then
        echo -e "${YELLOW}No hooks selected${NC}"
        return
    fi

    echo ""
    echo -e "${BOLD}Installing ${#selected[@]} selected hooks:${NC}"

    backup_existing_hooks

    for hook in "${selected[@]}"; do
        install_hook "$hook"
    done
}

print_post_install_info() {
    echo ""
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════════════════${NC}"
    echo -e "${BOLD}Installation Complete!${NC}"
    echo -e "${BLUE}═══════════════════════════════════════════════════════════════════════════${NC}"
    echo ""
    echo -e "${BOLD}Quick Reference:${NC}"
    echo -e "  ${CYAN}git commit${NC}        - Runs pre-commit hooks automatically"
    echo -e "  ${CYAN}git push${NC}          - Runs pre-push hooks automatically"
    echo -e "  ${CYAN}git commit --no-verify${NC} - ${RED}BYPASS (audit logged)${NC}"
    echo ""
    echo -e "${BOLD}Manual Hook Execution:${NC}"
    echo -e "  ${CYAN}.githooks/pre-commit${NC}    - Run pre-commit checks manually"
    echo -e "  ${CYAN}.githooks/pre-push${NC}      - Run pre-push checks manually"
    echo ""
    echo -e "${BOLD}Reconfigure:${NC}"
    echo -e "  ${CYAN}./scripts/install-git-hooks.sh --profile=strict${NC}"
    echo -e "  ${CYAN}./scripts/install-git-hooks.sh --status${NC}"
    echo -e "  ${CYAN}./scripts/install-git-hooks.sh --uninstall${NC}"
    echo ""
    echo -e "${GREEN}NO MERCY, NO DOUBTS${NC} - Quality enforcement active"
    echo ""
}

# =============================================================================
# Main
# =============================================================================

main() {
    cd "$PROJECT_ROOT"

    # Parse arguments
    case "${1:-}" in
        --list|-l)
            print_banner
            list_available_hooks
            ;;
        --status|-s)
            print_banner
            show_status
            ;;
        --uninstall|-u)
            print_banner
            uninstall_hooks
            ;;
        --profile=*)
            print_banner
            local profile="${1#--profile=}"
            configure_git
            echo ""
            install_profile "$profile"
            verify_installation
            print_post_install_info
            ;;
        --help|-h)
            print_banner
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "Options:"
            echo "  --list, -l              List available hooks"
            echo "  --status, -s            Show current hook status"
            echo "  --uninstall, -u         Remove installed hooks"
            echo "  --profile=PROFILE       Install specific profile"
            echo "                          Profiles: minimal, standard, strict, paranoid, dev, full"
            echo "  --help, -h              Show this help"
            echo ""
            echo "Interactive mode (no arguments):"
            echo "  $0"
            ;;
        "")
            print_banner
            configure_git
            echo ""
            interactive_mode
            verify_installation
            print_post_install_info
            ;;
        *)
            echo -e "${RED}Unknown option: $1${NC}"
            echo "Use --help for usage information"
            exit 1
            ;;
    esac
}

main "$@"
