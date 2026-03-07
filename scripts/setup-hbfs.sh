#!/bin/bash
set -euo pipefail
# ============================================================================
# HBFS Setup Script
# Harder, Better, Faster, Stronger Quality Enforcement Installation
# ============================================================================
#
# This script installs and configures the complete HBFS quality system:
#   - Pre-commit hooks (HBFS-enhanced)
#   - Pre-push hooks (full quality gates)
#   - Git configuration
#   - State directory initialization
#   - Baseline establishment
#
# Usage:
#   ./scripts/setup-hbfs.sh           # Full installation
#   ./scripts/setup-hbfs.sh --quick   # Quick install (skip baseline)
#   ./scripts/setup-hbfs.sh --check   # Check installation status
#   ./scripts/setup-hbfs.sh --remove  # Remove HBFS hooks
#
# ============================================================================

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
HBFS_STATE_DIR="$PROJECT_ROOT/.claude/hbfs-state"
GITHOOKS_DIR="$PROJECT_ROOT/.githooks"
GIT_HOOKS_PATH="$PROJECT_ROOT/.git/hooks"

# ============================================================================
# Functions
# ============================================================================

print_header() {
    echo ""
    echo -e "${MAGENTA}${BOLD}╔══════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${MAGENTA}${BOLD}║                    HBFS INSTALLATION v1.0.0                      ║${NC}"
    echo -e "${MAGENTA}${BOLD}║         Harder • Better • Faster • Stronger                      ║${NC}"
    echo -e "${MAGENTA}${BOLD}╚══════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

check_prerequisites() {
    echo -e "${CYAN}📋 Checking prerequisites...${NC}"

    # Check git
    if ! command -v git &> /dev/null; then
        echo -e "${RED}✗ Git not found${NC}"
        exit 1
    fi
    echo -e "   ${GREEN}✓ Git installed${NC}"

    # Check Elixir/Mix
    if ! command -v mix &> /dev/null; then
        echo -e "${RED}✗ Mix not found${NC}"
        exit 1
    fi
    echo -e "   ${GREEN}✓ Mix installed${NC}"

    # Check we're in a git repo
    if [ ! -d "$PROJECT_ROOT/.git" ]; then
        echo -e "${RED}✗ Not in a git repository${NC}"
        exit 1
    fi
    echo -e "   ${GREEN}✓ Git repository found${NC}"

    # Check hooks directory exists
    if [ ! -d "$GITHOOKS_DIR" ]; then
        echo -e "${RED}✗ .githooks directory not found${NC}"
        exit 1
    fi
    echo -e "   ${GREEN}✓ .githooks directory found${NC}"

    echo ""
}

install_hooks() {
    echo -e "${CYAN}🔧 Installing HBFS hooks...${NC}"

    # Ensure git hooks directory exists
    mkdir -p "$GIT_HOOKS_PATH"

    # Create HBFS state directory
    mkdir -p "$HBFS_STATE_DIR"
    echo -e "   ${GREEN}✓ Created state directory${NC}"

    # Configure git to use our hooks directory
    git config core.hooksPath .githooks
    echo -e "   ${GREEN}✓ Configured git hooks path${NC}"

    # Create master pre-commit hook that chains HBFS
    cat > "$GITHOOKS_DIR/pre-commit" << 'EOF'
#!/bin/bash
# Master Pre-Commit Hook
# Chains HBFS quality enforcement with other checks

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Run HBFS pre-commit if it exists
if [ -x "$SCRIPT_DIR/pre-commit-hbfs" ]; then
    "$SCRIPT_DIR/pre-commit-hbfs"
fi

exit 0
EOF
    chmod +x "$GITHOOKS_DIR/pre-commit"
    echo -e "   ${GREEN}✓ Installed pre-commit hook${NC}"

    # Create master pre-push hook that chains HBFS
    cat > "$GITHOOKS_DIR/pre-push" << 'EOF'
#!/bin/bash
# Master Pre-Push Hook
# Chains HBFS quality enforcement with other checks

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Run HBFS pre-push if it exists
if [ -x "$SCRIPT_DIR/pre-push-hbfs" ]; then
    "$SCRIPT_DIR/pre-push-hbfs"
fi

exit 0
EOF
    chmod +x "$GITHOOKS_DIR/pre-push"
    echo -e "   ${GREEN}✓ Installed pre-push hook${NC}"

    # Ensure HBFS hooks are executable
    chmod +x "$GITHOOKS_DIR/pre-commit-hbfs" 2>/dev/null || true
    chmod +x "$GITHOOKS_DIR/pre-push-hbfs" 2>/dev/null || true
    echo -e "   ${GREEN}✓ Made hooks executable${NC}"

    echo ""
}

establish_baseline() {
    echo -e "${CYAN}📊 Establishing quality baseline...${NC}"

    # Run quick quality assessment
    cd "$PROJECT_ROOT"

    # Get current metrics
    WARNINGS=$(mix compile 2>&1 | grep -c "warning:" || echo "0")
    TODOS=$(find apps -name "*.ex" -o -name "*.exs" 2>/dev/null | xargs grep -c "# TODO" 2>/dev/null | awk -F: '{sum += $2} END {print sum+0}')
    CREDO=$(mix credo --format=oneline 2>/dev/null | wc -l || echo "0")

    # Create baseline file
    cat > "$HBFS_STATE_DIR/quality-baseline.json" << EOF
{
  "timestamp": "$(date -Iseconds)",
  "total_score": 75,
  "scores": {
    "harder": 100,
    "better": 75,
    "faster": 75,
    "stronger": 50
  },
  "metrics": {
    "warnings": $WARNINGS,
    "todos": $TODOS,
    "credo": $CREDO
  }
}
EOF

    echo -e "   ${GREEN}✓ Baseline established${NC}"
    echo -e "   ${BLUE}  Warnings: $WARNINGS${NC}"
    echo -e "   ${BLUE}  TODOs: $TODOS${NC}"
    echo -e "   ${BLUE}  Credo issues: $CREDO${NC}"
    echo ""
}

check_installation() {
    echo -e "${CYAN}🔍 Checking HBFS installation...${NC}"
    echo ""

    ISSUES=0

    # Check hooks path
    HOOKS_PATH=$(git config core.hooksPath || echo "not set")
    if [ "$HOOKS_PATH" = ".githooks" ]; then
        echo -e "   ${GREEN}✓ Git hooks path: $HOOKS_PATH${NC}"
    else
        echo -e "   ${RED}✗ Git hooks path: $HOOKS_PATH (should be .githooks)${NC}"
        ISSUES=$((ISSUES + 1))
    fi

    # Check pre-commit hook
    if [ -x "$GITHOOKS_DIR/pre-commit" ]; then
        echo -e "   ${GREEN}✓ Pre-commit hook installed${NC}"
    else
        echo -e "   ${RED}✗ Pre-commit hook not installed${NC}"
        ISSUES=$((ISSUES + 1))
    fi

    # Check pre-commit-hbfs hook
    if [ -x "$GITHOOKS_DIR/pre-commit-hbfs" ]; then
        echo -e "   ${GREEN}✓ HBFS pre-commit hook installed${NC}"
    else
        echo -e "   ${RED}✗ HBFS pre-commit hook not installed${NC}"
        ISSUES=$((ISSUES + 1))
    fi

    # Check pre-push hook
    if [ -x "$GITHOOKS_DIR/pre-push" ]; then
        echo -e "   ${GREEN}✓ Pre-push hook installed${NC}"
    else
        echo -e "   ${RED}✗ Pre-push hook not installed${NC}"
        ISSUES=$((ISSUES + 1))
    fi

    # Check pre-push-hbfs hook
    if [ -x "$GITHOOKS_DIR/pre-push-hbfs" ]; then
        echo -e "   ${GREEN}✓ HBFS pre-push hook installed${NC}"
    else
        echo -e "   ${RED}✗ HBFS pre-push hook not installed${NC}"
        ISSUES=$((ISSUES + 1))
    fi

    # Check state directory
    if [ -d "$HBFS_STATE_DIR" ]; then
        echo -e "   ${GREEN}✓ State directory exists${NC}"
    else
        echo -e "   ${RED}✗ State directory missing${NC}"
        ISSUES=$((ISSUES + 1))
    fi

    # Check baseline
    if [ -f "$HBFS_STATE_DIR/quality-baseline.json" ]; then
        echo -e "   ${GREEN}✓ Quality baseline exists${NC}"
    else
        echo -e "   ${YELLOW}⚠ Quality baseline missing (run setup to create)${NC}"
    fi

    # Check Mix task
    if mix help quality.hbfs >/dev/null 2>&1; then
        echo -e "   ${GREEN}✓ Mix task available${NC}"
    else
        echo -e "   ${YELLOW}⚠ Mix task not compiled yet${NC}"
    fi

    echo ""

    if [ $ISSUES -eq 0 ]; then
        echo -e "${GREEN}✅ HBFS is fully installed and configured${NC}"
        return 0
    else
        echo -e "${RED}❌ HBFS installation has $ISSUES issues${NC}"
        return 1
    fi
}

remove_hbfs() {
    echo -e "${YELLOW}🗑️ Removing HBFS installation...${NC}"

    # Reset git hooks path
    git config --unset core.hooksPath 2>/dev/null || true
    echo -e "   ${GREEN}✓ Reset git hooks path${NC}"

    # Remove state directory (optional - ask user)
    read -p "   Remove HBFS state directory? (y/N) " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        rm -rf "$HBFS_STATE_DIR"
        echo -e "   ${GREEN}✓ Removed state directory${NC}"
    fi

    echo ""
    echo -e "${GREEN}✅ HBFS removed${NC}"
}

# ============================================================================
# Main
# ============================================================================

cd "$PROJECT_ROOT"

case "${1:-}" in
    --check)
        print_header
        check_installation
        ;;
    --remove)
        print_header
        remove_hbfs
        ;;
    --quick)
        print_header
        check_prerequisites
        install_hooks
        echo -e "${GREEN}✅ HBFS quick installation complete${NC}"
        echo -e "${YELLOW}   Run './scripts/setup-hbfs.sh' to establish baseline${NC}"
        ;;
    *)
        print_header
        check_prerequisites
        install_hooks
        establish_baseline

        echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo ""
        echo -e "${GREEN}✅ HBFS INSTALLATION COMPLETE${NC}"
        echo ""
        echo -e "${BLUE}HBFS is now enforcing:${NC}"
        echo -e "   ${RED}🔒 HARDER${NC}:  Zero-tolerance for critical violations"
        echo -e "   ${GREEN}📈 BETTER${NC}:  Continuous quality improvement tracking"
        echo -e "   ${CYAN}⚡ FASTER${NC}:  Parallel validation with caching"
        echo -e "   ${MAGENTA}💪 STRONGER${NC}: Compound quality gates"
        echo ""
        echo -e "${BLUE}Commands:${NC}"
        echo -e "   mix quality.hbfs              # Run HBFS assessment"
        echo -e "   mix quality.hbfs --quick      # Quick check"
        echo -e "   mix quality.hbfs --verbose    # Detailed output"
        echo -e "   mix quality.hbfs --compare    # Compare with baseline"
        echo ""
        echo -e "${BLUE}Hooks:${NC}"
        echo -e "   Pre-commit: Blocks commits with critical violations"
        echo -e "   Pre-push: Full quality gates before push"
        echo ""
        echo -e "${GREEN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        ;;
esac
