#!/usr/bin/env elixir

# Runtime Coordinator Verification Script
# Checks if coordinator is running and displays current metrics

Mix.install([])

# Check if coordinator is running
coordinator_running = case Process.whereis(Prismatic.Runtime.Coordinator) do
  nil ->
    IO.puts("❌ Runtime.Coordinator is NOT running")
    false
  pid ->
    IO.puts("✅ Runtime.Coordinator is running (PID: #{inspect(pid)})")
    true
end

if coordinator_running do
  try do
    # Get current metrics
    metrics = Prismatic.Runtime.Coordinator.get_metrics()

    IO.puts("\n📊 Current Metrics:")
    IO.puts("  Inflight: #{metrics.metrics.inflight}")
    IO.puts("  OK: #{metrics.metrics.ok}")
    IO.puts("  Failed: #{metrics.metrics.failed}")
    IO.puts("  Timeout: #{metrics.metrics.timeout}")
    IO.puts("  Avg Latency: #{metrics.metrics.avg_latency_ms}ms")

    IO.puts("\n🏥 Health Status: #{metrics.health}")

    if map_size(metrics.agents) > 0 do
      IO.puts("\n👥 Active Agents: #{map_size(metrics.agents)}")
      Enum.each(metrics.agents, fn {agent_id, agent_metrics} ->
        IO.puts("  - #{agent_id}: #{agent_metrics["status"]}")
      end)
    else
      IO.puts("\n👥 Active Agents: 0")
    end

    IO.puts("\n💻 System Info:")
    IO.puts("  Uptime: #{metrics.system["uptime_seconds"]}s")
    IO.puts("  Memory: #{metrics.system["memory_mb"]}MB")
    IO.puts("  Process Count: #{metrics.system["process_count"]}")
    IO.puts("  Active Steps: #{metrics.system["active_steps"]}")

    if metrics.last_heartbeat do
      IO.puts("\n💓 Last Heartbeat: #{metrics.last_heartbeat}")
    end

    IO.puts("\n✅ Verification Complete - Coordinator operational")
  rescue
    e ->
      IO.puts("\n❌ Error getting metrics: #{inspect(e)}")
      System.halt(1)
  end
else
  IO.puts("\n⚠️  Runtime.Coordinator needs to be started")
  IO.puts("    Run: iex -S mix phx.server")
  System.halt(1)
end
