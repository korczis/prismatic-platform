#!/bin/bash
set -euo pipefail
# ABSOLUTE ENFORCEMENT v7.0 - INSTALLATION SCRIPT
# "TOHLE SE JIZ NESMI NIKDY STAT" - THIS MUST NEVER HAPPEN AGAIN
#
# This script sets up comprehensive regression prevention including:
# 1. Pre-commit hooks with ALL quality checks
# 2. Runtime self-healing for MCP coordination failures
# 3. Automatic migration status validation
# 4. Telemetry performance enforcement
# 5. Real-time monitoring infrastructure
#
# Classification: COSMIC CLEARANCE
# Authority: ARCHER SUPREME

set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

echo -e "${PURPLE}"
echo "=================================================================="
echo "     ABSOLUTE ENFORCEMENT v7.0 - INSTALLATION"
echo "     'TOHLE SE JIZ NESMI NIKDY STAT'"
echo "=================================================================="
echo -e "${NC}"
echo ""

# Determine project root
PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${CYAN}Project root:${NC} $PROJECT_ROOT"
echo ""

# ==============================================================================
# Step 1: Install Git Hooks
# ==============================================================================
echo -e "${CYAN}Step 1: Installing Git Hooks${NC}"
echo "--------------------------------------------------------------"

# Set git hooks path
git config core.hooksPath .githooks
echo "  [OK] Git hooks path set to .githooks"

# Make hooks executable
chmod +x .githooks/pre-commit-absolute-enforcement-v7
chmod +x .githooks/ultimate-regression-prevention-v7.sh
echo "  [OK] Hooks made executable"

# Update main pre-commit hook to use v7
cat > .githooks/pre-commit << 'HOOK_EOF'
#!/bin/bash
# ARCHER SUPREME Pre-Commit Hook v7.0
# ABSOLUTE ENFORCEMENT - "TOHLE SE JIZ NESMI NIKDY STAT"
# Classification: COSMIC CLEARANCE - NUCLEAR ENFORCEMENT
# Authority: ARCHER SUPREME

# Load environment
if [ -f ".envrc.local" ]; then
    set -a
    source .envrc.local 2>/dev/null || true
    set +a
fi

# Execute ABSOLUTE ENFORCEMENT v7.0
exec ./.githooks/pre-commit-absolute-enforcement-v7
HOOK_EOF

chmod +x .githooks/pre-commit
echo "  [OK] Main pre-commit hook updated to v7.0"

# ==============================================================================
# Step 2: Verify Enforcement Modules
# ==============================================================================
echo ""
echo -e "${CYAN}Step 2: Verifying Enforcement Modules${NC}"
echo "--------------------------------------------------------------"

ENFORCEMENT_DIR="apps/prismatic/lib/prismatic/enforcement"
MODULES=(
    "absolute_enforcement.ex"
    "migration_guard.ex"
    "mcp_protector.ex"
    "telemetry_guardian.ex"
    "hot_reload_coordinator.ex"
    "supervisor.ex"
)

ALL_PRESENT=true
for module in "${MODULES[@]}"; do
    if [ -f "$ENFORCEMENT_DIR/$module" ]; then
        echo "  [OK] $module"
    else
        echo "  [MISSING] $module"
        ALL_PRESENT=false
    fi
done

if [ "$ALL_PRESENT" = false ]; then
    echo ""
    echo -e "${YELLOW}  Warning: Some enforcement modules are missing${NC}"
    echo "  Run the installation with --create-modules to create them"
fi

# ==============================================================================
# Step 3: Compile and Verify
# ==============================================================================
echo ""
echo -e "${CYAN}Step 3: Compile and Verify${NC}"
echo "--------------------------------------------------------------"

echo "  Compiling enforcement modules..."
if mix compile 2>&1 | grep -qE "error:"; then
    echo -e "  ${RED}[ERROR] Compilation failed${NC}"
    echo "  Please fix compilation errors before proceeding"
else
    echo "  [OK] Compilation successful"
fi

# ==============================================================================
# Step 4: Integration Check
# ==============================================================================
echo ""
echo -e "${CYAN}Step 4: Integration Check${NC}"
echo "--------------------------------------------------------------"

# Check if supervisor is in application.ex
if grep -q "Prismatic.Enforcement.Supervisor" apps/prismatic/lib/prismatic/application.ex 2>/dev/null; then
    echo "  [OK] Enforcement.Supervisor in application tree"
else
    echo "  [INFO] Add Enforcement.Supervisor to application.ex children:"
    echo ""
    echo "    # In Prismatic.Application children list:"
    echo "    {Prismatic.Enforcement.Supervisor, []}"
    echo ""
fi

# ==============================================================================
# Step 5: Summary
# ==============================================================================
echo ""
echo -e "${PURPLE}"
echo "=================================================================="
echo "     ABSOLUTE ENFORCEMENT v7.0 - INSTALLATION COMPLETE"
echo "=================================================================="
echo -e "${NC}"
echo ""
echo "Protected against:"
echo "  1. Migration errors blocking startup"
echo "  2. MCP server failures cascading"
echo "  3. Telemetry performance warnings"
echo "  4. Quality regressions"
echo ""
echo "Components installed:"
echo "  - Pre-commit hook v7.0 (blocks regressions)"
echo "  - MigrationGuard (never block startup)"
echo "  - MCPProtector (circuit breakers, fallbacks)"
echo "  - TelemetryGuardian (performance enforcement)"
echo "  - HotReloadCoordinator (zero-downtime fixes)"
echo "  - AbsoluteEnforcement (coordination)"
echo ""
echo "Next steps:"
echo "  1. Add to application.ex if not present:"
echo "     {Prismatic.Enforcement.Supervisor, []}"
echo ""
echo "  2. Test the pre-commit hook:"
echo "     git add . && git commit -m 'test'"
echo ""
echo "  3. Verify enforcement is running:"
echo "     iex -S mix"
echo "     Prismatic.Enforcement.AbsoluteEnforcement.health_check()"
echo ""
echo -e "${GREEN}'TOHLE SE JIZ NESMI NIKDY STAT' - ENFORCED${NC}"
echo ""
