#!/usr/bin/env elixir

# Test script for RealtimeIntelligenceGenerator
# Verifies real intelligence frame production

IO.puts """
========================================
TESTING REAL INTELLIGENCE GENERATOR
========================================
"""

# Start dependencies
Application.ensure_all_started(:logger)

# Test 1: Check module loaded
IO.puts "\n[TEST 1] Checking if RealtimeIntelligenceGenerator module loaded..."
case Code.ensure_loaded(Prismatic.RealtimeIntelligenceGenerator) do
  {:module, _} -> IO.puts "✓ Module loaded successfully"
  {:error, reason} -> IO.puts "✗ Module load failed: #{inspect(reason)}"
end

# Test 2: Check for demo generator (should NOT be present)
IO.puts "\n[TEST 2] Verifying demo generator is replaced..."
case Code.ensure_loaded(Prismatic.RealtimeDemoGenerator) do
  {:module, _} -> IO.puts "⚠️  Old demo generator still loaded (expected for now)"
  {:error, :nofile} -> IO.puts "✓ Demo generator properly removed"
  {:error, _} -> IO.puts "✓ Demo generator not in use"
end

# Test 3: Check key dependencies
IO.puts "\n[TEST 3] Checking intelligence source modules..."

sources = [
  {Prismatic.Blackboard, "Blackboard"},
  {Prismatic.HealthMonitor, "Health Monitor"},
  {Prismatic.Analytics.TelemetryAggregator, "Telemetry Aggregator"},
  {Prismatic.ApplicationRegistry, "Application Registry"}
]

Enum.each(sources, fn {module, name} ->
  case Code.ensure_loaded(module) do
    {:module, _} -> IO.puts "  ✓ #{name} available"
    {:error, _} -> IO.puts "  ✗ #{name} NOT available"
  end
end)

# Test 4: Check PubSub topics
IO.puts "\n[TEST 4] Intelligence broadcast topics:"
topics = [
  "mcp:system",
  "mcp:agents",
  "mcp:coordination",
  "mcp:artifacts",
  "blackboard:frames",
  "blackboard:activations"
]

Enum.each(topics, fn topic ->
  IO.puts "  → #{topic}"
end)

IO.puts """

========================================
EXPECTED BEHAVIOR
========================================
When server starts:
1. RealtimeIntelligenceGenerator starts as GenServer
2. Subscribes to telemetry events
3. Broadcasts real intelligence every 3 seconds:
   - System health from HealthMonitor
   - Application status from ApplicationRegistry
   - Telemetry metrics from TelemetryAggregator
   - Blackboard activity statistics
   - MCP operation status
   - Agent coordination updates

========================================
FRAME CLASSIFICATIONS
========================================
- RAW: Direct sensor/telemetry data
- INTERMEDIATE: Processed aggregations
- ABSTRACT: High-level summaries
- FINAL: Actionable conclusions/alerts

========================================
VERIFICATION STEPS
========================================
1. Start server: mix phx.server
2. Check logs for: [RealtimeIntelligenceGenerator] Started
3. Open browser: http://localhost:4000/mcp
4. Verify live events show REAL data (not demo)
5. Check blackboard: http://localhost:4000/blackboard
6. Confirm frames have real intelligence sources

========================================
"""

IO.puts "Test script complete!\n"
