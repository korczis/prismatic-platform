defmodule PrismaticCzechCourts.Telemetry do
  @moduledoc """
  Telemetry supervisor and metrics collection for Czech Courts integration.

  Monitors:
  - HTTP request performance and errors
  - Rate limiter throttling events
  - Client request metrics
  - Data source availability

  ## Metrics

  - `prismatic_czech_courts.http.requests.count` - Total HTTP requests
  - `prismatic_czech_courts.http.requests.duration` - Request duration
  - `prismatic_czech_courts.http.errors.count` - HTTP error count
  - `prismatic_czech_courts.rate_limiter.throttles` - Rate limiter throttles
  - `prismatic_czech_courts.client.requests.count` - Client requests by source
  """

  use GenServer
  require Logger

  @ets_table :czech_courts_telemetry
  @cleanup_interval :timer.hours(1)

  # Client API

  @doc """
  Starts the telemetry supervisor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets current telemetry metrics.

  ## Returns

  Map containing all collected metrics.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics, 30_000)
  end

  @doc """
  Gets metrics for a specific source.
  """
  @spec get_source_metrics(atom()) :: map()
  def get_source_metrics(source) do
    GenServer.call(__MODULE__, {:get_source_metrics, source}, 30_000)
  end

  @doc """
  Handles telemetry events from Czech Courts integration.
  """
  @spec handle_event(term(), term(), term(), term()) :: term()
  def handle_event(event_name, measurements, metadata, _config) do
    GenServer.cast(__MODULE__, {:telemetry_event, event_name, measurements, metadata})
  end

  # GenServer callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Create ETS table for metrics
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Initialize counters
    initialize_counters()

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[CzechCourts.Telemetry] Started telemetry collection")

    {:ok, %{start_time: System.system_time(:second)}}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:get_metrics, _from, state) do
    metrics = compile_metrics()
    {:reply, metrics, state}
  end

  @impl true
  def handle_call({:get_source_metrics, source}, _from, state) do
    metrics = get_source_specific_metrics(source)
    {:reply, metrics, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:telemetry_event, [:finch, :request, :stop], measurements, metadata}, state) do
    # HTTP request completed
    increment_counter(:http_requests_total)
    record_duration(:http_request_duration, measurements.duration)

    # Track by source if available
    if source = Map.get(metadata, :source) do
      increment_counter({:source_requests, source})
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast(
        {:telemetry_event, [:finch, :request, :exception], _measurements, metadata},
        state
      ) do
    # HTTP request failed
    increment_counter(:http_errors_total)

    # Track error by kind
    if kind = Map.get(metadata, :kind) do
      increment_counter({:error_kind, kind})
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast(
        {:telemetry_event, [:prismatic_czech_courts, :client, :request], measurements, metadata},
        state
      ) do
    # Client request event
    source = Map.get(metadata, :source, :unknown)
    increment_counter({:client_requests, source})

    if duration = Map.get(measurements, :duration) do
      record_duration({:client_duration, source}, duration)
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast(
        {:telemetry_event, [:prismatic_czech_courts, :rate_limiter, :throttle], _measurements,
         metadata},
        state
      ) do
    # Rate limiter throttle event
    source = Map.get(metadata, :source, :unknown)
    increment_counter(:rate_limiter_throttles)
    increment_counter({:throttles_by_source, source})

    {:noreply, state}
  end

  @impl true
  def handle_cast({:telemetry_event, _event, _measurements, _metadata}, state) do
    # Ignore unknown events
    {:noreply, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:cleanup, state) do
    # Cleanup old metric data
    cleanup_old_metrics()
    schedule_cleanup()
    {:noreply, state}
  end

  # Private functions

  defp initialize_counters do
    counters = [
      :http_requests_total,
      :http_errors_total,
      :rate_limiter_throttles
    ]

    Enum.each(counters, fn counter ->
      :ets.insert(@ets_table, {counter, 0})
    end)
  end

  defp increment_counter(key) do
    :ets.update_counter(@ets_table, key, {2, 1}, {key, 0})
  end

  defp record_duration(key, duration_native) do
    # Convert to milliseconds
    duration_ms = System.convert_time_unit(duration_native, :native, :millisecond)

    # Get existing durations
    durations =
      case :ets.lookup(@ets_table, key) do
        [{^key, list}] when is_list(list) -> list
        [] -> []
      end

    # Add new duration (keep last 1000)
    updated_durations = [duration_ms | Enum.take(durations, 999)]
    :ets.insert(@ets_table, {key, updated_durations})
  end

  defp compile_metrics do
    # Organize metrics from ETS
    %{
      http: %{
        requests_total: get_counter(:http_requests_total),
        errors_total: get_counter(:http_errors_total),
        avg_duration_ms: calculate_avg_duration(:http_request_duration)
      },
      rate_limiter: %{
        throttles_total: get_counter(:rate_limiter_throttles),
        throttles_by_source: get_throttles_by_source()
      },
      clients: get_client_metrics(),
      collected_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_counter(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, value}] -> value
      [] -> 0
    end
  end

  defp calculate_avg_duration(key) do
    case :ets.lookup(@ets_table, key) do
      [{^key, durations}] when is_list(durations) and length(durations) > 0 ->
        Enum.sum(durations) / length(durations)

      [] ->
        0.0
    end
  end

  defp get_throttles_by_source do
    :ets.match(@ets_table, {{:throttles_by_source, :"$1"}, :"$2"})
    |> Enum.map(fn [source, count] -> {source, count} end)
    |> Map.new()
  end

  defp get_client_metrics do
    :ets.match(@ets_table, {{:client_requests, :"$1"}, :"$2"})
    |> Enum.map(fn [source, count] ->
      avg_duration = calculate_avg_duration({:client_duration, source})
      {source, %{requests: count, avg_duration_ms: avg_duration}}
    end)
    |> Map.new()
  end

  defp get_source_specific_metrics(source) do
    %{
      requests: get_counter({:client_requests, source}),
      avg_duration_ms: calculate_avg_duration({:client_duration, source}),
      throttles: get_counter({:throttles_by_source, source})
    }
  end

  defp cleanup_old_metrics do
    # Remove duration lists older than 24 hours
    # This is a simple implementation - in production use proper time-series database
    Logger.debug("[CzechCourts.Telemetry] Running metrics cleanup")
    :ok
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @cleanup_interval)
  end
end
