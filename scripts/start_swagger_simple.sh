#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

echo "🚀 Starting Swagger UI (SIMPLE MODE)..."

# Kill all existing processes
echo "🧹 Cleaning up..."
killall -9 beam.smp 2>/dev/null || true
killall -9 erl 2>/dev/null || true
killall -9 epmd 2>/dev/null || true
pkill -9 -f "mix phx" 2>/dev/null || true
sleep 3
echo "✓ Cleanup complete"

# Navigate to project root
cd "$(dirname "$0")/.."

# Start server with minimal configuration
echo "🌐 Starting Phoenix server..."
MIX_ENV=dev PORT=4000 elixir --erl "+K true" -S mix phx.server > /tmp/swagger_server.log 2>&1 &
SERVER_PID=$!

echo "  Server PID: $SERVER_PID"
echo "  Log: tail -f /tmp/swagger_server.log"
echo ""

# Wait for server
echo "⏳ Waiting for server to start (max 60 seconds)..."
MAX_WAIT=60
WAITED=0

while [ $WAITED -lt $MAX_WAIT ]; do
    if curl -s http://localhost:4000/api/perimeter/health > /dev/null 2>&1; then
        echo ""
        echo "✅ Server is ready!"
        break
    fi

    printf "."
    sleep 1
    WAITED=$((WAITED + 1))
done

if [ $WAITED -ge $MAX_WAIT ]; then
    echo ""
    echo "❌ Server failed to start in $MAX_WAIT seconds"
    echo "   Check log: tail -f /tmp/swagger_server.log"
    exit 1
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "🎉 SWAGGER UI IS READY!"
echo ""
echo "📖 Open in browser:"
echo ""
echo "   http://localhost:4000/api/perimeter/docs"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "🔧 Commands:"
echo ""
echo "   • View logs:  tail -f /tmp/swagger_server.log"
echo "   • Stop:       kill $SERVER_PID"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Keep running
echo "Press Ctrl+C to stop server..."
wait $SERVER_PID
