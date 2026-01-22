#!/bin/bash
# Verify DNS Readiness for api.viral.expert switch
# This script checks that production is ready to receive api.viral.expert traffic

set -euo pipefail

echo "====================================="
echo "DNS Readiness Verification"
echo "Date: $(date)"
echo "====================================="
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to check status
check() {
    local description=$1
    local command=$2

    echo -n "Checking $description... "
    if eval "$command" > /dev/null 2>&1; then
        echo -e "${GREEN}✓${NC}"
        return 0
    else
        echo -e "${RED}✗${NC}"
        return 1
    fi
}

# Function for detailed check
detailed_check() {
    local description=$1
    local command=$2
    local expected=$3

    echo -n "Checking $description... "
    result=$(eval "$command" 2>/dev/null || echo "ERROR")

    if [[ "$result" == *"$expected"* ]]; then
        echo -e "${GREEN}✓${NC} ($result)"
        return 0
    else
        echo -e "${RED}✗${NC} (got: $result, expected: *$expected*)"
        return 1
    fi
}

echo "1. PRODUCTION CONFIGURATION CHECKS"
echo "-----------------------------------"

# Check if PHX_HOST is set correctly
echo -n "Checking PHX_HOST secret... "
if fly secrets list --app sparkline 2>/dev/null | grep -q "PHX_HOST"; then
    echo -e "${GREEN}✓${NC} (secret exists)"
else
    echo -e "${RED}✗${NC} (PHX_HOST not found in secrets)"
fi

# Check other critical secrets
check "FRONTEND_URL secret" "fly secrets list --app sparkline | grep -E '^FRONTEND_URL'"
check "ENVIRONMENT secret" "fly secrets list --app sparkline | grep -E '^ENVIRONMENT'"
check "VISION_ANALYSIS_ENABLED" "fly secrets list --app sparkline | grep -E '^VISION_ANALYSIS_ENABLED'"

echo ""
echo "2. CERTIFICATE STATUS"
echo "----------------------"

# Check certificate status
echo "Certificate status for api.viral.expert:"
fly certs show api.viral.expert --app sparkline 2>/dev/null | grep -E "Status|Hostname|Issued" || echo -e "${YELLOW}No certificate found${NC}"

echo ""
echo "3. ENDPOINT VERIFICATION"
echo "------------------------"

# Test with Host header
check "Health endpoint with Host header" \
      "curl -s -H 'Host: api.viral.expert' https://sparkline.fly.dev/webhooks/health | grep -q healthy"

# Compare staging and production responses
echo -n "Comparing staging vs production health responses... "
staging_response=$(curl -s https://api.viral.expert/webhooks/health | jq -r .status 2>/dev/null || echo "ERROR")
production_response=$(curl -s -H "Host: api.viral.expert" https://sparkline.fly.dev/webhooks/health | jq -r .status 2>/dev/null || echo "ERROR")

if [[ "$staging_response" == "$production_response" ]] && [[ "$staging_response" == "healthy" ]]; then
    echo -e "${GREEN}✓${NC} (both report: $staging_response)"
else
    echo -e "${RED}✗${NC} (staging: $staging_response, production: $production_response)"
fi

echo ""
echo "4. DEPLOYMENT STATUS"
echo "--------------------"

# Check deployment versions
echo -n "Checking Docker image parity... "
staging_digest=$(fly image show --app sparkline-staging 2>/dev/null | grep sha256 | awk '{print $6}' | head -1)
production_digest=$(fly image show --app sparkline 2>/dev/null | grep sha256 | awk '{print $6}' | head -1)

if [[ "$staging_digest" == "$production_digest" ]] && [[ -n "$staging_digest" ]]; then
    echo -e "${GREEN}✓${NC}"
    echo "  Both running: ${staging_digest:0:20}..."
else
    echo -e "${RED}✗${NC}"
    echo "  Staging:    $staging_digest"
    echo "  Production: $production_digest"
fi

echo ""
echo "5. DNS CONFIGURATION"
echo "--------------------"

# Current DNS status
echo "Current DNS for api.viral.expert:"
current_cname=$(dig +short api.viral.expert CNAME | head -1)
if [[ -n "$current_cname" ]]; then
    echo "  CNAME → $current_cname"
    if [[ "$current_cname" == "sparkline-staging.fly.dev." ]]; then
        echo -e "  Status: ${YELLOW}Currently pointing to STAGING${NC}"
    elif [[ "$current_cname" == "sparkline.fly.dev." ]]; then
        echo -e "  Status: ${GREEN}Already pointing to PRODUCTION${NC}"
    else
        echo -e "  Status: ${RED}Unknown target${NC}"
    fi
else
    resolved_ip=$(dig +short api.viral.expert A | head -1)
    echo "  A record → $resolved_ip"
fi

echo ""
echo "6. READINESS SUMMARY"
echo "--------------------"

ready=true

# Critical checks
if ! fly secrets list --app sparkline 2>/dev/null | grep -E "^PHX_HOST" > /dev/null; then
    echo -e "${RED}✗ PHX_HOST not configured${NC}"
    ready=false
else
    echo -e "${GREEN}✓ PHX_HOST configured${NC}"
fi

if [[ "$staging_digest" != "$production_digest" ]]; then
    echo -e "${RED}✗ Different Docker images deployed${NC}"
    ready=false
else
    echo -e "${GREEN}✓ Same Docker image on both environments${NC}"
fi

if ! curl -s -H "Host: api.viral.expert" https://sparkline.fly.dev/webhooks/health | grep -q healthy > /dev/null 2>&1; then
    echo -e "${RED}✗ Production not responding to Host header${NC}"
    ready=false
else
    echo -e "${GREEN}✓ Production responds correctly to Host header${NC}"
fi

echo ""
if $ready; then
    echo -e "${GREEN}===================================${NC}"
    echo -e "${GREEN}✓ READY FOR DNS SWITCH${NC}"
    echo -e "${GREEN}===================================${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Review the DNS switch runbook"
    echo "2. Execute: ./scripts/execute-dns-switch.sh"
    echo "3. Monitor with: ./scripts/monitor-dns-switch.sh"
    exit 0
else
    echo -e "${RED}===================================${NC}"
    echo -e "${RED}✗ NOT READY FOR DNS SWITCH${NC}"
    echo -e "${RED}===================================${NC}"
    echo ""
    echo "Please fix the issues above before proceeding."
    exit 1
fi