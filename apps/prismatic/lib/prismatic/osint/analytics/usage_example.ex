# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule Prismatic.OSINT.Analytics.UsageExample do
  @moduledoc """
  Usage example for OSINT Analytics Dashboard.

  Demonstrates how to:
  1. Start the telemetry collector
  2. Trigger OSINT investigations that emit telemetry
  3. Query analytics metrics
  4. View dashboard in browser

  ## Quick Start

      # In IEx
      iex> alias Prismatic.OSINT.Analytics.UsageExample
      iex> UsageExample.run_demo()

  This will:
  - Start the telemetry collector
  - Run 5 sample investigations
  - Display current analytics
  - Provide dashboard URL
  """

  require Logger
  alias Prismatic.OSINT.Analytics.{MetricsStore, TelemetryCollector}

  @doc """
  Run complete analytics demo.

  Starts telemetry collector, runs sample investigations, and displays metrics.
  """
  @spec run_demo() :: :ok
  def run_demo do
    Logger.info("\n" <> String.duplicate("=", 80))
    Logger.info("OSINT ANALYTICS DASHBOARD - DEMO")
    Logger.info(String.duplicate("=", 80) <> "\n")

    # Step 1: Initialize
    Logger.info("Step 1: Initializing metrics store and telemetry collector...")
    MetricsStore.init()
    {:ok, _pid} = start_telemetry_collector()
    Logger.info("✅ Initialized\n")

    # Step 2: Run sample investigations
    Logger.info("Step 2: Running 5 sample OSINT investigations...")
    run_sample_investigations()
    Logger.info("✅ Investigations complete\n")

    # Step 3: Display analytics
    Logger.info("Step 3: Current Analytics\n")
    display_analytics()

    # Step 4: Dashboard URL
    Logger.info("\n" <> String.duplicate("-", 80))
    Logger.info("Dashboard URL: http://localhost:4000/admin/osint-analytics")
    Logger.info("(Dashboard auto-refreshes every 5 seconds)")
    Logger.info(String.duplicate("-", 80) <> "\n")

    :ok
  end

  @doc """
  Start telemetry collector if not already running.
  """
  @spec start_telemetry_collector() :: {:ok, pid()} | {:error, term()}
  def start_telemetry_collector do
    case Process.whereis(TelemetryCollector) do
      nil ->
        TelemetryCollector.start_link()

      pid ->
        {:ok, pid}
    end
  end

  @doc """
  Run sample OSINT investigations to generate telemetry.
  """
  @spec run_sample_investigations() :: :ok
  def run_sample_investigations do
    investigations = [
      {:email, "test1@example.com"},
      # REAL:DOCTEST_OK - documentation/test example
      {:domain, "example.com"},
      {:email, "test2@example.com"},
      {:ip, "192.0.2.1"},
      {:email, "test3@example.com"}
    ]

    for {type, identifier} <- investigations do
      Logger.info("  Running #{type} investigation: #{identifier}")

      # Emit investigation telemetry (simulated)
      emit_investigation_telemetry(type, identifier)
    end

    :ok
  end

  @doc """
  Display current analytics from telemetry collector.
  """
  @spec display_analytics() :: :ok
  def display_analytics do
    # Investigation stats
    inv_stats = TelemetryCollector.get_investigation_stats()
    Logger.info("📊 Investigation Performance:")
    Logger.info("   Active: #{inv_stats.active_count}")
    Logger.info("   Avg Duration: #{inv_stats.avg_duration_ms}ms")
    Logger.info("   Success Rate: #{format_percent(inv_stats.success_rate)}")
    Logger.info("   Per Hour: #{inv_stats.investigations_per_hour}\n")

    # Signal processing stats
    sig_stats = TelemetryCollector.get_signal_processing_stats()
    Logger.info("⚡ Signal Processing:")
    Logger.info("   Signals/min: #{sig_stats.signals_per_minute}")
    Logger.info("   Avg Latency: #{sig_stats.avg_latency_ms}ms")
    Logger.info("   Batch Success: #{format_percent(sig_stats.batch_success_rate)}")
    Logger.info("   Total Processed: #{sig_stats.total_signals_processed}\n")

    # Detection stats
    det_stats = TelemetryCollector.get_detection_stats()
    Logger.info("🔍 Detection Engine:")
    Logger.info("   Detections/hour: #{det_stats.detections_per_hour}")
    Logger.info("   High Confidence: #{det_stats.high_confidence_count}")
    Logger.info("   Avg Confidence: #{format_percent(det_stats.avg_confidence)}")
    Logger.info("   Total Detections: #{det_stats.total_detections}\n")

    # Coordination stats
    coord_stats = TelemetryCollector.get_coordination_stats()
    Logger.info("🔄 Coordination:")
    Logger.info("   Signals Propagated: #{coord_stats.signals_propagated}")
    Logger.info("   Active Sessions: #{coord_stats.active_coordination_sessions}")
    Logger.info("   Propagations/hour: #{coord_stats.propagations_per_hour}\n")

    # Recent investigations
    recent = TelemetryCollector.get_recent_investigations(limit: 5)
    Logger.info("📋 Recent Investigations (last 5):")

    if Enum.empty?(recent) do
      Logger.info("   No recent investigations")
    else
      for inv <- recent do
        IO.puts(
          "   #{format_investigation_type(inv.investigation_type)} - #{inv.target} - #{format_status(inv.status)}"
        )
      end
    end

    :ok
  end

  ## Private Helpers

  defp emit_investigation_telemetry(type, identifier) do
    session_id = "demo-session-#{:rand.uniform(10000)}"

    # Initialized
    :telemetry.execute(
      [:prismatic, :osint, :core, :investigation, :initialized],
      %{duration_ms: 10},
      %{session_id: session_id, investigation_type: type}
    )

    # Signal processing
    signal_count = Enum.random(5..20)

    :telemetry.execute(
      [:prismatic, :osint, :signal_processor, :signal_processing, :completed],
      %{duration_ms: Enum.random(50..200), signal_count: signal_count},
      %{session_id: session_id}
    )

    # Detection
    :telemetry.execute(
      [:prismatic, :osint, :core, :detection, :completed],
      %{duration_ms: Enum.random(100..300), signal_count: signal_count},
      %{session_id: session_id}
    )

    # Completed
    :telemetry.execute(
      [:prismatic, :osint, :core, :investigation, :completed],
      %{duration_ms: Enum.random(3000..8000), signal_count: signal_count},
      %{session_id: session_id, investigation_type: type}
    )

    # Store investigation with realistic data
    MetricsStore.store_investigation_metric(%{
      event: :completed,
      session_id: session_id,
      investigation_type: type,
      identifier: identifier,
      duration_ms: Enum.random(3000..8000),
      signal_count: signal_count,
      detections_count: Enum.random(0..5),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    })

    receive do
    after
      100 -> :ok
    end
  end

  defp format_percent(value) when is_float(value) do
    "#{trunc(value * 100)}%"
  end

  defp format_percent(_), do: "0%"

  defp format_investigation_type(:email), do: "Email"
  defp format_investigation_type(:domain), do: "Domain"
  defp format_investigation_type(:ip), do: "IP"
  defp format_investigation_type(:phone), do: "Phone"
  defp format_investigation_type(type), do: to_string(type) |> String.capitalize()

  defp format_status(:initialized), do: "Running"
  defp format_status(:completed), do: "Completed"
  defp format_status(:failed), do: "Failed"
  defp format_status(status), do: to_string(status) |> String.capitalize()
end
