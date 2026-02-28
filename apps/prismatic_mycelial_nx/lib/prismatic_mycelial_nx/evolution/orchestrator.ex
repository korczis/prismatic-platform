defmodule PrismaticMycelialNx.Evolution.Orchestrator do
  @moduledoc """
  Autonomous Evolution Orchestrator - Crown Jewel of Mycelial Platform Evolution

  Integrates all mycelial systems (Dependency Graph, Computational Cache, Streaming Sync)
  to enable true autonomous platform evolution with safety guarantees.

  ## Architecture

  ```
  +================================================================================+
  |                    AUTONOMOUS EVOLUTION ORCHESTRATOR                           |
  |================================================================================|
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  DEPENDENCY GRAPH |    |  COMPUTATIONAL      |    |  STREAMING SYNC      |  |
  |  |  - Impact Analysis|    |  CACHE              |    |  - Distributed       |  |
  |  |  - Change Detect  |    |  - Memoization      |    |  - Coordination      |  |
  |  |  - Git Integration|    |  - TTL Management   |    |  - Consensus         |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                            |                                                   |
  |                            v                                                   |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  SAFETY LAYER     |    |  EVOLUTION ENGINE   |    |  QUALITY GATES       |  |
  |  |  - Trinity Gate   |    |  - Strategy Select  |    |  - Pre-execution     |  |
  |  |  - Rollback       |    |  - Pattern Detect   |    |  - Post-validation   |  |
  |  |  - Validation     |    |  - Code Transform   |    |  - Regression        |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |  |  FLOW PIPELINE    |    |  BROADWAY PIPELINE  |    |  TELEMETRY           |  |
  |  |  - Parallel Exec  |    |  - Event Stream     |    |  - Metrics           |  |
  |  |  - Backpressure   |    |  - Batched Process  |    |  - Alerting          |  |
  |  |  - Partitioning   |    |  - Rate Limiting    |    |  - Tracing           |  |
  |  +-------------------+    +---------------------+    +----------------------+  |
  |                                                                                |
  +================================================================================+
  ```

  ## Features

  - **Dependency Graph Integration**: Impact analysis for all changes
  - **Computational Cache**: Memoization of expensive evolution calculations
  - **Streaming Sync**: Distributed evolution coordination
  - **Trinity Gate Validation**: Structural, logical, and formal verification
  - **Quality Gate Enforcement**: NO MERCY compliance before evolution
  - **Rollback Mechanisms**: Safe recovery from failed evolutions
  - **Self-Modifying Code**: Controlled AST transformations with safety

  ## Evolution Strategies

  - `:performance_optimization` - Bottleneck detection and optimization
  - `:pattern_refactoring` - Code pattern recognition and improvement
  - `:architecture_improvement` - Structural recommendations
  - `:dependency_simplification` - Dependency graph optimization
  - `:quality_restoration` - Automated quality debt elimination

  ## Usage

      # Start the orchestrator
      {:ok, pid} = Orchestrator.start_link([])

      # Run full autonomous evolution cycle
      {:ok, result} = Orchestrator.evolve_platform()

      # Run targeted evolution
      {:ok, result} = Orchestrator.evolve_module(MyModule, strategy: :performance)

      # Get evolution status
      status = Orchestrator.status()

  ## Configuration

      config :prismatic_mycelial_nx, :evolution_orchestrator,
        strategies: [:performance, :patterns, :architecture],
        safety_level: :strict,
        auto_rollback: true,
        quality_floor: 95,
        parallel_evolutions: 4
  """

  use GenServer
  use PrismaticMycelialNx.Evolution.DSL

  require Logger

  alias PrismaticMycelialNx.DependencyGraph
  alias PrismaticMycelialNx.Graph.DAG
  alias PrismaticMycelialNx.Cache.ComputationalCache
  alias PrismaticMycelialNx.Sync.Coordinator, as: SyncCoordinator
  alias PrismaticMycelialNx.Evolution.{
    Strategy,
    SafetyGate,
    QualityValidator,
    Rollback,
    Metrics
  }

  @type evolution_strategy ::
          :performance_optimization
          | :pattern_refactoring
          | :architecture_improvement
          | :dependency_simplification
          | :quality_restoration

  @type evolution_result :: %{
          status: :success | :partial | :failed | :rolled_back,
          changes: [map()],
          metrics: map(),
          duration_ms: non_neg_integer(),
          rollback_available: boolean()
        }

  @type orchestrator_state :: %{
          config: map(),
          dependency_graph: term(),
          cache_pid: pid() | nil,
          sync_pid: pid() | nil,
          active_evolutions: map(),
          evolution_history: [map()],
          rollback_stack: [map()],
          metrics: map(),
          started_at: DateTime.t()
        }

  @default_config %{
    strategies: [
      :performance_optimization,
      :pattern_refactoring,
      :architecture_improvement,
      :dependency_simplification,
      :quality_restoration
    ],
    safety_level: :strict,
    auto_rollback: true,
    quality_floor: 95,
    parallel_evolutions: 4,
    evolution_timeout_ms: 300_000,
    cache_ttl_ms: :timer.minutes(30),
    checkpoint_frequency: 10,
    max_rollback_depth: 5,
    trinity_gate_enabled: true,
    nmnd_enforcement: true
  }

  # Threshold constants for detection heuristics
  @high_coupling_threshold 15
  @high_fan_out_threshold 10
  @bottleneck_centrality_threshold 0.1
  @high_centrality_threshold 0.2
  @genserver_dependents_threshold 3
  @registry_dependents_threshold 8
  @shared_deps_min_count 3
  @bridge_domain_threshold 4
  @recent_history_window 20

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Autonomous Evolution Orchestrator.

  ## Options

  - `:config` - Custom configuration map
  - `:name` - GenServer name (default: __MODULE__)
  - `:auto_start` - Auto-start dependent processes (default: true)

  ## Examples

      {:ok, pid} = Orchestrator.start_link([])
      {:ok, pid} = Orchestrator.start_link(config: %{safety_level: :moderate})
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Returns child_spec for supervision.
  """
  def child_spec(opts) do
    %{
      id: Keyword.get(opts, :name, __MODULE__),
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :permanent
    }
  end

  @doc """
  Executes a full autonomous platform evolution cycle.

  Analyzes the entire platform, identifies improvement opportunities,
  and applies safe evolutions with quality gate validation.

  ## Options

  - `:strategies` - List of strategies to apply (default: all)
  - `:max_changes` - Maximum number of changes to apply (default: 100)
  - `:dry_run` - Analyze without applying changes (default: false)
  - `:force` - Bypass quality gate checks (default: false)

  ## Returns

  - `{:ok, evolution_result}` - Evolution completed successfully
  - `{:error, reason}` - Evolution failed

  ## Examples

      {:ok, result} = Orchestrator.evolve_platform()
      {:ok, result} = Orchestrator.evolve_platform(strategies: [:performance])
      {:ok, result} = Orchestrator.evolve_platform(dry_run: true)
  """
  @spec evolve_platform(keyword()) :: {:ok, evolution_result()} | {:error, term()}
  def evolve_platform(opts \\ []) do
    GenServer.call(__MODULE__, {:evolve_platform, opts}, :timer.minutes(10))
  end

  @doc """
  Evolves a specific module with targeted strategies.

  ## Parameters

  - `module` - Module to evolve
  - `opts` - Options:
    - `:strategy` - Evolution strategy (default: :performance_optimization)
    - `:include_dependents` - Also evolve dependent modules (default: false)

  ## Returns

  - `{:ok, evolution_result}` - Module evolved successfully
  - `{:error, reason}` - Evolution failed

  ## Examples

      {:ok, result} = Orchestrator.evolve_module(MyModule)
      {:ok, result} = Orchestrator.evolve_module(MyModule, strategy: :pattern_refactoring)
  """
  @spec evolve_module(module(), keyword()) :: {:ok, evolution_result()} | {:error, term()}
  def evolve_module(module, opts \\ []) do
    GenServer.call(__MODULE__, {:evolve_module, module, opts}, :timer.minutes(5))
  end

  @doc """
  Analyzes the platform for evolution opportunities without applying changes.

  ## Options

  - `:strategies` - Strategies to analyze (default: all)
  - `:depth` - Analysis depth (:shallow | :deep, default: :deep)

  ## Returns

  - `{:ok, analysis}` - Analysis results with recommendations

  ## Examples

      {:ok, analysis} = Orchestrator.analyze_evolution_opportunities()
  """
  @spec analyze_evolution_opportunities(keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_evolution_opportunities(opts \\ []) do
    GenServer.call(__MODULE__, {:analyze_opportunities, opts}, :timer.minutes(5))
  end

  @doc """
  Rolls back the last N evolutions.

  ## Parameters

  - `n` - Number of evolutions to rollback (default: 1)

  ## Returns

  - `{:ok, rollback_result}` - Rollback successful
  - `{:error, reason}` - Rollback failed

  ## Examples

      {:ok, result} = Orchestrator.rollback()
      {:ok, result} = Orchestrator.rollback(3)
  """
  @spec rollback(non_neg_integer()) :: {:ok, map()} | {:error, term()}
  def rollback(n \\ 1) do
    GenServer.call(__MODULE__, {:rollback, n}, :timer.minutes(5))
  end

  @doc """
  Returns comprehensive orchestrator status.

  ## Returns

  Map containing:
  - `:active_evolutions` - Currently running evolutions
  - `:history` - Recent evolution history
  - `:metrics` - Evolution metrics
  - `:health` - System health indicators
  - `:config` - Current configuration

  ## Examples

      status = Orchestrator.status()
  """
  @spec status() :: map()
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @doc """
  Creates a checkpoint of current platform state.

  ## Parameters

  - `name` - Optional checkpoint name (default: timestamp)

  ## Returns

  - `{:ok, checkpoint_id}` - Checkpoint created
  - `{:error, reason}` - Checkpoint failed

  ## Examples

      {:ok, id} = Orchestrator.checkpoint()
      {:ok, id} = Orchestrator.checkpoint("pre-major-refactor")
  """
  @spec checkpoint(String.t() | nil) :: {:ok, String.t()} | {:error, term()}
  def checkpoint(name \\ nil) do
    GenServer.call(__MODULE__, {:checkpoint, name})
  end

  @doc """
  Restores platform state from a checkpoint.

  ## Parameters

  - `checkpoint_id` - Checkpoint to restore from

  ## Returns

  - `:ok` - Restore successful
  - `{:error, reason}` - Restore failed

  ## Examples

      :ok = Orchestrator.restore("checkpoint_20260126_120000")
  """
  @spec restore(String.t()) :: :ok | {:error, term()}
  def restore(checkpoint_id) do
    GenServer.call(__MODULE__, {:restore, checkpoint_id}, :timer.minutes(5))
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    Logger.info("[EvolutionOrchestrator] Initializing autonomous evolution system...")

    config = deep_merge(@default_config, Keyword.get(opts, :config, %{}))
    auto_start = Keyword.get(opts, :auto_start, true)

    state = %{
      config: config,
      dependency_graph: nil,
      cache_pid: nil,
      sync_pid: nil,
      active_evolutions: %{},
      evolution_history: [],
      rollback_stack: [],
      metrics: Metrics.new(),
      started_at: DateTime.utc_now()
    }

    # Initialize dependent systems
    state =
      if auto_start do
        initialize_subsystems(state)
      else
        state
      end

    # Schedule periodic evolution analysis
    schedule_periodic_analysis(config)

    Logger.info("[EvolutionOrchestrator] Initialization complete")
    {:ok, state}
  end

  @impl true
  def handle_call({:evolve_platform, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      with {:ok, state} <- ensure_subsystems_ready(state),
           {:ok, analysis} <- perform_platform_analysis(state, opts),
           {:ok, state} <- validate_pre_evolution(state, analysis, opts),
           {:ok, result, state} <- execute_evolutions(state, analysis, opts),
           {:ok, state} <- validate_post_evolution(state, result, opts) do
        duration_ms = System.monotonic_time(:millisecond) - start_time

        final_result = Map.put(result, :duration_ms, duration_ms)
        updated_state = record_evolution(state, final_result)

        Logger.info("[EvolutionOrchestrator] Platform evolution completed: #{result.status}")
        {:reply, {:ok, final_result}, updated_state}
      else
        {:error, reason} = error ->
          Logger.error("[EvolutionOrchestrator] Platform evolution failed: #{inspect(reason)}")

          state =
            if state.config.auto_rollback do
              case perform_auto_rollback(state, reason) do
                {:ok, rollback_state} -> rollback_state
                {:error, _} -> state
              end
            else
              state
            end

          {:reply, error, state}
      end
    rescue
      e ->
        Logger.error("[EvolutionOrchestrator] Evolution crashed: #{Exception.message(e)}")
        {:reply, {:error, {:crashed, Exception.message(e)}}, state}
    end
  end

  @impl true
  def handle_call({:evolve_module, module, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)

    try do
      with {:ok, state} <- ensure_subsystems_ready(state),
           {:ok, module_analysis} <- analyze_module(state, module, opts),
           {:ok, result, state} <- evolve_single_module(state, module, module_analysis, opts) do
        duration_ms = System.monotonic_time(:millisecond) - start_time
        final_result = Map.put(result, :duration_ms, duration_ms)

        {:reply, {:ok, final_result}, state}
      else
        {:error, _reason} = error ->
          {:reply, error, state}
      end
    rescue
      e ->
        {:reply, {:error, {:crashed, Exception.message(e)}}, state}
    end
  end

  @impl true
  def handle_call({:analyze_opportunities, opts}, _from, state) do
    try do
      with {:ok, state} <- ensure_subsystems_ready(state),
           {:ok, analysis} <- perform_opportunity_analysis(state, opts) do
        {:reply, {:ok, analysis}, state}
      else
        {:error, _reason} = error ->
          {:reply, error, state}
      end
    rescue
      e ->
        {:reply, {:error, {:crashed, Exception.message(e)}}, state}
    end
  end

  @impl true
  def handle_call({:rollback, n}, _from, state) do
    case Rollback.rollback_n(state.rollback_stack, n) do
      {:ok, restored_state, rollback_result} ->
        updated_state = %{state | rollback_stack: restored_state}
        {:reply, {:ok, rollback_result}, updated_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = %{
      active_evolutions: map_size(state.active_evolutions),
      history_count: length(state.evolution_history),
      rollback_depth: length(state.rollback_stack),
      metrics: Metrics.summary(state.metrics),
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      subsystems: %{
        dependency_graph: state.dependency_graph != nil,
        cache: state.cache_pid != nil,
        sync: state.sync_pid != nil
      },
      config: Map.take(state.config, [:safety_level, :quality_floor, :parallel_evolutions]),
      health: compute_health_status(state)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:checkpoint, name}, _from, state) do
    checkpoint_id = name || generate_checkpoint_id()

    case create_state_checkpoint(state, checkpoint_id) do
      {:ok, _path} ->
        {:reply, {:ok, checkpoint_id}, state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:restore, checkpoint_id}, _from, state) do
    case restore_from_checkpoint(checkpoint_id) do
      {:ok, restored_state} ->
        {:reply, :ok, Map.merge(state, restored_state)}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:periodic_analysis, state) do
    # Perform lightweight periodic analysis
    spawn(fn ->
      case perform_opportunity_analysis(state, depth: :shallow) do
        {:ok, analysis} ->
          if analysis.urgent_issues > 0 do
            Logger.warning(
              "[EvolutionOrchestrator] #{analysis.urgent_issues} urgent evolution opportunities detected"
            )

            # Broadcast for dashboard/alerting
            Phoenix.PubSub.broadcast(
              Prismatic.PubSub,
              "evolution:opportunities",
              {:urgent_opportunities, analysis}
            )
          end

        _ ->
          :ok
      end
    end)

    # Reschedule
    schedule_periodic_analysis(state.config)

    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.debug("[EvolutionOrchestrator] Unexpected message: #{inspect(msg)}")
    {:noreply, state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp initialize_subsystems(state) do
    # Initialize dependency graph
    graph =
      case DependencyGraph.analyze_project() do
        {:ok, dag} -> dag
        {:error, _} -> nil
      end

    # Initialize computational cache
    cache_pid =
      case ComputationalCache.start_link(name: :evolution_cache) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
        {:error, _} -> nil
      end

    # Initialize sync coordinator (optional)
    sync_pid =
      case SyncCoordinator.start_link(name: :evolution_sync) do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
        {:error, _} -> nil
      end

    %{state | dependency_graph: graph, cache_pid: cache_pid, sync_pid: sync_pid}
  end

  defp ensure_subsystems_ready(state) do
    cond do
      state.dependency_graph == nil ->
        case DependencyGraph.analyze_project() do
          {:ok, dag} -> {:ok, %{state | dependency_graph: dag}}
          {:error, reason} -> {:error, {:dependency_graph_failed, reason}}
        end

      true ->
        {:ok, state}
    end
  end

  defp perform_platform_analysis(state, opts) do
    strategies = Keyword.get(opts, :strategies, state.config.strategies)

    # Use cached analysis if available
    cache_key = {:platform_analysis, :crypto.hash(:sha256, :erlang.term_to_binary(strategies))}

    case memoized_analysis(state, cache_key, fn ->
           Strategy.analyze_platform(state.dependency_graph, strategies)
         end) do
      {:ok, analysis} ->
        {:ok, analysis}

      {:error, reason} ->
        {:error, {:analysis_failed, reason}}
    end
  end

  defp memoized_analysis(state, key, fun) do
    if state.cache_pid do
      ComputationalCache.memoize(fun,
        key: key,
        cache: :evolution_cache,
        ttl: state.config.cache_ttl_ms
      )
    else
      fun.()
    end
  end

  defp validate_pre_evolution(state, analysis, opts) do
    force = Keyword.get(opts, :force, false)

    if force do
      {:ok, state}
    else
      with :ok <- SafetyGate.validate_trinity_gate(analysis, state.config),
           :ok <- QualityValidator.check_quality_floor(state.config.quality_floor),
           :ok <- validate_no_conflicts(state, analysis) do
        {:ok, state}
      end
    end
  end

  defp validate_no_conflicts(state, analysis) do
    # Check for conflicting active evolutions
    affected_modules = MapSet.new(analysis.affected_modules || [])

    active_modules =
      state.active_evolutions
      |> Map.values()
      |> Enum.flat_map(& &1.modules)
      |> MapSet.new()

    conflicts = MapSet.intersection(affected_modules, active_modules)

    if MapSet.size(conflicts) == 0 do
      :ok
    else
      {:error, {:conflicting_evolutions, MapSet.to_list(conflicts)}}
    end
  end

  defp execute_evolutions(state, analysis, opts) do
    dry_run = Keyword.get(opts, :dry_run, false)
    max_changes = Keyword.get(opts, :max_changes, 100)

    if dry_run do
      result = %{
        status: :dry_run,
        changes: Enum.take(analysis.recommendations, max_changes),
        metrics: %{analyzed: length(analysis.recommendations)},
        rollback_available: false
      }

      {:ok, result, state}
    else
      # Create rollback point
      rollback_point = Rollback.create_point(state)
      state = push_rollback(state, rollback_point)

      # Execute evolutions with Flow for parallelism
      changes_to_apply = Enum.take(analysis.recommendations, max_changes)

      {applied_changes, failed_changes} =
        changes_to_apply
        |> Flow.from_enumerable(max_demand: state.config.parallel_evolutions)
        |> Flow.map(&apply_single_change(&1, state))
        |> Flow.partition()
        |> Flow.reduce(fn -> {[], []} end, fn
          {:ok, change}, {applied, failed} -> {[change | applied], failed}
          {:error, change}, {applied, failed} -> {applied, [change | failed]}
        end)
        |> Enum.to_list()
        |> List.first()
        |> case do
          nil -> {[], []}
          result -> result
        end

      status =
        cond do
          failed_changes == [] -> :success
          applied_changes == [] -> :failed
          true -> :partial
        end

      result = %{
        status: status,
        changes: applied_changes,
        failed_changes: failed_changes,
        metrics: %{
          applied: length(applied_changes),
          failed: length(failed_changes),
          total: length(changes_to_apply)
        },
        rollback_available: true
      }

      {:ok, result, state}
    end
  end

  defp apply_single_change(change, _state) do
    try do
      case Strategy.apply_change(change) do
        :ok -> {:ok, change}
        {:error, _reason} -> {:error, change}
      end
    rescue
      _e -> {:error, change}
    end
  end

  defp validate_post_evolution(state, result, _opts) do
    # Run quality gates after evolution
    case QualityValidator.validate_post_evolution(result) do
      :ok ->
        {:ok, state}

      {:error, :quality_degraded} = error ->
        if state.config.auto_rollback do
          Logger.warning("[EvolutionOrchestrator] Quality degraded, triggering rollback")
          {:error, :quality_degraded_rollback_required}
        else
          error
        end

      error ->
        error
    end
  end

  defp analyze_module(state, module, _opts) do
    case DependencyGraph.affected_by_modules(state.dependency_graph, [module]) do
      {:ok, affected} ->
        {:ok,
         %{
           module: module,
           affected_modules: affected.affected,
           impact_score: MapSet.size(affected.affected)
         }}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp evolve_single_module(state, module, analysis, opts) do
    strategy = Keyword.get(opts, :strategy, :performance_optimization)

    case Strategy.evolve_module(module, strategy, analysis) do
      {:ok, changes} ->
        result = %{
          status: :success,
          changes: changes,
          metrics: %{module: module, strategy: strategy},
          rollback_available: true
        }

        {:ok, result, state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp perform_opportunity_analysis(state, opts) do
    depth = Keyword.get(opts, :depth, :deep)

    analysis =
      case depth do
        :shallow ->
          %{
            urgent_issues: detect_urgent_issues(state),
            quick_wins: detect_quick_wins(state),
            timestamp: DateTime.utc_now()
          }

        :deep ->
          %{
            urgent_issues: detect_urgent_issues(state),
            quick_wins: detect_quick_wins(state),
            performance_opportunities: detect_performance_opportunities(state),
            pattern_opportunities: detect_pattern_opportunities(state),
            architecture_opportunities: detect_architecture_opportunities(state),
            recommendations: generate_recommendations(state),
            timestamp: DateTime.utc_now()
          }
      end

    {:ok, analysis}
  end

  # ============================================================================
  # Detection Functions - Urgent Issues
  # ============================================================================

  @spec detect_urgent_issues(orchestrator_state()) :: non_neg_integer()
  defp detect_urgent_issues(%{dependency_graph: nil}), do: 0

  defp detect_urgent_issues(%{dependency_graph: graph}) do
    cycle_count = if DAG.has_cycle?(graph), do: 1, else: 0

    high_coupling_count =
      graph.nodes
      |> Map.keys()
      |> Enum.count(fn node_id ->
        dep_count = length(DAG.dependencies(graph, node_id))
        dependent_count = length(DAG.dependents(graph, node_id))
        dep_count + dependent_count > @high_coupling_threshold
      end)

    cycle_count + high_coupling_count
  end

  # ============================================================================
  # Detection Functions - Quick Wins
  # ============================================================================

  @spec detect_quick_wins(orchestrator_state()) :: [
          %{
            type: atom(),
            description: String.t(),
            impact: :high | :medium | :low,
            module: atom() | nil
          }
        ]
  defp detect_quick_wins(%{dependency_graph: nil}), do: []

  defp detect_quick_wins(%{dependency_graph: graph} = state) do
    high_fan_out_wins = detect_high_fan_out_modules(graph)
    untested_leaf_wins = detect_untested_leaf_modules(graph)
    failed_evolution_wins = detect_retryable_failed_evolutions(state)

    high_fan_out_wins ++ untested_leaf_wins ++ failed_evolution_wins
  end

  @spec detect_high_fan_out_modules(DAG.t()) :: [map()]
  defp detect_high_fan_out_modules(graph) do
    graph.nodes
    |> Enum.flat_map(fn {node_id, _node} ->
      outgoing = MapSet.size(Map.get(graph.edges, node_id, MapSet.new()))

      if outgoing > @high_fan_out_threshold do
        [
          %{
            type: :split_module,
            description:
              "Module #{inspect(node_id)} has #{outgoing} outgoing dependencies " <>
                "- consider splitting into focused submodules",
            impact: :high,
            module: node_id
          }
        ]
      else
        []
      end
    end)
  end

  @spec detect_untested_leaf_modules(DAG.t()) :: [map()]
  defp detect_untested_leaf_modules(graph) do
    graph
    |> DAG.leaves()
    |> Enum.flat_map(fn node_id ->
      case DAG.get_node(graph, node_id) do
        {:ok, node} when is_map(node.metadata) ->
          has_test = Map.get(node.metadata, :has_test, true)

          if has_test do
            []
          else
            [
              %{
                type: :add_test,
                description:
                  "Leaf module #{inspect(node_id)} has no associated test file",
                impact: :medium,
                module: node_id
              }
            ]
          end

        _ ->
          []
      end
    end)
  end

  @spec detect_retryable_failed_evolutions(orchestrator_state()) :: [map()]
  defp detect_retryable_failed_evolutions(state) do
    state.evolution_history
    |> Enum.take(@recent_history_window)
    |> Enum.flat_map(fn entry ->
      case entry do
        %{result: %{status: :failed, metrics: %{module: mod}}} ->
          [
            %{
              type: :retry_evolution,
              description:
                "Module #{inspect(mod)} had a failed evolution recently " <>
                  "- retry with adjusted strategy",
              impact: :low,
              module: mod
            }
          ]

        _ ->
          []
      end
    end)
    |> Enum.uniq_by(& &1.module)
  end

  # ============================================================================
  # Detection Functions - Performance Opportunities
  # ============================================================================

  @spec detect_performance_opportunities(orchestrator_state()) :: [map()]
  defp detect_performance_opportunities(%{dependency_graph: nil}), do: []

  defp detect_performance_opportunities(%{dependency_graph: graph}) do
    bottleneck_opportunities = find_bottleneck_modules(graph)
    parallel_opportunities = find_parallel_execution_opportunities(graph)

    bottleneck_opportunities ++ parallel_opportunities
  end

  @spec find_bottleneck_modules(DAG.t()) :: [map()]
  defp find_bottleneck_modules(graph) do
    total_nodes = max(DAG.node_count(graph), 1)

    graph.nodes
    |> Map.keys()
    |> Enum.map(fn node_id ->
      incoming = MapSet.size(Map.get(graph.reverse_edges, node_id, MapSet.new()))
      outgoing = MapSet.size(Map.get(graph.edges, node_id, MapSet.new()))
      centrality = (incoming + outgoing) / total_nodes

      {node_id, incoming, outgoing, centrality}
    end)
    |> Enum.filter(fn {_id, _in, _out, centrality} ->
      centrality > @bottleneck_centrality_threshold
    end)
    |> Enum.sort_by(fn {_id, _in, _out, centrality} -> centrality end, :desc)
    |> Enum.take(10)
    |> Enum.map(fn {node_id, incoming, outgoing, centrality} ->
      impact = if centrality > @high_centrality_threshold, do: :high, else: :medium

      %{
        type: :bottleneck,
        module: node_id,
        description:
          "Module #{inspect(node_id)} is a bottleneck with #{incoming} incoming " <>
            "and #{outgoing} outgoing edges " <>
            "(centrality: #{Float.round(centrality, 3)})",
        incoming_count: incoming,
        outgoing_count: outgoing,
        centrality: Float.round(centrality, 3),
        impact: impact,
        suggestion:
          "Consider introducing an interface/behaviour to decouple dependents"
      }
    end)
  end

  @spec find_parallel_execution_opportunities(DAG.t()) :: [map()]
  defp find_parallel_execution_opportunities(graph) do
    roots = DAG.roots(graph)

    root_reachable_sets =
      roots
      |> Enum.map(fn root ->
        {:ok, affected} = DAG.affected(graph, [root])
        {root, MapSet.new([root | affected])}
      end)

    independent_groups = find_independent_groups(root_reachable_sets)

    case independent_groups do
      groups when length(groups) > 1 ->
        [
          %{
            type: :parallel_execution,
            description:
              "Found #{length(groups)} independent subgraph groups that can be " <>
                "processed in parallel",
            groups:
              Enum.map(groups, fn group ->
                %{root_count: length(group), roots: Enum.take(group, 5)}
              end),
            impact: :high,
            suggestion:
              "Use Flow partitioning to process independent subgraphs concurrently"
          }
        ]

      _ ->
        []
    end
  end

  @spec find_independent_groups([{DAG.node_id(), MapSet.t()}]) :: [[DAG.node_id()]]
  defp find_independent_groups(root_sets) do
    root_sets
    |> Enum.reduce([], fn {root, reachable}, groups ->
      {overlapping, independent} =
        Enum.split_with(groups, fn group ->
          Enum.any?(group, fn {_r, r_set} ->
            MapSet.size(MapSet.intersection(reachable, r_set)) > 0
          end)
        end)

      merged =
        case overlapping do
          [] -> [{root, reachable}]
          _ -> [{root, reachable} | List.flatten(overlapping)]
        end

      [merged | independent]
    end)
    |> Enum.filter(fn group -> length(group) > 1 end)
    |> Enum.map(fn group -> Enum.map(group, fn {root, _} -> root end) end)
  end

  # ============================================================================
  # Detection Functions - Pattern Opportunities
  # ============================================================================

  @spec detect_pattern_opportunities(orchestrator_state()) :: [map()]
  defp detect_pattern_opportunities(%{dependency_graph: nil}), do: []

  defp detect_pattern_opportunities(%{dependency_graph: graph}) do
    genserver_candidates = find_genserver_candidates(graph)
    repeated_dep_patterns = find_repeated_dependency_patterns(graph)

    genserver_candidates ++ repeated_dep_patterns
  end

  @spec find_genserver_candidates(DAG.t()) :: [map()]
  defp find_genserver_candidates(graph) do
    graph.nodes
    |> Enum.flat_map(fn {node_id, node} ->
      metadata = if is_map(node.metadata), do: node.metadata, else: %{}
      module_type = Map.get(metadata, :type)
      has_state = Map.get(metadata, :has_state, false)
      dependents_count = length(DAG.dependents(graph, node_id))

      cond do
        has_state and module_type != :genserver and
            dependents_count >= @genserver_dependents_threshold ->
          [
            %{
              type: :genserver_pattern,
              module: node_id,
              description:
                "Module #{inspect(node_id)} manages state and has " <>
                  "#{dependents_count} dependents - consider GenServer pattern",
              impact: :medium,
              suggestion:
                "Wrap stateful logic in a GenServer for supervised, " <>
                  "concurrent access"
            }
          ]

        dependents_count >= @registry_dependents_threshold and
            module_type != :registry ->
          [
            %{
              type: :registry_pattern,
              module: node_id,
              description:
                "Module #{inspect(node_id)} is referenced by " <>
                  "#{dependents_count} dependents - consider " <>
                  "Registry-based discovery",
              impact: :low,
              suggestion:
                "Use Registry or ProcessRegistry for dynamic lookup " <>
                  "instead of direct references"
            }
          ]

        true ->
          []
      end
    end)
  end

  @spec find_repeated_dependency_patterns(DAG.t()) :: [map()]
  defp find_repeated_dependency_patterns(graph) do
    dep_signatures =
      graph.nodes
      |> Enum.map(fn {node_id, _node} ->
        deps = DAG.dependencies(graph, node_id) |> Enum.sort()
        {node_id, deps}
      end)
      |> Enum.filter(fn {_id, deps} -> length(deps) >= @shared_deps_min_count end)

    dep_signatures
    |> Enum.group_by(fn {_id, deps} -> deps end)
    |> Enum.filter(fn {_deps, modules} ->
      length(modules) >= @shared_deps_min_count
    end)
    |> Enum.map(fn {shared_deps, modules} ->
      module_ids = Enum.map(modules, fn {id, _} -> id end)

      %{
        type: :shared_dependency_pattern,
        modules: module_ids,
        shared_dependencies: shared_deps,
        description:
          "#{length(module_ids)} modules share identical dependency set of " <>
            "#{length(shared_deps)} modules - consider extracting a common " <>
            "facade or behaviour",
        impact: :medium,
        suggestion:
          "Extract shared dependencies into a facade module to reduce coupling"
      }
    end)
  end

  # ============================================================================
  # Detection Functions - Architecture Opportunities
  # ============================================================================

  @spec detect_architecture_opportunities(orchestrator_state()) :: [map()]
  defp detect_architecture_opportunities(%{dependency_graph: nil}), do: []

  defp detect_architecture_opportunities(%{dependency_graph: graph}) do
    circular_dep_opportunities = find_circular_dependency_chains(graph)
    bridge_module_opportunities = find_bridge_modules(graph)

    circular_dep_opportunities ++ bridge_module_opportunities
  end

  @spec find_circular_dependency_chains(DAG.t()) :: [map()]
  defp find_circular_dependency_chains(graph) do
    graph.nodes
    |> Map.keys()
    |> Enum.flat_map(fn node_id ->
      deps = DAG.dependencies(graph, node_id)

      Enum.flat_map(deps, fn dep_id ->
        dep_deps = DAG.dependencies(graph, dep_id)

        if node_id in dep_deps do
          [
            %{
              type: :circular_dependency,
              modules: Enum.sort([node_id, dep_id]),
              description:
                "Circular dependency between #{inspect(node_id)} and " <>
                  "#{inspect(dep_id)} - breaks clean architecture layering",
              impact: :high,
              suggestion:
                "Introduce a shared protocol or behaviour to break the cycle"
            }
          ]
        else
          []
        end
      end)
    end)
    |> Enum.uniq_by(fn %{modules: mods} -> mods end)
  end

  @spec find_bridge_modules(DAG.t()) :: [map()]
  defp find_bridge_modules(graph) do
    graph.nodes
    |> Enum.flat_map(fn {node_id, node} ->
      metadata = if is_map(node.metadata), do: node.metadata, else: %{}
      module_domain = Map.get(metadata, :app) || Map.get(metadata, :domain)

      deps = DAG.dependencies(graph, node_id)
      dependents = DAG.dependents(graph, node_id)
      all_connected = deps ++ dependents

      connected_domains =
        all_connected
        |> Enum.map(fn connected_id ->
          case DAG.get_node(graph, connected_id) do
            {:ok, connected_node} when is_map(connected_node.metadata) ->
              Map.get(connected_node.metadata, :app) ||
                Map.get(connected_node.metadata, :domain)

            _ ->
              nil
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.uniq()
        |> Enum.reject(fn domain -> domain == module_domain end)

      if length(connected_domains) >= @bridge_domain_threshold do
        domain_preview =
          connected_domains |> Enum.take(5) |> Enum.join(", ")

        [
          %{
            type: :bridge_module,
            module: node_id,
            connected_domains: connected_domains,
            description:
              "Module #{inspect(node_id)} bridges " <>
                "#{length(connected_domains)} different domains " <>
                "(#{domain_preview}) - potential god module",
            impact: :medium,
            suggestion:
              "Split responsibilities using domain-specific adapters " <>
                "or anti-corruption layers"
          }
        ]
      else
        []
      end
    end)
    |> Enum.sort_by(
      fn %{connected_domains: domains} -> length(domains) end,
      :desc
    )
    |> Enum.take(10)
  end

  # ============================================================================
  # Detection Functions - Recommendation Generation
  # ============================================================================

  @spec generate_recommendations(orchestrator_state()) :: [
          %{
            type: atom(),
            priority: integer(),
            description: String.t(),
            affected_modules: [atom()]
          }
        ]
  defp generate_recommendations(%{dependency_graph: nil}), do: []

  defp generate_recommendations(state) do
    urgent_count = detect_urgent_issues(state)
    quick_wins = detect_quick_wins(state)
    perf_opportunities = detect_performance_opportunities(state)
    pattern_opportunities = detect_pattern_opportunities(state)
    arch_opportunities = detect_architecture_opportunities(state)

    urgent_recs = build_urgent_recommendations(state, urgent_count)
    quick_win_recs = build_prioritized_recs(quick_wins, :quick_win, 10)
    perf_recs = build_prioritized_recs(perf_opportunities, :performance, 100)
    pattern_recs = build_prioritized_recs(pattern_opportunities, :pattern, 200)
    arch_recs = build_prioritized_recs(arch_opportunities, :architecture, 300)

    (urgent_recs ++ quick_win_recs ++ perf_recs ++ pattern_recs ++ arch_recs)
    |> Enum.sort_by(& &1.priority)
  end

  @spec build_urgent_recommendations(orchestrator_state(), non_neg_integer()) ::
          [map()]
  defp build_urgent_recommendations(_state, 0), do: []

  defp build_urgent_recommendations(state, urgent_count) do
    [
      %{
        type: :urgent,
        priority: 0,
        description:
          "#{urgent_count} urgent issue(s) detected - high coupling or " <>
            "dependency cycles require immediate attention",
        affected_modules: extract_urgent_modules(state)
      }
    ]
  end

  @spec build_prioritized_recs([map()], atom(), non_neg_integer()) :: [map()]
  defp build_prioritized_recs(opportunities, type, base_priority) do
    opportunities
    |> Enum.with_index(base_priority)
    |> Enum.map(fn {opp, idx} ->
      affected =
        Map.get(opp, :modules, []) ++ List.wrap(Map.get(opp, :module))

      %{
        type: type,
        priority: idx,
        description: opp.description,
        affected_modules: affected
      }
    end)
  end

  @spec extract_urgent_modules(orchestrator_state()) :: [atom()]
  defp extract_urgent_modules(%{dependency_graph: nil}), do: []

  defp extract_urgent_modules(%{dependency_graph: graph}) do
    graph.nodes
    |> Map.keys()
    |> Enum.filter(fn node_id ->
      dep_count = length(DAG.dependencies(graph, node_id))
      dependent_count = length(DAG.dependents(graph, node_id))
      dep_count + dependent_count > @high_coupling_threshold
    end)
  end

  defp perform_auto_rollback(state, reason) do
    Logger.info("[EvolutionOrchestrator] Performing auto-rollback due to: #{inspect(reason)}")

    case Rollback.rollback_n(state.rollback_stack, 1) do
      {:ok, new_stack, _result} ->
        {:ok, %{state | rollback_stack: new_stack}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp record_evolution(state, result) do
    history_entry = %{
      result: result,
      timestamp: DateTime.utc_now(),
      config_snapshot: state.config
    }

    # Keep last 100 entries
    updated_history = [history_entry | Enum.take(state.evolution_history, 99)]
    updated_metrics = Metrics.record(state.metrics, result)

    %{state | evolution_history: updated_history, metrics: updated_metrics}
  end

  defp push_rollback(state, rollback_point) do
    max_depth = state.config.max_rollback_depth
    updated_stack = [rollback_point | Enum.take(state.rollback_stack, max_depth - 1)]
    %{state | rollback_stack: updated_stack}
  end

  defp compute_health_status(state) do
    cond do
      length(state.rollback_stack) >= state.config.max_rollback_depth ->
        :degraded

      state.dependency_graph == nil ->
        :unhealthy

      map_size(state.active_evolutions) > state.config.parallel_evolutions * 2 ->
        :overloaded

      true ->
        :healthy
    end
  end

  defp create_state_checkpoint(state, checkpoint_id) do
    checkpoint_path = Path.join([".claude", "evolution-checkpoints", "#{checkpoint_id}.json"])
    File.mkdir_p!(Path.dirname(checkpoint_path))

    checkpoint_data = %{
      id: checkpoint_id,
      timestamp: DateTime.utc_now(),
      config: state.config,
      metrics: state.metrics,
      evolution_history: Enum.take(state.evolution_history, 10)
    }

    case Jason.encode(checkpoint_data, pretty: true) do
      {:ok, json} ->
        File.write!(checkpoint_path, json)
        {:ok, checkpoint_path}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp restore_from_checkpoint(checkpoint_id) do
    checkpoint_path = Path.join([".claude", "evolution-checkpoints", "#{checkpoint_id}.json"])

    case File.read(checkpoint_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            {:ok, %{config: data["config"], metrics: data["metrics"]}}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp generate_checkpoint_id do
    timestamp = DateTime.utc_now() |> Calendar.strftime("%Y%m%d_%H%M%S")
    "checkpoint_#{timestamp}"
  end

  defp schedule_periodic_analysis(config) do
    # Every 5 minutes
    interval = Map.get(config, :analysis_interval_ms, :timer.minutes(5))
    Process.send_after(self(), :periodic_analysis, interval)
  end

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, fn
      _key, left_val, right_val when is_map(left_val) and is_map(right_val) ->
        deep_merge(left_val, right_val)

      _key, _left_val, right_val ->
        right_val
    end)
  end

  defp deep_merge(_left, right), do: right
end
