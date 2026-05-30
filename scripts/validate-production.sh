#!/bin/bash
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# PRISMATIC PLATFORM - PRODUCTION VALIDATION SCRIPT
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
#
# Three-phase production validation: Pre-Deploy, Post-Deploy, Smoke Test
# Authority: ABSOLUTE SUPREME (Production Validation Doctrine)
#
# Usage:
#   ./scripts/validate-production.sh <phase> [options]
#
# Phases:
#   pre       Pre-deployment validation (quality gates + doctrine)
#   post      Post-deployment validation (health + functional + performance)
#   smoke     Quick smoke test (health endpoints only)
#   full      Complete pipeline (pre + post)
#
# Options:
#   --target=staging|production   Target environment (default: staging)
#   --dry-run                     Show what would be checked
#   --verbose                     Detailed output
#   --strict                      Zero-tolerance mode
#   --url=URL                     Custom base URL (overrides target)
#
# Exit Codes:
#   0 - All validations passed
#   1 - Validation failures
#   2 - Configuration error
#   3 - System/network error
#
# Version: 1.0.0 (PRODUCTION VALIDATION DOCTRINE)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
TIMESTAMP=$(date '+%Y-%m-%d %H:%M:%S')

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m'

# Configuration
PHASE="${1:-smoke}"
TARGET="staging"
BASE_URL=""
DRY_RUN=false
VERBOSE=false
STRICT=false

# Counters
CHECKS_PASSED=0
CHECKS_FAILED=0
CHECKS_WARNED=0
CHECKS_TOTAL=0

# Logging
log() { echo -e "[$(date '+%H:%M:%S')] $1"; }
error() { echo -e "${RED}  FAIL${NC} $1"; CHECKS_FAILED=$((CHECKS_FAILED + 1)); CHECKS_TOTAL=$((CHECKS_TOTAL + 1)); }
success() { echo -e "${GREEN}  PASS${NC} $1"; CHECKS_PASSED=$((CHECKS_PASSED + 1)); CHECKS_TOTAL=$((CHECKS_TOTAL + 1)); }
warning() { echo -e "${YELLOW}  WARN${NC} $1"; CHECKS_WARNED=$((CHECKS_WARNED + 1)); CHECKS_TOTAL=$((CHECKS_TOTAL + 1)); }
info() { echo -e "${BLUE}  INFO${NC} $1"; }
header() { echo -e "\n${PURPLE}━━━ $1 ━━━${NC}"; }

# Parse arguments
shift 1 2>/dev/null || true
for arg in "$@"; do
    case "$arg" in
        --target=*) TARGET="${arg#*=}" ;;
        --url=*) BASE_URL="${arg#*=}" ;;
        --dry-run) DRY_RUN=true ;;
        --verbose) VERBOSE=true ;;
        --strict) STRICT=true ;;
    esac
done

# Resolve target URL
resolve_url() {
    if [[ -n "$BASE_URL" ]]; then
        return
    fi
    case "$TARGET" in
        production) BASE_URL="https://prismatic-prod.fly.dev" ;;
        staging)    BASE_URL="https://prismatic-staging.fly.dev" ;;
        local)      BASE_URL="http://localhost:4000" ;;
        *)          echo "Unknown target: $TARGET"; exit 2 ;;
    esac
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# PHASE 1: PRE-DEPLOY VALIDATION
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

