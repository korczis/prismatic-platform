defmodule Prismatic.Autonomous.LearningMemoryServer do
  @moduledoc """
  Persistent Learning Memory Server for Autonomous Development.

  Maintains a knowledge base of:
  - Successful code generation patterns
  - Failed generation patterns to avoid
  - Requirement-to-code mappings
  - Evolution strategies that worked
  - Cross-domain pattern correlations

  ## Memory Types

  1. **Short-term Memory (ETS)** - Recent patterns, fast access
  2. **Long-term Memory (Persistent)** - Successful patterns, durable
  3. **Episodic Memory** - Specific generation events
  4. **Semantic Memory** - Generalized knowledge and rules

  ## Usage

  ```elixir
  # Store a successful pattern
  :ok = LearningMemoryServer.store_pattern(:success, %{
    requirement_type: :genserver,
    capabilities: [:caching],
    code_pattern: code_ast,
    fitness: 0.95
  })

  # Retrieve relevant patterns
  {:ok, patterns} = LearningMemoryServer.recall_patterns(%{
    requirement_type: :genserver,
    capabilities: [:caching]
  })

  # Get learning insights
  {:ok, insights} = LearningMemoryServer.get_insights()
  ```
  """

  use GenServer
  require Logger

  @ets_table :learning_memory_cache
  @memory_cleanup_interval :timer.hours(1)
  @max_short_term_patterns 1000
  @max_episodic_events 500

  defstruct [
    :server_id,
    :started_at,
    :short_term_memory,
    :long_term_memory,
    :episodic_memory,
    :semantic_rules,
    :metrics
  ]

  @type pattern :: %{
          id: String.t(),
          type: :success | :failure | :partial,
          requirement_type: atom(),
          capabilities: [atom()],
          code_pattern: map(),
          fitness: float(),
          created_at: DateTime.t(),
          access_count: non_neg_integer()
        }

  @type insight :: %{
          type: atom(),
          description: String.t(),
          confidence: float(),
          supporting_patterns: [String.t()]
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Learning Memory Server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a pattern in memory.

  ## Parameters

  - `type` - :success, :failure, or :partial
  - `pattern_data` - Pattern data map
  """
  @spec store_pattern(atom(), map()) :: :ok | {:error, term()}
  def store_pattern(type, pattern_data) do
    GenServer.call(__MODULE__, {:store_pattern, type, pattern_data}, 15_000)
  end

  @doc """
  Recall patterns matching a query.

  ## Parameters

  - `query` - Query map with matching criteria
  - `opts` - Options including :limit, :min_fitness

  ## Returns

  - `{:ok, [pattern]}` - Matching patterns
  """
  @spec recall_patterns(map(), keyword()) :: {:ok, [pattern()]}
  def recall_patterns(query, opts \\ []) do
    GenServer.call(__MODULE__, {:recall_patterns, query, opts}, 15_000)
  end

  @doc """
  Record an episodic event.

  ## Parameters

  - `event_type` - Type of event
  - `event_data` - Event details
  """
  @spec record_event(atom(), map()) :: :ok
  def record_event(event_type, event_data) do
    GenServer.cast(__MODULE__, {:record_event, event_type, event_data})
  end

  @doc """
  Get learning insights derived from stored patterns.
  """
  @spec get_insights() :: {:ok, [insight()]}
  def get_insights do
    GenServer.call(__MODULE__, :get_insights, 5_000)
  end

  @doc """
  Get memory statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Export all patterns for backup.
  """
  @spec export_patterns() :: {:ok, map()}
  def export_patterns do
    GenServer.call(__MODULE__, :export_patterns, 5_000)
  end

  @doc """
  Import patterns from backup.
  """
  @spec import_patterns(map()) :: :ok | {:error, term()}
  def import_patterns(data) do
    GenServer.call(__MODULE__, {:import_patterns, data}, 15_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    server_id = "memory-#{:rand.uniform(100_000)}"

    # Initialize ETS for fast pattern lookup
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    state = %__MODULE__{
      server_id: server_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      short_term_memory: %{},
      long_term_memory: load_long_term_memory(opts),
      episodic_memory: [],
      semantic_rules: initialize_semantic_rules(),
      metrics: %{
        patterns_stored: 0,
        patterns_recalled: 0,
        events_recorded: 0,
        insights_generated: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }

    # Schedule periodic cleanup
    schedule_cleanup()

    Logger.info("[LearningMemoryServer] Initialized: #{server_id}")
    Logger.info("[LearningMemoryServer] Long-term patterns: #{map_size(state.long_term_memory)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:store_pattern, type, pattern_data}, _from, state) do
    case do_store_pattern(type, pattern_data, state) do
      {:ok, pattern_id, new_state} ->
        {:reply, {:ok, pattern_id}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:recall_patterns, query, opts}, _from, state) do
    {patterns, new_state} = do_recall_patterns(query, opts, state)
    {:reply, {:ok, patterns}, new_state}
  end

  @impl true
  def handle_call(:get_insights, _from, state) do
    insights = generate_insights(state)
    new_metrics = %{state.metrics | insights_generated: state.metrics.insights_generated + 1}
    {:reply, {:ok, insights}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      server_id: state.server_id,
      started_at: state.started_at,
      short_term_count: map_size(state.short_term_memory),
      long_term_count: map_size(state.long_term_memory),
      episodic_count: length(state.episodic_memory),
      semantic_rules_count: length(state.semantic_rules),
      ets_size: :ets.info(@ets_table, :size),
      metrics: state.metrics
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call(:export_patterns, _from, state) do
    export = %{
      version: "1.0",
      exported_at: DateTime.utc_now() |> DateTime.truncate(:second),
      short_term_memory: state.short_term_memory,
      long_term_memory: state.long_term_memory,
      semantic_rules: state.semantic_rules
    }

    {:reply, {:ok, export}, state}
  end

  @impl true
  def handle_call({:import_patterns, data}, _from, state) do
    try do
      new_state = %{
        state
        | long_term_memory:
            Map.merge(state.long_term_memory, Map.get(data, :long_term_memory, %{})),
          semantic_rules: Map.get(data, :semantic_rules, []) ++ state.semantic_rules
      }

      # Rebuild ETS cache
      rebuild_ets_cache(new_state)

      {:reply, :ok, new_state}
    rescue
      e -> {:reply, {:error, e}, state}
    end
  end

  @impl true
  def handle_cast({:record_event, event_type, event_data}, state) do
    event = %{
      id: generate_id(),
      type: event_type,
      data: event_data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    new_episodic = [event | Enum.take(state.episodic_memory, @max_episodic_events - 1)]
    new_metrics = %{state.metrics | events_recorded: state.metrics.events_recorded + 1}

    {:noreply, %{state | episodic_memory: new_episodic, metrics: new_metrics}}
  end

  @impl true
  def handle_info(:cleanup, state) do
    new_state = cleanup_memory(state)
    schedule_cleanup()
    {:noreply, new_state}
  end

  # ============================================================================
  # Pattern Storage
  # ============================================================================

  defp do_store_pattern(type, pattern_data, state) do
    pattern_id = generate_id()

    pattern = %{
      id: pattern_id,
      type: type,
      requirement_type: Map.get(pattern_data, :requirement_type),
      capabilities: Map.get(pattern_data, :capabilities, []),
      code_pattern: Map.get(pattern_data, :code_pattern),
      fitness: Map.get(pattern_data, :fitness, 0.0),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      access_count: 0,
      metadata: Map.get(pattern_data, :metadata, %{})
    }

    # Store in short-term memory
    new_short_term =
      Map.put(state.short_term_memory, pattern_id, pattern)
      |> maybe_trim_short_term()

    # Store in ETS for fast lookup
    :ets.insert(@ets_table, {pattern_id, pattern})

    # Promote to long-term if high fitness
    new_long_term =
      if pattern.fitness >= 0.9 do
        Map.put(state.long_term_memory, pattern_id, pattern)
      else
        state.long_term_memory
      end

    new_metrics = %{state.metrics | patterns_stored: state.metrics.patterns_stored + 1}

    new_state = %{
      state
      | short_term_memory: new_short_term,
        long_term_memory: new_long_term,
        metrics: new_metrics
    }

    Logger.debug(
      "[LearningMemoryServer] Stored pattern #{pattern_id} (type: #{type}, fitness: #{pattern.fitness})"
    )

    {:ok, pattern_id, new_state}
  rescue
    e ->
      Logger.error("[LearningMemoryServer] Failed to store pattern: #{inspect(e)}")
      {:error, e}
  end

  defp maybe_trim_short_term(memory) when map_size(memory) > @max_short_term_patterns do
    # Remove oldest patterns
    memory
    |> Enum.sort_by(fn {_, p} -> p.created_at end, DateTime)
    |> Enum.take(@max_short_term_patterns)
    |> Map.new()
  end

  defp maybe_trim_short_term(memory), do: memory

  # ============================================================================
  # Pattern Recall
  # ============================================================================

  defp do_recall_patterns(query, opts, state) do
    limit = Keyword.get(opts, :limit, 10)
    min_fitness = Keyword.get(opts, :min_fitness, 0.0)

    # Check ETS cache first
    cached_patterns = recall_from_cache(query)

    {patterns, cache_hit} =
      if Enum.any?(cached_patterns) do
        {cached_patterns, true}
      else
        # Search memory stores
        patterns = search_memories(query, state)
        {patterns, false}
      end

    # Filter and sort
    filtered =
      patterns
      |> Enum.filter(&(&1.fitness >= min_fitness))
      |> Enum.filter(&matches_query?(&1, query))
      |> Enum.sort_by(& &1.fitness, :desc)
      |> Enum.take(limit)

    # Update access counts
    Enum.each(filtered, &update_access_count/1)

    # Update metrics
    new_metrics = %{
      state.metrics
      | patterns_recalled: state.metrics.patterns_recalled + 1,
        cache_hits: state.metrics.cache_hits + if(cache_hit, do: 1, else: 0),
        cache_misses: state.metrics.cache_misses + if(cache_hit, do: 0, else: 1)
    }

    {filtered, %{state | metrics: new_metrics}}
  end

  defp recall_from_cache(query) do
    # Build match spec for ETS lookup
    requirement_type = Map.get(query, :requirement_type)

    :ets.foldl(
      fn {_id, pattern}, acc ->
        if pattern.requirement_type == requirement_type do
          [pattern | acc]
        else
          acc
        end
      end,
      [],
      @ets_table
    )
  end

  defp search_memories(_query, state) do
    short_term = Map.values(state.short_term_memory)
    long_term = Map.values(state.long_term_memory)

    (short_term ++ long_term)
    |> Enum.uniq_by(& &1.id)
  end

  defp matches_query?(pattern, query) do
    requirement_match =
      is_nil(Map.get(query, :requirement_type)) or
        pattern.requirement_type == Map.get(query, :requirement_type)

    capabilities_match =
      is_nil(Map.get(query, :capabilities)) or
        Enum.all?(Map.get(query, :capabilities, []), &(&1 in pattern.capabilities))

    requirement_match and capabilities_match
  end

  defp update_access_count(pattern) do
    case :ets.lookup(@ets_table, pattern.id) do
      [{id, p}] ->
        updated = %{p | access_count: p.access_count + 1}
        :ets.insert(@ets_table, {id, updated})

      [] ->
        :ok
    end
  end

  # ============================================================================
  # Insight Generation
  # ============================================================================

  defp generate_insights(state) do
    insights = []

    # Analyze success patterns
    success_patterns =
      state.long_term_memory
      |> Map.values()
      |> Enum.filter(&(&1.type == :success))

    # Insight: Most successful requirement types
    type_success =
      success_patterns
      |> Enum.group_by(& &1.requirement_type)
      |> Enum.map(fn {type, patterns} ->
        avg_fitness = Enum.sum(Enum.map(patterns, & &1.fitness)) / length(patterns)
        {type, avg_fitness, length(patterns)}
      end)
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(3)

    type_insights =
      Enum.map(type_success, fn {type, avg_fitness, count} ->
        %{
          type: :requirement_type_success,
          description:
            "#{type} has #{Float.round(avg_fitness * 100, 1)}% average success rate (#{count} samples)",
          confidence: min(1.0, count / 10),
          supporting_patterns: []
        }
      end)

    # Insight: Most successful capability combinations
    capability_success =
      success_patterns
      |> Enum.flat_map(fn p ->
        for c <- p.capabilities, do: {c, p.fitness}
      end)
      |> Enum.group_by(&elem(&1, 0))
      |> Enum.map(fn {cap, entries} ->
        avg = Enum.sum(Enum.map(entries, &elem(&1, 1))) / length(entries)
        {cap, avg, length(entries)}
      end)
      |> Enum.sort_by(&elem(&1, 1), :desc)
      |> Enum.take(3)

    capability_insights =
      Enum.map(capability_success, fn {cap, avg_fitness, count} ->
        %{
          type: :capability_success,
          description:
            "#{cap} capability achieves #{Float.round(avg_fitness * 100, 1)}% average fitness",
          confidence: min(1.0, count / 5),
          supporting_patterns: []
        }
      end)

    # Insight: Recent learning trends
    recent_events = Enum.take(state.episodic_memory, 50)

    success_rate =
      Enum.count(recent_events, &(&1.type == :generation_success)) / max(1, length(recent_events))

    trend_insight = %{
      type: :learning_trend,
      description:
        "Recent success rate: #{Float.round(success_rate * 100, 1)}% (last #{length(recent_events)} events)",
      confidence: min(1.0, length(recent_events) / 50),
      supporting_patterns: []
    }

    insights ++ type_insights ++ capability_insights ++ [trend_insight]
  end

  # ============================================================================
  # Semantic Rules
  # ============================================================================

  defp initialize_semantic_rules do
    [
      %{
        id: "rule-genserver-caching",
        pattern: %{requirement_type: :genserver, capabilities: [:caching]},
        recommendation: "Use ETS for high-performance caching in GenServers",
        confidence: 0.9
      },
      %{
        id: "rule-supervisor-resilience",
        pattern: %{requirement_type: :supervisor},
        recommendation: "Prefer :one_for_one strategy for isolated failures",
        confidence: 0.85
      },
      %{
        id: "rule-validation-types",
        pattern: %{capabilities: [:validation]},
        recommendation: "Add comprehensive typespecs for validated data",
        confidence: 0.8
      },
      %{
        id: "rule-streaming-backpressure",
        pattern: %{capabilities: [:streaming]},
        recommendation: "Implement backpressure with GenStage or Flow",
        confidence: 0.9
      }
    ]
  end

  # ============================================================================
  # Memory Management
  # ============================================================================

  defp load_long_term_memory(_opts) do
    # Would load from persistent storage in production
    %{}
  end

  defp rebuild_ets_cache(state) do
    :ets.delete_all_objects(@ets_table)

    # Load short-term memory
    Enum.each(state.short_term_memory, fn {id, pattern} ->
      :ets.insert(@ets_table, {id, pattern})
    end)

    # Load long-term memory
    Enum.each(state.long_term_memory, fn {id, pattern} ->
      :ets.insert(@ets_table, {id, pattern})
    end)
  end

  defp cleanup_memory(state) do
    # Clean up old short-term patterns
    cutoff = DateTime.add(DateTime.utc_now(), -3600, :second) |> DateTime.truncate(:second)

    new_short_term =
      state.short_term_memory
      |> Enum.filter(fn {_, pattern} ->
        DateTime.compare(pattern.created_at, cutoff) == :gt or pattern.access_count > 5
      end)
      |> Map.new()

    # Clean up episodic memory
    new_episodic = Enum.take(state.episodic_memory, @max_episodic_events)

    # Rebuild ETS
    rebuild_ets_cache(%{state | short_term_memory: new_short_term})

    Logger.debug(
      "[LearningMemoryServer] Cleanup complete: #{map_size(state.short_term_memory) - map_size(new_short_term)} patterns removed"
    )

    %{state | short_term_memory: new_short_term, episodic_memory: new_episodic}
  end

  defp schedule_cleanup do
    Process.send_after(self(), :cleanup, @memory_cleanup_interval)
  end

  # ============================================================================
  # Utilities
  # ============================================================================

  defp generate_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "mem-#{timestamp}-#{random}"
  end
end
