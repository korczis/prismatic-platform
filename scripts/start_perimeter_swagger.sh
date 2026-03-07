#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

echo "🚀 Spouštím Prismatic Perimeter Swagger UI..."
echo ""

# Kill any existing Phoenix processes
echo "🧹 Ukončuji existující procesy..."
pkill -9 -f "beam.smp" 2>/dev/null || true
pkill -9 -f "mix phx.server" 2>/dev/null || true
sleep 2

echo "✓ Procesy ukončeny"
echo ""

# Navigate to project root
cd "$(dirname "$0")/.."

echo "📦 Kompiluji projekt..."
mix compile 2>&1 | grep -E "(Compiling|Generated|warning:)" || true
echo "✓ Projekt zkompilován"
echo ""

echo "🌐 Spouštím Phoenix server..."
echo ""
echo "Čekám na spuštění serveru (může to trvat 30-60 sekund)..."
echo ""

# Start server in background
MIX_ENV=dev PORT=4000 mix phx.server > /tmp/phoenix_server.log 2>&1 &
SERVER_PID=$!

echo "  Server PID: $SERVER_PID"
echo "  Log: tail -f /tmp/phoenix_server.log"
echo ""

# Wait for server to be ready
MAX_WAIT=60
WAITED=0

while [ $WAITED -lt $MAX_WAIT ]; do
    if curl -s http://localhost:4000/api/perimeter/health > /dev/null 2>&1; then
        echo ""
        echo "✅ Server je připravený!"
        break
    fi

    printf "."
    sleep 1
    WAITED=$((WAITED + 1))
done

if [ $WAITED -ge $MAX_WAIT ]; then
    echo ""
    echo "❌ Server se nepodařilo spustit do $MAX_WAIT sekund"
    echo "   Zkontroluj log: tail -f /tmp/phoenix_server.log"
    exit 1
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "🎉 SWAGGER UI JE PŘIPRAVENÉ!"
echo ""
echo "📖 Otevři v prohlížeči:"
echo ""
echo "   http://localhost:4000/api/perimeter/docs"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "🔧 Další možnosti:"
echo ""
echo "   • OpenAPI JSON:"
echo "     http://localhost:4000/api/perimeter/openapi.json"
echo ""
echo "   • Health check:"
echo "     curl http://localhost:4000/api/perimeter/health"
echo ""
echo "   • Server log:"
echo "     tail -f /tmp/phoenix_server.log"
echo ""
echo "   • Zastavit server:"
echo "     kill $SERVER_PID"
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "💡 TIP: Pro testování API použij autorizaci s API klíčem:"
echo "     X-API-Key: demo-api-key-for-testing"
echo ""

# Keep script running
echo "Stiskni Ctrl+C pro zastavení serveru..."
wait $SERVER_PID
