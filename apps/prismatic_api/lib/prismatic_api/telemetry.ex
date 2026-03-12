defmodule PrismaticApi.Telemetry do
  @moduledoc """
  Telemetry supervisor for the Prismatic API application.

  Provides comprehensive observability through:

  - Periodic measurements (endpoint count, registry health)
  - Request metrics (count, duration, error rate by app/action)
  - Discovery metrics (scan duration, endpoint discovery)

  ## Telemetry Events

  ### Request Events (emitted by TelemetryPlug and DispatchController)

  - `[:prismatic_api, :dispatch, :start]` - Request started
  - `[:prismatic_api, :dispatch, :stop]` - Request completed successfully
  - `[:prismatic_api, :dispatch, :error]` - Request failed

  ### Registry Events (periodic measurements)

  - `[:prismatic_api, :registry, :endpoint_count]` - Number of discovered endpoints
  - `[:prismatic_api, :registry, :scan]` - Registry scan completed

  ## Metrics

  Use `PrismaticApi.Telemetry.metrics/0` to get all defined metrics for reporters.
  """

  use Supervisor

  require Logger

  @spec start_link(term()) :: Supervisor.on_start()
  def start_link(arg) do
    Supervisor.start_link(__MODULE__, arg, name: __MODULE__)
  end

  @impl true
  def init(_arg) do
    # Attach telemetry handlers on init
    attach_handlers()

    children = [
      {:telemetry_poller, measurements: periodic_measurements(), period: 10_000}
    ]

    Supervisor.init(children, strategy: :one_for_one)
  end

  @doc """
  Returns all defined telemetry metrics for this application.

  These metrics can be consumed by reporters like Prometheus, StatsD, etc.
  """
  @spec metrics() :: [Telemetry.Metrics.t()]
  def metrics do
    import Telemetry.Metrics

    [
      # Request metrics
      counter("prismatic_api.dispatch.start.count",
        tags: [:app_name, :action_name, :method],
        description: "Number of API dispatch requests started"
      ),
      counter("prismatic_api.dispatch.stop.count",
        tags: [:app_name, :action_name, :status_code],
        description: "Number of API dispatch requests completed"
      ),
      counter("prismatic_api.dispatch.error.count",
        tags: [:app_name, :action_name, :status_code],
        description: "Number of API dispatch request errors"
      ),

      # Duration metrics
      distribution("prismatic_api.dispatch.stop.duration",
        tags: [:app_name, :action_name],
        unit: {:native, :microsecond},
        description: "Duration of successful API dispatch requests"
      ),
      distribution("prismatic_api.dispatch.error.duration",
        tags: [:app_name, :action_name],
        unit: {:native, :microsecond},
        description: "Duration of failed API dispatch requests"
      ),

      # Summary metrics for percentiles
      summary("prismatic_api.dispatch.stop.duration",
        tags: [:app_name],
        unit: {:native, :microsecond},
        description: "Summary of API dispatch request durations by app"
      ),

      # Registry metrics
      last_value("prismatic_api.registry.endpoint_count.count",
        description: "Number of discovered API endpoints"
      ),

      # Rate limiting metrics
      counter("prismatic_api.rate_limit.exceeded.count",
        tags: [:client_id],
        description: "Number of rate limit exceeded events"
      ),

      # Auth metrics
      counter("prismatic_api.auth.success.count",
        description: "Number of successful authentications"
      ),
      counter("prismatic_api.auth.failure.count",
        tags: [:reason],
        description: "Number of failed authentications"
      )
    ]
  end

  @doc """
  Periodic measurement: emit endpoint count from registry.
  """
  @spec dispatch_count() :: :ok
  def dispatch_count do
    count = PrismaticApi.Discovery.Registry.count()

    :telemetry.execute(
      [:prismatic_api, :registry, :endpoint_count],
      %{count: count},
      %{}
    )
  end

  @doc """
  Periodic measurement: emit registry health status.
  """
  @spec registry_health() :: :ok
  def registry_health do
    status =
      case PrismaticApi.Discovery.Registry.health() do
        :ok -> 1
        _ -> 0
      end

    :telemetry.execute(
      [:prismatic_api, :registry, :health],
      %{status: status},
      %{}
    )
  end

  # Private functions

  @spec periodic_measurements() :: [{module(), atom(), list()}]
  defp periodic_measurements do
    [
      {__MODULE__, :dispatch_count, []},
      {__MODULE__, :registry_health, []}
    ]
  end

  @spec attach_handlers() :: :ok
  defp attach_handlers do
    # Attach handlers for logging significant events
    :telemetry.attach_many(
      "prismatic-api-logger",
      [
        [:prismatic_api, :dispatch, :error],
        [:prismatic_api, :registry, :scan]
      ],
      &__MODULE__.handle_event/4,
      nil
    )

    :ok
  end

  @doc false
  @spec handle_event([atom()], map(), map(), term()) :: :ok
  def handle_event([:prismatic_api, :dispatch, :error], measurements, metadata, _config) do
    Logger.warning(
      "API dispatch error: #{metadata[:app_name]}/#{metadata[:action_name]} " <>
        "status=#{metadata[:status_code]} duration=#{format_duration(measurements[:duration])}",
      metadata
    )
  end

  def handle_event([:prismatic_api, :registry, :scan], measurements, metadata, _config) do
    Logger.info(
      "API registry scan completed: #{metadata[:endpoint_count]} endpoints " <>
        "in #{format_duration(measurements[:duration])}",
      metadata
    )
  end

  def handle_event(_event, _measurements, _metadata, _config) do
    :ok
  end

  @spec format_duration(integer() | nil) :: String.t()
  defp format_duration(nil), do: "N/A"
  defp format_duration(us) when us < 1_000, do: "#{us}us"
  defp format_duration(us) when us < 1_000_000, do: "#{div(us, 1_000)}ms"
  defp format_duration(us), do: "#{Float.round(us / 1_000_000, 2)}s"
end
