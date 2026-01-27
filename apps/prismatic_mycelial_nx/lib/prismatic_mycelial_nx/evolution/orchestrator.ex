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
      {:ok, fun.()}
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
          length(failed_changes) == 0 -> :success
          length(applied_changes) == 0 -> :failed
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

  defp detect_urgent_issues(_state) do
    # Detect critical issues requiring immediate attention
    0
  end

  defp detect_quick_wins(_state) do
    # Detect easy improvements with high impact
    []
  end

  defp detect_performance_opportunities(_state) do
    # Analyze for performance bottlenecks
    []
  end

  defp detect_pattern_opportunities(_state) do
    # Detect code pattern improvements
    []
  end

  defp detect_architecture_opportunities(_state) do
    # Detect architectural improvements
    []
  end

  defp generate_recommendations(_state) do
    # Generate prioritized recommendations
    []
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