validate_pre_deploy() {
    header "PHASE 1: PRE-DEPLOY VALIDATION"

    # 1.1 Compilation check
    info "Checking compilation..."
    if [[ "$DRY_RUN" == true ]]; then
        info "DRY RUN: Would run mix compile --warnings-as-errors"
    else
        if (cd "$PROJECT_ROOT" && mix compile --warnings-as-errors 2>&1 | tail -1 | grep -q "warning"); then
            error "Compilation has warnings (NMND: zero warnings required)"
        else
            success "Zero compilation warnings"
        fi
    fi

    # 1.2 Formatting check
    info "Checking code formatting..."
    if [[ "$DRY_RUN" == true ]]; then
        info "DRY RUN: Would run mix format --check-formatted"
    else
        if (cd "$PROJECT_ROOT" && mix format --check-formatted 2>/dev/null); then
            success "Code formatting verified"
        else
            if [[ "$STRICT" == true ]]; then
                error "Code formatting violations found"
            else
                warning "Code formatting violations found (run mix format)"
            fi
        fi
    fi

    # 1.3 Test suite
    info "Checking test suite..."
    if [[ "$DRY_RUN" == true ]]; then
        info "DRY RUN: Would run mix test"
    else
        if (cd "$PROJECT_ROOT" && mix test 2>&1 | tail -3 | grep -q "0 failures"); then
            success "All tests passing"
        else
            error "Test failures detected (NMND: all tests must pass)"
        fi
    fi

    # 1.4 Ultimate Best Practices validation
    info "Checking best practices compliance..."
    if [[ "$DRY_RUN" == true ]]; then
        info "DRY RUN: Would run validate-ultimate-best-practices.sh"
    else
        if bash "$SCRIPT_DIR/validate-ultimate-best-practices.sh" 2>/dev/null | tail -1 | grep -iq "passed"; then
            success "Ultimate Best Practices validation passed"
        else
            if [[ "$STRICT" == true ]]; then
                error "Best practices validation failed"
            else
                warning "Best practices validation has issues"
            fi
        fi
    fi

    # 1.5 Security check - no hardcoded secrets
    info "Checking for hardcoded secrets..."
    # Redesigned heuristic (2026-05-27, M5M-004 follow-up). The previous pattern
    # "api_key.*=.*['\"]" matched 98 false positives (api_key == "" comparisons,
    # HTML type="password", function params, {:system,...} env refs) and ZERO real
    # secrets. A real hardcoded secret is an ASSIGNMENT of a quoted LITERAL value of
    # meaningful length — not a comparison, env reference, or interpolation.
    #
    # Pattern: <secret-keyword> = "<>=12 literal chars>"
    #   - single '=' (assignment), not '==' / '!=' (comparison) nor ':' (keyword/map)
    #   - quoted literal of >=12 chars → excludes `== ""`, type="password" (8 chars), etc.
    local secret_patterns='(password|passwd|secret|secret_key|api_key|aws_secret|stripe_secret)[[:space:]]*=[[:space:]]*["'"'"'][A-Za-z0-9/+_.-]{12,}["'"'"']'
    local secret_matches
    # Remaining filters strip the rare literal-but-safe shapes:
    #   - interpolation (#{...}), env tuples ({:system / get_env / getenv)
    #   - placeholders (xxx / your_ / <...> / example / changeme / dummy / sample)
    #   - regex sigils (~r/) and *_pattern detection-rule definitions
    secret_matches=$(grep -rnE "$secret_patterns" \
        --include="*.ex" --include="*.exs" \
        "$PROJECT_ROOT/apps" "$PROJECT_ROOT/config" "$PROJECT_ROOT/lib" 2>/dev/null | \
        grep -v "test" | grep -v "config :" | grep -v "# " | grep -v "@doc" | grep -v "iex>" | \
        grep -v '#{' | \
        grep -vE '\{:system|get_env|getenv' | \
        grep -v '~r/' | grep -vE '_pattern' | \
        grep -viE 'xxx+|your[_-]|<[a-z0-9_]+>|example|changeme|placeholder|dummy|sample' | \
        head -5 || true)
    if [[ -n "$secret_matches" ]]; then
        error "Potential hardcoded secrets found (review required)"
        if [[ "$VERBOSE" == true ]]; then
            echo "$secret_matches" | head -5
        fi
    else
        success "No hardcoded secrets detected"
    fi

    # 1.6 Docker build verification
    info "Checking Dockerfile..."
    if [[ -f "$PROJECT_ROOT/Dockerfile" ]]; then
        if grep -q "FROM.*AS.*runtime\|FROM.*slim\|FROM.*alpine" "$PROJECT_ROOT/Dockerfile"; then
            success "Multi-stage Dockerfile with minimal runtime"
        else
            warning "Dockerfile may not be optimized for production"
        fi
    else
        error "No Dockerfile found"
    fi

    # 1.7 Release configuration
    info "Checking release configuration..."
    if [[ -f "$PROJECT_ROOT/rel/env.sh.eex" ]] && [[ -f "$PROJECT_ROOT/config/runtime.exs" ]]; then
        success "Release configuration present (env.sh.eex + runtime.exs)"
    else
        error "Missing release configuration files"
    fi

    # 1.8 Fly.io configuration
    info "Checking Fly.io configuration..."
    if [[ -f "$PROJECT_ROOT/fly.toml" ]]; then
        if grep -q "min_machines_running" "$PROJECT_ROOT/fly.toml"; then
            success "Fly.io configured with HA (min_machines_running)"
        else
            warning "Fly.io missing HA configuration"
        fi
        if grep -q "health" "$PROJECT_ROOT/fly.toml"; then
            success "Fly.io health checks configured"
        else
            error "Fly.io missing health check configuration"
        fi
    else
        error "No fly.toml found"
    fi

    # 1.9 Git status check
    info "Checking git status..."
    local uncommitted
    uncommitted=$(cd "$PROJECT_ROOT" && git status --porcelain 2>/dev/null | grep -v "^??" | head -5 || true)
    if [[ -n "$uncommitted" ]]; then
        if [[ "$STRICT" == true ]]; then
            error "Uncommitted changes detected (deploy from clean state)"
        else
            warning "Uncommitted changes detected"
        fi
    else
        success "Working directory clean"
    fi
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# PHASE 3: POST-DEPLOY VALIDATION
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

validate_post_deploy() {
    header "PHASE 3: POST-DEPLOY VALIDATION ($TARGET)"
    info "Target: $BASE_URL"

    if [[ "$DRY_RUN" == true ]]; then
        info "DRY RUN: Would validate $BASE_URL"
        info "  - Health endpoints (liveness, readiness, API)"
        info "  - Response times"
        info "  - TLS/HTTPS"
        info "  - Static assets"
        info "  - WebSocket connectivity"
        return 0
    fi

    # 3.1 Liveness check
    info "Checking liveness..."
    local liveness_response
    local liveness_time
    liveness_response=$(curl -s -o /dev/null -w "%{http_code},%{time_total}" \
        --connect-timeout 5 --max-time 10 "$BASE_URL/health/live" 2>/dev/null || echo "000,0")
    local liveness_code="${liveness_response%%,*}"
    liveness_time="${liveness_response##*,}"

    if [[ "$liveness_code" == "200" ]]; then
        success "Liveness check: HTTP $liveness_code (${liveness_time}s)"
    else
        error "Liveness check failed: HTTP $liveness_code"
    fi

    # 3.2 Readiness check
    info "Checking readiness..."
    local readiness_response
    readiness_response=$(curl -s -o /dev/null -w "%{http_code},%{time_total}" \
        --connect-timeout 5 --max-time 15 "$BASE_URL/health/ready" 2>/dev/null || echo "000,0")
    local readiness_code="${readiness_response%%,*}"
    local readiness_time="${readiness_response##*,}"

    if [[ "$readiness_code" == "200" ]]; then
        success "Readiness check: HTTP $readiness_code (${readiness_time}s)"
    else
        error "Readiness check failed: HTTP $readiness_code (dependencies may be down)"
    fi

    # 3.3 API health check
    info "Checking API health..."
    local api_response
    local api_code
    api_code=$(curl -s -o /dev/null -w "%{http_code}" \
        --connect-timeout 5 --max-time 10 "$BASE_URL/api/v1/health" 2>/dev/null || echo "000")
    if [[ "$api_code" == "200" ]]; then
        success "API health endpoint: HTTP $api_code"
    elif [[ "$api_code" == "000" ]]; then
        warning "API health endpoint timed out (may not be configured)"
    else
        error "API health endpoint: HTTP $api_code"
    fi

    # 3.4 Homepage check
    info "Checking homepage..."
    local homepage_response
    homepage_response=$(curl -s -o /dev/null -w "%{http_code},%{time_total}" \
        --connect-timeout 5 --max-time 15 "$BASE_URL/" 2>/dev/null || echo "000,0")
    local homepage_code="${homepage_response%%,*}"
    local homepage_time="${homepage_response##*,}"

    if [[ "$homepage_code" == "200" ]] || [[ "$homepage_code" == "302" ]]; then
        success "Homepage: HTTP $homepage_code (${homepage_time}s)"
    else
        error "Homepage not accessible: HTTP $homepage_code"
    fi

    # 3.5 HTTPS/TLS check
    info "Checking TLS..."
    if echo "$BASE_URL" | grep -q "https://"; then
        local tls_result
        tls_result=$(curl -sI --connect-timeout 5 --max-time 10 "$BASE_URL" 2>/dev/null | head -1 || echo "")
        if [[ -n "$tls_result" ]]; then
            success "TLS/HTTPS working"
        else
            error "TLS/HTTPS connection failed"
        fi
    else
        info "Skipping TLS check (non-HTTPS target)"
    fi

    # 3.6 Response time check
    info "Checking response times..."
    local avg_time=0
    local samples=3
    local total_time=0
    for i in $(seq 1 $samples); do
        local sample_time
        sample_time=$(curl -s -o /dev/null -w "%{time_total}" \
            --connect-timeout 5 --max-time 10 "$BASE_URL/health/live" 2>/dev/null || echo "10")
        total_time=$(echo "$total_time + $sample_time" | bc 2>/dev/null || echo "$sample_time")
    done
    avg_time=$(echo "scale=3; $total_time / $samples" | bc 2>/dev/null || echo "unknown")

    if [[ "$avg_time" != "unknown" ]]; then
        local avg_ms
        avg_ms=$(echo "$avg_time * 1000" | bc 2>/dev/null | cut -d. -f1 || echo "unknown")
        if [[ "$avg_ms" != "unknown" ]] && [[ "$avg_ms" -lt 500 ]]; then
            success "Average response time: ${avg_ms}ms (under 500ms threshold)"
        elif [[ "$avg_ms" != "unknown" ]] && [[ "$avg_ms" -lt 2000 ]]; then
            warning "Average response time: ${avg_ms}ms (under 2s but above 500ms target)"
        else
            error "Average response time: ${avg_ms}ms (exceeds 2s threshold)"
        fi
    fi

    # 3.7 Static assets check (if homepage returns 200)
    if [[ "$homepage_code" == "200" ]]; then
        info "Checking static assets..."
        local assets_ok=true
        for asset_path in "/assets/app.css" "/assets/app.js"; do
            local asset_code
            asset_code=$(curl -s -o /dev/null -w "%{http_code}" \
                --connect-timeout 5 --max-time 10 "$BASE_URL$asset_path" 2>/dev/null || echo "000")
            if [[ "$asset_code" != "200" ]] && [[ "$asset_code" != "304" ]]; then
                assets_ok=false
            fi
        done
        if [[ "$assets_ok" == true ]]; then
            success "Static assets accessible (CSS + JS)"
        else
            warning "Some static assets may not be accessible"
        fi
    fi

    # 3.8 Fly.io machine status (if fly CLI available)
    if command -v fly &>/dev/null && [[ "$TARGET" != "local" ]]; then
        info "Checking Fly.io machine status..."
        local fly_app
        case "$TARGET" in
            production) fly_app="prismatic-prod" ;;
            staging) fly_app="prismatic-staging" ;;
        esac
        local machine_count
        machine_count=$(fly machines list --app "$fly_app" --json 2>/dev/null | \
            python3 -c "import json,sys; print(len([m for m in json.load(sys.stdin) if m.get('state')=='started']))" 2>/dev/null || echo "unknown")
        if [[ "$machine_count" != "unknown" ]] && [[ "$machine_count" -ge 1 ]]; then
            success "Fly.io machines running: $machine_count"
        elif [[ "$machine_count" != "unknown" ]]; then
            error "No Fly.io machines running"
        else
            info "Could not determine machine count"
        fi
    fi
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# SMOKE TEST (Quick health check)
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

