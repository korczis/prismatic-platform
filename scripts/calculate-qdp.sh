#!/bin/bash
set -euo pipefail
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
