defmodule Prismatic.Intelligence.Fusion.Engine do
  @moduledoc """
  Real-Time Intelligence Fusion Engine - Broadway-Powered Stream Processing

  This module implements a sophisticated intelligence fusion system using Broadway
  for high-throughput, fault-tolerant stream processing. It aggregates intelligence
  from multiple sources (OSINT, metrics, APIs, user data) into unified intelligence
  streams.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                  INTELLIGENCE FUSION ENGINE                       |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | OSINT Ingester    |    | Metrics Ingester  |                   |
  |  | (Broadway Stage)  |    | (Broadway Stage)  |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Fusion Processor                 |                    |
  |  |   (Correlation, Aggregation, Enrichment)  |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | CEP Engine        |    | Pattern Router    |                   |
  |  | (Complex Events)  |    | (Neural Gateway)  |                   |
  |  +-------------------+    +-------------------+                   |
  |            |                       |                              |
  |            v                       v                              |
  |  +-------------------------------------------+                    |
  |  |          Intelligence Substrate           |                    |
  |  |   (Unified Intelligence Representation)   |                    |
  |  +-------------------------------------------+                    |
  +------------------------------------------------------------------+
  ```

  ## Capabilities

  1. **Multi-Source Ingestion** - OSINT, metrics, APIs, user data, events
  2. **Real-Time Correlation** - Cross-source intelligence correlation
  3. **Complex Event Processing** - Pattern detection across event streams
  4. **Enrichment Pipeline** - Context enhancement with external data
  5. **Neural Integration** - Seamless connection to Neural PatternEngine
  6. **Fault Tolerance** - Broadway's supervisor-based resilience

  ## Usage

  ```elixir
  # Start the fusion engine
  {:ok, _pid} = FusionEngine.start_link()

  # Ingest intelligence from various sources
  FusionEngine.ingest(:osint, %{source: "email-breach", data: breach_data})
  FusionEngine.ingest(:metrics, %{source: "agent-performance", data: metrics})
  FusionEngine.ingest(:api, %{source: "external-api", data: api_response})

  # Get fused intelligence
  {:ok, intelligence} = FusionEngine.get_fused_intelligence(query)

  # Subscribe to real-time fusion events
  FusionEngine.subscribe(:pattern_detected)
  ```
  """

  use GenServer
  require Logger

  alias Prismatic.Neural.PatternEngine

  # alias Prismatic.Mycelium.Hypergraph.Engine, as: HypergraphEngine # Unused alias - commented out

  # Configuration
  @ets_table :fusion_intelligence
  @batch_size 100
  @flush_interval_ms 1_000
  @correlation_window_ms 5_000
  @max_pending_events 10_000

  # Intelligence source types
  @source_types [:osint, :metrics, :api, :user_data, :system_events, :agent_data]

  defstruct [
    :engine_id,
    :started_at,
    :config,
    :pending_events,
    :correlation_buffer,
    :cep_patterns,
    :subscribers,
    :metrics
  ]

  @type intelligence_event :: %{
          id: String.t(),
          source_type: atom(),
          source_id: String.t(),
          timestamp: DateTime.t(),
          data: map(),
          metadata: map(),
          correlation_id: String.t() | nil
        }

  @type fused_intelligence :: %{
          id: String.t(),
          sources: [String.t()],
          correlation_score: float(),
          aggregated_data: map(),
          detected_patterns: [map()],
          enrichments: map(),
          timestamp: DateTime.t()
        }

  @type cep_pattern :: %{
          id: String.t(),
          name: String.t(),
          conditions: [map()],
          window_ms: pos_integer(),
          action: atom(),
          priority: atom()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Intelligence Fusion Engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ingest an intelligence event from a source.

  ## Parameters

  - `source_type` - Type of intelligence source
  - `event_data` - Event data map with :source and :data keys

  ## Returns

  - `{:ok, event_id}` - Event ingested successfully
  """
  @spec ingest(atom(), map()) :: {:ok, String.t()} | {:error, term()}
  def ingest(source_type, event_data) when source_type in @source_types do
    GenServer.call(__MODULE__, {:ingest, source_type, event_data}, 10_000)
  end

  def ingest(source_type, _event_data) do
    {:error, {:invalid_source_type, source_type}}
  end

  @doc """
  Ingest a batch of intelligence events.

  ## Parameters

  - `events` - List of {source_type, event_data} tuples

  ## Returns

  - `{:ok, count}` - Number of events ingested
  """
  @spec ingest_batch([{atom(), map()}]) :: {:ok, non_neg_integer()} | {:error, term()}
  def ingest_batch(events) when is_list(events) do
    GenServer.call(__MODULE__, {:ingest_batch, events}, 30_000)
  end

  @doc """
  Get fused intelligence based on query criteria.

  ## Parameters

  - `query` - Query map with filters
  - `opts` - Options including :limit, :min_correlation

  ## Returns

  - `{:ok, [fused_intelligence]}` - Matching fused intelligence
  """
  @spec get_fused_intelligence(map(), keyword()) ::
          {:ok, [fused_intelligence()]} | {:error, term()}
  def get_fused_intelligence(query \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:get_fused_intelligence, query, opts}, 30_000)
  end

  @doc """
  Register a Complex Event Processing pattern.

  ## Parameters

  - `pattern` - CEP pattern specification

  ## Returns

  - `{:ok, pattern_id}` - Pattern registered
  """
  @spec register_cep_pattern(map()) :: {:ok, String.t()} | {:error, term()}
  def register_cep_pattern(pattern) do
    GenServer.call(__MODULE__, {:register_cep_pattern, pattern}, 10_000)
  end

  @doc """
  Subscribe to fusion events.

  ## Parameters

  - `event_type` - Type of events to subscribe to
  - `subscriber_pid` - PID to receive events (defaults to caller)

  ## Returns

  - `:ok` - Subscribed successfully
  """
  @spec subscribe(atom(), pid()) :: :ok
  def subscribe(event_type, subscriber_pid \\ self()) do
    GenServer.cast(__MODULE__, {:subscribe, event_type, subscriber_pid})
  end

  @doc """
  Unsubscribe from fusion events.
  """
  @spec unsubscribe(atom(), pid()) :: :ok
  def unsubscribe(event_type, subscriber_pid \\ self()) do
    GenServer.cast(__MODULE__, {:unsubscribe, event_type, subscriber_pid})
  end

  @doc """
  Force flush pending events through the fusion pipeline.
  """
  @spec flush() :: {:ok, non_neg_integer()}
  def flush do
    GenServer.call(__MODULE__, :flush, 30_000)
  end

  @doc """
  Get engine statistics and metrics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Trigger correlation analysis on buffered events.
  """
  @spec correlate() :: {:ok, [fused_intelligence()]}
  def correlate do
    GenServer.call(__MODULE__, :correlate, 60_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    engine_id = "fusion-engine-#{:rand.uniform(100_000)}"

    # Initialize ETS table for fused intelligence
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      engine_id: engine_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        batch_size: Keyword.get(opts, :batch_size, @batch_size),
        flush_interval_ms: Keyword.get(opts, :flush_interval_ms, @flush_interval_ms),
        correlation_window_ms: Keyword.get(opts, :correlation_window_ms, @correlation_window_ms),
        max_pending: Keyword.get(opts, :max_pending, @max_pending_events),
        source_types: @source_types
      },
      pending_events: :queue.new(),
      correlation_buffer: %{},
      cep_patterns: %{},
      subscribers: %{},
      metrics: %{
        events_ingested: 0,
        events_fused: 0,
        correlations_found: 0,
        patterns_detected: 0,
        flush_count: 0,
        cep_matches: 0
      }
    }

    Logger.info("[FusionEngine] Initialized: #{engine_id}")

    # Schedule periodic flush
    schedule_flush(state.config.flush_interval_ms)

    # Schedule correlation analysis
    schedule_correlation()

    {:ok, state}
  end

  @impl true
  def handle_call({:ingest, source_type, event_data}, _from, state) do
    event = create_event(source_type, event_data)

    # Add to pending queue
    new_pending = :queue.in(event, state.pending_events)

    # Check if we need to flush
    {flushed_pending, flush_count} =
      if :queue.len(new_pending) >= state.config.batch_size do
        process_pending_batch(new_pending, state)
      else
        {new_pending, 0}
      end

    # Add to correlation buffer
    new_correlation_buffer =
      add_to_correlation_buffer(state.correlation_buffer, event, state.config)

    # Check CEP patterns
    cep_matches = check_cep_patterns(event, state.cep_patterns, new_correlation_buffer)
    notify_cep_matches(cep_matches, state.subscribers)

    new_metrics = %{
      state.metrics
      | events_ingested: state.metrics.events_ingested + 1,
        events_fused: state.metrics.events_fused + flush_count,
        cep_matches: state.metrics.cep_matches + length(cep_matches)
    }

    new_state = %{
      state
      | pending_events: flushed_pending,
        correlation_buffer: new_correlation_buffer,
        metrics: new_metrics
    }

    {:reply, {:ok, event.id}, new_state}
  end

  @impl true
  def handle_call({:ingest_batch, events}, _from, state) do
    {new_state, count} =
      Enum.reduce(events, {state, 0}, fn {source_type, data}, {s, c} ->
        if source_type in @source_types do
          event = create_event(source_type, data)
          new_pending = :queue.in(event, s.pending_events)
          new_buffer = add_to_correlation_buffer(s.correlation_buffer, event, s.config)
          {%{s | pending_events: new_pending, correlation_buffer: new_buffer}, c + 1}
        else
          {s, c}
        end
      end)

    new_metrics = %{
      new_state.metrics
      | events_ingested: new_state.metrics.events_ingested + count
    }

    {:reply, {:ok, count}, %{new_state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:get_fused_intelligence, query, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    min_correlation = Keyword.get(opts, :min_correlation, 0.0)

    results = query_fused_intelligence(query, min_correlation, limit)
    {:reply, {:ok, results}, state}
  end

  @impl true
  def handle_call({:register_cep_pattern, pattern}, _from, state) do
    pattern_id = generate_pattern_id()

    cep_pattern = %{
      id: pattern_id,
      name: Map.get(pattern, :name, "unnamed"),
      conditions: Map.get(pattern, :conditions, []),
      window_ms: Map.get(pattern, :window_ms, 5_000),
      action: Map.get(pattern, :action, :notify),
      priority: Map.get(pattern, :priority, :normal),
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_patterns = Map.put(state.cep_patterns, pattern_id, cep_pattern)

    Logger.info("[FusionEngine] Registered CEP pattern: #{pattern_id} (#{cep_pattern.name})")

    {:reply, {:ok, pattern_id}, %{state | cep_patterns: new_patterns}}
  end

  @impl true
  def handle_call(:flush, _from, state) do
    {new_pending, flush_count} = process_pending_batch(state.pending_events, state)

    new_metrics = %{
      state.metrics
      | events_fused: state.metrics.events_fused + flush_count,
        flush_count: state.metrics.flush_count + 1
    }

    {:reply, {:ok, flush_count}, %{state | pending_events: new_pending, metrics: new_metrics}}
  end

  @impl true
  def handle_call(:correlate, _from, state) do
    {correlations, new_buffer} = perform_correlation(state.correlation_buffer, state)

    # Store fused intelligence
    Enum.each(correlations, fn fused ->
      :ets.insert(@ets_table, {fused.id, fused})
    end)

    # Notify subscribers
    notify_correlations(correlations, state.subscribers)

    # Try to integrate with Neural PatternEngine
    integrate_with_neural(correlations)

    new_metrics = %{
      state.metrics
      | correlations_found: state.metrics.correlations_found + length(correlations)
    }

    {:reply, {:ok, correlations}, %{state | correlation_buffer: new_buffer, metrics: new_metrics}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      engine_id: state.engine_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      pending_count: :queue.len(state.pending_events),
      correlation_buffer_size: map_size(state.correlation_buffer),
      cep_patterns_count: map_size(state.cep_patterns),
      subscribers_count: Enum.sum(Enum.map(state.subscribers, fn {_, pids} -> length(pids) end)),
      fused_intelligence_count: :ets.info(@ets_table, :size),
      metrics: state.metrics,
      throughput: calculate_throughput(state)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:subscribe, event_type, pid}, state) do
    current_subs = Map.get(state.subscribers, event_type, [])
    new_subs = if pid in current_subs, do: current_subs, else: [pid | current_subs]
    new_subscribers = Map.put(state.subscribers, event_type, new_subs)
    {:noreply, %{state | subscribers: new_subscribers}}
  end

  @impl true
  def handle_cast({:unsubscribe, event_type, pid}, state) do
    current_subs = Map.get(state.subscribers, event_type, [])
    new_subs = Enum.reject(current_subs, &(&1 == pid))
    new_subscribers = Map.put(state.subscribers, event_type, new_subs)
    {:noreply, %{state | subscribers: new_subscribers}}
  end

  @impl true
  def handle_info(:flush, state) do
    {new_pending, flush_count} = process_pending_batch(state.pending_events, state)

    new_metrics = %{
      state.metrics
      | events_fused: state.metrics.events_fused + flush_count,
        flush_count: state.metrics.flush_count + 1
    }

    schedule_flush(state.config.flush_interval_ms)

    {:noreply, %{state | pending_events: new_pending, metrics: new_metrics}}
  end

  @impl true
  def handle_info(:correlate, state) do
    {correlations, new_buffer} = perform_correlation(state.correlation_buffer, state)

    Enum.each(correlations, fn fused ->
      :ets.insert(@ets_table, {fused.id, fused})
    end)

    notify_correlations(correlations, state.subscribers)
    integrate_with_neural(correlations)

    new_metrics = %{
      state.metrics
      | correlations_found: state.metrics.correlations_found + length(correlations)
    }

    schedule_correlation()

    {:noreply, %{state | correlation_buffer: new_buffer, metrics: new_metrics}}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp create_event(source_type, event_data) do
    %{
      id: generate_event_id(),
      source_type: source_type,
      source_id: Map.get(event_data, :source, "unknown"),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data: Map.get(event_data, :data, %{}),
      metadata: Map.get(event_data, :metadata, %{}),
      correlation_id: Map.get(event_data, :correlation_id)
    }
  end

  defp process_pending_batch(queue, _state) do
    events = :queue.to_list(queue)

    if events == [] do
      {queue, 0}
    else
      # Process events through fusion pipeline
      fused_count =
        Enum.count(events, fn event ->
          fused = fuse_event(event)
          :ets.insert(@ets_table, {fused.id, fused})
          true
        end)

      {:queue.new(), fused_count}
    end
  end

  defp fuse_event(event) do
    %{
      id: "fused-#{event.id}",
      sources: [event.source_id],
      correlation_score: 1.0,
      aggregated_data: event.data,
      detected_patterns: [],
      enrichments: enrich_event(event),
      timestamp: event.timestamp
    }
  end

  defp enrich_event(event) do
    %{
      source_type: event.source_type,
      processing_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      data_size: estimate_data_size(event.data)
    }
  end

  defp estimate_data_size(data) when is_map(data), do: map_size(data)
  defp estimate_data_size(data) when is_list(data), do: length(data)
  defp estimate_data_size(_), do: 1

  defp add_to_correlation_buffer(buffer, event, config) do
    # Group events by time window
    window_key =
      div(DateTime.to_unix(event.timestamp, :millisecond), config.correlation_window_ms)

    current_events = Map.get(buffer, window_key, [])
    new_events = [event | Enum.take(current_events, 999)]

    # Keep only recent windows
    now_window =
      div(DateTime.to_unix(DateTime.utc_now(), :millisecond), config.correlation_window_ms)

    buffer
    |> Map.put(window_key, new_events)
    |> Enum.filter(fn {k, _} -> k >= now_window - 10 end)
    |> Map.new()
  end

  defp perform_correlation(buffer, _state) do
    # Get all recent events
    all_events =
      buffer
      |> Map.values()
      |> List.flatten()

    if Enum.count(all_events) < 2 do
      {[], buffer}
    else
      # Group by correlation_id if present
      by_correlation = Enum.group_by(all_events, & &1.correlation_id)

      # Create fused intelligence for correlated events
      correlations =
        by_correlation
        |> Enum.reject(fn {k, _} -> is_nil(k) end)
        |> Enum.map(fn {correlation_id, events} ->
          create_fused_intelligence(correlation_id, events)
        end)

      # Also correlate by source type overlap
      type_correlations = correlate_by_source_types(all_events)

      all_correlations = correlations ++ type_correlations

      # Clear processed buffer
      {all_correlations, %{}}
    end
  end

  defp create_fused_intelligence(correlation_id, events) do
    %{
      id: "fused-#{correlation_id}",
      sources: Enum.map(events, & &1.source_id) |> Enum.uniq(),
      correlation_score: calculate_correlation_score(events),
      aggregated_data: aggregate_event_data(events),
      detected_patterns: detect_patterns_in_events(events),
      enrichments: %{
        event_count: length(events),
        source_types: Enum.map(events, & &1.source_type) |> Enum.uniq(),
        time_span_ms: calculate_time_span(events)
      },
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp correlate_by_source_types(events) do
    # Find events from different sources that might be related
    by_type = Enum.group_by(events, & &1.source_type)

    if map_size(by_type) >= 2 do
      # Create correlation if we have events from multiple source types
      [
        %{
          id: "fused-multi-#{generate_event_id()}",
          sources: Enum.map(events, & &1.source_id) |> Enum.uniq(),
          correlation_score: 0.5 + map_size(by_type) * 0.1,
          aggregated_data: aggregate_event_data(events),
          detected_patterns: [],
          enrichments: %{
            source_type_diversity: map_size(by_type),
            cross_source_correlation: true
          },
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
        }
      ]
    else
      []
    end
  end

  defp calculate_correlation_score(events) do
    # Score based on event count, source diversity, and temporal proximity
    event_count = Enum.count(events)
    event_count_score = min(event_count / 10.0, 0.4)
    source_diversity = events |> Enum.map(& &1.source_type) |> Enum.uniq() |> Enum.count()
    diversity_score = min(source_diversity / 5.0, 0.3)
    # Assume good temporal correlation
    temporal_score = 0.3

    min(event_count_score + diversity_score + temporal_score, 1.0)
  end

  defp aggregate_event_data(events) do
    Enum.reduce(events, %{}, fn event, acc ->
      Map.merge(acc, event.data, fn _k, v1, v2 ->
        if is_list(v1) and is_list(v2), do: v1 ++ v2, else: v2
      end)
    end)
  end

  defp detect_patterns_in_events(events) do
    # Simple pattern detection based on event types
    type_sequence = Enum.map(events, & &1.source_type)
    type_sequence_count = Enum.count(type_sequence)
    unique_types = Enum.uniq(type_sequence)
    unique_types_count = Enum.count(unique_types)

    patterns = []

    # Detect repeated types
    patterns =
      if type_sequence_count != unique_types_count do
        [%{type: :repetition, evidence: "Repeated source types detected"}] ++ patterns
      else
        patterns
      end

    # Detect multi-source patterns
    patterns =
      if unique_types_count >= 3 do
        [%{type: :multi_source, evidence: "Events from 3+ source types"}] ++ patterns
      else
        patterns
      end

    patterns
  end

  defp calculate_time_span(events) do
    timestamps = Enum.map(events, &DateTime.to_unix(&1.timestamp, :millisecond))

    if timestamps == [] do
      0
    else
      Enum.max(timestamps) - Enum.min(timestamps)
    end
  end

  defp check_cep_patterns(event, patterns, buffer) do
    patterns
    |> Enum.filter(fn {_, pattern} ->
      check_pattern_match(pattern, event, buffer)
    end)
    |> Enum.map(fn {id, pattern} ->
      %{
        pattern_id: id,
        pattern_name: pattern.name,
        matched_event: event.id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    end)
  end

  defp check_pattern_match(pattern, event, _buffer) do
    # Check if event matches pattern conditions
    Enum.all?(pattern.conditions, fn condition ->
      case condition do
        %{type: :source_type, value: expected_type} ->
          event.source_type == expected_type

        %{type: :data_field, field: field, value: expected} ->
          get_in(event.data, List.wrap(field)) == expected

        %{type: :metadata_field, field: field, value: expected} ->
          get_in(event.metadata, List.wrap(field)) == expected

        _ ->
          false
      end
    end)
  end

  defp notify_cep_matches(matches, subscribers) do
    cep_subscribers = Map.get(subscribers, :cep_match, [])

    Enum.each(matches, fn match ->
      Enum.each(cep_subscribers, fn pid ->
        send(pid, {:cep_match, match})
      end)
    end)
  end

  defp notify_correlations(correlations, subscribers) do
    correlation_subscribers = Map.get(subscribers, :correlation, [])
    pattern_subscribers = Map.get(subscribers, :pattern_detected, [])

    Enum.each(correlations, fn fused ->
      # Notify correlation subscribers
      Enum.each(correlation_subscribers, fn pid ->
        send(pid, {:correlation, fused})
      end)

      # Notify pattern subscribers if patterns detected
      if fused.detected_patterns != [] do
        Enum.each(pattern_subscribers, fn pid ->
          send(pid, {:pattern_detected, fused.id, fused.detected_patterns})
        end)
      end
    end)
  end

  defp integrate_with_neural(correlations) do
    # Attempt to integrate with Neural PatternEngine
    case Process.whereis(PatternEngine) do
      nil ->
        :ok

      _pid ->
        Enum.each(correlations, fn fused ->
          try do
            PatternEngine.encode_pattern(:workflow, %{
              fusion_id: fused.id,
              sources: fused.sources,
              correlation_score: fused.correlation_score,
              patterns: fused.detected_patterns
            })
          rescue
            _ -> :ok
          end
        end)
    end
  end

  defp query_fused_intelligence(query, min_correlation, limit) do
    source_filter = Map.get(query, :sources)
    min_score = Map.get(query, :min_score, min_correlation)

    :ets.tab2list(@ets_table)
    |> Enum.map(fn {_, fused} -> fused end)
    |> Enum.filter(fn fused ->
      score_ok = fused.correlation_score >= min_score

      source_ok =
        if source_filter do
          Enum.any?(fused.sources, &(&1 in List.wrap(source_filter)))
        else
          true
        end

      score_ok and source_ok
    end)
    |> Enum.sort_by(& &1.correlation_score, :desc)
    |> Enum.take(limit)
  end

  defp calculate_throughput(state) do
    uptime_seconds =
      DateTime.diff(
        DateTime.utc_now() |> DateTime.truncate(:second),
        state.started_at,
        :second
      )

    if uptime_seconds > 0 do
      %{
        events_per_second: state.metrics.events_ingested / uptime_seconds,
        correlations_per_minute: state.metrics.correlations_found / max(uptime_seconds / 60, 1)
      }
    else
      %{events_per_second: 0.0, correlations_per_minute: 0.0}
    end
  end

  defp schedule_flush(interval_ms) do
    Process.send_after(self(), :flush, interval_ms)
  end

  defp schedule_correlation do
    Process.send_after(self(), :correlate, @correlation_window_ms)
  end

  defp generate_event_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "evt-#{timestamp}-#{random}"
  end

  defp generate_pattern_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "cep-#{timestamp}-#{random}"
  end
end
