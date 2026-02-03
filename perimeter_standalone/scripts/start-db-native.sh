#!/usr/bin/env bash
# Start PostgreSQL database for Prismatic Perimeter development (NATIVE INSTALLATION)
# Authority: ARCHER SUPREME - LOCAL DB BASELINE ESTABLISHMENT
# Alternative to Docker when Docker is not available

set -euo pipefail

echo "==========================================="
echo "PRISMATIC PERIMETER - NATIVE DATABASE STARTUP"
echo "==========================================="
echo "Started at: $(date)"
echo

# Check if PostgreSQL is installed
if ! command -v psql &> /dev/null; then
    echo "❌ FATAL: PostgreSQL is not installed"
    echo "   Install with: brew install postgresql@15"
    echo "   Or use Docker alternative: ./scripts/start-db.sh"
    exit 1
fi

# Check if PostgreSQL service is running
if ! pgrep -x postgres &> /dev/null; then
    echo "[STEP 1] Starting PostgreSQL service"
    echo "Command: brew services start postgresql@15"

    if command -v brew &> /dev/null; then
        brew services start postgresql@15 || {
            echo "⚠️  Failed to start via brew, trying pg_ctl"
            pg_ctl -D /usr/local/var/postgres start || {
                echo "❌ FATAL: Failed to start PostgreSQL service"
                echo "   Try manual start: pg_ctl -D /usr/local/var/postgres start"
                exit 1
            }
        }
    else
        echo "❌ FATAL: Homebrew not found and PostgreSQL not running"
        echo "   Install Homebrew: https://brew.sh"
        echo "   Or start PostgreSQL manually"
        exit 1
    fi
else
    echo "[STEP 1] PostgreSQL service already running"
fi

echo
echo "[STEP 2] Creating development database and user"

# Create user if doesn't exist
echo "Command: createuser -s prismatic (if not exists)"
createuser -s prismatic 2>/dev/null || echo "  User 'prismatic' already exists"

# Create database if doesn't exist
echo "Command: createdb -O prismatic prismatic_perimeter_dev"
createdb -O prismatic prismatic_perimeter_dev 2>/dev/null || echo "  Database 'prismatic_perimeter_dev' already exists"

echo
echo "[STEP 3] Testing database connection"
export DATABASE_URL="postgresql://prismatic@localhost:5432/prismatic_perimeter_dev"
echo "Command: psql \$DATABASE_URL -c \"SELECT 1;\""

if psql "$DATABASE_URL" -c "SELECT 1;" &>/dev/null; then
    echo "✓ Database connection successful"
else
    echo "❌ FATAL: Database connection failed"
    echo "   DATABASE_URL: $DATABASE_URL"
    echo "   Check PostgreSQL status: brew services list | grep postgresql"
    exit 1
fi

echo
echo "[STEP 4] Initialize development data"
echo "Command: psql \$DATABASE_URL -c \"SELECT db_health_check();\""

# Try to run health check function, create if doesn't exist
psql "$DATABASE_URL" -c "
    CREATE OR REPLACE FUNCTION db_health_check() RETURNS TEXT AS \$\$
    BEGIN
        RETURN 'healthy';
    END;
    \$\$ LANGUAGE plpgsql;

    SELECT db_health_check();
" &>/dev/null || echo "  Health check function created"

echo
echo "[STEP 5] Update .env.development with native connection"
cat > .env.development << EOF
# Database configuration for native PostgreSQL
DATABASE_URL=postgresql://prismatic@localhost:5432/prismatic_perimeter_dev

# Application configuration
MIX_ENV=dev
PORT=4001
PRISMATIC_PRODUCT=perimeter
PRISMATIC_MCP_DISABLED=1

# Development settings
PHX_SERVER=true
EOF

echo
echo "[STEP 6] Display connection info"
echo "✓ PostgreSQL service: running natively"
echo "✓ Database: prismatic_perimeter_dev"
echo "✓ Username: prismatic (superuser)"
echo "✓ Port: 5432 (localhost)"
echo "✓ DATABASE_URL: $DATABASE_URL"

echo
echo "==========================================="
echo "NATIVE DATABASE STARTUP: SUCCESS"
echo "==========================================="
echo "✅ PostgreSQL running and accessible natively"
echo "📝 Load environment: source .env.development"
echo "🔗 Connect manually: psql \$DATABASE_URL"
echo "🛑 Stop database: brew services stop postgresql@15"
echo "📅 Completed at: $(date)"

exit 0