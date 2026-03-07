#!/usr/bin/env bash
set -euo pipefail
set -Eeuo pipefail

echo "🔷 Starting Prismatic Perimeter Standalone..."

# Kill existing processes
pkill -9 -f "mix.*perimeter" 2>/dev/null || true
sleep 2

# Navigate to perimeter directory
cd "$(dirname "$0")/../apps/prismatic_perimeter"

# Start Perimeter
echo "Starting on http://localhost:4001"
echo "Swagger UI: http://localhost:4001/api/perimeter/docs"
echo ""

MIX_ENV=dev iex -S mix
