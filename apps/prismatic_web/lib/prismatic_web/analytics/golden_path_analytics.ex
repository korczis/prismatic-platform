defmodule PrismaticWeb.Analytics.GoldenPathAnalytics do
  @moduledoc """
  Comprehensive Usage Analytics and Tracking System for Golden Path Investigation.

  Implements business intelligence and customer optimization tracking for the
  Golden Path Investigation feature - the core revenue-generating product demo flow.

  ## Features

  - **Investigation Metrics**: Track submissions, completions, processing times
  - **Performance Metrics**: Page loads, agent execution, system responsiveness
  - **Customer Analytics**: User sessions, behavior flows, engagement patterns
  - **Business Intelligence**: Conversion rates, feature usage, geographic patterns
  - **Real-time Dashboard**: Live metrics aggregation and trend visualization
  - **Export Capabilities**: CSV/JSON export for business analysis

  ## Architecture

  Uses ETS tables for fast real-time metrics:
  - `:golden_path_events` - Raw event storage (circular buffer)
  - `:golden_path_metrics` - Aggregated metrics by time window
  - `:golden_path_sessions` - User session tracking

  ## Telemetry Events

  Emits and subscribes to:
  - `[:golden_path, :investigation, :started]`
  - `[:golden_path, :investigation, :completed]`
  - `[:golden_path, :investigation, :failed]`
  - `[:golden_path, :pdf_export, :requested]`
  - `[:golden_path, :page, :viewed]`
  - `[:golden_path, :session, :started]`

  ## Usage

      # Start analytics
      {:ok, _pid} = GoldenPathAnalytics.start_link([])

      # Track investigation
      GoldenPathAnalytics.track_investigation_started(session_id, type, input)

      # Get dashboard data
      {:ok, data} = GoldenPathAnalytics.get_dashboard_data()

  ## ALPINE REGIME

  Analytics data drives:
  - Customer acquisition optimization
  - Pricing strategy decisions
  - Product development priorities
  - 14-day revenue timeline targets
  """

  use GenServer

  alias Phoenix.PubSub

  require Logger

  @table_events :golden_path_events
  @table_metrics :golden_path_metrics
  @table_sessions :golden_path_sessions

  # Circular buffer size (keep last 50k events)
  @max_events 50_000

  # Session timeout (30 minutes of inactivity)
  @session_timeout_ms to_timeout(minute: 30)

  # Metric retention (keep last 30 days)
  @max_metric_age_ms to_timeout(day: 30)

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Golden Path Analytics GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Tracks when a user starts an investigation.

  ## Parameters
    - session_id: Unique session identifier
    - investigation_type: Type of investigation (:email, :domain, :ico)
    - input: The investigation target input
    - metadata: Additional context (optional)
  """
  @spec track_investigation_started(String.t(), atom(), String.t(), map()) :: :ok
  def track_investigation_started(session_id, investigation_type, input, metadata \\ %{}) do
    event = %{
      event_type: :investigation_started,
      session_id: session_id,
      investigation_type: investigation_type,
      input: anonymize_input(input, investigation_type),
      metadata: metadata,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    GenServer.cast(__MODULE__, {:track_event, event})

    :telemetry.execute(
      [:golden_path, :investigation, :started],
      %{count: 1},
      %{type: investigation_type, session_id: session_id}
    )
  end

  @doc """
  Tracks when an investigation completes successfully.
  """
  @spec track_investigation_completed(String.t(), atom(), integer(), map()) :: :ok
  def track_investigation_completed(session_id, investigation_type, duration_ms, result_metadata \\ %{}) do
    event = %{
      event_type: :investigation_completed,
      session_id: session_id,
      investigation_type: investigation_type,
      duration_ms: duration_ms,
      result_metadata: result_metadata,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    GenServer.cast(__MODULE__, {:track_event, event})

    :telemetry.execute(
      [:golden_path, :investigation, :completed],
      %{count: 1, duration_ms: duration_ms},
      %{type: investigation_type, session_id: session_id}
    )
  end

  @doc """
  Tracks when an investigation fails.
  """
  @spec track_investigation_failed(String.t(), atom(), String.t(), map()) :: :ok
  def track_investigation_failed(session_id, investigation_type, error_reason, metadata \\ %{}) do
    event = %{
      event_type: :investigation_failed,
      session_id: session_id,
      investigation_type: investigation_type,
      error_reason: error_reason,
      metadata: metadata,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    GenServer.cast(__MODULE__, {:track_event, event})

    :telemetry.execute(
      [:golden_path, :investigation, :failed],
      %{count: 1},
      %{type: investigation_type, error: error_reason}
    )
  end

  @doc """
  Tracks PDF export requests.
  """
  @spec track_pdf_export(String.t(), String.t(), atom()) :: :ok
  def track_pdf_export(session_id, investigation_id, investigation_type) do
    event = %{
      event_type: :pdf_export,
      session_id: session_id,
      investigation_id: investigation_id,
      investigation_type: investigation_type,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    GenServer.cast(__MODULE__, {:track_event, event})

    :telemetry.execute(
      [:golden_path, :pdf_export, :requested],
      %{count: 1},
      %{type: investigation_type}
    )
  end

  @doc """
  Tracks page views on the Golden Path investigation page.
  """
  @spec track_page_view(String.t(), String.t(), map()) :: :ok
  def track_page_view(session_id, page_path, metadata \\ %{}) do
    event = %{
      event_type: :page_view,
      session_id: session_id,
      page_path: page_path,
      user_agent: Map.get(metadata, :user_agent),
      referrer: Map.get(metadata, :referrer),
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    GenServer.cast(__MODULE__, {:track_event, event})

    :telemetry.execute(
      [:golden_path, :page, :viewed],
      %{count: 1},
      %{path: page_path}
    )
  end

  @doc """
  Tracks agent execution performance within an investigation.
  """
  @spec track_agent_execution(String.t(), String.t(), integer(), atom()) :: :ok
  def track_agent_execution(session_id, agent_id, duration_ms, status) do
    event = %{
      event_type: :agent_execution,
      session_id: session_id,
      agent_id: agent_id,
      duration_ms: duration_ms,
      status: status,
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    GenServer.cast(__MODULE__, {:track_event, event})

    :telemetry.execute(
      [:golden_path, :agent, :executed],
      %{duration_ms: duration_ms},
      %{agent_id: agent_id, status: status}
    )
  end

  @doc """
  Starts or updates a user session.
  """
  @spec track_session_activity(String.t(), map()) :: :ok
  def track_session_activity(session_id, metadata \\ %{}) do
    GenServer.cast(__MODULE__, {:update_session, session_id, metadata})
  end

  @doc """
  Gets comprehensive dashboard data for business intelligence.
  """
  @spec get_dashboard_data(keyword()) :: {:ok, map()} | {:error, term()}
  def get_dashboard_data(opts \\ []) do
    GenServer.call(__MODULE__, {:get_dashboard_data, opts}, 30_000)
  end

  @doc """
  Gets investigation metrics for a specific time range.
  """
  @spec get_investigation_metrics(atom()) :: {:ok, map()} | {:error, term()}
  def get_investigation_metrics(timeframe \\ :last_24h) do
    GenServer.call(__MODULE__, {:get_investigation_metrics, timeframe}, 30_000)
  end

  @doc """
  Gets performance metrics for system health monitoring.
  """
  @spec get_performance_metrics(atom()) :: {:ok, map()} | {:error, term()}
  def get_performance_metrics(timeframe \\ :last_24h) do
    GenServer.call(__MODULE__, {:get_performance_metrics, timeframe}, 30_000)
  end

  @doc """
  Gets conversion funnel analytics.
  """
  @spec get_conversion_funnel(atom()) :: {:ok, map()} | {:error, term()}
  def get_conversion_funnel(timeframe \\ :last_24h) do
    GenServer.call(__MODULE__, {:get_conversion_funnel, timeframe}, 30_000)
  end

  @doc """
  Exports analytics data in the specified format.
  """
  @spec export_data(atom(), atom()) :: {:ok, binary()} | {:error, term()}
  def export_data(timeframe \\ :last_24h, format \\ :json) do
    GenServer.call(__MODULE__, {:export_data, timeframe, format}, 60_000)
  end

  @doc """
  Gets real-time active sessions count.
  """
  @spec get_active_sessions_count() :: {:ok, integer()} | {:error, term()}
  def get_active_sessions_count do
    GenServer.call(__MODULE__, :get_active_sessions_count, 5_000)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@table_events, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@table_metrics, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@table_sessions, [:set, :public, :named_table, write_concurrency: true])

    # Initialize counters
    initialize_counters()

    # Attach telemetry handlers
    attach_telemetry_handlers()

    # Schedule periodic tasks
    schedule_cleanup()
    schedule_aggregation()
    schedule_session_cleanup()

    # Subscribe to PubSub for real-time updates (gracefully handle missing PubSub in tests)
    try do
      PubSub.subscribe(PrismaticWeb.PubSub, "golden_path:analytics")
    rescue
      ArgumentError ->
        Logger.debug("[GoldenPathAnalytics] PubSub not available, skipping subscription")
    end

    Logger.info("[GoldenPathAnalytics] Started successfully")

    state = %{
      start_time: DateTime.truncate(DateTime.utc_now(), :second),
      event_count: 0,
      last_aggregation: nil
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:track_event, event}, state) do
    # Store event with unique key
    event_key = {event.timestamp, :erlang.unique_integer([:monotonic])}
    :ets.insert(@table_events, {event_key, event})

    # Update counters
    update_event_counters(event)

    # Trim if needed
    trim_events_if_needed()

    # Broadcast to real-time subscribers
    broadcast_event(event)

    {:noreply, %{state | event_count: state.event_count + 1}}
  end

  @impl true
  def handle_cast({:update_session, session_id, metadata}, state) do
    now = DateTime.truncate(DateTime.utc_now(), :second)

    session_data =
      case :ets.lookup(@table_sessions, session_id) do
        [{^session_id, existing}] ->
          %{existing | last_activity: now, activity_count: existing.activity_count + 1}

        [] ->
          %{
            session_id: session_id,
            started_at: now,
            last_activity: now,
            activity_count: 1,
            metadata: metadata
          }
      end

    :ets.insert(@table_sessions, {session_id, session_data})

    {:noreply, state}
  end

  @impl true
  def handle_call({:get_dashboard_data, opts}, _from, state) do
    timeframe = Keyword.get(opts, :timeframe, :last_24h)

    data = %{
      summary: get_summary_metrics(timeframe),
      investigations: get_investigation_breakdown(timeframe),
      performance: calculate_performance_metrics(timeframe),
      sessions: get_session_analytics(timeframe),
      conversion_funnel: calculate_conversion_funnel(timeframe),
      trends: calculate_trends(timeframe),
      alerts: get_active_alerts(),
      generated_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    {:reply, {:ok, data}, state}
  end

  @impl true
  def handle_call({:get_investigation_metrics, timeframe}, _from, state) do
    metrics = get_investigation_breakdown(timeframe)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:get_performance_metrics, timeframe}, _from, state) do
    metrics = calculate_performance_metrics(timeframe)
    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call({:get_conversion_funnel, timeframe}, _from, state) do
    funnel = calculate_conversion_funnel(timeframe)
    {:reply, {:ok, funnel}, state}
  end

  @impl true
  def handle_call({:export_data, timeframe, format}, _from, state) do
    data = %{
      summary: get_summary_metrics(timeframe),
      investigations: get_investigation_breakdown(timeframe),
      performance: calculate_performance_metrics(timeframe),
      sessions: get_session_analytics(timeframe),
      conversion_funnel: calculate_conversion_funnel(timeframe),
      exported_at: DateTime.truncate(DateTime.utc_now(), :second),
      timeframe: timeframe
    }

    result =
      case format do
        :json -> Jason.encode!(data, pretty: true)
        :csv -> generate_csv_export(data)
        _ -> Jason.encode!(data)
      end

    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call(:get_active_sessions_count, _from, state) do
    cutoff = DateTime.add(DateTime.utc_now(), -div(@session_timeout_ms, 1000), :second)

    count =
      :ets.foldl(
        fn {_key, session}, acc ->
          if DateTime.after?(session.last_activity, cutoff) do
            acc + 1
          else
            acc
          end
        end,
        0,
        @table_sessions
      )

    {:reply, {:ok, count}, state}
  end

  @impl true
  def handle_info(:cleanup_old_events, state) do
    cleanup_old_events()
    schedule_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(:aggregate_metrics, state) do
    aggregate_metrics()
    schedule_aggregation()
    {:noreply, %{state | last_aggregation: DateTime.truncate(DateTime.utc_now(), :second)}}
  end

  @impl true
  def handle_info(:cleanup_sessions, state) do
    cleanup_inactive_sessions()
    schedule_session_cleanup()
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Event Processing
  # ============================================================================

  defp initialize_counters do
    counters = [
      :total_investigations,
      :completed_investigations,
      :failed_investigations,
      :pdf_exports,
      :page_views,
      :email_investigations,
      :domain_investigations,
      :ico_investigations
    ]

    Enum.each(counters, fn counter ->
      :ets.insert(@table_metrics, {{:counter, counter}, 0})
    end)
  end

  defp update_event_counters(event) do
    case event.event_type do
      :investigation_started ->
        increment_counter(:total_investigations)
        increment_counter(:"#{event.investigation_type}_investigations")

      :investigation_completed ->
        increment_counter(:completed_investigations)

      :investigation_failed ->
        increment_counter(:failed_investigations)

      :pdf_export ->
        increment_counter(:pdf_exports)

      :page_view ->
        increment_counter(:page_views)

      _ ->
        :ok
    end
  end

  defp increment_counter(counter_name) do
    :ets.update_counter(@table_metrics, {:counter, counter_name}, {2, 1}, {{:counter, counter_name}, 0})
  end

  defp trim_events_if_needed do
    event_count = :ets.info(@table_events, :size)

    if event_count > @max_events do
      # Find oldest events to delete without materializing full table
      delete_count = event_count - @max_events

      # Collect oldest events efficiently
      oldest_events =
        :ets.foldl(
          fn {{timestamp, _} = key, _value}, acc ->
            if length(acc) < delete_count do
              # Keep list sorted by timestamp (oldest first)
              Enum.take(Enum.sort([{timestamp, key} | acc], :asc), delete_count)
            else
              # Check if this event is older than the newest in our collection
              {newest_timestamp, _} = List.last(acc)

              if timestamp < newest_timestamp do
                acc |> List.delete_at(-1) |> then(&[{timestamp, key} | &1]) |> Enum.sort(:asc)
              else
                acc
              end
            end
          end,
          [],
          @table_events
        )

      Enum.each(oldest_events, fn {_timestamp, key} ->
        :ets.delete(@table_events, key)
      end)
    end
  end

  defp cleanup_old_events do
    cutoff =
      DateTime.utc_now()
      |> DateTime.add(-div(@max_metric_age_ms, 1000), :second)
      |> DateTime.to_unix(:millisecond)

    :ets.foldl(
      fn {{timestamp, _} = key, _value}, acc ->
        event_time =
          case timestamp do
            %DateTime{} -> DateTime.to_unix(timestamp, :millisecond)
            ms when is_integer(ms) -> ms
            _ -> 0
          end

        if event_time < cutoff do
          :ets.delete(@table_events, key)
        end

        acc
      end,
      0,
      @table_events
    )
  end

  defp cleanup_inactive_sessions do
    cutoff = DateTime.add(DateTime.utc_now(), -div(@session_timeout_ms, 1000), :second)

    :ets.foldl(
      fn {session_id, session}, acc ->
        if DateTime.before?(session.last_activity, cutoff) do
          :ets.delete(@table_sessions, session_id)
        end

        acc
      end,
      0,
      @table_sessions
    )
  end

  # ============================================================================
  # Private Functions - Metrics Calculation
  # ============================================================================

  defp get_summary_metrics(timeframe) do
    events = get_events_in_timeframe(timeframe)

    total_investigations = count_events(events, :investigation_started)
    completed = count_events(events, :investigation_completed)
    failed = count_events(events, :investigation_failed)
    pdf_exports = count_events(events, :pdf_export)

    completion_rate = if total_investigations > 0, do: completed / total_investigations, else: 0.0

    avg_duration =
      events
      |> Enum.filter(fn {_, e} -> e.event_type == :investigation_completed end)
      |> Enum.map(fn {_, e} -> Map.get(e, :duration_ms, 0) end)
      |> calculate_average()

    %{
      total_investigations: total_investigations,
      completed_investigations: completed,
      failed_investigations: failed,
      completion_rate: Float.round(completion_rate * 100, 2),
      pdf_export_count: pdf_exports,
      pdf_export_rate: if(completed > 0, do: Float.round(pdf_exports / completed * 100, 2), else: 0.0),
      average_duration_ms: round(avg_duration),
      average_duration_formatted: format_duration(avg_duration)
    }
  end

  defp get_investigation_breakdown(timeframe) do
    events = get_events_in_timeframe(timeframe)

    by_type =
      events
      |> Enum.filter(fn {_, e} -> e.event_type == :investigation_started end)
      |> Enum.group_by(fn {_, e} -> e.investigation_type end)
      |> Map.new(fn {type, type_events} ->
        completed =
          Enum.count(events, fn {_, e} ->
            e.event_type == :investigation_completed and e.investigation_type == type
          end)

        failed =
          Enum.count(events, fn {_, e} ->
            e.event_type == :investigation_failed and e.investigation_type == type
          end)

        {type,
         %{
           started: length(type_events),
           completed: completed,
           failed: failed,
           success_rate: if(type_events == [], do: 0.0, else: Float.round(completed / length(type_events) * 100, 2))
         }}
      end)

    hourly_distribution =
      events
      |> Enum.filter(fn {_, e} -> e.event_type == :investigation_started end)
      |> Enum.group_by(fn {_, e} -> e.timestamp.hour end)
      |> Map.new(fn {hour, hour_events} -> {hour, length(hour_events)} end)

    %{
      by_type: by_type,
      hourly_distribution: hourly_distribution,
      total_started: count_events(events, :investigation_started),
      total_completed: count_events(events, :investigation_completed),
      total_failed: count_events(events, :investigation_failed)
    }
  end

  defp calculate_performance_metrics(timeframe) do
    events = get_events_in_timeframe(timeframe)

    # Agent execution performance
    agent_metrics =
      events
      |> Enum.filter(fn {_, e} -> e.event_type == :agent_execution end)
      |> Enum.group_by(fn {_, e} -> e.agent_id end)
      |> Map.new(fn {agent_id, agent_events} ->
        durations = Enum.map(agent_events, fn {_, e} -> Map.get(e, :duration_ms, 0) end)
        success_count = Enum.count(agent_events, fn {_, e} -> e.status == :success end)

        {agent_id,
         %{
           executions: length(agent_events),
           avg_duration_ms: round(calculate_average(durations)),
           max_duration_ms: Enum.max(durations, fn -> 0 end),
           min_duration_ms: Enum.min(durations, fn -> 0 end),
           success_rate:
             if(agent_events == [], do: 0.0, else: Float.round(success_count / length(agent_events) * 100, 2))
         }}
      end)

    # Investigation duration distribution
    investigation_durations =
      events
      |> Enum.filter(fn {_, e} -> e.event_type == :investigation_completed end)
      |> Enum.map(fn {_, e} -> Map.get(e, :duration_ms, 0) end)

    duration_percentiles = calculate_percentiles(investigation_durations)

    %{
      agent_metrics: agent_metrics,
      investigation_duration: %{
        average_ms: round(calculate_average(investigation_durations)),
        p50_ms: duration_percentiles.p50,
        p90_ms: duration_percentiles.p90,
        p99_ms: duration_percentiles.p99,
        max_ms: Enum.max(investigation_durations, fn -> 0 end),
        min_ms: Enum.min(investigation_durations, fn -> 0 end)
      },
      error_rate: calculate_error_rate(events),
      throughput_per_hour: calculate_throughput_per_hour(events)
    }
  end

  defp get_session_analytics(timeframe) do
    _events = get_events_in_timeframe(timeframe)

    # Efficiently analyze sessions without materializing full table
    cutoff = DateTime.add(DateTime.utc_now(), -div(@session_timeout_ms, 1000), :second)

    {active_count, total_count, session_durations} =
      :ets.foldl(
        fn {_id, session}, {active_count, total_count, durations} ->
          duration = DateTime.diff(session.last_activity, session.started_at, :second)
          is_active = DateTime.after?(session.last_activity, cutoff)

          {
            if(is_active, do: active_count + 1, else: active_count),
            total_count + 1,
            [duration | durations]
          }
        end,
        {0, 0, []},
        @table_sessions
      )

    %{
      active_sessions: active_count,
      total_sessions: total_count,
      average_session_duration_seconds: round(calculate_average(session_durations)),
      average_activities_per_session: calculate_average_activity_count()
    }
  end

  defp calculate_average_activity_count do
    fn {_id, session}, {sum, count} ->
      {sum + session.activity_count, count + 1}
    end
    |> :ets.foldl(
      {0, 0},
      @table_sessions
    )
    |> case do
      {_, 0} -> 0.0
      {sum, count} -> sum / count
    end
  end

  defp calculate_conversion_funnel(timeframe) do
    events = get_events_in_timeframe(timeframe)

    page_views = count_events(events, :page_view)
    investigations_started = count_events(events, :investigation_started)
    investigations_completed = count_events(events, :investigation_completed)
    pdf_exports = count_events(events, :pdf_export)

    %{
      stages: [
        %{name: "Page Views", count: page_views, percentage: 100.0},
        %{
          name: "Investigations Started",
          count: investigations_started,
          percentage: if(page_views > 0, do: Float.round(investigations_started / page_views * 100, 2), else: 0.0)
        },
        %{
          name: "Investigations Completed",
          count: investigations_completed,
          percentage: if(page_views > 0, do: Float.round(investigations_completed / page_views * 100, 2), else: 0.0)
        },
        %{
          name: "PDF Exports",
          count: pdf_exports,
          percentage: if(page_views > 0, do: Float.round(pdf_exports / page_views * 100, 2), else: 0.0)
        }
      ],
      drop_off_rates: %{
        view_to_start:
          if(page_views > 0, do: Float.round((1 - investigations_started / page_views) * 100, 2), else: 0.0),
        start_to_complete:
          if(investigations_started > 0,
            do: Float.round((1 - investigations_completed / investigations_started) * 100, 2),
            else: 0.0
          ),
        complete_to_export:
          if(investigations_completed > 0,
            do: Float.round((1 - pdf_exports / investigations_completed) * 100, 2),
            else: 0.0
          )
      }
    }
  end

  defp calculate_trends(timeframe) do
    current_events = get_events_in_timeframe(timeframe)
    previous_events = get_events_in_previous_timeframe(timeframe)

    current_investigations = count_events(current_events, :investigation_started)
    previous_investigations = count_events(previous_events, :investigation_started)

    current_completions = count_events(current_events, :investigation_completed)
    previous_completions = count_events(previous_events, :investigation_completed)

    current_exports = count_events(current_events, :pdf_export)
    previous_exports = count_events(previous_events, :pdf_export)

    %{
      investigations: %{
        current: current_investigations,
        previous: previous_investigations,
        change: calculate_percentage_change(previous_investigations, current_investigations),
        trend: determine_trend(previous_investigations, current_investigations)
      },
      completions: %{
        current: current_completions,
        previous: previous_completions,
        change: calculate_percentage_change(previous_completions, current_completions),
        trend: determine_trend(previous_completions, current_completions)
      },
      exports: %{
        current: current_exports,
        previous: previous_exports,
        change: calculate_percentage_change(previous_exports, current_exports),
        trend: determine_trend(previous_exports, current_exports)
      }
    }
  end

  defp get_active_alerts do
    events = get_events_in_timeframe(:last_1h)

    alerts = []

    # High error rate alert
    error_rate = calculate_error_rate(events)

    alerts =
      if error_rate > 0.1,
        do: [%{type: :error_rate, severity: :high, message: "Error rate above 10%", value: error_rate} | alerts],
        else: alerts

    # Low completion rate alert
    started = count_events(events, :investigation_started)
    completed = count_events(events, :investigation_completed)
    completion_rate = if started > 0, do: completed / started, else: 1.0

    alerts =
      if completion_rate < 0.5 and started > 5,
        do: [
          %{type: :completion_rate, severity: :warning, message: "Completion rate below 50%", value: completion_rate}
          | alerts
        ],
        else: alerts

    # High latency alert
    durations =
      events
      |> Enum.filter(fn {_, e} -> e.event_type == :investigation_completed end)
      |> Enum.map(fn {_, e} -> Map.get(e, :duration_ms, 0) end)

    avg_duration = calculate_average(durations)

    alerts =
      if avg_duration > 60_000,
        do: [
          %{
            type: :latency,
            severity: :warning,
            message: "Average investigation time above 60 seconds",
            value: avg_duration
          }
          | alerts
        ],
        else: alerts

    alerts
  end

  # ============================================================================
  # Private Functions - Event Retrieval
  # ============================================================================

  defp get_events_in_timeframe(timeframe) do
    cutoff = get_timeframe_cutoff(timeframe)

    :ets.foldl(
      fn {key, event}, acc ->
        event_time = get_event_timestamp(event)

        if DateTime.after?(event_time, cutoff) do
          [{key, event} | acc]
        else
          acc
        end
      end,
      [],
      @table_events
    )
  end

  defp get_events_in_previous_timeframe(timeframe) do
    {current_cutoff, previous_cutoff} = get_previous_timeframe_cutoffs(timeframe)

    :ets.foldl(
      fn {key, event}, acc ->
        event_time = get_event_timestamp(event)

        if DateTime.after?(event_time, previous_cutoff) and
             DateTime.compare(event_time, current_cutoff) != :gt do
          [{key, event} | acc]
        else
          acc
        end
      end,
      [],
      @table_events
    )
  end

  defp get_event_timestamp(event) do
    case Map.get(event, :timestamp) do
      %DateTime{} = dt -> dt
      _ -> DateTime.truncate(DateTime.utc_now(), :second)
    end
  end

  defp get_timeframe_cutoff(:last_1h), do: DateTime.add(DateTime.utc_now(), -3600, :second)
  defp get_timeframe_cutoff(:last_24h), do: DateTime.add(DateTime.utc_now(), -86_400, :second)
  defp get_timeframe_cutoff(:last_7d), do: DateTime.add(DateTime.utc_now(), -604_800, :second)
  defp get_timeframe_cutoff(:last_30d), do: DateTime.add(DateTime.utc_now(), -2_592_000, :second)
  defp get_timeframe_cutoff(_), do: DateTime.add(DateTime.utc_now(), -86_400, :second)

  defp get_previous_timeframe_cutoffs(:last_1h) do
    now = DateTime.utc_now()
    {DateTime.add(now, -3600, :second), DateTime.add(now, -7200, :second)}
  end

  defp get_previous_timeframe_cutoffs(:last_24h) do
    now = DateTime.utc_now()
    {DateTime.add(now, -86_400, :second), DateTime.add(now, -172_800, :second)}
  end

  defp get_previous_timeframe_cutoffs(:last_7d) do
    now = DateTime.utc_now()
    {DateTime.add(now, -604_800, :second), DateTime.add(now, -1_209_600, :second)}
  end

  defp get_previous_timeframe_cutoffs(:last_30d) do
    now = DateTime.utc_now()
    {DateTime.add(now, -2_592_000, :second), DateTime.add(now, -5_184_000, :second)}
  end

  defp get_previous_timeframe_cutoffs(_), do: get_previous_timeframe_cutoffs(:last_24h)

  defp count_events(events, event_type) do
    Enum.count(events, fn {_, e} -> e.event_type == event_type end)
  end

  # ============================================================================
  # Private Functions - Helpers
  # ============================================================================

  defp calculate_average([]), do: 0.0
  defp calculate_average(values), do: Enum.sum(values) / length(values)

  defp calculate_percentiles([]), do: %{p50: 0, p90: 0, p99: 0}

  defp calculate_percentiles(values) do
    sorted = Enum.sort(values)
    len = length(sorted)

    %{
      p50: Enum.at(sorted, trunc(len * 0.5), 0),
      p90: Enum.at(sorted, trunc(len * 0.9), 0),
      p99: Enum.at(sorted, trunc(len * 0.99), 0)
    }
  end

  defp calculate_error_rate(events) do
    started = count_events(events, :investigation_started)
    failed = count_events(events, :investigation_failed)

    if started > 0, do: failed / started, else: 0.0
  end

  defp calculate_throughput_per_hour(events) do
    started = count_events(events, :investigation_started)
    # Assuming events span roughly 24 hours for :last_24h timeframe
    Float.round(started / 24, 2)
  end

  defp calculate_percentage_change(0, _current), do: 100.0

  defp calculate_percentage_change(previous, current) do
    Float.round((current - previous) / previous * 100, 2)
  end

  defp determine_trend(previous, current) when current > previous * 1.1, do: :increasing
  defp determine_trend(previous, current) when current < previous * 0.9, do: :decreasing
  defp determine_trend(_, _), do: :stable

  defp format_duration(ms) when ms < 1000, do: "#{round(ms)}ms"
  defp format_duration(ms) when ms < 60_000, do: "#{Float.round(ms / 1000, 1)}s"
  defp format_duration(ms), do: "#{Float.round(ms / 60_000, 1)}m"

  defp anonymize_input(input, :email) do
    case String.split(input, "@") do
      [local, domain] ->
        masked_local = String.slice(local, 0, 2) <> "***"
        "#{masked_local}@#{domain}"

      _ ->
        "***"
    end
  end

  defp anonymize_input(input, :domain), do: input

  defp anonymize_input(input, :ico) do
    # Keep first 3 digits, mask rest
    String.slice(input, 0, 3) <> "*****"
  end

  defp anonymize_input(_input, _type), do: "***"

  defp generate_csv_export(data) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    """
    Golden Path Analytics Export
    Generated,#{timestamp}
    Timeframe,#{data.timeframe}

    Summary Metrics
    Metric,Value
    Total Investigations,#{data.summary.total_investigations}
    Completed Investigations,#{data.summary.completed_investigations}
    Failed Investigations,#{data.summary.failed_investigations}
    Completion Rate,#{data.summary.completion_rate}%
    PDF Export Count,#{data.summary.pdf_export_count}
    PDF Export Rate,#{data.summary.pdf_export_rate}%
    Average Duration,#{data.summary.average_duration_formatted}

    Performance Metrics
    Metric,Value
    Average Investigation Duration (ms),#{data.performance.investigation_duration.average_ms}
    P50 Duration (ms),#{data.performance.investigation_duration.p50_ms}
    P90 Duration (ms),#{data.performance.investigation_duration.p90_ms}
    P99 Duration (ms),#{data.performance.investigation_duration.p99_ms}
    Error Rate,#{Float.round(data.performance.error_rate * 100, 2)}%
    Throughput (per hour),#{data.performance.throughput_per_hour}

    Session Analytics
    Metric,Value
    Active Sessions,#{data.sessions.active_sessions}
    Total Sessions,#{data.sessions.total_sessions}
    Average Session Duration (s),#{data.sessions.average_session_duration_seconds}
    """
  end

  # ============================================================================
  # Private Functions - Scheduling
  # ============================================================================

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup_old_events, to_timeout(minute: 15))
  end

  defp schedule_aggregation do
    Process.send_after(self(), :aggregate_metrics, to_timeout(second: 30))
  end

  defp schedule_session_cleanup do
    Process.send_after(self(), :cleanup_sessions, to_timeout(minute: 5))
  end

  defp aggregate_metrics do
    # Pre-compute metrics for each timeframe
    Enum.each([:last_1h, :last_24h, :last_7d, :last_30d], fn timeframe ->
      metrics = %{
        summary: get_summary_metrics(timeframe),
        investigations: get_investigation_breakdown(timeframe),
        performance: calculate_performance_metrics(timeframe),
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      :ets.insert(@table_metrics, {{:aggregated, timeframe}, metrics})
    end)
  end

  defp attach_telemetry_handlers do
    events = [
      [:golden_path, :investigation, :started],
      [:golden_path, :investigation, :completed],
      [:golden_path, :investigation, :failed],
      [:golden_path, :pdf_export, :requested],
      [:golden_path, :page, :viewed],
      [:golden_path, :agent, :executed]
    ]

    :telemetry.attach_many(
      "golden-path-analytics-handler",
      events,
      &__MODULE__.handle_telemetry_event/4,
      nil
    )
  end

  @doc false
  def handle_telemetry_event(_event, _measurements, _metadata, _config) do
    # Events are tracked via cast, this is for external telemetry integration
    :ok
  end

  defp broadcast_event(event) do
    PubSub.broadcast(
      PrismaticWeb.PubSub,
      "golden_path:analytics:events",
      {:golden_path_event, event}
    )
  rescue
    ArgumentError ->
      # PubSub not available in tests
      :ok
  end
end
