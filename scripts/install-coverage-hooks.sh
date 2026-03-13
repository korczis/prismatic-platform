#!/bin/bash
set -euo pipefail

# ARCHER SUPREME - Coverage Enforcement Pre-commit Hook Installation
# Real implementation with zero simulation

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
HOOKS_DIR="$PROJECT_ROOT/.git/hooks"
PRE_COMMIT_HOOK="$HOOKS_DIR/pre-commit"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🏆 ARCHER SUPREME - Installing Coverage Enforcement Hooks${NC}"
echo "============================================================"

# Check if we're in a git repository
if [[ ! -d "$PROJECT_ROOT/.git" ]]; then
    echo -e "${RED}❌ Error: Not a git repository${NC}"
    echo "Run this script from the project root directory"
    exit 1
fi

# Create hooks directory if it doesn't exist
if [[ ! -d "$HOOKS_DIR" ]]; then
    echo -e "${YELLOW}📁 Creating hooks directory...${NC}"
    mkdir -p "$HOOKS_DIR"
fi

# Backup existing pre-commit hook if it exists
if [[ -f "$PRE_COMMIT_HOOK" ]]; then
    BACKUP_FILE="$PRE_COMMIT_HOOK.backup.$(date +%Y%m%d_%H%M%S)"
    echo -e "${YELLOW}💾 Backing up existing pre-commit hook to:${NC}"
    echo "   $BACKUP_FILE"
    cp "$PRE_COMMIT_HOOK" "$BACKUP_FILE"
fi

# Create the real pre-commit hook with coverage enforcement
echo -e "${BLUE}📝 Creating ARCHER SUPREME pre-commit hook...${NC}"

cat > "$PRE_COMMIT_HOOK" << 'EOF'
#!/bin/bash

# ARCHER SUPREME - Coverage Enforcement Pre-commit Hook
# REAL IMPLEMENTATION - Zero tolerance for coverage degradation

set -Eeuo pipefail

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}🏆 ARCHER SUPREME - Coverage Enforcement${NC}"
echo "============================================================"

# Change to project root
cd "$(git rev-parse --show-toplevel)"

# Check if coverage enforcement is enabled
COVERAGE_ENFORCEMENT=${COVERAGE_ENFORCEMENT:-true}
if [[ "$COVERAGE_ENFORCEMENT" == "false" ]]; then
    echo -e "${YELLOW}⚠️  Coverage enforcement disabled (COVERAGE_ENFORCEMENT=false)${NC}"
    echo -e "${GREEN}✅ Pre-commit check passed (enforcement disabled)${NC}"
    exit 0
fi

# Check for emergency override
EMERGENCY_OVERRIDE=${EMERGENCY_OVERRIDE:-false}
EMERGENCY_REASON=${EMERGENCY_REASON:-""}

if [[ "$EMERGENCY_OVERRIDE" == "true" ]]; then
    if [[ -z "$EMERGENCY_REASON" ]]; then
        echo -e "${RED}❌ Emergency override requires reason:${NC}"
        echo "   export EMERGENCY_REASON='Critical security fix'"
        echo "   git commit -m 'your message'"
        exit 1
    fi

    echo -e "${YELLOW}⚠️  EMERGENCY OVERRIDE ACTIVATED${NC}"
    echo -e "${YELLOW}⚠️  Reason: $EMERGENCY_REASON${NC}"

    # Log emergency override for audit trail
    echo "$(date --iso-8601=seconds) EMERGENCY_OVERRIDE: $EMERGENCY_REASON" >> .coverage_overrides.log

    # Still run coverage enforcement but allow degradation
    echo -e "${BLUE}🔍 Running coverage check (emergency override mode)...${NC}"
    if mix coverage.enforce --emergency-override --reason "$EMERGENCY_REASON"; then
        echo -e "${YELLOW}⚠️  Pre-commit check passed with emergency override${NC}"
        echo -e "${YELLOW}📝 Override logged to .coverage_overrides.log${NC}"
        exit 0
    else
        echo -e "${RED}❌ Coverage enforcement failed even with override${NC}"
        exit 1
    fi
