#!/bin/bash
set -e

# Generate a secure password
DB_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)
echo "Generated password for sparkline user"

# Construct the DATABASE_URL
# Format: postgres://user:password@host:port/database
DATABASE_URL="postgres://sparkline:${DB_PASSWORD}@sparkline-db.internal:5432/sparkline?sslmode=disable"

echo "Setting DATABASE_URL secret in Fly..."
flyctl secrets set "DATABASE_URL=${DATABASE_URL}" -a sparkline --stage

echo "Updating sparkline user password in PostgreSQL..."
# Use flyctl ssh to connect to postgres and update the password
flyctl ssh console -a sparkline-db -C "psql -U postgres -h localhost -p 5433 -c \"ALTER USER sparkline WITH PASSWORD '${DB_PASSWORD}';\""

echo ""
echo "=== DATABASE SETUP COMPLETE ==="
echo "DATABASE_URL has been set as a Fly.io secret"
echo "sparkline user password has been updated in PostgreSQL"
echo ""
echo "Now deploy the changes with: flyctl deploy -a sparkline --no-cache"
