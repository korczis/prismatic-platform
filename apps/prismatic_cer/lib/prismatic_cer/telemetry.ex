defmodule PrismaticCer.Telemetry do
  @moduledoc """
  Telemetry integration for CER compliance platform.

  Emits events for:
  - Screening operations
  - Vetting operations
  - Risk assessments
  - Monitoring checks
  - Report generation

  ## Event Prefixes

  - `[:prismatic_cer, :screening, ...]`
  - `[:prismatic_cer, :vetting, ...]`
  - `[:prismatic_cer, :risk, ...]`
  - `[:prismatic_cer, :monitoring, ...]`
  - `[:prismatic_cer, :reporting, ...]`
  """

  use GenServer

  require Logger

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @impl true
  def init(_) do
    attach_handlers()
    {:ok, %{}}
  end

  defp attach_handlers do
    events = [
      # Screening events
      [:prismatic_cer, :screening, :start],
      [:prismatic_cer, :screening, :stop],
      [:prismatic_cer, :screening, :exception],
      # Vetting events
      [:prismatic_cer, :vetting, :start],
      [:prismatic_cer, :vetting, :stop],
      [:prismatic_cer, :vetting, :exception],
      # OSINT events
      [:prismatic_cer, :osint, :start],
      [:prismatic_cer, :osint, :stop],
      [:prismatic_cer, :osint, :exception],
      # Risk events
      [:prismatic_cer, :risk, :assessment],
      [:prismatic_cer, :risk, :alert],
      # Monitoring events
      [:prismatic_cer, :monitoring, :check],
      [:prismatic_cer, :monitoring, :alert],
      # Reporting events
      [:prismatic_cer, :reporting, :generated]
    ]

    :telemetry.attach_many(
      "prismatic-cer-handler",
      events,
      &handle_event/4,
      nil
    )
  end

  @doc false
  def handle_event(event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
  end

  # ============================================================================
  # Event Emission Helpers
  # ============================================================================

  @doc """
  Emits a screening start event.
  """
  def emit_screening_start(metadata) do
    :telemetry.execute(
      [:prismatic_cer, :screening, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emits a screening completion event.
  """
  def emit_screening_stop(duration_ms, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :screening, :stop],
      %{duration: duration_ms},
      metadata
    )
  end

  @doc """
  Emits a vetting start event.
  """
  def emit_vetting_start(metadata) do
    :telemetry.execute(
      [:prismatic_cer, :vetting, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emits a vetting completion event.
  """
  def emit_vetting_stop(duration_ms, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :vetting, :stop],
      %{duration: duration_ms},
      metadata
    )
  end

  @doc """
  Emits a risk assessment event.
  """
  def emit_risk_assessment(score, level, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :risk, :assessment],
      %{score: score},
      Map.put(metadata, :level, level)
    )
  end

  @doc """
  Emits a risk alert event.
  """
  def emit_risk_alert(level, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :risk, :alert],
      %{system_time: System.system_time()},
      Map.put(metadata, :level, level)
    )
  end

  @doc """
  Emits a monitoring check event.
  """
  def emit_monitoring_check(entity_id, source, result) do
    :telemetry.execute(
      [:prismatic_cer, :monitoring, :check],
      %{system_time: System.system_time()},
      %{entity_id: entity_id, source: source, result: result}
    )
  end

  @doc """
  Emits a monitoring alert event.
  """
  def emit_monitoring_alert(entity_id, alert_type, details) do
    :telemetry.execute(
      [:prismatic_cer, :monitoring, :alert],
      %{system_time: System.system_time()},
      %{entity_id: entity_id, alert_type: alert_type, details: details}
    )
  end

  @doc """
  Emits a report generation event.
  """
  def emit_report_generated(entity_id, report_type, format) do
    :telemetry.execute(
      [:prismatic_cer, :reporting, :generated],
      %{system_time: System.system_time()},
      %{entity_id: entity_id, report_type: report_type, format: format}
    )
  end

  @doc """
  Emits an OSINT digital profile start event.
  """
  def emit_osint_start(metadata) do
    :telemetry.execute(
      [:prismatic_cer, :osint, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emits an OSINT digital profile completion event.
  """
  def emit_osint_stop(duration_ms, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :osint, :stop],
      %{duration: duration_ms},
      metadata
    )
  end
end
