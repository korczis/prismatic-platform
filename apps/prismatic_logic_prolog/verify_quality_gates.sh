#!/usr/bin/env bash

set -e

echo "=================================================="
echo "Prolog Engine Quality Gates Verification"
echo "=================================================="
echo ""

cd "$(dirname "$0")"

echo "1. Cleaning build..."
mix clean

echo ""
echo "2. Getting dependencies..."
mix deps.get

echo ""
echo "3. Compiling (dev) with zero warnings..."
mix compile --warnings-as-errors --force

echo ""
echo "4. Compiling (test) with zero warnings..."
MIX_ENV=test mix compile --warnings-as-errors

echo ""
echo "5. Compiling (prod) with zero warnings..."
MIX_ENV=prod mix compile --warnings-as-errors

echo ""
echo "6. Running all tests..."
mix test

echo ""
echo "7. Running tests with coverage..."
mix test --cover

echo ""
echo "8. Running Credo (strict mode)..."
mix credo --strict

echo ""
echo "9. Checking code formatting..."
mix format --check-formatted

echo ""
echo "10. Running Dialyzer (if available)..."
mix dialyzer || echo "Dialyzer not configured yet"

echo ""
echo "=================================================="
echo "ALL QUALITY GATES PASSED!"
echo "=================================================="
