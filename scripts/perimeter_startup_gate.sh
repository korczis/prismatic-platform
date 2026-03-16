#!/bin/bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Perimeter Startup Gate - Mechanical Enforcement
# NO-BYPASS MODE - ABSOLUTE COMPLIANCE
# Authority: apps/prismatic_perimeter_web/docs/PERIMETER_STARTUP_GUIDE.md

set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

# Ensure logging directory exists
mkdir -p tmp
LOG_FILE="tmp/perimeter_startup_gate.log"

# Redirect all output to log file
exec > >(tee "$LOG_FILE") 2>&1

echo "================================================"
echo "🚪 PERIMETER STARTUP GATE - NO-BYPASS MODE"
echo "================================================"
echo "Started at: $(date)"
echo "Authority: apps/prismatic_perimeter_web/docs/PERIMETER_STARTUP_GUIDE.md"
echo ""

# Global variables
SERVER_PID=""
EXIT_CODE=0

# Cleanup function
cleanup() {
    echo ""
    echo "🧹 CLEANUP PHASE"
    echo "----------------"
    if [ -n "$SERVER_PID" ] && kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "Killing server PID: $SERVER_PID"
        kill -TERM "$SERVER_PID" 2>/dev/null || true
        sleep 2
        if kill -0 "$SERVER_PID" 2>/dev/null; then
            echo "Force killing server PID: $SERVER_PID"
            kill -KILL "$SERVER_PID" 2>/dev/null || true
        fi
        echo "Server terminated"
    fi
    echo "Gate completed with exit code: $EXIT_CODE"
    exit $EXIT_CODE
}

# Set trap for cleanup
trap cleanup EXIT INT TERM

echo "STEP 1 — REPOSITORY ROOT VERIFICATION"
echo "======================================"

# Change to repository root
cd ""
if [ ! -f "mix.exs" ]; then
    echo "❌ ERROR: Not in repository root - mix.exs not found"
    EXIT_CODE=1
    exit 1
fi
echo "✅ Repository root confirmed: $(pwd)"
echo ""

echo "STEP 2 — PROCESS CLEANUP"
echo "========================"

# Kill any existing beam processes
echo "Killing existing beam.smp processes..."
killall -9 beam.smp 2>/dev/null || echo "No existing beam.smp processes found"
sleep 1
echo "✅ Process cleanup complete"
echo ""

echo "STEP 3 — PORT AVAILABILITY CHECK"
echo "================================"

# Check if port 4001 is free
PORT_CHECK=$(lsof -ti :4001 2>/dev/null || true)
if [ -n "$PORT_CHECK" ]; then
    echo "❌ ERROR: Port 4001 is in use"
    echo "Processes using port 4001:"
    lsof -i :4001 2>/dev/null || true
    EXIT_CODE=1
    exit 1
fi
echo "✅ Port 4001 is available"
echo ""

echo "STEP 4 — CLEAN BUILD"
echo "==================="

# Clean build artifacts
echo "Running: mix clean"
if ! mix clean; then
    echo "❌ ERROR: mix clean failed"
    EXIT_CODE=1
    exit 1
fi
echo "✅ Clean completed successfully"
echo ""

echo "STEP 5 — STRICT COMPILATION"
echo "==========================="

# Compile with warnings as errors
echo "Running: mix compile --warnings-as-errors"
if ! mix compile --warnings-as-errors; then
    echo "❌ ERROR: Compilation failed with warnings/errors"
    EXIT_CODE=1
    exit 1
fi
echo "✅ Compilation successful with zero warnings"
echo ""

echo "STEP 6 — SERVER STARTUP"
echo "======================="

# Start server exactly as specified in guide
echo "Starting server with command:"
echo "env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server"

# Start server in background and capture PID
env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=4001 MIX_ENV=dev mix phx.server &
SERVER_PID=$!

echo "✅ Server started with PID: $SERVER_PID"
echo ""

echo "STEP 7 — SERVER AVAILABILITY WAIT"
echo "================================="

