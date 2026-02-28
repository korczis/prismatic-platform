defmodule PrismaticCer.Telemetry do
  @moduledoc """
  Telemetry integration for CER compliance platform.

  Emits events for:
  - Screening operations
  - Vetting operations
  - Risk assessments
  - Monitoring checks
  - Report generation
  - Dashboard metrics updates

  ## Event Prefixes

  - `[:prismatic_cer, :screening, ...]`
  - `[:prismatic_cer, :vetting, ...]`
  - `[:prismatic_cer, :risk, ...]`
  - `[:prismatic_cer, :monitoring, ...]`
  - `[:prismatic_cer, :reporting, ...]`
  - `[:prismatic_cer, :dashboard, ...]`
  - `[:prismatic_cer, :sanctions, ...]`
  - `[:prismatic_cer, :tax_authority, ...]`

  ## PubSub Topics

  The telemetry handler broadcasts to these PubSub topics for LiveView integration:
  - `cer:metrics` - Dashboard metrics updates
  - `cer:alerts` - New alert notifications
  - `cer:screening` - Screening completion events
  - `cer:vetting` - Vetting completion events
  """

  use GenServer

  require Logger

  @pubsub PrismaticClaude.PubSub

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
      [:prismatic_cer, :reporting, :generated],
      # Dashboard events (new)
      [:prismatic_cer, :dashboard, :metrics_update],
      # Sanctions screening events (ARCHER SUPREME)
      [:prismatic_cer, :sanctions, :start],
      [:prismatic_cer, :sanctions, :stop],
      # Tax Authority events (ARCHER SUPREME)
      [:prismatic_cer, :tax_authority, :start],
      [:prismatic_cer, :tax_authority, :stop]
    ]

    :telemetry.attach_many(
      "prismatic-cer-handler",
      events,
      fn event, measurements, metadata, config ->
        handle_event(event, measurements, metadata, config)
      end,
      nil
    )
  end

  @doc false
  def handle_event([:prismatic_cer, :screening, :stop] = event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
    # Broadcast to LiveView dashboard
    broadcast_screening_complete(metadata)
  end

  def handle_event([:prismatic_cer, :vetting, :stop] = event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
    # Broadcast to LiveView dashboard
    broadcast_vetting_complete(metadata)
  end

  def handle_event([:prismatic_cer, :risk, :alert] = event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
    # Broadcast alert to LiveView dashboard
    broadcast_alert(metadata)
  end

  def handle_event([:prismatic_cer, :monitoring, :alert] = event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
    # Broadcast monitoring alert to LiveView dashboard
    broadcast_alert(metadata)
  end

  def handle_event([:prismatic_cer, :dashboard, :metrics_update] = event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
    # Broadcast metrics update to LiveView dashboard
    broadcast_metrics(metadata)
  end

  def handle_event(event, measurements, metadata, _config) do
    Logger.debug("CER Event: #{inspect(event)}, measurements: #{inspect(measurements)}, metadata: #{inspect(metadata)}")
  end

  # ============================================================================
  # PubSub Broadcasting (LiveView Integration)
  # ============================================================================

  defp broadcast_screening_complete(metadata) do
    Phoenix.PubSub.broadcast(@pubsub, "cer:screening", {:screening_complete, metadata})
  rescue
    _ -> :ok
  end

  defp broadcast_vetting_complete(metadata) do
    Phoenix.PubSub.broadcast(@pubsub, "cer:vetting", {:vetting_complete, metadata})
  rescue
    _ -> :ok
  end

  defp broadcast_alert(metadata) do
    alert = %{
      message: Map.get(metadata, :message, "New alert"),
      level: Map.get(metadata, :level, :medium),
      entity_id: Map.get(metadata, :entity_id),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Phoenix.PubSub.broadcast(@pubsub, "cer:alerts", {:cer_alert, alert})
  rescue
    _ -> :ok
  end

  defp broadcast_metrics(metadata) do
    Phoenix.PubSub.broadcast(@pubsub, "cer:metrics", {:cer_metrics, metadata})
  rescue
    _ -> :ok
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

  @doc """
  Emits a dashboard metrics update event.

  This triggers a PubSub broadcast to update all connected LiveView dashboards.
  """
  def emit_dashboard_metrics_update(metrics) do
    :telemetry.execute(
      [:prismatic_cer, :dashboard, :metrics_update],
      %{system_time: System.system_time()},
      metrics
    )
  end

  @doc """
  Broadcasts dashboard metrics directly to PubSub without going through telemetry.

  Use this for immediate dashboard updates when telemetry is not needed.
  """
  def broadcast_dashboard_metrics(metrics) do
    broadcast_metrics(metrics)
  end

  # ============================================================================
  # Sanctions Screening Events (ARCHER SUPREME Enhancement)
  # ============================================================================

  @doc """
  Emits a sanctions screening start event.
  """
  def emit_sanctions_start(metadata) do
    :telemetry.execute(
      [:prismatic_cer, :sanctions, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emits a sanctions screening completion event.
  """
  def emit_sanctions_stop(duration_ms, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :sanctions, :stop],
      %{duration: duration_ms},
      metadata
    )
  end

  # ============================================================================
  # Tax Authority Events (ARCHER SUPREME Enhancement)
  # ============================================================================

  @doc """
  Emits a tax authority check start event.
  """
  def emit_tax_check_start(metadata) do
    :telemetry.execute(
      [:prismatic_cer, :tax_authority, :start],
      %{system_time: System.system_time()},
      metadata
    )
  end

  @doc """
  Emits a tax authority check completion event.
  """
  def emit_tax_check_stop(duration_ms, metadata) do
    :telemetry.execute(
      [:prismatic_cer, :tax_authority, :stop],
      %{duration: duration_ms},
      metadata
    )
  end
end
