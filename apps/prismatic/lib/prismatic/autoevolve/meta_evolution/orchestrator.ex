defmodule Prismatic.AutoEvolve.MetaEvolution.Orchestrator do
  @moduledoc """
  3NL Orchestrator GenServer: Central coordinator for all three levels of meta-evolution

  The Orchestrator manages the complex interactions between Level 1 (Component Evolution),
  Level 2 (Evolution of Evolution), and Level 3 (Meta-Evolution of Meta-Evolution).

  ## Coordination Responsibilities

  - **Level Scheduling**: Coordinates when each level runs based on configurable triggers
  - **Backpropagation**: Manages how improvements flow between levels (L3 → L2 → L1)
  - **Convergence Detection**: Monitors overall system convergence across all levels
  - **Resource Management**: Allocates computational resources between levels
  - **State Synchronization**: Keeps level states synchronized and consistent
  - **Error Recovery**: Handles failures and implements recovery strategies
  """

  use GenServer
  require Logger

  # Level modules available for future integration
  # alias Prismatic.AutoEvolve.MetaEvolution.{Level1, Level2, Level3}

  @default_config %{
    level_scheduling: %{
      l1_trigger: :continuous,
      l2_trigger: :l1_cycle_count,
      l3_trigger: :l2_cycle_count,
      l2_trigger_threshold: 10,
      l3_trigger_threshold: 5
    },
    backpropagation: %{
      enabled: true,
      strategy: :gradient_inspired,
      propagation_rate: 0.1,
      delay_ms: 1000
    },
    convergence_detection: %{
      method: :multi_level,
      global_threshold: 0.95,
      stability_window: 5
    },
    resource_management: %{
      allocation_strategy: :balanced,
      max_concurrent_levels: 2,
      timeout_ms: 600_000
    }
  }

  # Client API

  @spec start_link(map()) :: GenServer.on_start()
  def start_link(params) do
    name = Map.get(params, :name, __MODULE__)
    GenServer.start_link(__MODULE__, params, name: name)
  end

  @spec evolve_3nl(GenServer.server(), map()) :: {:ok, map()} | {:error, term()}
  def evolve_3nl(server \\ __MODULE__, opts \\ %{}) do
    GenServer.call(server, {:evolve_3nl, opts}, 600_000)
  end

  @spec status(GenServer.server()) :: map()
  def status(server \\ __MODULE__) do
    GenServer.call(server, :status, 5_000)
  end

  # GenServer Callbacks

  @impl true
  def init(params) do
    Logger.info("Initializing 3NL Meta-Evolution Orchestrator...")

    config = Map.merge(@default_config, Map.get(params, :config, %{}))

    initial_state = %{
      config: config,
      levels: %{
        level1: %{
          pid: Map.get(params, :level1_pid),
          status: :waiting,
          iteration_count: 0,
          last_fitness: 0.0
        },
        level2: %{
          pid: Map.get(params, :level2_pid),
          status: :waiting,
          iteration_count: 0,
          last_fitness: 0.0
        },
        level3: %{
          pid: Map.get(params, :level3_pid),
          status: :waiting,
          iteration_count: 0,
          last_fitness: 0.0
        }
      },
      orchestration: %{
        global_iteration: 0,
        global_convergence: 0.0,
        active_level: nil,
        emergency_stop_requested: false
      },
      started_at: DateTime.utc_now()
    }

    Logger.info("3NL Meta-Evolution Orchestrator initialized successfully")
    {:ok, initial_state}
  end

  @impl true
  def handle_call({:evolve_3nl, opts}, _from, state) do
    if state.orchestration.emergency_stop_requested do
      {:reply, {:error, :emergency_stop_active}, state}
    else
      try do
        case run_3nl_orchestration_cycle(state, opts) do
          {:ok, new_state} ->
            {:reply, {:ok, orchestration_summary(new_state)}, new_state}

          {:error, reason} ->
            Logger.warning("3NL orchestration failed: #{inspect(reason)}")
            {:reply, {:error, reason}, state}
        end
      rescue
        error ->
          Logger.error("3NL orchestration crashed: #{inspect(error)}")
          {:reply, {:error, {:crashed, error}}, state}
      end
    end
  end

  @impl true
  def handle_call(:status, _from, state) do
    comprehensive_status = %{
      orchestrator: %{
        global_iteration: state.orchestration.global_iteration,
        global_convergence: state.orchestration.global_convergence,
        active_level: state.orchestration.active_level,
        emergency_stop: state.orchestration.emergency_stop_requested,
        uptime: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
      },
      levels: %{
        level1: Map.drop(state.levels.level1, [:pid]),
        level2: Map.drop(state.levels.level2, [:pid]),
        level3: Map.drop(state.levels.level3, [:pid])
      },
      config: state.config
    }

    {:reply, comprehensive_status, state}
  end

  # Private Functions

  defp run_3nl_orchestration_cycle(state, opts) do
    max_iterations = Map.get(opts, :max_iterations, 10)

    Logger.info("Starting 3NL orchestration cycle (max: #{inspect(max_iterations)} iterations)")

    # Simulate a complete 3NL orchestration cycle
    # In reality, this would coordinate all three levels according to the specification

    # Level 1: Run component evolution
    case execute_level_simulation(state, :level1) do
      {:ok, l1_state} ->
        # Level 2: Check if we should run evolution of evolution
        case maybe_execute_level2(l1_state) do
          {:ok, l2_state} ->
            # Level 3: Check if we should run meta-evolution
            case maybe_execute_level3(l2_state) do
              {:ok, final_state} ->
                {:ok, final_state}

              error ->
                error
            end

          error ->
            error
        end

      error ->
        error
    end
  end

  defp execute_level_simulation(state, level_name) do
    Logger.info("Executing #{level_name} simulation")

    # Validate level exists
    case Map.get(state.levels, level_name) do
      nil ->
        {:error, {:level_not_found, level_name}}

      level ->
        # Simulate level execution
        # Random fitness 0.7-0.95
        fitness = 0.7 + :rand.uniform() * 0.25

        updated_levels =
          Map.put(state.levels, level_name, %{
            level
            | status: :completed,
              iteration_count: level.iteration_count + 1,
              last_fitness: fitness
          })

        updated_state = %{
          state
          | levels: updated_levels,
            orchestration: Map.update!(state.orchestration, :global_iteration, &(&1 + 1))
        }

        {:ok, updated_state}
    end
  end

  defp maybe_execute_level2(state) do
    l1_count = state.levels.level1.iteration_count
    l2_threshold = state.config.level_scheduling.l2_trigger_threshold

    if rem(l1_count, l2_threshold) == 0 and l1_count > 0 do
      Logger.info("Triggering Level 2 after #{l1_count} L1 cycles")
      execute_level_simulation(state, :level2)
    else
      {:ok, state}
    end
  end

  defp maybe_execute_level3(state) do
    l2_count = state.levels.level2.iteration_count
    l3_threshold = state.config.level_scheduling.l3_trigger_threshold

    if rem(l2_count, l3_threshold) == 0 and l2_count > 0 do
      Logger.info("Triggering Level 3 after #{l2_count} L2 cycles")
      execute_level_simulation(state, :level3)
    else
      {:ok, state}
    end
  end

  defp orchestration_summary(state) do
    %{
      global_iteration: state.orchestration.global_iteration,
      global_convergence: state.orchestration.global_convergence,
      level_iterations: %{
        level1: state.levels.level1.iteration_count,
        level2: state.levels.level2.iteration_count,
        level3: state.levels.level3.iteration_count
      },
      level_fitnesses: %{
        level1: state.levels.level1.last_fitness,
        level2: state.levels.level2.last_fitness,
        level3: state.levels.level3.last_fitness
      },
      total_runtime: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      timestamp: DateTime.utc_now()
    }
  end
end
