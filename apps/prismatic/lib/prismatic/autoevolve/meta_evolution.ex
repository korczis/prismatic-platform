defmodule Prismatic.AutoEvolve.MetaEvolution do
  @moduledoc """
  3NL Recursive Meta-Evolution Framework - Main Entry Point

  The 3NL (Three Nested Levels) Recursive Meta-Evolution Framework enables
  true meta-meta-evolution through three coordinated levels:

  - **Level 1**: Component Evolution - Direct evolution of agents, commands, workflows, patterns
  - **Level 2**: Evolution of Evolution - Optimization of evolutionary mechanisms themselves
  - **Level 3**: Meta-Evolution of Meta-Evolution - Evolution of L2's optimization parameters

  ## Architecture

      ┌─────────────────────────────────────────────────────────────────────┐
      │                       3NL ARCHITECTURE                               │
      ├─────────────────────────────────────────────────────────────────────┤
      │  LEVEL 3: Meta-Evolution of Meta-Evolution                         │
      │  ┌─────────────────────────────────────────────────────────────┐  │
      │  │ • Optimize L2 parameters (meta-optimization)               │  │
      │  │ • Evolve convergence strategies                            │  │
      │  │ • Auto-tune recursion depth                               │  │
      │  │ • Self-modify orchestration logic                         │  │
      │  │ Frequency: every 5 L2 cycles (rare, strategic)           │  │
      │  └─────────────────────────────────────────────────────────────┘  │
      │                           ▲                                         │
      │                           │ backpropagation                         │
      │                           ▼                                         │
      │  LEVEL 2: Evolution of Evolution                                   │
      │  ┌─────────────────────────────────────────────────────────────┐  │
      │  │ • Optimize genetic algorithm parameters                    │  │
      │  │ • Evolve mycelial network topology                        │  │
      │  │ • Auto-tune feedback loops                                │  │
      │  │ • Improve emergence detection                             │  │
      │  │ Frequency: every 10 L1 cycles (periodic, thorough)       │  │
      │  └─────────────────────────────────────────────────────────────┘  │
      │                           ▲                                         │
      │                           │ propagation                             │
      │                           ▼                                         │
      │  LEVEL 1: Component Evolution                                      │
      │  ┌─────────────────────────────────────────────────────────────┐  │
      │  │ • Agents evolving capabilities                             │  │
      │  │ • Commands improving routing                               │  │
      │  │ • Workflows optimizing coordination                        │  │
      │  │ • Patterns spreading and adapting                          │  │
      │  │ Frequency: continuous (fast, agile)                       │  │
      │  └─────────────────────────────────────────────────────────────┘  │
      └─────────────────────────────────────────────────────────────────────┘

  ## Usage

      # Start the 3NL orchestrator
      {:ok, pid} = Prismatic.AutoEvolve.MetaEvolution.start_link([])

      # Run a single L1 evolution cycle
      Prismatic.AutoEvolve.MetaEvolution.evolve_level_1(pid)

      # Run complete 3NL evolution with all levels
      Prismatic.AutoEvolve.MetaEvolution.evolve_3nl(pid, %{max_iterations: 20})

      # Get current evolution status
      status = Prismatic.AutoEvolve.MetaEvolution.status(pid)

  ## Configuration

  Configuration is loaded from `.aiad/meta-evolution/3nl-recursive-orchestrator.md`
  and can be overridden at runtime.

  ## State Management

  Evolution state is persisted to `.aiad/meta-evolution/state/` with automatic
  checkpointing and backup retention.

  ## Metrics

  Real-time metrics are collected and exported to Prometheus/Graphite formats
  with configurable alerting on fitness regressions and convergence stalls.
  """

  use GenServer
  require Logger

  alias Prismatic.AutoEvolve.MetaEvolution.{Level1, Level2, Level3, Metrics, Orchestrator, State}

  @default_config %{
    max_iterations: %{l1: 100, l2: 50, l3: 20},
    convergence_threshold: %{l1: 0.95, l2: 0.98, l3: 0.99},
    cooldown_ms: %{l1: 60_000, l2: 300_000, l3: 900_000},
    batch_size: %{l1: 10, l2: 3, l3: 1},
    max_parallel: %{l1: 5, l2: 2, l3: 1},
    backpropagation_enabled: true,
    backpropagation_rate: 0.1,
    state_persistence_enabled: true,
    metrics_export_enabled: true,
    alerting_enabled: true
  }

  # Client API

  @doc """
  Starts the 3NL Meta-Evolution orchestrator GenServer.

  ## Options

    * `:config` - Custom configuration map, merged with defaults
    * `:name` - GenServer name (default: `__MODULE__`)

  ## Examples

      {:ok, pid} = Prismatic.AutoEvolve.MetaEvolution.start_link([])
      {:ok, pid} = Prismatic.AutoEvolve.MetaEvolution.start_link(name: :meta_evolution)
      {:ok, pid} = Prismatic.AutoEvolve.MetaEvolution.start_link(config: %{max_iterations: %{l1: 200}})
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    config = Keyword.get(opts, :config, %{})
    GenServer.start_link(__MODULE__, config, name: name)
  end

  @doc """
  Returns the current evolution status across all three levels.

  ## Returns

  A map containing:
    * `:levels` - Status for each level (iteration counts, convergence, fitness)
    * `:orchestrator` - Overall orchestrator status
    * `:metrics` - Current metrics snapshot
    * `:state` - Current evolution state summary
  """
  @spec status(GenServer.server()) :: map()
  def status(server \\ __MODULE__) do
    GenServer.call(server, :status, 15_000)
  end

  @doc """
  Runs a single Level 1 evolution cycle (Component Evolution).

  Level 1 focuses on direct evolution of system components:
  - Agents evolving capabilities
  - Commands improving routing
  - Workflows optimizing coordination
  - Patterns spreading and adapting

  ## Parameters

    * `server` - GenServer reference
    * `opts` - Options map with:
      * `:components` - List of component types to evolve (default: [:agents, :commands, :workflows, :patterns])
      * `:batch_size` - Number of components per batch (default: from config)
      * `:max_parallel` - Maximum parallel evolutions (default: from config)
  """
  @spec evolve_level_1(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def evolve_level_1(server \\ __MODULE__, opts \\ %{}) do
    GenServer.call(server, {:evolve_level_1, opts}, 600_000)
  end

  @doc """
  Runs a single Level 2 evolution cycle (Evolution of Evolution).

  Level 2 focuses on optimization of evolutionary mechanisms:
  - Genetic algorithm parameters
  - Mycelial network topology
  - Feedback loop auto-tuning
  - Emergence detection improvement

  ## Parameters

    * `server` - GenServer reference
    * `opts` - Options map with:
      * `:mechanisms` - List of mechanisms to evolve (default: [:genetic, :mycelial, :feedback, :emergence])
      * `:l1_cycles` - Number of L1 cycles to run per L2 iteration (default: 10)
  """
  @spec evolve_level_2(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def evolve_level_2(server \\ __MODULE__, opts \\ %{}) do
    GenServer.call(server, {:evolve_level_2, opts}, 600_000)
  end

  @doc """
  Runs a single Level 3 evolution cycle (Meta-Evolution of Meta-Evolution).

  Level 3 focuses on evolution of L2's optimization parameters:
  - L2 parameter optimization
  - Convergence strategy evolution
  - Recursion depth auto-adjustment
  - Orchestration logic self-modification

  ## Parameters

    * `server` - GenServer reference
    * `opts` - Options map with:
      * `:meta_params` - List of meta-parameters to evolve (default: [:l2_params, :convergence, :recursion, :orchestration])
      * `:l2_cycles` - Number of L2 cycles to run per L3 iteration (default: 5)
  """
  @spec evolve_level_3(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def evolve_level_3(server \\ __MODULE__, opts \\ %{}) do
    GenServer.call(server, {:evolve_level_3, opts}, 600_000)
  end

  @doc """
  Runs a complete 3NL evolution cycle across all three levels.

  This orchestrates the full recursive meta-evolution process with proper
  level coordination, backpropagation, and convergence detection.

  ## Parameters

    * `server` - GenServer reference
    * `opts` - Options map with:
      * `:max_iterations` - Maximum iterations per level
      * `:target_fitness` - Target fitness to achieve (stops early if reached)
      * `:enable_backpropagation` - Whether to enable backpropagation between levels
      * `:checkpoint_frequency` - How often to create checkpoints (default: every 10 iterations)
  """
  @spec evolve_3nl(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def evolve_3nl(server \\ __MODULE__, opts \\ %{}) do
    GenServer.call(server, {:evolve_3nl, opts}, 600_000)
  end

  @doc """
  Creates a checkpoint of the current evolution state.

  ## Parameters

    * `server` - GenServer reference
    * `name` - Optional checkpoint name (default: timestamp)
  """
  @spec checkpoint(GenServer.server(), String.t() | nil) :: {:ok, String.t()} | {:error, term()}
  def checkpoint(server \\ __MODULE__, name \\ nil) do
    GenServer.call(server, {:checkpoint, name}, 15_000)
  end

  @doc """
  Restores evolution state from a checkpoint.

  ## Parameters

    * `server` - GenServer reference
    * `checkpoint_id` - Checkpoint identifier to restore from
  """
  @spec restore(GenServer.server(), String.t()) :: :ok | {:error, term()}
  def restore(server \\ __MODULE__, checkpoint_id) do
    GenServer.call(server, {:restore, checkpoint_id}, 15_000)
  end

  @doc """
  Gets the evolution history for a specific level.

  ## Parameters

    * `server` - GenServer reference
    * `level` - Level number (1, 2, or 3)
    * `opts` - Options map with:
      * `:last` - Number of recent iterations to return (default: 10)
      * `:metrics` - List of specific metrics to include (default: all)
  """
  @spec history(GenServer.server(), 1..3, map()) :: {:ok, list()} | {:error, term()}
  def history(server \\ __MODULE__, level, opts \\ %{}) do
    GenServer.call(server, {:history, level, opts}, 15_000)
  end

  # GenServer Callbacks

  @impl true
  def init(config) do
    Logger.info("Initializing 3NL Meta-Evolution Framework...")

    # Merge custom config with defaults
    merged_config = deep_merge(@default_config, config)

    # Initialize state management
    {:ok, state_manager} = State.start_link(merged_config)

    # Initialize metrics collection
    {:ok, metrics_collector} = Metrics.start_link(merged_config)

    # Start level coordinators
    {:ok, level1_pid} = Level1.start_link(merged_config)
    {:ok, level2_pid} = Level2.start_link(merged_config)
    {:ok, level3_pid} = Level3.start_link(merged_config)

    # Initialize orchestrator
    {:ok, orchestrator_pid} =
      Orchestrator.start_link(%{
        config: merged_config,
        level1_pid: level1_pid,
        level2_pid: level2_pid,
        level3_pid: level3_pid,
        state_manager: state_manager,
        metrics_collector: metrics_collector
      })

    initial_state = %{
      config: merged_config,
      orchestrator_pid: orchestrator_pid,
      state_manager: state_manager,
      metrics_collector: metrics_collector,
      level_pids: %{
        level1: level1_pid,
        level2: level2_pid,
        level3: level3_pid
      },
      started_at: DateTime.utc_now()
    }

    Logger.info("3NL Meta-Evolution Framework initialized successfully")

    {:ok, initial_state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    status = Orchestrator.status(state.orchestrator_pid)
    {:reply, status, state}
  end

  @impl true
  def handle_call({:evolve_level_1, opts}, _from, state) do
    result = Level1.evolve(state.level_pids.level1, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:evolve_level_2, opts}, _from, state) do
    result = Level2.evolve(state.level_pids.level2, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:evolve_level_3, opts}, _from, state) do
    result = Level3.evolve(state.level_pids.level3, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:evolve_3nl, opts}, _from, state) do
    result = Orchestrator.evolve_3nl(state.orchestrator_pid, opts)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:checkpoint, name}, _from, state) do
    result = State.create_checkpoint(state.state_manager, name)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:restore, checkpoint_id}, _from, state) do
    result = State.restore_checkpoint(state.state_manager, checkpoint_id)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:history, level, opts}, _from, state) do
    result = Metrics.get_history(state.metrics_collector, level, opts)
    {:reply, result, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("Shutting down 3NL Meta-Evolution Framework: #{inspect(reason)}")

    # Gracefully shutdown all components
    if state.orchestrator_pid do
      GenServer.stop(state.orchestrator_pid, :shutdown)
    end

    for {_level, pid} <- state.level_pids do
      if pid do
        GenServer.stop(pid, :shutdown)
      end
    end

    if state.state_manager do
      GenServer.stop(state.state_manager, :shutdown)
    end

    if state.metrics_collector do
      GenServer.stop(state.metrics_collector, :shutdown)
    end

    :ok
  end

  # Private Functions

  defp deep_merge(left, right) when is_map(left) and is_map(right) do
    Map.merge(left, right, &deep_merge/3)
  end

  defp deep_merge(_key, left, right) when is_map(left) and is_map(right) do
    deep_merge(left, right)
  end

  defp deep_merge(_key, _left, right) do
    right
  end
end
