#!/usr/bin/env bash
# Start PostgreSQL database for Prismatic Perimeter development
# Authority: ARCHER SUPREME - LOCAL DB BASELINE ESTABLISHMENT

set -euo pipefail

echo "==========================================="
echo "PRISMATIC PERIMETER - DATABASE STARTUP"
echo "==========================================="
echo "Started at: $(date)"
echo

# Check if docker is available
if ! command -v docker &> /dev/null; then
    echo "❌ FATAL: Docker is required but not installed"
    echo "   Install: brew install colima docker docker-compose"
    exit 1
fi

# Check if docker-compose is available
if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null 2>&1; then
    echo "❌ FATAL: docker-compose is required but not installed"
    echo "   Install: brew install docker-compose"
    exit 1
fi

# Check if the Docker daemon (Colima backend) is actually reachable
if ! docker info &> /dev/null 2>&1; then
    echo "❌ FATAL: Docker daemon not reachable"
    if command -v colima &> /dev/null; then
        echo "   Start it: colima start"
    else
        echo "   Install + start: brew install colima docker docker-compose && colima start"
    fi
    exit 1
fi

echo "[STEP 1] Starting PostgreSQL container"
echo "Command: docker-compose up -d postgres"
docker-compose up -d postgres

echo
echo "[STEP 2] Waiting for PostgreSQL to be ready"
echo "Command: docker-compose exec postgres pg_isready -U prismatic -d prismatic_perimeter_dev"

# Wait up to 30 seconds for postgres to be ready
for i in {1..30}; do
    if docker-compose exec postgres pg_isready -U prismatic -d prismatic_perimeter_dev &>/dev/null; then
        echo "✓ PostgreSQL is ready after ${i} seconds"
        break
    fi

    if [ $i -eq 30 ]; then
        echo "❌ FATAL: PostgreSQL failed to start within 30 seconds"
        echo "   Check container logs: docker-compose logs postgres"
        exit 1
    fi

    echo "  Waiting for PostgreSQL... (${i}/30)"
    sleep 1
done

echo
echo "[STEP 3] Testing database connection"
export DATABASE_URL="postgresql://prismatic:local_dev_password@localhost:5432/prismatic_perimeter_dev"
echo "Command: psql \$DATABASE_URL -c \"SELECT 1;\""

if psql "$DATABASE_URL" -c "SELECT 1;" &>/dev/null; then
    echo "✓ Database connection successful"
else
    echo "❌ FATAL: Database connection failed"
    echo "   DATABASE_URL: $DATABASE_URL"
    echo "   Check if psql is installed: brew install postgresql"
    exit 1
fi

echo
echo "[STEP 4] Display connection info"
echo "✓ PostgreSQL container: perimeter_postgres"
echo "✓ Database: prismatic_perimeter_dev"
echo "✓ Username: prismatic"
echo "✓ Port: 5432 (localhost)"
echo "✓ DATABASE_URL: $DATABASE_URL"

echo
echo "==========================================="
echo "DATABASE STARTUP: SUCCESS"
echo "==========================================="
echo "✅ PostgreSQL running and accessible"
echo "📝 Load environment: source .env.development"
echo "🔗 Connect manually: psql \$DATABASE_URL"
echo "🛑 Stop database: docker-compose down"
echo "📅 Completed at: $(date)"

exit 0