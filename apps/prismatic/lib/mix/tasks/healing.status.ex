# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Healing status mix task emits CLI dashboard via IO.puts.
#
defmodule Mix.Tasks.Healing.Status do
  @moduledoc """
  Display status of the comprehensive warning aggregation and self-healing system.

  ## Usage

      mix healing.status
      mix healing.status --detailed
      mix healing.status --watch

  ## Options

    * `--detailed` - Show detailed warning breakdown and health trends
    * `--watch` - Continuous monitoring mode (updates every 5 seconds)
    * `--json` - Output in JSON format

  ## Examples

      # Basic status
      mix healing.status

      # Detailed status with warning breakdown
      mix healing.status --detailed

      # Watch mode for continuous monitoring
      mix healing.status --watch

      # JSON output for automation
      mix healing.status --json
  """

  use Mix.Task
  require Logger

  alias Prismatic.Healing.WarningAggregator
  alias Prismatic.Healing.WarningSupervisor

  @shortdoc "Display warning aggregation and self-healing system status"

  @impl Mix.Task
  def run(args) do
    {opts, _args} =
      OptionParser.parse!(args,
        strict: [detailed: :boolean, watch: :boolean, json: :boolean],
        aliases: [d: :detailed, w: :watch, j: :json]
      )

    Application.ensure_all_started(:prismatic)

    if Map.get(opts, :watch) do
      run_watch_mode(opts)
    else
      display_status(opts)
    end
  end

  defp run_watch_mode(opts) do
    IO.puts("Warning System Status Monitor - Press Ctrl+C to exit")
    IO.puts("=" |> String.duplicate(60))

    watch_loop(opts)
  end

  defp watch_loop(opts) do
    # Clear screen
    IO.write("\e[2J\e[H")
    display_status(opts)

    # Non-blocking wait with Process.send_after
    Process.send_after(self(), :refresh_display, 5000)

    receive do
      :refresh_display -> watch_loop(opts)
    end
  end

  defp display_status(opts) do
    status = WarningSupervisor.status()

    if Map.get(opts, :json) do
      display_json_status(status)
    else
      display_formatted_status(status, Map.get(opts, :detailed))
    end
  end

  defp display_json_status(status) do
    Jason.encode!(status, pretty: true) |> IO.puts()
  end

  defp display_formatted_status(status, detailed) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    IO.puts("=" |> String.duplicate(60))
    IO.puts("WARNING AGGREGATION & SELF-HEALING STATUS")
    IO.puts("=" |> String.duplicate(60))
    IO.puts("Timestamp: #{timestamp}")
    IO.puts("")

    # System components status
    IO.puts("📊 System Components:")
    IO.puts("  Supervisor: #{format_status(status.supervisor)}")
    IO.puts("  Warning Aggregator: #{format_status(status.aggregator)}")
    IO.puts("  Health Integration: #{format_status(status.health_integration)}")
    IO.puts("  Logger Backend: #{format_status(status.logger_backend)}")
    IO.puts("")

    # Warning statistics
    if status.stats != %{} do
      display_warning_stats(status.stats, detailed)
    end

    # Health trends
    if status.health_trends != %{} do
      display_health_trends(status.health_trends, detailed)
    end

    if detailed do
      display_detailed_information()
    end
  end

  defp display_warning_stats(stats, detailed) do
    IO.puts("⚠️  Warning Statistics:")
    IO.puts("  Total Warnings: #{Map.get(stats, :total_warnings, 0)}")

    IO.puts(
      "  Self-Healing Enabled: #{if Map.get(stats, :self_healing_enabled), do: "✅ Yes", else: "❌ No"}"
    )

    IO.puts("  Uptime: #{format_duration(Map.get(stats, :uptime_ms, 0))}")
    IO.puts("")

    warnings_by_category = Map.get(stats, :warnings_by_category, %{})

    if map_size(warnings_by_category) > 0 do
      IO.puts("📋 Warning Breakdown by Category:")

      Enum.each(warnings_by_category, fn {category, count} ->
        IO.puts("  #{format_category(category)}: #{count}")
      end)

      IO.puts("")
    end

    if detailed do
      display_recent_warnings()
    end
  end

  defp display_health_trends(trends, detailed) do
    if Map.get(trends, :error) do
      IO.puts("🏥 Health Trends: #{Map.get(trends, :error)}")
    else
      IO.puts("🏥 Health Trends:")
      IO.puts("  Current Trend: #{format_health_trend(Map.get(trends, :current_trend))}")
      IO.puts("  Consecutive Degraded: #{Map.get(trends, :consecutive_degraded, 0)}")

      last_health_check = Map.get(trends, :last_health_check)

      if last_health_check do
        last_check = format_timestamp(last_health_check)
        IO.puts("  Last Health Check: #{last_check}")
      end

      warning_correlation = Map.get(trends, :warning_correlation)

      if warning_correlation do
        corr_pct = Map.get(warning_correlation, :correlation_percentage, 0)
        health_warnings = Map.get(warning_correlation, :health_related_warnings, 0)
        total_warnings = Map.get(warning_correlation, :total_recent_warnings, 0)
        IO.puts("  Warning Correlation: #{Float.round(corr_pct, 1)}%")
        IO.puts("  Health-Related Warnings: #{health_warnings}/#{total_warnings}")
      end
    end

    IO.puts("")

    recent_history = Map.get(trends, :recent_history)

    if detailed && recent_history do
      display_health_history(recent_history)
    end
  end

  defp display_recent_warnings do
    warnings = WarningAggregator.get_warnings(limit: 10)

    if warnings != [] do
      IO.puts("🔍 Recent Warnings (last 10):")

      Enum.each(warnings, fn warning ->
        timestamp = format_timestamp(warning.timestamp)
        category = format_category(warning.category)
        message = String.slice(to_string(warning.message), 0, 80)
        IO.puts("  [#{timestamp}] #{category}: #{message}")
      end)

      IO.puts("")
    end
  rescue
    _ ->
      IO.puts("🔍 Recent Warnings: Unable to fetch")
      IO.puts("")
  end

  defp display_health_history(history) do
    IO.puts("📈 Recent Health History:")

    Enum.each(Enum.take(history, 5), fn entry ->
      timestamp = format_timestamp(Map.get(entry, :timestamp))
      status = format_health_status(Map.get(entry, :status))
      IO.puts("  [#{timestamp}] #{status}")
    end)

    IO.puts("")
  end

  defp display_detailed_information do
    IO.puts("🔧 System Configuration:")

    try do
      # Display warning thresholds from WarningAggregator
      IO.puts("  Warning Thresholds:")
      IO.puts("    Critical: 3 warnings in 60 seconds")
      IO.puts("    Compile: 5 warnings in 120 seconds")
      IO.puts("    Performance: 10 warnings in 180 seconds")
      IO.puts("    General: 20 warnings in 300 seconds")
      IO.puts("")

      IO.puts("  Health Integration:")
      IO.puts("    Health Check Interval: 30 seconds")
      IO.puts("    Degradation Threshold: 3 consecutive checks")
      IO.puts("    Warning Retention: 5 minutes")
      IO.puts("")
    rescue
      _ ->
        IO.puts("  Configuration details unavailable")
        IO.puts("")
    end
  end

  # Helper functions

  defp format_status(status) do
    case status do
      :running -> "🟢 Running"
      :registered -> "🟢 Registered"
      :not_running -> "🔴 Not Running"
      :not_registered -> "🟡 Not Registered"
      :unknown -> "❓ Unknown"
      _ -> "❓ #{status}"
    end
  end

  defp format_category(category) do
    case category do
      :compile -> "🔨 Compile"
      :performance -> "⚡ Performance"
      :critical -> "🚨 Critical"
      :database -> "🗄️  Database"
      :network -> "🌐 Network"
      :platform -> "🏗️  Platform"
      _ -> "📝 #{category |> to_string() |> String.capitalize()}"
    end
  end

  defp format_health_trend(trend) do
    case trend do
      :stable -> "🟢 Stable"
      :degrading -> "🟡 Degrading"
      :critical -> "🔴 Critical"
      :monitoring -> "👀 Monitoring"
      :unknown -> "❓ Unknown"
      _ -> "❓ #{trend}"
    end
  end

  defp format_health_status(status) do
    case status do
      "ok" -> "🟢 Healthy"
      "degraded" -> "🟡 Degraded"
      "down" -> "🔴 Down"
      _ -> "❓ #{status}"
    end
  end

  defp format_duration(ms) when is_integer(ms) do
    cond do
      ms < 1000 -> "#{ms}ms"
      ms < 60_000 -> "#{Float.round(ms / 1000, 1)}s"
      ms < 3_600_000 -> "#{Float.round(ms / 60_000, 1)}m"
      true -> "#{Float.round(ms / 3_600_000, 1)}h"
    end
  end

  defp format_duration(_), do: "unknown"

  defp format_timestamp(timestamp) when is_integer(timestamp) do
    DateTime.from_unix!(timestamp, :millisecond)
    |> DateTime.truncate(:second)
    |> DateTime.to_time()
    |> Time.to_string()
  end

  defp format_timestamp(_), do: "unknown"
end
