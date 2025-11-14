#!/bin/bash
set -e

echo "=================================================="
echo "Starting Prismatic IR/PVM Development Environment"
echo "=================================================="

# Load environment variables if .env exists
if [ -f .env ]; then
    echo "Loading environment variables from .env..."
    export $(cat .env | grep -v '^#' | xargs)
fi

echo "Starting Docker services..."
docker-compose up -d postgres

echo "Waiting for PostgreSQL to be ready..."
timeout=30
counter=0
until docker-compose exec -T postgres pg_isready -U postgres > /dev/null 2>&1; do
    counter=$((counter+1))
    if [ $counter -gt $timeout ]; then
        echo "ERROR: PostgreSQL failed to start within ${timeout} seconds"
        exit 1
    fi
    echo "  Waiting... ($counter/$timeout)"
    sleep 1
done

echo "PostgreSQL is ready!"

echo "Creating database..."
mix ecto.create || echo "Database already exists"

echo "Running migrations..."
mix ecto.migrate

echo ""
echo "=================================================="
echo "Development environment is ready!"
echo "=================================================="
echo ""
echo "Services available:"
echo "  PostgreSQL: localhost:5433"
echo ""
echo "Next steps:"
echo "  mix test          - Run tests"
echo "  mix run --no-halt - Start the service"
echo "  iex -S mix        - Start interactive shell"
echo ""
