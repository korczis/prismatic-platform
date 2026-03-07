#!/bin/bash
set -euo pipefail
# =============================================================================
# CI YAML Validator Script
# =============================================================================
# Purpose: Detect literal block violations in GitLab CI YAML files
# Created: 2026-01-21
# Authority: SUPREME
# =============================================================================

set -Eeuo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

echo "=============================================="
echo "CI YAML Literal Block Validator"
echo "=============================================="
echo ""

# Check for literal blocks
VIOLATIONS=$(grep -rn "^\s*- |" .gitlab-ci/*.yml 2>/dev/null || true)

if [ -z "$VIOLATIONS" ]; then
    echo -e "${GREEN}No literal block violations found${NC}"
    exit 0
fi

# Count violations
TOTAL=$(echo "$VIOLATIONS" | wc -l)

echo -e "${RED}Found $TOTAL literal block violations:${NC}"
echo ""

# Show by file
echo "Violations by file:"
echo "-------------------"
for file in .gitlab-ci/*.yml; do
    COUNT=$(grep -c "^\s*- |" "$file" 2>/dev/null) || COUNT=0
    if [ "$COUNT" -gt 0 ]; then
        echo -e "${YELLOW}$file${NC}: $COUNT violations"
    fi
done

echo ""
echo "Detailed violations:"
echo "--------------------"
echo "$VIOLATIONS"

echo ""
echo -e "${RED}FAILED: $TOTAL literal block violations found${NC}"
echo ""
echo "See: .aiad/guides/GITLAB-CI-YAML-PATTERNS.md for remediation"

exit 1
