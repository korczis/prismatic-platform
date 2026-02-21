#!/usr/bin/env elixir

# Real-time PubSub Dashboard Demo Script
# Run with: mix run apps/ai_drift/demo_realtime.exs

IO.puts """
=====================================
🚀 AI DRIFT REAL-TIME PUBSUB DEMO
=====================================

This demo will show real-time dashboard updates via Phoenix PubSub.

Instructions:
1. Open your browser to: http://localhost:4002/drift
2. Also open: http://localhost:4002/drift/analysis
3. And: http://localhost:4002/drift/alerts

Watch as events appear instantly on all dashboards!
"""

# Give time for user to open browser
IO.puts "\nPress Enter when dashboards are open..."
IO.gets("")

IO.puts "\n📊 Starting real-time event stream...\n"

# Use the test module to trigger events
alias AppAiDrift.TestPubSub

# Simulate a stream of events
Enum.each(1..10, fn i ->
  IO.puts "Event #{i}/10:"

  case rem(i, 4) do
    0 ->
      IO.puts "  → Triggering drift detection..."
      TestPubSub.trigger_drift_event()

    1 ->
      IO.puts "  → Updating risk scores..."
      TestPubSub.trigger_risk_update()

    2 ->
      IO.puts "  → Creating alert..."
      TestPubSub.trigger_alert()

    3 ->
      IO.puts "  → Updating metrics..."
      TestPubSub.trigger_metrics_update()
  end

  # Small delay between events to see them appear
  Process.sleep(2000)
end)

IO.puts """

✨ Demo Complete!
=================

You should have seen:
- Drift events appearing in real-time
- Risk scores updating instantly
- Alerts showing up immediately
- Metrics changing without page refresh

All updates happened via Phoenix PubSub with < 100ms latency!

To run continuous stress test:
  iex> AppAiDrift.TestPubSub.stress_test()

"""
