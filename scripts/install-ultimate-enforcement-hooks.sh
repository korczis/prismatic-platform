#!/bin/bash
set -euo pipefail

# Ultimate Self-Evolution Enforcement Hook Installer
# SUPREME AUTHORITY - ABSOLUTE ENFORCEMENT
#
# Installs and configures ultimate self-evolution enforcement hooks
# for git operations with supreme authority protocols.

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Symbols
SUCCESS="✅"
FAILURE="❌"
WARNING="⚠️ "
INFO="ℹ️ "
SUPREME="👑"
INSTALL="🔧"

echo -e "${PURPLE}${SUPREME} Ultimate Self-Evolution Enforcement Hook Installer${NC}"
echo -e "${PURPLE}Authority: SUPREME | Classification: COSMIC CLEARANCE${NC}"
echo "================================================================"

# Function to log with timestamp
log() {
    echo -e "$(date '+%H:%M:%S') $1"
}

# Function to check if we're in a git repository
check_git_repo() {
    if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        log "${FAILURE} Not in a git repository"
        exit 1
    fi

    GIT_ROOT=$(git rev-parse --show-toplevel)
    log "${INFO} Git repository root: $GIT_ROOT"
}

# Function to backup existing hooks
backup_existing_hooks() {
    local hooks_dir="$GIT_ROOT/.git/hooks"
    local backup_dir="$GIT_ROOT/.git/hooks.backup.$(date +%Y%m%d_%H%M%S)"

    if [[ -d "$hooks_dir" ]]; then
        log "${INFO} Backing up existing hooks to: $backup_dir"
        cp -r "$hooks_dir" "$backup_dir"
        log "${SUCCESS} Existing hooks backed up"
    else
        log "${INFO} No existing hooks directory found"
    fi
}

# Function to install pre-commit hook
install_pre_commit_hook() {
    local source_hook="$GIT_ROOT/.githooks/ultimate-enforcement-pre-commit"
    local target_hook="$GIT_ROOT/.git/hooks/pre-commit"

    log "${INSTALL} Installing ultimate enforcement pre-commit hook..."

    if [[ ! -f "$source_hook" ]]; then
        log "${FAILURE} Source hook not found: $source_hook"
        return 1
    fi

    # Create hooks directory if it doesn't exist
    mkdir -p "$(dirname "$target_hook")"

    # Copy and make executable
    cp "$source_hook" "$target_hook"
    chmod +x "$target_hook"

    log "${SUCCESS} Pre-commit hook installed: $target_hook"
    return 0
}

# Function to install commit-msg hook (for future enhancement)
install_commit_msg_hook() {
    local target_hook="$GIT_ROOT/.git/hooks/commit-msg"

    log "${INSTALL} Installing ultimate enforcement commit-msg hook..."

    cat > "$target_hook" << 'EOF'
#!/bin/bash

# Ultimate Self-Evolution Enforcement Commit Message Hook
# Ensures commit messages follow evolution protocols

COMMIT_MSG_FILE=$1
COMMIT_MSG=$(cat "$COMMIT_MSG_FILE")

# Check if commit message contains evolution indicators
if echo "$COMMIT_MSG" | grep -qE "(evolve|evolution|QDP|supreme|healing|autonomous)"; then
    echo "✅ Evolution-aware commit message detected"
    exit 0
fi

# Check for standard commit format
if echo "$COMMIT_MSG" | grep -qE "^(feat|fix|docs|style|refactor|perf|test|chore|ci)(\(.+\))?: .+"; then
    echo "✅ Standard commit format detected"
    exit 0
fi

echo "⚠️  Commit message format suggestion:"
echo "   feat(domain): description"
echo "   fix(domain): description"
echo "   evolve(domain): QDP elimination description"
echo ""
echo "Current message: $COMMIT_MSG"

# Don't block commits for message format in MVP
exit 0
EOF

    chmod +x "$target_hook"
    log "${SUCCESS} Commit-msg hook installed: $target_hook"
}

# Function to install post-commit hook (for logging and monitoring)
install_post_commit_hook() {
    local target_hook="$GIT_ROOT/.git/hooks/post-commit"

    log "${INSTALL} Installing ultimate enforcement post-commit hook..."

    cat > "$target_hook" << 'EOF'
#!/bin/bash

# Ultimate Self-Evolution Enforcement Post-Commit Hook
# Logs commit information and triggers monitoring

COMMIT_HASH=$(git rev-parse HEAD)
COMMIT_MSG=$(git log -1 --pretty=%B)
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

echo "[$TIMESTAMP] COMMIT: $COMMIT_HASH" >> .git/evolution-audit.log
echo "[$TIMESTAMP] MESSAGE: $COMMIT_MSG" >> .git/evolution-audit.log
echo "[$TIMESTAMP] FILES: $(git diff-tree --no-commit-id --name-only -r HEAD | tr '\n' ' ')" >> .git/evolution-audit.log
echo "[$TIMESTAMP] ---" >> .git/evolution-audit.log

# Check if autonomous evolution engine is available and trigger analysis
if command -v mix >/dev/null 2>&1; then
    if mix evolution.emergency --status >/dev/null 2>&1; then
        echo "🔍 Triggering autonomous evolution analysis..."
        mix evolution.emergency --reason "Post-commit analysis" --force >/dev/null 2>&1 || true
    fi
fi

exit 0
EOF

    chmod +x "$target_hook"
    log "${SUCCESS} Post-commit hook installed: $target_hook"
}

