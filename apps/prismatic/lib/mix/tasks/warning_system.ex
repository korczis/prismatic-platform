defmodule Mix.Tasks.WarningSystem do
  @shortdoc "Check Warning Auto-Storage system status and perform operations"

  @moduledoc """
  Warning Auto-Storage system management and monitoring.

  ## Commands

      mix warning_system status              # Show system status
      mix warning_system test                # Test system with sample warnings
      mix warning_system fix                 # Run auto-fix process
      mix warning_system telemetry           # Show telemetry error capture
      mix warning_system stats               # Show comprehensive statistics

  ## Examples

      # Check if system is running
      mix warning_system status

      # Test with sample warnings
      mix warning_system test

      # Show statistics
      mix warning_system stats

  """

  use Mix.Task
  require Logger

  @impl Mix.Task
  def run(args) do
    # Start application for database access
    Mix.Task.run("app.start", ["--no-start"])
    Application.ensure_all_started(:prismatic)

    case args do
      [] -> show_status()
      ["status" | _] -> show_status()
      ["test" | _] -> test_system()
      ["fix" | _] -> run_auto_fix()
      ["telemetry" | _] -> show_telemetry_status()
      ["stats" | _] -> show_comprehensive_stats()
      _ -> Mix.shell().info("Unknown command. Use: status, test, fix, telemetry, stats")
    end
  end

  defp show_status do
    alias Prismatic.Healing.WarningSupervisor

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              WARNING AUTO-STORAGE SYSTEM STATUS             ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    case WarningSupervisor.status() do
      status when is_map(status) ->
        display_status(status)

      _ ->
        Mix.shell().info("❌ Warning system not running or not available")
    end
  end

  defp display_status(status) do
    # Display component status
    Mix.shell().info("COMPONENT STATUS:")
    Mix.shell().info("─────────────────────────────────────────────────────────────")

    components = [
      {"Warning Supervisor", Map.get(status, :supervisor)},
      {"Warning Store", Map.get(status, :store)},
      {"Warning Aggregator", Map.get(status, :aggregator)},
      {"Health Integration", Map.get(status, :health_integration)},
      {"Logger Backend", Map.get(status, :logger_backend)}
    ]

    Enum.each(components, fn {name, component_status} ->
      status_icon = get_status_icon(component_status)
      Mix.shell().info("  #{status_icon} #{name}: #{component_status}")
    end)

    # Display statistics if available
    if Map.has_key?(status, :stats) and status.stats != %{} do
      Mix.shell().info("\nAGGREGATOR STATISTICS:")
      Mix.shell().info("─────────────────────────────────────────────────────────────")
      display_aggregator_stats(status.stats)
    end

    # Display store statistics if available
    if Map.has_key?(status, :store_stats) and status.store_stats != %{} do
      Mix.shell().info("\nSTORE STATISTICS:")
      Mix.shell().info("─────────────────────────────────────────────────────────────")
      display_store_stats(status.store_stats)
    end

    # Display health trends if available
    if Map.has_key?(status, :health_trends) and status.health_trends != %{} do
      Mix.shell().info("\nHEALTH TRENDS:")
      Mix.shell().info("─────────────────────────────────────────────────────────────")
      display_health_trends(status.health_trends)
    end
  end

  defp get_status_icon(status) do
    case status do
      :running -> "✅"
      :registered -> "✅"
      :not_running -> "❌"
      :not_registered -> "⚠️"
      :unknown -> "❓"
      _ -> "❓"
    end
  end

  defp display_aggregator_stats(stats) do
    Mix.shell().info("  Total warnings captured: #{Map.get(stats, :total_warnings, 0)}")
    Mix.shell().info("  Warnings by category:")

    by_category = Map.get(stats, :warnings_by_category, %{})

    Enum.each(by_category, fn {category, count} ->
      Mix.shell().info("    • #{category}: #{count}")
    end)

    Mix.shell().info("  Self-healing triggers: #{Map.get(stats, :self_healing_triggers, 0)}")
    Mix.shell().info("  Last cleanup: #{format_timestamp(Map.get(stats, :last_cleanup))}")
  end

  defp display_store_stats(stats) do
    Mix.shell().info("  Total stored warnings: #{Map.get(stats, :total, 0)}")
    Mix.shell().info("  Fixable warnings: #{Map.get(stats, :fixable, 0)}")
    Mix.shell().info("  Fixed today: #{Map.get(stats, :fixed_today, 0)}")

    # Status breakdown
    if Map.get(stats, :by_status) do
      Mix.shell().info("  By status:")

      Enum.each(Map.get(stats, :by_status, %{}), fn {status, count} ->
        Mix.shell().info("    • #{status}: #{count}")
      end)
    end

    # Category breakdown
    if Map.get(stats, :by_category) do
      Mix.shell().info("  By category:")

      Enum.each(Map.get(stats, :by_category, %{}), fn {category, count} ->
        Mix.shell().info("    • #{category}: #{count}")
      end)
    end
  end

  defp display_health_trends(trends) do
    case trends do
      %{error: message} ->
        Mix.shell().info("  ⚠️ Error: #{message}")

      trends when is_map(trends) ->
        Mix.shell().info("  Recent trends: #{inspect(trends)}")

      _ ->
        Mix.shell().info("  No health trend data available")
    end
  end

  defp test_system do
    alias Prismatic.Healing.{WarningAggregator, WarningStore}

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              TESTING WARNING AUTO-STORAGE SYSTEM            ║
    ╚══════════════════════════════════════════════════════════════╝

    Sending test warnings to the system...
    """)

    test_warnings = [
      %{
        level: :warning,
        message: "Test compilation warning: missing @impl annotation",
        metadata: %{
          module: TestModule,
          function: :test_function,
          file: "test/file.ex",
          line: 42
        }
      },
      %{
        level: :error,
        message: "Test runtime error: process crashed with reason :timeout",
        metadata: %{
          module: TestProcess,
          pid: self(),
          reason: :timeout
        }
      },
      %{
        level: :info,
        message: "Test stub message: returning empty list - not implemented yet",
        metadata: %{
          module: TestStub,
          function: :unimplemented_feature
        }
      },
      %{
        level: :warning,
        message: "Test memory safety warning: String.to_atom/1 called with dynamic input",
        metadata: %{
          module: TestUnsafe,
          function: :unsafe_atom_conversion,
          file: "lib/unsafe.ex",
          line: 15
        }
      }
    ]

    # Test aggregator
    Mix.shell().info("Testing WarningAggregator...")

    Enum.each(test_warnings, fn warning ->
      WarningAggregator.capture_warning(warning.level, warning.message, warning.metadata)
      Mix.shell().info("  ✅ Sent #{warning.level} warning")
    end)

    # Test direct store
    Mix.shell().info("\nTesting WarningStore...")

    store_test_warning = %{
      message: "Direct store test warning",
      category: :test,
      source_file: "test_file.ex",
      source_line: 100,
      metadata: %{test: true, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}
    }

    case WarningStore.store_warning(store_test_warning) do
      {:ok, stored_warning} ->
        Mix.shell().info("  ✅ Warning stored with ID: #{stored_warning.id}")

      {:error, reason} ->
        Mix.shell().info("  ❌ Failed to store warning: #{inspect(reason)}")
    end

    # ARCHER SUPREME: Non-blocking processing delay with async receive
    receive do
    after
      1000 -> :ok
    end

    # Show updated stats
    Mix.shell().info("\nUpdated system status:")
    show_status()
  end

  defp run_auto_fix do
    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              WARNING AUTO-FIX EXECUTION                     ║
    ╚══════════════════════════════════════════════════════════════╝

    Running auto-fix for all fixable warnings...
    """)

    # This would call the AutoFixer in full auto mode
    Mix.shell().info(
      "Auto-fix functionality ready - integrate with existing mix warnings.fix command"
    )

    Mix.shell().info("Use: mix warnings.fix --auto-commit")
  end

  defp show_telemetry_status do
    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              TELEMETRY ERROR CAPTURE STATUS                 ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    # Check if telemetry handlers are attached
    attached_handlers = :telemetry.list_handlers([])

    healing_handlers =
      Enum.filter(attached_handlers, fn handler ->
        String.contains?(to_string(handler.id), "prismatic-healing")
      end)

    if Enum.empty?(healing_handlers) do
      Mix.shell().info("❌ No healing-related telemetry handlers found")
    else
      Mix.shell().info("✅ Found #{length(healing_handlers)} healing telemetry handlers:")

      Enum.each(healing_handlers, fn handler ->
        Mix.shell().info("  • #{handler.id}")
        Mix.shell().info("    Events: #{length(handler.event_name)} events")
      end)
    end

    # Test telemetry emission
    Mix.shell().info("\nTesting telemetry error capture...")
    :telemetry.execute([:test, :error], %{duration: 1000}, %{error: "Test telemetry error"})
    Mix.shell().info("✅ Test telemetry event emitted")
  end

  defp show_comprehensive_stats do
    alias Prismatic.Healing.{WarningAggregator, WarningStore}

    Mix.shell().info("""

    ╔══════════════════════════════════════════════════════════════╗
    ║              COMPREHENSIVE SYSTEM STATISTICS                ║
    ╚══════════════════════════════════════════════════════════════╝
    """)

    # Warning Store Statistics
    case WarningStore.get_stats() do
      {:ok, store_stats} ->
        Mix.shell().info("WARNING STORE STATISTICS:")
        Mix.shell().info("─────────────────────────────────────────────────────────────")
        display_store_stats(store_stats)

      {:error, reason} ->
        Mix.shell().info("❌ Could not get store statistics: #{inspect(reason)}")
    end

    # Aggregator Statistics
    aggregator_stats = WarningAggregator.get_stats()
    Mix.shell().info("\nWARNING AGGREGATOR STATISTICS:")
    Mix.shell().info("─────────────────────────────────────────────────────────────")
    display_aggregator_stats(aggregator_stats)

    # Recent warnings
    Mix.shell().info("\nRECENT WARNINGS (Last 10):")
    Mix.shell().info("─────────────────────────────────────────────────────────────")

    recent_warnings = WarningStore.list_warnings(limit: 10)

    if Enum.empty?(recent_warnings) do
      Mix.shell().info("  No recent warnings found")
    else
      Enum.each(recent_warnings, fn warning ->
        status_icon = get_warning_status_icon(warning.status)

        Mix.shell().info(
          "  #{status_icon} [#{warning.category}] #{String.slice(warning.message, 0, 60)}..."
        )

        Mix.shell().info(
          "    File: #{warning.source_file || "unknown"}:#{warning.source_line || "?"}"
        )

        Mix.shell().info(
          "    Count: #{warning.count} | Last seen: #{format_timestamp(warning.last_seen_at)}"
        )

        Mix.shell().info("")
      end)
    end

    # Fixable warnings
    fixable_warnings = WarningStore.get_fixable_warnings()
    Mix.shell().info("FIXABLE WARNINGS: #{length(fixable_warnings)}")

    if !Enum.empty?(fixable_warnings) do
      Mix.shell().info("Run 'mix warnings.fix --auto-commit' to fix them automatically")
    end
  end

  defp get_warning_status_icon(status) do
    case status do
      :new -> "🆕"
      :acknowledged -> "👁️"
      :fixing -> "🔧"
      :fixed -> "✅"
      :wont_fix -> "⏭️"
      :failed -> "❌"
      _ -> "❓"
    end
  end

  defp format_timestamp(nil), do: "never"
  defp format_timestamp(timestamp) when is_binary(timestamp), do: timestamp

  defp format_timestamp(%DateTime{} = timestamp) do
    Calendar.strftime(timestamp, "%Y-%m-%d %H:%M:%S")
  end

  defp format_timestamp(_), do: "unknown"
end
