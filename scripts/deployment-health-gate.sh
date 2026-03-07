#!/bin/bash
set -euo pipefail
# =============================================================================
# Deployment Health Gate - Prismatic Platform
# =============================================================================
# Multi-phase health validation for deployment safety.
# Can be used standalone or called from atomic-deploy.sh / GitLab CI.
#
# Usage:
#   ./scripts/deployment-health-gate.sh [options]
#
# Options:
#   --app APP               Target app (default: prismatic-prod)
#   --phase PHASE           Run specific phase (1-4 or all)
#   --perf-threshold MS     Performance threshold in ms (default: 250)
#   --consecutive N         Required consecutive passes (default: 3)
#   --retries N             Max retries per phase (default: 10)
#   --json                  Output results as JSON
#   --strict                Fail on any phase failure (default: phases 1-2 required)
#
# Phases:
#   1. Liveness   - Basic application responsiveness (/health/live)
#   2. Readiness  - Database + dependency readiness (/health/ready)
#   3. Deep       - All subsystem health check (/health/deep)
#   4. Performance - Page load time validation (250ms standard)
#
# Exit Codes:
#   0 - All required phases passed
#   1 - Phase 1 (Liveness) failed - CRITICAL
#   2 - Phase 2 (Readiness) failed - CRITICAL
#   3 - Phase 3 (Deep Health) failed - WARNING (non-blocking unless --strict)
#   4 - Phase 4 (Performance) failed - WARNING (non-blocking unless --strict)
#   5 - Configuration error
#
# =============================================================================

set -euo pipefail

# ---- Configuration ----
APP="${APP:-prismatic-prod}"
PHASE="all"
PERF_THRESHOLD_MS=250
REQUIRED_CONSECUTIVE=3
MAX_RETRIES=10
JSON_OUTPUT=false
STRICT=false

# ---- Colors ----
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# ---- Parse Arguments ----
while [[ $# -gt 0 ]]; do
    case $1 in
        --app)            APP="$2"; shift 2;;
        --phase)          PHASE="$2"; shift 2;;
        --perf-threshold) PERF_THRESHOLD_MS="$2"; shift 2;;
        --consecutive)    REQUIRED_CONSECUTIVE="$2"; shift 2;;
        --retries)        MAX_RETRIES="$2"; shift 2;;
        --json)           JSON_OUTPUT=true; shift;;
        --strict)         STRICT=true; shift;;
        *)                echo "Unknown option: $1"; exit 5;;
    esac
done

BASE_URL="https://${APP}.fly.dev"

# ---- Result tracking ----
PHASE1_RESULT="skip"
PHASE2_RESULT="skip"
PHASE3_RESULT="skip"
PHASE4_RESULT="skip"
PHASE1_DETAIL=""
PHASE2_DETAIL=""
PHASE3_DETAIL=""
PHASE4_DETAIL=""

log() {
    if [ "$JSON_OUTPUT" = "false" ]; then
        echo -e "$1"
    fi
}

# ---- Phase 1: Liveness ----
run_phase_1() {
    log "${BLUE}[Phase 1] Liveness Check${NC}"
    local pass_count=0
    local total_attempts=0

    for i in $(seq 1 $MAX_RETRIES); do
        total_attempts=$i
        if curl -sf --max-time 5 "${BASE_URL}/health/live" > /dev/null 2>&1; then
            pass_count=$((pass_count + 1))
            log "  Check $i: ${GREEN}PASS${NC} ($pass_count/$REQUIRED_CONSECUTIVE consecutive)"
            if [ $pass_count -ge $REQUIRED_CONSECUTIVE ]; then
                PHASE1_RESULT="pass"
                PHASE1_DETAIL="Passed after $i checks ($REQUIRED_CONSECUTIVE consecutive)"
                log "${GREEN}  Phase 1 PASSED${NC}: Liveness verified"
                return 0
            fi
        else
            pass_count=0
            log "  Check $i: ${RED}FAIL${NC} - resetting counter"
        fi
        sleep 5
    done

    PHASE1_RESULT="fail"
    PHASE1_DETAIL="Failed after $total_attempts checks (best streak: $pass_count)"
    log "${RED}  Phase 1 FAILED${NC}: Liveness not verified"
    return 1
}