smoke_test() {
    header "SMOKE TEST ($TARGET)"
    info "Target: $BASE_URL"

    if [[ "$DRY_RUN" == true ]]; then
        info "DRY RUN: Would smoke test $BASE_URL"
        return 0
    fi

    local endpoints=(
        "/health/live|Liveness"
        "/health/ready|Readiness"
        "/api/v1/health|API Health"
        "/|Homepage"
    )

    for entry in "${endpoints[@]}"; do
        local path="${entry%%|*}"
        local name="${entry##*|}"
        local code="000"
        local time_ms="?"
        local response
        if response=$(curl -s -o /dev/null -w "%{http_code},%{time_total}" \
            --connect-timeout 5 --max-time 10 "$BASE_URL$path" 2>/dev/null); then
            code="${response%%,*}"
            local time_s="${response##*,}"
            time_ms=$(printf '%.0f' "$(echo "$time_s * 1000" | bc 2>/dev/null)" 2>/dev/null || echo "?")
        fi

        if [[ "$code" == "200" ]] || [[ "$code" == "302" ]]; then
            success "$name: HTTP $code (${time_ms}ms)"
        elif [[ "$code" == "000" ]]; then
            warning "$name: timeout/unreachable"
        else
            error "$name: HTTP $code"
        fi
    done
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# RESULTS REPORT
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

report_results() {
    echo
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${PURPLE}  PRODUCTION VALIDATION RESULTS${NC}"
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo
    echo -e "  ${CYAN}Target:${NC}    $TARGET ($BASE_URL)"
    echo -e "  ${CYAN}Phase:${NC}     $PHASE"
    echo -e "  ${CYAN}Timestamp:${NC} $TIMESTAMP"
    echo
    echo -e "  ${GREEN}Passed:${NC}  $CHECKS_PASSED"
    echo -e "  ${RED}Failed:${NC}  $CHECKS_FAILED"
    echo -e "  ${YELLOW}Warned:${NC}  $CHECKS_WARNED"
    echo -e "  ${CYAN}Total:${NC}   $CHECKS_TOTAL"
    echo

    if [[ $CHECKS_FAILED -eq 0 ]]; then
        echo -e "  ${GREEN}PRODUCTION VALIDATION PASSED${NC}"
        if [[ $CHECKS_WARNED -gt 0 ]]; then
            echo -e "  ${YELLOW}$CHECKS_WARNED warnings to review${NC}"
        fi
    else
        echo -e "  ${RED}PRODUCTION VALIDATION FAILED${NC}"
        echo -e "  ${RED}$CHECKS_FAILED checks failed - deployment NOT safe${NC}"
        if [[ "$PHASE" == "post" ]]; then
            echo -e "  ${RED}RECOMMENDATION: Recover previous release immediately${NC}"
        fi
    fi
    echo
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    [[ $CHECKS_FAILED -eq 0 ]]
}

# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
# MAIN
# ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━

main() {
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${PURPLE}  PRISMATIC PLATFORM - PRODUCTION VALIDATION${NC}"
    echo -e "${PURPLE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

    resolve_url

    case "$PHASE" in
        pre)
            validate_pre_deploy
            ;;
        post)
            validate_post_deploy
            ;;
        smoke)
            smoke_test
            ;;
        full)
            validate_pre_deploy
            echo
            validate_post_deploy
            ;;
        *)
            echo "Unknown phase: $PHASE"
            echo "Usage: $0 <pre|post|smoke|full> [--target=staging|production] [--dry-run] [--verbose] [--strict]"
            exit 2
            ;;
    esac

    report_results
}

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    main "$@"
fi
