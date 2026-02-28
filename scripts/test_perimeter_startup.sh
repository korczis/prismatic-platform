#!/bin/bash
# Test script for Prismatic Perimeter server startup

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(dirname "$SCRIPT_DIR")"
LOG_DIR="$PROJECT_ROOT/tmp/startup_audit"

mkdir -p "$LOG_DIR"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

echo "======================================"
echo "Prismatic Perimeter Startup Test"
echo "======================================"
echo

# Function to test a single startup
test_startup() {
    local run=$1
    local port=$2
    local log_file="$LOG_DIR/run_${run}.log"

    echo -n "Test $run/10 (port $port): "

    # Kill any existing BEAM processes
    pkill -f beam.smp 2>/dev/null || true
    sleep 1

    # Start the server
    cd "$PROJECT_ROOT"
    env PRISMATIC_PRODUCT=perimeter MIX_ENV=dev PORT=$port mix phx.server > "$log_file" 2>&1 &
    local server_pid=$!

    # Wait for startup
    sleep 10

    # Check if process is still running
    if ! kill -0 $server_pid 2>/dev/null; then
        echo -e "${RED}✗ FAILED${NC} - Process exited"
        echo "  Check log: $log_file"
        # Show last 5 lines of log
        tail -5 "$log_file" | sed 's/^/    /'
        return 1
    fi

    # Check if port is listening
    if ! lsof -iTCP:$port -sTCP:LISTEN -n -P 2>/dev/null | grep -q beam; then
        echo -e "${RED}✗ FAILED${NC} - Port $port not listening"
        kill $server_pid 2>/dev/null || true
        return 1
    fi

    # Try health check (might return 503 or 404 depending on config)
    local health_status=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:$port/api/health" 2>/dev/null || echo "000")

    # Check multiple possible health endpoints
    if [ "$health_status" == "000" ]; then
        health_status=$(curl -s -o /dev/null -w "%{http_code}" "http://localhost:$port/health" 2>/dev/null || echo "000")
    fi

    # Kill the process
    kill $server_pid 2>/dev/null || true
    wait $server_pid 2>/dev/null || true

    echo -e "${GREEN}✓ SUCCESS${NC} (PID $server_pid, HTTP $health_status)"
    return 0
}

# Run 10 tests
success_count=0
failure_count=0

for i in {1..10}; do
    port=$((4030 + i))
    if test_startup $i $port; then
        ((success_count++))
    else
        ((failure_count++))
    fi
done

echo
echo "======================================"
echo "RESULTS: $success_count successes, $failure_count failures out of 10 runs"
echo "======================================"

if [ $failure_count -eq 0 ]; then
    echo -e "${GREEN}✓ ALL TESTS PASSED${NC}"
    exit 0
else
    echo -e "${RED}✗ SOME TESTS FAILED${NC}"
    echo "Check logs in: $LOG_DIR"
    exit 1
fi