#!/bin/bash
set -euo pipefail
#
# QDP Enforcement Setup Script
# ABSOLUTE ENFORCEMENT: Installs pre-commit hooks and QDP tooling
#
# Author: ARCHER SUPREME (Claude)
# Version: 5.0
# Date: 2025-12-03
#
# Usage:
#   ./scripts/setup-qdp-enforcement.sh
#
# What it does:
#   1. Installs pre-commit hook that BLOCKS commits
#   2. Creates QDP calculation Mix tasks
#   3. Initializes session tracking
#   4. Validates enforcement setup

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

echo -e "${BLUE}🚨 QDP ENFORCEMENT SETUP v5.0 - ABSOLUTE DEPLOYMENT${NC}"
echo "=================================================================="

# Check if we're in the right directory
if [ ! -f "mix.exs" ]; then
    echo -e "${RED}❌ Error: Please run this script from the project root directory${NC}"
    exit 1
fi

# 1. Install pre-commit hook
echo -e "${YELLOW}📦 Installing pre-commit hook...${NC}"

if [ ! -f "scripts/pre-commit-qdp.sh" ]; then
    echo -e "${RED}❌ Error: scripts/pre-commit-qdp.sh not found${NC}"
    exit 1
fi

# Make sure .git/hooks directory exists
mkdir -p .git/hooks

# Copy and make executable
cp scripts/pre-commit-qdp.sh .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

echo -e "${GREEN}✅ Pre-commit hook installed: .git/hooks/pre-commit${NC}"

# 2. Initialize session tracking
echo -e "${YELLOW}📊 Initializing QDP session tracking...${NC}"

QDP_SESSION_FILE="./.qdp-session-$(date +%Y-%m-%d)"
echo "0" > "$QDP_SESSION_FILE"

echo -e "${GREEN}✅ Session file created: $QDP_SESSION_FILE${NC}"

# 3. Create QDP calculation script if it doesn't exist
echo -e "${YELLOW}🔧 Setting up QDP calculation tooling...${NC}"

if [ ! -f "scripts/calculate-qdp.sh" ]; then
    cat > scripts/calculate-qdp.sh << 'EOF'
#!/bin/bash
#
# QDP Calculation Script
# Calculates current Quality Debt Points
#

set -Eeuo pipefail

# Colors
BLUE='\033[0;34m'
NC='\033[0m'

echo -e "${BLUE}📊 QDP Calculation${NC}"
echo "==================="

# Count TODOs
todos_count=$(find . -name "*.ex" -o -name "*.exs" | xargs grep -c "# TODO" 2>/dev/null | awk -F: '{sum += $2} END {print sum+0}')

# Get Credo counts
credo_warnings=0
credo_readability=0
credo_refactoring=0
credo_consistency=0

if command -v mix >/dev/null 2>&1; then
    credo_warnings=$(mix credo --strict 2>&1 | grep -c "warning" || echo 0)
    credo_readability=$(mix credo --strict 2>&1 | grep -c "readability" || echo 0)
    credo_refactoring=$(mix credo --strict 2>&1 | grep -c "refactor" || echo 0)
    credo_consistency=$(mix credo --strict 2>&1 | grep -c "consistency" || echo 0)
fi

# Calculate QDP
todo_qdp=$((todos_count * 2))
warning_qdp=$((credo_warnings * 2))
readability_qdp=$((credo_readability * 1))
refactoring_qdp=$((credo_refactoring * 3 / 2))
consistency_qdp=$((credo_consistency * 1))

total_qdp=$((todo_qdp + warning_qdp + readability_qdp + refactoring_qdp + consistency_qdp))

echo "TODOs: $todos_count × 2 = $todo_qdp QDP"
echo "Credo Warnings: $credo_warnings × 2 = $warning_qdp QDP"
echo "Credo Readability: $credo_readability × 1 = $readability_qdp QDP"
echo "Credo Refactoring: $credo_refactoring × 1.5 = $refactoring_qdp QDP"
echo "Credo Consistency: $credo_consistency × 1 = $consistency_qdp QDP"
echo ""
echo "TOTAL QDP: $total_qdp"

