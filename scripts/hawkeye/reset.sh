#!/bin/bash
set -euo pipefail

# HAWKEYE Database Reset
# Purpose: Reset hawkeye_dev database (drop/create/migrate)
# Uses PrismaticHawkeye.Repo for proper isolation
# Optionally starts the server after reset

set -Eeuo pipefail

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

PROJECT_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$PROJECT_ROOT"

echo -e "${BLUE}🔄 HAWKEYE Database Reset${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"

# Set environment for Hawkeye
export MIX_ENV=dev
export DATABASE_NAME=hawkeye_dev

echo -e "${YELLOW}⚠️  WARNING: This will DROP and RECREATE the database: $DATABASE_NAME${NC}"
echo ""

# Interactive confirmation (can be bypassed with --force)
if [[ "${1:-}" != "--force" ]]; then
    read -p "Are you sure you want to reset the database? (y/N): " -n 1 -r
    echo ""
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        echo -e "${YELLOW}Cancelled${NC}"
        exit 0
    fi
fi

echo ""
echo -e "${BLUE}📦 Ensuring dependencies...${NC}"
mix deps.get >/dev/null 2>&1

echo -e "${BLUE}🔨 Compiling...${NC}"
if ! mix compile --warnings-as-errors >/dev/null 2>&1; then
    echo -e "${RED}❌ Compilation failed${NC}"
    echo "Run 'mix compile' to see errors"
    exit 1
fi

# Drop the database
echo -e "${BLUE}🗑️  Dropping database...${NC}"
if mix ecto.drop --repo PrismaticHawkeye.Repo 2>&1 | grep -v "does not exist" | grep -v "info]"; then
    echo -e "${GREEN}✅ Database dropped${NC}"
else
    echo -e "${YELLOW}⚠️  Database did not exist or already dropped${NC}"
fi

# Create the database
echo -e "${BLUE}🏗️  Creating database...${NC}"
if mix ecto.create --repo PrismaticHawkeye.Repo 2>&1 | grep -v "info]"; then
    echo -e "${GREEN}✅ Database created${NC}"
else
    echo -e "${RED}❌ Failed to create database${NC}"
    exit 1
fi

# Run migrations
echo -e "${BLUE}📝 Running migrations...${NC}"
MIGRATION_PATH="apps/prismatic/priv/repo/hawkeye_migrations"

if [[ -d "$PROJECT_ROOT/$MIGRATION_PATH" ]]; then
    if mix ecto.migrate --migrations-path "$MIGRATION_PATH" --repo PrismaticHawkeye.Repo 2>&1 | grep -v "info]"; then
        echo -e "${GREEN}✅ Migrations completed${NC}"
    else
        echo -e "${RED}❌ Migration failed${NC}"
        exit 1
    fi
else
    echo -e "${YELLOW}⚠️  No migrations found at $MIGRATION_PATH${NC}"
    echo "Creating fresh schema..."
    if mix ecto.migrate --repo PrismaticHawkeye.Repo 2>&1 | grep -v "info]"; then
        echo -e "${GREEN}✅ Schema created${NC}"
    fi
fi

# Optional: Seed with test data
echo ""
echo -e "${BLUE}🌱 Seed test data?${NC}"
echo "This will create a smoke test user for testing"
read -p "Seed test data? (y/N): " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${BLUE}🌱 Seeding test data...${NC}"
    if mix run -e "PrismaticHawkeye.Seeds.seed_smoke_user()" 2>&1 | grep -v "info]" || \
       mix hawkeye.seed_smoke_user 2>&1 | grep -v "info]"; then
        echo -e "${GREEN}✅ Test data seeded${NC}"
        echo "  • Email: smoke@hawkeye.test"
        echo "  • Password: SmokeTest123!"
    else
        echo -e "${YELLOW}⚠️  Seeding skipped (task may not exist)${NC}"
    fi
fi

# Summary
echo ""
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${GREEN}✅ DATABASE RESET COMPLETE${NC}"
echo ""
echo "Database: $DATABASE_NAME"
echo "Status: Clean and migrated"

# Optional: Start server
echo ""
echo -e "${CYAN}🚀 Start the development server?${NC}"
read -p "Start server now? (y/N): " -n 1 -r
echo ""
if [[ $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${GREEN}Starting HAWKEYE server...${NC}"
    exec "$PROJECT_ROOT/scripts/hawkeye/dev.sh"
else
    echo ""
    echo "To start the server later:"
    echo "  ./scripts/hawkeye/dev.sh"
fi