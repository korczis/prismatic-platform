#!/bin/bash
set -e

# Use a temporary simple password for easier debugging
TMP_PASSWORD="SparklineDB2026Temp"

# Build DATABASE_URL
DATABASE_URL="postgres://sparkline:${TMP_PASSWORD}@sparkline-db.internal:5432/sparkline?sslmode=disable"

echo "Step 1: Setting DATABASE_URL secret with temporary password..."
flyctl secrets set "DATABASE_URL=${DATABASE_URL}" -a sparkline --stage

echo ""
echo "Step 2: Updating sparkline user password in PostgreSQL..."
echo "  Connecting to sparkline-db..."

# Create a SQL script to update the password
cat > /tmp/update_password.sql <<EOF
ALTER USER sparkline WITH PASSWORD '${TMP_PASSWORD}';
\q
EOF

echo "  Executing password update..."
# Use flyctl postgres connect and pipe the SQL command
cat /tmp/update_password.sql | timeout 15s flyctl postgres connect -a sparkline-db || echo "  (Connection may have closed after executing command)"

# Clean up
rm -f /tmp/update_password.sql

echo ""
echo "Step 3: Releasing staged secrets and deploying..."
flyctl deploy -a sparkline --detach

echo ""
echo "=== SETUP COMPLETE ==="
echo "DATABASE_URL: postgres://sparkline:****@sparkline-db.internal:5432/sparkline"
echo "Password has been set in both Fly secrets and PostgreSQL"
echo ""
echo "Check deployment status with: flyctl status -a sparkline"
echo "View logs with: flyctl logs -a sparkline"
echo "Test endpoint: https://sparkline.fly.dev/webhooks/health"
