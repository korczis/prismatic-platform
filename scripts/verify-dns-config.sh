#!/bin/bash
set -euo pipefail
# Regression Test: Verify prismatic-platform.com DNS Configuration
# Created: 2026-02-17
# Purpose: Prevent DNS misconfiguration that causes domain to serve wrong content

set -e

DOMAIN="prismatic-platform.com"
API_DOMAIN="api.prismatic-platform.com"

# Expected GitHub Pages A records
GITHUB_IPS=(
    "185.199.108.153"
    "185.199.109.153"
    "185.199.110.153"
    "185.199.111.153"
)

echo "🔍 DNS Configuration Verification for $DOMAIN"
echo "================================================"

# Check root domain A records
echo "📍 Checking root domain A records..."
CURRENT_IPS=$(dig +short $DOMAIN A | sort)

echo "Current A records:"
echo "$CURRENT_IPS"

echo ""
echo "Expected GitHub Pages IPs:"
printf '%s\n' "${GITHUB_IPS[@]}" | sort

# Verify all GitHub IPs are present
MISSING_IPS=()
for ip in "${GITHUB_IPS[@]}"; do
    if ! echo "$CURRENT_IPS" | grep -q "$ip"; then
        MISSING_IPS+=("$ip")
    fi
done

if [ ${#MISSING_IPS[@]} -gt 0 ]; then
    echo "❌ FAIL: Missing GitHub Pages A records:"
    printf '%s\n' "${MISSING_IPS[@]}"
    echo ""
    echo "ACTION REQUIRED:"
    echo "1. Go to: https://dcc.godaddy.com/manage/prismatic-platform.com/dns"
    echo "2. Add missing A records pointing to GitHub Pages"
    exit 1
fi

# Check for Fly.io IP (should NOT be present for root domain)
FLY_IP="213.188.222.81"
if echo "$CURRENT_IPS" | grep -q "$FLY_IP"; then
    echo "❌ FAIL: Root domain incorrectly pointing to Fly.io ($FLY_IP)"
    echo "This will serve the Phoenix app instead of GitHub Pages promo site"
    exit 1
fi

echo "✅ PASS: Root domain A records are correctly configured for GitHub Pages"

# Check API subdomain CNAME
echo ""
echo "📍 Checking API subdomain CNAME..."
API_CNAME=$(dig +short $API_DOMAIN CNAME)
EXPECTED_API_CNAME="prismatic-api.fly.dev."

if [ "$API_CNAME" != "$EXPECTED_API_CNAME" ]; then
    echo "❌ FAIL: API CNAME incorrect"
    echo "Current: $API_CNAME"
    echo "Expected: $EXPECTED_API_CNAME"
    exit 1
fi

echo "✅ PASS: API subdomain CNAME is correctly configured"

# Test actual HTTP responses
echo ""
echo "📍 Testing HTTP responses..."

# Check if root domain serves GitHub Pages (should contain promo site content)
ROOT_RESPONSE=$(curl -s -L "https://$DOMAIN" | head -100)
if echo "$ROOT_RESPONSE" | grep -q "Prismatic Platform.*Next-Generation Intelligence"; then
    echo "✅ PASS: Root domain serves proper promo site content"
else
    echo "⚠️  WARNING: Root domain may not be serving expected promo content"
    echo "This could indicate DNS propagation delay or deployment issues"
fi

# Check API subdomain
API_HEALTH=$(curl -s -o /dev/null -w "%{http_code}" "https://$API_DOMAIN/api/v1/health" || echo "000")
if [ "$API_HEALTH" = "200" ]; then
    echo "✅ PASS: API subdomain is responding correctly"
else
    echo "⚠️  WARNING: API subdomain returned HTTP $API_HEALTH"
fi

echo ""
echo "🎉 DNS Configuration Verification Complete!"
echo ""
echo "Summary:"
echo "- Root domain ($DOMAIN) → GitHub Pages ✅"
echo "- API subdomain ($API_DOMAIN) → Fly.io ✅"
echo ""
echo "If you see warnings above, DNS changes may still be propagating."
echo "Wait 5-10 minutes and run this script again."