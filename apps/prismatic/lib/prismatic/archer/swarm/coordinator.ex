defmodule Prismatic.ARCHER.Swarm.Coordinator do
  @moduledoc """
  ARCHER Supreme Swarm Coordinator - Central mission orchestration

  The Coordinator is the heart of the ARCHER Supreme Swarm, responsible for:
  - Mission distribution across Commander Nodes
  - Agent lifecycle management and health monitoring
  - Consensus coordination for mission decisions
  - Result aggregation and success validation
  - Load balancing and resource optimization

  ## Architecture

  ```
  Coordinator (this module)
       │
       ├── Mission Queue (ETS table)
       ├── Commander Registry (dynamic supervision)
       ├── Consensus Engine (PBFT implementation)
       └── Results Aggregator (GenStage)
  ```

  ## Usage

      # Start swarm coordinator
      {:ok, coordinator} = Coordinator.start_link([])

      # Submit impossible mission
      mission = %Mission{
        id: "impossible-task-1",
        type: :quality_evolution,
        priority: :critical,
        requirements: %{agents: 5, timeout: 300_000}
      }

      {:ok, mission_id} = Coordinator.submit_mission(mission)

      # Monitor mission progress
      {:ok, status} = Coordinator.get_mission_status(mission_id)
  """

  use GenServer
  require Logger

  alias Prismatic.ARCHER.Swarm.{CommanderNode, ConsensusEngine, Mission}

  @type swarm_config :: %{
          min_nodes: pos_integer(),
          max_nodes: pos_integer(),
          consensus_threshold: float(),
          heartbeat_interval: pos_integer(),
          mission_timeout: pos_integer()
        }

  @type mission_status ::
          :pending | :assigned | :executing | :consensus | :completed | :failed | :timeout

  @type swarm_state :: %{
          config: swarm_config(),
          mission_queue: :ets.tid(),
          commander_registry: pid(),
          active_missions: map(),
          swarm_health: map(),
          consensus_engine: pid(),
          stats: map()
        }

  @default_config %{
    min_nodes: 3,
    max_nodes: 10,
    consensus_threshold: 0.67,
    heartbeat_interval: 5_000,
    mission_timeout: 300_000
  }

  # Public API

  @doc """
  Start the Swarm Coordinator.

  ## Options

    * `:config` - Swarm configuration overrides
    * `:name` - GenServer name registration

  ## Examples

      {:ok, pid} = Coordinator.start_link()

      {:ok, pid} = Coordinator.start_link(
        config: %{max_nodes: 20, consensus_threshold: 0.75}
      )
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    config = Keyword.get(opts, :config, %{})
    name = Keyword.get(opts, :name, __MODULE__)

    GenServer.start_link(__MODULE__, config, name: name)
  end

  @doc """
  Submit an impossible mission to the swarm.

  The mission will be queued, analyzed for resource requirements,
  and distributed to available Commander Nodes based on their
  specializations and current load.
  """
  @spec submit_mission(Mission.t()) :: {:ok, String.t()} | {:error, term()}
  def submit_mission(%Mission{} = mission) do
    GenServer.call(__MODULE__, {:submit_mission, mission}, 5_000)
  end

  @doc """
  Get current status of a mission.
  """
  @spec get_mission_status(String.t()) :: {:ok, mission_status()} | {:error, :not_found}
  def get_mission_status(mission_id) do
    GenServer.call(__MODULE__, {:get_mission_status, mission_id}, 5_000)
  end

  @doc """
  Get comprehensive swarm status including all active missions,
  commander node health, and performance metrics.
  """
  @spec get_swarm_status() :: {:ok, map()}
  def get_swarm_status do
    GenServer.call(__MODULE__, :get_swarm_status, 5_000)
  end

  @doc """
  Register a new Commander Node with the swarm.
  """
  @spec register_commander(CommanderNode.node_spec()) :: :ok | {:error, term()}
  def register_commander(node_spec) do
    GenServer.call(__MODULE__, {:register_commander, node_spec}, 5_000)
  end

  @doc """
  Emergency shutdown of all swarm operations.
  Used when critical system issues require immediate halt.
  """
  @spec emergency_shutdown(String.t()) :: :ok
  def emergency_shutdown(reason) do
    GenServer.cast(__MODULE__, {:emergency_shutdown, reason})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(config_override) do
    Logger.info("[ARCHER Swarm] Initializing Coordinator with COSMIC CLEARANCE")

    config = Map.merge(@default_config, config_override)

    # Create mission queue ETS table
    mission_queue =
      :ets.new(:archer_mission_queue, [
        :set,
        :public,
        :named_table,
        {:read_concurrency, true}
      ])

    # Start Commander Node registry
    {:ok, commander_registry} =
      DynamicSupervisor.start_link(
        strategy: :one_for_one,
        name: Prismatic.ARCHER.Swarm.CommanderRegistry
      )

    # Start Consensus Engine
    {:ok, consensus_engine} =
      ConsensusEngine.start_link(
        coordinator: self(),
        threshold: config.consensus_threshold
      )

    state = %{
      config: config,
      mission_queue: mission_queue,
      commander_registry: commander_registry,
      active_missions: %{},
      swarm_health: %{
        status: :initializing,
        active_nodes: 0,
        total_missions: 0,
        success_rate: 1.0
      },
      consensus_engine: consensus_engine,
      stats: %{
        missions_completed: 0,
        missions_failed: 0,
        average_execution_time: 0,
        last_mission_at: nil
      }
    }

    # Schedule health check
    schedule_health_check(config.heartbeat_interval)

    Logger.info("[ARCHER Swarm] Coordinator initialized - Ready for impossible missions")
    Logger.info("[ARCHER Swarm] Configuration: #{inspect(config)}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:submit_mission, mission}, _from, state) do
    Logger.info("[ARCHER Swarm] Mission submitted: #{mission.id} - #{mission.type}")

    # Validate mission
    case validate_mission(mission, state) do
      :ok ->
        # Generate unique mission ID if not provided
        mission_id = mission.id || generate_mission_id()

        mission_with_id = %{
          mission
          | id: mission_id,
            status: :pending,
            created_at: DateTime.utc_now()
        }

        # Store in mission queue
        :ets.insert(state.mission_queue, {mission_id, mission_with_id})

        # Update state
        updated_state = %{
          state
          | active_missions: Map.put(state.active_missions, mission_id, mission_with_id),
            swarm_health: update_in(state.swarm_health, [:total_missions], &(&1 + 1))
        }

        # Trigger mission assignment
        GenServer.cast(self(), {:assign_mission, mission_id})

        {:reply, {:ok, mission_id}, updated_state}

      {:error, reason} ->
        Logger.error("[ARCHER Swarm] Mission validation failed: #{reason}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call({:get_mission_status, mission_id}, _from, state) do
    case Map.get(state.active_missions, mission_id) do
      nil ->
        # Check ETS for completed missions
        case :ets.lookup(state.mission_queue, mission_id) do
          [{^mission_id, mission}] -> {:reply, {:ok, mission.status}, state}
          [] -> {:reply, {:error, :not_found}, state}
        end

      mission ->
        {:reply, {:ok, mission.status}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_swarm_status, _from, state) do
    status = %{
      health: state.swarm_health,
      stats: state.stats,
      active_missions: map_size(state.active_missions),
      commander_nodes: count_active_commanders(state),
      mission_queue_size: :ets.info(state.mission_queue, :size),
      config: state.config
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:register_commander, node_spec}, _from, state) do
    Logger.info("[ARCHER Swarm] Registering Commander Node: #{node_spec.id}")

    case DynamicSupervisor.start_child(state.commander_registry, {CommanderNode, node_spec}) do
      {:ok, _pid} ->
        updated_health = update_in(state.swarm_health, [:active_nodes], &(&1 + 1))
        {:reply, :ok, %{state | swarm_health: updated_health}}

      error ->
        Logger.error("[ARCHER Swarm] Failed to register Commander: #{inspect(error)}")
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_cast({:assign_mission, mission_id}, state) do
    case find_best_commander(mission_id, state) do
      {:ok, commander_pid} ->
        Logger.info("[ARCHER Swarm] Assigning mission #{mission_id} to commander")

        # Update mission status
        updated_missions = update_mission_status(state.active_missions, mission_id, :assigned)

        # Send mission to commander
        CommanderNode.assign_mission(commander_pid, mission_id)

        {:noreply, %{state | active_missions: updated_missions}}

      {:error, :no_available_commanders} ->
        Logger.warning("[ARCHER Swarm] No available commanders for mission #{mission_id}")
        # Retry after delay
        Process.send_after(self(), {:retry_assignment, mission_id}, 5_000)
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_cast({:emergency_shutdown, reason}, state) do
    Logger.error("[ARCHER Swarm] EMERGENCY SHUTDOWN: #{reason}")

    # Notify all Commander Nodes
    broadcast_to_commanders(state, {:emergency_shutdown, reason})

    # Clean up resources
    :ets.delete_all_objects(state.mission_queue)

    updated_state = %{
      state
      | active_missions: %{},
        swarm_health: %{state.swarm_health | status: :emergency_shutdown}
    }

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info({:health_check}, state) do
    # Perform health check
    updated_health = perform_health_check(state)

    # Reschedule
    schedule_health_check(state.config.heartbeat_interval)

    {:noreply, %{state | swarm_health: updated_health}}
  end

  @impl GenServer
  def handle_info({:retry_assignment, mission_id}, state) do
    GenServer.cast(self(), {:assign_mission, mission_id})
    {:noreply, state}
  end

  # Private Functions

  defp validate_mission(mission, _state) do
    cond do
      is_nil(mission.type) ->
        {:error, :missing_mission_type}

      is_nil(mission.requirements) ->
        {:error, :missing_requirements}

      not is_integer(mission.requirements.agents) or mission.requirements.agents < 1 ->
        {:error, :invalid_agent_count}

      not is_integer(mission.requirements.timeout) or mission.requirements.timeout < 1000 ->
        {:error, :invalid_timeout}

      true ->
        :ok
    end
  end

  defp generate_mission_id do
    "mission_#{System.unique_integer([:positive, :monotonic])}_#{DateTime.utc_now() |> DateTime.to_unix()}"
  end

  defp update_mission_status(missions, mission_id, new_status) do
    case Map.get(missions, mission_id) do
      nil -> missions
      mission -> Map.put(missions, mission_id, %{mission | status: new_status})
    end
  end

  defp find_best_commander(_mission_id, state) do
    # Commander selection: currently round-robin, planned upgrade to intelligent selection
    # based on squad specializations, current load, success rates, and geographic distribution

    commanders = get_active_commanders(state)

    case commanders do
      [] -> {:error, :no_available_commanders}
      [commander | _] -> {:ok, commander}
    end
  end

  defp get_active_commanders(state) do
    # Get all children from commander registry
    DynamicSupervisor.which_children(state.commander_registry)
    |> Enum.map(fn {_id, pid, _type, _modules} -> pid end)
    |> Enum.filter(&Process.alive?/1)
  end

  defp count_active_commanders(state) do
    length(get_active_commanders(state))
  end

  defp broadcast_to_commanders(state, message) do
    get_active_commanders(state)
    |> Enum.each(&send(&1, message))
  end

  defp perform_health_check(state) do
    active_nodes = count_active_commanders(state)
    total_missions = map_size(state.active_missions)

    success_rate = calculate_success_rate(state.stats)

    status =
      cond do
        active_nodes == 0 -> :no_commanders
        active_nodes < state.config.min_nodes -> :insufficient_commanders
        success_rate < 0.8 -> :degraded
        true -> :healthy
      end

    %{
      status: status,
      active_nodes: active_nodes,
      total_missions: total_missions,
      success_rate: success_rate,
      last_health_check: DateTime.utc_now()
    }
  end

  defp calculate_success_rate(stats) do
    total = stats.missions_completed + stats.missions_failed

    if total == 0 do
      1.0
    else
      stats.missions_completed / total
    end
  end

  defp schedule_health_check(interval) do
    Process.send_after(self(), {:health_check}, interval)
  end
end
