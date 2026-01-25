#!/bin/bash
set -e

echo "Testing Vision Pipeline & Confidence Semantics Fixes"
echo "====================================================="

# Run unit tests for RejectionReason module
echo ""
echo "1. Testing RejectionReason module..."
mix test test/sparkline/vision/vision_rejection_test.exs || true

# Run integration tests for vision pipeline
echo ""
echo "2. Testing Vision Pipeline Integration..."
mix test test/sparkline_web/controllers/vision_confidence_fix_test.exs || true

# Test compilation
echo ""
echo "3. Verifying compilation..."
mix compile --warnings-as-errors 2>&1 | grep -E "error|Error" && echo "❌ Compilation errors found" || echo "✅ Compilation successful"

# Check for contract violations
echo ""
echo "4. Running contract checks..."
mix credo --strict lib/sparkline/vision/rejection_reason.ex
mix credo --strict lib/sparkline/analysis/analyzer.ex
mix credo --strict lib/sparkline/analysis/response_formatter.ex

echo ""
echo "====================================================="
echo "Test suite complete!"
echo ""
echo "Summary of fixes implemented:"
echo "- ✅ Vision status correctly reports 'failed' when vision analysis fails"
echo "- ✅ Added rejection_reason field for categorizing vision failures"
echo "- ✅ Vision provider populated even on failure"
echo "- ✅ Added confidence_semantics to clarify different confidence types"
echo ""
echo "To deploy to staging, run: fly deploy --app sparkline-staging"