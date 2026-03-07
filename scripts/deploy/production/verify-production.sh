#!/bin/bash
set -euo pipefail
set -Eeuo pipefail

# ================================================================
# PRISMATIC PLATFORM - PRODUCTION VERIFICATION
# ================================================================
# Comprehensive health checks and performance validation
# ================================================================

# Parse flags
WATCH_MODE=false
CONTINUOUS=false

for arg in "$@"; do
  case $arg in
    --watch) WATCH_MODE=true ;;
    --continuous) CONTINUOUS=true; WATCH_MODE=true ;;
  esac
done

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

print_header() {
  echo -e "${CYAN}================================================================${NC}"
  echo -e "${CYAN}  $1${NC}"
  echo -e "${CYAN}================================================================${NC}"
}

log_info() {
  echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
  echo -e "${GREEN}[SUCCESS]${NC} ✅ $1"
}

log_warning() {
  echo -e "${YELLOW}[WARNING]${NC} ⚠️  $1"
}

log_error() {
  echo -e "${RED}[ERROR]${NC} ❌ $1"
}

# ================================================================
# VERIFICATION TESTS
# ================================================================

test_health_endpoint() {
  log_info "Testing health endpoint..."

  RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" https://prismatic-prod.fly.dev/health)

  if [ "$RESPONSE" = "200" ]; then
    log_success "Health endpoint OK (HTTP $RESPONSE)"
    return 0
  else
    log_error "Health endpoint failed (HTTP $RESPONSE)"
    return 1
  fi
}

test_database_health() {
  log_info "Testing database health..."

  RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" https://prismatic-prod.fly.dev/api/health/database)

  if [ "$RESPONSE" = "200" ]; then
    log_success "Database health OK (HTTP $RESPONSE)"
    return 0
  else
    log_error "Database health failed (HTTP $RESPONSE)"
    return 1
  fi
}

test_redis_connection() {
  log_info "Testing Redis connection..."

  RESULT=$(fly ssh console -a prismatic-production -C "/app/bin/prismatic rpc 'Redix.command(:redix, [\"PING\"])'" 2>&1 || echo "FAILED")

  if echo "$RESULT" | grep -q "PONG"; then
    log_success "Redis connection OK (PONG received)"
    return 0
  else
    log_warning "Redis connection verification inconclusive"
    return 1
  fi
}

test_llm_cache() {
  log_info "Testing LLM response caching..."

  # First request (cache miss)
  TIME1=$(date +%s%N)
  RESPONSE1=$(curl -s -X POST https://prismatic-prod.fly.dev/api/llm/chat \
    -H "Content-Type: application/json" \
    -d '{"messages":[{"role":"user","content":"test-cache-verification"}],"provider":"openai"}' || echo "FAILED")
  TIME2=$(date +%s%N)
  DURATION1=$(( (TIME2 - TIME1) / 1000000 ))

  sleep 1

  # Second request (cache hit)
  TIME3=$(date +%s%N)
  RESPONSE2=$(curl -s -X POST https://prismatic-prod.fly.dev/api/llm/chat \
    -H "Content-Type: application/json" \
    -d '{"messages":[{"role":"user","content":"test-cache-verification"}],"provider":"openai"}' || echo "FAILED")
  TIME4=$(date +%s%N)
  DURATION2=$(( (TIME4 - TIME3) / 1000000 ))

  if [ $DURATION2 -lt $((DURATION1 / 2)) ]; then
    log_success "LLM caching working (miss: ${DURATION1}ms, hit: ${DURATION2}ms)"
    return 0
  else
    log_warning "LLM caching verification inconclusive"
    return 1
  fi
}

test_stripe_webhook() {
  log_info "Testing Stripe webhook endpoint..."

  RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" -X POST \
    https://prismatic-prod.fly.dev/webhooks/stripe \
    -H "Content-Type: application/json" \
    -d '{"type":"test"}')

  # Expect 400 (bad signature) or 200 (endpoint accessible)
  if [ "$RESPONSE" = "400" ] || [ "$RESPONSE" = "200" ]; then
    log_success "Stripe webhook endpoint accessible (HTTP $RESPONSE)"
    return 0
  else
    log_warning "Stripe webhook endpoint returned HTTP $RESPONSE"
    return 1
  fi
}

