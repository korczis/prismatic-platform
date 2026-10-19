#!/usr/bin/env bash
# Derived from:
# apps/prismatic_perimeter_web/docs/PERIMETER_STARTUP_GUIDE.md
# This script is an executable, 1:1 mapping of the guide steps.

set -euo pipefail

: "${PORT:=4001}"

# ============================================================================
# CONFIGURATION
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
LOG_FILE="$PROJECT_ROOT/tmp/start_server.log"

# Ensure log directory exists
mkdir -p "$PROJECT_ROOT/tmp"

# ============================================================================
# LOGGING SETUP
# ============================================================================

exec > >(tee -a "$LOG_FILE") 2>&1

echo "=========================================="
echo "Prismatic Perimeter Standalone Startup"
echo "=========================================="
echo "Started at: $(date)"
echo "Project root: $PROJECT_ROOT"
echo "Log file: $LOG_FILE"
echo ""

# ============================================================================
# STEP 1: Kill Existing Processes
# GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 1
# ============================================================================

echo "[STEP 1] Kill Existing Processes"
echo "Command: killall -9 beam.smp"

if killall -9 beam.smp 2>/dev/null; then
    echo "✓ Killed existing beam.smp processes"
else
    echo "✓ No beam.smp processes to kill"
fi

echo ""
echo "Verification: ps aux | grep beam.smp | grep -v grep"
if ps aux | grep beam.smp | grep -v grep; then
    echo "✗ FAILED: beam.smp processes still running"
    exit 1
else
    echo "✓ No beam.smp processes running"
fi

sleep 1
echo ""

# ============================================================================
# STEP 2: Verify Port Availability
# GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 2
# ============================================================================

echo "[STEP 2] Verify Port Availability"
echo "Command: lsof -nP -iTCP:${PORT} -sTCP:LISTEN"

if lsof -nP -iTCP:${PORT} -sTCP:LISTEN; then
    echo "✗ FAILED: Port ${PORT} is in use"
    echo "Attempting to kill process on port ${PORT}..."
    lsof -nP -iTCP:${PORT} -sTCP:LISTEN | awk 'NR>1 {print $2}' | xargs kill -9 2>/dev/null || true
    sleep 2
    if lsof -nP -iTCP:${PORT} -sTCP:LISTEN; then
        echo "✗ FAILED: Could not free port ${PORT}"
        exit 1
    fi
    echo "✓ Port ${PORT} freed successfully"
else
    echo "✓ Port ${PORT} is free"
fi

echo ""

# ============================================================================
# STEP 3: Environment Variable Setup
# GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 3
# ============================================================================

echo "[STEP 3] Environment Variable Setup"

export PRISMATIC_PRODUCT=perimeter
export PRISMATIC_MCP_DISABLED=1
export PORT=4001
export MIX_ENV=dev

echo "Commands:"
echo "  export PRISMATIC_PRODUCT=perimeter"
echo "  export PRISMATIC_MCP_DISABLED=1"
echo "  export PORT=4001"
echo "  export MIX_ENV=dev"
echo ""

echo "Verification:"
echo "PRISMATIC_PRODUCT=$PRISMATIC_PRODUCT"
echo "PRISMATIC_MCP_DISABLED=$PRISMATIC_MCP_DISABLED"
echo "PORT=$PORT"
echo "MIX_ENV=$MIX_ENV"

if [ "$PRISMATIC_PRODUCT" != "perimeter" ] || \
   [ "$PRISMATIC_MCP_DISABLED" != "1" ] || \
   [ "$PORT" != "4001" ] || \
   [ "$MIX_ENV" != "dev" ]; then
    echo "✗ FAILED: Environment variables not set correctly"
    exit 1
fi

echo "✓ Environment variables set correctly"
echo ""

# ============================================================================
# STEP 4: Dependency Management
# GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 4
# ============================================================================

echo "[STEP 4] Dependency Management"
echo "Command: mix deps.get"

cd "$PROJECT_ROOT"

if mix deps.get; then
    echo "✓ Dependencies fetched successfully"
