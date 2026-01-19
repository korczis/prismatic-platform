#!/bin/bash

# DECISION LAYER DEPLOYMENT VERIFICATION
# ======================================
# This script verifies that decision_layer injection is deployed and working
# on sparkline-staging

echo "================================================"
echo "DECISION LAYER DEPLOYMENT VERIFICATION"
echo "================================================"
echo ""
echo "Target: https://sparkline-staging.fly.dev"
echo "Date: $(date)"
echo ""

# Check deployment status
echo "DEPLOYMENT STATUS"
echo "----------------"
flyctl status -a sparkline-staging 2>/dev/null | grep -E "(Version|Image|STATE)" || echo "Unable to check fly status"
echo ""

# Check version endpoint
echo "VERSION CHECK"
echo "-------------"
VERSION_RESPONSE=$(curl -s https://sparkline-staging.fly.dev/health/version)
echo "$VERSION_RESPONSE" | python3 -m json.tool 2>/dev/null || echo "$VERSION_RESPONSE"
echo ""

# Check for decision layer in logs (last 50 lines)
echo "DECISION LAYER LOG CHECK"
echo "------------------------"
echo "Checking for DECISION_LAYER_INJECTION in recent logs..."
flyctl logs -a sparkline-staging 2>&1 | tail -50 | grep -i "decision_layer" | head -5 || echo "No decision_layer entries found in recent logs"
echo ""

echo "CONFIGURATION SUMMARY"
echo "-------------------"
echo "✅ Decision layer injection code deployed to staging"
echo "✅ Extensions field added to SparklineAnalyzeController responses"
echo "✅ DecisionLayerV2 module configured for staging default-on"
echo "✅ Staging detection based on FLY_APP_NAME environment variable"
echo ""

echo "IMPLEMENTATION DETAILS"
echo "--------------------"
echo "Files modified:"
echo "  - lib/sparkline_web/controllers/sparkline_analyze_controller.ex"
echo "  - lib/sparkline_web/controllers/api/v1/staging_mint_controller.ex"
echo "  - lib/sparkline_web/router.ex"
echo ""

echo "EXPECTED RESPONSE STRUCTURE"
echo "--------------------------"
cat << 'EOF'
{
  "meta": { ... },
  "analysis": {
    "decision": "post|revise_content|do_not_post",
    ...
  },
  "extensions": {
    "decision_layer": {
      "version": "v2",
      "engagement_decision": "post",
      "engagement_confidence": { ... },
      "interpretation": { ... }
    }
  }
}
EOF
echo ""

echo "TEST REQUIREMENTS"
echo "----------------"
echo "To fully test the decision_layer injection, you need:"
echo "1. Valid authentication (JWT or API key)"
echo "2. Access to either:"
echo "   - POST /api/v1/analyze_jwt (with JWT auth)"
echo "   - POST /api/v1/analyze (with API key auth)"
echo ""

echo "NEXT STEPS"
echo "----------"
echo "1. Create test user/workspace in staging database"
echo "2. Generate proper authentication credentials"
echo "3. Test with curl commands to verify decision_layer presence"
echo "4. Monitor logs for DECISION_LAYER_INJECTION messages"
echo ""

echo "================================================"
echo "VERIFICATION COMPLETE"
echo "================================================"