# Function to configure git for hooks
configure_git_hooks() {
    log "${INSTALL} Configuring git hooks..."

    # Set hooks path to use .githooks if desired (optional)
    # git config core.hooksPath .githooks

    log "${SUCCESS} Git hooks configuration complete"
}

# Function to test hooks installation
test_hooks_installation() {
    log "${INFO} Testing hooks installation..."

    local hooks_dir="$GIT_ROOT/.git/hooks"
    local success=true

    # Check pre-commit hook
    if [[ -x "$hooks_dir/pre-commit" ]]; then
        log "${SUCCESS} Pre-commit hook: Installed and executable"
    else
        log "${FAILURE} Pre-commit hook: Missing or not executable"
        success=false
    fi

    # Check commit-msg hook
    if [[ -x "$hooks_dir/commit-msg" ]]; then
        log "${SUCCESS} Commit-msg hook: Installed and executable"
    else
        log "${WARNING} Commit-msg hook: Missing or not executable"
    fi

    # Check post-commit hook
    if [[ -x "$hooks_dir/post-commit" ]]; then
        log "${SUCCESS} Post-commit hook: Installed and executable"
    else
        log "${WARNING} Post-commit hook: Missing or not executable"
    fi

    if $success; then
        log "${SUCCESS} All critical hooks installed successfully"
        return 0
    else
        log "${FAILURE} Some critical hooks failed to install"
        return 1
    fi
}

# Function to show installation summary
show_installation_summary() {
    local status=$1

    echo ""
    echo "================================================================"
    echo -e "${PURPLE}${SUPREME} ULTIMATE ENFORCEMENT INSTALLATION SUMMARY${NC}"
    echo "================================================================"

    if [[ $status -eq 0 ]]; then
        echo -e "${GREEN}${SUCCESS} INSTALLATION SUCCESSFUL${NC}"
        echo ""
        echo -e "${GREEN}Installed Hooks:${NC}"
        echo -e "   ✓ Pre-commit: Ultimate enforcement validation"
        echo -e "   ✓ Commit-msg: Message format guidance"
        echo -e "   ✓ Post-commit: Audit logging and monitoring"
        echo ""
        echo -e "${GREEN}Next Steps:${NC}"
        echo -e "1. Test enforcement: ${CYAN}git add . && git commit -m 'test: enforcement check'${NC}"
        echo -e "2. Check status: ${CYAN}mix evolution.emergency --status${NC}"
        echo -e "3. Review audit log: ${CYAN}cat .git/evolution-audit.log${NC}"
    else
        echo -e "${RED}${FAILURE} INSTALLATION FAILED${NC}"
        echo ""
        echo -e "${RED}Issues Detected:${NC}"
        echo -e "   • Some hooks failed to install properly"
        echo -e "   • Manual intervention required"
        echo ""
        echo -e "${YELLOW}Troubleshooting:${NC}"
        echo -e "1. Check file permissions: ${CYAN}ls -la .git/hooks/${NC}"
        echo -e "2. Verify source hooks: ${CYAN}ls -la .githooks/${NC}"
        echo -e "3. Check git configuration: ${CYAN}git config --list | grep hook${NC}"
    fi

    echo ""
    echo -e "${CYAN}Documentation:${NC}"
    echo -e "   Protocol: .claude/protocols/ULTIMATE-SELF-EVOLUTION-ENFORCEMENT-PROTOCOL.md"
    echo -e "   Emergency: mix evolution.emergency --help"
    echo -e "   Status: mix evolution.emergency --status"

    echo "================================================================"
}

# Main execution
main() {
    local exit_status=0

    # Pre-flight checks
    check_git_repo

    # Backup existing hooks
    backup_existing_hooks

    # Install hooks
    if ! install_pre_commit_hook; then
        exit_status=1
    fi

    install_commit_msg_hook
    install_post_commit_hook

    # Configure git
    configure_git_hooks

    # Test installation
    if ! test_hooks_installation; then
        exit_status=1
    fi

    # Show summary
    show_installation_summary $exit_status

    exit $exit_status
}

# Execute main function
main "$@"