# ---- Phase 2: Readiness ----
run_phase_2() {
    log "${BLUE}[Phase 2] Readiness Check (DB + Dependencies)${NC}"
    local pass_count=0
    local total_attempts=0

    for i in $(seq 1 $MAX_RETRIES); do
        total_attempts=$i
        local response
        response=$(curl -sf --max-time 10 "${BASE_URL}/health/ready" 2>/dev/null || echo "")

        if [ -n "$response" ]; then
            local healthy
            healthy=$(echo "$response" | jq -r '.healthy // false' 2>/dev/null || echo "false")

            if [ "$healthy" = "true" ]; then
                pass_count=$((pass_count + 1))
                log "  Check $i: ${GREEN}PASS${NC} ($pass_count/$REQUIRED_CONSECUTIVE consecutive)"
                if [ $pass_count -ge $REQUIRED_CONSECUTIVE ]; then
                    PHASE2_RESULT="pass"
                    PHASE2_DETAIL="Passed after $i checks ($REQUIRED_CONSECUTIVE consecutive)"
                    log "${GREEN}  Phase 2 PASSED${NC}: Readiness verified (DB + dependencies OK)"
                    return 0
                fi
            else
                local db_status
                db_status=$(echo "$response" | jq -r '.checks.database // "unknown"' 2>/dev/null || echo "unknown")
                pass_count=0
                log "  Check $i: ${YELLOW}NOT READY${NC} (db: $db_status)"
            fi
        else
            pass_count=0
            log "  Check $i: ${RED}FAIL${NC} - no response"
        fi
        sleep 10
    done

    PHASE2_RESULT="fail"
    PHASE2_DETAIL="Failed after $total_attempts checks"
    log "${RED}  Phase 2 FAILED${NC}: Readiness not verified"
    return 2
}

# ---- Phase 3: Deep Health ----
run_phase_3() {
    log "${BLUE}[Phase 3] Deep Health Check (All Subsystems)${NC}"

    local response
    response=$(curl -sf --max-time 30 "${BASE_URL}/health/deep" 2>/dev/null || echo "")

    if [ -z "$response" ]; then
        PHASE3_RESULT="skip"
        PHASE3_DETAIL="Deep health endpoint not available"
        log "${YELLOW}  Phase 3 SKIPPED${NC}: Endpoint not available"
        return 0
    fi

    local healthy score duration
    healthy=$(echo "$response" | jq -r '.healthy // false' 2>/dev/null || echo "false")
    score=$(echo "$response" | jq -r '.score // 0' 2>/dev/null || echo "0")
    duration=$(echo "$response" | jq -r '.check_duration_ms // -1' 2>/dev/null || echo "-1")

    log "  Healthy: $healthy | Score: $score | Duration: ${duration}ms"

    # Show individual check details
    if command -v jq &> /dev/null; then
        local checks
        checks=$(echo "$response" | jq -r '.checks | to_entries[] | "\(.key): \(.value.healthy // .value.status // "unknown")"' 2>/dev/null || echo "")
        if [ -n "$checks" ]; then
            while IFS= read -r check; do
                log "    $check"
            done <<< "$checks"
        fi
    fi

    if [ "$healthy" = "true" ]; then
        PHASE3_RESULT="pass"
        PHASE3_DETAIL="All subsystems healthy (score: $score, duration: ${duration}ms)"
        log "${GREEN}  Phase 3 PASSED${NC}: All subsystems healthy"
        return 0
    else
        PHASE3_RESULT="warn"
        PHASE3_DETAIL="Some subsystems degraded (score: $score)"
        log "${YELLOW}  Phase 3 WARNING${NC}: Some subsystems degraded"
        if [ "$STRICT" = "true" ]; then
            return 3
        fi
        return 0
    fi
}

