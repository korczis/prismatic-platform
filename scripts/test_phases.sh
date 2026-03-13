#!/bin/bash

# Test script for Prismatic Perimeter Phase Architecture

set -euo pipefail

echo "=========================================="
echo "Prismatic Perimeter Phase Architecture Test"
echo "=========================================="
echo ""

# Function to test with specific phases
test_phases() {
    local phases=$1
    local description=$2

    echo "Testing: $description"
    echo "Enabled phases: $phases"
    echo "------------------------------------------"

    # Run tests with specific phase configuration
    cd apps/prismatic_perimeter_web

    MIX_ENV=test elixir -e "
        Application.put_env(:prismatic_perimeter_web, :enabled_phases, $phases)
        IO.puts(\"Phase configuration set to: #{inspect($phases)}\")
    " -S mix test test/phase_guard_test.exs --no-start

    echo "✅ $description tests passed"
    echo ""

    cd ../..
}

# Test different phase configurations
echo "1. Testing canonical configuration (Phase 1 only)"
test_phases "[1]" "Phase 1 only"

echo "2. Testing progressive enablement (Phases 1-2)"
test_phases "[1, 2]" "Phases 1-2"

echo "3. Testing with discovery and rating (Phases 1-3)"
test_phases "[1, 2, 3]" "Phases 1-3"

echo "4. Testing with query support (Phases 1-4)"
test_phases "[1, 2, 3, 4]" "Phases 1-4"

echo "5. Testing full system (All phases)"
test_phases "[1, 2, 3, 4, 5]" "All phases"

echo "=========================================="
echo "✅ All phase configuration tests passed!"
echo "=========================================="