check_app_status() {
  log_info "Checking application status..."

  STATUS=$(fly status -a prismatic-production)

  if echo "$STATUS" | grep -q "deployed"; then
    MACHINE_COUNT=$(echo "$STATUS" | grep -c "started" || echo "0")
    log_success "Application deployed ($MACHINE_COUNT machines running)"
    return 0
  else
    log_error "Application not in deployed state"
    return 1
  fi
}

check_error_rate() {
  log_info "Checking error rate..."

  # Get last 100 log lines
  ERRORS=$(fly logs -a prismatic-production --limit 100 | grep -i "error" | wc -l || echo "0")
  TOTAL=100

  ERROR_RATE=$(( (ERRORS * 100) / TOTAL ))

  if [ $ERROR_RATE -lt 5 ]; then
    log_success "Error rate OK ($ERROR_RATE% < 5%)"
    return 0
  else
    log_warning "Error rate elevated ($ERROR_RATE%)"
    return 1
  fi
}

check_response_time() {
  log_info "Checking response time (p95)..."

  TIMES=()
  for i in {1..20}; do
    TIME=$(curl -s -o /dev/null -w "%{time_total}" https://prismatic-prod.fly.dev/health | sed 's/,/./')
    TIMES+=($TIME)
  done

  # Sort and get p95 (19th value of 20)
  P95=$(printf '%s\n' "${TIMES[@]}" | sort -n | tail -n 2 | head -n 1)
  P95_MS=$(echo "$P95 * 1000" | bc)

  if (( $(echo "$P95_MS < 500" | bc -l) )); then
    log_success "Response time OK (p95: ${P95_MS}ms < 500ms)"
    return 0
  else
    log_warning "Response time elevated (p95: ${P95_MS}ms)"
    return 1
  fi
}

check_cache_hit_rate() {
  log_info "Checking cache hit rate..."

  # This would need actual telemetry data - placeholder for now
  log_info "Cache metrics: Check via https://prismatic-prod.fly.dev/admin/metrics"
  return 0
}

# ================================================================
# MAIN VERIFICATION LOOP
# ================================================================

run_verification() {
  print_header "PRODUCTION VERIFICATION - $(date)"

  PASSED=0
  FAILED=0

  # Run all tests
  test_health_endpoint && ((PASSED++)) || ((FAILED++))
  test_database_health && ((PASSED++)) || ((FAILED++))
  test_redis_connection && ((PASSED++)) || ((FAILED++))
  test_llm_cache && ((PASSED++)) || ((FAILED++))
  test_stripe_webhook && ((PASSED++)) || ((FAILED++))
  check_app_status && ((PASSED++)) || ((FAILED++))
  check_error_rate && ((PASSED++)) || ((FAILED++))
  check_response_time && ((PASSED++)) || ((FAILED++))

  echo ""
  echo "═══════════════════════════════════════════════════════════"
  echo "VERIFICATION SUMMARY"
  echo "═══════════════════════════════════════════════════════════"
  echo "  ✅ Passed: $PASSED"
  echo "  ❌ Failed: $FAILED"
  echo "  📊 Total:  $((PASSED + FAILED))"
  echo ""

  if [ $FAILED -eq 0 ]; then
    echo -e "${GREEN}✅ ALL CHECKS PASSED - PRODUCTION HEALTHY${NC}"
    echo ""
    return 0
  elif [ $FAILED -le 2 ]; then
    echo -e "${YELLOW}⚠️  SOME CHECKS FAILED - MONITOR CLOSELY${NC}"
    echo ""
    return 1
  else
    echo -e "${RED}❌ MULTIPLE CHECKS FAILED - INVESTIGATE IMMEDIATELY${NC}"
    echo ""
    return 2
  fi
}

# ================================================================
# EXECUTION
# ================================================================

if [ "$WATCH_MODE" = true ]; then
  log_info "Starting continuous monitoring (Ctrl+C to stop)..."
  echo ""

  while true; do
    run_verification
    if [ "$CONTINUOUS" = false ]; then
      break
    fi
    log_info "Next check in 5 minutes..."
    sleep 300
  done
else
  run_verification
fi
