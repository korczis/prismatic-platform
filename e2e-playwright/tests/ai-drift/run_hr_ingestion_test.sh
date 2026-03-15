#!/bin/bash
#
# AI Drift HR Ingestion Test Runner
#
# This script automates the setup and execution of the HR ingestion E2E test
#

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
AI_DRIFT_DIR="/Users/linhnguyen/dev/prismatic-platform/ai_drift_standalone"
E2E_DIR="/Users/linhnguyen/dev/prismatic-platform/e2e-playwright"
TEST_FILE="tests/ai-drift/hr_ingestion.spec.ts"
SERVER_PORT=4003
HEALTH_CHECK_URL="http://localhost:${SERVER_PORT}/control-tower"

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}   AI Drift HR Ingestion E2E Test Runner${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

# Step 1: Check if AI Drift server is running
echo -e "${YELLOW}[1/5]${NC} Checking AI Drift server status..."

if curl -s "${HEALTH_CHECK_URL}" > /dev/null 2>&1; then
    echo -e "  ${GREEN}✓${NC} AI Drift server is running on port ${SERVER_PORT}"
    SERVER_ALREADY_RUNNING=true
else
    echo -e "  ${RED}✗${NC} AI Drift server is not running"
    echo -e "  ${YELLOW}ℹ${NC}  Starting AI Drift server..."

    SERVER_ALREADY_RUNNING=false

    # Start server in background
    cd "${AI_DRIFT_DIR}"

    # Check if database exists
    if mix ecto.drop --quiet 2>/dev/null; then
        echo -e "  ${YELLOW}ℹ${NC}  Resetting database..."
        mix ecto.setup > /dev/null 2>&1
    fi

    # Start Phoenix server in background
    PORT=${SERVER_PORT} mix phx.server > /tmp/ai_drift_server.log 2>&1 &
    SERVER_PID=$!
    echo -e "  ${YELLOW}ℹ${NC}  Server started with PID: ${SERVER_PID}"

    # Wait for server to be ready
    echo -e "  ${YELLOW}ℹ${NC}  Waiting for server to start..."
    MAX_RETRIES=30
    RETRY_COUNT=0

    while [ ${RETRY_COUNT} -lt ${MAX_RETRIES} ]; do
        if curl -s "${HEALTH_CHECK_URL}" > /dev/null 2>&1; then
            echo -e "  ${GREEN}✓${NC} Server is ready!"
            break
        fi

        sleep 2
        RETRY_COUNT=$((RETRY_COUNT + 1))
        echo -e "  ${YELLOW}ℹ${NC}  Retry ${RETRY_COUNT}/${MAX_RETRIES}..."
    done

    if [ ${RETRY_COUNT} -eq ${MAX_RETRIES} ]; then
        echo -e "  ${RED}✗${NC} Server failed to start within timeout"
        echo -e "  ${YELLOW}ℹ${NC}  Check logs: tail -f /tmp/ai_drift_server.log"
        exit 1
    fi
fi

echo ""

# Step 2: Verify test data file exists
echo -e "${YELLOW}[2/5]${NC} Checking test data file..."

TEST_DATA_FILE="${AI_DRIFT_DIR}/test_data/hr_demo_100.csv"
if [ -f "${TEST_DATA_FILE}" ]; then
    RECORD_COUNT=$(wc -l < "${TEST_DATA_FILE}" | xargs)
    echo -e "  ${GREEN}✓${NC} Test data file exists: hr_demo_100.csv"
    echo -e "  ${BLUE}ℹ${NC}  Records: ${RECORD_COUNT} (including header)"
else
    echo -e "  ${RED}✗${NC} Test data file not found: ${TEST_DATA_FILE}"
    exit 1
fi

echo ""

# Step 3: Check Playwright installation
echo -e "${YELLOW}[3/5]${NC} Checking Playwright installation..."

cd "${E2E_DIR}"

if [ -d "node_modules/@playwright/test" ]; then
    echo -e "  ${GREEN}✓${NC} Playwright is installed"
else
    echo -e "  ${YELLOW}ℹ${NC}  Installing Playwright..."
    npm install
    npx playwright install
fi

echo ""

# Step 4: Run the test
echo -e "${YELLOW}[4/5]${NC} Running HR Ingestion E2E Test..."
echo ""

# Choose test mode based on argument
TEST_MODE="${1:-default}"

case "${TEST_MODE}" in
    headed)
        echo -e "  ${BLUE}ℹ${NC}  Running in HEADED mode (browser visible)..."
        npx playwright test "${TEST_FILE}" --headed
        ;;
    debug)
        echo -e "  ${BLUE}ℹ${NC}  Running in DEBUG mode..."
        npx playwright test "${TEST_FILE}" --debug
        ;;
    ui)
        echo -e "  ${BLUE}ℹ${NC}  Running in UI mode (interactive)..."
        npx playwright test "${TEST_FILE}" --ui
        ;;
    *)
        echo -e "  ${BLUE}ℹ${NC}  Running in HEADLESS mode..."
        npx playwright test "${TEST_FILE}"
        ;;
esac

TEST_EXIT_CODE=$?

echo ""

# Step 5: Cleanup
echo -e "${YELLOW}[5/5]${NC} Cleanup..."

if [ "${SERVER_ALREADY_RUNNING}" = false ]; then
    if [ ! -z "${SERVER_PID}" ]; then
        echo -e "  ${YELLOW}ℹ${NC}  Stopping server (PID: ${SERVER_PID})..."
        kill ${SERVER_PID} 2>/dev/null || true
        echo -e "  ${GREEN}✓${NC} Server stopped"
    fi
fi

echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Report results
if [ ${TEST_EXIT_CODE} -eq 0 ]; then
    echo -e "${GREEN}✓ TEST PASSED${NC} - HR Ingestion E2E test completed successfully!"
    echo ""
    echo -e "View detailed report:"
    echo -e "  ${BLUE}cd ${E2E_DIR} && npx playwright show-report${NC}"
    echo ""
    echo -e "Screenshots saved to:"
    echo -e "  ${BLUE}${E2E_DIR}/test-results/${NC}"
else
    echo -e "${RED}✗ TEST FAILED${NC} - HR Ingestion E2E test encountered errors"
    echo ""
    echo -e "Debug options:"
    echo -e "  ${BLUE}./run_hr_ingestion_test.sh headed${NC}  - Run with visible browser"
    echo -e "  ${BLUE}./run_hr_ingestion_test.sh debug${NC}   - Run in debug mode"
    echo -e "  ${BLUE}./run_hr_ingestion_test.sh ui${NC}      - Run in interactive UI mode"
    echo ""
    echo -e "Check server logs:"
    echo -e "  ${BLUE}tail -f /tmp/ai_drift_server.log${NC}"
fi

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""

exit ${TEST_EXIT_CODE}
