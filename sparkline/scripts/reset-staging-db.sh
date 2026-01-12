#!/bin/bash

# Script to reset and migrate the staging database
# This handles the case where migrations are out of order or corrupted

set -euo pipefail

echo "Resetting Sparkline staging database..."

# Connect via psql proxy
echo "Setting up database proxy..."
flyctl proxy 5433:5432 --app sparkline-staging-db &
PROXY_PID=$!
sleep 3

# Get database credentials from the DATABASE_URL
DB_URL=$(flyctl ssh console --app sparkline-staging --command "printenv DATABASE_URL" 2>/dev/null | grep postgres)

if [ -z "$DB_URL" ]; then
    echo "Error: Could not get DATABASE_URL from staging app"
    kill $PROXY_PID 2>/dev/null
    exit 1
fi

# Parse the URL
DB_NAME=$(echo $DB_URL | sed -n 's/.*\/\([^?]*\).*/\1/p')
DB_USER=$(echo $DB_URL | sed -n 's/.*\/\/\([^:]*\):.*/\1/p')
DB_PASS=$(echo $DB_URL | sed -n 's/.*:\/\/[^:]*:\([^@]*\)@.*/\1/p')

echo "Database: $DB_NAME"
echo "User: $DB_USER"

# Reset the database schema
echo "Dropping and recreating schema..."
PGPASSWORD=$DB_PASS psql -h localhost -p 5433 -U $DB_USER -d $DB_NAME << EOF
-- Drop all tables
DROP SCHEMA IF EXISTS public CASCADE;
CREATE SCHEMA public;
GRANT ALL ON SCHEMA public TO $DB_USER;
GRANT ALL ON SCHEMA public TO public;

-- Ensure schema_migrations table doesn't exist
DROP TABLE IF EXISTS schema_migrations CASCADE;
EOF

echo "Schema reset complete."

# Kill the proxy
kill $PROXY_PID 2>/dev/null

# Now run migrations
echo "Running migrations..."
flyctl ssh console --app sparkline-staging \
    --command "/app/bin/sparkline eval 'Sparkline.Release.migrate()'"

echo "✅ Staging database reset and migrated successfully!"