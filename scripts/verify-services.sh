#!/usr/bin/env bash
set -euo pipefail
# Verify all required services are running for Prismatic Platform

set -Eeuo pipefail

echo "🔍 Verifying Prismatic Platform services..."
echo ""

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track overall status
ALL_OK=true

# Function to check service
check_service() {
    local service_name=$1
    local check_command=$2
    local port=$3

    echo -n "Checking $service_name (port $port)... "

    if eval "$check_command" > /dev/null 2>&1; then
        echo -e "${GREEN}✅ RUNNING${NC}"
        return 0
    else
        echo -e "${RED}❌ NOT RUNNING${NC}"
        ALL_OK=false
        return 1
    fi
}

echo "Core Services:"
echo "=============="

# PostgreSQL
check_service "PostgreSQL" \
    "nc -z localhost 5432 || docker ps | grep -q postgres" \
    "5432"

# Redis
check_service "Redis" \
    "nc -z localhost 6379 || docker ps | grep -q redis" \
    "6379"

# Meilisearch
check_service "Meilisearch" \
    "curl -sf http://localhost:7700/health || docker ps | grep -q meilisearch" \
    "7700"

echo ""
echo "Optional Services:"
echo "=================="

# KuzuDB
if nc -z localhost 8000 2>/dev/null || docker ps | grep -q kuzu; then
    echo -e "KuzuDB (port 8000)... ${GREEN}✅ RUNNING${NC}"
else
    echo -e "KuzuDB (port 8000)... ${YELLOW}⏸️  NOT RUNNING (optional)${NC}"
fi

# Livebook
if nc -z localhost 8080 2>/dev/null || docker ps | grep -q livebook; then
    echo -e "Livebook (port 8080)... ${GREEN}✅ RUNNING${NC}"
else
    echo -e "Livebook (port 8080)... ${YELLOW}⏸️  NOT RUNNING (optional)${NC}"
fi

# Grafana
if nc -z localhost 3000 2>/dev/null || docker ps | grep -q grafana; then
    echo -e "Grafana (port 3000)... ${GREEN}✅ RUNNING${NC}"
else
    echo -e "Grafana (port 3000)... ${YELLOW}⏸️  NOT RUNNING (optional)${NC}"
fi

# Prometheus
if nc -z localhost 9090 2>/dev/null || docker ps | grep -q prometheus; then
    echo -e "Prometheus (port 9090)... ${GREEN}✅ RUNNING${NC}"
else
    echo -e "Prometheus (port 9090)... ${YELLOW}⏸️  NOT RUNNING (optional)${NC}"
fi

# Jaeger
if nc -z localhost 16686 2>/dev/null || docker ps | grep -q jaeger; then
    echo -e "Jaeger (port 16686)... ${GREEN}✅ RUNNING${NC}"
else
    echo -e "Jaeger (port 16686)... ${YELLOW}⏸️  NOT RUNNING (optional)${NC}"
fi

echo ""
echo "Service Details:"
echo "================"

# PostgreSQL details
if nc -z localhost 5432 2>/dev/null; then
    echo "PostgreSQL:"
    echo "  Host: localhost"
    echo "  Port: 5432"
    echo "  Database: prismatic_dev"
    echo "  User: prismatic"
    echo "  URL: postgres://prismatic:prismatic@localhost:5432/prismatic_dev"
fi

# Redis details
if nc -z localhost 6379 2>/dev/null; then
    echo "Redis:"
    echo "  Host: localhost"
    echo "  Port: 6379"
    echo "  URL: redis://localhost:6379/0"
fi

# Meilisearch details
if curl -sf http://localhost:7700/health > /dev/null 2>&1; then
    echo "Meilisearch:"
    echo "  Host: localhost"
    echo "  Port: 7700"
    echo "  URL: http://localhost:7700"
    echo "  Master Key: Check docker-compose.yml"
fi

echo ""
echo "Quick Start Commands:"
echo "===================="
if command -v colima &>/dev/null && ! colima status &>/dev/null 2>&1; then
    echo "Colima (Docker backend) not running:"
    echo "  colima start"
    echo ""
fi
echo "Start core services:"
echo "  docker-compose up -d postgres redis meilisearch"
echo ""
echo "Start all services:"
echo "  docker-compose up -d"
echo ""
echo "Stop all services:"
echo "  docker-compose down"
echo ""
echo "View logs:"
echo "  docker-compose logs -f [service-name]"
echo ""

if [ "$ALL_OK" = true ]; then
    echo -e "${GREEN}✅ All core services are running!${NC}"
    exit 0
else
    echo -e "${RED}❌ Some core services are not running. Start them with:${NC}"
    echo "  ./scripts/start-services.sh"
    echo "  OR"
    echo "  docker-compose up -d postgres redis meilisearch"
    exit 1
fi
