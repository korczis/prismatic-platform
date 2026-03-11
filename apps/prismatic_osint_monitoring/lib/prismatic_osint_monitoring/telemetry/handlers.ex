defmodule PrismaticOsintMonitoring.Telemetry.Handlers do
  @moduledoc """
  Telemetry event handlers for OSINT operations.

  Attaches handlers to all OSINT telemetry events and processes them
  for metrics collection, logging, and alerting.
  """

  use GenServer

  require Logger

  @events [
    [:prismatic, :osint, :investigation, :start],
    [:prismatic, :osint, :investigation, :stop],
    [:prismatic, :osint, :investigation, :exception],
    [:prismatic, :osint, :provider, :start],
    [:prismatic, :osint, :provider, :stop],
    [:prismatic, :osint, :provider, :exception],
    [:prismatic, :osint, :source, :search, :start],
    [:prismatic, :osint, :source, :search, :stop],
    [:prismatic, :osint, :rate_limit, :hit],
    [:prismatic, :osint, :rate_limit, :wait],
    [:prismatic, :osint, :adapter, :health_check, :start],
    [:prismatic, :osint, :adapter, :health_check, :stop]
  ]

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.debug("Attaching telemetry handlers for OSINT events")

    Enum.each(@events, fn event ->
      handler_id = telemetry_handler_id(event)

      # Detach any existing handler first to prevent :already_exists errors
      # on GenServer restart (e.g., after crash or during tests).
      :telemetry.detach(handler_id)

      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_event/4,
        nil
      )
    end)

    Logger.debug("Attached #{length(@events)} telemetry event handlers")

    {:ok, %{}}
  end

  @impl true
  def terminate(_reason, _state) do
    Logger.info("Detaching telemetry handlers")

    Enum.each(@events, fn event ->
      :telemetry.detach(telemetry_handler_id(event))
    end)

    :ok
  end

  ## Event Handlers

  @spec handle_event([atom()], map(), map(), any()) :: :ok
  def handle_event(
        [:prismatic, :osint, :investigation, :start] = event,
        _measurements,
        metadata,
        _config
      ) do
    Logger.debug("Investigation started",
      source: Map.get(metadata, :source),
      type: Map.get(metadata, :type),
      event: event
    )

    :ok
  end

  def handle_event(
        [:prismatic, :osint, :investigation, :stop] = event,
        measurements,
        metadata,
        _config
      ) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.info("Investigation completed",
      source: Map.get(metadata, :source),
      type: Map.get(metadata, :type),
      duration_ms: duration_ms,
      findings_count: Map.get(metadata, :findings_count),
      event: event
    )

    # Check for slow investigations (> 30s)
    if duration_ms > 30_000 do
      PrismaticOsintMonitoring.AlertManager.send_alert(
        :warning,
        "Slow OSINT investigation detected",
        %{
          source: Map.get(metadata, :source),
          duration_ms: duration_ms,
          threshold_ms: 30_000
        }
      )
    end

    :ok
  end

  def handle_event(
        [:prismatic, :osint, :investigation, :exception] = event,
        _measurements,
        metadata,
        _config
      ) do
    Logger.error("Investigation failed",
      source: Map.get(metadata, :source),
      type: Map.get(metadata, :type),
      error: Map.get(metadata, :kind),
      reason: inspect(Map.get(metadata, :reason)),
      stacktrace: Map.get(metadata, :stacktrace),
      event: event
    )

    # Send alert for investigation failures
    PrismaticOsintMonitoring.AlertManager.send_alert(
      :error,
      "OSINT investigation failure",
      %{
        source: Map.get(metadata, :source),
        error_type: Map.get(metadata, :kind),
        error_reason: inspect(Map.get(metadata, :reason))
      }
    )

    :ok
  end

  def handle_event(
        [:prismatic, :osint, :provider, :stop] = event,
        measurements,
        metadata,
        _config
      ) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)

    Logger.debug("Provider request completed",
      provider: Map.get(metadata, :provider),
      duration_ms: duration_ms,
      findings_count: Map.get(metadata, :findings_count),
      event: event
    )

    :ok
  end

  def handle_event(
        [:prismatic, :osint, :rate_limit, :hit] = event,
        _measurements,
        metadata,
        _config
      ) do
    Logger.warning("Rate limit hit",
      source: Map.get(metadata, :source),
      event: event
    )

    :ok
  end

  def handle_event(
        [:prismatic, :osint, :rate_limit, :wait] = event,
        measurements,
        metadata,
        _config
      ) do
    wait_ms = Map.get(measurements, :wait_duration, 0)

    Logger.info("Rate limit wait",
      source: Map.get(metadata, :source),
      wait_ms: wait_ms,
      event: event
    )

    :ok
  end

  def handle_event(
        [:prismatic, :osint, :adapter, :health_check, :stop] = event,
        measurements,
        metadata,
        _config
      ) do
    duration_ms = System.convert_time_unit(measurements.duration, :native, :millisecond)
    status = Map.get(metadata, :status)

    Logger.debug("Adapter health check completed",
      adapter: Map.get(metadata, :adapter),
      status: status,
      duration_ms: duration_ms,
      event: event
    )

    # Alert on unhealthy adapters
    if status == :unhealthy do
      PrismaticOsintMonitoring.AlertManager.send_alert(
        :warning,
        "OSINT adapter unhealthy",
        %{
          adapter: Map.get(metadata, :adapter),
          status: status
        }
      )
    end

    :ok
  end

  def handle_event(event, _measurements, _metadata, _config) do
    Logger.debug("Unhandled telemetry event", event: event)
    :ok
  end

  ## Private Functions

  defp telemetry_handler_id(event) do
    "#{__MODULE__}-#{Enum.join(event, "-")}"
  end
end
