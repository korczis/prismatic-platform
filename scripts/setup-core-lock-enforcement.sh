#!/usr/bin/env bash
set -euo pipefail
#
# CORE_LOCK Enforcement Setup Script
# Classification: ARCHER SUPREME - REVENUE FOCUS MODE
# Version: 1.0.0
# Date: 2025-12-08
#
# This script installs the CORE_LOCK enforcement pre-commit hook
#

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'
BOLD='\033[1m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"

echo -e "${BLUE}${BOLD}"
echo "  ================================================================="
echo "  |                                                               |"
echo "  |   CORE_LOCK ENFORCEMENT SETUP                                 |"
echo "  |   ARCHER SUPREME - Revenue Focus Mode                         |"
echo "  |                                                               |"
echo "  ================================================================="
echo -e "${NC}"

# Check if we're in a git repository
if [ ! -d "$PROJECT_ROOT/.git" ]; then
    echo -e "${RED}Error: Not a git repository${NC}"
    exit 1
fi

# Check if CORE_LOCK.md exists
if [ ! -f "$PROJECT_ROOT/CORE_LOCK.md" ]; then
    echo -e "${RED}Error: CORE_LOCK.md not found${NC}"
    echo -e "${YELLOW}Please create CORE_LOCK.md first${NC}"
    exit 1
fi

# Check if pre-commit-core-lock exists
if [ ! -f "$PROJECT_ROOT/.githooks/pre-commit-core-lock" ]; then
    echo -e "${RED}Error: pre-commit-core-lock hook not found${NC}"
    exit 1
fi

# Make the hook executable
chmod +x "$PROJECT_ROOT/.githooks/pre-commit-core-lock"

# Read existing pre-commit hook if it exists
PRECOMMIT_HOOK="$PROJECT_ROOT/.git/hooks/pre-commit"
PRECOMMIT_SOURCE="$PROJECT_ROOT/.githooks/pre-commit"

# Create or update the main pre-commit hook
echo -e "${BLUE}Configuring pre-commit hook...${NC}"

# Check if pre-commit already exists and includes core-lock
if [ -f "$PRECOMMIT_HOOK" ]; then
    if grep -q "pre-commit-core-lock" "$PRECOMMIT_HOOK"; then
        echo -e "${GREEN}CORE_LOCK enforcement already installed${NC}"
    else
        echo -e "${YELLOW}Adding CORE_LOCK enforcement to existing hook...${NC}"
        # Append core-lock call to existing hook
        cat >> "$PRECOMMIT_HOOK" << 'EOF'

# === CORE_LOCK ENFORCEMENT (Added by setup-core-lock-enforcement.sh) ===
if [ -f "$(git rev-parse --show-toplevel)/.githooks/pre-commit-core-lock" ]; then
    "$(git rev-parse --show-toplevel)/.githooks/pre-commit-core-lock"
    CORE_LOCK_EXIT=$?
    if [ $CORE_LOCK_EXIT -ne 0 ]; then
        exit $CORE_LOCK_EXIT
    fi
fi
# === END CORE_LOCK ENFORCEMENT ===
EOF
        echo -e "${GREEN}CORE_LOCK enforcement added to existing hook${NC}"
    fi
else
    echo -e "${YELLOW}Creating new pre-commit hook with CORE_LOCK enforcement...${NC}"

    # If .githooks/pre-commit exists, use it as base
    if [ -f "$PRECOMMIT_SOURCE" ]; then
        cp "$PRECOMMIT_SOURCE" "$PRECOMMIT_HOOK"
        # Add core-lock call
        cat >> "$PRECOMMIT_HOOK" << 'EOF'

# === CORE_LOCK ENFORCEMENT (Added by setup-core-lock-enforcement.sh) ===
if [ -f "$(git rev-parse --show-toplevel)/.githooks/pre-commit-core-lock" ]; then
    "$(git rev-parse --show-toplevel)/.githooks/pre-commit-core-lock"
    CORE_LOCK_EXIT=$?
    if [ $CORE_LOCK_EXIT -ne 0 ]; then
        exit $CORE_LOCK_EXIT
    fi
fi
# === END CORE_LOCK ENFORCEMENT ===
EOF
    else
        # Create minimal pre-commit with core-lock
        cat > "$PRECOMMIT_HOOK" << 'EOF'
#!/usr/bin/env bash
# Pre-commit hook with CORE_LOCK enforcement

set -Eeuo pipefail

# === CORE_LOCK ENFORCEMENT ===
if [ -f "$(git rev-parse --show-toplevel)/.githooks/pre-commit-core-lock" ]; then
    "$(git rev-parse --show-toplevel)/.githooks/pre-commit-core-lock"
    CORE_LOCK_EXIT=$?
    if [ $CORE_LOCK_EXIT -ne 0 ]; then
        exit $CORE_LOCK_EXIT
    fi
fi
# === END CORE_LOCK ENFORCEMENT ===

exit 0
EOF
    fi
    echo -e "${GREEN}New pre-commit hook created${NC}"
fi

# Make hook executable
chmod +x "$PRECOMMIT_HOOK"

# Verify installation
echo ""
echo -e "${BLUE}Verifying installation...${NC}"

if [ -x "$PRECOMMIT_HOOK" ] && grep -q "pre-commit-core-lock" "$PRECOMMIT_HOOK"; then
    echo -e "${GREEN}${BOLD}"
    echo "  ================================================================="
    echo "  |                                                               |"
    echo "  |   CORE_LOCK ENFORCEMENT INSTALLED SUCCESSFULLY               |"
    echo "  |                                                               |"
    echo "  ================================================================="
    echo -e "${NC}"
    echo ""
    echo -e "${YELLOW}What this means:${NC}"
    echo "  - Modifications to CORE components will be BLOCKED"
    echo "  - Focus your work on PRODUCT development paths"
    echo "  - Use HP4_OVERRIDE=true for critical security/production fixes"
    echo ""
    echo -e "${BLUE}CORE Components (FROZEN):${NC}"
    echo "  - apps/prismatic_ir_pvm/"
    echo "  - apps/prismatic_agents/lib/prismatic_agents/orchestrator.ex"
    echo "  - apps/prismatic_agents/lib/prismatic_agents/coordination/"
    echo "  - apps/prismatic_storage_core/"
    echo "  - apps/prismatic_mcp/"
    echo "  - .aiad/schemas/"
    echo ""
    echo -e "${GREEN}PRODUCT Paths (ACTIVE DEVELOPMENT):${NC}"
    echo "  - apps/prismatic_cer/"
    echo "  - apps/prismatic_web/lib/prismatic_web/live/cer/"
    echo "  - apps/prismatic_osint_*/"
    echo "  - apps/prismatic_browser/"
    echo "  - apps/prismatic_crawler/"
    echo ""
    echo -e "${YELLOW}Read CORE_LOCK.md for full policy details${NC}"
    echo ""
    echo -e "${RED}REMEMBER: Focus on PRODUCTS and SALES - HP4 first!${NC}"
else
    echo -e "${RED}Installation verification failed${NC}"
    exit 1
fi
