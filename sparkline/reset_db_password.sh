#!/bin/bash
set -e

# Generate secure random password
SPARKLINE_DB_PASSWORD=$(openssl rand -base64 32 | tr -d "=+/" | cut -c1-32)

echo "Generated password for sparkline user"

# Build the DATABASE_URL
DATABASE_URL="postgres://sparkline:${SPARKLINE_DB_PASSWORD}@sparkline-db.internal:5432/sparkline?sslmode=disable"

# Set the Fly.io secret
echo "Setting DATABASE_URL secret..."
flyctl secrets set DATABASE_URL="$DATABASE_URL" -a sparkline

# Update the password in PostgreSQL
echo "Updating password in PostgreSQL..."
flyctl ssh console -a sparkline-db -C "psql -U postgres -h localhost -p 5433 postgres -c \"ALTER USER sparkline WITH PASSWORD '$SPARKLINE_DB_PASSWORD';\""

echo "Database configuration complete!"
echo "DATABASE_URL has been set as a secret in Fly.io"
