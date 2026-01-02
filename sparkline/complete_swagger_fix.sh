#!/bin/bash

echo "🎯 COMPLETING SWAGGER UI FIX FOR ALL CONTROLLERS"
echo "================================================"
echo

# Function to check if a controller needs fixing
check_controller() {
    local file=$1
    local name=$2

    if grep -q 'request_body:.*"application/json",[[:space:]]*[A-Z]' "$file" 2>/dev/null || \
       grep -q 'responses:.*"application/json",[[:space:]]*[A-Z]' "$file" 2>/dev/null; then
        echo "❌ $name needs fixing"
        return 1
    else
        echo "✅ $name already fixed or doesn't need fixing"
        return 0
    fi
}

# Check status of all controllers
echo "CHECKING CONTROLLER STATUS:"
echo "----------------------------"
check_controller "lib/sparkline_web/controllers/sparkline_analyze_controller.ex" "SparklineAnalyzeController"
check_controller "lib/sparkline_web/controllers/api/v1/auth_controller.ex" "AuthController"
check_controller "lib/sparkline_web/controllers/api/v1/billing_controller.ex" "BillingController"
check_controller "lib/sparkline_web/controllers/api/v1/analysis_controller.ex" "AnalysisController"
check_controller "lib/sparkline_web/controllers/api/v1/user_controller.ex" "UserController"

echo
echo "NEXT STEPS TO COMPLETE FIX:"
echo "----------------------------"
echo "1. For each controller that needs fixing:"
echo "   - Open the file"
echo "   - Find all 'operation' definitions"
echo "   - Replace direct module references with OpenApiSpex.Reference"
echo
echo "2. Pattern to apply:"
echo '   request_body: {"Desc", "application/json",'
echo '                  %OpenApiSpex.Reference{"$ref": "#/components/schemas/SchemaName"}}'
echo
echo "3. After fixing all controllers:"
echo "   - Run: mix compile"
echo "   - Restart: mix phx.server"
echo "   - Test: http://localhost:4000/api/swaggerui"
echo
echo "VERIFICATION COMMAND:"
echo "---------------------"
echo 'curl -s http://localhost:4000/api/openapi | jq ".paths | to_entries | map(select(.value | .. | objects | has(\"requestBody\") or has(\"responses\"))) | .[].key" | head -10'
echo