#!/bin/bash
set -Eeuo pipefail

# Route Testing Script for ARCHER Command Center Strategic Analysis
echo "=== ARCHER COMMAND CENTER ROUTE INTELLIGENCE ==="
echo "Mission: Complete route analysis for demo readiness"
echo "Started: $(date)"
echo

# Test categories with strategic importance
declare -A routes=(
    # CRITICAL DEMO ROUTES - Real-time Performance Metrics (PRIORITY 1)
    ["dashboard"]="/dashboard"
    ["system-cpu"]="/system/cpu"
    ["system-memory"]="/system/memory"
    ["system-storage"]="/system/storage"
    ["analytics-operations"]="/analytics/operations"
    ["analytics-latency"]="/analytics/latency"

    # CORE PLATFORM FEATURES (PRIORITY 2)
    ["landing"]="/"
    ["adapters"]="/adapters"
    ["adapters-status"]="/adapters/status"
    ["adapters-health"]="/adapters/health"

    # AI & LLM CAPABILITIES (PRIORITY 2)
    ["llm-hub"]="/llm"
    ["blackboard"]="/blackboard"
    ["ide"]="/ide"

    # OSINT INTELLIGENCE PLATFORM (PRIORITY 2)
    ["osint-main"]="/osint"
    ["osint-reports"]="/osint/reports"
    ["osint-graph"]="/osint/graph"
    ["osint-analyze"]="/osint/analyze"
    ["email-investigation"]="/osint/email"

    # ENTERPRISE FEATURES (PRIORITY 3)
    ["enterprise"]="/enterprise"
    ["enterprise-financial"]="/enterprise/financial"
    ["enterprise-revenue"]="/enterprise/revenue"
    ["enterprise-risk"]="/enterprise/risk"
    ["enterprise-market"]="/enterprise/market"

    # LEGAL INTELLIGENCE (PRIORITY 3)
    ["legal-performance"]="/legal/performance"
    ["legal-cases"]="/legal/cases"
    ["legal-compliance"]="/legal/compliance"

    # AGENT COORDINATION (PRIORITY 4 - Has Missing Modules)
    ["agents-registry"]="/agents"
    ["agents-management"]="/agents/management"
    ["agents-coordination"]="/agents/coordination"
    ["agents-performance"]="/agents/performance"

    # SETTINGS & ADMINISTRATION (PRIORITY 4)
    ["settings-system"]="/settings/system"
    ["settings-users"]="/settings/users"
    ["settings-security"]="/settings/security"
)

declare -A api_routes=(
    # CRITICAL REAL-TIME APIS (PRIORITY 1)
    ["api-health"]="/api/health"
    ["api-metrics"]="/api/metrics"
    ["api-realtime"]="/api/chart-data/realtime"
    ["api-system-health"]="/api/chart-data/system-health"
    ["api-adapter-performance"]="/api/chart-data/adapter-performance"
    ["api-operations"]="/api/chart-data/operations-analytics"
    ["api-latency"]="/api/chart-data/latency-analytics"

    # PLATFORM APIS (PRIORITY 2)
    ["api-adapters"]="/api/adapters"
    ["api-osint-reports"]="/api/osint/reports"
    ["api-agents"]="/api/agents"
)

# Results tracking
declare -A route_status
declare -A route_errors
total_routes=0
working_routes=0
error_routes=0

echo "=== TESTING USER INTERFACE ROUTES ==="
for name in "${!routes[@]}"; do
    route="${routes[$name]}"
    total_routes=$((total_routes + 1))

    echo -n "Testing $name ($route): "

    # Test route and capture response
    response=$(curl -s -w "HTTPSTATUS:%{http_code}" "http://localhost:4001$route")
    http_code=$(echo "$response" | grep -o "HTTPSTATUS:[0-9]*" | cut -d: -f2)
    body=$(echo "$response" | sed 's/HTTPSTATUS:[0-9]*$//')

    # Analyze response
    if [ "$http_code" = "200" ]; then
        # Check for runtime errors in response
        if echo "$body" | grep -q -E "(RuntimeError|undefined|Exception|Error:|not found|Phoenix.Router.NoRouteError)"; then
            echo "❌ RUNTIME ERROR (HTTP 200 but contains errors)"
            route_status[$name]="RUNTIME_ERROR"
            route_errors[$name]=$(echo "$body" | grep -E "(RuntimeError|undefined|Exception|Error:|not found)" | head -1)
            error_routes=$((error_routes + 1))
        else
            echo "✅ OK"
            route_status[$name]="OK"
            working_routes=$((working_routes + 1))
        fi
    elif [ "$http_code" = "500" ]; then
        echo "❌ SERVER ERROR (500)"
        route_status[$name]="SERVER_ERROR"
        route_errors[$name]="HTTP 500 - Server Error"
        error_routes=$((error_routes + 1))
    elif [ "$http_code" = "404" ]; then
        echo "❌ NOT FOUND (404)"
        route_status[$name]="NOT_FOUND"
        route_errors[$name]="HTTP 404 - Route Not Found"
        error_routes=$((error_routes + 1))
    else
        echo "❓ UNEXPECTED ($http_code)"
        route_status[$name]="UNEXPECTED"
        route_errors[$name]="HTTP $http_code"
        error_routes=$((error_routes + 1))
    fi
