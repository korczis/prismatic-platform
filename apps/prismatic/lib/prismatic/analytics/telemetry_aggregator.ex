defmodule Prismatic.Analytics.TelemetryAggregator do
  @moduledoc """
  Telemetry event aggregator for real-time analytics.

  Collects and aggregates telemetry events into time-windowed metrics for:
  - System throughput (operations/second)
  - Error rates (errors/total operations)
  - Response times (milliseconds)
  - Event distribution by type
  - Performance trends over time

  ## Architecture

  Uses ETS tables for fast metric aggregation:
  - `:telemetry_events` - Raw event storage (circular buffer)
  - `:telemetry_metrics` - Aggregated metrics by time window
  - `:telemetry_counters` - Fast counters for throughput

  ## Time Windows

  - `:minute` - Last 60 seconds
  - `:hour` - Last 60 minutes
  - `:day` - Last 24 hours

  ## Usage

      # Start aggregator
      {:ok, _pid} = TelemetryAggregator.start_link([])

      # Query metrics
      {:ok, throughput} = TelemetryAggregator.get_throughput(:minute)
      {:ok, error_rate} = TelemetryAggregator.get_error_rate(:hour)
      {:ok, response_time} = TelemetryAggregator.get_response_time(:minute)

  ## Telemetry Events

  Subscribes to:
  - `[:prismatic, :*, :*, :stop]` - All operation completion events
  - `[:prismatic, :*, :*, :exception]` - All error events
  """

  use GenServer
  require Logger

  @table_events :telemetry_events
  @table_metrics :telemetry_metrics
  @table_counters :telemetry_counters

  # Circular buffer size (keep last 10k events)
  @max_events 10_000

  # Metric retention (keep last 24 hours)
  @max_metric_age_ms :timer.hours(24)

  ## Client API

  @doc """
  Starts the telemetry aggregator.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Gets system throughput for given timeframe.

  Returns operations per second.
  """
  @spec get_throughput(:minute | :hour | :day) :: {:ok, float()} | {:error, term()}
  def get_throughput(timeframe) do
    GenServer.call(__MODULE__, {:get_throughput, timeframe}, 30_000)
  end

  @doc """
  Gets error rate for given timeframe.

  Returns ratio of errors to total operations (0.0 - 1.0).
  """
  @spec get_error_rate(:minute | :hour | :day) :: {:ok, float()} | {:error, term()}
  def get_error_rate(timeframe) do
    GenServer.call(__MODULE__, {:get_error_rate, timeframe}, 30_000)
  end

  @doc """
  Gets average response time for given timeframe.

  Returns milliseconds.
  """
  @spec get_response_time(:minute | :hour | :day) :: {:ok, float()} | {:error, term()}
  def get_response_time(timeframe) do
    GenServer.call(__MODULE__, {:get_response_time, timeframe}, 30_000)
  end

  @doc """
  Gets event distribution by type for given timeframe.
  """
  @spec get_event_distribution(:minute | :hour | :day) :: {:ok, map()} | {:error, term()}
  def get_event_distribution(timeframe) do
    GenServer.call(__MODULE__, {:get_event_distribution, timeframe}, 30_000)
  end

  @doc """
  Gets performance trends comparing current to previous period.
  """
  @spec get_performance_trends(:minute | :hour | :day) :: {:ok, map()} | {:error, term()}
  def get_performance_trends(timeframe) do
    GenServer.call(__MODULE__, {:get_performance_trends, timeframe}, 30_000)
  end

  @doc """
  Records a custom metric.
  """
  @spec record_metric(atom(), number()) :: :ok
  def record_metric(metric_name, value) do
    GenServer.cast(__MODULE__, {:record_metric, metric_name, value})
  end

  @doc """
  Gets error trends with historical comparison.
  """
  @spec get_error_trends(:minute | :hour | :day) :: {:ok, map()} | {:error, term()}
  def get_error_trends(timeframe) do
    GenServer.call(__MODULE__, {:get_error_trends, timeframe}, 30_000)
  end

  @doc """
  Gets throughput trends with historical comparison.
  """
  @spec get_throughput_trends(:minute | :hour | :day) :: {:ok, map()} | {:error, term()}
  def get_throughput_trends(timeframe) do
    GenServer.call(__MODULE__, {:get_throughput_trends, timeframe}, 30_000)
  end

  @doc """
  Gets recent events with details.
  """
  @spec get_recent_events(pos_integer()) :: {:ok, [map()]} | {:error, term()}
  def get_recent_events(limit \\ 50) do
    GenServer.call(__MODULE__, {:get_recent_events, limit}, 30_000)
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@table_events, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@table_metrics, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@table_counters, [:set, :public, :named_table, write_concurrency: true])

    # Initialize counters
    :ets.insert(@table_counters, {:event_count, 0})
    :ets.insert(@table_counters, {:error_count, 0})

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_old_events, :timer.minutes(5))

    # Schedule periodic metric aggregation
    Process.send_after(self(), :aggregate_metrics, :timer.seconds(10))

    Logger.info("TelemetryAggregator started")

    {:ok, %{start_time: System.monotonic_time(:millisecond)}}
  end

  @impl true
  def handle_call({:get_throughput, timeframe}, _from, state) do
    result = calculate_throughput(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_error_rate, timeframe}, _from, state) do
    result = calculate_error_rate(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_response_time, timeframe}, _from, state) do
    result = calculate_response_time(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_event_distribution, timeframe}, _from, state) do
    result = get_event_dist(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_performance_trends, timeframe}, _from, state) do
    result = calculate_trends(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_error_trends, timeframe}, _from, state) do
    result = calculate_error_trends(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_throughput_trends, timeframe}, _from, state) do
    result = calculate_throughput_trends(timeframe)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_recent_events, limit}, _from, state) do
    result = get_recent_events_list(limit)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_cast({:record_metric, metric_name, value}, state) do
    timestamp = System.system_time(:millisecond)
    :ets.insert(@table_events, {{metric_name, timestamp}, value})
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup_old_events, state) do
    cleanup_old_events()
    Process.send_after(self(), :cleanup_old_events, :timer.minutes(5))
    {:noreply, state}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    aggregate_metrics()
    Process.send_after(self(), :aggregate_metrics, :timer.seconds(10))
    {:noreply, state}
  end

  ## Private Functions

  defp attach_telemetry_handlers do
    # Attach to all operation completion events
    events = [
      [:prismatic, :llm, :request, :stop],
      [:prismatic, :storage, :operation, :stop],
      [:prismatic, :osint, :query, :stop],
      [:prismatic, :validation, :execution, :stop],
      [:phoenix, :endpoint, :stop]
    ]

    :telemetry.attach_many(
      "#{__MODULE__}-events",
      events,
      &__MODULE__.handle_event/4,
      nil
    )

    # Attach to error events
    error_events = [
      [:prismatic, :llm, :request, :exception],
      [:prismatic, :storage, :operation, :exception],
      [:prismatic, :osint, :query, :exception]
    ]

    :telemetry.attach_many(
      "#{__MODULE__}-errors",
      error_events,
      &__MODULE__.handle_error_event/4,
      nil
    )
  end

  @spec handle_event(term(), term(), term(), term()) :: term()
  def handle_event(_event_name, measurements, metadata, _config) do
    # Skip if tables don't exist yet (during startup)
    unless table_exists?(@table_events) and table_exists?(@table_counters) do
      :ok
    else
      timestamp = System.system_time(:millisecond)
      # Convert from native to milliseconds
      duration_ms = Map.get(measurements, :duration, 0) / 1_000_000

      # Store event
      event_id = {timestamp, :erlang.unique_integer([:monotonic])}

      event_data = %{
        timestamp: timestamp,
        duration_ms: duration_ms,
        type: extract_event_type(metadata),
        metadata: metadata
      }

      :ets.insert(@table_events, {event_id, event_data})

      # Increment counter
      :ets.update_counter(@table_counters, :event_count, {2, 1}, {:event_count, 0})

      # Trim events if needed
      trim_events_if_needed()
    end
  end

  @spec handle_error_event(term(), term(), term(), term()) :: term()
  def handle_error_event(_event_name, _measurements, metadata, _config) do
    # Skip if tables don't exist yet (during startup)
    unless table_exists?(@table_events) and table_exists?(@table_counters) do
      :ok
    else
      timestamp = System.system_time(:millisecond)

      # Store error event
      event_id = {timestamp, :erlang.unique_integer([:monotonic])}

      event_data = %{
        timestamp: timestamp,
        type: :error,
        error_type: extract_error_type(metadata),
        metadata: metadata
      }

      :ets.insert(@table_events, {event_id, event_data})

      # Increment error counter
      :ets.update_counter(@table_counters, :error_count, {2, 1}, {:error_count, 0})

      # Also increment total event count
      :ets.update_counter(@table_counters, :event_count, {2, 1}, {:event_count, 0})
    end
  end

  defp extract_event_type(metadata) do
    cond do
      Map.has_key?(metadata, :society_id) -> :society
      Map.has_key?(metadata, :agent_id) -> :agent
      Map.has_key?(metadata, :modality) -> :modality
      Map.has_key?(metadata, :trait) -> :trait
      Map.has_key?(metadata, :frame_id) -> :blackboard
      true -> :system
    end
  end

  defp extract_error_type(metadata) do
    Map.get(metadata, :kind) || Map.get(metadata, :reason) || :unknown
  end

  defp table_exists?(table_name) do
    :ets.whereis(table_name) != :undefined
  rescue
    _ -> false
  end

  defp trim_events_if_needed do
    event_count = :ets.info(@table_events, :size)

    if event_count > @max_events do
      # Get oldest events
      events = :ets.tab2list(@table_events)
      sorted = Enum.sort_by(events, fn {{timestamp, _}, _} -> timestamp end)
      to_delete = Enum.take(sorted, event_count - @max_events)

      Enum.each(to_delete, fn {key, _} ->
        :ets.delete(@table_events, key)
      end)
    end
  end

  defp cleanup_old_events do
    cutoff = System.system_time(:millisecond) - @max_metric_age_ms

    :ets.foldl(
      fn {{timestamp, _} = key, _value}, acc ->
        if timestamp < cutoff do
          :ets.delete(@table_events, key)
        end

        acc
      end,
      0,
      @table_events
    )
  end

  defp aggregate_metrics do
    now = System.system_time(:millisecond)

    # Aggregate for each timeframe
    [:minute, :hour, :day]
    |> Enum.each(fn timeframe ->
      metrics = %{
        throughput: calculate_throughput(timeframe),
        error_rate: calculate_error_rate(timeframe),
        response_time: calculate_response_time(timeframe),
        event_distribution: get_event_dist(timeframe),
        timestamp: now
      }

      :ets.insert(@table_metrics, {timeframe, metrics})
    end)
  end

  defp calculate_throughput(timeframe) do
    {start_time, duration_seconds} = get_timeframe_window(timeframe)
    events = get_events_in_window(start_time)

    if duration_seconds > 0 do
      Enum.count(events) / duration_seconds
    else
      0.0
    end
  end

  defp calculate_error_rate(timeframe) do
    {start_time, _duration} = get_timeframe_window(timeframe)
    events = get_events_in_window(start_time)

    total = Enum.count(events)
    errors = Enum.count(events, fn {_, data} -> data.type == :error end)

    if total > 0 do
      errors / total
    else
      0.0
    end
  end

  defp calculate_response_time(timeframe) do
    {start_time, _duration} = get_timeframe_window(timeframe)
    events = get_events_in_window(start_time)

    durations =
      events
      |> Enum.filter(fn {_, data} -> Map.has_key?(data, :duration_ms) end)
      |> Enum.map(fn {_, data} -> data.duration_ms end)

    case durations do
      [] -> 0.0
      [_ | _] -> Enum.sum(durations) / Enum.count(durations)
    end
  end

  defp get_event_dist(timeframe) do
    {start_time, _duration} = get_timeframe_window(timeframe)
    events = get_events_in_window(start_time)

    events
    |> Enum.map(fn {_, data} -> data.type end)
    |> Enum.frequencies()
  end

  defp calculate_trends(timeframe) do
    # Get current period metrics
    current_metrics =
      case :ets.lookup(@table_metrics, timeframe) do
        [{^timeframe, metrics}] when is_map(metrics) ->
          %{
            throughput: Map.get(metrics, :throughput, 0.0),
            error_rate: Map.get(metrics, :error_rate, 0.0),
            response_time: Map.get(metrics, :response_time, 0.0),
            event_distribution: Map.get(metrics, :event_distribution, %{}),
            timestamp: Map.get(metrics, :timestamp, nil)
          }

        [] ->
          Logger.warning("Missing metrics for timeframe: #{inspect(timeframe)}")

          :telemetry.execute(
            [:prismatic, :analytics, :telemetry_aggregator, :missing_metric],
            %{timeframe: timeframe},
            %{module: __MODULE__}
          )

          %{
            throughput: 0.0,
            error_rate: 0.0,
            response_time: 0.0,
            event_distribution: %{},
            timestamp: nil
          }
      end

    # Get previous period metrics (stored under timeframe_prev key)
    prev_key = :"#{timeframe}_prev"

    previous_metrics =
      case :ets.lookup(@table_metrics, prev_key) do
        [{^prev_key, metrics}] when is_map(metrics) ->
          %{
            throughput: Map.get(metrics, :throughput, 0.0),
            error_rate: Map.get(metrics, :error_rate, 0.0),
            response_time: Map.get(metrics, :response_time, 0.0),
            event_distribution: Map.get(metrics, :event_distribution, %{}),
            timestamp: Map.get(metrics, :timestamp, nil)
          }

        [] ->
          Logger.warning("Missing previous metrics for timeframe: #{inspect(prev_key)}")

          :telemetry.execute(
            [:prismatic, :analytics, :telemetry_aggregator, :missing_prev_metric],
            %{timeframe: prev_key},
            %{module: __MODULE__}
          )

          current_metrics
      end

    # Calculate trends
    %{
      throughput_trend:
        calculate_trend(
          Map.get(current_metrics, :throughput, 0.0),
          Map.get(previous_metrics, :throughput, 0.0)
        ),
      error_trend:
        calculate_trend(
          Map.get(current_metrics, :error_rate, 0.0),
          Map.get(previous_metrics, :error_rate, 0.0)
        ),
      response_time_trend:
        calculate_trend(
          Map.get(current_metrics, :response_time, 0.0),
          Map.get(previous_metrics, :response_time, 0.0)
        ),
      # Would require resource monitoring integration
      resource_trend: :stable
    }
  end

  defp calculate_trend(current, previous) when current > previous * 1.1, do: :increasing
  defp calculate_trend(current, previous) when current < previous * 0.9, do: :decreasing
  defp calculate_trend(_, _), do: :stable

  defp get_timeframe_window(:minute) do
    now = System.system_time(:millisecond)
    {now - :timer.seconds(60), 60}
  end

  defp get_timeframe_window(:hour) do
    now = System.system_time(:millisecond)
    {now - :timer.minutes(60), 3600}
  end

  defp get_timeframe_window(:day) do
    now = System.system_time(:millisecond)
    {now - :timer.hours(24), 86_400}
  end

  defp get_events_in_window(start_time) do
    :ets.select(@table_events, [
      {{{:"$1", :_}, :"$2"}, [{:>=, :"$1", start_time}], [{{:"$1", :"$2"}}]}
    ])
  end

  defp calculate_error_trends(timeframe) do
    {start_time, _duration} = get_timeframe_window(timeframe)
    events = get_events_in_window(start_time)

    errors = Enum.filter(events, fn {_, data} -> data.type == :error end)

    # Calculate current error rate
    total = Enum.count(events)
    error_count = Enum.count(errors)
    current_rate = if total > 0, do: error_count / total, else: 0.0

    # Get error types distribution
    error_types =
      errors
      |> Enum.map(fn {_, data} -> Map.get(data, :error_type, :unknown) end)
      |> Enum.frequencies()

    # Calculate peak errors in sub-windows
    peak_errors = calculate_peak_errors(events, timeframe)

    # Determine trend
    trend =
      case :ets.lookup(@table_metrics, :"#{timeframe}_error_rate_prev") do
        [{_, prev_rate}] when current_rate > prev_rate * 1.1 -> :increasing
        [{_, prev_rate}] when current_rate < prev_rate * 0.9 -> :decreasing
        _ -> :stable
      end

    # Store current rate for next comparison
    :ets.insert(@table_metrics, {:"#{timeframe}_error_rate_prev", current_rate})

    %{
      current_rate: current_rate,
      trend: trend,
      peak_errors: peak_errors,
      error_types: error_types
    }
  end

  defp calculate_throughput_trends(timeframe) do
    {start_time, duration_seconds} = get_timeframe_window(timeframe)
    events = get_events_in_window(start_time)

    # Calculate current throughput
    event_count = Enum.count(events)
    current_rate = if duration_seconds > 0, do: event_count / duration_seconds, else: 0.0

    # Calculate peak throughput in sub-windows
    peak_throughput = calculate_peak_throughput(events, timeframe)

    # Calculate average throughput
    average_throughput = calculate_average_throughput(events, duration_seconds)

    # Determine trend
    trend =
      case :ets.lookup(@table_metrics, :"#{timeframe}_throughput_prev") do
        [{_, prev_rate}] when current_rate > prev_rate * 1.1 -> :increasing
        [{_, prev_rate}] when current_rate < prev_rate * 0.9 -> :decreasing
        _ -> :stable
      end

    # Store current rate for next comparison
    :ets.insert(@table_metrics, {:"#{timeframe}_throughput_prev", current_rate})

    %{
      current_rate: current_rate,
      trend: trend,
      peak_throughput: peak_throughput,
      average_throughput: average_throughput
    }
  end

  defp get_recent_events_list(limit) do
    # Get all events sorted by timestamp (newest first)
    events = :ets.tab2list(@table_events)

    events
    |> Enum.sort_by(fn {{timestamp, _}, _} -> timestamp end, :desc)
    |> Enum.take(limit)
    |> Enum.map(fn {{timestamp, _}, data} ->
      Map.put(data, :timestamp, timestamp)
    end)
  end

  defp calculate_peak_errors(events, timeframe) do
    # Divide timeframe into smaller windows and find peak
    window_size =
      case timeframe do
        # 10 second windows
        :minute -> 10_000
        # 1 minute windows
        :hour -> 60_000
        # 1 hour windows
        :day -> 3_600_000
      end

    errors = Enum.filter(events, fn {_, data} -> data.type == :error end)

    if Enum.empty?(errors) do
      0
    else
      errors
      |> Enum.group_by(fn {timestamp, _} -> div(timestamp, window_size) end)
      |> Enum.map(fn {_, window_errors} -> Enum.count(window_errors) end)
      |> Enum.max()
    end
  end

  defp calculate_peak_throughput(events, timeframe) do
    # Divide timeframe into smaller windows and find peak
    window_size =
      case timeframe do
        # 10 second windows
        :minute -> 10_000
        # 1 minute windows
        :hour -> 60_000
        # 1 hour windows
        :day -> 3_600_000
      end

    window_duration_seconds = window_size / 1000

    if Enum.empty?(events) do
      0.0
    else
      events
      |> Enum.group_by(fn {timestamp, _} -> div(timestamp, window_size) end)
      |> Enum.map(fn {_, window_events} ->
        Enum.count(window_events) / window_duration_seconds
      end)
      |> Enum.max()
    end
  end

  defp calculate_average_throughput(events, duration_seconds) do
    if duration_seconds > 0 and not Enum.empty?(events) do
      Enum.count(events) / duration_seconds
    else
      0.0
    end
  end
end
