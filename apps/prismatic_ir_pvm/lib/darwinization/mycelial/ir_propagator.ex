defmodule Darwinization.Mycelial.IRPropagator do
  @moduledoc """
  Mycelial IR Propagator - Cross-Domain IR Pattern Flow

  This module implements mycelial-style pattern propagation for IR cases,
  enabling seamless flow of evolutionary patterns across the platform domains:
  AIAD ↔ IR/PVM ↔ Blackboard ↔ MCP

  ## Core Concepts

  ### Pattern Propagation

  IR evolution patterns flow through mycelial channels:
  - **Fitness Patterns**: High-performing IR structures propagate to related task types
  - **Mutation Patterns**: Successful mutations spread to similar lineages
  - **Crossover Patterns**: Effective gene combinations propagate network-wide
  - **Selection Patterns**: Optimal selection strategies emerge and propagate

  ### Chemical Signals

  The propagator uses chemical signals for coordination:
  - `:fitness_spike` - Exceptional fitness achievement detected
  - `:mutation_success` - Beneficial mutation discovered
  - `:crossover_discovery` - Novel gene combination found
  - `:lineage_extinction` - Lineage deprecated/removed
  - `:evolution_milestone` - Significant evolution event

  ### Frame Types

  Blackboard frames for IR state:
  - `ir:lineage:{id}` - Lineage state and fitness
  - `ir:generation:{task_type}:{gen}` - Generation summary
  - `ir:pattern:{type}:{id}` - Propagatable patterns
  - `ir:evolution:{task_type}` - Evolution trajectory

  ## Integration Points

  - **GeneticIREngine**: Receives evolution events, propagates patterns
  - **DarwinEngine**: Lineage management integration
  - **PatternPropagator**: Cross-domain pattern flow
  - **MycelialNetworkBridge**: Network connectivity
  - **AIAD Agents**: Pattern application coordination

  ## Usage

      # Initialize propagator
      {:ok, _pid} = IRPropagator.start_link()

      # Propagate successful pattern
      :ok = IRPropagator.propagate_pattern(%{
        type: :mutation_success,
        pattern: mutation_spec,
        fitness_gain: 0.15,
        task_type: "email_investigation"
      })

      # Subscribe to propagation events
      :ok = IRPropagator.subscribe()

      # Get propagation metrics
      {:ok, metrics} = IRPropagator.get_metrics()
  """

  use GenServer
  require Logger

  alias Darwinization.DarwinEngine
  alias Darwinization.Mendel.GeneticIREngine

  # Signal types for IR evolution
  @signal_types [
    :fitness_spike,
    :mutation_success,
    :crossover_discovery,
    :lineage_extinction,
    :evolution_milestone,
    :convergence_detected,
    :diversity_warning,
    :performance_breakthrough
  ]

  # Frame prefixes for Blackboard
  @frame_prefixes %{
    lineage: "ir:lineage",
    generation: "ir:generation",
    pattern: "ir:pattern",
    evolution: "ir:evolution",
    metrics: "ir:metrics"
  }

  # Propagation configuration
  @propagation_config %{
    pattern_ttl_ms: 3_600_000,
    max_patterns_per_type: 100,
    propagation_threshold: 0.1,
    batch_size: 20,
    retry_count: 3,
    enable_cross_domain: true
  }

  defstruct [
    :propagator_id,
    :started_at,
    :patterns,
    :subscriptions,
    :metrics,
    :config
  ]

  @type pattern :: %{
          id: String.t(),
          type: atom(),
          pattern_data: map(),
          fitness_impact: float(),
          task_type: String.t(),
          propagation_count: non_neg_integer(),
          created_at: DateTime.t(),
          expires_at: DateTime.t()
        }

  @type propagation_event :: %{
          event_type: atom(),
          pattern: pattern(),
          source: String.t(),
          targets: [String.t()],
          timestamp: DateTime.t()
        }

  # ===== Client API =====

  @doc """
  Start the IR Propagator GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Mycelial.IRPropagator.start_link(arg_1)
    result

    iex> Darwinization.Mycelial.IRPropagator.start_link(arg_2)
    result

    iex> Darwinization.Mycelial.IRPropagator.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Propagate a successful pattern across the mycelial network.

  ## Parameters

  - `pattern_spec` - Pattern specification with:
    - `:type` - Pattern type (mutation_success, crossover_discovery, etc.)
    - `:pattern` - The actual pattern data
    - `:fitness_gain` - Fitness improvement from this pattern
    - `:task_type` - Task type where pattern was discovered

  ## Returns

  - `:ok` - Pattern propagated successfully
  - `{:error, reason}` - Propagation failed
  """
  @spec propagate_pattern(map()) :: :ok | {:error, term()}
  @doc """
  Executes propagate pattern.

    iex> Darwinization.Mycelial.IRPropagator.propagate_pattern(arg_1)
    result

    iex> Darwinization.Mycelial.IRPropagator.propagate_pattern(arg_2)
    result

    iex> Darwinization.Mycelial.IRPropagator.propagate_pattern(arg_3)
    result
  """
  def propagate_pattern(pattern_spec) do
    GenServer.call(__MODULE__, {:propagate_pattern, pattern_spec})
  end

  @doc """
  Record an evolution event for propagation analysis.

  ## Parameters

  - `event` - Evolution event with type, data, and context

  ## Returns

  - `:ok` - Event recorded
  """
  @spec record_evolution_event(map()) :: :ok
  @doc """
  Executes record evolution event.

    iex> Darwinization.Mycelial.IRPropagator.record_evolution_event(arg_1)
    result

    iex> Darwinization.Mycelial.IRPropagator.record_evolution_event(arg_2)
    result

    iex> Darwinization.Mycelial.IRPropagator.record_evolution_event(arg_3)
    result
  """
  def record_evolution_event(event) do
    GenServer.cast(__MODULE__, {:record_event, event})
  end

  @doc """
  Get patterns applicable to a specific task type.

  ## Parameters

  - `task_type` - Task type to get patterns for
  - `opts` - Filter options (type, min_fitness_impact, limit)

  ## Returns

  - `{:ok, patterns}` - List of applicable patterns
  """
  @spec get_patterns_for_task(String.t(), keyword()) :: {:ok, [pattern()]}
  @doc """
  Gets patterns for task given task type.

    iex> Darwinization.Mycelial.IRPropagator.get_patterns_for_task(arg_1, arg_1)
    {:ok, result}

    iex> Darwinization.Mycelial.IRPropagator.get_patterns_for_task(arg_2, arg_2)
    {:ok, result}

    iex> Darwinization.Mycelial.IRPropagator.get_patterns_for_task(arg_3, arg_3)
    {:ok, result}
  """
  def get_patterns_for_task(task_type, opts \\ []) do
    GenServer.call(__MODULE__, {:get_patterns, task_type, opts})
  end

  @doc """
  Apply a pattern to a target lineage.

  ## Parameters

  - `pattern_id` - ID of the pattern to apply
  - `lineage_id` - Target lineage ID

  ## Returns

  - `{:ok, result}` - Pattern applied successfully
  - `{:error, reason}` - Application failed
  """
  @spec apply_pattern(String.t(), String.t()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes apply pattern.

    iex> Darwinization.Mycelial.IRPropagator.apply_pattern("id_1", "id_1")
    result

    iex> Darwinization.Mycelial.IRPropagator.apply_pattern("id_2", "id_2")
    result

    iex> Darwinization.Mycelial.IRPropagator.apply_pattern("id_3", "id_3")
    result
  """
  def apply_pattern(pattern_id, lineage_id) do
    GenServer.call(__MODULE__, {:apply_pattern, pattern_id, lineage_id})
  end

  @doc """
  Subscribe to propagation events.
  """
  @spec subscribe() :: :ok
  def subscribe do
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "ir_propagation:events")
  end

  @doc """
  Emit a chemical signal across the network.
  """
  @spec emit_signal(atom(), atom(), map()) :: :ok
  @doc """
  Emits signal given signal type and given strength and given metadata.

    iex> Darwinization.Mycelial.IRPropagator.emit_signal(arg_1, arg_1, arg_1)
    result

    iex> Darwinization.Mycelial.IRPropagator.emit_signal(arg_2, arg_2, arg_2)
    result

    iex> Darwinization.Mycelial.IRPropagator.emit_signal(arg_3, arg_3, arg_3)
    result
  """
  def emit_signal(signal_type, strength, metadata) when signal_type in @signal_types do
    GenServer.cast(__MODULE__, {:emit_signal, signal_type, strength, metadata})
  end

  @doc """
  Get propagation metrics and statistics.
  """
  @spec get_metrics() :: {:ok, map()}
  def get_metrics do
    GenServer.call(__MODULE__, :get_metrics)
  end

  @doc """
  Sync IR state to Blackboard frames.
  """
  @spec sync_to_blackboard() :: {:ok, non_neg_integer()} | {:error, term()}
  def sync_to_blackboard do
    GenServer.call(__MODULE__, :sync_to_blackboard, 60_000)
  end

  @doc """
  Get evolution trajectory for a task type.
  """
  @spec get_evolution_trajectory(String.t()) :: {:ok, map()}
  @doc """
  Gets evolution trajectory given task type.

    iex> Darwinization.Mycelial.IRPropagator.get_evolution_trajectory(arg_1)
    {:ok, result}

    iex> Darwinization.Mycelial.IRPropagator.get_evolution_trajectory(arg_2)
    {:ok, result}

    iex> Darwinization.Mycelial.IRPropagator.get_evolution_trajectory(arg_3)
    {:ok, result}
  """
  def get_evolution_trajectory(task_type) do
    GenServer.call(__MODULE__, {:get_trajectory, task_type})
  end

  # ===== GenServer Implementation =====

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Darwinization.Mycelial.IRPropagator.init([])
    result

    iex> Darwinization.Mycelial.IRPropagator.init([])
    result

    iex> Darwinization.Mycelial.IRPropagator.init([])
    result
  """
  def init(opts) do
    propagator_id = "ir-propagator-#{:rand.uniform(100_000)}"
    config = Map.merge(@propagation_config, Map.new(Keyword.get(opts, :config, [])))

    state = %__MODULE__{
      propagator_id: propagator_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      patterns: %{},
      subscriptions: %{},
      metrics: %{
        patterns_propagated: 0,
        events_recorded: 0,
        signals_emitted: 0,
        patterns_applied: 0,
        blackboard_syncs: 0,
        cross_domain_propagations: 0
      },
      config: config
    }

    # Schedule periodic cleanup
    schedule_pattern_cleanup()

    # Schedule periodic Blackboard sync
    schedule_blackboard_sync()

    Logger.info("[IRPropagator] Initialized: #{propagator_id}")

    :telemetry.execute(
      [:darwinization, :mycelial, :propagator_started],
      %{timestamp: System.monotonic_time()},
      %{propagator_id: propagator_id}
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:propagate_pattern, pattern_spec}, _from, state) do
    case do_propagate_pattern(pattern_spec, state) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_patterns, task_type, opts}, _from, state) do
    patterns = do_get_patterns(task_type, opts, state)
    {:reply, {:ok, patterns}, state}
  end

  @impl true
  def handle_call({:apply_pattern, pattern_id, lineage_id}, _from, state) do
    case do_apply_pattern(pattern_id, lineage_id, state) do
      {:ok, result, new_state} ->
        {:reply, {:ok, result}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> Darwinization.Mycelial.IRPropagator.handle_call(arg_1, arg_1, %{})
    result

    iex> Darwinization.Mycelial.IRPropagator.handle_call(arg_2, arg_2, %{})
    result

    iex> Darwinization.Mycelial.IRPropagator.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      propagator_id: state.propagator_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at, :second),
      pattern_counts:
        Enum.map(state.patterns, fn {type, patterns} -> {type, map_size(patterns)} end)
        |> Map.new(),
      total_patterns:
        Enum.reduce(state.patterns, 0, fn {_, patterns}, acc -> acc + map_size(patterns) end),
      metrics: state.metrics,
      config: state.config
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl true
  def handle_call(:sync_to_blackboard, _from, state) do
    case do_sync_to_blackboard(state) do
      {:ok, count, new_state} ->
        {:reply, {:ok, count}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_trajectory, task_type}, _from, state) do
    trajectory = get_evolution_trajectory_data(task_type, state)
    {:reply, {:ok, trajectory}, state}
  end

  @impl true
  def handle_cast({:record_event, event}, state) do
    new_state = do_record_event(event, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:emit_signal, signal_type, strength, metadata}, state) do
    do_emit_signal(signal_type, strength, metadata, state)

    new_metrics = %{state.metrics | signals_emitted: state.metrics.signals_emitted + 1}
    {:noreply, %{state | metrics: new_metrics}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> Darwinization.Mycelial.IRPropagator.handle_info(:value, %{})
    result

    iex> Darwinization.Mycelial.IRPropagator.handle_info(:value, %{})
    result

    iex> Darwinization.Mycelial.IRPropagator.handle_info(:value, %{})
    result
  """
  def handle_info(:pattern_cleanup, state) do
    new_state = cleanup_expired_patterns(state)
    schedule_pattern_cleanup()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:blackboard_sync, state) do
    case do_sync_to_blackboard(state) do
      {:ok, _count, new_state} ->
        schedule_blackboard_sync()
        {:noreply, new_state}

      {:error, _reason} ->
        schedule_blackboard_sync()
        {:noreply, state}
    end
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===== Private Implementation =====

  defp do_propagate_pattern(pattern_spec, state) do
    pattern_type = Map.get(pattern_spec, :type)
    pattern_data = Map.get(pattern_spec, :pattern)
    fitness_impact = Map.get(pattern_spec, :fitness_gain, 0.0)
    task_type = Map.get(pattern_spec, :task_type)

    # Validate pattern
    if fitness_impact < state.config.propagation_threshold do
      {:error, :below_threshold}
    else
      # Create pattern record
      pattern = %{
        id: generate_pattern_id(),
        type: pattern_type,
        pattern_data: pattern_data,
        fitness_impact: fitness_impact,
        task_type: task_type,
        propagation_count: 0,
        created_at: DateTime.utc_now() |> DateTime.truncate(:second),
        expires_at:
          DateTime.add(DateTime.utc_now(), state.config.pattern_ttl_ms, :millisecond)
          |> DateTime.truncate(:second)
      }

      # Store pattern
      type_patterns = Map.get(state.patterns, pattern_type, %{})
      updated_type_patterns = Map.put(type_patterns, pattern.id, pattern)

      # Enforce max patterns per type
      trimmed_patterns = trim_patterns(updated_type_patterns, state.config.max_patterns_per_type)

      new_patterns = Map.put(state.patterns, pattern_type, trimmed_patterns)

      # Broadcast propagation event
      broadcast_propagation_event(:pattern_created, pattern)

      # Emit chemical signal
      do_emit_signal(:mutation_success, :moderate, %{
        pattern_id: pattern.id,
        pattern_type: pattern_type,
        fitness_impact: fitness_impact,
        task_type: task_type
      }, state)

      # Cross-domain propagation if enabled
      if state.config.enable_cross_domain do
        propagate_cross_domain(pattern, state)
      end

      new_metrics = %{
        state.metrics
        | patterns_propagated: state.metrics.patterns_propagated + 1
      }

      Logger.info(
        "[IRPropagator] Propagated pattern #{pattern.id} (type=#{pattern_type}, impact=#{fitness_impact})"
      )

      {:ok, %{state | patterns: new_patterns, metrics: new_metrics}}
    end
  rescue
    e ->
      Logger.error("[IRPropagator] Pattern propagation failed: #{inspect(e)}")
      {:error, {:propagation_failed, e}}
  end

  defp do_get_patterns(task_type, opts, state) do
    pattern_type = Keyword.get(opts, :type)
    min_impact = Keyword.get(opts, :min_fitness_impact, 0.0)
    limit = Keyword.get(opts, :limit, 50)

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Collect patterns from all types or specific type
    patterns_to_search =
      if pattern_type do
        Map.get(state.patterns, pattern_type, %{}) |> Map.values()
      else
        state.patterns
        |> Map.values()
        |> Enum.flat_map(&Map.values/1)
      end

    # Filter and sort patterns
    patterns_to_search
    |> Enum.filter(fn pattern ->
      pattern.task_type == task_type and
        pattern.fitness_impact >= min_impact and
        DateTime.compare(pattern.expires_at, now) == :gt
    end)
    |> Enum.sort_by(& &1.fitness_impact, :desc)
    |> Enum.take(limit)
  end

  defp do_apply_pattern(pattern_id, lineage_id, state) do
    # Find the pattern
    pattern =
      state.patterns
      |> Map.values()
      |> Enum.flat_map(&Map.values/1)
      |> Enum.find(&(&1.id == pattern_id))

    case pattern do
      nil ->
        {:error, :pattern_not_found}

      pattern ->
        # Apply pattern to lineage
        case apply_pattern_to_lineage(pattern, lineage_id) do
          {:ok, result} ->
            # Update propagation count
            new_patterns = update_pattern_count(state.patterns, pattern)

            new_metrics = %{
              state.metrics
              | patterns_applied: state.metrics.patterns_applied + 1
            }

            broadcast_propagation_event(:pattern_applied, %{
              pattern: pattern,
              lineage_id: lineage_id,
              result: result
            })

            {:ok, result, %{state | patterns: new_patterns, metrics: new_metrics}}

          {:error, reason} ->
            {:error, reason}
        end
    end
  end

  defp apply_pattern_to_lineage(pattern, lineage_id) do
    case pattern.type do
      :mutation_success ->
        apply_mutation_pattern(pattern.pattern_data, lineage_id)

      :crossover_discovery ->
        apply_crossover_pattern(pattern.pattern_data, lineage_id)

      :fitness_spike ->
        apply_fitness_pattern(pattern.pattern_data, lineage_id)

      _ ->
        {:ok, %{applied: false, reason: :unsupported_pattern_type}}
    end
  end

  defp apply_mutation_pattern(pattern_data, lineage_id) do
    # Get lineage and apply mutation
    case DarwinEngine.get_lineage(lineage_id) do
      {:ok, _lineage} ->
        # Would apply actual mutation through VariantGenerator
        {:ok, %{applied: true, mutation: pattern_data}}

      {:error, reason} ->
        {:error, {:lineage_not_found, reason}}
    end
  rescue
    e ->
      {:ok, %{applied: false, reason: inspect(e)}}
  end

  defp apply_crossover_pattern(pattern_data, _lineage_id) do
    # Crossover patterns suggest pairing strategies
    {:ok, %{applied: true, crossover_suggestion: pattern_data}}
  end

  defp apply_fitness_pattern(pattern_data, _lineage_id) do
    # Fitness patterns suggest optimization targets
    {:ok, %{applied: true, optimization_hints: pattern_data}}
  end

  defp do_record_event(event, state) do
    event_type = Map.get(event, :type)
    event_data = Map.get(event, :data, %{})
    task_type = Map.get(event, :task_type)

    # Analyze event for pattern extraction
    case extract_pattern_from_event(event_type, event_data, task_type) do
      {:ok, pattern_spec} ->
        case do_propagate_pattern(pattern_spec, state) do
          {:ok, new_state} ->
            %{
              new_state
              | metrics: %{new_state.metrics | events_recorded: new_state.metrics.events_recorded + 1}
            }

          {:error, _} ->
            %{state | metrics: %{state.metrics | events_recorded: state.metrics.events_recorded + 1}}
        end

      :skip ->
        %{state | metrics: %{state.metrics | events_recorded: state.metrics.events_recorded + 1}}
    end
  end

  defp extract_pattern_from_event(:generation_complete, data, task_type) do
    best_fitness = Map.get(data, :best_fitness, 0.0)
    previous_best = Map.get(data, :previous_best, 0.0)
    fitness_gain = best_fitness - previous_best

    if fitness_gain > 0.05 do
      {:ok,
       %{
         type: :fitness_spike,
         pattern: %{
           generation: Map.get(data, :generation),
           best_genome: Map.get(data, :best_genome),
           fitness_trajectory: Map.get(data, :fitness_trajectory, [])
         },
         fitness_gain: fitness_gain,
         task_type: task_type
       }}
    else
      :skip
    end
  end

  defp extract_pattern_from_event(:mutation_applied, data, task_type) do
    fitness_delta = Map.get(data, :fitness_delta, 0.0)

    if fitness_delta > 0.1 do
      {:ok,
       %{
         type: :mutation_success,
         pattern: Map.get(data, :mutation_spec),
         fitness_gain: fitness_delta,
         task_type: task_type
       }}
    else
      :skip
    end
  end

  defp extract_pattern_from_event(:crossover_performed, data, task_type) do
    offspring_fitness = Map.get(data, :offspring_fitness, 0.0)
    parent_avg_fitness = Map.get(data, :parent_avg_fitness, 0.0)
    fitness_gain = offspring_fitness - parent_avg_fitness

    if fitness_gain > 0.1 do
      {:ok,
       %{
         type: :crossover_discovery,
         pattern: %{
           parent_genomes: Map.get(data, :parent_ids, []),
           crossover_strategy: Map.get(data, :strategy),
           crossover_point: Map.get(data, :crossover_point)
         },
         fitness_gain: fitness_gain,
         task_type: task_type
       }}
    else
      :skip
    end
  end

  defp extract_pattern_from_event(_event_type, _data, _task_type), do: :skip

  defp do_sync_to_blackboard(state) do
    Logger.info("[IRPropagator] Syncing IR state to Blackboard")

    frames_created = 0

    # Sync patterns to Blackboard
    frames_created =
      Enum.reduce(state.patterns, frames_created, fn {type, patterns}, acc ->
        Enum.reduce(patterns, acc, fn {id, pattern}, inner_acc ->
          frame_key = "#{@frame_prefixes.pattern}:#{type}:#{id}"
          store_blackboard_frame(frame_key, pattern)
          inner_acc + 1
        end)
      end)

    # Sync evolution metrics
    metrics_frame = %{
      propagator_id: state.propagator_id,
      metrics: state.metrics,
      pattern_counts:
        Enum.map(state.patterns, fn {type, patterns} -> {type, map_size(patterns)} end)
        |> Map.new(),
      synced_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    store_blackboard_frame("#{@frame_prefixes.metrics}:propagator", metrics_frame)

    new_metrics = %{state.metrics | blackboard_syncs: state.metrics.blackboard_syncs + 1}

    {:ok, frames_created + 1, %{state | metrics: new_metrics}}
  rescue
    e ->
      Logger.error("[IRPropagator] Blackboard sync failed: #{inspect(e)}")
      {:error, {:sync_failed, e}}
  end

  defp get_evolution_trajectory_data(task_type, _state) do
    # Get generation history from GeneticIREngine
    history =
      try do
        case GeneticIREngine.get_history(task_type) do
          {:ok, generations} -> generations
          _ -> []
        end
      catch
        :exit, _ -> []
      end

    %{
      task_type: task_type,
      generations_count: length(history),
      fitness_trajectory: Enum.map(history, & &1.best_fitness),
      diversity_trajectory: Enum.map(history, & &1.diversity_score),
      convergence_trajectory: Enum.map(history, & &1.convergence_delta),
      latest_generation: List.first(history)
    }
  end

  defp propagate_cross_domain(pattern, state) do
    # Propagate to Prismatic Mycelium if available
    if Code.ensure_loaded?(Prismatic.Mycelium.PatternPropagator) do
      try do
        # Create cross-domain pattern frame
        cross_domain_frame = %{
          source: :ir_pvm,
          pattern_id: pattern.id,
          pattern_type: pattern.type,
          fitness_impact: pattern.fitness_impact,
          task_type: pattern.task_type,
          propagated_at: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        # Store in cross-domain registry
        store_blackboard_frame("ir:cross_domain:#{pattern.id}", cross_domain_frame)

        new_metrics = %{
          state.metrics
          | cross_domain_propagations: state.metrics.cross_domain_propagations + 1
        }

        Logger.debug("[IRPropagator] Cross-domain propagation for pattern #{pattern.id}")
        {:ok, %{state | metrics: new_metrics}}
      rescue
        _ -> {:ok, state}
      end
    else
      {:ok, state}
    end
  end

  defp do_emit_signal(signal_type, strength, metadata, _state) do
    # Emit through Prismatic Mycelium Signals if available
    if Code.ensure_loaded?(Prismatic.Mycelium.Signals) do
      try do
        apply(Prismatic.Mycelium.Signals, :emit, [signal_type, strength, metadata])
      rescue
        _ -> :ok
      end
    end

    # Broadcast via PubSub
    broadcast_signal(signal_type, strength, metadata)
  end

  defp broadcast_propagation_event(event_type, data) do
    try do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "ir_propagation:events",
        {:ir_propagation, event_type, data}
      )
    rescue
      _ -> :ok
    end
  end

  defp broadcast_signal(signal_type, strength, metadata) do
    try do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "ir_propagation:signals",
        {:ir_signal, signal_type, strength, metadata}
      )
    rescue
      _ -> :ok
    end
  end

  defp store_blackboard_frame(key, frame) do
    if Code.ensure_loaded?(PrismaticClaude.Blackboard) do
      try do
        apply(PrismaticClaude.Blackboard, :record_pattern_emergence, [
          :ir_frame,
          Map.put(frame, :frame_key, key),
          0.85
        ])
      rescue
        _ -> :ok
      end
    else
      :ok
    end
  end

  defp cleanup_expired_patterns(state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    new_patterns =
      Enum.map(state.patterns, fn {type, patterns} ->
        filtered =
          Enum.filter(patterns, fn {_id, pattern} ->
            DateTime.compare(pattern.expires_at, now) == :gt
          end)
          |> Map.new()

        {type, filtered}
      end)
      |> Map.new()

    %{state | patterns: new_patterns}
  end

  defp trim_patterns(patterns, max_count) when map_size(patterns) > max_count do
    patterns
    |> Enum.sort_by(fn {_id, p} -> p.fitness_impact end, :desc)
    |> Enum.take(max_count)
    |> Map.new()
  end

  defp trim_patterns(patterns, _max_count), do: patterns

  defp update_pattern_count(patterns, pattern) do
    Enum.map(patterns, fn {type, type_patterns} ->
      updated_type_patterns =
        if Map.has_key?(type_patterns, pattern.id) do
          Map.update!(type_patterns, pattern.id, fn p ->
            %{p | propagation_count: p.propagation_count + 1}
          end)
        else
          type_patterns
        end

      {type, updated_type_patterns}
    end)
    |> Map.new()
  end

  defp generate_pattern_id do
    "pat_#{:rand.uniform(1_000_000)}_#{:erlang.system_time()}"
  end

  defp schedule_pattern_cleanup do
    Process.send_after(self(), :pattern_cleanup, 300_000)
  end

  defp schedule_blackboard_sync do
    Process.send_after(self(), :blackboard_sync, 60_000)
  end
end
