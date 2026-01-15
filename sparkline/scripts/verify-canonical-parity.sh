#!/bin/bash
# CANONICAL PARITY VERIFICATION SCRIPT
# Verifies that GET /api/v1/analyses/:id returns exact canonical engine structure

set -e

echo "===================================="
echo "CANONICAL PARITY VERIFICATION"
echo "===================================="
echo ""

# Run the comprehensive canonical parity test
echo "1. Running canonical parity test suite..."
mix test test/sparkline_web/controllers/api/v1/canonical_parity_test.exs --color

echo ""
echo "2. Running canonical contract test suite..."
mix test test/sparkline_web/contracts/canonical_output_contract_test.exs --color

echo ""
echo "3. Verifying OpenAPI spec has canonical field names..."
echo "   Checking for 'epistemic' (not 'epistemic_analysis'):"
if jq '.components.schemas.AnalysisResult.properties | has("epistemic")' priv/static/openapi.json | grep -q true; then
    echo "   ✅ OpenAPI has 'epistemic' field"
else
    echo "   ❌ OpenAPI missing 'epistemic' field"
    exit 1
fi

if jq '.components.schemas.AnalysisResult.properties | has("epistemic_analysis")' priv/static/openapi.json | grep -q false; then
    echo "   ✅ OpenAPI does not have deprecated 'epistemic_analysis' field"
else
    echo "   ❌ OpenAPI still has deprecated 'epistemic_analysis' field"
    exit 1
fi

echo ""
echo "===================================="
echo "✅ CANONICAL PARITY VERIFIED"
echo "===================================="
echo ""
echo "GET /api/v1/analyses/:id now returns the EXACT canonical engine structure:"
echo "  ✅ meta block - preserved with all fields"
echo "  ✅ interpretation block - preserved with all fields"
echo "  ✅ platform_intelligence block - with full decision_gates"
echo "  ✅ analysis_traits block - with complete virality_scores"
echo "  ✅ counterfactuals block - with scenario_count and scenarios"
echo "  ✅ analysis block - with decision, score, confidence, epistemic_status"
echo "  ✅ epistemic field - using canonical name (not epistemic_analysis)"
echo "  ✅ All other canonical fields preserved 1:1"
echo ""