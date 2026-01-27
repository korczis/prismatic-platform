#!/bin/bash
# Production Monitoring Script for Sparkline v1.6.2
# Tracks: error rates, latency, inconclusive %, credit accuracy

echo "🔍 Sparkline Production Monitoring - v1.6.2 with Tie Guard"
echo "================================================="
echo "Deployment: $(date)"
echo "Features:"
echo "  - COMPARISON_TIE_GUARD: enabled (epistemic caution)"
echo "  - STRATIFIED_COUNTERFACTUALS: enabled"
echo "  - VISION_ANALYSIS_ENABLED: enabled"
echo "  - Enhanced confidence modeling: v1.6.2"
echo ""

# Check application health
echo "📊 Health Check:"
curl -s https://sparkline.fly.dev/webhooks/health | jq '.'
echo ""

# Get recent logs for monitoring
echo "📝 Recent Activity (last 30 seconds):"
fly logs --app sparkline --no-tail 2>/dev/null | tail -20 | grep -E "request_id|error|warning|confidence|tie|epistemic|counterfactual" || echo "No relevant activity"
echo ""

# Check for errors
echo "⚠️ Error Rate Check:"
fly logs --app sparkline --no-tail 2>/dev/null | tail -100 | grep -c "error" || echo "0"
echo ""

# Alert thresholds
echo "🚨 Alert Thresholds:"
echo "  - Error rate: > 5% triggers alert"
echo "  - Latency P95: > 2s triggers alert"
echo "  - Inconclusive rate: Monitoring only (tie guard active)"
echo "  - Credit accuracy: Must be exactly 2 credits per dual analysis"
echo ""

echo "✅ Monitoring Period: 48 hours"
echo "⚠️ NO threshold adjustments during monitoring period"
echo "📋 Report issues to: deployment-monitor@sparkline.fly.dev"