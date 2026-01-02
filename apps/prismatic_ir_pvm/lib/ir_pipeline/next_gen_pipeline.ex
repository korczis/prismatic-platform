defmodule IRPipeline.NextGen do
  @moduledoc """
  Next-Generation IR Pipeline with MENDEL Genetic Evolution, Mycelial Propagation, and AIAD Integration.

  This module orchestrates the complete next-gen IR/PVM workflow:
  - MENDEL genetic evolution for IR case optimization
  - Mycelial pattern propagation across domains
  - AIAD agent coordination and command routing
  - Blackboard state management and frame persistence
  - Cross-domain intelligence aggregation

  ## Architecture

  ```
  ┌─────────────────────────────────────────────────────────────────────────────┐
  │                      NEXT-GEN IR PIPELINE                                   │
  ├─────────────────────────────────────────────────────────────────────────────┤
  │                                                                             │
  │  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐ │
  │  │   Intent    │───▶│  MENDEL     │───▶│   Mycelial  │───▶│    AIAD     │ │
  │  │   Input     │    │  Evolution  │    │ Propagation │    │ Coordination│ │
  │  └─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘ │
  │         │                 │                  │                  │         │
  │         ▼                 ▼                  ▼                  ▼         │
  │  ┌─────────────┐    ┌─────────────┐    ┌─────────────┐    ┌─────────────┐ │
  │  │ HIR→MIR→LIR │    │  Fitness    │    │  Pattern    │    │   Agent     │ │
  │  │  Compiler   │    │ Evaluation  │    │  Discovery  │    │  Dispatch   │ │
  │  └─────────────┘    └─────────────┘    └─────────────┘    └─────────────┘ │
  │         │                 │                  │                  │         │
  │         └─────────────────┴──────────────────┴──────────────────┘         │
  │                                    │                                       │
  │                                    ▼                                       │
  │                          ┌─────────────────┐                               │
  │                          │   PVM Runtime   │                               │
  │                          │   + Blackboard  │                               │
  │                          └─────────────────┘                               │
  │                                    │                                       │
  │                                    ▼                                       │
  │                          ┌─────────────────┐                               │
  │                          │ Results + Frame │                               │
  │                          │   Persistence   │                               │
  │                          └─────────────────┘                               │
  └─────────────────────────────────────────────────────────────────────────────┘
  ```

  ## Key Features

  1. **MENDEL Genetic Evolution**
     - Population-based IR case optimization
     - Tournament selection with elitism
     - Crossover and mutation operators
     - Fitness-driven convergence

  2. **Mycelial Pattern Propagation**
     - Cross-domain pattern discovery
     - Chemical signal coordination
     - Frame-based state persistence
     - Evolution trajectory tracking

  3. **AIAD Agent Coordination**
     - 257 specialized agents available
     - Intelligent agent selection
     - Multi-agent orchestration
     - Command routing and execution

  4. **Blackboard Integration**
     - ETS-based shared memory
     - Frame family organization
     - Cross-pipeline state sharing
     - Real-time coordination

  ## Usage

  ```elixir
  # Full next-gen pipeline execution
  {:ok, results} = IRPipeline.NextGen.execute(
    "Investigate corporate structure of ACME Corp",
    evolution_config: %{
      generations: 10,
      population_size: 20,
      selection_strategy: :tournament
    },
    mycelial_config: %{
      propagation_enabled: true,
      signal_threshold: 0.7
    },
    aiad_config: %{
      agent_selection: :intelligent,
      max_agents: 5
    }
  )

  # Evolve and select best IR case
  {:ok, best_case} = IRPipeline.NextGen.evolve_best_case(
    :osint_investigation,
    generations: 20
  )

  # Propagate successful patterns
  {:ok, pattern_id} = IRPipeline.NextGen.propagate_pattern(
    best_case,
    domains: [:osint, :risk_assessment, :entity_resolution]
  )
  ```

  ## Configuration

  | Option | Default | Description |
  |--------|---------|-------------|
  | `evolution_config.generations` | 10 | Number of evolution generations |
  | `evolution_config.population_size` | 20 | Population size per generation |
  | `evolution_config.selection_strategy` | `:tournament` | Selection strategy |
  | `evolution_config.mutation_rate` | 0.1 | Mutation probability |
  | `evolution_config.crossover_rate` | 0.8 | Crossover probability |
  | `evolution_config.elitism_count` | 2 | Elite genomes to preserve |
  | `mycelial_config.propagation_enabled` | true | Enable pattern propagation |
  | `mycelial_config.signal_threshold` | 0.5 | Minimum signal strength |
  | `aiad_config.agent_selection` | `:intelligent` | Agent selection mode |
  | `aiad_config.max_agents` | 10 | Maximum concurrent agents |

  ## Events

  The pipeline emits telemetry events:
  - `[:ir_pipeline, :next_gen, :start]`
  - `[:ir_pipeline, :next_gen, :evolution, :generation]`
  - `[:ir_pipeline, :next_gen, :evolution, :complete]`
  - `[:ir_pipeline, :next_gen, :propagation, :signal]`
  - `[:ir_pipeline, :next_gen, :aiad, :agent_dispatch]`
  - `[:ir_pipeline, :next_gen, :complete]`
  """

  use GenServer
  require Logger

  alias Darwinization.Mendel.GeneticIREngine
  alias Darwinization.Mycelial.IRPropagator
  alias Darwinization.DarwinEngine
  alias Darwinization.FitnessSample
  alias IR.Case, as: IRCase

  # ============================================================================
  # Type Definitions
  # ============================================================================

  @type evolution_config :: %{
          optional(:generations) => pos_integer(),
          optional(:population_size) => pos_integer(),
          optional(:selection_strategy) => :tournament | :roulette | :rank | :truncation,
          optional(:mutation_rate) => float(),
          optional(:crossover_rate) => float(),
          optional(:elitism_count) => non_neg_integer(),
          optional(:convergence_threshold) => float(),
          optional(:fitness_function) => (IRCase.t() -> float())
        }

  @type mycelial_config :: %{
          optional(:propagation_enabled) => boolean(),
          optional(:signal_threshold) => float(),
          optional(:target_domains) => [atom()],
          optional(:frame_ttl_ms) => pos_integer()
        }

  @type aiad_config :: %{
          optional(:agent_selection) => :intelligent | :round_robin | :capability_match,
          optional(:max_agents) => pos_integer(),
          optional(:timeout_ms) => pos_integer(),
          optional(:fallback_enabled) => boolean()
        }

  @type pipeline_config :: %{
          optional(:evolution_config) => evolution_config(),
          optional(:mycelial_config) => mycelial_config(),
          optional(:aiad_config) => aiad_config(),
          optional(:trace_enabled) => boolean(),
          optional(:blackboard_sync) => boolean()
        }

  @type pipeline_result :: %{
          execution_id: String.t(),
          best_case: IRCase.t() | nil,
          results: map(),
          evolution_stats: map(),
          propagation_stats: map(),
          agent_coordination: map(),
          duration_ms: pos_integer(),
          timestamp: DateTime.t()
        }

  @type state :: %{
          execution_id: String.t(),
          status: :idle | :evolving | :propagating | :executing | :complete,
          config: pipeline_config(),
          current_generation: non_neg_integer(),
          best_genome: map() | nil,
          evolution_history: [map()],
          propagated_patterns: [String.t()],
          active_agents: [String.t()],
          start_time: DateTime.t() | nil,
          metrics: map()
        }

  # ============================================================================
  # Default Configuration
  # ============================================================================

  @default_evolution_config %{
    generations: 10,
    population_size: 20,
    selection_strategy: :tournament,
    mutation_rate: 0.1,
    crossover_rate: 0.8,
    elitism_count: 2,
    convergence_threshold: 0.95
  }

  @default_mycelial_config %{
    propagation_enabled: true,
    signal_threshold: 0.5,
    target_domains: [:osint, :risk_assessment, :entity_resolution, :compliance],
    frame_ttl_ms: 3_600_000
  }

  @default_aiad_config %{
    agent_selection: :intelligent,
    max_agents: 10,
    timeout_ms: 300_000,
    fallback_enabled: true
  }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the NextGen pipeline server.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> IRPipeline.NextGen.start_link(arg_1)
    result

    iex> IRPipeline.NextGen.start_link(arg_2)
    result

    iex> IRPipeline.NextGen.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Executes the full next-gen pipeline from intent to results.

  ## Parameters

  - `intent` - Natural language intent or task type atom
  - `opts` - Pipeline configuration options

  ## Returns

  - `{:ok, pipeline_result()}` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, result} = IRPipeline.NextGen.execute(
        "Investigate email security risks",
        evolution_config: %{generations: 15}
      )

      {:ok, result} = IRPipeline.NextGen.execute(
        :osint_investigation,
        aiad_config: %{max_agents: 5}
      )
  """
  @spec execute(String.t() | atom(), keyword()) :: {:ok, pipeline_result()} | {:error, any()}
  @doc """
  Executes execute.

    iex> IRPipeline.NextGen.execute(arg_1, arg_1)
    result

    iex> IRPipeline.NextGen.execute(arg_2, arg_2)
    result

    iex> IRPipeline.NextGen.execute(arg_3, arg_3)
    result
  """
  def execute(intent, opts \\ []) do
    GenServer.call(__MODULE__, {:execute, intent, opts}, 300_000)
  end

  @doc """
  Evolves IR cases and returns the best optimized case.

  Uses MENDEL genetic evolution to find optimal IR case configuration.

  ## Parameters

  - `task_type` - Type of task to optimize
  - `opts` - Evolution configuration

  ## Returns

  - `{:ok, best_case}` with the highest fitness IR case
  - `{:error, reason}` if evolution fails
  """
  @spec evolve_best_case(atom(), keyword()) :: {:ok, IRCase.t()} | {:error, any()}
  @doc """
  Executes evolve best case.

    iex> IRPipeline.NextGen.evolve_best_case(arg_1, arg_1)
    result

    iex> IRPipeline.NextGen.evolve_best_case(arg_2, arg_2)
    result

    iex> IRPipeline.NextGen.evolve_best_case(arg_3, arg_3)
    result
  """
  def evolve_best_case(task_type, opts \\ []) do
    GenServer.call(__MODULE__, {:evolve_best_case, task_type, opts}, 300_000)
  end

  @doc """
  Propagates a successful pattern across domains.

  ## Parameters

  - `ir_case` - The IR case containing the successful pattern
  - `opts` - Propagation options including target domains

  ## Returns

  - `{:ok, pattern_id}` with the propagated pattern ID
  - `{:error, reason}` if propagation fails
  """
  @spec propagate_pattern(IRCase.t(), keyword()) :: {:ok, String.t()} | {:error, any()}
  @doc """
  Executes propagate pattern.

    iex> IRPipeline.NextGen.propagate_pattern(match_1, arg_1)
    result

    iex> IRPipeline.NextGen.propagate_pattern(match_2, arg_2)
    result

    iex> IRPipeline.NextGen.propagate_pattern(match_3, arg_3)
    result
  """
  def propagate_pattern(%IRCase{} = ir_case, opts \\ []) do
    GenServer.call(__MODULE__, {:propagate_pattern, ir_case, opts}, 60_000)
  end

  @doc """
  Gets current pipeline status and metrics.

  ## Parameters

  - `server` - Optional server reference (defaults to __MODULE__)
  """
  @spec get_status(GenServer.server()) :: {:ok, map()}
  @doc """
  Gets status.

    iex> IRPipeline.NextGen.get_status(arg_1)
    {:ok, result}

    iex> IRPipeline.NextGen.get_status(arg_2)
    {:ok, result}

    iex> IRPipeline.NextGen.get_status(arg_3)
    {:ok, result}
  """
  def get_status(server \\ __MODULE__) do
    GenServer.call(server, :get_status, 5_000)
  end

  @doc """
  Gets evolution trajectory for analysis.
  """
  @spec get_evolution_trajectory(atom()) :: {:ok, [map()]} | {:error, any()}
  @doc """
  Gets evolution trajectory given task type.

    iex> IRPipeline.NextGen.get_evolution_trajectory(arg_1)
    {:ok, result}

    iex> IRPipeline.NextGen.get_evolution_trajectory(arg_2)
    {:ok, result}

    iex> IRPipeline.NextGen.get_evolution_trajectory(arg_3)
    {:ok, result}
  """
  def get_evolution_trajectory(task_type) do
    GenServer.call(__MODULE__, {:get_evolution_trajectory, task_type}, 10_000)
  end

  @doc """
  Coordinates with AIAD agents for task execution.

  ## Parameters

  - `task` - Task specification
  - `opts` - Agent coordination options

  ## Returns

  - `{:ok, agent_results}` with results from coordinated agents
  - `{:error, reason}` if coordination fails
  """
  @spec coordinate_agents(map(), keyword()) :: {:ok, map()} | {:error, any()}
  @doc """
  Executes coordinate agents.

    iex> IRPipeline.NextGen.coordinate_agents(arg_1, arg_1)
    result

    iex> IRPipeline.NextGen.coordinate_agents(arg_2, arg_2)
    result

    iex> IRPipeline.NextGen.coordinate_agents(arg_3, arg_3)
    result
  """
  def coordinate_agents(task, opts \\ []) do
    GenServer.call(__MODULE__, {:coordinate_agents, task, opts}, 120_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> IRPipeline.NextGen.init([])
    result

    iex> IRPipeline.NextGen.init([])
    result

    iex> IRPipeline.NextGen.init([])
    result
  """
  def init(opts) do
    Logger.info("[NextGen] Initializing Next-Gen IR Pipeline")

    state = %{
      execution_id: generate_execution_id(),
      status: :idle,
      config: build_config(opts),
      current_generation: 0,
      best_genome: nil,
      evolution_history: [],
      propagated_patterns: [],
      active_agents: [],
      start_time: nil,
      metrics: %{
        total_executions: 0,
        successful_evolutions: 0,
        patterns_propagated: 0,
        agents_coordinated: 0
      }
    }

    # Initialize dependent systems
    ensure_dependencies_started()

    {:ok, state}
  end

  @impl true
  def handle_call({:execute, intent, opts}, _from, state) do
    Logger.info("[NextGen] Starting full pipeline execution for: #{inspect(intent)}")

    start_time = System.monotonic_time(:millisecond)
    execution_id = generate_execution_id()

    new_state = %{
      state
      | status: :evolving,
        execution_id: execution_id,
        start_time: DateTime.utc_now()
    }

    emit_telemetry(:start, %{execution_id: execution_id, intent: intent})

    result =
      try do
        execute_pipeline(intent, opts, new_state)
      rescue
        error ->
          Logger.error("[NextGen] Pipeline error: #{inspect(error)}")
          {:error, {:pipeline_error, error}}
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, pipeline_result} ->
        final_result = Map.put(pipeline_result, :duration_ms, duration_ms)
        emit_telemetry(:complete, %{execution_id: execution_id, duration_ms: duration_ms})

        updated_state = %{
          new_state
          | status: :complete,
            metrics: update_metrics(new_state.metrics, :execution_success)
        }

        {:reply, {:ok, final_result}, updated_state}

      {:error, reason} = error ->
        emit_telemetry(:error, %{execution_id: execution_id, reason: reason})
        {:reply, error, %{new_state | status: :idle}}
    end
  end

  @impl true
  def handle_call({:evolve_best_case, task_type, opts}, _from, state) do
    Logger.info("[NextGen] Evolving best case for task type: #{task_type}")

    config = merge_evolution_config(state.config, opts)

    result =
      case GeneticIREngine.evolve_until_converged(task_type, config) do
        {:ok, best_genome, stats} ->
          # Extract IR case from best genome
          best_case = Map.get(best_genome, :ir_case)

          # Record evolution event
          record_evolution_success(task_type, best_genome, stats)

          {:ok, best_case}

        {:error, reason} ->
          {:error, {:evolution_failed, reason}}
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:propagate_pattern, ir_case, opts}, _from, state) do
    Logger.info("[NextGen] Propagating pattern from case: #{ir_case.case_id}")

    domains = Keyword.get(opts, :domains, state.config.mycelial_config.target_domains)

    pattern_spec = %{
      source_case: ir_case.case_id,
      pattern_type: :successful_execution,
      domains: domains,
      ir_structure: %{
        node_count: length(ir_case.nodes),
        edge_count: length(ir_case.edges),
        outputs: ir_case.outputs
      },
      metadata: %{
        propagated_at: DateTime.utc_now(),
        version: ir_case.version
      }
    }

    result =
      case IRPropagator.propagate_pattern(pattern_spec) do
        {:ok, pattern_id} ->
          updated_patterns = [pattern_id | state.propagated_patterns]
          {:ok, pattern_id, updated_patterns}

        {:error, reason} ->
          {:error, {:propagation_failed, reason}}
      end

    case result do
      {:ok, pattern_id, updated_patterns} ->
        new_state = %{
          state
          | propagated_patterns: updated_patterns,
            metrics: update_metrics(state.metrics, :pattern_propagated)
        }

        {:reply, {:ok, pattern_id}, new_state}

      {:error, _} = error ->
        {:reply, error, state}
    end
  end

  @impl true
  @spec handle_call({atom(), term(), term()}, term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call from 3-element tuple and given  from and given state.

    iex> IRPipeline.NextGen.handle_call({:ok, 1, []}, arg_1, %{})
    result

    iex> IRPipeline.NextGen.handle_call({:ok, 2, []}, arg_2, %{})
    result

    iex> IRPipeline.NextGen.handle_call({:ok, 3, []}, arg_3, %{})
    result
  """
  def handle_call(:get_status, _from, state) do
    status = %{
      execution_id: state.execution_id,
      status: state.status,
      current_generation: state.current_generation,
      best_fitness: get_best_fitness(state.best_genome),
      propagated_patterns_count: length(state.propagated_patterns),
      active_agents_count: length(state.active_agents),
      metrics: state.metrics,
      config: summarize_config(state.config)
    }

    {:reply, {:ok, status}, state}
  end

  @impl true
  def handle_call({:get_evolution_trajectory, task_type}, _from, state) do
    result = IRPropagator.get_evolution_trajectory(task_type)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:coordinate_agents, task, opts}, _from, state) do
    Logger.info("[NextGen] Coordinating agents for task")

    {:ok, agent_results} = execute_agent_coordination(task, opts, state.config.aiad_config)

    new_state = %{
      state
      | metrics: update_metrics(state.metrics, :agents_coordinated)
    }

    {:reply, {:ok, agent_results}, new_state}
  end

  # ============================================================================
  # Pipeline Execution
  # ============================================================================

  defp execute_pipeline(intent, opts, state) do
    config = merge_config(state.config, opts)

    with {:ok, task_type} <- normalize_intent(intent),
         {:ok, best_genome, evolution_stats} <- execute_evolution_phase(task_type, config),
         {:ok, propagation_stats} <- execute_propagation_phase(best_genome, config),
         {:ok, agent_coordination} <- execute_aiad_phase(best_genome, config),
         {:ok, results} <- execute_pvm_phase(best_genome, config) do
      pipeline_result = %{
        execution_id: state.execution_id,
        best_case: Map.get(best_genome, :ir_case),
        results: results,
        evolution_stats: evolution_stats,
        propagation_stats: propagation_stats,
        agent_coordination: agent_coordination,
        duration_ms: 0,
        timestamp: DateTime.utc_now()
      }

      {:ok, pipeline_result}
    end
  end

  defp execute_evolution_phase(task_type, config) do
    Logger.info("[NextGen] Phase 1: MENDEL Evolution")

    evolution_config = Map.get(config, :evolution_config, @default_evolution_config)

    case GeneticIREngine.evolve_until_converged(task_type, evolution_config) do
      {:ok, best_genome, stats} ->
        emit_telemetry(:evolution_complete, %{
          task_type: task_type,
          best_fitness: best_genome.fitness,
          generations: stats.generations
        })

        {:ok, best_genome, stats}

      {:error, reason} ->
        {:error, {:evolution_failed, reason}}
    end
  end

  defp execute_propagation_phase(best_genome, config) do
    Logger.info("[NextGen] Phase 2: Mycelial Propagation")

    mycelial_config = Map.get(config, :mycelial_config, @default_mycelial_config)

    if Map.get(mycelial_config, :propagation_enabled, true) do
      # Emit fitness spike signal
      IRPropagator.emit_signal(:fitness_spike, best_genome.fitness, %{
        lineage_id: best_genome.lineage_id,
        generation: best_genome.generation
      })

      # Record evolution milestone
      IRPropagator.record_evolution_event(%{
        event_type: :milestone,
        lineage_id: best_genome.lineage_id,
        fitness: best_genome.fitness,
        generation: best_genome.generation,
        mutations: best_genome.mutations
      })

      propagation_stats = %{
        signals_emitted: 1,
        events_recorded: 1,
        domains_targeted: mycelial_config.target_domains
      }

      {:ok, propagation_stats}
    else
      {:ok, %{propagation_enabled: false}}
    end
  end

  defp execute_aiad_phase(best_genome, config) do
    Logger.info("[NextGen] Phase 3: AIAD Agent Coordination")

    aiad_config = Map.get(config, :aiad_config, @default_aiad_config)
    ir_case = Map.get(best_genome, :ir_case)

    if ir_case do
      # Select appropriate agents based on IR case nodes
      agents = select_agents_for_case(ir_case, aiad_config)

      # Dispatch to agents
      agent_results = dispatch_to_agents(agents, ir_case, aiad_config)

      coordination_stats = %{
        agents_selected: length(agents),
        agent_results: agent_results,
        selection_strategy: Map.get(aiad_config, :agent_selection)
      }

      emit_telemetry(:agent_dispatch, %{
        agent_count: length(agents),
        strategy: aiad_config.agent_selection
      })

      {:ok, coordination_stats}
    else
      {:ok, %{ir_case: nil, agents_coordinated: 0}}
    end
  end

  defp execute_pvm_phase(best_genome, _config) do
    Logger.info("[NextGen] Phase 4: PVM Execution")

    ir_case = Map.get(best_genome, :ir_case)

    if ir_case do
      # Compile IR case to PVM
      case IRPipeline.execute_ir_case(ir_case) do
        {:ok, results} ->
          # Record successful execution in Darwin lineage
          record_execution_outcome(best_genome, :success, results)
          {:ok, results}

        {:error, reason} ->
          record_execution_outcome(best_genome, :failure, %{reason: reason})
          {:error, {:pvm_execution_failed, reason}}
      end
    else
      {:ok, %{results: nil, note: "No IR case in genome"}}
    end
  end

  # ============================================================================
  # Agent Coordination
  # ============================================================================

  defp select_agents_for_case(ir_case, aiad_config) do
    strategy = Map.get(aiad_config, :agent_selection, :intelligent)
    max_agents = Map.get(aiad_config, :max_agents, 10)

    # Extract operation types from IR case nodes
    operation_types =
      ir_case.nodes
      |> Enum.map(& &1.operation)
      |> Enum.uniq()

    case strategy do
      :intelligent ->
        select_agents_intelligently(operation_types, max_agents)

      :capability_match ->
        select_agents_by_capability(operation_types, max_agents)

      :round_robin ->
        get_round_robin_agents(max_agents)
    end
  end

  defp select_agents_intelligently(operation_types, max_agents) do
    # Map operations to agent domains
    agent_domains =
      operation_types
      |> Enum.map(&operation_to_domain/1)
      |> Enum.uniq()
      |> Enum.take(max_agents)

    # Get available agents from AIAD registry
    Enum.flat_map(agent_domains, fn domain ->
      get_agents_for_domain(domain)
    end)
    |> Enum.take(max_agents)
  end

  defp select_agents_by_capability(operation_types, max_agents) do
    operation_types
    |> Enum.flat_map(&get_agents_with_capability/1)
    |> Enum.uniq()
    |> Enum.take(max_agents)
  end

  defp get_round_robin_agents(max_agents) do
    get_all_available_agents()
    |> Enum.take(max_agents)
  end

  defp dispatch_to_agents(agents, ir_case, aiad_config) do
    timeout = Map.get(aiad_config, :timeout_ms, 300_000)
    fallback_enabled = Map.get(aiad_config, :fallback_enabled, true)

    tasks =
      Enum.map(agents, fn agent ->
        Task.async(fn ->
          dispatch_single_agent(agent, ir_case, timeout, fallback_enabled)
        end)
      end)

    Task.await_many(tasks, timeout)
  end

  defp dispatch_single_agent(agent, ir_case, _timeout, fallback_enabled) do
    try do
      # Simulate agent dispatch - in production this would call actual agent
      agent_task = %{
        agent_id: agent,
        case_id: ir_case.case_id,
        operation: :execute,
        payload: %{
          nodes: length(ir_case.nodes),
          edges: length(ir_case.edges)
        }
      }

      # Record dispatch
      Logger.debug("[NextGen] Dispatching to agent: #{agent}")

      {:ok,
       %{
         agent_id: agent,
         status: :dispatched,
         task: agent_task,
         timestamp: DateTime.utc_now()
       }}
    rescue
      error ->
        if fallback_enabled do
          Logger.warning("[NextGen] Agent dispatch failed, using fallback: #{inspect(error)}")
          {:ok, %{agent_id: agent, status: :fallback_used, error: inspect(error)}}
        else
          {:error, {:agent_dispatch_failed, agent, error}}
        end
    end
  end

  defp execute_agent_coordination(task, opts, aiad_config) do
    agents = Keyword.get(opts, :agents, [])
    timeout = Map.get(aiad_config, :timeout_ms, 300_000)

    agents_to_use =
      if Enum.empty?(agents) do
        task_type = Map.get(task, :type, :general)
        select_agents_intelligently([task_type], Map.get(aiad_config, :max_agents, 5))
      else
        agents
      end

    results =
      Enum.map(agents_to_use, fn agent ->
        {agent, coordinate_with_agent(agent, task, timeout)}
      end)
      |> Map.new()

    {:ok, results}
  end

  defp coordinate_with_agent(agent, task, _timeout) do
    %{
      agent_id: agent,
      task_received: task,
      status: :coordinated,
      timestamp: DateTime.utc_now()
    }
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp normalize_intent(intent) when is_binary(intent) do
    # Extract task type from natural language intent
    task_type =
      cond do
        String.contains?(intent, ["investigate", "osint", "intelligence"]) -> :osint_investigation
        String.contains?(intent, ["risk", "assessment", "evaluate"]) -> :risk_assessment
        String.contains?(intent, ["entity", "resolution", "identity"]) -> :entity_resolution
        String.contains?(intent, ["compliance", "audit", "check"]) -> :compliance_check
        String.contains?(intent, ["email", "domain", "breach"]) -> :email_investigation
        true -> :general_investigation
      end

    {:ok, task_type}
  end

  defp normalize_intent(intent) when is_atom(intent), do: {:ok, intent}

  defp build_config(opts) do
    %{
      evolution_config: Keyword.get(opts, :evolution_config, @default_evolution_config),
      mycelial_config: Keyword.get(opts, :mycelial_config, @default_mycelial_config),
      aiad_config: Keyword.get(opts, :aiad_config, @default_aiad_config),
      trace_enabled: Keyword.get(opts, :trace_enabled, false),
      blackboard_sync: Keyword.get(opts, :blackboard_sync, true)
    }
  end

  defp merge_config(base_config, opts) do
    %{
      evolution_config:
        Map.merge(
          base_config.evolution_config,
          Keyword.get(opts, :evolution_config, %{})
        ),
      mycelial_config:
        Map.merge(
          base_config.mycelial_config,
          Keyword.get(opts, :mycelial_config, %{})
        ),
      aiad_config:
        Map.merge(
          base_config.aiad_config,
          Keyword.get(opts, :aiad_config, %{})
        ),
      trace_enabled: Keyword.get(opts, :trace_enabled, base_config.trace_enabled),
      blackboard_sync: Keyword.get(opts, :blackboard_sync, base_config.blackboard_sync)
    }
  end

  defp merge_evolution_config(config, opts) do
    Map.merge(
      config.evolution_config,
      Keyword.get(opts, :evolution_config, %{}) |> Map.new()
    )
  end

  defp generate_execution_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "nextgen-#{timestamp}-#{random}"
  end

  defp ensure_dependencies_started do
    # Ensure GeneticIREngine is available (it's a module, not GenServer)
    # Ensure IRPropagator is started
    try do
      IRPropagator.start_link([])
    rescue
      _ -> :ok
    catch
      :exit, {:already_started, _} -> :ok
      _, _ -> :ok
    end
  end

  defp emit_telemetry(event, measurements) do
    :telemetry.execute(
      [:ir_pipeline, :next_gen, event],
      measurements,
      %{timestamp: DateTime.utc_now()}
    )
  rescue
    _ -> :ok
  end

  defp update_metrics(metrics, :execution_success) do
    Map.update!(metrics, :total_executions, &(&1 + 1))
    |> Map.update!(:successful_evolutions, &(&1 + 1))
  end

  defp update_metrics(metrics, :pattern_propagated) do
    Map.update!(metrics, :patterns_propagated, &(&1 + 1))
  end

  defp update_metrics(metrics, :agents_coordinated) do
    Map.update!(metrics, :agents_coordinated, &(&1 + 1))
  end

  defp get_best_fitness(nil), do: 0.0
  defp get_best_fitness(genome), do: Map.get(genome, :fitness, 0.0)

  defp summarize_config(config) do
    %{
      evolution_generations: config.evolution_config.generations,
      population_size: config.evolution_config.population_size,
      propagation_enabled: config.mycelial_config.propagation_enabled,
      max_agents: config.aiad_config.max_agents
    }
  end

  defp record_evolution_success(task_type, best_genome, stats) do
    Logger.info(
      "[NextGen] Evolution success for #{task_type}: fitness=#{best_genome.fitness}, generations=#{stats.generations}"
    )

    # Store in Darwin lineage using FitnessSample struct
    try do
      sample = %FitnessSample{
        lineage_id: best_genome.lineage_id,
        task_type: to_string(task_type),
        success?: true,
        timestamp: DateTime.utc_now(),
        metadata: %{
          fitness: best_genome.fitness,
          generations: stats.generations,
          population_size: stats.population_size,
          selection_strategy: stats.selection_strategy
        }
      }
      DarwinEngine.record_outcome(sample)
    rescue
      _ -> :ok
    end
  end

  defp record_execution_outcome(genome, status, results) do
    try do
      sample = %FitnessSample{
        lineage_id: genome.lineage_id,
        task_type: "execution",
        success?: status == :success,
        timestamp: DateTime.utc_now(),
        metadata: %{
          fitness_adjustment: if(status == :success, do: 0.1, else: -0.1),
          execution_results: results
        }
      }
      DarwinEngine.record_outcome(sample)
    rescue
      _ -> :ok
    end
  end

  defp operation_to_domain(operation) do
    case operation do
      op when op in [:email_lookup, :breach_check, :domain_analysis] -> :email_osint
      op when op in [:entity_search, :company_lookup, :person_search] -> :entity_resolution
      op when op in [:risk_score, :risk_assessment, :threat_analysis] -> :risk_assessment
      op when op in [:compliance_check, :sanctions_check, :pep_check] -> :compliance
      op when op in [:social_search, :profile_lookup, :network_analysis] -> :social_osint
      _ -> :general
    end
  end

  defp get_agents_for_domain(domain) do
    # Return mock agents - in production this queries AIAD registry
    case domain do
      :email_osint -> ["email-intelligence-specialist", "breach-detection-agent"]
      :entity_resolution -> ["entity-resolver-agent", "identity-verification-agent"]
      :risk_assessment -> ["risk-assessment-commander", "threat-analysis-agent"]
      :compliance -> ["compliance-checker-agent", "sanctions-screening-agent"]
      :social_osint -> ["social-media-analyst", "network-analysis-agent"]
      _ -> ["general-investigation-agent"]
    end
  end

  defp get_agents_with_capability(operation) do
    operation_to_domain(operation) |> get_agents_for_domain()
  end

  defp get_all_available_agents do
    [
      "osint-intelligence-operative",
      "email-intelligence-specialist",
      "risk-assessment-commander",
      "entity-resolver-agent",
      "compliance-checker-agent",
      "breach-detection-agent",
      "social-media-analyst",
      "network-analysis-agent",
      "threat-analysis-agent",
      "general-investigation-agent"
    ]
  end
end