# ---- Phase 4: Performance ----
run_phase_4() {
    log "${BLUE}[Phase 4] Performance Gate (${PERF_THRESHOLD_MS}ms standard)${NC}"

    local endpoints="/ /health/live /health/ready /dashboard"
    local total_samples=0
    local total_pass=0
    local total_fail=0
    local total_ms=0
    local results=""

    for endpoint in $endpoints; do
        local start_ns end_ns ms http_code
        start_ns=$(date +%s%N)
        http_code=$(curl -sf -o /dev/null -w "%{http_code}" --max-time 10 "${BASE_URL}${endpoint}" 2>/dev/null || echo "000")
        end_ns=$(date +%s%N)

        total_samples=$((total_samples + 1))

        if [ "$http_code" = "000" ]; then
            log "  $endpoint: ${RED}CONNECTION FAILED${NC}"
            total_fail=$((total_fail + 1))
            results="${results}${endpoint}:fail:0,"
        else
            ms=$(( (end_ns - start_ns) / 1000000 ))
            total_ms=$((total_ms + ms))

            if [ $ms -le $PERF_THRESHOLD_MS ]; then
                log "  $endpoint: ${GREEN}${ms}ms${NC} (HTTP $http_code)"
                total_pass=$((total_pass + 1))
                results="${results}${endpoint}:pass:${ms},"
            else
                log "  $endpoint: ${YELLOW}${ms}ms${NC} exceeds ${PERF_THRESHOLD_MS}ms (HTTP $http_code)"
                total_fail=$((total_fail + 1))
                results="${results}${endpoint}:slow:${ms},"
            fi
        fi
        sleep 1
    done

    local avg_ms=0
    if [ $total_pass -gt 0 ]; then
        avg_ms=$((total_ms / total_pass))
    fi

    log ""
    log "  Summary: $total_pass/$total_samples within ${PERF_THRESHOLD_MS}ms | Avg: ${avg_ms}ms"

    if [ $total_fail -eq 0 ]; then
        PHASE4_RESULT="pass"
        PHASE4_DETAIL="All $total_samples endpoints within ${PERF_THRESHOLD_MS}ms (avg: ${avg_ms}ms)"
        log "${GREEN}  Phase 4 PASSED${NC}: Performance within standard"
        return 0
    else
        PHASE4_RESULT="warn"
        PHASE4_DETAIL="$total_fail/$total_samples endpoints exceeded threshold (avg: ${avg_ms}ms)"
        log "${YELLOW}  Phase 4 WARNING${NC}: $total_fail endpoints outside standard"
        if [ "$STRICT" = "true" ]; then
            return 4
        fi
        return 0
    fi
}

# ---- Output JSON ----
output_json() {
    cat << EOF
{
  "app": "$APP",
  "timestamp": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "config": {
    "perf_threshold_ms": $PERF_THRESHOLD_MS,
    "required_consecutive": $REQUIRED_CONSECUTIVE,
    "max_retries": $MAX_RETRIES,
    "strict": $STRICT
  },
  "phases": {
    "liveness": {"result": "$PHASE1_RESULT", "detail": "$PHASE1_DETAIL"},
    "readiness": {"result": "$PHASE2_RESULT", "detail": "$PHASE2_DETAIL"},
    "deep_health": {"result": "$PHASE3_RESULT", "detail": "$PHASE3_DETAIL"},
    "performance": {"result": "$PHASE4_RESULT", "detail": "$PHASE4_DETAIL"}
  },
  "overall": "$(overall_result)"
}
EOF
}

overall_result() {
    if [ "$PHASE1_RESULT" = "fail" ] || [ "$PHASE2_RESULT" = "fail" ]; then
        echo "fail"
    elif [ "$STRICT" = "true" ] && ([ "$PHASE3_RESULT" = "fail" ] || [ "$PHASE4_RESULT" = "fail" ]); then
        echo "fail"
    elif [ "$PHASE3_RESULT" = "warn" ] || [ "$PHASE4_RESULT" = "warn" ]; then
        echo "warn"
    else
        echo "pass"
    fi
}

# ---- Main ----
main() {
    local exit_code=0

    if [ "$JSON_OUTPUT" = "false" ]; then
        echo ""
        echo -e "${BLUE}Deployment Health Gate - $APP${NC}"
        echo -e "${BLUE}$(date -u +%Y-%m-%dT%H:%M:%SZ)${NC}"
        echo ""
    fi

    case "$PHASE" in
        1) run_phase_1 || exit_code=$?;;
        2) run_phase_2 || exit_code=$?;;
        3) run_phase_3 || exit_code=$?;;
        4) run_phase_4 || exit_code=$?;;
        all)
            run_phase_1 || exit_code=$?
            if [ $exit_code -eq 0 ]; then
                run_phase_2 || exit_code=$?
            fi
            if [ $exit_code -eq 0 ]; then
                run_phase_3 || exit_code=$?
            fi
            if [ $exit_code -eq 0 ]; then
                run_phase_4 || exit_code=$?
            fi
            ;;
        *)
            echo "Invalid phase: $PHASE (use 1-4 or all)"
            exit 5
            ;;
    esac

    if [ "$JSON_OUTPUT" = "true" ]; then
        output_json
    else
        echo ""
        echo "================================================================"
        echo "HEALTH GATE SUMMARY"
        echo "================================================================"
        echo "  Phase 1 (Liveness):    $PHASE1_RESULT  $PHASE1_DETAIL"
        echo "  Phase 2 (Readiness):   $PHASE2_RESULT  $PHASE2_DETAIL"
        echo "  Phase 3 (Deep):        $PHASE3_RESULT  $PHASE3_DETAIL"
        echo "  Phase 4 (Performance): $PHASE4_RESULT  $PHASE4_DETAIL"
        echo "  Overall:               $(overall_result)"
        echo "================================================================"
    fi

    return $exit_code
}

main
