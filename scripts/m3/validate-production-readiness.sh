#!/usr/bin/env bash
set -euo pipefail
# ================================================================
# M3 OSINT CONNECTORS II - PRODUCTION READINESS VALIDATION
# ================================================================
# Validates that all M3 infrastructure is ready for production deployment
#
# USAGE: ./scripts/m3/validate-production-readiness.sh
# EXIT CODES:
#   0 - All checks passed, ready for deployment
#   1 - One or more checks failed, NOT ready for deployment
# ================================================================

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Counters
CHECKS_PASSED=0
CHECKS_FAILED=0
WARNINGS=0

# Helper functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
    ((CHECKS_FAILED++))
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
    ((WARNINGS++))
}

log_success() {
    echo -e "${GREEN}[PASS]${NC} $1"
    ((CHECKS_PASSED++))
}

log_section() {
    echo ""
    echo "================================================================"
    echo "$1"
    echo "================================================================"
}

# ================================================================
# CHECK 1: COMPILATION
# ================================================================
log_section "CHECK 1: COMPILATION"

log_info "Compiling in production mode..."
if MIX_ENV=prod mix compile --warnings-as-errors 2>&1 | tee /tmp/m3_compile.log | grep -q "Compiled"; then
    if grep -q "warning" /tmp/m3_compile.log; then
        log_error "Compilation succeeded but has warnings"
        cat /tmp/m3_compile.log | grep "warning"
    else
        log_success "Production compilation: PASSED (0 warnings)"
    fi
else
    log_error "Production compilation: FAILED"
    cat /tmp/m3_compile.log | tail -20
fi

# ================================================================
# CHECK 2: M3 MODULE EXISTENCE
# ================================================================
log_section "CHECK 2: M3 MODULE EXISTENCE"

M3_MODULES=(
    "apps/prismatic/lib/prismatic/web_fetch/fetcher.ex"
    "apps/prismatic/lib/prismatic/web_fetch/http_client.ex"
    "apps/prismatic/lib/prismatic/web_fetch/rate_limiter.ex"
    "apps/prismatic/lib/prismatic/web_fetch/request_cache.ex"
    "apps/prismatic/lib/prismatic/web_crawl/micro_crawler.ex"
    "apps/prismatic/lib/prismatic/web_crawl/web_document.ex"
    "apps/prismatic/lib/prismatic/web_crawl/meilisearch_indexer.ex"
    "apps/prismatic/lib/prismatic/web_crawl/search_query.ex"
    "apps/prismatic/lib/prismatic/web_crawl/url_canonicalizer.ex"
    "apps/prismatic/lib/prismatic/html_extract/extractor.ex"
    "apps/prismatic/lib/prismatic/telemetry/m3.ex"
)

for module in "${M3_MODULES[@]}"; do
    if [ -f "$module" ]; then
        log_success "Module exists: $module"
    else
        log_error "Module missing: $module"
    fi
done

# ================================================================
# CHECK 3: CONFIGURATION FILES
# ================================================================
log_section "CHECK 3: CONFIGURATION FILES"

CONFIG_FILES=(
    "config/m3_production.exs"
    ".env.m3.production"
)

for config in "${CONFIG_FILES[@]}"; do
    if [ -f "$config" ]; then
        log_success "Configuration exists: $config"
    else
        log_error "Configuration missing: $config"
    fi
done

# ================================================================
# CHECK 4: ENVIRONMENT VARIABLES (PRODUCTION)
# ================================================================
log_section "CHECK 4: ENVIRONMENT VARIABLES"

if [ -f ".env.m3.production" ]; then
    log_info "Checking required environment variables..."

    REQUIRED_VARS=(
        "MEILISEARCH_URL"
        "MEILISEARCH_API_KEY"
        "WEB_FETCH_REQUESTS_PER_SECOND"
        "MICRO_CRAWLER_MAX_CONCURRENT"
    )

    for var in "${REQUIRED_VARS[@]}"; do
        if grep -q "^${var}=" .env.m3.production && ! grep -q "^${var}=$" .env.m3.production; then
            log_success "Environment variable configured: $var"
        else
            log_warning "Environment variable not set: $var (will use default)"
        fi
    done
else
    log_warning ".env.m3.production not found - using defaults"
fi

# ================================================================
# CHECK 5: DEPENDENCIES
# ================================================================
log_section "CHECK 5: DEPENDENCIES"

