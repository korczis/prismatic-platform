#!/usr/bin/env bash
set -euo pipefail
# UI-Backend Sync Absolute Enforcer v1.0
# ARCHER SUPREME Ultimate Authority
# PURPOSE: Prevent UI-Backend desync that caused the emergency

set -euo pipefail

echo "🔥 [ARCHER SUPREME] UI-Backend Sync Enforcer v1.0 - ABSOLUTE AUTHORITY"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

errors=0

# Function to check if Labs function exists
check_labs_function() {
    local function_name="$1"
    if grep -q "def ${function_name}" "apps/prismatic/lib/prismatic/labs.ex"; then
        return 0
    else
        return 1
    fi
}

# Function to check handle_event pattern
check_handle_event() {
    local event_name="$1"
    local file="$2"
    if grep -q "def handle_event(\"${event_name}\"" "$file"; then
        return 0
    else
        return 1
    fi
}

# Function to check handle_info pattern
check_handle_info() {
    local message_pattern="$1"
    local file="$2"
    if grep -q "def handle_info(${message_pattern}" "$file"; then
        return 0
    else
        return 1
    fi
}

echo "📋 Scanning Labs IndexLive for UI-Backend consistency..."

# Scan Labs IndexLive for phx-submit events and verify backend coverage
labs_live_file="apps/prismatic_web/lib/prismatic_web/live/labs/index_live.ex"

if [[ -f "$labs_live_file" ]]; then
    echo "🔍 Analyzing $labs_live_file for UI events..."

    # Extract all phx-submit events
    phx_submit_events=$(grep -o 'phx-submit="[^"]*"' "$labs_live_file" | sed 's/phx-submit="//;s/"//' | sort -u)

    if [[ -n "$phx_submit_events" ]]; then
        echo "📝 Found phx-submit events:"
        while IFS= read -r event; do
            echo "  - $event"

            # Check if handle_event exists
            if ! check_handle_event "$event" "$labs_live_file"; then
                echo -e "${RED}❌ CRITICAL: Missing handle_event for '$event'${NC}"
                errors=$((errors + 1))
            else
                echo -e "${GREEN}✅ handle_event for '$event' exists${NC}"

                # For Labs events, check if Labs backend function exists
                case "$event" in
                    epistemic_ping)
                        if ! check_labs_function "epistemic_ping"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.epistemic_ping/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    llm_trace)
                        if ! check_labs_function "llm_call_trace"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.llm_call_trace/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    blackboard_peek)
                        if ! check_labs_function "blackboard_peek"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.blackboard_peek/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    entity_signal)
                        if ! check_labs_function "entity_to_signal"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.entity_to_signal/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    tenant_quota)
                        if ! check_labs_function "tenant_quota_check"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.tenant_quota_check/0 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    replay_proof)
                        if ! check_labs_function "replay_proof"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.replay_proof/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    meilisearch_query)
                        if ! check_labs_function "meilisearch_query"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.meilisearch_query/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    system_health_check)
                        if ! check_labs_function "system_health_check"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.system_health_check/0 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                    refresh_audit_trail)
                        if ! check_labs_function "audit_trail_recent"; then
                            echo -e "${RED}❌ CRITICAL: Missing Labs.audit_trail_recent/1 function${NC}"
                            errors=$((errors + 1))
                        fi
                        ;;
                esac
            fi
        done <<< "$phx_submit_events"
    else
        echo "ℹ️  No phx-submit events found"
    fi

    # Extract all send(self(), {...}) calls and verify handle_info exists
    echo -e "\n🔍 Analyzing handle_info message patterns..."

    send_patterns=$(grep -o 'send(self(), {[^}]*}' "$labs_live_file" | sed 's/send(self(), //' | sort -u)

    if [[ -n "$send_patterns" ]]; then
        echo "📝 Found send(self(), ...) patterns:"
        while IFS= read -r pattern; do
            echo "  - $pattern"

            # Check if corresponding handle_info exists
            if ! check_handle_info "$pattern" "$labs_live_file"; then
                echo -e "${RED}❌ CRITICAL: Missing handle_info for $pattern${NC}"
                errors=$((errors + 1))
            else
                echo -e "${GREEN}✅ handle_info for $pattern exists${NC}"
            fi
        done <<< "$send_patterns"
    fi

    # Check atom sends
    atom_sends=$(grep -o 'send(self(), :[a-zA-Z_]*' "$labs_live_file" | sed 's/send(self(), //' | sort -u)

    if [[ -n "$atom_sends" ]]; then
        echo "📝 Found atom send patterns:"
        while IFS= read -r atom_pattern; do
            echo "  - $atom_pattern"

            if ! check_handle_info "$atom_pattern" "$labs_live_file"; then
                echo -e "${RED}❌ CRITICAL: Missing handle_info for $atom_pattern${NC}"
                errors=$((errors + 1))
            else
                echo -e "${GREEN}✅ handle_info for $atom_pattern exists${NC}"
            fi
        done <<< "$atom_sends"
    fi

else
    echo -e "${RED}❌ CRITICAL: $labs_live_file not found${NC}"
    errors=$((errors + 1))
fi

# Final result
echo -e "\n🏁 UI-Backend Sync Analysis Complete"

if [[ $errors -eq 0 ]]; then
    echo -e "${GREEN}✅ ALL CHECKS PASSED - UI and Backend are in perfect sync${NC}"
    echo -e "${BLUE}🛡️  ARCHER SUPREME Enforcement: SYSTEM SECURE${NC}"
    exit 0
else
    echo -e "${RED}❌ CRITICAL VIOLATIONS DETECTED: $errors errors found${NC}"
    echo -e "${RED}🔥 ARCHER SUPREME Enforcement: COMMIT BLOCKED${NC}"
    echo -e "${YELLOW}💡 Fix all UI-Backend sync issues before committing${NC}"
    echo -e "${YELLOW}📚 Remember: Every UI event MUST have corresponding backend function${NC}"
    exit 1
fi