# Determine required quota
if [ "$total_qdp" -ge 5000 ]; then
    required_quota=50
    phase="CRISIS"
elif [ "$total_qdp" -ge 500 ]; then
    required_quota=30
    phase="Crisis"
elif [ "$total_qdp" -ge 300 ]; then
    required_quota=20
    phase="Aggressive"
elif [ "$total_qdp" -ge 150 ]; then
    required_quota=15
    phase="Accelerated"
elif [ "$total_qdp" -ge 75 ]; then
    required_quota=10
    phase="Standard"
else
    required_quota=$total_qdp
    phase="Final Push"
fi

echo "Phase: $phase"
echo "Required Quota: $required_quota QDP per session"
EOF

    chmod +x scripts/calculate-qdp.sh
fi

echo -e "${GREEN}✅ QDP calculation script ready: scripts/calculate-qdp.sh${NC}"

# 4. Test the setup
echo -e "${YELLOW}🧪 Testing QDP enforcement setup...${NC}"

# Test pre-commit hook
if [ -x ".git/hooks/pre-commit" ]; then
    echo -e "${GREEN}✅ Pre-commit hook is executable${NC}"
else
    echo -e "${RED}❌ Pre-commit hook is not executable${NC}"
    exit 1
fi

# Test QDP calculation
if ./scripts/calculate-qdp.sh > /dev/null 2>&1; then
    echo -e "${GREEN}✅ QDP calculation script works${NC}"
else
    echo -e "${RED}❌ QDP calculation script failed${NC}"
    exit 1
fi

# 5. Add Mix tasks alias if not exists
echo -e "${YELLOW}🔧 Setting up Mix task aliases...${NC}"

if ! grep -q "qdp.status" mix.exs 2>/dev/null; then
    echo ""
    echo -e "${YELLOW}📝 Add these aliases to your mix.exs:${NC}"
    echo ""
    cat << 'EOF'
  defp aliases do
    [
      # ... existing aliases ...
      "qdp.status": ["run", "-e", "IO.puts(File.read!(\".qdp-session-#{Date.utc_today()}\") |> String.trim())"],
      "qdp.calculate": ["cmd", "./scripts/calculate-qdp.sh"],
      # ... other aliases ...
    ]
  end
EOF
    echo ""
    echo -e "${YELLOW}Or run QDP commands directly:${NC}"
    echo "  ./scripts/calculate-qdp.sh"
    echo "  cat .qdp-session-\$(date +%Y-%m-%d)"
else
    echo -e "${GREEN}✅ Mix task aliases detected${NC}"
fi

# 6. Final status
echo ""
echo -e "${GREEN}🚀 QDP ENFORCEMENT v5.0 SETUP COMPLETE${NC}"
echo "=================================================================="
echo ""
echo -e "${BLUE}What's installed:${NC}"
echo "  ✅ Pre-commit hook: .git/hooks/pre-commit"
echo "  ✅ Session tracking: $QDP_SESSION_FILE"
echo "  ✅ Calculation script: scripts/calculate-qdp.sh"
echo ""
echo -e "${BLUE}How it works:${NC}"
echo "  🚨 Every commit attempt will check QDP quota"
echo "  📊 Current QDP and session progress are calculated"
echo "  ❌ Commits are BLOCKED unless quota is met"
echo "  ✅ Quota satisfied = commit proceeds"
echo ""
echo -e "${BLUE}Quick commands:${NC}"
echo "  ./scripts/calculate-qdp.sh     # Check current QDP"
echo "  cat $QDP_SESSION_FILE          # Check session progress"
echo "  /quality-enforce               # Run QDP elimination"
echo ""
echo -e "${YELLOW}⚠️  ABSOLUTE ENFORCEMENT IS NOW ACTIVE${NC}"
echo -e "${YELLOW}⚠️  ALL COMMITS WILL BE BLOCKED UNTIL QDP QUOTA MET${NC}"
echo ""
echo -e "${GREEN}Ready for CRISIS PHASE operation (50 QDP per session)${NC}"
echo "=================================================================="