log_info "Checking Elixir dependencies..."
if mix deps.get 2>&1 | grep -q "All dependencies are up to date"; then
    log_success "Dependencies: UP TO DATE"
else
    log_info "Updating dependencies..."
    mix deps.get
    log_success "Dependencies: UPDATED"
fi

# ================================================================
# CHECK 6: TEST COVERAGE (M3 MODULES)
# ================================================================
log_section "CHECK 6: TEST COVERAGE"

M3_TEST_FILES=(
    "apps/prismatic/test/prismatic/web_fetch/fetcher_test.exs"
    "apps/prismatic/test/prismatic/web_crawl/micro_crawler_test.exs"
    "apps/prismatic/test/prismatic/web_crawl/web_document_test.exs"
    "apps/prismatic/test/prismatic/web_crawl/meilisearch_indexer_test.exs"
    "apps/prismatic/test/prismatic/web_crawl/search_query_test.exs"
    "apps/prismatic/test/prismatic/html_extract/extractor_test.exs"
)

for test_file in "${M3_TEST_FILES[@]}"; do
    if [ -f "$test_file" ]; then
        log_success "Test exists: $test_file"
    else
        log_warning "Test missing: $test_file"
    fi
done

# ================================================================
# CHECK 7: STATIC ANALYSIS
# ================================================================
log_section "CHECK 7: STATIC ANALYSIS"

log_info "Running Credo static analysis..."
if mix credo --strict 2>&1 | grep -q "0 issues"; then
    log_success "Credo: PASSED (0 issues)"
else
    log_warning "Credo found issues (check with: mix credo --strict)"
fi

# ================================================================
# CHECK 8: DOCUMENTATION
# ================================================================
log_section "CHECK 8: DOCUMENTATION"

REQUIRED_DOCS=(
    "config/m3_production.exs"
    "apps/prismatic/lib/prismatic/telemetry/m3.ex"
)

for doc_file in "${REQUIRED_DOCS[@]}"; do
    if [ -f "$doc_file" ]; then
        if grep -q "@moduledoc" "$doc_file" 2>/dev/null; then
            log_success "Documentation exists: $doc_file"
        else
            log_warning "Missing @moduledoc: $doc_file"
        fi
    fi
done

# ================================================================
# CHECK 9: TELEMETRY INTEGRATION
# ================================================================
log_section "CHECK 9: TELEMETRY INTEGRATION"

if grep -q "Prismatic.Telemetry.M3" apps/prismatic/lib/prismatic/telemetry/m3.ex; then
    log_success "M3 telemetry module: EXISTS"
else
    log_error "M3 telemetry module: MISSING"
fi

# ================================================================
# CHECK 10: PRODUCTION CONFIGURATION VALIDITY
# ================================================================
log_section "CHECK 10: PRODUCTION CONFIGURATION"

log_info "Validating M3 production configuration..."
if mix run -e "Application.ensure_all_started(:prismatic)" --no-start 2>&1 | grep -q "error"; then
    log_error "Configuration validation: FAILED"
else
    log_success "Configuration validation: PASSED"
fi

# ================================================================
# FINAL SUMMARY
# ================================================================
log_section "VALIDATION SUMMARY"

echo ""
echo "Checks Passed:  ${GREEN}${CHECKS_PASSED}${NC}"
echo "Checks Failed:  ${RED}${CHECKS_FAILED}${NC}"
echo "Warnings:       ${YELLOW}${WARNINGS}${NC}"
echo ""

if [ $CHECKS_FAILED -eq 0 ]; then
    echo -e "${GREEN}════════════════════════════════════════════════════════${NC}"
    echo -e "${GREEN}✓ M3 OSINT INFRASTRUCTURE: PRODUCTION READY${NC}"
    echo -e "${GREEN}════════════════════════════════════════════════════════${NC}"
    echo ""
    echo "Next steps:"
    echo "1. Review .env.m3.production and set API keys"
    echo "2. Deploy to production: fly deploy"
    echo "3. Set production secrets: fly secrets set -a prismatic-production"
    echo "4. Monitor deployment: fly logs -a prismatic-production"
    echo ""
    exit 0
else
    echo -e "${RED}════════════════════════════════════════════════════════${NC}"
    echo -e "${RED}✗ M3 OSINT INFRASTRUCTURE: NOT READY FOR PRODUCTION${NC}"
    echo -e "${RED}════════════════════════════════════════════════════════${NC}"
    echo ""
    echo "Please fix the errors above before deploying to production."
    echo ""
    exit 1
fi