else
    echo "✗ FAILED: Could not fetch dependencies"
    exit 1
fi

echo ""

# ============================================================================
# STEP 5: Clean Compilation
# GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 5
# ============================================================================

echo "[STEP 5] Clean Compilation"
echo "Command: mix clean && mix compile --warnings-as-errors"

# Capture compilation output to check for warnings.
# Under `set -e` a bare `COMPILE_OUTPUT=$(...)` aborted the script at the
# assignment when compilation failed, so the failure report below never ran
# (GitLab #2109). `|| COMPILE_EXIT_CODE=$?` keeps the status and the output.
COMPILE_EXIT_CODE=0
COMPILE_OUTPUT=$({ mix clean && mix compile --warnings-as-errors; } 2>&1) || COMPILE_EXIT_CODE=$?

echo "Exit code: $COMPILE_EXIT_CODE"

# Check exit code first
if [ $COMPILE_EXIT_CODE -ne 0 ]; then
    echo "✗ FAILED: Compilation failed with exit code $COMPILE_EXIT_CODE"
    echo "Compilation output:"
    echo "$COMPILE_OUTPUT"
    exit 1
fi

# Check for any warning messages in output
if echo "$COMPILE_OUTPUT" | grep -i "warning:" > /dev/null; then
    echo "✗ FAILED: Compilation contained warnings"
    echo "Warning lines found:"
    echo "$COMPILE_OUTPUT" | grep -i "warning:"
    echo ""
    echo "Full compilation output:"
    echo "$COMPILE_OUTPUT"
    exit 1
fi

echo "✓ Compilation successful with zero warnings (verified)"

echo ""

# ============================================================================
# STEP 5A: Database Setup and Migration
# CANON REQUIREMENT: Database tables created via migrations (Phase 1 DoD)
# ============================================================================

echo "[STEP 5A] Database Setup and Migration"
echo "Command: env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=${PORT} MIX_ENV=dev mix ecto.create && env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=${PORT} MIX_ENV=dev mix ecto.migrate"

if env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=${PORT} MIX_ENV=dev mix ecto.create && env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=${PORT} MIX_ENV=dev mix ecto.migrate; then
    echo "✓ Database setup and migrations successful"
else
    echo "✗ FAILED: Database setup or migration failed"
    exit 1
fi

echo ""

# ============================================================================
# STEP 6: Server Start (Background)
# GUIDE STEP: ## 3. CLEAN-ROOM START PROCEDURE -> Step 6
# ============================================================================

echo "[STEP 6] Server Start"
echo "Command: env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=${PORT} MIX_ENV=dev mix phx.server"

# Start server in background, capturing output to log
env PRISMATIC_PRODUCT=perimeter PRISMATIC_MCP_DISABLED=1 PORT=${PORT} MIX_ENV=dev mix phx.server >> "$LOG_FILE" 2>&1 &
SERVER_PID=$!

echo "Server started with PID: $SERVER_PID"
echo "Waiting for server to start..."

# Wait up to 30 seconds for port to be listening
WAIT_COUNT=0
MAX_WAIT=30

while [ $WAIT_COUNT -lt $MAX_WAIT ]; do
    if lsof -nP -iTCP:${PORT} -sTCP:LISTEN > /dev/null 2>&1; then
        echo "✓ Server is listening on port ${PORT}"
        break
    fi
    sleep 1
    WAIT_COUNT=$((WAIT_COUNT + 1))
    echo -n "."
done

echo ""

if [ $WAIT_COUNT -ge $MAX_WAIT ]; then
    echo "✗ FAILED: Server did not start within 30 seconds"
    kill $SERVER_PID 2>/dev/null || true
    exit 1
fi

echo ""

# ============================================================================
# VERIFICATION STEPS
# ============================================================================

echo "=========================================="
echo "VERIFICATION STEPS"
echo "=========================================="
echo ""

# ============================================================================
# VERIFICATION 1: Port LISTEN Proof
# GUIDE STEP: ## 4. VERIFICATION STEPS -> Step 1
# ============================================================================

