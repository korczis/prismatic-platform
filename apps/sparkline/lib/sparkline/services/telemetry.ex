defmodule Sparkline.Services.Telemetry do
  @moduledoc """
  Custom telemetry service for application metrics.
  """

  use GenServer
  require Logger

  # Metrics to track
  @metrics [
    # Database metrics
    [:sparkline, :repo, :query],

    # HTTP metrics
    [:phoenix, :endpoint, :stop],
    [:phoenix, :router_dispatch, :stop],
    [:phoenix, :live_view, :mount, :stop],

    # Analysis metrics
    [:sparkline, :analysis, :start],
    [:sparkline, :analysis, :complete],
    [:sparkline, :analysis, :error],

    # API metrics
    [:sparkline, :api, :request],
    [:sparkline, :api, :auth],

    # Business metrics
    [:sparkline, :usage, :event],
    [:sparkline, :billing, :event]
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def emit_analysis_start(metadata) do
    :telemetry.execute(
      [:sparkline, :analysis, :start],
      %{count: 1},
      metadata
    )
  end

  def emit_analysis_complete(metadata) do
    :telemetry.execute(
      [:sparkline, :analysis, :complete],
      %{count: 1},
      metadata
    )
  end

  def emit_analysis_error(metadata) do
    :telemetry.execute(
      [:sparkline, :analysis, :error],
      %{count: 1},
      metadata
    )
  end

  def emit_api_request(metadata) do
    :telemetry.execute(
      [:sparkline, :api, :request],
      %{count: 1},
      metadata
    )
  end

  def emit_api_auth(metadata) do
    :telemetry.execute(
      [:sparkline, :api, :auth],
      %{count: 1},
      metadata
    )
  end

  def emit_usage_event(metadata) do
    :telemetry.execute(
      [:sparkline, :usage, :event],
      %{count: 1},
      metadata
    )
  end

  def emit_billing_event(metadata) do
    :telemetry.execute(
      [:sparkline, :billing, :event],
      %{count: 1},
      metadata
    )
  end

  @impl true
  def init(_opts) do
    # Attach telemetry handlers
    attach_handlers()

    {:ok, %{}}
  end

  defp attach_handlers do
    Enum.each(@metrics, fn event ->
      handler_id = handler_id(event)

      :telemetry.attach(
        handler_id,
        event,
        &__MODULE__.handle_event/4,
        nil
      )
    end)
  end

  defp handler_id(event) do
    # Build handler ID as a string to avoid runtime atom creation
    # The handler ID is used as a unique identifier for telemetry.attach
    "sparkline_telemetry_handler_" <> Enum.join(event, "_")
  end

  # Public to avoid telemetry performance warnings when using function capture
  @doc false
  def handle_event(event, measurements, metadata, _config) do
    # Log the event for now, can be extended to send to external services
    Logger.debug("Telemetry event: #{inspect(event)}",
      measurements: measurements,
      metadata: metadata
    )

    # Future: Send to DataDog, Prometheus, etc.
  end
end
