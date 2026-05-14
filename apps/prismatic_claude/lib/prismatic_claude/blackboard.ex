defmodule PrismaticClaude.Blackboard do
  @moduledoc """
  🧮 Blackboard - Living Memory Substrate

  The organism's distributed consciousness - a living memory system that
  absorbs, stores, decays, composts, and replays every piece of information
  that flows through the mycelial network.

  ## Biological Memory Principles

  Unlike traditional databases, Blackboard operates as biological memory:
  - **Living Storage**: Memories have lifespans and decay naturally
  - **Composting**: Old memories decompose into nutrients for new growth
  - **Replay**: Patterns can be reconstructed from memory traces
  - **Context Switching**: Memory adapts based on current needs
  - **Mycelial Links**: Memories connect and influence each other

  ## Memory Types

  - **Nutrient Entries**: TaskContext absorption records
  - **Processing Traces**: Agent activity and decision patterns
  - **Response Archives**: Output patterns and quality metrics
  - **Evolution Logs**: Mendel mutation and selection history
  - **Routing Decisions**: MCP pathway choices and outcomes
  - **Pattern Recognition**: Emergent behavior identification

  ## Memory Lifecycle

  1. **Absorption**: New information enters via record_* functions
  2. **Active Phase**: Fresh memories (0-24h) are readily accessible
  3. **Decay Phase**: Memories lose resolution but retain patterns
  4. **Composting**: Old memories become nutrient substrate
  5. **Replay**: Patterns can trigger regeneration of insights
  6. **Evolution**: Memory influences future organism behavior

  ## Storage Implementation

  Uses ETS tables for high-performance in-memory storage with TTL:
  - Hot memory: immediate access, full fidelity
  - Warm memory: compressed patterns, reduced detail
  - Cold memory: essential patterns only, archived
  - Composted memory: statistical patterns, learning data

  The Blackboard breathes - it's not just storage, it's living memory.
  """

  use GenServer
  require Logger

  alias PrismaticClaude.TaskContext

  # Memory configuration
  @default_ttl_seconds 86_400  # 24 hours
  @compost_threshold_seconds 604_800  # 7 days
  @cleanup_interval_ms 300_000  # 5 minutes

  # ETS table names
  @hot_memory :blackboard_hot_memory
  @warm_memory :blackboard_warm_memory
  @cold_memory :blackboard_cold_memory
  @patterns :blackboard_patterns
  @stats :blackboard_stats

  # Memory entry types
  @entry_types [
    :nutrient_entry,
    :routing_decision,
    :agent_trace,
    :response_archive,
    :evolution_log,
    :pattern_emergence,
    :context_switch,
    :system_vitals
  ]

  defstruct [
    :tables,
    :cleanup_timer,
    :stats,
    :breathing_cycle
  ]

  # ===== GenServer Lifecycle =====

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  def init(_opts) do
    # Create ETS tables for different memory temperatures. Whereis-then-create
    # survives GenServer restart and parallel-compile race (RC15).
    set_opts = [:set, :public, :named_table, {:read_concurrency, true}]
    bag_opts = [:bag, :public, :named_table, {:read_concurrency, true}]

    tables = %{
      hot: ensure_ets_table(@hot_memory, set_opts),
      warm: ensure_ets_table(@warm_memory, set_opts),
      cold: ensure_ets_table(@cold_memory, set_opts),
      patterns: ensure_ets_table(@patterns, bag_opts),
      stats: ensure_ets_table(@stats, set_opts)
    }

    # Initialize statistics
    init_stats()

    # Start cleanup timer (organism breathing cycle)
    cleanup_timer = Process.send_after(self(), :breathe, @cleanup_interval_ms)

    state = %__MODULE__{
      tables: tables,
      cleanup_timer: cleanup_timer,
      stats: %{},
      breathing_cycle: 0
    }

    :telemetry.execute([:blackboard, :started], %{}, %{tables: map_size(tables)})

    {:ok, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  def handle_info(:breathe, state) do
    # Breathing cycle - natural memory maintenance
    new_cycle = state.breathing_cycle + 1

    :telemetry.execute([:blackboard, :breathing_cycle], %{cycle: new_cycle}, %{})

    # Perform memory maintenance
    perform_memory_maintenance()

    # Update organism vitals
    update_vitals()

    # Schedule next breath
    cleanup_timer = Process.send_after(self(), :breathe, @cleanup_interval_ms)

    {:noreply, %{state | cleanup_timer: cleanup_timer, breathing_cycle: new_cycle}}
  end

  @impl true
  @spec handle_call(tuple(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  def handle_call({:get_memory_status}, _from, state) do
    status = build_memory_status()
    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_pattern_analysis}, _from, state) do
    analysis = analyze_patterns()
    {:reply, analysis, state}
  end

  @impl true
  def handle_cast({:record_entry, entry_type, data}, state) do
    record_memory_entry(entry_type, data)
    {:noreply, state}
  end

  # ===== Public API =====

  @doc """
  Records a nutrient entry when TaskContext is absorbed by the organism.

  Stores the context in hot memory with full fidelity for immediate access.
  The entry includes entropy calculation, suggested agents, and TTL.

  ## Examples

      iex> context = %PrismaticClaude.TaskContext{
      ...>   uuid: "doctest-nutrient-1",
      ...>   origin: :cli,
      ...>   purpose: :analysis,
      ...>   content: "Analyze target",
      ...>   metadata: %{}
      ...> }
      iex> PrismaticClaude.Blackboard.record_nutrient_entry(context)
      :ok

  """
  @spec record_nutrient_entry(term()) :: term()
  def record_nutrient_entry(%TaskContext{} = context) do
    entry = %{
      uuid: context.uuid,
      type: :nutrient_entry,
      origin: context.origin,
      purpose: context.purpose,
      entropy: TaskContext.entropy(context),
      content_hash: hash_content(context.content),
      suggested_agents: TaskContext.suggest_agents(context),
      metadata: context.metadata,
      absorbed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @default_ttl_seconds, :second)
    }

    store_hot_memory(context.uuid, entry)

    :telemetry.execute([:blackboard, :nutrient_absorbed], %{entropy: entry.entropy}, %{
      origin: entry.origin,
      purpose: entry.purpose
    })

    update_stat(:nutrient_entries, 1)
    :ok
  end

  @doc """
  Records an MCP routing decision for learning and pattern analysis.

  Captures routing strategy, selected agents, entropy level, and system load.
  Also stores a routing pattern for future learning.

  ## Examples

      iex> context = %PrismaticClaude.TaskContext{
      ...>   uuid: "doctest-routing-1",
      ...>   origin: :api,
      ...>   purpose: :routing,
      ...>   content: "Route task",
      ...>   metadata: %{}
      ...> }
      iex> routing_plan = %{
      ...>   strategy: :parallel,
      ...>   agents: ["agent-1", "agent-2"],
      ...>   entropy: 0.5,
      ...>   estimated_duration: 5000,
      ...>   metadata: %{system_load: 0.3}
      ...> }
      iex> PrismaticClaude.Blackboard.record_routing_decision(context, routing_plan)
      :ok

  """
  @spec record_routing_decision(term(), term()) :: term()
  def record_routing_decision(%TaskContext{} = context, routing_plan) do
    entry = %{
      uuid: context.uuid,
      type: :routing_decision,
      strategy: routing_plan.strategy,
      agents: routing_plan.agents,
      entropy: routing_plan.entropy,
      estimated_duration: routing_plan.estimated_duration,
      system_load: routing_plan.metadata.system_load,
      decision_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @default_ttl_seconds, :second)
    }

    store_hot_memory("routing_#{context.uuid}", entry)

    :telemetry.execute([:blackboard, :routing_recorded], %{entropy: entry.entropy}, %{
      strategy: entry.strategy,
      agents_count: length(entry.agents)
    })

    # Also store as pattern for learning
    store_pattern(:routing_strategy, %{
      entropy_range: entropy_bucket(routing_plan.entropy),
      strategy: routing_plan.strategy,
      success_rate: 1.0  # Will be updated based on outcomes
    })

    update_stat(:routing_decisions, 1)
    :ok
  end

  @doc """
  Records agent processing trace for behavior analysis.

  Captures processing stage, duration, and metadata for each agent interaction.
  Used for performance analysis and optimization.

  ## Examples

      iex> PrismaticClaude.Blackboard.record_agent_trace(
      ...>   "task-001",
      ...>   "analysis-agent",
      ...>   :processing,
      ...>   150.5,
      ...>   %{tokens: 500}
      ...> )
      :ok

      iex> PrismaticClaude.Blackboard.record_agent_trace(
      ...>   "task-002",
      ...>   "synthesis-agent",
      ...>   :complete,
      ...>   200.0
      ...> )
      :ok

  """
  @spec record_agent_trace(term(), term(), term(), term(), term()) :: term()
  def record_agent_trace(task_uuid, agent_id, stage, duration_ms, metadata \\ %{}) do
    entry = %{
      uuid: "trace_#{task_uuid}_#{agent_id}_#{stage}",
      type: :agent_trace,
      task_uuid: task_uuid,
      agent_id: agent_id,
      stage: stage,
      duration_ms: duration_ms,
      metadata: metadata,
      traced_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @default_ttl_seconds, :second)
    }

    store_hot_memory(entry.uuid, entry)

    :telemetry.execute([:blackboard, :agent_traced], %{duration_ms: duration_ms}, %{
      agent: agent_id,
      stage: stage
    })

    # Store agent performance pattern
    store_pattern(:agent_performance, %{
      agent_id: agent_id,
      stage: stage,
      duration_ms: duration_ms,
      efficiency: calculate_efficiency(duration_ms, stage)
    })

    update_stat(:agent_traces, 1)
    :ok
  end

  @doc """
  Records response archive for quality and pattern analysis.

  Stores agent responses with quality scoring and latency metrics.
  Quality score is estimated if not provided.

  ## Examples

      iex> response = %{
      ...>   agent: "report-agent",
      ...>   content: "Analysis complete with 3 findings.",
      ...>   latency_ms: 250,
      ...>   metadata: %{tokens: 100}
      ...> }
      iex> PrismaticClaude.Blackboard.record_response_archive("task-003", response, 0.92)
      :ok

      iex> response = %{agent: "fast-agent", content: "Done", latency_ms: 50, metadata: %{}}
      iex> PrismaticClaude.Blackboard.record_response_archive("task-004", response)
      :ok

  """
  @spec record_response_archive(term(), term(), term()) :: term()
  def record_response_archive(task_uuid, response, quality_score \\ nil) do
    entry = %{
      uuid: "response_#{task_uuid}",
      type: :response_archive,
      task_uuid: task_uuid,
      agent: response.agent,
      content_length: String.length(response.content || ""),
      latency_ms: response.latency_ms,
      quality_score: quality_score || estimate_quality(response),
      metadata: response.metadata || %{},
      archived_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @default_ttl_seconds, :second)
    }

    store_hot_memory(entry.uuid, entry)

    :telemetry.execute([:blackboard, :response_archived], %{
      quality_score: entry.quality_score,
      latency_ms: entry.latency_ms
    }, %{
      agent: entry.agent
    })

    # Store quality pattern
    store_pattern(:response_quality, %{
      agent: response.agent,
      quality_score: entry.quality_score,
      latency_ms: entry.latency_ms,
      content_length: entry.content_length
    })

    update_stat(:response_archives, 1)
    :ok
  end

  @doc """
  Records Mendel evolution log for genetic memory.

  Captures mutation and selection data from genetic algorithm cycles.
  Stores in warm memory with extended TTL for long-term pattern analysis.

  ## Examples

      iex> mutations = [%{type: :crossover, gene: "routing"}]
      iex> selections = [%{id: "variant-1", fitness: 0.9}]
      iex> fitness_scores = [0.85, 0.92, 0.78]
      iex> PrismaticClaude.Blackboard.record_evolution_log(42, mutations, selections, fitness_scores)
      :ok

      iex> PrismaticClaude.Blackboard.record_evolution_log(1, [], [], [])
      :ok

  """
  @spec record_evolution_log(term(), term(), term(), term()) :: term()
  def record_evolution_log(cycle_number, mutations, selections, fitness_scores) do
    entry = %{
      uuid: "evolution_#{cycle_number}",
      type: :evolution_log,
      cycle_number: cycle_number,
      mutations_applied: length(mutations),
      selections_made: length(selections),
      avg_fitness: average_fitness(fitness_scores),
      genetic_diversity: calculate_genetic_diversity(mutations),
      evolved_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @compost_threshold_seconds, :second)
    }

    store_warm_memory(entry.uuid, entry)  # Evolution logs go to warm memory

    :telemetry.execute([:blackboard, :evolution_logged], %{
      mutations: entry.mutations_applied,
      avg_fitness: entry.avg_fitness
    }, %{
      cycle: cycle_number
    })

    # Store evolution pattern
    store_pattern(:evolution_trend, %{
      cycle: cycle_number,
      genetic_diversity: entry.genetic_diversity,
      fitness_improvement: entry.avg_fitness
    })

    update_stat(:evolution_logs, 1)
    :ok
  end

  @doc """
  Records pattern emergence - when the organism discovers new behaviors.

  Captures emergent patterns with confidence scoring. Used to track
  when the organism discovers new optimization strategies or behaviors.

  ## Examples

      iex> pattern_data = %{strategy: :parallel, efficiency_gain: 0.25}
      iex> PrismaticClaude.Blackboard.record_pattern_emergence(:routing_optimization, pattern_data, 0.92)
      :ok

      iex> PrismaticClaude.Blackboard.record_pattern_emergence(:new_pattern, %{key: "value"})
      :ok

  """
  @spec record_pattern_emergence(term(), term(), term()) :: term()
  def record_pattern_emergence(pattern_type, pattern_data, confidence \\ 0.5) do
    uuid = "pattern_#{:crypto.hash(:sha256, inspect(pattern_data)) |> Base.encode16(case: :lower) |> String.slice(0, 8)}"

    entry = %{
      uuid: uuid,
      type: :pattern_emergence,
      pattern_type: pattern_type,
      confidence: confidence,
      data: pattern_data,
      emergent_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @compost_threshold_seconds, :second)
    }

    store_warm_memory(entry.uuid, entry)

    :telemetry.execute([:blackboard, :pattern_emerged], %{confidence: confidence}, %{
      pattern_type: pattern_type
    })

    update_stat(:pattern_emergences, 1)
    :ok
  end

  @doc """
  Records system vitals for organism health monitoring.

  Captures heartbeat, temperature, stress level, and memory usage.
  Default values are used for any missing fields.

  ## Examples

      iex> vitals = %{
      ...>   heartbeat_bpm: 80,
      ...>   breathing_cycle_ms: 3000,
      ...>   temperature: 37.2,
      ...>   stress_level: 0.3,
      ...>   memory_usage: 0.45
      ...> }
      iex> PrismaticClaude.Blackboard.record_system_vitals(vitals)
      :ok

      iex> PrismaticClaude.Blackboard.record_system_vitals(%{})
      :ok

  """
  @spec record_system_vitals(term()) :: term()
  def record_system_vitals(vitals) do
    entry = %{
      uuid: "vitals_#{System.unique_integer([:positive])}",
      type: :system_vitals,
      heartbeat_bpm: Map.get(vitals, :heartbeat_bpm, 72),
      breathing_cycle_ms: Map.get(vitals, :breathing_cycle_ms, 3000),
      temperature: Map.get(vitals, :temperature, 36.7),
      stress_level: Map.get(vitals, :stress_level, 0.0),
      memory_usage: Map.get(vitals, :memory_usage, 0.0),
      recorded_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), 3600, :second)  # 1 hour TTL for vitals
    }

    store_hot_memory(entry.uuid, entry)

    :telemetry.execute([:blackboard, :vitals_recorded], %{
      heartbeat: entry.heartbeat_bpm,
      stress: entry.stress_level
    }, %{})

    update_stat(:vitals_records, 1)
    :ok
  end

  @doc """
  Retrieves memories by type and time range.

  Searches across all memory tiers (hot, warm, cold) and returns
  matching entries sorted by timestamp in descending order.

  ## Time Range Options
  - `:last_hour` - Memories from the last hour
  - `:last_24h` - Memories from the last 24 hours (default)
  - `:last_week` - Memories from the last week
  - `:all` - All available memories

  ## Examples

      iex> PrismaticClaude.Blackboard.get_memories(:nonexistent_type)
      []

      iex> PrismaticClaude.Blackboard.get_memories(:agent_trace, :last_hour)
      []

  """
  @spec get_memories(term(), term()) :: list()
  def get_memories(type, time_range \\ :all) do
    # Search across all memory temperatures
    hot_memories = search_table(@hot_memory, type, time_range)
    warm_memories = search_table(@warm_memory, type, time_range)
    cold_memories = search_table(@cold_memory, type, time_range)

    (hot_memories ++ warm_memories ++ cold_memories)
    |> Enum.sort_by(fn {_key, entry} ->
      timestamp =
        Map.get(entry, :recorded_at) || Map.get(entry, :absorbed_at) || Map.get(entry, :traced_at) ||
          Map.get(entry, :archived_at) || Map.get(entry, :evolved_at) || Map.get(entry, :emergent_at)

      DateTime.to_unix(timestamp)
    end, :desc)
  end

  @doc """
  Searches for patterns in organism memory.

  Retrieves patterns by type and optionally filters by specific fields.
  Patterns are stored in a dedicated ETS bag table.

  ## Examples

      iex> PrismaticClaude.Blackboard.search_patterns(:nonexistent_pattern)
      []

      iex> PrismaticClaude.Blackboard.search_patterns(:agent_performance, %{})
      []

  """
  @spec search_patterns(term(), term()) :: list()
  def search_patterns(pattern_type, filters \\ %{}) do
    :ets.lookup(@patterns, pattern_type)
    |> Enum.map(&elem(&1, 1))
    |> apply_pattern_filters(filters)
  end

  @doc """
  Gets current memory status and health metrics.

  Returns a map containing memory distribution, lifecycle information,
  and utilization metrics. Makes a GenServer call to the Blackboard process.

  ## Return Structure
  - `:memory_distribution` - Counts for hot, warm, cold, patterns, total
  - `:lifecycle` - Total entries, breathing cycles, last cleanup, health
  - `:utilization` - Memory usage MB, storage efficiency, pattern density

  ## Examples

      iex> status = PrismaticClaude.Blackboard.get_memory_status()
      iex> is_map(status.memory_distribution)
      true

  """
  @spec get_memory_status() :: map()
  def get_memory_status do
    GenServer.call(__MODULE__, {:get_memory_status}, 30_000)
  end

  @doc """
  Performs health check on the Blackboard system.

  Returns the current memory status including distribution, lifecycle,
  and utilization metrics.

  ## Examples

      iex> health = PrismaticClaude.Blackboard.health_check()
      iex> is_map(health)
      true
      iex> Map.has_key?(health, :memory_distribution)
      true

  """
  @spec health_check() :: term()
  def health_check do
    get_memory_status()
  end

  @doc """
  Analyzes patterns and provides insights.

  Performs comprehensive analysis across routing, agent performance,
  quality, and evolution patterns. Returns trend analysis and correlations.

  ## Return Structure
  - `:routing` - Strategy distribution, entropy correlation, decision count
  - `:agents` - Agent efficiency, stage performance, trace count
  - `:quality` - Agent quality scores, latency correlation, response count
  - `:evolution` - Fitness trend, diversity trend, evolution health
  - `:analyzed_at` - Timestamp of analysis

  ## Examples

      iex> analysis = PrismaticClaude.Blackboard.get_pattern_analysis()
      iex> Map.has_key?(analysis, :routing)
      true

  """
  @spec get_pattern_analysis() :: map()
  def get_pattern_analysis do
    GenServer.call(__MODULE__, {:get_pattern_analysis}, 30_000)
  end

  @doc """
  Triggers memory replay - reconstructs patterns from memory traces.

  Builds a chronological timeline of memories and patterns, then
  analyzes for trends, anomalies, and insights.

  ## Parameters
  - `pattern_type` - Type of pattern to replay
  - `time_range` - One of `:last_hour`, `:last_24h` (default), `:last_week`, `:all`

  ## Return Structure
  - `:pattern_type` - The requested pattern type
  - `:time_range` - The time range used
  - `:timeline` - Chronological list of events
  - `:insights` - Analysis with trends, anomalies, event count
  - `:replayed_at` - Timestamp of replay

  ## Examples

      iex> replay = PrismaticClaude.Blackboard.replay_memory_pattern(:agent_trace)
      iex> Map.has_key?(replay, :timeline)
      true

      iex> replay = PrismaticClaude.Blackboard.replay_memory_pattern(:routing, :last_hour)
      iex> replay.time_range
      :last_hour

  """
  @spec replay_memory_pattern(term(), term()) :: map()
  def replay_memory_pattern(pattern_type, time_range \\ :last_24h) do
    patterns = search_patterns(pattern_type)
    memories = get_memories(pattern_type, time_range)

    # Reconstruct pattern evolution over time
    timeline = build_pattern_timeline(memories, patterns)

    # Identify trends and anomalies
    insights = analyze_pattern_evolution(timeline)

    %{
      pattern_type: pattern_type,
      time_range: time_range,
      timeline: timeline,
      insights: insights,
      replayed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  # ===== Private Functions =====

  defp init_stats do
    Enum.each(@entry_types, fn type ->
      :ets.insert(@stats, {type, 0})
    end)

    :ets.insert(@stats, {:total_entries, 0})
    :ets.insert(@stats, {:breathing_cycles, 0})
    :ets.insert(@stats, {:last_cleanup, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)})
  end

  defp store_hot_memory(key, entry) do
    :ets.insert(@hot_memory, {key, entry})
    update_stat(:total_entries, 1)
  end

  defp store_warm_memory(key, entry) do
    :ets.insert(@warm_memory, {key, entry})
    update_stat(:total_entries, 1)
  end

  defp store_pattern(pattern_type, pattern_data) do
    :ets.insert(@patterns, {pattern_type, Map.put(pattern_data, :stored_at, DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second))})
  end

  defp update_stat(stat_key, increment) do
    :ets.update_counter(@stats, stat_key, increment, {stat_key, 0})
  end

  defp hash_content(content) do
    :crypto.hash(:sha256, inspect(content)) |> Base.encode16(case: :lower)
  end

  defp entropy_bucket(entropy) when entropy <= 0.2, do: :low
  defp entropy_bucket(entropy) when entropy <= 0.5, do: :medium
  defp entropy_bucket(entropy) when entropy <= 0.8, do: :high
  defp entropy_bucket(_), do: :extreme

  defp record_memory_entry(entry_type, data) do
    # Implementation: Record memory entry based on type
    entry = %{
      uuid: "entry_#{System.unique_integer([:positive])}",
      type: entry_type,
      data: data,
      recorded_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      ttl: DateTime.add(DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second), @default_ttl_seconds, :second)
    }

    store_hot_memory(entry.uuid, entry)

    :telemetry.execute([:blackboard, :memory_entry_recorded], %{}, %{
      entry_type: entry_type
    })

    Logger.debug("Blackboard: Recorded memory entry #{entry.uuid} of type #{entry_type}")
    :ok
  end

  defp calculate_efficiency(duration_ms, _stage) do
    # Simple efficiency calculation - faster is better
    max(0.0, 1.0 - (duration_ms / 10_000))
  end

  defp estimate_quality(%{content: content, latency_ms: latency}) do
    # Simple quality estimation based on content length and speed
    content_score = min(String.length(content || "") / 500, 1.0)
    speed_score = max(0.0, 1.0 - (latency / 5000))
    (content_score + speed_score) / 2
  end
  defp estimate_quality(_), do: 0.5

  defp average_fitness([]), do: 0.0
  defp average_fitness(scores), do: Enum.sum(scores) / length(scores)

  defp calculate_genetic_diversity(mutations) do
    # Simple diversity calculation
    unique_types = mutations |> Enum.map(&(&1.type)) |> Enum.uniq() |> length()
    total_mutations = length(mutations)

    if total_mutations > 0, do: unique_types / total_mutations, else: 0.0
  end

  defp search_table(table, type, time_range) do
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    cutoff = case time_range do
      :last_hour -> DateTime.add(now, -3600, :second)
      :last_24h -> DateTime.add(now, -86_400, :second)
      :last_week -> DateTime.add(now, -604_800, :second)
      :all -> DateTime.add(now, -31_536_000, :second)  # Last year
      _ -> DateTime.add(now, -86_400, :second)
    end

    :ets.tab2list(table)
    |> Enum.filter(fn {_key, entry} ->
      entry_time =
        Map.get(entry, :recorded_at) || Map.get(entry, :absorbed_at) || Map.get(entry, :traced_at) ||
          Map.get(entry, :archived_at) || Map.get(entry, :evolved_at) || Map.get(entry, :emergent_at)

      entry.type == type and DateTime.compare(entry_time, cutoff) == :gt
    end)
  end

  defp apply_pattern_filters(patterns, filters) do
    Enum.filter(patterns, fn pattern ->
      Enum.all?(filters, fn {key, value} ->
        Map.get(pattern, key) == value
      end)
    end)
  end

  defp build_pattern_timeline(memories, patterns) do
    # Combine memories and patterns into chronological timeline
    memory_events = Enum.map(memories, fn {_key, entry} ->
      %{
        type: :memory,
        timestamp: get_entry_timestamp(entry),
        data: entry
      }
    end)

    pattern_events = Enum.map(patterns, fn pattern ->
      %{
        type: :pattern,
        timestamp: pattern.stored_at,
        data: pattern
      }
    end)

    (memory_events ++ pattern_events)
    |> Enum.sort_by(&DateTime.to_unix(&1.timestamp))
  end

  defp get_entry_timestamp(entry) do
    Map.get(entry, :recorded_at) || Map.get(entry, :absorbed_at) || Map.get(entry, :traced_at) ||
      Map.get(entry, :archived_at) || Map.get(entry, :evolved_at) || Map.get(entry, :emergent_at) ||
      DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
  end

  defp analyze_pattern_evolution(timeline) do
    # Analyze timeline for trends, anomalies, and insights
    %{
      event_count: length(timeline),
      time_span: calculate_time_span(timeline),
      trends: identify_trends(timeline),
      anomalies: detect_anomalies(timeline),
      insights: generate_insights(timeline)
    }
  end

  defp calculate_time_span([]), do: 0
  defp calculate_time_span(timeline) do
    first = List.first(timeline).timestamp
    last = List.last(timeline).timestamp
    DateTime.diff(last, first, :second)
  end

  defp identify_trends(timeline) do
    # Simple trend analysis
    memory_events = Enum.filter(timeline, &(&1.type == :memory))
    pattern_events = Enum.filter(timeline, &(&1.type == :pattern))

    %{
      memory_frequency: length(memory_events),
      pattern_frequency: length(pattern_events),
      memory_to_pattern_ratio: safe_divide(length(memory_events), length(pattern_events))
    }
  end

  defp detect_anomalies(_timeline) do
    # Placeholder for anomaly detection
    []
  end

  defp generate_insights(timeline) do
    # Generate human-readable insights from pattern analysis
    event_count = length(timeline)

    cond do
      event_count == 0 ->
        ["No activity detected in specified time range"]

      event_count < 10 ->
        ["Low activity period - organism may be in rest phase"]

      event_count > 100 ->
        ["High activity period - organism is actively learning and adapting"]

      true ->
        ["Normal activity levels - healthy organism behavior"]
    end
  end

  defp safe_divide(_numerator, 0), do: 0.0
  defp safe_divide(numerator, denominator), do: numerator / denominator

  defp perform_memory_maintenance do
    # Memory breathing cycle - cleanup, decay, composting
    now = DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)

    # Move expired hot memories to warm
    expired_hot = find_expired_entries(@hot_memory, now)
    move_entries_to_warm(expired_hot)

    # Move expired warm memories to cold
    expired_warm = find_expired_entries(@warm_memory, now)
    move_entries_to_cold(expired_warm)

    # Compost very old cold memories
    expired_cold = find_expired_entries(@cold_memory, now, @compost_threshold_seconds)
    compost_entries(expired_cold)

    # Update cleanup stats
    :ets.insert(@stats, {:last_cleanup, now})
    update_stat(:breathing_cycles, 1)

    Logger.debug("Blackboard breathing cycle: #{length(expired_hot)} hot→warm, #{length(expired_warm)} warm→cold, #{length(expired_cold)} composted")
  end

  defp find_expired_entries(table, now, threshold_seconds \\ @default_ttl_seconds) do
    cutoff = DateTime.add(now, -threshold_seconds, :second)

    :ets.tab2list(table)
    |> Enum.filter(fn {_key, entry} ->
      entry_time = get_entry_timestamp(entry)
      DateTime.compare(entry_time, cutoff) == :lt
    end)
  end

  defp move_entries_to_warm(entries) do
    Enum.each(entries, fn {key, entry} ->
      # Compress entry for warm storage
      compressed_entry = compress_for_warm_storage(entry)
      :ets.insert(@warm_memory, {key, compressed_entry})
      :ets.delete(@hot_memory, key)
    end)
  end

  defp move_entries_to_cold(entries) do
    Enum.each(entries, fn {key, entry} ->
      # Further compress for cold storage
      compressed_entry = compress_for_cold_storage(entry)
      :ets.insert(@cold_memory, {key, compressed_entry})
      :ets.delete(@warm_memory, key)
    end)
  end

  defp compost_entries(entries) do
    # Convert old memories into learning patterns before deletion
    Enum.each(entries, fn {key, entry} ->
      # Extract essence and store as pattern
      essence = extract_memory_essence(entry)
      if essence, do: store_pattern(:composted_memory, essence)

      # Delete the original
      :ets.delete(@cold_memory, key)
    end)
  end

  defp compress_for_warm_storage(entry) do
    # Remove detailed content, keep metadata and patterns
    entry
    |> Map.drop([:content, :raw_data, :detailed_trace])
    |> Map.put(:compression_level, :warm)
  end

  defp compress_for_cold_storage(entry) do
    # Keep only essential pattern data
    essential_keys = [:uuid, :type, :timestamp, :key_metrics]

    entry
    |> Map.take(essential_keys)
    |> Map.put(:compression_level, :cold)
  end

  defp extract_memory_essence(entry) do
    # Extract the learning value from a memory entry
    case entry.type do
      :routing_decision ->
        %{
          strategy: entry.strategy,
          entropy_range: entropy_bucket(entry.entropy || 0.5),
          agent_count: length(entry.agents || []),
          effectiveness: estimate_routing_effectiveness(entry)
        }

      :agent_trace ->
        %{
          agent_id: entry.agent_id,
          stage: entry.stage,
          efficiency: calculate_efficiency(entry.duration_ms || 1000, entry.stage)
        }

      :response_archive ->
        %{
          quality_tier: quality_tier(entry.quality_score || 0.5),
          latency_tier: latency_tier(entry.latency_ms || 1000),
          agent: entry.agent
        }

      _ ->
        nil  # No essence to extract
    end
  end

  defp estimate_routing_effectiveness(_entry) do
    # Placeholder - would analyze actual outcomes
    0.7
  end

  defp quality_tier(score) when score >= 0.8, do: :excellent
  defp quality_tier(score) when score >= 0.6, do: :good
  defp quality_tier(score) when score >= 0.4, do: :fair
  defp quality_tier(_), do: :poor

  defp latency_tier(ms) when ms <= 500, do: :fast
  defp latency_tier(ms) when ms <= 2000, do: :medium
  defp latency_tier(ms) when ms <= 5000, do: :slow
  defp latency_tier(_), do: :very_slow

  defp build_memory_status do
    hot_count = :ets.info(@hot_memory, :size)
    warm_count = :ets.info(@warm_memory, :size)
    cold_count = :ets.info(@cold_memory, :size)
    pattern_count = :ets.info(@patterns, :size)

    total_entries = :ets.lookup_element(@stats, :total_entries, 2)
    breathing_cycles = :ets.lookup_element(@stats, :breathing_cycles, 2)
    last_cleanup = :ets.lookup_element(@stats, :last_cleanup, 2)

    %{
      memory_distribution: %{
        hot: hot_count,
        warm: warm_count,
        cold: cold_count,
        patterns: pattern_count,
        total: hot_count + warm_count + cold_count
      },
      lifecycle: %{
        total_entries_processed: total_entries,
        breathing_cycles_completed: breathing_cycles,
        last_cleanup: last_cleanup,
        memory_health: calculate_memory_health(hot_count, warm_count, cold_count)
      },
      utilization: %{
        memory_usage_mb: estimate_memory_usage_mb(hot_count, warm_count, cold_count),
        storage_efficiency: calculate_storage_efficiency(hot_count, warm_count, cold_count),
        pattern_density: calculate_pattern_density(pattern_count, total_entries)
      }
    }
  end

  defp calculate_memory_health(hot, warm, cold) do
    total = hot + warm + cold
    if total == 0, do: 1.0, else: (hot + warm * 0.7 + cold * 0.3) / total
  end

  defp estimate_memory_usage_mb(hot, warm, cold) do
    # Rough estimation: hot entries ~1KB, warm ~500B, cold ~100B
    (hot * 1024 + warm * 512 + cold * 100) / (1024 * 1024)
  end

  defp calculate_storage_efficiency(hot, warm, cold) do
    total = hot + warm + cold
    if total == 0, do: 1.0, else: (cold + warm * 0.5) / total
  end

  defp calculate_pattern_density(patterns, total_entries) do
    if total_entries == 0, do: 0.0, else: patterns / total_entries
  end

  defp analyze_patterns do
    # Comprehensive pattern analysis
    routing_patterns = analyze_routing_patterns()
    agent_patterns = analyze_agent_patterns()
    quality_patterns = analyze_quality_patterns()
    evolution_patterns = analyze_evolution_patterns()

    %{
      routing: routing_patterns,
      agents: agent_patterns,
      quality: quality_patterns,
      evolution: evolution_patterns,
      analyzed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }
  end

  defp analyze_routing_patterns do
    patterns = search_patterns(:routing_strategy)

    strategy_distribution =
      patterns
      |> Enum.group_by(&(&1.strategy))
      |> Enum.map(fn {strategy, instances} ->
        {strategy, length(instances)}
      end)
      |> Enum.into(%{})

    entropy_strategy_correlation =
      patterns
      |> Enum.group_by(&(&1.entropy_range))
      |> Enum.map(fn {entropy_range, instances} ->
        strategies = Enum.map(instances, &(&1.strategy))
        most_common = strategies |> Enum.frequencies() |> Enum.max_by(&elem(&1, 1)) |> elem(0)
        {entropy_range, most_common}
      end)
      |> Enum.into(%{})

    %{
      strategy_distribution: strategy_distribution,
      entropy_strategy_correlation: entropy_strategy_correlation,
      total_routing_decisions: length(patterns)
    }
  end

  defp analyze_agent_patterns do
    patterns = search_patterns(:agent_performance)

    agent_efficiency =
      patterns
      |> Enum.group_by(&(&1.agent_id))
      |> Enum.map(fn {agent_id, performances} ->
        avg_efficiency = performances |> Enum.map(&(&1.efficiency)) |> average_or_zero()
        {agent_id, avg_efficiency}
      end)
      |> Enum.into(%{})

    stage_performance =
      patterns
      |> Enum.group_by(&(&1.stage))
      |> Enum.map(fn {stage, performances} ->
        avg_duration = performances |> Enum.map(&(&1.duration_ms)) |> average_or_zero()
        {stage, avg_duration}
      end)
      |> Enum.into(%{})

    %{
      agent_efficiency: agent_efficiency,
      stage_performance: stage_performance,
      total_agent_traces: length(patterns)
    }
  end

  defp analyze_quality_patterns do
    patterns = search_patterns(:response_quality)

    agent_quality =
      patterns
      |> Enum.group_by(&(&1.agent))
      |> Enum.map(fn {agent, responses} ->
        avg_quality = responses |> Enum.map(&(&1.quality_score)) |> average_or_zero()
        {agent, avg_quality}
      end)
      |> Enum.into(%{})

    quality_latency_correlation =
      patterns
      |> Enum.map(&{&1.quality_score, &1.latency_ms})
      |> calculate_correlation()

    %{
      agent_quality: agent_quality,
      quality_latency_correlation: quality_latency_correlation,
      total_responses: length(patterns)
    }
  end

  defp analyze_evolution_patterns do
    patterns = search_patterns(:evolution_trend)

    if patterns != [] do
      fitness_trend = patterns |> Enum.map(&(&1.fitness_improvement)) |> calculate_trend()
      diversity_trend = patterns |> Enum.map(&(&1.genetic_diversity)) |> calculate_trend()

      %{
        fitness_trend: fitness_trend,
        diversity_trend: diversity_trend,
        total_cycles: length(patterns),
        evolution_health: (fitness_trend + diversity_trend) / 2
      }
    else
      %{
        fitness_trend: 0.0,
        diversity_trend: 0.0,
        total_cycles: 0,
        evolution_health: 0.0
      }
    end
  end

  defp average_or_zero([]), do: 0.0
  defp average_or_zero(list), do: Enum.sum(list) / length(list)

  defp calculate_correlation([]), do: 0.0
  defp calculate_correlation(pairs) when length(pairs) < 2, do: 0.0
  defp calculate_correlation(pairs) do
    # Simple correlation calculation
    {qualities, latencies} = Enum.unzip(pairs)

    if Enum.all?(qualities, &(&1 == List.first(qualities))) or
       Enum.all?(latencies, &(&1 == List.first(latencies))) do
      0.0
    else
      # Negative correlation between quality and latency is expected (higher quality, lower latency)
      quality_avg = Enum.sum(qualities) / length(qualities)
      latency_avg = Enum.sum(latencies) / length(latencies)

      numerator =
        pairs
        |> Enum.map(fn {q, l} -> (q - quality_avg) * (l - latency_avg) end)
        |> Enum.sum()

      quality_var = qualities |> Enum.map(&:math.pow(&1 - quality_avg, 2)) |> Enum.sum()
      latency_var = latencies |> Enum.map(&:math.pow(&1 - latency_avg, 2)) |> Enum.sum()

      denominator = :math.sqrt(quality_var * latency_var)

      if denominator == 0, do: 0.0, else: numerator / denominator
    end
  end

  defp calculate_trend([]), do: 0.0
  defp calculate_trend([_single]), do: 0.0
  defp calculate_trend(values) do
    # Simple linear trend calculation
    n = length(values)
    indices = Enum.to_list(1..n)

    x_avg = Enum.sum(indices) / n
    y_avg = Enum.sum(values) / n

    numerator =
      Enum.zip(indices, values)
      |> Enum.map(fn {x, y} -> (x - x_avg) * (y - y_avg) end)
      |> Enum.sum()

    denominator =
      indices
      |> Enum.map(&:math.pow(&1 - x_avg, 2))
      |> Enum.sum()

    if denominator == 0, do: 0.0, else: numerator / denominator
  end

  defp update_vitals do
    # Record current organism vitals to memory
    vitals = %{
      heartbeat: get_heartbeat(),
      breathing_cycle: @cleanup_interval_ms,
      temperature: get_temperature(),
      stress_level: get_stress_level(),
      memory_usage: get_memory_usage()
    }

    record_system_vitals(vitals)
  end

  defp get_heartbeat do
    # Calculate heartbeat based on recent activity
    recent_entries = get_memories(:all, :last_hour)
    base_rate = 60  # Base 60 BPM
    activity_factor = min(length(recent_entries) / 100, 2.0)  # Max 2x increase
    round(base_rate * (1 + activity_factor))
  end

  defp get_temperature do
    # Calculate organism temperature based on processing load
    base_temp = 36.5
    recent_traces = get_memories(:agent_trace, :last_hour)
    heat_factor = min(length(recent_traces) / 500, 2.0)  # Max 2 degrees increase
    base_temp + heat_factor
  end

  defp get_stress_level do
    # Calculate stress based on error rates and high entropy tasks
    # Track actual errors from telemetry and recent failure patterns
    recent_errors = count_recent_errors()
    high_entropy_tasks =
      get_memories(:nutrient_entry, :last_hour)
      |> Enum.filter(fn {_key, entry} -> (entry.entropy || 0) > 0.7 end)
      |> length()

    stress = (recent_errors * 0.1) + (high_entropy_tasks * 0.02)
    min(stress, 1.0)
  end

  defp count_recent_errors do
    # Count errors from recent response archives and activations
    response_errors =
      get_memories(:response_archive, :last_hour)
      |> Enum.count(fn {_key, entry} -> (entry.quality_score || 1.0) < 0.3 end)

    activation_failures =
      get_memories(:agent_trace, :last_hour)
      |> Enum.count(fn {_key, entry} ->
        Map.get(entry.metadata, :status) == :failed
      end)

    response_errors + activation_failures
  end

  defp get_memory_usage do
    # Use build_memory_status() directly to avoid GenServer self-call deadlock
    # (this is called from handle_info(:breathe) → update_vitals())
    status = build_memory_status()
    status.utilization.memory_usage_mb / 1000  # Convert to GB for 0-1 scale
  end

  # Idempotent ETS table creation. See RC15 in the ARCHER SUPREME GitLab CI
  # mission report (`tmp/reports/gitlab_ci_final.md`).
  defp ensure_ets_table(name, opts) do
    case :ets.whereis(name) do
      :undefined -> :ets.new(name, opts)
      ref -> ref
    end
  end
end
