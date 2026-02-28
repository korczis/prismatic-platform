#!/bin/bash
set -Eeuo pipefail

echo "=== ARCHER COMMAND CENTER ROUTE INTELLIGENCE ==="
echo "Mission: Complete route analysis for demo readiness"
echo "Started: $(date)"
echo

# Critical demo routes - Real-time Performance Metrics
echo "=== PRIORITY 1: CRITICAL DEMO FEATURES (Real-time Performance Metrics) ==="
critical_routes=("/" "/dashboard" "/system/cpu" "/system/memory" "/system/storage" "/analytics/operations" "/analytics/latency")
critical_apis=("/api/health" "/api/metrics" "/api/chart-data/realtime" "/api/chart-data/system-health" "/api/chart-data/adapter-performance")

working=0
total=0

for route in "${critical_routes[@]}"; do
    total=$((total + 1))
    echo -n "Testing $route: "

    response=$(curl -s -w "%{http_code}" "http://localhost:4001$route")
    http_code="${response: -3}"

    if [ "$http_code" = "200" ]; then
        echo "✅ OK"
        working=$((working + 1))
    else
        echo "❌ ERROR ($http_code)"
    fi
done

for api in "${critical_apis[@]}"; do
    total=$((total + 1))
    echo -n "Testing $api: "

    response=$(curl -s -w "%{http_code}" -H "Accept: application/json" "http://localhost:4001$api")
    http_code="${response: -3}"

    if [ "$http_code" = "200" ]; then
        # Check if it's valid JSON
        body="${response%???}"
        if echo "$body" | jq . >/dev/null 2>&1; then
            echo "✅ OK (JSON)"
            working=$((working + 1))
        else
            echo "⚠️  OK (Non-JSON)"
            working=$((working + 1))
        fi
    else
        echo "❌ ERROR ($http_code)"
    fi
done

echo
echo "=== PRIORITY 2: CORE PLATFORM FEATURES ==="
core_routes=("/adapters" "/adapters/status" "/llm" "/blackboard" "/osint" "/osint/reports" "/osint/graph")

for route in "${core_routes[@]}"; do
    total=$((total + 1))
    echo -n "Testing $route: "

    response=$(curl -s -w "%{http_code}" "http://localhost:4001$route")
    http_code="${response: -3}"

    if [ "$http_code" = "200" ]; then
        echo "✅ OK"
        working=$((working + 1))
    else
        echo "❌ ERROR ($http_code)"
    fi
done

echo
echo "=== PRIORITY 3: ENTERPRISE & SPECIALIZED FEATURES ==="
enterprise_routes=("/enterprise" "/enterprise/financial" "/enterprise/revenue" "/legal/performance" "/osint/analyze")

for route in "${enterprise_routes[@]}"; do
    total=$((total + 1))
    echo -n "Testing $route: "

    response=$(curl -s -w "%{http_code}" "http://localhost:4001$route")
    http_code="${response: -3}"

    if [ "$http_code" = "200" ]; then
        echo "✅ OK"
        working=$((working + 1))
    else
        echo "❌ ERROR ($http_code)"
    fi
done

echo
echo "=== PRIORITY 4: AGENT COORDINATION (Known Issues) ==="
agent_routes=("/agents" "/agents/management" "/agents/coordination" "/agents/performance")

for route in "${agent_routes[@]}"; do
    total=$((total + 1))
    echo -n "Testing $route: "

    response=$(curl -s -w "%{http_code}" "http://localhost:4001$route")
    http_code="${response: -3}"

    if [ "$http_code" = "200" ]; then
        echo "✅ OK"
        working=$((working + 1))
    else
        echo "❌ ERROR ($http_code)"
    fi
done

echo
echo "=== STRATEGIC ANALYSIS SUMMARY ==="
echo "Total Routes Tested: $total"
echo "Working Routes: $working"
echo "Error Routes: $((total - working))"
success_rate=$((working * 100 / total))
echo "Success Rate: $success_rate%"

echo
echo "=== DEMO READINESS ASSESSMENT ==="
if [ $success_rate -ge 90 ]; then
    echo "🎯 MISSION STATUS: DEMO READY (Excellent: $success_rate%)"
    echo "📋 RECOMMENDATION: Proceed with confidence"
elif [ $success_rate -ge 80 ]; then
    echo "✅ MISSION STATUS: DEMO READY (Good: $success_rate%)"
    echo "📋 RECOMMENDATION: Proceed, minor fixes can wait"
elif [ $success_rate -ge 70 ]; then
    echo "⚠️  MISSION STATUS: DEMO RISK (Fair: $success_rate%)"
    echo "📋 RECOMMENDATION: Fix critical issues first"
else
    echo "❌ MISSION STATUS: DEMO NOT READY (Poor: $success_rate%)"
    echo "📋 RECOMMENDATION: Major fixes required"
fi

echo
echo "Completed: $(date)"