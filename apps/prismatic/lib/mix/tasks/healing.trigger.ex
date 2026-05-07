# credo:disable-for-this-file Credo.Check.Warning.IoPutsInProduction
# Why: Healing trigger CLI task reports per-step progress to stdout.
#
defmodule Mix.Tasks.Healing.Trigger do
  @moduledoc """
  Manually trigger self-healing actions for the warning aggregation system.

  ## Usage

      mix healing.trigger <category> [reason]
      mix healing.trigger --health-check
      mix healing.trigger --enable-healing
      mix healing.trigger --disable-healing

  ## Arguments

    * `category` - Warning category to trigger healing for: compile, performance, critical, database, network, platform, general
    * `reason` - Optional reason for triggering healing (for audit logs)

  ## Options

    * `--health-check` - Force immediate health check
    * `--enable-healing` - Enable automatic self-healing
    * `--disable-healing` - Disable automatic self-healing
    * `--list-categories` - List available warning categories

  ## Examples

      # Trigger compile healing
      mix healing.trigger compile "manual intervention"

      # Trigger critical system healing
      mix healing.trigger critical

      # Force health check
      mix healing.trigger --health-check

      # Enable self-healing
      mix healing.trigger --enable-healing

      # List available categories
      mix healing.trigger --list-categories
  """

  use Mix.Task
  require Logger

  alias Prismatic.Healing.HealthIntegration
  alias Prismatic.Healing.WarningAggregator

  @shortdoc "Manually trigger self-healing actions"

  @valid_categories [:compile, :performance, :critical, :database, :network, :platform, :general]

  @impl Mix.Task
  def run(args) do
    {opts, args} =
      OptionParser.parse!(args,
        strict: [
          health_check: :boolean,
          enable_healing: :boolean,
          disable_healing: :boolean,
          list_categories: :boolean
        ],
        aliases: [
          h: :health_check,
          e: :enable_healing,
          d: :disable_healing,
          l: :list_categories
        ]
      )

    Application.ensure_all_started(:prismatic)

    cond do
      Map.get(opts, :list_categories) ->
        list_categories()

      Map.get(opts, :health_check) ->
        trigger_health_check()

      Map.get(opts, :enable_healing) ->
        enable_healing()

      Map.get(opts, :disable_healing) ->
        disable_healing()

      args != [] ->
        category = List.first(args)
        reason = List.last(args)
        trigger_healing(category, if(Enum.count(args) > 1, do: reason, else: "manual trigger"))

      true ->
        display_help()
    end
  end

  defp list_categories do
    IO.puts("Available warning categories for healing:")
    IO.puts("")

    categories = [
      {:compile, "Compilation and build issues"},
      {:performance, "Performance and timeout issues"},
      {:critical, "Critical system failures"},
      {:database, "Database connectivity and query issues"},
      {:network, "Network and API connectivity issues"},
      {:platform, "Platform-specific issues"},
      {:general, "General warnings and issues"}
    ]

    Enum.each(categories, fn {category, description} ->
      IO.puts("  #{category} - #{description}")
    end)

    IO.puts("")
    IO.puts("Usage: mix healing.trigger <category> [reason]")
  end

  defp trigger_health_check do
    IO.puts("🏥 Triggering immediate health check...")

    try do
      HealthIntegration.trigger_health_check()
      IO.puts("✅ Health check triggered successfully")

      # Non-blocking wait for results
      Process.send_after(self(), :show_health_results, 2000)

      receive do
        :show_health_results -> :ok
      end

      trends = HealthIntegration.get_health_trends()
      current_trend = Map.get(trends, :current_trend)

      if current_trend do
        IO.puts("📊 Current health trend: #{format_health_trend(current_trend)}")
      end
    rescue
      error ->
        IO.puts("❌ Failed to trigger health check: #{inspect(error)}")
    end
  end

  defp enable_healing do
    IO.puts("🔧 Enabling automatic self-healing...")

    try do
      :ok = WarningAggregator.set_self_healing(true)
      IO.puts("✅ Self-healing enabled successfully")

      # Verify status
      stats = WarningAggregator.get_stats()

      if Map.get(stats, :self_healing_enabled) do
        IO.puts("📊 Self-healing is now active")
      else
        IO.puts("⚠️  Warning: Self-healing status could not be confirmed")
      end
    rescue
      error ->
        IO.puts("❌ Failed to enable self-healing: #{inspect(error)}")
    end
  end

  defp disable_healing do
    IO.puts("🛑 Disabling automatic self-healing...")

    try do
      :ok = WarningAggregator.set_self_healing(false)
      IO.puts("✅ Self-healing disabled successfully")

      # Verify status
      stats = WarningAggregator.get_stats()

      unless Map.get(stats, :self_healing_enabled) do
        IO.puts("📊 Self-healing is now inactive")
      else
        IO.puts("⚠️  Warning: Self-healing status could not be confirmed")
      end
    rescue
      error ->
        IO.puts("❌ Failed to disable self-healing: #{inspect(error)}")
    end
  end

  defp trigger_healing(category_str, reason) do
    category_atom = String.to_existing_atom(category_str)

    unless category_atom in @valid_categories do
      IO.puts("❌ Invalid category: #{category_str}")
      IO.puts("Valid categories: #{Enum.join(@valid_categories, ", ")}")
      IO.puts("Use --list-categories to see descriptions")
      exit({:shutdown, 1})
    end

    IO.puts("🚑 Triggering #{category_atom} healing...")
    IO.puts("📝 Reason: #{reason}")
    IO.puts("")

    try do
      WarningAggregator.force_trigger_healing(category_atom, reason)
      IO.puts("✅ Healing triggered successfully for category: #{category_atom}")

      # Show what actions this might trigger
      explain_healing_actions(category_atom)

      # Non-blocking wait for healing to process
      Process.send_after(self(), :check_healing_status, 1000)

      receive do
        :check_healing_status -> :ok
      end

      # Check if any health status changes occurred
      check_post_healing_status()
    rescue
      error ->
        IO.puts("❌ Failed to trigger healing: #{inspect(error)}")
    end
  end

  defp explain_healing_actions(category) do
    IO.puts("🔍 Healing actions for #{category}:")

    actions =
      case category do
        :compile ->
          [
            "Trigger compile ingest healing",
            "Clear compilation caches",
            "Restart compilation processes"
          ]

        :performance ->
          [
            "Execute memory cleanup (garbage collection)",
            "Audit high process count",
            "Optimize resource usage"
          ]

        :critical ->
          [
            "Restart health checks",
            "Clear system error states",
            "Stabilize critical components"
          ]

        :database ->
          [
            "Restart database connection pools",
            "Optimize slow queries",
            "Check database connectivity"
          ]

        :network ->
          [
            "Reset network connections",
            "Clear DNS caches",
            "Restart network adapters"
          ]

        :platform ->
          [
            "Platform-specific optimizations",
            "Clear platform caches",
            "Restart platform services"
          ]

        :general ->
          [
            "Log analysis and pattern recognition",
            "General system health check",
            "Clear temporary states"
          ]
      end

    Enum.each(actions, fn action ->
      IO.puts("  • #{action}")
    end)

    IO.puts("")
  end

  defp check_post_healing_status do
    IO.puts("🔍 Checking post-healing status...")

    try do
      # Get current warning stats
      stats = WarningAggregator.get_stats()
      IO.puts("📊 Total warnings: #{Map.get(stats, :total_warnings, 0)}")

      # Get health trends
      trends = HealthIntegration.get_health_trends()
      current_trend = Map.get(trends, :current_trend)

      if current_trend do
        IO.puts("🏥 Health trend: #{format_health_trend(current_trend)}")
      end

      consecutive_degraded = Map.get(trends, :consecutive_degraded, 0)

      if consecutive_degraded > 0 do
        IO.puts("⚠️  Consecutive degraded checks: #{consecutive_degraded}")
      end
    rescue
      error ->
        IO.puts("⚠️  Could not check post-healing status: #{inspect(error)}")
    end
  end

  defp display_help do
    IO.puts("Warning Aggregation & Self-Healing Trigger")
    IO.puts("")
    IO.puts("Usage:")
    IO.puts("  mix healing.trigger <category> [reason]")
    IO.puts("  mix healing.trigger --health-check")
    IO.puts("  mix healing.trigger --enable-healing")
    IO.puts("  mix healing.trigger --disable-healing")
    IO.puts("  mix healing.trigger --list-categories")
    IO.puts("")
    IO.puts("Examples:")
    IO.puts("  mix healing.trigger compile \"high error rate\"")
    IO.puts("  mix healing.trigger critical")
    IO.puts("  mix healing.trigger --health-check")
    IO.puts("  mix healing.trigger --enable-healing")
    IO.puts("")
    IO.puts("Use --list-categories to see available warning categories.")
  end

  # Helper functions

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
end
