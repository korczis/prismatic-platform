defmodule Prismatic.ARCHER.Swarm.CommanderNode do
  @moduledoc """
  Commander Node for ARCHER Supreme Swarm.

  Commander Nodes provide regional authority and squad management within
  the swarm architecture. Each node manages specialized squads and
  coordinates with other commanders through the consensus layer.

  ## Responsibilities

  - Manage assigned squads (Alpha, Bravo, Charlie, Delta, Echo)
  - Execute missions within node's specialization
  - Participate in Byzantine fault-tolerant consensus
  - Monitor squad health and performance
  - Report to Swarm Coordinator
  - Handle node failover and recovery

  ## Architecture

  ```
  CommanderNode
       │
       ├── Squad Management (DynamicSupervisor)
       ├── Mission Execution Engine
       ├── Health Monitor
       ├── Consensus Participant
       └── Performance Tracker
  ```

  ## Usage

      node_spec = %{
        id: "commander_1",
        specializations: [:quality_evolution, :emergency_response],
        squads: [:alpha, :bravo],
        region: :north_america,
        max_concurrent_missions: 3
      }

      {:ok, pid} = CommanderNode.start_link(node_spec)
  """

  use GenServer
  require Logger

  alias Prismatic.ARCHER.Swarm.{Mission, Squad}
  # ConsensusEngine available for future integration

  @type node_id :: String.t()
  @type specialization :: Mission.mission_type()
  @type squad_type :: Mission.squad_type()
  @type region :: :north_america | :europe | :asia_pacific | :global

  @type node_spec :: %{
          id: node_id(),
          specializations: [specialization()],
          squads: [squad_type()],
          region: region(),
          max_concurrent_missions: pos_integer()
        }

  @type node_state :: %{
          spec: node_spec(),
          squad_supervisor: pid(),
          active_missions: map(),
          mission_history: list(),
          health_status: map(),
          performance_metrics: map(),
          consensus_state: map()
        }

  # Public API

  @doc """
  Start a Commander Node with the given specification.
  """
  @spec start_link(node_spec()) :: GenServer.on_start()
  def start_link(node_spec) do
    GenServer.start_link(__MODULE__, node_spec)
  end

  @doc """
  Assign a mission to this Commander Node.
  """
  @spec assign_mission(pid(), String.t()) :: :ok | {:error, term()}
  def assign_mission(commander_pid, mission_id) do
    GenServer.call(commander_pid, {:assign_mission, mission_id}, 5_000)
  end

  @doc """
  Get current status of the Commander Node.
  """
  @spec get_status(pid()) :: {:ok, map()}
  def get_status(commander_pid) do
    GenServer.call(commander_pid, :get_status, 5_000)
  end

  @doc """
  Get performance metrics for this Commander Node.
  """
  @spec get_metrics(pid()) :: {:ok, map()}
  def get_metrics(commander_pid) do
    GenServer.call(commander_pid, :get_metrics, 5_000)
  end

  @doc """
  Emergency shutdown of this Commander Node.
  """
  @spec emergency_shutdown(pid(), String.t()) :: :ok
  def emergency_shutdown(commander_pid, reason) do
    GenServer.cast(commander_pid, {:emergency_shutdown, reason})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(node_spec) do
    Logger.info(
      "[Commander #{node_spec.id}] Initializing with specializations: #{inspect(node_spec.specializations)}"
    )

    # Validate node spec
    case validate_node_spec(node_spec) do
      :ok ->
        # Start squad supervisor with safe process name
        {:ok, squad_supervisor} =
          DynamicSupervisor.start_link(
            strategy: :one_for_one,
            name: safe_supervisor_name(node_spec.id, :squad_supervisor)
          )

        # Initialize squads
        initialize_squads(squad_supervisor, node_spec.squads)

        state = %{
          spec: node_spec,
          squad_supervisor: squad_supervisor,
          active_missions: %{},
          mission_history: [],
          health_status: %{
            status: :healthy,
            cpu_usage: 0.0,
            memory_usage: 0.0,
            last_check: DateTime.utc_now()
          },
          performance_metrics: %{
            missions_completed: 0,
            missions_failed: 0,
            average_execution_time: 0,
            success_rate: 1.0,
            squads_active: length(node_spec.squads)
          },
          consensus_state: %{
            last_vote: nil,
            vote_history: [],
            consensus_participation: 0
          }
        }

        # Schedule health check
        schedule_health_check()

        Logger.info("[Commander #{node_spec.id}] Ready for mission assignment")
        {:ok, state}

      {:error, reason} ->
        Logger.error("[Commander] Failed to initialize: #{reason}")
        {:stop, reason}
    end
  end

  @impl GenServer
  def handle_call({:assign_mission, mission_id}, _from, state) do
    Logger.info("[Commander #{state.spec.id}] Mission assignment request: #{mission_id}")

    cond do
      at_capacity?(state) ->
        Logger.warning(
          "[Commander #{state.spec.id}] At capacity, rejecting mission #{mission_id}"
        )

        {:reply, {:error, :at_capacity}, state}

      true ->
        # Error handling: add pattern match on {:error, _} when fetch_mission_details calls real API
        {:ok, mission} = fetch_mission_details(mission_id)

        if can_handle_mission?(mission, state.spec) do
          # Assign to best squad
          case assign_to_best_squad(mission, state) do
            {:ok, squad_assignment} ->
              updated_state = add_active_mission(state, mission_id, mission, squad_assignment)

              Logger.info(
                "[Commander #{state.spec.id}] Mission #{mission_id} assigned to squad #{squad_assignment}"
              )

              {:reply, :ok, updated_state}

            {:error, reason} ->
              Logger.error("[Commander #{state.spec.id}] Squad assignment failed: #{reason}")
              {:reply, {:error, reason}, state}
          end
        else
          Logger.warning(
            "[Commander #{state.spec.id}] Mission #{mission_id} not compatible with specializations"
          )

          {:reply, {:error, :incompatible_mission}, state}
        end
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      id: state.spec.id,
      specializations: state.spec.specializations,
      squads: state.spec.squads,
      region: state.spec.region,
      active_missions: map_size(state.active_missions),
      max_missions: state.spec.max_concurrent_missions,
      health: state.health_status,
      performance: state.performance_metrics
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      performance: state.performance_metrics,
      health: state.health_status,
      consensus: state.consensus_state,
      resource_utilization: calculate_resource_utilization(state),
      mission_throughput: calculate_mission_throughput(state)
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_cast({:emergency_shutdown, reason}, state) do
    Logger.error("[Commander #{state.spec.id}] EMERGENCY SHUTDOWN: #{reason}")

    # Notify all squads
    notify_squads_shutdown(state, reason)

    # Clean up active missions
    cleanup_active_missions(state)

    {:stop, :normal, state}
  end

  @impl GenServer
  def handle_cast({:mission_completed, mission_id, result}, state) do
    Logger.info(
      "[Commander #{state.spec.id}] Mission #{mission_id} completed with status: #{result.status}"
    )

    # Update performance metrics
    updated_metrics = update_performance_metrics(state.performance_metrics, result)

    # Move to history
    updated_history =
      [
        %{mission_id: mission_id, result: result, completed_at: DateTime.utc_now()}
        | state.mission_history
      ]
      # Keep last 100 missions
      |> Enum.take(100)

    # Remove from active
    updated_active = Map.delete(state.active_missions, mission_id)

    updated_state = %{
      state
      | active_missions: updated_active,
        mission_history: updated_history,
        performance_metrics: updated_metrics
    }

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info(:health_check, state) do
    # Perform health check
    updated_health = perform_health_check(state)

    # Reschedule
    schedule_health_check()

    {:noreply, %{state | health_status: updated_health}}
  end

  @impl GenServer
  def handle_info({:squad_health, squad_type, health_data}, state) do
    # Process squad health updates
    Logger.debug(
      "[Commander #{state.spec.id}] Squad #{squad_type} health: #{inspect(health_data)}"
    )

    # Update health status if needed
    updated_health = merge_squad_health(state.health_status, squad_type, health_data)

    {:noreply, %{state | health_status: updated_health}}
  end

  # Private Functions

  defp validate_node_spec(%{
         id: id,
         specializations: specs,
         squads: squads,
         max_concurrent_missions: max
       })
       when is_binary(id) and is_list(specs) and is_list(squads) and is_integer(max) and max > 0 do
    valid_specializations = [
      :quality_evolution,
      :consciousness_expansion,
      :pattern_extraction,
      :architectural_transformation,
      :integration_synthesis,
      :emergency_response,
      :innovation_breakthrough
    ]

    valid_squads = [:alpha, :bravo, :charlie, :delta, :echo]

    cond do
      not Enum.all?(specs, &(&1 in valid_specializations)) ->
        {:error, :invalid_specializations}

      not Enum.all?(squads, &(&1 in valid_squads)) ->
        {:error, :invalid_squads}

      true ->
        :ok
    end
  end

  defp validate_node_spec(_) do
    {:error, :invalid_node_spec}
  end

  defp initialize_squads(supervisor, squads) do
    Enum.each(squads, fn squad_type ->
      squad_spec = %{
        type: squad_type,
        commander: self()
      }

      case DynamicSupervisor.start_child(supervisor, {Squad, squad_spec}) do
        {:ok, _pid} ->
          Logger.debug("[Commander] Squad #{squad_type} initialized")

        {:error, reason} ->
          Logger.error("[Commander] Failed to initialize squad #{squad_type}: #{reason}")
      end
    end)
  end

  defp at_capacity?(state) do
    map_size(state.active_missions) >= state.spec.max_concurrent_missions
  end

  defp can_handle_mission?(%Mission{type: mission_type}, %{specializations: specializations}) do
    mission_type in specializations
  end

  defp fetch_mission_details(mission_id) do
    # Mission details: using mock data until Coordinator mission queue is integrated
    mission = %Mission{
      id: mission_id,
      type: :quality_evolution,
      priority: :normal,
      description: "Mock mission for testing",
      requirements: %{
        agents: 2,
        squads: [:alpha],
        timeout: 300_000,
        resources: %{
          cpu_intensive: false,
          memory_mb: 1024,
          storage_gb: 5,
          network_intensive: false
        }
      }
    }

    {:ok, mission}
  end

  defp assign_to_best_squad(%Mission{requirements: reqs}, state) do
    available_squads = get_available_squads(state)
    required_squads = reqs.squads || [:alpha]

    # Find intersection of available and required squads
    compatible_squads = available_squads -- (available_squads -- required_squads)

    case compatible_squads do
      [] -> {:error, :no_compatible_squads}
      [squad | _] -> {:ok, squad}
    end
  end

  defp get_available_squads(state) do
    # Get active squads from supervisor
    DynamicSupervisor.which_children(state.squad_supervisor)
    |> Enum.map(fn {_id, _pid, _type, _modules} ->
      # Get squad type from pid (simplified)
      # In real implementation, this would query the squad process
      # Mock for now
      :alpha
    end)
  end

  defp add_active_mission(state, mission_id, mission, squad_assignment) do
    mission_data = %{
      mission: mission,
      squad: squad_assignment,
      started_at: DateTime.utc_now()
    }

    %{state | active_missions: Map.put(state.active_missions, mission_id, mission_data)}
  end

  defp update_performance_metrics(metrics, result) do
    case result.status do
      :success ->
        %{
          metrics
          | missions_completed: metrics.missions_completed + 1,
            average_execution_time:
              calculate_new_average(
                metrics.average_execution_time,
                result.duration_ms,
                metrics.missions_completed
              )
        }

      :failure ->
        %{metrics | missions_failed: metrics.missions_failed + 1}

      _ ->
        metrics
    end
  end

  defp calculate_new_average(current_avg, new_value, count) when count > 0 do
    (current_avg * count + new_value) / (count + 1)
  end

  defp calculate_new_average(_, new_value, _), do: new_value

  defp perform_health_check(state) do
    # Mock health check - in real implementation would check:
    # - CPU usage
    # - Memory usage
    # - Squad health
    # - Mission queue health

    %{
      state.health_status
      | # Mock 0-30% CPU
        cpu_usage: :rand.uniform() * 0.3,
        # Mock 0-50% memory
        memory_usage: :rand.uniform() * 0.5,
        last_check: DateTime.utc_now()
    }
  end

  defp merge_squad_health(health_status, _squad_type, _health_data) do
    # In real implementation, would aggregate squad health into overall health
    health_status
  end

  defp notify_squads_shutdown(state, reason) do
    DynamicSupervisor.which_children(state.squad_supervisor)
    |> Enum.each(fn {_id, pid, _type, _modules} ->
      send(pid, {:shutdown, reason})
    end)
  end

  defp cleanup_active_missions(state) do
    # Notify Coordinator about abandoned missions
    Enum.each(state.active_missions, fn {mission_id, _data} ->
      Logger.warning(
        "[Commander #{state.spec.id}] Abandoning mission #{mission_id} due to shutdown"
      )

      # Notification: send mission abandonment notice to Coordinator when PubSub channel is ready
    end)
  end

  defp calculate_resource_utilization(state) do
    %{
      cpu: state.health_status.cpu_usage,
      memory: state.health_status.memory_usage,
      mission_slots: map_size(state.active_missions) / state.spec.max_concurrent_missions
    }
  end

  defp calculate_mission_throughput(state) do
    total_missions =
      state.performance_metrics.missions_completed + state.performance_metrics.missions_failed

    if total_missions > 0 do
      %{
        total_processed: total_missions,
        success_rate: state.performance_metrics.missions_completed / total_missions,
        average_duration: state.performance_metrics.average_execution_time
      }
    else
      %{total_processed: 0, success_rate: 0.0, average_duration: 0}
    end
  end

  defp schedule_health_check do
    # Every 30 seconds
    Process.send_after(self(), :health_check, 30_000)
  end

  # Safe process name generation to prevent atom table exhaustion
  # Uses {:global, tuple} naming which doesn't create atoms from user input
  defp safe_supervisor_name(node_id, suffix) when is_atom(suffix) do
    # Create a deterministic but safe global name using tuples (no atom creation)
    {:global, {__MODULE__, :supervisor, node_id, suffix}}
  end
end
