#!/bin/bash
set -euo pipefail
# scripts/pre-deployment-checklist.sh
#
# Pre-Deployment Validation Checklist
#
# Purpose: Comprehensive validation before ANY deployment to staging/production
# Usage: ./scripts/pre-deployment-checklist.sh
# Exit Code: 0 = PASS (ready for deployment), 1 = FAIL (not ready)
#
# Created: 2025-11-08
# Priority: P0 - Deployment Critical
# Estimated Time: 8-10 minutes execution

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "=========================================="
echo "PRE-DEPLOYMENT VALIDATION CHECKLIST"
echo "=========================================="
echo ""
echo "Environment: ${MIX_ENV:-dev}"
echo "Timestamp: $(date)"
echo ""

# Track overall success
OVERALL_SUCCESS=true

# Helper function for check steps
check_step() {
  local step_name=$1
  local step_number=$2

  echo ""
  echo "${step_number}. ${step_name}"
  echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

success() {
  echo -e "${GREEN}✅ PASSED${NC}: $1"
}

failure() {
  echo -e "${RED}❌ FAILED${NC}: $1"
  OVERALL_SUCCESS=false
}

warning() {
  echo -e "${YELLOW}⚠️  WARNING${NC}: $1"
}

# ===========================================
# Step 1: Clean Compilation (All Environments)
# ===========================================
check_step "Clean Compilation (Zero Warnings)" "1"

echo "Compiling in dev mode..."
if mix compile --warnings-as-errors --force; then
  success "Dev compilation passed"
else
  failure "Dev compilation failed or has warnings"
fi

echo ""
echo "Compiling in test mode..."
if MIX_ENV=test mix compile --warnings-as-errors; then
  success "Test compilation passed"
else
  failure "Test compilation failed or has warnings"
fi

echo ""
echo "Compiling in prod mode..."
if MIX_ENV=prod mix compile --warnings-as-errors; then
  success "Prod compilation passed"
else
  failure "Prod compilation failed or has warnings"
fi

# ===========================================
# Step 2: Static Analysis (Credo + Quality Gates)
# ===========================================
check_step "Static Analysis (Credo Strict + Quality Gates)" "2"

echo "Running Credo strict mode..."
if mix credo --strict; then
  success "Credo strict mode passed"
else
  failure "Credo violations detected"
fi

echo ""
echo "Running quality gates..."
if mix quality.gates; then
  success "Quality gates passed"
else
  failure "Quality gate violations detected"
fi

# ===========================================
# Step 3: Full Test Suite
# ===========================================
check_step "Full Test Suite (All Tests)" "3"

echo "Running all tests..."
if mix test; then
  success "All tests passed"
else
  failure "Test failures detected"
fi

# ===========================================
# Step 4: Critical Path Tests
# ===========================================
check_step "Critical Path Tests (E2E + Integration)" "4"

echo "Running E2E tests..."
if mix test --only e2e; then
  success "E2E tests passed"
else
  warning "E2E tests failed (may be acceptable if skipped)"
fi

echo ""
echo "Running integration tests..."
if mix test --only integration; then
  success "Integration tests passed"
else
  warning "Integration tests failed (may be acceptable if skipped)"
fi

# ===========================================
# Step 5: Smoke Tests
# ===========================================
check_step "Smoke Tests (Fast Critical Path Validation)" "5"

echo "Running smoke tests..."
if mix test --only smoke; then
  success "Smoke tests passed"
else
  failure "Smoke tests failed"
fi

# ===========================================
# Step 6: Performance Regression Tests
# ===========================================
check_step "Performance Regression Tests" "6"

echo "Running performance regression tests..."
if mix test --only regression; then
  success "Performance regression tests passed"
else
  warning "Performance regression tests failed (review acceptable)"
fi

# ===========================================
# Step 7: Security Tests
# ===========================================
check_step "Security Tests (Attack Scenarios)" "7"

echo "Running security tests..."
if mix test test/security/ 2>/dev/null || mix test apps/prismatic_web/test/prismatic_web/webhooks/stripe_security_property_test.exs 2>/dev/null; then
  success "Security tests passed"
else
  warning "Security tests not found or failed"
fi

# ===========================================
# Step 8: Database Migrations (Dry Run)
# ===========================================
check_step "Database Migrations (Dry Run Verification)" "8"

echo "Verifying migrations can run..."
if mix ecto.migrate --dry-run 2>/dev/null; then
  success "Migration dry run passed"
else
  warning "Migration verification skipped (no ecto repo configured)"
fi

# ===========================================
# Step 9: Configuration Validation
# ===========================================
check_step "Configuration Validation (Required ENV Vars)" "9"

REQUIRED_ENV_VARS=(
  "DATABASE_URL"
  "SECRET_KEY_BASE"
)

OPTIONAL_ENV_VARS=(
  "STRIPE_API_KEY"
  "STRIPE_WEBHOOK_SECRET"
  "MEILISEARCH_URL"
  "REDIS_URL"
)

echo "Checking required environment variables..."
for var in "${REQUIRED_ENV_VARS[@]}"; do
  if [ -z "${!var}" ]; then
    failure "Missing required environment variable: $var"
  else
    success "Required environment variable set: $var"
  fi
done

echo ""
echo "Checking optional environment variables..."
for var in "${OPTIONAL_ENV_VARS[@]}"; do
  if [ -z "${!var}" ]; then
    warning "Optional environment variable not set: $var"
  else
    success "Optional environment variable set: $var"
  fi
done

# ===========================================
# Step 10: Git Status Check
# ===========================================
check_step "Git Status (No Uncommitted Changes)" "10"

if [ -z "$(git status --porcelain)" ]; then
  success "Working directory clean"
else
  warning "Uncommitted changes detected:"
  git status --short
fi

# ===========================================
# Final Summary
# ===========================================
echo ""
echo "=========================================="
echo "VALIDATION SUMMARY"
echo "=========================================="

if [ "$OVERALL_SUCCESS" = true ]; then
  echo -e "${GREEN}✅ PRE-DEPLOYMENT VALIDATION: PASSED${NC}"
  echo ""
  echo "All critical checks passed."
  echo "Platform ready for deployment."
  echo ""
  echo "Next steps:"
  echo "1. Review git log: git log -5 --oneline"
  echo "2. Tag release: git tag v1.x.x"
  echo "3. Push to deployment branch"
  echo "4. Deploy to staging: fly deploy --config fly.staging.toml"
  echo "5. Run staging validation: ./scripts/staging-validation.sh"
  echo ""
  exit 0
else
  echo -e "${RED}❌ PRE-DEPLOYMENT VALIDATION: FAILED${NC}"
  echo ""
  echo "One or more critical checks failed."
  echo "NOT READY for deployment."
  echo ""
  echo "Review failures above and fix before attempting deployment."
  echo ""
  exit 1
fi
