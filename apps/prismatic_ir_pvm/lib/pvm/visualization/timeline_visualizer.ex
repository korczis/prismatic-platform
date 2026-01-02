defmodule PVM.Visualization.TimelineVisualizer do
  @moduledoc """
  Advanced timeline visualization system for PVM execution analysis - Phase 6.1 implementation.

  Provides comprehensive execution timeline visualization with:
  - Multi-scale timeline rendering (microseconds to hours)
  - Interactive execution tracking
  - Performance bottleneck identification
  - Resource utilization overlays
  - Cost analysis integration
  - Real-time timeline updates
  """

  use GenServer
  require Logger
  alias PVM.Learning.{ExecutionAnalyzer, PatternClassifier}

  # ============================================================================
  # Types and Constants
  # ============================================================================

  @type timeline_config :: %{
    time_scale: :microseconds | :milliseconds | :seconds | :minutes | :hours,
    max_executions: pos_integer(),
    update_interval_ms: pos_integer(),
    enable_patterns: boolean(),
    enable_costs: boolean(),
    interactive: boolean()
  }

  @type timeline_event :: %{
    id: String.t(),
    session_id: String.t(),
    instruction_id: String.t(),
    start_time: DateTime.t(),
    end_time: DateTime.t(),
    duration_ms: non_neg_integer(),
    status: :success | :failure | :timeout | :canceled,
    resource_usage: %{
      cpu_percentage: float(),
      memory_bytes: non_neg_integer(),
      io_reads: non_neg_integer(),
      io_writes: non_neg_integer()
    },
    cost_data: %{
      financial_usd: float(),
      compute_units: non_neg_integer(),
      estimated_efficiency: float()
    },
    metadata: map()
  }

  @type timeline_segment :: %{
    start_time: DateTime.t(),
    end_time: DateTime.t(),
    events: [timeline_event()],
    patterns: [map()],
    summary: %{
      total_executions: non_neg_integer(),
      success_rate: float(),
      avg_duration_ms: float(),
      total_cost_usd: float(),
      peak_resource_usage: map()
    }
  }

  @type visualization_data :: %{
    timeline_segments: [timeline_segment()],
    overall_stats: map(),
    pattern_annotations: [map()],
    cost_breakdown: map(),
    performance_markers: [map()]
  }

  @default_config %{
    time_scale: :second,
    max_executions: 1000,
    update_interval_ms: 1000,
    enable_patterns: true,
    enable_costs: true,
    interactive: true
  }

  # ============================================================================
  # Public API
  # ============================================================================

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PVM.Visualization.TimelineVisualizer.start_link(arg_1)
    result

    iex> PVM.Visualization.TimelineVisualizer.start_link(arg_2)
    result

    iex> PVM.Visualization.TimelineVisualizer.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    config = build_config(opts)
    GenServer.start_link(__MODULE__, config, name: name)
  end

  @spec add_execution(GenServer.server(), map()) :: :ok
  @doc """
  Adds execution given server and given execution data.

    iex> PVM.Visualization.TimelineVisualizer.add_execution(arg_1, arg_1)
    result

    iex> PVM.Visualization.TimelineVisualizer.add_execution(arg_2, arg_2)
    result

    iex> PVM.Visualization.TimelineVisualizer.add_execution(arg_3, arg_3)
    result
  """
  def add_execution(server, execution_data) do
    GenServer.cast(server, {:add_execution, execution_data})
  end

  @spec add_executions(GenServer.server(), [map()]) :: :ok
  @doc """
  Adds executions given server and given executions.

    iex> PVM.Visualization.TimelineVisualizer.add_executions(arg_1, arg_1)
    result

    iex> PVM.Visualization.TimelineVisualizer.add_executions(arg_2, arg_2)
    result

    iex> PVM.Visualization.TimelineVisualizer.add_executions(arg_3, arg_3)
    result
  """
  def add_executions(server, executions) when is_list(executions) do
    GenServer.cast(server, {:add_executions, executions})
  end

  @spec get_timeline_data(GenServer.server(), keyword()) :: {:ok, visualization_data()}
  @doc """
  Gets timeline data given server.

    iex> PVM.Visualization.TimelineVisualizer.get_timeline_data(arg_1, arg_1)
    {:ok, result}

    iex> PVM.Visualization.TimelineVisualizer.get_timeline_data(arg_2, arg_2)
    {:ok, result}

    iex> PVM.Visualization.TimelineVisualizer.get_timeline_data(arg_3, arg_3)
    {:ok, result}
  """
  def get_timeline_data(server, opts \\ []) do
    GenServer.call(server, {:get_timeline_data, opts}, 10_000)
  end

  @spec get_timeline_segment(GenServer.server(), DateTime.t(), DateTime.t()) :: {:ok, timeline_segment()}
  @doc """
  Gets timeline segment given server and given start time and given end time.

    iex> PVM.Visualization.TimelineVisualizer.get_timeline_segment(arg_1, ~T[12:00:01], ~T[12:00:01])
    {:ok, result}

    iex> PVM.Visualization.TimelineVisualizer.get_timeline_segment(arg_2, ~T[12:00:02], ~T[12:00:02])
    {:ok, result}

    iex> PVM.Visualization.TimelineVisualizer.get_timeline_segment(arg_3, ~T[12:00:03], ~T[12:00:03])
    {:ok, result}
  """
  def get_timeline_segment(server, start_time, end_time) do
    GenServer.call(server, {:get_timeline_segment, start_time, end_time}, 5_000)
  end

  @spec update_config(GenServer.server(), map()) :: :ok
  @doc """
  Updates config given server and given config updates.

    iex> PVM.Visualization.TimelineVisualizer.update_config(arg_1, %{})
    {:ok, updated}

    iex> PVM.Visualization.TimelineVisualizer.update_config(arg_2, %{})
    {:ok, updated}

    iex> PVM.Visualization.TimelineVisualizer.update_config(arg_3, %{})
    {:ok, updated}
  """
  def update_config(server, config_updates) do
    GenServer.cast(server, {:update_config, config_updates})
  end

  @spec clear_timeline(GenServer.server()) :: :ok
  @doc """
  Executes clear timeline.

    iex> PVM.Visualization.TimelineVisualizer.clear_timeline(arg_1)
    result

    iex> PVM.Visualization.TimelineVisualizer.clear_timeline(arg_2)
    result

    iex> PVM.Visualization.TimelineVisualizer.clear_timeline(arg_3)
    result
  """
  def clear_timeline(server) do
    GenServer.cast(server, :clear_timeline)
  end

  @spec get_performance_summary(GenServer.server()) :: {:ok, map()}
  @doc """
  Gets performance summary given server.

    iex> PVM.Visualization.TimelineVisualizer.get_performance_summary(arg_1)
    {:ok, result}

    iex> PVM.Visualization.TimelineVisualizer.get_performance_summary(arg_2)
    {:ok, result}

    iex> PVM.Visualization.TimelineVisualizer.get_performance_summary(arg_3)
    {:ok, result}
  """
  def get_performance_summary(server) do
    GenServer.call(server, :get_performance_summary, 30_000)
  end

  @spec export_timeline(GenServer.server(), :json | :csv | :svg) :: {:ok, binary()} | {:error, term()}
  @doc """
  Executes export timeline.

    iex> PVM.Visualization.TimelineVisualizer.export_timeline(arg_1, arg_1)
    result

    iex> PVM.Visualization.TimelineVisualizer.export_timeline(arg_2, arg_2)
    result

    iex> PVM.Visualization.TimelineVisualizer.export_timeline(arg_3, arg_3)
    result
  """
  def export_timeline(server, format) do
    GenServer.call(server, {:export_timeline, format}, 15_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl GenServer
  @spec init(keyword() | map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given config.

    iex> PVM.Visualization.TimelineVisualizer.init(%{})
    result

    iex> PVM.Visualization.TimelineVisualizer.init(%{})
    result

    iex> PVM.Visualization.TimelineVisualizer.init(%{})
    result
  """
  def init(config) do
    # Initialize timeline data storage
    timeline_table = :ets.new(:timeline_events, [:ordered_set, :public, {:read_concurrency, true}])
    pattern_table = :ets.new(:pattern_data, [:set, :public])

    state = %{
      config: config,
      timeline_table: timeline_table,
      pattern_table: pattern_table,
      event_count: 0,
      latest_timestamp: nil,
      pattern_classifier: start_pattern_classifier(),
      execution_analyzer: start_execution_analyzer(),
      stats: %{
        total_events: 0,
        total_duration_ms: 0,
        total_cost_usd: 0.0,
        success_count: 0,
        failure_count: 0
      }
    }

    if config.interactive do
      schedule_update()
    end

    Logger.info("[TimelineVisualizer] Started with config: #{inspect(config)}")
    {:ok, state}
  end

  @impl GenServer
  def handle_cast({:add_execution, execution_data}, state) do
    try do
      timeline_event = convert_to_timeline_event(execution_data)
      event_key = {timeline_event.start_time, timeline_event.id}

      :ets.insert(state.timeline_table, {event_key, timeline_event})

      new_stats = update_statistics(state.stats, timeline_event)
      new_count = state.event_count + 1

      # Update pattern analysis if enabled
      if state.config.enable_patterns do
        analyze_patterns_async(state.pattern_classifier, timeline_event, state.timeline_table)
      end

      # Cleanup old events if exceeding max
      if new_count > state.config.max_executions do
        cleanup_old_events(state.timeline_table, state.config.max_executions)
      end

      {:noreply, %{state |
        event_count: min(new_count, state.config.max_executions),
        latest_timestamp: timeline_event.end_time,
        stats: new_stats
      }}
    rescue
      error ->
        Logger.error("[TimelineVisualizer] Failed to add execution: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:add_executions, executions}, state) do
    # Batch process multiple executions for efficiency
    try do
      timeline_events = Enum.map(executions, &convert_to_timeline_event/1)

      # Insert all events in batch
      event_entries = Enum.map(timeline_events, fn event ->
        {{event.start_time, event.id}, event}
      end)

      :ets.insert(state.timeline_table, event_entries)

      # Update statistics
      new_stats = Enum.reduce(timeline_events, state.stats, fn event, acc_stats ->
        update_statistics(acc_stats, event)
      end)
      new_count = state.event_count + length(timeline_events)
      latest_time = timeline_events |> Enum.map(& &1.end_time) |> Enum.max()

      # Pattern analysis for batch
      if state.config.enable_patterns do
        analyze_patterns_batch(state.pattern_classifier, timeline_events, state.timeline_table)
      end

      # Cleanup if necessary
      if new_count > state.config.max_executions do
        cleanup_old_events(state.timeline_table, state.config.max_executions)
      end

      {:noreply, %{state |
        event_count: min(new_count, state.config.max_executions),
        latest_timestamp: latest_time,
        stats: new_stats
      }}
    rescue
      error ->
        Logger.error("[TimelineVisualizer] Failed to add executions: #{inspect(error)}")
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:update_config, config_updates}, state) do
    new_config = Map.merge(state.config, config_updates)
    Logger.info("[TimelineVisualizer] Config updated: #{inspect(config_updates)}")
    {:noreply, %{state | config: new_config}}
  end

  @impl GenServer
  @spec handle_cast(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles cast given state.

    iex> PVM.Visualization.TimelineVisualizer.handle_cast(arg_1, %{})
    result

    iex> PVM.Visualization.TimelineVisualizer.handle_cast(arg_2, %{})
    result

    iex> PVM.Visualization.TimelineVisualizer.handle_cast(arg_3, %{})
    result
  """
  def handle_cast(:clear_timeline, state) do
    :ets.delete_all_objects(state.timeline_table)
    :ets.delete_all_objects(state.pattern_table)

    reset_stats = %{
      total_events: 0,
      total_duration_ms: 0,
      total_cost_usd: 0.0,
      success_count: 0,
      failure_count: 0
    }

    Logger.info("[TimelineVisualizer] Timeline cleared")
    {:noreply, %{state | event_count: 0, latest_timestamp: nil, stats: reset_stats}}
  end

  @impl GenServer
  def handle_call({:get_timeline_data, opts}, _from, state) do
    try do
      time_range = get_time_range(opts, state.latest_timestamp, state.config.time_scale)
      timeline_data = build_timeline_data(state, time_range, opts)
      {:reply, {:ok, timeline_data}, state}
    rescue
      error ->
        Logger.error("[TimelineVisualizer] Failed to get timeline data: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_timeline_segment, start_time, end_time}, _from, state) do
    try do
      events = get_events_in_range(state.timeline_table, start_time, end_time)
      patterns = get_patterns_in_range(state.pattern_table, start_time, end_time)

      segment = %{
        start_time: start_time,
        end_time: end_time,
        events: events,
        patterns: patterns,
        summary: calculate_segment_summary(events)
      }

      {:reply, {:ok, segment}, state}
    rescue
      error ->
        Logger.error("[TimelineVisualizer] Failed to get timeline segment: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.Visualization.TimelineVisualizer.handle_call(arg_1, arg_1, %{})
    result

    iex> PVM.Visualization.TimelineVisualizer.handle_call(arg_2, arg_2, %{})
    result

    iex> PVM.Visualization.TimelineVisualizer.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_performance_summary, _from, state) do
    try do
      summary = %{
        total_events: state.stats.total_events,
        avg_duration_ms: safe_divide(state.stats.total_duration_ms, state.stats.total_events),
        success_rate: safe_divide(state.stats.success_count, state.stats.total_events),
        total_cost_usd: state.stats.total_cost_usd,
        cost_per_execution: safe_divide(state.stats.total_cost_usd, state.stats.total_events),
        timeline_span_hours: calculate_timeline_span_hours(state.timeline_table),
        throughput_per_hour: calculate_throughput_per_hour(state.stats, state.timeline_table)
      }
      {:reply, {:ok, summary}, state}
    rescue
      error ->
        Logger.error("[TimelineVisualizer] Failed to get performance summary: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  def handle_call({:export_timeline, format}, _from, state) do
    try do
      export_data = case format do
        :json -> export_to_json(state)
        :csv -> export_to_csv(state)
        :svg -> export_to_svg(state)
        _ -> {:error, :unsupported_format}
      end
      {:reply, export_data, state}
    rescue
      error ->
        Logger.error("[TimelineVisualizer] Export failed: #{inspect(error)}")
        {:reply, {:error, error}, state}
    end
  end

  @impl GenServer
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PVM.Visualization.TimelineVisualizer.handle_info(:value, %{})
    result

    iex> PVM.Visualization.TimelineVisualizer.handle_info(:value, %{})
    result

    iex> PVM.Visualization.TimelineVisualizer.handle_info(:value, %{})
    result
  """
  def handle_info(:update_timeline, state) do
    if state.config.interactive do
      schedule_update()
    end
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp build_config(opts) do
    Map.merge(@default_config, Enum.into(opts, %{}))
  end

  defp start_pattern_classifier do
    case PatternClassifier.start_link([name: :timeline_pattern_classifier]) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
      _ -> nil
    end
  end

  defp start_execution_analyzer do
    case ExecutionAnalyzer.start_link([name: :timeline_execution_analyzer]) do
      {:ok, pid} -> pid
      {:error, {:already_started, pid}} -> pid
      _ -> nil
    end
  end

  defp convert_to_timeline_event(execution_data) do
    start_time = Map.get(execution_data, :started_at, DateTime.utc_now())
    duration_ms = Map.get(execution_data, :duration_ms, 0)
    end_time = DateTime.add(start_time, duration_ms, :millisecond)

    %{
      id: Map.get(execution_data, :id, generate_event_id()),
      session_id: Map.get(execution_data, :session_id, "unknown"),
      instruction_id: Map.get(execution_data, :instruction_id, "unknown"),
      start_time: start_time,
      end_time: end_time,
      duration_ms: duration_ms,
      status: determine_status(execution_data),
      resource_usage: extract_resource_usage(execution_data),
      cost_data: extract_cost_data(execution_data),
      metadata: Map.get(execution_data, :metadata, %{})
    }
  end

  defp generate_event_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp determine_status(execution_data) do
    case Map.get(execution_data, :result, :success) do
      :success -> :success
      :failure -> :failure
      :timeout -> :timeout
      :error -> :failure
      _ -> :success
    end
  end

  defp extract_resource_usage(execution_data) do
    %{
      cpu_percentage: Map.get(execution_data, :cpu_usage, 0.0),
      memory_bytes: Map.get(execution_data, :memory_usage, 0),
      io_reads: Map.get(execution_data, :io_reads, 0),
      io_writes: Map.get(execution_data, :io_writes, 0)
    }
  end

  defp extract_cost_data(execution_data) do
    cost = Map.get(execution_data, :cost, %{})
    %{
      financial_usd: Map.get(cost, :financial_usd, 0.0),
      compute_units: Map.get(cost, :compute_units, 0),
      estimated_efficiency: Map.get(cost, :efficiency, 1.0)
    }
  end

  defp update_statistics(stats, timeline_event) do
    %{
      total_events: stats.total_events + 1,
      total_duration_ms: stats.total_duration_ms + timeline_event.duration_ms,
      total_cost_usd: stats.total_cost_usd + timeline_event.cost_data.financial_usd,
      success_count: stats.success_count + (if timeline_event.status == :success, do: 1, else: 0),
      failure_count: stats.failure_count + (if timeline_event.status != :success, do: 1, else: 0)
    }
  end

  defp analyze_patterns_async(nil, _event, _table), do: :ok
  defp analyze_patterns_async(classifier, timeline_event, timeline_table) do
    # Run pattern analysis in background task
    Task.start(fn ->
      recent_events = get_recent_events(timeline_table, 20) |> convert_events_for_pattern_classifier()
      if length(recent_events) >= 3 do
        case PatternClassifier.classify_patterns(classifier, recent_events) do
          {:ok, patterns} ->
            store_pattern_results(timeline_event.start_time, patterns)
          {:error, reason} ->
            Logger.debug("[TimelineVisualizer] Pattern classification failed: #{inspect(reason)}")
        end
      end
    end)
  end

  defp analyze_patterns_batch(nil, _events, _table), do: :ok
  defp analyze_patterns_batch(classifier, timeline_events, _timeline_table) do
    if length(timeline_events) >= 3 do
      Task.start(fn ->
        converted_events = convert_events_for_pattern_classifier(timeline_events)
        case PatternClassifier.classify_patterns(classifier, converted_events) do
          {:ok, patterns} ->
            latest_time = timeline_events |> Enum.map(& &1.start_time) |> Enum.max()
            store_pattern_results(latest_time, patterns)
          {:error, reason} ->
            Logger.debug("[TimelineVisualizer] Batch pattern classification failed: #{inspect(reason)}")
        end
      end)
    end
  end

  defp store_pattern_results(timestamp, patterns) do
    # Store in process dictionary for now - could be enhanced with ETS
    pattern_key = DateTime.to_unix(timestamp, :millisecond)
    Process.put({:patterns, pattern_key}, patterns)
  end

  defp cleanup_old_events(timeline_table, max_events) do
    current_count = :ets.info(timeline_table, :size)
    if current_count > max_events do
      excess = current_count - max_events
      # Delete oldest events
      oldest_keys = :ets.tab2list(timeline_table)
        |> Enum.sort_by(fn {{time, _id}, _event} -> time end)
        |> Enum.take(excess)
        |> Enum.map(fn {key, _event} -> key end)

      Enum.each(oldest_keys, &:ets.delete(timeline_table, &1))
    end
  end

  defp get_time_range(opts, latest_timestamp, time_scale) do
    default_duration = case time_scale do
      :microsecond -> 1000 # 1ms
      :millisecond -> 60_000 # 1 minute
      :second -> 3600 # 1 hour
      :minute -> 1440 # 1 day
      :hour -> 168 # 1 week
    end

    duration_units = Keyword.get(opts, :duration, default_duration)
    end_time = Keyword.get(opts, :end_time, latest_timestamp || DateTime.utc_now())
    start_time = Keyword.get(opts, :start_time, DateTime.add(end_time, -duration_units, time_scale))

    {start_time, end_time}
  end

  defp build_timeline_data(state, {start_time, end_time}, _opts) do
    events = get_events_in_range(state.timeline_table, start_time, end_time)
    patterns = if state.config.enable_patterns, do: get_patterns_in_range(state.pattern_table, start_time, end_time), else: []

    segment_duration = calculate_segment_duration(state.config.time_scale)
    segments = create_timeline_segments(events, start_time, end_time, segment_duration)

    %{
      timeline_segments: segments,
      overall_stats: %{
        time_range: {start_time, end_time},
        total_events: length(events),
        config: state.config
      },
      pattern_annotations: patterns,
      cost_breakdown: calculate_cost_breakdown(events),
      performance_markers: identify_performance_markers(events, patterns)
    }
  end

  defp get_events_in_range(timeline_table, start_time, end_time) do
    :ets.tab2list(timeline_table)
    |> Enum.filter(fn {{time, _id}, _event} ->
      DateTime.compare(time, start_time) != :lt and DateTime.compare(time, end_time) != :gt
    end)
    |> Enum.map(fn {_key, event} -> event end)
    |> Enum.sort_by(& &1.start_time)
  end

  defp get_patterns_in_range(_pattern_table, start_time, end_time) do
    # Retrieve patterns from process dictionary for now
    start_unix = DateTime.to_unix(start_time, :millisecond)
    end_unix = DateTime.to_unix(end_time, :millisecond)

    Process.get()
    |> Enum.filter(fn
      {{:patterns, timestamp}, _} when timestamp >= start_unix and timestamp <= end_unix -> true
      _ -> false
    end)
    |> Enum.flat_map(fn {{:patterns, timestamp}, patterns} ->
      Enum.map(patterns, &Map.put(&1, :detected_at, DateTime.from_unix!(timestamp, :millisecond)))
    end)
  end

  defp calculate_segment_summary(events) do
    empty_summary = %{
      total_executions: 0,
      success_rate: 0.0,
      avg_duration_ms: 0.0,
      total_cost_usd: 0.0,
      peak_resource_usage: %{}
    }

    if Enum.empty?(events) do
      empty_summary
    else
      success_count = Enum.count(events, & &1.status == :success)
      total_duration = Enum.sum(Enum.map(events, & &1.duration_ms))
      total_cost = Enum.sum(Enum.map(events, & &1.cost_data.financial_usd))

      peak_cpu = events |> Enum.map(& &1.resource_usage.cpu_percentage) |> Enum.max()
      peak_memory = events |> Enum.map(& &1.resource_usage.memory_bytes) |> Enum.max()

      %{
        total_executions: length(events),
        success_rate: success_count / length(events),
        avg_duration_ms: total_duration / length(events),
        total_cost_usd: total_cost,
        peak_resource_usage: %{
          cpu_percentage: peak_cpu,
          memory_bytes: peak_memory
        }
      }
    end
  end

  defp calculate_segment_duration(time_scale) do
    case time_scale do
      :microsecond -> 100 # 100μs segments
      :millisecond -> 100 # 100ms segments
      :second -> 60 # 1 minute segments
      :minute -> 60 # 1 hour segments
      :hour -> 24 # 1 day segments
    end
  end

  defp create_timeline_segments(events, start_time, end_time, segment_duration_units) do
    time_scale = :second # Default for now
    current_time = start_time
    segments = []

    create_segments_recursive(events, current_time, end_time, segment_duration_units, time_scale, segments)
  end

  defp create_segments_recursive(_events, current_time, end_time, _duration, _scale, segments) when current_time >= end_time do
    Enum.reverse(segments)
  end

  defp create_segments_recursive(events, current_time, end_time, duration, scale, segments) do
    segment_end = DateTime.add(current_time, duration, scale)
    segment_events = Enum.filter(events, fn event ->
      DateTime.compare(event.start_time, current_time) != :lt and
      DateTime.compare(event.start_time, segment_end) == :lt
    end)

    segment = %{
      start_time: current_time,
      end_time: segment_end,
      events: segment_events,
      patterns: [], # Would be populated with pattern data
      summary: calculate_segment_summary(segment_events)
    }

    create_segments_recursive(events, segment_end, end_time, duration, scale, [segment | segments])
  end

  defp calculate_cost_breakdown(events) do
    total_cost = Enum.sum(Enum.map(events, & &1.cost_data.financial_usd))

    by_session = events
      |> Enum.group_by(& &1.session_id)
      |> Enum.map(fn {session_id, session_events} ->
        session_cost = Enum.sum(Enum.map(session_events, & &1.cost_data.financial_usd))
        {session_id, %{cost: session_cost, count: length(session_events)}}
      end)
      |> Enum.into(%{})

    %{
      total_cost_usd: total_cost,
      cost_per_execution: safe_divide(total_cost, length(events)),
      breakdown_by_session: by_session
    }
  end

  defp identify_performance_markers(events, patterns) do
    duration_markers = events
      |> Enum.with_index()
      |> Enum.filter(fn {event, _idx} -> event.duration_ms > 1000 end) # >1s executions
      |> Enum.map(fn {event, _idx} ->
        %{
          type: :high_duration,
          timestamp: event.start_time,
          value: event.duration_ms,
          description: "High duration execution: #{event.duration_ms}ms",
          severity: determine_duration_severity(event.duration_ms)
        }
      end)

    error_markers = events
      |> Enum.filter(fn event -> event.status != :success end)
      |> Enum.map(fn event ->
        %{
          type: :execution_error,
          timestamp: event.start_time,
          description: "Execution failed: #{event.status}",
          severity: :error
        }
      end)

    pattern_markers = Enum.map(patterns, fn pattern ->
      %{
        type: :pattern_detected,
        timestamp: Map.get(pattern, :detected_at, DateTime.utc_now()),
        description: "Pattern detected: #{pattern.pattern_type}",
        confidence: pattern.confidence,
        severity: determine_pattern_severity(pattern)
      }
    end)

    duration_markers ++ error_markers ++ pattern_markers
  end

  defp determine_duration_severity(duration_ms) do
    cond do
      duration_ms > 10_000 -> :critical # >10s
      duration_ms > 5_000 -> :warning  # >5s
      duration_ms > 2_000 -> :info     # >2s
      true -> :normal
    end
  end

  defp determine_pattern_severity(pattern) do
    case pattern.predicted_impact do
      :critical -> :critical
      :high -> :warning
      :medium -> :info
      :low -> :normal
      _ -> :normal
    end
  end

  defp get_recent_events(timeline_table, limit) do
    :ets.tab2list(timeline_table)
    |> Enum.sort_by(fn {{time, _id}, _event} -> time end, &(DateTime.compare(&1, &2) != :lt))
    |> Enum.take(limit)
    |> Enum.map(fn {_key, event} -> event end)
  end

  defp convert_events_for_pattern_classifier(timeline_events) do
    Enum.map(timeline_events, fn event ->
      %{
        id: event.id,
        session_id: event.session_id,
        instruction_id: event.instruction_id,
        started_at: event.start_time,
        duration_ms: event.duration_ms,
        result: event.status, # Convert :status to :result
        cpu_usage: event.resource_usage.cpu_percentage,
        memory_usage: event.resource_usage.memory_bytes,
        cost: event.cost_data,
        metadata: event.metadata
      }
    end)
  end

  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator

  defp calculate_timeline_span_hours(timeline_table) do
    case :ets.tab2list(timeline_table) do
      [] -> 0.0
      events ->
        times = Enum.map(events, fn {{time, _id}, _event} -> time end)
        earliest = Enum.min(times)
        latest = Enum.max(times)
        DateTime.diff(latest, earliest, :second) / 3600.0
    end
  end

  defp calculate_throughput_per_hour(stats, timeline_table) do
    span_hours = calculate_timeline_span_hours(timeline_table)
    if span_hours > 0 do
      stats.total_events / span_hours
    else
      0.0
    end
  end

  defp export_to_json(state) do
    events = :ets.tab2list(state.timeline_table) |> Enum.map(fn {_key, event} -> event end)
    data = %{
      events: events,
      stats: state.stats,
      config: state.config,
      exported_at: DateTime.utc_now()
    }
    {:ok, Jason.encode!(data)}
  end

  defp export_to_csv(_state) do
    {:error, :csv_export_not_implemented}
  end

  defp export_to_svg(_state) do
    {:error, :svg_export_not_implemented}
  end

  defp schedule_update do
    Process.send_after(self(), :update_timeline, 1000)
  end
end