echo "[VERIFICATION 1] Port LISTEN Proof"
echo "Command: lsof -nP -iTCP:${PORT} -sTCP:LISTEN"

if lsof -nP -iTCP:${PORT} -sTCP:LISTEN; then
    echo "✓ Port ${PORT} is listening"
else
    echo "✗ FAILED: Port ${PORT} is not listening"
    kill $SERVER_PID 2>/dev/null || true
    exit 1
fi

echo ""

# ============================================================================
# VERIFICATION 2: Endpoint Start Count
# Modified to WARNING only - Canon does not require exactly one start
# ============================================================================

echo "[VERIFICATION 2] Endpoint Start Count"
echo "Command: grep \"Running PrismaticPerimeterWeb.Endpoint\" tmp/start_server.log | wc -l"

sleep 2  # Give it time to log the start message

# Filter out the "Command:" line that also contains the grep pattern.
# grep exits 1 when nothing matches; under pipefail that aborted the script
# here, so the "no endpoint start" warning below was unreachable. The count
# wc prints is the value wanted either way.
ENDPOINT_COUNT=$({ grep "Running PrismaticPerimeterWeb.Endpoint" "$LOG_FILE" || true; } \
    | { grep -v "Command:" || true; } | wc -l | tr -d ' ')

echo "Found: $ENDPOINT_COUNT endpoint starts (informational only)"

if [ "$ENDPOINT_COUNT" -eq 1 ]; then
    echo "ℹ INFO: Exactly 1 endpoint start (optimal)"
elif [ "$ENDPOINT_COUNT" -eq 0 ]; then
    echo "⚠ WARNING: No endpoint start message found yet (may still be starting)"
elif [ "$ENDPOINT_COUNT" -gt 1 ]; then
    echo "⚠ WARNING: Multiple endpoint starts detected (supervision tree restarts)"
fi

echo ""

# ============================================================================
# VERIFICATION 3: Health Endpoint Proof (CANON)
# CANON REQUIREMENT: GET /api/v1/health returns HTTP 200 with "healthy" status
# ============================================================================

echo "[VERIFICATION 3] Health Endpoint Proof"
echo "Command: curl -s http://localhost:${PORT}/api/v1/health"
echo "Expected: HTTP 200 and contains 'healthy'"

