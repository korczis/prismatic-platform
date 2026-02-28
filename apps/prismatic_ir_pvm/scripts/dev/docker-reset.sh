#!/bin/bash
set -e

echo "=================================================="
echo "Resetting Prismatic IR/PVM Development Environment"
echo "=================================================="

echo "Stopping all containers..."
docker-compose down -v

echo "Removing volumes..."
docker volume prune -f

echo "Cleaning build artifacts..."
rm -rf _build
rm -rf deps

echo ""
echo "Environment reset complete!"
echo ""
echo "To start fresh, run:"
echo "  ./scripts/dev/docker-up.sh"
echo ""
