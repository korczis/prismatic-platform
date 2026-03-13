#!/usr/bin/env bash
set -euo pipefail
# HOTEL SQUAD: Ultra-fast development server startup
# Optimized for <2s hot reload performance

export MIX_ENV=dev
export PHX_SERVER=true

# Performance environment variables
export ERL_MAX_PORTS=32768
export ERL_MAX_ETS_TABLES=32768
export ELIXIR_ERL_OPTIONS="+pc unicode +K true +A 64"

# Asset compilation optimization
export ESBUILD_WATCH_MODE=true
export TAILWIND_WATCH_MODE=true

echo "🚀 Starting optimized development server..."
echo "Target: <2s hot reload performance"
echo

# Pre-compile assets for faster startup
mix assets.build --quiet &
ASSETS_PID=$!

# Start development server with optimizations
exec mix phx.server
