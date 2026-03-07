#!/bin/bash
set -euo pipefail

# CER Post-Deployment Hook
# Automatically runs validation after deployment
# Can be integrated with Fly.io or other deployment systems

set -Eeuo pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
TEST_SCRIPT="${PROJECT_ROOT}/scripts/cer_deployment_test.exs"
LOG_DIR="${PROJECT_ROOT}/.claude/deployment-logs"
TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
LOG_FILE="${LOG_DIR}/deployment_${TIMESTAMP}.log"

# Ensure log directory exists
mkdir -p "${LOG_DIR}"

# Function to log messages
log_message() {
    echo -e "$1" | tee -a "${LOG_FILE}"
}

# Function to send alerts (customize based on your alerting system)
send_alert() {
    local severity=$1
    local message=$2

    # Example: Send to Slack (requires webhook URL)
    # curl -X POST -H 'Content-type: application/json' \
    #     --data "{\"text\":\"${severity}: ${message}\"}" \
    #     YOUR_SLACK_WEBHOOK_URL

    # Example: Send email
    # echo "${message}" | mail -s "${severity}: CER Deployment Alert" ops@example.com

    log_message "${YELLOW}ALERT [${severity}]: ${message}${NC}"
}

# Parse arguments
ENVIRONMENT="production"
ROLLBACK_ON_FAILURE=true
MAX_RETRIES=3
RETRY_DELAY=30

while [[ $# -gt 0 ]]; do
    case $1 in
        --staging)
            ENVIRONMENT="staging"
            shift
            ;;
        --no-rollback)
            ROLLBACK_ON_FAILURE=false
            shift
            ;;
        --retries)
            MAX_RETRIES="$2"
            shift 2
            ;;
        *)
            echo "Unknown option: $1"
            echo "Usage: $0 [--staging] [--no-rollback] [--retries N]"
            exit 1
            ;;
    esac
done

# Determine target URL based on environment
if [ "${ENVIRONMENT}" = "production" ]; then
    TARGET_URL="https://prismatic-prod.fly.dev"
    TEST_ARGS="--production"
else
    TARGET_URL="http://localhost:4000"
    TEST_ARGS=""
fi

log_message "${BLUE}========================================${NC}"
log_message "${BLUE}   CER Post-Deployment Validation      ${NC}"
log_message "${BLUE}========================================${NC}"
log_message "Environment: ${ENVIRONMENT}"
log_message "Target URL: ${TARGET_URL}"
log_message "Timestamp: $(date -u +"%Y-%m-%d %H:%M:%S UTC")"
log_message "Rollback on failure: ${ROLLBACK_ON_FAILURE}"
log_message "${BLUE}========================================${NC}\n"

# Function to run tests with retries
run_tests_with_retry() {
    local attempt=1

    while [ $attempt -le $MAX_RETRIES ]; do
        log_message "${YELLOW}Test attempt ${attempt}/${MAX_RETRIES}...${NC}"

        if elixir "${TEST_SCRIPT}" ${TEST_ARGS} >> "${LOG_FILE}" 2>&1; then
            log_message "${GREEN}✅ Tests PASSED on attempt ${attempt}${NC}"
            return 0
        else
            log_message "${RED}❌ Tests FAILED on attempt ${attempt}${NC}"

            if [ $attempt -lt $MAX_RETRIES ]; then
                log_message "${YELLOW}Waiting ${RETRY_DELAY} seconds before retry...${NC}"
                sleep $RETRY_DELAY
            fi
        fi

        attempt=$((attempt + 1))
    done

    return 1
}

# Main validation flow
log_message "${BLUE}Starting post-deployment validation...${NC}\n"

# Step 1: Initial health check (quick validation)
log_message "${YELLOW}Step 1: Quick health check...${NC}"
if curl -f -s -m 5 "${TARGET_URL}/api/cer/health" > /dev/null 2>&1; then
    log_message "${GREEN}✅ CER health endpoint responding${NC}"
