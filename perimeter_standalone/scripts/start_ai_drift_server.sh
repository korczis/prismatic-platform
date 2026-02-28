#!/bin/bash
# AI Drift Canonical Startup Script
# Strict compliance with audit requirements

set -euo pipefail

# ============================================================================
# ROOT DETECTION (walks upward until mix.exs found)
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="${SCRIPT_DIR}"

while [[ ! -f "${PROJECT_ROOT}/mix.exs" ]]; do
  PROJECT_ROOT="$(cd "${PROJECT_ROOT}/.." && pwd)"
  if [[ "${PROJECT_ROOT}" == "/" ]]; then
    echo "ERROR: Could not find umbrella mix.exs"
    exit 1
  fi
done

readonly PROJECT_ROOT
readonly SERVER_PORT=4003
readonly HEALTH_CHECK_TIMEOUT=30
readonly HEALTH_CHECK_INTERVAL=2
readonly LOG_FILE="${PROJECT_ROOT}/tmp/ai_drift_startup.log"

# ============================================================================
# VALIDATION
# ============================================================================

validate_project_root() {
    echo "[INFO] Validating project root: ${PROJECT_ROOT}"

    if [[ ! -f "${PROJECT_ROOT}/mix.exs" ]]; then
        echo "[ERROR] mix.exs not found in ${PROJECT_ROOT}"
        exit 1
    fi

    if [[ ! -d "${PROJECT_ROOT}/apps" ]]; then
        echo "[ERROR] apps/ directory not found - not an umbrella project"
        exit 1
    fi

    if [[ ! -d "${PROJECT_ROOT}/apps/app_ai_drift" ]]; then
        echo "[ERROR] AI Drift core app not found at apps/app_ai_drift"
        exit 1
    fi

    if [[ ! -d "${PROJECT_ROOT}/apps/app_ai_drift_web" ]]; then
        echo "[ERROR] AI Drift web app not found at apps/app_ai_drift_web"
        exit 1
    fi

    echo "[SUCCESS] Project root validation passed"
}

check_port_availability() {
    echo "[INFO] Checking if port ${SERVER_PORT} is available"

    if command -v lsof >/dev/null 2>&1; then
        if lsof -ti:${SERVER_PORT} >/dev/null 2>&1; then
            echo "[ERROR] Port ${SERVER_PORT} is already in use"
            lsof -ti:${SERVER_PORT} | xargs -I {} ps -p {} -o pid,ppid,comm= 2>/dev/null || true
            echo "[INFO] To kill: lsof -ti:${SERVER_PORT} | xargs kill -9"
            exit 1
        fi
    fi

    echo "[SUCCESS] Port ${SERVER_PORT} is available"
}

setup_environment() {
    echo "[INFO] Setting up environment variables"

    export PRISMATIC_PRODUCT=ai_drift
    export AI_DRIFT_REQUIRE_AUTH=false
    export PORT=${SERVER_PORT}
    export MIX_ENV=dev

    mkdir -p "${PROJECT_ROOT}/tmp"

    echo "[INFO] PRISMATIC_PRODUCT=${PRISMATIC_PRODUCT}"
    echo "[INFO] AI_DRIFT_REQUIRE_AUTH=${AI_DRIFT_REQUIRE_AUTH}"
    echo "[INFO] PORT=${PORT}"
    echo "[INFO] MIX_ENV=${MIX_ENV}"
}

# ============================================================================
# HEALTH CHECKS (STRICT 4/4 REQUIRED)
# ============================================================================

health_check() {
    local endpoint=$1
    local description=$2

    echo "[INFO] Checking ${description}: ${endpoint}"

    local attempts=0
    local max_attempts=$((HEALTH_CHECK_TIMEOUT / HEALTH_CHECK_INTERVAL))

    while [[ ${attempts} -lt ${max_attempts} ]]; do
        if curl -s -f "${endpoint}" >/dev/null 2>&1; then
            echo "[SUCCESS] ${description} is responding"
            return 0
        fi
        attempts=$((attempts + 1))
        sleep ${HEALTH_CHECK_INTERVAL}
    done

    echo "[ERROR] ${description} failed to respond within ${HEALTH_CHECK_TIMEOUT}s"
    return 1
}

verify_server_health() {
    echo "[INFO] Performing health checks (timeout: ${HEALTH_CHECK_TIMEOUT}s)"

    local base_url="http://localhost:${SERVER_PORT}"
    local failed_checks=0
    local total_checks=4

    if ! health_check "${base_url}/health" "Health endpoint"; then
        failed_checks=$((failed_checks + 1))
    fi

    if ! health_check "${base_url}/api/drift/openapi" "OpenAPI endpoint"; then
        failed_checks=$((failed_checks + 1))
    fi

    if ! health_check "${base_url}/docs/" "Swagger UI"; then
        failed_checks=$((failed_checks + 1))
    fi

    if ! health_check "${base_url}/api/v1/epistemic/states?tenant_id=default" "Epistemic states endpoint"; then
        failed_checks=$((failed_checks + 1))
    fi

    local passed_checks=$((total_checks - failed_checks))
    echo "[INFO] Health checks: ${passed_checks}/${total_checks} passed"

    if [[ ${failed_checks} -eq 0 ]]; then
        echo "[SUCCESS] All health checks passed"
        return 0
    else
        echo "[ERROR] Health check failure: ${failed_checks}/${total_checks} failed"
        echo "[ERROR] STRICT REQUIREMENT: ALL 4 checks must pass"
        return 1
    fi
}

# ============================================================================
# MAIN EXECUTION
# ============================================================================

main() {
    echo "=== AI Drift Canonical Startup Script ==="
    echo "Date: $(date)"
    echo

    validate_project_root
    check_port_availability
    setup_environment

    echo "[INFO] Starting server in background for health verification..."
    cd "${PROJECT_ROOT}"
    > "${LOG_FILE}"

    mix phx.server > "${LOG_FILE}" 2>&1 &
    SERVER_PID=$!

    echo "[INFO] Server PID: ${SERVER_PID}"
    echo "[INFO] Log file: ${LOG_FILE}"
    sleep 3

    if ! kill -0 "${SERVER_PID}" 2>/dev/null; then
        echo "[ERROR] Server process died immediately"
        echo "[ERROR] Last 30 lines of log:"
        tail -n 30 "${LOG_FILE}"
        exit 1
    fi

    if verify_server_health; then
        echo
        echo "AI Drift server READY FOR MANUAL SWAGGER TESTING"
        echo
        echo "Endpoints:"
        echo "  http://localhost:${SERVER_PORT}/health"
        echo "  http://localhost:${SERVER_PORT}/api/drift/openapi"
        echo "  http://localhost:${SERVER_PORT}/docs/"
        echo "  http://localhost:${SERVER_PORT}/api/v1/epistemic/states?tenant_id=default"
        echo
        echo "Press Ctrl+C to stop"
        echo

        wait "${SERVER_PID}"
    else
        echo "[ERROR] Server health verification failed"
        echo "[ERROR] Last 30 lines of log:"
        tail -n 30 "${LOG_FILE}"
        echo "[ERROR] Server PID ${SERVER_PID} left running for inspection"
        exit 1
    fi
}

main "$@"
