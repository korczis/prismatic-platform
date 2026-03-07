#!/bin/bash
set -euo pipefail

# HAWKEYE Smoke Test
# Purpose: Test HAWKEYE endpoints
# Target: <= 30 lines

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HAWKEYE_RESULT=""
OVERALL_RESULT=0

echo "🎯 HAWKEYE SMOKE TEST"
echo "============================================"

# Run tests
echo "🔍 Testing HAWKEYE-4001..."
bash "$SCRIPT_DIR/smoke-4001.sh" && HAWKEYE_RESULT="PASS" || { HAWKEYE_RESULT="FAIL"; OVERALL_RESULT=1; }
echo ""

# Print summary
echo "============================================"
echo "📊 SMOKE TEST SUMMARY"
echo "============================================"

if [[ "$HAWKEYE_RESULT" == "PASS" ]]; then
    echo "✅ HAWKEYE-4001: PASS"
else
    echo "❌ HAWKEYE-4001: FAIL"
fi

echo "============================================"

if [[ $OVERALL_RESULT -eq 0 ]]; then
    echo "🎉 TESTS PASSED - HAWKEYE endpoints verified"
    exit 0
else
    echo "💥 TESTS FAILED"
    exit 1
fi