#!/bin/bash

# M46 MVP Local Demo Script
# Current Status: Elixir-only (no HTTP API available)
# This script demonstrates what can actually be tested locally

set -e

echo "=================================================="
echo "Prismatic Perimeter M46 MVP - Local Demo"
echo "Date: $(date)"
echo "=================================================="
echo ""
echo "⚠️  WARNING: No HTTP API available"
echo "This demo uses Elixir interactive shell only"
echo ""

# Check if we're in the right directory
if [ ! -f "mix.exs" ]; then
    echo "❌ Error: Not in Prismatic Perimeter directory"
    echo "Please run from: apps/prismatic_perimeter/"
    exit 1
fi

echo "Step 1: Checking compilation status..."
echo "----------------------------------------"
if mix compile 2>&1 | grep -q "warning:"; then
    echo "⚠️  Compilation has warnings (will fail with --warnings-as-errors)"
    echo "Run 'mix compile' to see all warnings"
else
    echo "✅ Compilation successful (no warnings)"
fi
echo ""

echo "Step 2: Starting Elixir interactive demo..."
echo "----------------------------------------"
echo "Since no HTTP API exists, we'll use IEx for demonstration"
echo ""

# Create a temporary Elixir script for demo
cat > /tmp/m46_demo.exs << 'EOF'
IO.puts("\n🚀 Starting Prismatic Perimeter MVP Demo\n")

# Test 1: Discovery
IO.puts("Test 1: Asset Discovery")
IO.puts("------------------------")
case PrismaticPerimeter.discover("example.com") do
  {:ok, surface} ->
    IO.puts("✅ Discovery successful")
    IO.inspect(surface, limit: 5, pretty: true)
  {:error, reason} ->
    IO.puts("❌ Discovery failed: #{inspect(reason)}")
end
IO.puts("")

# Test 2: Security Rating
IO.puts("Test 2: Security Rating")
IO.puts("------------------------")
case PrismaticPerimeter.security_rating("example.com") do
  {:ok, rating} ->
    IO.puts("✅ Security rating calculated")
    IO.puts("Grade: #{rating[:grade] || "N/A"}")
    IO.puts("Score: #{rating[:score] || "N/A"}")
  {:error, reason} ->
    IO.puts("❌ Security rating failed: #{inspect(reason)}")
end
IO.puts("")

# Test 3: Risk Assessment
IO.puts("Test 3: Risk Assessment")
IO.puts("------------------------")
case PrismaticPerimeter.assess_risk("example.com") do
  {:ok, risk} ->
    IO.puts("✅ Risk assessment complete")
    IO.puts("Risk Score: #{risk[:score] || "N/A"}")
    IO.puts("Risk Level: #{risk[:level] || "N/A"}")
  {:error, reason} ->
    IO.puts("❌ Risk assessment failed: #{inspect(reason)}")
end
IO.puts("")

# Test 4: Compliance Check
IO.puts("Test 4: Compliance Assessment")
IO.puts("------------------------------")
case PrismaticPerimeter.assess_compliance("example.com", [:nis2]) do
  {:ok, assessment} ->
    IO.puts("✅ Compliance assessment complete")
    IO.inspect(assessment, limit: 3, pretty: true)
  {:error, reason} ->
    IO.puts("❌ Compliance assessment failed: #{inspect(reason)}")
end
IO.puts("")

# Test 5: Certificate Discovery
IO.puts("Test 5: Certificate Discovery")
IO.puts("------------------------------")
case PrismaticPerimeter.discover_certificates("example.com") do
  {:ok, certificates} ->
    IO.puts("✅ Certificate discovery complete")
    IO.puts("Certificates found: #{length(certificates)}")
  {:error, reason} ->
    IO.puts("❌ Certificate discovery failed: #{inspect(reason)}")
end
IO.puts("")

IO.puts("📊 Demo Summary")
IO.puts("===============")
IO.puts("• GenServer modules are implemented")
IO.puts("• Basic functionality exists")
IO.puts("• ❌ No HTTP API - cannot test with curl/Postman")
IO.puts("• ❌ No OpenAPI/Swagger documentation")
IO.puts("• ⚠️  Some functions may fail due to missing dependencies")
IO.puts("")
EOF

echo "Running demo in IEx..."
echo ""
echo "iex -S mix run /tmp/m46_demo.exs"
echo ""
echo "Note: This will start an interactive Elixir shell after the demo"
echo "Type 'System.halt()' to exit when done"
echo ""

# Run the demo
iex -S mix run /tmp/m46_demo.exs

echo ""
echo "=================================================="
echo "Demo Complete"
echo "=================================================="
echo ""
echo "What's Missing for HTTP API Testing:"
echo "------------------------------------"
echo "1. Phoenix controllers (0 found)"
echo "2. Router configuration (not implemented)"
echo "3. OpenAPI/Swagger spec (not created)"
echo "4. REST endpoints (none available)"
echo ""
echo "To make this locally testable via HTTP:"
echo "1. Add Phoenix.Controller modules"
echo "2. Define routes in router.ex"
echo "3. Create OpenAPI specification"
echo "4. Implement authentication middleware"
echo ""
echo "Estimated time to HTTP-ready: 12-20 hours"
echo ""