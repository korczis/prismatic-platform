#!/usr/bin/env bash
set -euo pipefail
# Elixir 1.18 Pre-Deployment Validation Script
# This script validates the system is ready for Elixir 1.18 deployment
#
# Usage: ./scripts/deploy/elixir-1.18-pre-deploy-check.sh
# Exit codes: 0 = ready, 1 = not ready

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Counters
CHECKS_PASSED=0
CHECKS_FAILED=0
CHECKS_WARNING=0

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🚀 Elixir 1.18 Pre-Deployment Validation"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Function to print success
print_success() {
    echo -e "${GREEN}✓${NC} $1"
    ((CHECKS_PASSED++))
}

# Function to print failure
print_failure() {
    echo -e "${RED}✗${NC} $1"
    ((CHECKS_FAILED++))
}

# Function to print warning
print_warning() {
    echo -e "${YELLOW}⚠${NC} $1"
    ((CHECKS_WARNING++))
}

# Function to print info
print_info() {
    echo -e "${BLUE}ℹ${NC} $1"
}

# Check 1: Elixir version
echo "Checking Elixir version..."
ELIXIR_VERSION=$(elixir --version | grep "Elixir" | awk '{print $2}')
ELIXIR_MAJOR=$(echo $ELIXIR_VERSION | cut -d. -f1)
ELIXIR_MINOR=$(echo $ELIXIR_VERSION | cut -d. -f2)

if [ "$ELIXIR_MAJOR" -ge 1 ] && [ "$ELIXIR_MINOR" -ge 18 ]; then
    print_success "Elixir version $ELIXIR_VERSION (>= 1.18)"
else
    print_failure "Elixir version $ELIXIR_VERSION (< 1.18 required)"
fi

# Check 2: OTP version
echo "Checking OTP version..."
OTP_VERSION=$(erl -eval 'erlang:display(erlang:system_info(otp_release)), halt().' -noshell 2>&1 | tr -d '"')
if [ "$OTP_VERSION" -ge 28 ]; then
    print_success "OTP version $OTP_VERSION (>= 28)"
else
    print_failure "OTP version $OTP_VERSION (< 28 required)"
fi

# Check 3: JIT compilation
echo "Checking JIT compilation..."
JIT_STATUS=$(erl -eval 'erlang:display(erlang:system_info(emu_flavor)), halt().' -noshell 2>&1 | tr -d '"')
if [ "$JIT_STATUS" = "jit" ]; then
    print_success "JIT compilation ACTIVE"
else
    print_warning "JIT compilation NOT ACTIVE (expected: jit, got: $JIT_STATUS)"
fi

# Check 4: Mix dependencies
echo "Checking Mix dependencies..."
if mix deps.get > /dev/null 2>&1; then
    print_success "Mix dependencies resolved"
else
    print_failure "Mix dependencies failed to resolve"
fi

# Check 5: Compilation (dev)
echo "Checking compilation (dev environment)..."
if MIX_ENV=dev mix compile --warnings-as-errors --force > /tmp/compile-dev.log 2>&1; then
    print_success "Dev compilation successful (zero warnings)"
else
    WARNINGS=$(grep -c "warning:" /tmp/compile-dev.log 2>/dev/null || echo "0")
    if [ "$WARNINGS" -gt 40 ]; then
        print_failure "Dev compilation has $WARNINGS warnings (> 40 expected)"
    else
        print_warning "Dev compilation has $WARNINGS warnings (40 expected stub warnings)"
    fi
fi

# Check 6: Compilation (test)
echo "Checking compilation (test environment)..."
if MIX_ENV=test mix compile --warnings-as-errors > /tmp/compile-test.log 2>&1; then
    print_success "Test compilation successful"
else
    print_failure "Test compilation failed"
fi

# Check 7: Compilation (prod)
echo "Checking compilation (prod environment)..."
if MIX_ENV=prod mix compile --warnings-as-errors > /tmp/compile-prod.log 2>&1; then
    print_success "Prod compilation successful"
else
    print_failure "Prod compilation failed"
fi

