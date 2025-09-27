#!/bin/bash
# Prismatic Platform Migration Script for Fly.io Deployment

echo "Starting database migration for Prismatic Platform..."

# Wait for database to be available
echo "Waiting for database connection..."
until ./bin/prismatic eval "PrismaticStorage.ping_database()" > /dev/null 2>&1; do
  echo "Database not ready, waiting 2 seconds..."
  sleep 2
done

echo "Database connection established."

# Run migrations for all apps that need them
echo "Running database migrations..."

# Run PrismaticWeb migrations if they exist
if ./bin/prismatic eval "length(Ecto.Migrator.migrations(PrismaticWeb.Repo))" > /dev/null 2>&1; then
  echo "Running PrismaticWeb migrations..."
  ./bin/prismatic eval "Ecto.Migrator.run(PrismaticWeb.Repo, :up, all: true)"
fi

# Run Prismatic migrations if they exist
if ./bin/prismatic eval "length(Ecto.Migrator.migrations(Prismatic.Repo))" > /dev/null 2>&1; then
  echo "Running Prismatic migrations..."
  ./bin/prismatic eval "Ecto.Migrator.run(Prismatic.Repo, :up, all: true)"
fi

echo "Database migrations completed successfully."

# Initialize OSINT platform data if needed
echo "Initializing OSINT platform data..."
./bin/prismatic eval "PrismaticWeb.OSINT.init_platform_data()"

echo "OSINT platform initialization completed."
echo "Prismatic Platform migration script finished successfully."