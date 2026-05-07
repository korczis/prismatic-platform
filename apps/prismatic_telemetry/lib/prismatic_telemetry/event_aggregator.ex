defmodule PrismaticTelemetry.EventAggregator do
  @moduledoc """
  GenServer for aggregating and analyzing telemetry events across the platform.

  Provides real-time event analysis, pattern detection, and metric aggregation
  for operational insights and monitoring.
  """

  use GenServer
  require Logger

  @type event_stats :: %{
          event_counts: map(),
          event_rates: map(),
          measurement_summaries: map(),
          top_events: [tuple()]
        }

  # Default configuration
  @default_config %{
    max_event_types: 1000,
    rate_window_minutes: 5,
    top_events_count: 20,
    aggregation_interval_ms: 30_000  # 30 seconds
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @spec start_link(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec get_stats() :: event_stats()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @spec get_event_summary(String.t()) :: map() | nil
  def get_event_summary(event_name) do
    GenServer.call(__MODULE__, {:get_event_summary, event_name}, 5_000)
  end

  @spec reset_stats() :: :ok
  def reset_stats do
    GenServer.cast(__MODULE__, :reset_stats)
  end

  @spec configure(map()) :: :ok
  def configure(config) do
    GenServer.cast(__MODULE__, {:configure, config})
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    config = Map.merge(@default_config, Map.new(opts))

    # Attach to all prismatic telemetry events
    :telemetry.attach_many(
      :event_aggregator,
      [[:prismatic]],
      &__MODULE__.handle_telemetry_event/4,
      self()
    )

    state = %{
      config: config,
      event_counts: %{},
      event_rates: %{},
      measurement_summaries: %{},
      rate_buckets: %{},
      last_aggregation: DateTime.utc_now()
    }

    # Schedule periodic aggregation
    schedule_aggregation(config.aggregation_interval_ms)

    {:ok, state}
  end

  @impl true
  def terminate(_reason, _state) do
    :telemetry.detach(:event_aggregator)
    :ok
  end

  @impl true
  def handle_cast(:reset_stats, state) do
    new_state = %{
      state
      | event_counts: %{},
        event_rates: %{},
        measurement_summaries: %{},
        rate_buckets: %{},
        last_aggregation: DateTime.utc_now()
    }

    Logger.info("EventAggregator stats reset")
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:configure, config}, state) do
    new_config = Map.merge(state.config, config)
    Logger.info("EventAggregator configuration updated", new_config: new_config)
    {:noreply, %{state | config: new_config}}
  end

  @impl true
  def handle_cast({:telemetry_event, event, measurements, _metadata}, state) do
    event_name = Enum.join(event, ".")

    new_state =
      state
      |> increment_event_count(event_name)
      |> update_measurement_summary(event_name, measurements)
      |> update_event_rates(event_name)

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    top_events = get_top_events(state.event_counts, state.config.top_events_count)

    stats = %{
      event_counts: state.event_counts,
      event_rates: state.event_rates,
      measurement_summaries: state.measurement_summaries,
      top_events: top_events,
      total_events: Map.values(state.event_counts) |> Enum.sum(),
      unique_event_types: map_size(state.event_counts)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:get_event_summary, event_name}, _from, state) do
    summary = %{
      count: Map.get(state.event_counts, event_name, 0),
      rate: Map.get(state.event_rates, event_name, 0.0),
      measurements: Map.get(state.measurement_summaries, event_name, %{})
    }

    {:reply, summary, state}
  end

  @impl true
  def handle_info(:aggregate, state) do
    updated_state =
      state
      |> calculate_rates()
      |> cleanup_old_data()
      |> emit_aggregation_metrics()

    # Schedule next aggregation
    schedule_aggregation(state.config.aggregation_interval_ms)

    {:noreply, %{updated_state | last_aggregation: DateTime.utc_now()}}
  end

  # ============================================================================
  # Telemetry Event Handler
  # ============================================================================

  @spec handle_telemetry_event([atom()], map(), map(), pid()) :: :ok
  def handle_telemetry_event(event, measurements, metadata, aggregator_pid) do
    GenServer.cast(aggregator_pid, {:telemetry_event, event, measurements, metadata})
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  @spec increment_event_count(map(), String.t()) :: map()
  defp increment_event_count(state, event_name) do
    event_counts = Map.update(state.event_counts, event_name, 1, &(&1 + 1))
    %{state | event_counts: event_counts}
  end

  @spec update_measurement_summary(map(), String.t(), map()) :: map()
  defp update_measurement_summary(state, event_name, measurements) do
    if map_size(measurements) > 0 do
      measurement_summaries =
        Map.update(state.measurement_summaries, event_name, measurements, fn existing ->
          merge_measurements(existing, measurements)
        end)

      %{state | measurement_summaries: measurement_summaries}
    else
      state
    end
  end

  @spec merge_measurements(map(), map()) :: map()
  defp merge_measurements(existing, new) do
    Enum.reduce(new, existing, fn {key, value}, acc ->
      case Map.get(acc, key) do
        nil ->
          Map.put(acc, key, %{sum: value, count: 1, min: value, max: value, avg: value})

        summary when is_map(summary) ->
          new_sum = summary.sum + value
          new_count = summary.count + 1
          new_avg = new_sum / new_count

          updated_summary = %{
            sum: new_sum,
            count: new_count,
            min: min(summary.min, value),
            max: max(summary.max, value),
            avg: new_avg
          }

          Map.put(acc, key, updated_summary)

        _ ->
          acc
      end
    end)
  end

  @spec update_event_rates(map(), String.t()) :: map()
  defp update_event_rates(state, event_name) do
    now = DateTime.utc_now()
    bucket_key = get_rate_bucket_key(now, state.config.rate_window_minutes)

    rate_buckets =
      Map.update(state.rate_buckets, bucket_key, %{event_name => 1}, fn bucket ->
        Map.update(bucket, event_name, 1, &(&1 + 1))
      end)

    %{state | rate_buckets: rate_buckets}
  end

  @spec calculate_rates(map()) :: map()
  defp calculate_rates(state) do
    now = DateTime.utc_now()

    # Clean up old buckets first
    rate_buckets = cleanup_old_rate_buckets(state.rate_buckets, now, state.config.rate_window_minutes)

    # Calculate rates from buckets
    event_rates = calculate_event_rates(rate_buckets, state.config.rate_window_minutes)

    %{state | rate_buckets: rate_buckets, event_rates: event_rates}
  end

  @spec cleanup_old_data(map()) :: map()
  defp cleanup_old_data(state) do
    # Limit the number of tracked event types
    if map_size(state.event_counts) > state.config.max_event_types do
      # Keep only the top events by count
      top_events = get_top_events(state.event_counts, state.config.max_event_types)
      top_event_names = MapSet.new(top_events, fn {name, _count} -> name end)

      cleaned_event_counts =
        state.event_counts
        |> Enum.filter(fn {name, _count} -> MapSet.member?(top_event_names, name) end)
        |> Enum.into(%{})

      cleaned_measurement_summaries =
        state.measurement_summaries
        |> Enum.filter(fn {name, _summary} -> MapSet.member?(top_event_names, name) end)
        |> Enum.into(%{})

      %{
        state
        | event_counts: cleaned_event_counts,
          measurement_summaries: cleaned_measurement_summaries
      }
    else
      state
    end
  end

  @spec emit_aggregation_metrics(map()) :: map()
  defp emit_aggregation_metrics(state) do
    # Emit summary metrics
    :telemetry.execute(
      [:prismatic, :telemetry, :aggregator, :summary],
      %{
        total_events: Map.values(state.event_counts) |> Enum.sum(),
        unique_event_types: map_size(state.event_counts),
        aggregation_duration: DateTime.diff(DateTime.utc_now(), state.last_aggregation, :millisecond)
      },
      %{source: :event_aggregator}
    )

    state
  end

  @spec get_top_events(map(), pos_integer()) :: [{String.t(), pos_integer()}]
  defp get_top_events(event_counts, count) do
    event_counts
    |> Enum.sort_by(fn {_name, count} -> count end, :desc)
    |> Enum.take(count)
  end

  @spec schedule_aggregation(pos_integer()) :: reference()
  defp schedule_aggregation(interval_ms) do
    Process.send_after(self(), :aggregate, interval_ms)
  end

  @spec get_rate_bucket_key(DateTime.t(), pos_integer()) :: String.t()
  defp get_rate_bucket_key(datetime, window_minutes) do
    # Round to window boundaries
    minute = datetime.minute - rem(datetime.minute, window_minutes)
    rounded = %{datetime | minute: minute, second: 0, microsecond: {0, 0}}
    DateTime.to_iso8601(rounded)
  end

  @spec cleanup_old_rate_buckets(map(), DateTime.t(), pos_integer()) :: map()
  defp cleanup_old_rate_buckets(buckets, now, window_minutes) do
    cutoff = DateTime.add(now, -window_minutes * 2, :minute)
    cutoff_key = get_rate_bucket_key(cutoff, window_minutes)

    buckets
    |> Enum.filter(fn {bucket_key, _} -> bucket_key >= cutoff_key end)
    |> Enum.into(%{})
  end

  @spec calculate_event_rates(map(), pos_integer()) :: map()
  defp calculate_event_rates(rate_buckets, window_minutes) do
    rate_buckets
    |> Enum.flat_map(fn {_bucket, event_counts} -> Map.to_list(event_counts) end)
    |> Enum.group_by(fn {event_name, _count} -> event_name end, fn {_event_name, count} -> count end)
    |> Enum.map(fn {event_name, counts} ->
      total_count = Enum.sum(counts)
      rate_per_minute = total_count / window_minutes
      {event_name, rate_per_minute}
    end)
    |> Enum.into(%{})
  end
end