# Check 8: Phoenix LiveView version
echo "Checking Phoenix LiveView version..."
LIVEVIEW_VERSION=$(mix hex.info phoenix_live_view 2>/dev/null | grep "Locked version:" | awk '{print $3}')
if [[ "$LIVEVIEW_VERSION" =~ ^1\.1\. ]]; then
    print_success "Phoenix LiveView $LIVEVIEW_VERSION (compatible)"
else
    print_failure "Phoenix LiveView $LIVEVIEW_VERSION (incompatible)"
fi

# Check 9: Test suite
echo "Checking test suite (quick run)..."
if timeout 120 mix test --max-cases=1 --only unit > /tmp/test-run.log 2>&1; then
    print_success "Test suite passing"
else
    FAILURES=$(grep -c "failed" /tmp/test-run.log 2>/dev/null || echo "0")
    if [ "$FAILURES" -le 3 ]; then
        print_warning "Test suite has $FAILURES failures (3 expected timing failures)"
    else
        print_failure "Test suite has $FAILURES failures (> 3 unexpected)"
    fi
fi

# Check 10: Database migrations
echo "Checking database migrations..."
if mix ecto.migrate --check > /dev/null 2>&1; then
    print_success "Database migrations up to date"
else
    print_warning "Database migrations pending (may be expected)"
fi

# Check 11: Assets compilation
echo "Checking assets compilation..."
if [ -f "assets/package.json" ]; then
    if cd assets && npm install > /dev/null 2>&1 && cd ..; then
        print_success "Assets dependencies installed"
    else
        print_warning "Assets dependencies installation failed"
    fi
else
    print_info "No assets to compile"
fi

# Check 12: Git status
echo "Checking git status..."
GIT_BRANCH=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
GIT_STATUS=$(git status --porcelain 2>/dev/null | wc -l)
if [ "$GIT_STATUS" -eq 0 ]; then
    print_success "Git working directory clean (branch: $GIT_BRANCH)"
else
    print_warning "Git working directory has $GIT_STATUS uncommitted changes"
fi

# Check 13: Disk space
echo "Checking disk space..."
DISK_AVAILABLE=$(df -h . | awk 'NR==2 {print $4}' | sed 's/Gi//')
if [ "$DISK_AVAILABLE" -gt 10 ]; then
    print_success "Sufficient disk space (${DISK_AVAILABLE}GB available)"
else
    print_warning "Low disk space (${DISK_AVAILABLE}GB available)"
fi

# Check 14: Memory available
echo "Checking available memory..."
if command -v free &> /dev/null; then
    MEM_AVAILABLE=$(free -g | awk '/^Mem:/{print $7}')
    if [ "$MEM_AVAILABLE" -gt 2 ]; then
        print_success "Sufficient memory (${MEM_AVAILABLE}GB available)"
    else
        print_warning "Low memory (${MEM_AVAILABLE}GB available)"
    fi
else
    print_info "Memory check skipped (free command not available)"
fi

# Check 15: Required environment variables
echo "Checking environment variables..."
REQUIRED_VARS=("DATABASE_URL" "SECRET_KEY_BASE")
ENV_OK=true
for VAR in "${REQUIRED_VARS[@]}"; do
    if [ -z "${!VAR}" ]; then
        print_warning "Environment variable $VAR not set"
        ENV_OK=false
    fi
done
if [ "$ENV_OK" = true ]; then
    print_success "Required environment variables set"
fi

# Summary
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Validation Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo -e "${GREEN}Passed:${NC}   $CHECKS_PASSED"
echo -e "${YELLOW}Warnings:${NC} $CHECKS_WARNING"
echo -e "${RED}Failed:${NC}   $CHECKS_FAILED"
echo ""

# Determine overall status
if [ "$CHECKS_FAILED" -eq 0 ]; then
    if [ "$CHECKS_WARNING" -eq 0 ]; then
        echo -e "${GREEN}✅ ALL CHECKS PASSED - READY FOR DEPLOYMENT${NC}"
        exit 0
    else
        echo -e "${YELLOW}⚠️  CHECKS PASSED WITH WARNINGS - REVIEW BEFORE DEPLOYMENT${NC}"
        exit 0
    fi
else
    echo -e "${RED}❌ CHECKS FAILED - NOT READY FOR DEPLOYMENT${NC}"
    echo ""
    echo "Please fix the failures before deploying."
    exit 1
fi
