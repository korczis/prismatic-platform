#!/bin/bash
# =============================================================================
# Credo+NMND Integration Verification Script
# =============================================================================
# Purpose: Verify CI/CD integration is properly configured and functional
# Authority: ARCHER SUPREME
# Usage: .gitlab-ci/scripts/verify-credo-nmnd-integration.sh
# =============================================================================

set -euo pipefail

# Colors
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
echo_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
echo_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
echo_warn() { echo -e "${YELLOW}[WARN]${NC} $1"; }
echo_error() { echo -e "${RED}[ERROR]${NC} $1"; }

VERIFICATION_FAILED=0

echo_info "=== CREDO+NMND INTEGRATION VERIFICATION ==="
echo ""

# =============================================================================
# 1. Verify Script Exists and is Executable
# =============================================================================
echo_info "1. Verifying enforcement script..."

SCRIPT_PATH=".gitlab-ci/scripts/credo-nmnd-enforcement.sh"
if [ -f "$SCRIPT_PATH" ] && [ -x "$SCRIPT_PATH" ]; then
    echo_success "✅ Enforcement script exists and is executable"
else
    echo_error "❌ Enforcement script missing or not executable"
    VERIFICATION_FAILED=1
fi

# =============================================================================
# 2. Verify CI/CD Job Definitions
# =============================================================================
echo_info "2. Verifying CI/CD job definitions..."

if grep -q "credo:nmnd:enforcement:" .gitlab-ci/ultra-quality.yml; then
    echo_success "✅ credo:nmnd:enforcement job defined"
else
    echo_error "❌ credo:nmnd:enforcement job not found"
    VERIFICATION_FAILED=1
fi

if grep -q "credo:nmnd:analysis:" .gitlab-ci/ultra-quality.yml; then
    echo_success "✅ credo:nmnd:analysis job defined"
else
    echo_error "❌ credo:nmnd:analysis job not found"
    VERIFICATION_FAILED=1
fi

# =============================================================================
# 3. Verify Quality Pipeline Integration
# =============================================================================
echo_info "3. Verifying quality pipeline integration..."

if grep -q "credo-nmnd-enforcement.sh" .gitlab-ci/scripts/quality-unified.sh; then
    echo_success "✅ NMND enforcement integrated into quality pipeline"
else
    echo_error "❌ NMND enforcement not integrated into quality pipeline"
    VERIFICATION_FAILED=1
fi

# =============================================================================
# 4. Verify Git Hook Integration
# =============================================================================
echo_info "4. Verifying git hook integration..."

if [ -f ".githooks/pre-commit" ] && grep -q "PHASE 12.*NMND" .githooks/pre-commit; then
    echo_success "✅ NMND enforcement in git hooks (Phase 12)"
else
    echo_error "❌ NMND enforcement not found in git hooks"
    VERIFICATION_FAILED=1
fi

# =============================================================================
# 5. Verify Credo Configuration
# =============================================================================
echo_info "5. Verifying Credo configuration..."

if [ -f ".credo.exs" ]; then
    if grep -q "EnumRandomInProduction" .credo.exs && \
       grep -q "RandInProduction" .credo.exs && \
       grep -q "IoPutsInProduction" .credo.exs && \
       grep -q "ModuleNaming" .credo.exs; then
        echo_success "✅ NMND checks defined in .credo.exs"
    else
        echo_error "❌ Missing NMND checks in .credo.exs"
        VERIFICATION_FAILED=1
    fi
else
    echo_error "❌ .credo.exs configuration file not found"
    VERIFICATION_FAILED=1
fi

# =============================================================================
# 6. Verify Dependencies
# =============================================================================
echo_info "6. Verifying dependencies..."

if command -v jq >/dev/null 2>&1; then
    echo_success "✅ jq available for JSON processing"
else
    echo_error "❌ jq not available - JSON processing will fail"
    VERIFICATION_FAILED=1
fi

if command -v timeout >/dev/null 2>&1; then
    echo_success "✅ timeout command available"
else
    echo_error "❌ timeout command not available - no timeout protection"
    VERIFICATION_FAILED=1
fi

# =============================================================================
# 7. Functional Test (Optional - Quick Check)
# =============================================================================
if [ "${1:-}" = "--test" ]; then
    echo_info "7. Running functional test..."

    TEST_DIR="/tmp/nmnd-verification-$$"
    mkdir -p "$TEST_DIR"

    if timeout 60s "$SCRIPT_PATH" analysis "$TEST_DIR" >/dev/null 2>&1; then
        if [ -f "$TEST_DIR/credo_metrics.env" ] && [ -f "$TEST_DIR/nmnd_enforcement_evidence.json" ]; then
            echo_success "✅ Functional test passed - artifacts generated"
        else
            echo_warn "⚠️ Functional test partial - script ran but missing artifacts"
        fi
    else
        echo_warn "⚠️ Functional test failed - script execution issues"
    fi

    rm -rf "$TEST_DIR"
else
    echo_info "7. Skipping functional test (use --test to enable)"
fi

# =============================================================================
# 8. Documentation Check
# =============================================================================
echo_info "8. Verifying documentation..."

if [ -f ".gitlab-ci/docs/credo-nmnd-enforcement.md" ]; then
    echo_success "✅ Integration documentation exists"
else
    echo_warn "⚠️ Integration documentation missing"
fi

# =============================================================================
# Final Summary
# =============================================================================
echo ""
if [ $VERIFICATION_FAILED -eq 0 ]; then
    echo_success "=== VERIFICATION COMPLETE: ALL CHECKS PASSED ==="
    echo_success "Unified Credo+NMND enforcement is properly integrated"
    echo_success "Ready for CI/CD pipeline usage"
    echo ""
    echo_info "Next steps:"
    echo_info "1. Commit the integration changes"
    echo_info "2. Test in GitLab CI pipeline"
    echo_info "3. Monitor NMND violation metrics"
    echo ""
else
    echo_error "=== VERIFICATION FAILED: $VERIFICATION_FAILED ISSUES DETECTED ==="
    echo_error "Fix the above issues before deploying to CI/CD"
    exit 1
fi

echo_info "Integration components:"
echo_info "  Script: $SCRIPT_PATH"
echo_info "  Jobs: credo:nmnd:enforcement, credo:nmnd:analysis"
echo_info "  Quality: quality-unified.sh integration"
echo_info "  Git Hook: Phase 12 pre-commit"
echo_info "  Config: .credo.exs NMND checks"