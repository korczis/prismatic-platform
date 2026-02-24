defmodule PrismaticTelemetry.MetricsSupervisor do
  @moduledoc """
  Supervisor for telemetry metrics collection processes and handlers.

  Manages the lifecycle of telemetry handlers, structured logging,
  and metrics reporters.
  """

  use Supervisor

  def start_link(init_arg) do
    Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @impl true
  def init(_init_arg) do
    children = [
      # Registry for tracking metrics state
      {Registry, keys: :unique, name: PrismaticTelemetry.MetricsRegistry},

      # Error tracker GenServer
      {PrismaticTelemetry.ErrorTracker, []},

      # Event aggregator for metrics
      {PrismaticTelemetry.EventAggregator, []},

      # Prometheus metrics reporter (if configured)
      maybe_prometheus_reporter(),

      # StatsD reporter (if configured)
      maybe_statsd_reporter()
    ]
    |> Enum.reject(&is_nil/1)

    # Attach structured logging handlers
    :ok = PrismaticTelemetry.StructuredLogger.attach_handlers()

    Supervisor.init(children, strategy: :one_for_one)
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec maybe_prometheus_reporter() :: term() | nil
  defp maybe_prometheus_reporter do
    case Application.get_env(:prismatic_telemetry, :prometheus) do
      config when is_list(config) ->
        {PrismaticTelemetry.PrometheusReporter, config}

      _ ->
        nil
    end
  end

  @spec maybe_statsd_reporter() :: term() | nil
  defp maybe_statsd_reporter do
    case Application.get_env(:prismatic_telemetry, :statsd) do
      config when is_list(config) ->
        {PrismaticTelemetry.StatsdReporter, config}

      _ ->
        nil
    end
  end
end