done

echo
echo "=== TESTING API ENDPOINTS ==="
for name in "${!api_routes[@]}"; do
    route="${api_routes[$name]}"
    total_routes=$((total_routes + 1))

    echo -n "Testing $name ($route): "

    # Test API route with JSON header
    response=$(curl -s -w "HTTPSTATUS:%{http_code}" -H "Accept: application/json" "http://localhost:4001$route")
    http_code=$(echo "$response" | grep -o "HTTPSTATUS:[0-9]*" | cut -d: -f2)
    body=$(echo "$response" | sed 's/HTTPSTATUS:[0-9]*$//')

    # Analyze API response
    if [ "$http_code" = "200" ]; then
        # Check if valid JSON
        if echo "$body" | jq . >/dev/null 2>&1; then
            echo "✅ OK (Valid JSON)"
            route_status[$name]="OK"
            working_routes=$((working_routes + 1))
        else
            echo "⚠️  OK but Invalid JSON"
            route_status[$name]="INVALID_JSON"
            route_errors[$name]="HTTP 200 but invalid JSON response"
            error_routes=$((error_routes + 1))
        fi
    elif [ "$http_code" = "500" ]; then
        echo "❌ SERVER ERROR (500)"
        route_status[$name]="SERVER_ERROR"
        route_errors[$name]="HTTP 500 - Server Error"
        error_routes=$((error_routes + 1))
    else
        echo "❓ UNEXPECTED ($http_code)"
        route_status[$name]="UNEXPECTED"
        route_errors[$name]="HTTP $http_code"
        error_routes=$((error_routes + 1))
    fi
done

echo
echo "=== STRATEGIC ROUTE ANALYSIS SUMMARY ==="
echo "Total Routes Tested: $total_routes"
echo "Working Routes: $working_routes"
echo "Error Routes: $error_routes"
echo "Success Rate: $(( (working_routes * 100) / total_routes ))%"
echo

echo "=== DEMO READINESS ASSESSMENT ==="
echo
echo "PRIORITY 1 - CRITICAL DEMO FEATURES (Real-time Performance Metrics):"
for route in "dashboard" "system-cpu" "system-memory" "system-storage" "analytics-operations" "analytics-latency" "api-metrics" "api-system-health" "api-realtime"; do
    if [[ -v route_status[$route] ]]; then
        status="${route_status[$route]}"
        case $status in
            "OK") echo "  ✅ $route: READY FOR DEMO" ;;
            *) echo "  ❌ $route: ${route_errors[$route]}" ;;
        esac
    fi
done

echo
echo "PRIORITY 2 - CORE PLATFORM FEATURES:"
for route in "landing" "adapters" "llm-hub" "osint-main" "osint-reports" "api-adapters"; do
    if [[ -v route_status[$route] ]]; then
        status="${route_status[$route]}"
        case $status in
            "OK") echo "  ✅ $route: READY" ;;
            *) echo "  ❌ $route: ${route_errors[$route]}" ;;
        esac
    fi
done

echo
echo "PRIORITY 3 - ENTERPRISE & SPECIALIZED FEATURES:"
for route in "enterprise" "legal-performance" "osint-analyze"; do
    if [[ -v route_status[$route] ]]; then
        status="${route_status[$route]}"
        case $status in
            "OK") echo "  ✅ $route: READY" ;;
            *) echo "  ❌ $route: ${route_errors[$route]}" ;;
        esac
    fi
done

echo
echo "PRIORITY 4 - AGENT COORDINATION (Known Issues):"
for route in "agents-management" "agents-coordination" "agents-performance"; do
    if [[ -v route_status[$route] ]]; then
        status="${route_status[$route]}"
        case $status in
            "OK") echo "  ✅ $route: READY" ;;
            *) echo "  ❌ $route: ${route_errors[$route]}" ;;
        esac
    fi
done

echo
echo "=== ARCHER INTELLIGENCE ASSESSMENT ==="
if [ $error_routes -eq 0 ]; then
    echo "🎯 MISSION STATUS: ALL ROUTES OPERATIONAL - DEMO READY"
elif [ $working_routes -gt $((total_routes * 80 / 100)) ]; then
    echo "✅ MISSION STATUS: DEMO READY (>80% routes operational)"
    echo "📋 RECOMMENDATION: Proceed with demo, fix non-critical issues post-demo"
elif [ $working_routes -gt $((total_routes * 60 / 100)) ]; then
    echo "⚠️  MISSION STATUS: DEMO RISK (60-80% routes operational)"
    echo "📋 RECOMMENDATION: Fix critical routes before demo"
else
    echo "❌ MISSION STATUS: DEMO NOT READY (<60% routes operational)"
    echo "📋 RECOMMENDATION: Major fixes required before demo"
fi

echo
echo "=== END REPORT ==="
echo "Completed: $(date)"