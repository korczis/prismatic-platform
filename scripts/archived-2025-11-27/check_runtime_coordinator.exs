#!/usr/bin/env elixir

# Check Runtime.Coordinator for orchestrator activity
#
# This script queries the Runtime.Coordinator to verify it's receiving
# events from all integrated orchestrators.
#
# Usage: mix run check_runtime_coordinator.exs

Mix.install([])

defmodule RuntimeCoordinatorCheck do
  @moduledoc """
  Verify Runtime.Coordinator is tracking all orchestrators.
  """

  require Logger

  def run do
    Logger.info("=" |> String.duplicate(80))
    Logger.info("💓 RUNTIME COORDINATOR STATUS CHECK")
    Logger.info("=" |> String.duplicate(80))
    Logger.info("")

    check_coordinator_status()
  end

  defp check_coordinator_status do
    try do
      # Check if Runtime.Coordinator is running
      case Process.whereis(Prismatic.Runtime.Coordinator) do
        nil ->
          Logger.error("❌ Runtime.Coordinator is NOT running")
          Logger.info("")
          Logger.info("To start it, add to your application supervision tree:")
          Logger.info("  {Prismatic.Runtime.Coordinator, []}")
          Logger.info("")
          :error

        pid ->
          Logger.info("✅ Runtime.Coordinator is running (PID: #{inspect(pid)})")
          Logger.info("")

          # Get current metrics
          metrics = Prismatic.Runtime.Coordinator.get_metrics()
          print_metrics(metrics)

          # Get health status
          health = Prismatic.Runtime.Coordinator.health_status()
          print_health_status(health)

          :ok
      end
    rescue
      error ->
        Logger.error("❌ Error checking Runtime.Coordinator: #{inspect(error)}")
        :error
    end
  end

  defp print_metrics(metrics) do
    Logger.info("📊 CURRENT METRICS")
    Logger.info("─" |> String.duplicate(80))
    Logger.info("")

    Logger.info("  Overall:")
    Logger.info("    Inflight: #{Map.get(metrics, "inflight", 0)}")
    Logger.info("    Completed (OK): #{Map.get(metrics, "ok", 0)}")
    Logger.info("    Failed: #{Map.get(metrics, "failed", 0)}")
    Logger.info("    Timeout: #{Map.get(metrics, "timeout", 0)}")
    Logger.info("    Avg Latency: #{Map.get(metrics, "avg_latency_ms", 0)}ms")
    Logger.info("")

    # Check for agent-specific metrics
    agents = Map.get(metrics, "agents", %{})

    if map_size(agents) > 0 do
      Logger.info("  Per-Agent Metrics:")
      Logger.info("")

      agents
      |> Enum.sort_by(fn {agent_id, _} -> agent_id end)
      |> Enum.each(fn {agent_id, agent_metrics} ->
        status = Map.get(agent_metrics, "status", "unknown")
        inflight = Map.get(agent_metrics, "inflight", 0)
        avg_latency = Map.get(agent_metrics, "avg_latency_ms", 0)

        Logger.info("    #{agent_id}:")
        Logger.info("      Status: #{status}")
        Logger.info("      Inflight: #{inflight}")
        Logger.info("      Avg Latency: #{avg_latency}ms")
        Logger.info("")
      end)

      # Check for our integrated orchestrators
      Logger.info("  Orchestrator Detection:")
      Logger.info("")
      check_orchestrator_presence(agents, :societies, "-society")
      check_orchestrator_presence(agents, :llm, ["openai", "anthropic", "ollama", "lm_studio"])
      check_orchestrator_presence(agents, :osint, "inv_")
      Logger.info("")
    else
      Logger.info("  ⚠️  No per-agent metrics yet")
      Logger.info("  (Agents will appear after first event emission)")
      Logger.info("")
    end

    # System info
    system = Map.get(metrics, "system", %{})
    Logger.info("  System:")
    Logger.info("    Uptime: #{Map.get(system, "uptime_seconds", 0)}s")
    Logger.info("    Memory: #{Map.get(system, "memory_mb", 0)}MB")
    Logger.info("    CPU: #{Map.get(system, "cpu_percent", 0)}%")
    Logger.info("")
  end

  defp check_orchestrator_presence(agents, orchestrator_name, pattern) when is_binary(pattern) do
    found =
      agents
      |> Map.keys()
      |> Enum.filter(fn agent_id ->
        String.contains?(agent_id, pattern)
      end)

    if length(found) > 0 do
      Logger.info("    ✅ #{orchestrator_name}: #{length(found)} agent(s) detected")
      Enum.each(found, fn agent_id ->
        Logger.info("       - #{agent_id}")
      end)
    else
      Logger.info("    ⏳ #{orchestrator_name}: No agents detected yet")
    end
  end

  defp check_orchestrator_presence(agents, orchestrator_name, patterns) when is_list(patterns) do
    found =
      agents
      |> Map.keys()
      |> Enum.filter(fn agent_id ->
        Enum.any?(patterns, fn pattern -> String.contains?(agent_id, pattern) end)
      end)

    if length(found) > 0 do
      Logger.info("    ✅ #{orchestrator_name}: #{length(found)} agent(s) detected")
      Enum.each(found, fn agent_id ->
        Logger.info("       - #{agent_id}")
      end)
    else
      Logger.info("    ⏳ #{orchestrator_name}: No agents detected yet")
    end
  end

  defp print_health_status(health) do
    Logger.info("🏥 HEALTH STATUS")
    Logger.info("─" |> String.duplicate(80))
    Logger.info("")

    status = Map.get(health, :status, :unknown)
    status_symbol =
      case status do
        :healthy -> "✅"
        :degraded -> "⚠️"
        :unhealthy -> "❌"
        _ -> "❓"
      end

    Logger.info("  Overall Status: #{status_symbol} #{status}")

    if Map.has_key?(health, :issues) and length(health.issues) > 0 do
      Logger.info("  Issues:")
      Enum.each(health.issues, fn issue ->
        Logger.info("    - #{issue}")
      end)
    end

    Logger.info("")
  end
end

# Run the check
RuntimeCoordinatorCheck.run()
