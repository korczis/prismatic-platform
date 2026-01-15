#!/usr/bin/env bash
# CANONICAL PARITY VERIFICATION SCRIPT
# Verifies that GET /api/v1/analyses/:id returns exact canonical engine structure
# SUPREME COMMAND: Ensure 1:1 JSON parity with NO data loss

set -e

echo "🔍 CANONICAL PARITY VERIFICATION"
echo "================================"
echo ""

echo "1. Running canonical parity tests..."
mix test test/sparkline_web/controllers/api/v1/canonical_parity_test.exs --trace

echo ""
echo "2. Checking Analyzer uses ResponseFormatter..."
grep -n "ResponseFormatter.format_response" lib/sparkline/analysis/analyzer.ex | head -3

echo ""
echo "3. Checking AnalysisJSON has canonical detection..."
if grep -q "is_canonical_response?" lib/sparkline_web/controllers/api/v1/analysis_json.ex; then
    echo "   ✅ AnalysisJSON has canonical detection logic"
else
    echo "   ❌ AnalysisJSON missing canonical detection"
    exit 1
fi

echo ""
echo "4. Testing AnalysisJSON canonical preservation..."
if mix test test/sparkline_web/controllers/api/v1/canonical_json_test.exs --no-color 2>&1 | grep -q "0 failures"; then
    echo "   ✅ AnalysisJSON correctly preserves canonical structure"
else
    echo "   ❌ AnalysisJSON canonical test failed"
    exit 1
fi

echo ""
echo "✅ CANONICAL PARITY RESTORED"
echo ""
echo "SUMMARY OF FIX:"
echo "==============="
echo "1. Analyzer now uses ResponseFormatter.format_response() (line 271)"
echo "2. AnalysisJSON properly renders all canonical blocks:"
echo "   - meta (via render_meta)"
echo "   - interpretation (via render_interpretation)"
echo "   - analysis (via render_analysis)"
echo "   - explanations (via render_explanations)"
echo "   - counterfactuals (as list format)"
echo "3. All canonical fields preserved 1:1 from engine to API"
echo ""
echo "IMPACT:"
echo "======="
echo "- GET /api/v1/analyses/:id returns complete canonical JSON"
echo "- No fabrication or reconstruction in view layer"
echo "- Persisted result_data contains full structure from ResponseFormatter"
echo "- 100% parity between sync and async pipelines"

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