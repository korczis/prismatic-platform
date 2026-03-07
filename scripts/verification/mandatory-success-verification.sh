#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

echo "🚨 MANDATORY SUCCESS VERIFICATION PROTOCOL"
echo "=========================================="
echo "This script MUST pass before claiming any mission success."
echo "Prevents false success reporting that led to emergency situation."
echo ""

VERIFICATION_FAILED=0

# Function to log failures
log_failure() {
    echo "❌ FAILURE: $1"
    VERIFICATION_FAILED=1
}

# Function to log success
log_success() {
    echo "✅ SUCCESS: $1"
}

echo "Phase 1: Database Migration Verification"
echo "----------------------------------------"
if mix ecto.migrate 2>&1 | grep -i "error:"; then
    log_failure "Database migration failed"
else
    log_success "Database migration completed without errors"
fi

echo ""
echo "Phase 2: Compilation Warning Count"
echo "----------------------------------"
WARNING_COUNT=$(mix compile --warnings-as-errors --force 2>&1 | grep "warning:" | wc -l || echo "0")
echo "Current warning count: $WARNING_COUNT"
if [ "$WARNING_COUNT" -gt 5 ]; then
    log_failure "Too many warnings ($WARNING_COUNT > 5) - not suitable for success claim"
else
    log_success "Warning count acceptable ($WARNING_COUNT ≤ 5)"
fi

echo ""
echo "Phase 3: Critical Error Pattern Detection"
echo "-----------------------------------------"
CRITICAL_ERRORS=$(mix compile --warnings-as-errors --force 2>&1 | grep -E "(ERROR|undefined_column|compilation error|function.*undefined)" | wc -l || echo "0")
if [ "$CRITICAL_ERRORS" -gt 0 ]; then
    log_failure "Critical errors detected ($CRITICAL_ERRORS)"
else
    log_success "No critical errors detected"
fi

echo ""
echo "Phase 4: Server Startup Verification"
echo "------------------------------------"
timeout 20 mix phx.server 2>&1 | grep -i "Access.*http://localhost:4000" > /dev/null
if [ $? -eq 0 ]; then
    log_success "Server starts successfully"
else
    log_failure "Server failed to start properly"
fi

echo ""
echo "Phase 5: Component Attribute Verification"
echo "-----------------------------------------"
ATTR_ERRORS=$(mix compile --warnings-as-errors --force 2>&1 | grep "undefined attribute" | wc -l || echo "0")
if [ "$ATTR_ERRORS" -gt 0 ]; then
    log_failure "Component attribute errors detected ($ATTR_ERRORS)"
else
    log_success "No component attribute errors"
fi

echo ""
echo "VERIFICATION RESULT"
echo "=================="
if [ "$VERIFICATION_FAILED" -eq 1 ]; then
    echo "🚨 VERIFICATION FAILED - DO NOT CLAIM SUCCESS"
    echo "This would be a FALSE SUCCESS REPORT similar to the emergency situation."
    echo "Fix all failures before claiming mission completion."
    exit 1
else
    echo "✅ VERIFICATION PASSED - Success claim authorized"
    echo "All critical systems verified functional."
    exit 0
fi