# Wait up to 60 seconds for server to listen on port 4001
echo "Waiting up to 60 seconds for server to listen on port 4001..."
WAIT_COUNT=0
MAX_WAIT=60

while [ $WAIT_COUNT -lt $MAX_WAIT ]; do
    if lsof -i :4001 -t >/dev/null 2>&1; then
        echo "✅ Server is listening on port 4001 after ${WAIT_COUNT} seconds"
        break
    fi
    sleep 1
    WAIT_COUNT=$((WAIT_COUNT + 1))

    # Check if server process is still running
    if ! kill -0 "$SERVER_PID" 2>/dev/null; then
        echo "❌ ERROR: Server process died during startup"
        echo "Last 200 lines of server output:"
        tail -n 200 "$LOG_FILE" | grep -A 200 "Starting server with command:" || true
        EXIT_CODE=1
        exit 1
    fi
done

if [ $WAIT_COUNT -eq $MAX_WAIT ]; then
    echo "❌ ERROR: Server failed to listen on port 4001 within 60 seconds"
    echo "Last 200 lines of server output:"
    tail -n 200 "$LOG_FILE" | grep -A 200 "Starting server with command:" || true
    EXIT_CODE=1
    exit 1
fi
echo ""

echo "STEP 8 — ENDPOINT VERIFICATION"
echo "=============================="

# Wait a bit more for full initialization
echo "Waiting 5 seconds for full server initialization..."
sleep 5

# Test OpenAPI endpoint
echo "Testing: http://localhost:4001/api/perimeter/openapi"
OPENAPI_STATUS=$(curl -s -o /dev/null -w "%{http_code}\n" http://localhost:4001/api/perimeter/openapi)
if [ "$OPENAPI_STATUS" != "200" ]; then
    echo "❌ ERROR: OpenAPI endpoint returned status $OPENAPI_STATUS (expected 200)"
    EXIT_CODE=1
    exit 1
fi
echo "✅ OpenAPI endpoint: HTTP $OPENAPI_STATUS"

# Test SwaggerUI endpoint
echo "Testing: http://localhost:4001/api/perimeter/swaggerui"
SWAGGER_STATUS=$(curl -s -o /dev/null -w "%{http_code}\n" http://localhost:4001/api/perimeter/swaggerui)
if [ "$SWAGGER_STATUS" != "200" ]; then
    echo "❌ ERROR: SwaggerUI endpoint returned status $SWAGGER_STATUS (expected 200)"
    EXIT_CODE=1
    exit 1
fi
echo "✅ SwaggerUI endpoint: HTTP $SWAGGER_STATUS"
echo ""

echo "STEP 9 — STABILITY VERIFICATION"
echo "==============================="

# M5M:LONG_OPERATION_OK - Stability soak test requires sustained uptime verification
echo "Proving stability for 180 seconds..."
sleep 180

# Re-check server is still listening
if ! lsof -i :4001 -t >/dev/null 2>&1; then
    echo "❌ ERROR: Server stopped listening on port 4001 during stability test"
    EXIT_CODE=1
    exit 1
fi

# Check server process is still running
if ! kill -0 "$SERVER_PID" 2>/dev/null; then
    echo "❌ ERROR: Server process died during stability test"
    EXIT_CODE=1
    exit 1
fi

echo "✅ Server remained stable for 180 seconds"
echo ""

echo "================================================"
echo "🎉 PERIMETER STARTUP GATE: SUCCESS"
echo "================================================"
echo "All validation steps passed:"
echo "  ✅ Repository root verified"
echo "  ✅ Process cleanup completed"
echo "  ✅ Port 4001 available"
echo "  ✅ Clean build successful"
echo "  ✅ Strict compilation passed"
echo "  ✅ Server startup successful"
echo "  ✅ Server listening on port 4001"
echo "  ✅ OpenAPI endpoint (HTTP 200)"
echo "  ✅ SwaggerUI endpoint (HTTP 200)"
echo "  ✅ 180-second stability test passed"
echo ""
echo "Completed at: $(date)"
echo "================================================"

EXIT_CODE=0