else
    log_message "${RED}❌ CER health endpoint not responding!${NC}"
    send_alert "CRITICAL" "CER health endpoint not responding after deployment"

    if [ "${ROLLBACK_ON_FAILURE}" = true ] && [ "${ENVIRONMENT}" = "production" ]; then
        log_message "${YELLOW}Initiating automatic rollback...${NC}"
        fly deploy --app prismatic-prod --rollback
        send_alert "WARNING" "Automatic rollback initiated due to health check failure"
    fi
    exit 1
fi

# Step 2: Wait for system stabilization
log_message "\n${YELLOW}Step 2: Waiting for system stabilization...${NC}"
sleep 10

# Step 3: Run comprehensive test suite
log_message "\n${YELLOW}Step 3: Running comprehensive test suite...${NC}"
if run_tests_with_retry; then
    log_message "\n${GREEN}========================================${NC}"
    log_message "${GREEN}    POST-DEPLOYMENT VALIDATION PASSED   ${NC}"
    log_message "${GREEN}========================================${NC}"
    log_message "${GREEN}✅ All tests passed successfully${NC}"
    log_message "${GREEN}✅ Deployment validated and stable${NC}"

    # Send success notification
    send_alert "INFO" "CER deployment to ${ENVIRONMENT} validated successfully"

    # Archive successful deployment log
    cp "${LOG_FILE}" "${LOG_DIR}/success_${TIMESTAMP}.log"

    exit 0
else
    log_message "\n${RED}========================================${NC}"
    log_message "${RED}   POST-DEPLOYMENT VALIDATION FAILED    ${NC}"
    log_message "${RED}========================================${NC}"
    log_message "${RED}❌ Tests failed after ${MAX_RETRIES} attempts${NC}"

    # Send failure alert
    send_alert "CRITICAL" "CER deployment validation FAILED after ${MAX_RETRIES} attempts"

    # Perform rollback if enabled
    if [ "${ROLLBACK_ON_FAILURE}" = true ] && [ "${ENVIRONMENT}" = "production" ]; then
        log_message "\n${YELLOW}Initiating automatic rollback...${NC}"

        # Get previous release version
        PREVIOUS_VERSION=$(fly releases --app prismatic-prod --json | jq -r '.[1].image_id' 2>/dev/null || echo "")

        if [ -n "${PREVIOUS_VERSION}" ]; then
            log_message "Rolling back to: ${PREVIOUS_VERSION}"

            if fly deploy --app prismatic-prod --image "${PREVIOUS_VERSION}"; then
                log_message "${GREEN}✅ Rollback completed successfully${NC}"
                send_alert "WARNING" "CER deployment rolled back to ${PREVIOUS_VERSION}"

                # Verify rollback worked
                sleep 30
                log_message "\n${YELLOW}Validating rollback...${NC}"
                if elixir "${TEST_SCRIPT}" ${TEST_ARGS} >> "${LOG_FILE}" 2>&1; then
                    log_message "${GREEN}✅ Rollback validated - system stable${NC}"
                    send_alert "INFO" "Rollback successful - system restored to stable state"
                else
                    log_message "${RED}❌ CRITICAL: Rollback validation failed!${NC}"
                    send_alert "CRITICAL" "Rollback validation FAILED - manual intervention required!"
                fi
            else
                log_message "${RED}❌ Rollback FAILED!${NC}"
                send_alert "CRITICAL" "Automatic rollback FAILED - manual intervention required!"
            fi
        else
            log_message "${RED}❌ Could not determine previous version for rollback${NC}"
            send_alert "CRITICAL" "Cannot perform automatic rollback - manual intervention required!"
        fi
    else
        log_message "${YELLOW}⚠️  Automatic rollback disabled - manual intervention required${NC}"
    fi

    # Archive failure log
    cp "${LOG_FILE}" "${LOG_DIR}/failure_${TIMESTAMP}.log"

    exit 1
fi