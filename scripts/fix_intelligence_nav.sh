#!/bin/bash
set -euo pipefail
# Intelligence Navigation Fix Script
# This script fixes crashing Intelligence dropdown navigation items

set -Eeuo pipefail

echo "🏹 ARCHER SUPREME - Intelligence Navigation Fix"
echo "=============================================="
echo ""

# Colors for output
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# Step 1: Check prerequisites
echo -e "${YELLOW}Step 1: Checking prerequisites...${NC}"
if ! command -v psql &> /dev/null; then
    echo -e "${RED}ERROR: PostgreSQL client not found. Please install PostgreSQL.${NC}"
    exit 1
fi

if ! command -v mix &> /dev/null; then
    echo -e "${RED}ERROR: Elixir/Mix not found. Please install Elixir.${NC}"
    exit 1
fi

echo -e "${GREEN}✓ Prerequisites OK${NC}"
echo ""

# Step 2: Clean and recompile
echo -e "${YELLOW}Step 2: Cleaning and recompiling...${NC}"
mix clean --deps
mix deps.get
echo -e "${GREEN}✓ Dependencies updated${NC}"
echo ""

# Step 3: Compile specific problem modules
echo -e "${YELLOW}Step 3: Compiling problem modules...${NC}"
env MIX_ENV=dev mix compile --force \
    apps/prismatic_web/lib/prismatic_web/live/investigations_dashboard_live.ex \
    apps/prismatic_web/lib/prismatic_web/live/due_diligence_live.ex \
    apps/prismatic_web/lib/prismatic_web/live/osint_live.ex \
    apps/prismatic_web/lib/prismatic_web/live/osint_analyze_live.ex \
    apps/prismatic_web/lib/prismatic_web/live/osint_graph_live.ex \
    apps/prismatic_web/lib/prismatic_web/live/eu_osint_providers_live.ex
echo -e "${GREEN}✓ Modules compiled${NC}"
echo ""

# Step 4: Check database
echo -e "${YELLOW}Step 4: Checking database...${NC}"
if psql -U postgres -lqt | cut -d \| -f 1 | grep -qw prismatic_web_dev; then
    echo -e "${GREEN}✓ Database exists${NC}"
else
    echo -e "${YELLOW}! Database not found, creating...${NC}"
    env MIX_ENV=dev mix ecto.create
fi
echo ""

# Step 5: Run migrations
echo -e "${YELLOW}Step 5: Running database migrations...${NC}"
env MIX_ENV=dev mix ecto.migrate 2>&1 | tail -10
echo -e "${GREEN}✓ Migrations completed${NC}"
echo ""

# Step 6: Check tables exist
echo -e "${YELLOW}Step 6: Verifying database tables...${NC}"
TABLES=$(psql -U postgres -d prismatic_web_dev -t -c "SELECT tablename FROM pg_tables WHERE schemaname='public' ORDER BY tablename;" 2>&1 | grep -E "investigations|osint" | wc -l)

if [ "$TABLES" -gt 0 ]; then
    echo -e "${GREEN}✓ Required tables exist (found $TABLES related tables)${NC}"
else
    echo -e "${YELLOW}! No tables found, running setup...${NC}"
    env MIX_ENV=dev mix ecto.setup
fi
echo ""

# Step 7: Test routes
echo -e "${YELLOW}Step 7: Testing navigation routes...${NC}"

# First, start the server in background
echo "Starting Phoenix server..."
env MIX_ENV=dev mix phx.server &
PHOENIX_PID=$!

# Wait for server to start
echo "Waiting for server to start..."
sleep 10

# Test routes
ROUTES=(
    "http://localhost:4000/investigations"
    "http://localhost:4000/dd"
    "http://localhost:4000/osint"
    "http://localhost:4000/osint/analyze"
    "http://localhost:4000/osint/graph"
    "http://localhost:4000/osint/eu/providers"
)

FAILED_ROUTES=()

for route in "${ROUTES[@]}"; do
    echo -n "Testing $route ... "
    RESPONSE=$(curl -s -o /dev/null -w "%{http_code}" "$route" --max-time 5 2>&1 || echo "ERROR")

    if [ "$RESPONSE" = "200" ] || [ "$RESPONSE" = "302" ]; then
        echo -e "${GREEN}✓ OK ($RESPONSE)${NC}"
    else
        echo -e "${RED}✗ FAILED ($RESPONSE)${NC}"
        FAILED_ROUTES+=("$route")
    fi
done

# Stop server
echo ""
echo "Stopping test server..."
kill $PHOENIX_PID 2>/dev/null || true
wait $PHOENIX_PID 2>/dev/null || true

echo ""
echo "=============================================="

if [ ${#FAILED_ROUTES[@]} -eq 0 ]; then
    echo -e "${GREEN}🎉 SUCCESS! All Intelligence navigation routes are working!${NC}"
    echo ""
    echo "You can now start your server with:"
    echo "  mix phx.server"
    exit 0
else
    echo -e "${RED}⚠️  Some routes are still failing:${NC}"
    for route in "${FAILED_ROUTES[@]}"; do
        echo -e "${RED}  - $route${NC}"
    done
    echo ""
    echo "Please check:"
    echo "  1. Database is running: pg_isready"
    echo "  2. Migrations are current: mix ecto.migrations"
    echo "  3. Server logs for errors: tail -f log/dev.log"
    echo ""
    echo "For more information, see: INTELLIGENCE_NAV_FIX.md"
    exit 1
fi
