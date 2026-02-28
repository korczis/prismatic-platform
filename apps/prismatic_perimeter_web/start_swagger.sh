#!/usr/bin/env bash
# Standalone Swagger UI server for Prismatic Perimeter
# NO business logic, NO database, NO external dependencies
# Perfect for API documentation and testing

set -e

echo "🚀 Starting Prismatic Perimeter - Swagger UI Mode"
echo "=================================================="
echo ""
echo "Mode: STANDALONE (Swagger UI only)"
echo "Port: 4001"
echo ""

cd "$(dirname "$0")"

# Export standalone mode
export STANDALONE=true
export MIX_ENV=dev

echo "📦 Installing minimal dependencies..."
mix deps.get --only prod

echo ""
echo "🔨 Compiling (minimal dependencies)..."
mix compile

echo ""
echo "🌐 Starting Phoenix server..."
echo ""
echo "📖 Swagger UI will be available at:"
echo "   http://localhost:4001/api/perimeter/swagger"
echo ""
echo "🏥 Health check:"
echo "   http://localhost:4001/health"
echo ""
echo "📄 OpenAPI spec:"
echo "   http://localhost:4001/api/perimeter/openapi.json"
echo ""
echo "Press Ctrl+C to stop the server"
echo "=================================================="
echo ""

iex -S mix phx.server
