#!/bin/bash
# Monitor DNS Switch Progress
# Tracks DNS propagation and endpoint availability during switch

set -euo pipefail

echo "====================================="
echo "DNS Switch Monitoring"
echo "Started: $(date)"
echo "====================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
TARGET_CNAME="sparkline.fly.dev."
CHECK_INTERVAL=5
DNS_SERVERS=(
    "8.8.8.8"        # Google
    "1.1.1.1"        # Cloudflare
    "208.67.222.222" # OpenDNS
    "9.9.9.9"        # Quad9
)

# Function to check DNS resolution
check_dns() {
    local server=$1
    local result=$(dig @$server +short api.viral.expert CNAME 2>/dev/null | head -1)

    if [[ "$result" == "$TARGET_CNAME" ]]; then
        echo -e "  $server: ${GREEN}✓${NC} Production"
    elif [[ "$result" == "sparkline-staging.fly.dev." ]]; then
        echo -e "  $server: ${YELLOW}⟳${NC} Staging (not propagated)"
    else
        echo -e "  $server: ${RED}✗${NC} Unknown ($result)"
    fi
}

# Function to test endpoint
test_endpoint() {
    local url=$1
    local description=$2

    echo -n "  $description: "
    if curl -s -m 5 "$url" > /dev/null 2>&1; then
        response_time=$(curl -s -o /dev/null -w '%{time_total}' "$url")
        echo -e "${GREEN}✓${NC} (${response_time}s)"
        return 0
    else
        echo -e "${RED}✗${NC}"
        return 1
    fi
}

# Main monitoring loop
iteration=0
all_propagated=false

echo "Target CNAME: $TARGET_CNAME"
echo "Monitoring DNS servers: ${DNS_SERVERS[*]}"
echo "Check interval: ${CHECK_INTERVAL}s"
echo ""
echo "Press Ctrl+C to stop monitoring"
echo "====================================="

while true; do
    iteration=$((iteration + 1))
    echo ""
    echo -e "${BLUE}Check #$iteration - $(date '+%H:%M:%S')${NC}"
    echo "-----------------------------------"

    # DNS propagation check
    echo "DNS Propagation Status:"
    propagated_count=0
    for server in "${DNS_SERVERS[@]}"; do
        result=$(dig @$server +short api.viral.expert CNAME 2>/dev/null | head -1)
        if [[ "$result" == "$TARGET_CNAME" ]]; then
            propagated_count=$((propagated_count + 1))
        fi
        check_dns "$server"
    done

    # Check if fully propagated
    if [[ $propagated_count -eq ${#DNS_SERVERS[@]} ]] && [[ "$all_propagated" == "false" ]]; then
        all_propagated=true
        echo ""
        echo -e "${GREEN}====================================${NC}"
        echo -e "${GREEN}✓ DNS FULLY PROPAGATED!${NC}"
        echo -e "${GREEN}====================================${NC}"
    fi

    # Endpoint health checks
    echo ""
    echo "Endpoint Health:"
    test_endpoint "https://api.viral.expert/webhooks/health" "Health Check"
    test_endpoint "https://api.viral.expert/" "Root Page"

    # Performance metrics
    echo ""
    echo "Performance Metrics:"

    # Average response time
    total_time=0
    successful_requests=0

    for i in {1..5}; do
        response_time=$(curl -s -o /dev/null -w '%{time_total}' "https://api.viral.expert/webhooks/health" 2>/dev/null || echo "0")
        if [[ "$response_time" != "0" ]]; then
            total_time=$(echo "$total_time + $response_time" | bc)
            successful_requests=$((successful_requests + 1))
        fi
    done

    if [[ $successful_requests -gt 0 ]]; then
        avg_time=$(echo "scale=3; $total_time / $successful_requests" | bc)
        echo -e "  Average Response Time: ${GREEN}${avg_time}s${NC} ($successful_requests/5 successful)"
    else
        echo -e "  Average Response Time: ${RED}N/A${NC} (all requests failed)"
    fi

    # Check application status
    echo ""
    echo "Application Status:"
    fly_status=$(fly status --app sparkline 2>/dev/null | grep "1 total" | head -1 || echo "Unknown")
    if [[ "$fly_status" == *"1 passing"* ]]; then
        echo -e "  Production Health: ${GREEN}✓ Healthy${NC}"
    else
        echo -e "  Production Health: ${RED}✗ Issues detected${NC}"
    fi

    # Summary
    echo ""
    if [[ "$all_propagated" == "true" ]]; then
        echo -e "${GREEN}Status: DNS switch complete, monitoring continues...${NC}"
    else
        echo -e "${YELLOW}Status: DNS propagation in progress ($propagated_count/${#DNS_SERVERS[@]} servers updated)${NC}"
    fi

    # Wait before next check
    sleep $CHECK_INTERVAL
done