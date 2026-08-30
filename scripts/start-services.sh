#!/usr/bin/env bash
set -euo pipefail
# Start all required services for Prismatic Platform development

set -Eeuo pipefail

echo "🚀 Starting Prismatic Platform services..."

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh" 2>/dev/null || true

# Check if Docker is available
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not installed."
    echo "Install: brew install colima docker docker-compose"
    exit 1
fi

# Ensure the Colima backend is up before touching docker-compose
if command -v ensure_colima &> /dev/null; then
    ensure_colima || echo "⚠️  Continuing without confirmed Colima state — docker-compose may fail."
elif ! docker info &> /dev/null 2>&1; then
    echo "⚠️  Docker daemon not reachable."
    if command -v colima &> /dev/null; then
        echo "   Start it: colima start"
    fi
fi

# Determine docker-compose command
if command -v docker-compose &> /dev/null; then
    DOCKER_COMPOSE="docker-compose"
elif docker compose version &> /dev/null 2>&1; then
    DOCKER_COMPOSE="docker compose"
else
    echo "❌ Docker Compose is not available."
    exit 1
fi

echo "Using: $DOCKER_COMPOSE"

# Start core services
echo "📦 Starting core services (PostgreSQL, Redis, Meilisearch)..."
$DOCKER_COMPOSE up -d postgres redis meilisearch

# Wait for services to be healthy
echo "⏳ Waiting for services to be healthy..."
sleep 5

# Check service health
echo "🏥 Checking service health..."

# Check PostgreSQL
if docker ps | grep -q "prismatic.*postgres.*Up"; then
    echo "  ✅ PostgreSQL is running"
else
    echo "  ⚠️  PostgreSQL may not be healthy"
fi

# Check Redis
if docker ps | grep -q "redis.*Up"; then
    echo "  ✅ Redis is running"
else
    echo "  ⚠️  Redis may not be healthy"
fi

# Check Meilisearch
if docker ps | grep -q "meilisearch.*Up"; then
    echo "  ✅ Meilisearch is running"
else
    echo "  ⚠️  Meilisearch may not be healthy"
fi

echo ""
echo "✅ Core services started!"
echo ""
echo "Service URLs:"
echo "  PostgreSQL:   localhost:5432"
echo "  Redis:        localhost:6379"
echo "  Meilisearch:  http://localhost:7700"
echo ""
echo "Optional services available:"
echo "  Start all:      $DOCKER_COMPOSE up -d"
echo "  Start KuzuDB:   $DOCKER_COMPOSE up -d kuzudb"
echo "  Start Livebook: $DOCKER_COMPOSE up -d livebook"
echo "  Start monitoring: $DOCKER_COMPOSE up -d grafana prometheus jaeger"
echo ""
echo "To stop services:"
echo "  $DOCKER_COMPOSE down"