fi

# Standard coverage enforcement
echo -e "${BLUE}🔍 Running coverage enforcement...${NC}"
if mix coverage.enforce; then
    echo -e "${GREEN}✅ Coverage enforcement passed${NC}"
    echo -e "${GREEN}✅ Pre-commit check complete${NC}"
    exit 0
else
    COVERAGE_EXIT_CODE=$?
    echo -e "${RED}❌ Coverage enforcement failed${NC}"
    echo
    echo -e "${YELLOW}💡 Options to proceed:${NC}"
    echo "   1. Write more tests to maintain/improve coverage"
    echo "   2. Remove unused code"
    echo "   3. Emergency override (for critical fixes only):"
    echo "      export EMERGENCY_OVERRIDE=true"
    echo "      export EMERGENCY_REASON='Critical security fix'"
    echo "      git commit -m 'your message'"
    echo
    echo -e "${RED}❌ Commit blocked due to coverage degradation${NC}"
    exit $COVERAGE_EXIT_CODE
fi
EOF

# Make the hook executable
chmod +x "$PRE_COMMIT_HOOK"

echo -e "${GREEN}✅ Pre-commit hook installed successfully${NC}"

# Verify Mix task availability
echo -e "${BLUE}🔍 Verifying Mix task availability...${NC}"
if mix help coverage.enforce >/dev/null 2>&1; then
    echo -e "${GREEN}✅ mix coverage.enforce task is available${NC}"
else
    echo -e "${YELLOW}⚠️  mix coverage.enforce task not found${NC}"
    echo -e "${YELLOW}   Make sure you've run: mix compile${NC}"
fi

# Test the hook (dry run)
echo -e "${BLUE}🧪 Testing hook installation...${NC}"
if [[ -x "$PRE_COMMIT_HOOK" ]]; then
    echo -e "${GREEN}✅ Hook is executable${NC}"

    # Show hook content preview
    echo -e "${BLUE}📄 Hook preview (first 10 lines):${NC}"
    head -n 10 "$PRE_COMMIT_HOOK" | sed 's/^/   /'
    echo "   ... (hook continues)"
else
    echo -e "${RED}❌ Hook is not executable${NC}"
    exit 1
fi

echo
echo -e "${GREEN}🎉 ARCHER SUPREME Coverage Enforcement Installed!${NC}"
echo "============================================================"
echo -e "${GREEN}✅ Pre-commit hook: $PRE_COMMIT_HOOK${NC}"
echo -e "${GREEN}✅ Coverage enforcement: ACTIVE${NC}"
echo -e "${GREEN}✅ Zero degradation tolerance: ENFORCED${NC}"
echo
echo -e "${BLUE}Usage:${NC}"
echo "   • Normal commits: Coverage enforcement runs automatically"
echo "   • Emergency override: export EMERGENCY_OVERRIDE=true && export EMERGENCY_REASON='reason'"
echo "   • Disable enforcement: export COVERAGE_ENFORCEMENT=false"
echo
echo -e "${YELLOW}⚠️  Emergency overrides are logged to .coverage_overrides.log for audit${NC}"
echo -e "${BLUE}🔗 Integration: Quality gates, GitLab CI/CD, AIAD agents${NC}"
echo
echo -e "${GREEN}Ready for zero-tolerance coverage enforcement!${NC}"
EOF

# Make the installation script executable
chmod +x "$SCRIPT_DIR/install-coverage-hooks.sh"

echo -e "${BLUE}📝 Installation script created at: $SCRIPT_DIR/install-coverage-hooks.sh${NC}"
echo -e "${BLUE}🚀 Run this script to install coverage enforcement hooks${NC}"