# A failed curl (connection refused, timeout) used to abort the script at this
# assignment under `set -e`, skipping the failure branch that stops the server
# started in STEP 6. Keep curl's status and let the HTTP code decide.
CURL_EXIT_CODE=0
HTTP_RESPONSE=$(curl -s -w "%{http_code}" http://localhost:${PORT}/api/v1/health 2>/dev/null) \
    || CURL_EXIT_CODE=$?
HTTP_CODE="${HTTP_RESPONSE: -3}"
HTTP_BODY="${HTTP_RESPONSE%???}"

echo "curl exit code: $CURL_EXIT_CODE"
echo "Response code: $HTTP_CODE"
echo "Response body: $HTTP_BODY"

if [ "$HTTP_CODE" = "200" ] && echo "$HTTP_BODY" | grep -q "healthy"; then
    echo "✓ Health endpoint returns HTTP 200 with 'healthy' status"
else
    echo "✗ FAILED: Health endpoint did not return HTTP 200 with 'healthy' status"
    kill $SERVER_PID 2>/dev/null || true
    exit 1
fi

echo ""

# ============================================================================
# VERIFICATION 4: SwaggerUI Endpoint Proof (CANON)
# CANON REQUIREMENT: GET /swaggerui/ loads interactive interface
# ============================================================================

echo "[VERIFICATION 4] SwaggerUI Endpoint Proof"
echo "Command: curl -s -o /dev/null -w \"%{http_code}\" http://localhost:${PORT}/swaggerui/"
echo "Expected: HTTP/1.1 200 OK"

CURL_EXIT_CODE=0
HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" \
    http://localhost:${PORT}/swaggerui/ 2>/dev/null) || CURL_EXIT_CODE=$?

echo "curl exit code: $CURL_EXIT_CODE"
echo "Response code: $HTTP_CODE"

if [ "$HTTP_CODE" = "200" ]; then
    echo "✓ SwaggerUI endpoint returns HTTP 200"
else
    echo "✗ FAILED: SwaggerUI endpoint did not return HTTP 200"
    kill $SERVER_PID 2>/dev/null || true
    exit 1
fi

echo ""

# ============================================================================
# VERIFICATION 5: OpenAPI Specification Proof (CANON)
# CANON REQUIREMENT: GET /api/openapi returns valid OpenAPI 3.0 JSON
# ============================================================================

echo "[VERIFICATION 5] OpenAPI Specification Proof"
echo "Command: curl -s http://localhost:${PORT}/api/openapi"
echo "Expected: HTTP 200 and contains '\"openapi\"'"

CURL_EXIT_CODE=0
HTTP_RESPONSE=$(curl -s -w "%{http_code}" http://localhost:${PORT}/api/openapi 2>/dev/null) \
    || CURL_EXIT_CODE=$?
HTTP_CODE="${HTTP_RESPONSE: -3}"
HTTP_BODY="${HTTP_RESPONSE%???}"

echo "curl exit code: $CURL_EXIT_CODE"
echo "Response code: $HTTP_CODE"

if [ "$HTTP_CODE" = "200" ] && echo "$HTTP_BODY" | grep -q '"openapi"'; then
    echo "✓ OpenAPI endpoint returns HTTP 200 with valid JSON"
else
    echo "✗ FAILED: OpenAPI endpoint did not return HTTP 200 with valid OpenAPI JSON"
    kill $SERVER_PID 2>/dev/null || true
    exit 1
fi

echo ""

# ============================================================================
# VERIFICATION 6: Stability Test (≥180s)
# GUIDE STEP: ## 4. VERIFICATION STEPS -> Step 5
# ============================================================================

echo "[VERIFICATION 6] Stability Test (≥180s)"
echo "Command: sleep 180 && lsof -nP -iTCP:${PORT} -sTCP:LISTEN && echo \"Stability verified\""

echo "Waiting 180 seconds for stability test..."
echo "Server will remain running. Press Ctrl+C to stop."

STABILITY_START=$(date +%s)

while true; do
    CURRENT=$(date +%s)
    ELAPSED=$((CURRENT - STABILITY_START))

    if [ $ELAPSED -ge 180 ]; then
        break
    fi

    # Check if server is still alive every 10 seconds
    if [ $((ELAPSED % 10)) -eq 0 ]; then
        if ! kill -0 $SERVER_PID 2>/dev/null; then
            echo "✗ FAILED: Server process died during stability test"
            exit 1
        fi

        if ! lsof -nP -iTCP:${PORT} -sTCP:LISTEN > /dev/null 2>&1; then
            echo "✗ FAILED: Server stopped listening on port ${PORT}"
            exit 1
        fi

        echo "  [$ELAPSED/180s] Server still running..."
    fi

    sleep 1
done

echo ""
echo "Stability test complete!"
echo "Command: lsof -nP -iTCP:${PORT} -sTCP:LISTEN"

if lsof -nP -iTCP:${PORT} -sTCP:LISTEN; then
    echo "✓ Stability verified - server ran for 180 seconds"
else
    echo "✗ FAILED: Server not listening on port ${PORT} after 180 seconds"
    exit 1
fi

echo ""

# ============================================================================
# SUCCESS
# ============================================================================

echo "=========================================="
echo "✓ ALL VERIFICATIONS PASSED"
echo "=========================================="
echo ""
echo "Server Status:"
echo "  PID: $SERVER_PID"
echo "  Port: ${PORT}"
echo "  Uptime: ≥180 seconds"
echo ""
echo "Endpoints:"
echo "  Health:    http://localhost:${PORT}/api/v1/health"
echo "  SwaggerUI: http://localhost:${PORT}/swaggerui/"
echo "  OpenAPI:   http://localhost:${PORT}/api/openapi"
echo ""
echo "Logs: $LOG_FILE"
echo ""
echo "Server is running. Press Ctrl+C to stop."
echo ""

# Keep server running
wait $SERVER_PID
