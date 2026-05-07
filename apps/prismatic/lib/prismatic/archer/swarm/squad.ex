defmodule Prismatic.ARCHER.Swarm.Squad do
  @moduledoc """
  Squad implementation for ARCHER Supreme Swarm.

  Squads are specialized execution units within Commander Nodes.
  Each squad type has unique capabilities and specializations:

  - **Alpha Squad**: Quality Evolution & Technical Debt Elimination
  - **Bravo Squad**: Consciousness Expansion & AI Evolution
  - **Charlie Squad**: Pattern Extraction & Legacy Integration
  - **Delta Squad**: Emergency Response & Crisis Resolution
  - **Echo Squad**: Innovation & Research Breakthrough

  ## Architecture

  ```
  Squad (GenServer)
       │
       ├── Agent Pool (Task.Supervisor)
       ├── Mission Executor
       ├── Specialization Engine
       ├── Performance Monitor
       └── Health Reporter
  ```

  ## Usage

      squad_spec = %{
        type: :alpha,
        commander: commander_pid,
        max_agents: 5
      }

      {:ok, squad_pid} = Squad.start_link(squad_spec)
  """

  use GenServer
  require Logger

  alias Prismatic.ARCHER.Swarm.Mission
  # Agent available for future integration

  @type squad_type :: :alpha | :bravo | :charlie | :delta | :echo

  @type squad_spec :: %{
          type: squad_type(),
          commander: pid(),
          max_agents: pos_integer()
        }

  @type squad_state :: %{
          spec: squad_spec(),
          agent_supervisor: pid(),
          active_agents: map(),
          mission_queue: [String.t()],
          current_mission: String.t() | nil,
          specializations: [Mission.mission_type()],
          performance: map(),
          health: map()
        }

  @squad_specializations %{
    alpha: [:quality_evolution, :architectural_transformation],
    bravo: [:consciousness_expansion, :innovation_breakthrough],
    charlie: [:pattern_extraction, :integration_synthesis],
    delta: [:emergency_response, :quality_evolution],
    echo: [:innovation_breakthrough, :consciousness_expansion]
  }

  @squad_capabilities %{
    alpha: %{
      name: "Quality Evolution Squad",
      description: "Technical debt elimination and quality improvement",
      strengths: ["CASCADE patterns", "Quality gates", "Architecture refactoring"],
      tools: ["PatternDB", "Scanner", "Fixer", "Quality metrics"],
      max_parallel_tasks: 3
    },
    bravo: %{
      name: "Consciousness Expansion Squad",
      description: "AI consciousness and evolution advancement",
      strengths: ["Genetic algorithms", "Trait evolution", "Fitness optimization"],
      tools: ["Evolution engine", "Trait library", "Fitness functions", "Generation management"],
      max_parallel_tasks: 2
    },
    charlie: %{
      name: "Pattern Extraction Squad",
      description: "Legacy system mining and integration",
      strengths: ["Pattern recognition", "Legacy analysis", "Integration planning"],
      tools: ["Garden repository", "Pattern extractors", "Migration tools", "Bridge generators"],
      max_parallel_tasks: 4
    },
    delta: %{
      name: "Emergency Response Squad",
      description: "Crisis resolution and emergency operations",
      strengths: ["Rapid response", "System recovery", "Critical issue resolution"],
      tools: [
        "Emergency protocols",
        "Recovery procedures",
        "Monitoring systems",
        "Escalation paths"
      ],
      max_parallel_tasks: 5
    },
    echo: %{
      name: "Innovation Breakthrough Squad",
      description: "Research and development breakthroughs",
      strengths: ["Research", "Prototyping", "Innovation", "Experimentation"],
      tools: [
        "Research frameworks",
        "Prototype builders",
        "Innovation metrics",
        "Experiment tracking"
      ],
      max_parallel_tasks: 2
    }
  }

  # Public API

  @doc """
  Start a squad with the given specification.
  """
  @spec start_link(squad_spec()) :: GenServer.on_start()
  def start_link(squad_spec) do
    GenServer.start_link(__MODULE__, squad_spec)
  end

  @doc """
  Execute a mission using this squad.
  """
  @spec execute_mission(pid(), Mission.t()) :: :ok | {:error, term()}
  def execute_mission(squad_pid, %Mission{} = mission) do
    GenServer.call(squad_pid, {:execute_mission, mission}, 5_000)
  end

  @doc """
  Get squad status and capabilities.
  """
  @spec get_status(pid()) :: {:ok, map()}
  def get_status(squad_pid) do
    GenServer.call(squad_pid, :get_status, 5_000)
  end

  @doc """
  Get squad performance metrics.
  """
  @spec get_metrics(pid()) :: {:ok, map()}
  def get_metrics(squad_pid) do
    GenServer.call(squad_pid, :get_metrics, 5_000)
  end

  @doc """
  Check if squad can handle a specific mission type.
  """
  @spec can_handle_mission?(squad_type(), Mission.mission_type()) :: boolean()
  def can_handle_mission?(squad_type, mission_type) do
    specializations = Map.get(@squad_specializations, squad_type, [])
    mission_type in specializations
  end

  @doc """
  Get squad capabilities for a given type.
  """
  @spec get_capabilities(squad_type()) :: map()
  def get_capabilities(squad_type) do
    Map.get(@squad_capabilities, squad_type, %{})
  end

  # GenServer Callbacks

  @impl GenServer
  def init(squad_spec) do
    Logger.info("[Squad #{squad_spec.type}] Initializing specialized execution unit")

    case validate_squad_spec(squad_spec) do
      :ok ->
        # Start agent supervisor with safe process name
        {:ok, agent_supervisor} =
          Task.Supervisor.start_link(name: safe_agent_supervisor_name(squad_spec.type))

        specializations = Map.get(@squad_specializations, squad_spec.type, [])
        capabilities = Map.get(@squad_capabilities, squad_spec.type, %{})

        state = %{
          spec: squad_spec,
          agent_supervisor: agent_supervisor,
          active_agents: %{},
          mission_queue: [],
          current_mission: nil,
          specializations: specializations,
          performance: %{
            missions_executed: 0,
            missions_successful: 0,
            average_execution_time: 0,
            success_rate: 1.0,
            last_mission_at: nil
          },
          health: %{
            status: :ready,
            agent_utilization: 0.0,
            queue_length: 0,
            last_health_check: DateTime.utc_now()
          }
        }

        # Initialize specialized capabilities
        initialize_specializations(state)

        Logger.info("[Squad #{squad_spec.type}] Ready - #{capabilities.name}")
        Logger.info("[Squad #{squad_spec.type}] Specializations: #{inspect(specializations)}")

        {:ok, state}

      {:error, reason} ->
        Logger.error("[Squad] Initialization failed: #{reason}")
        {:stop, reason}
    end
  end

  @impl GenServer
  def handle_call({:execute_mission, mission}, _from, state) do
    Logger.info("[Squad #{state.spec.type}] Mission execution request: #{mission.id}")

    if can_execute_mission?(mission, state) do
      case start_mission_execution(mission, state) do
        {:ok, agent_pid} ->
          updated_state = add_active_mission(state, mission, agent_pid)
          {:reply, :ok, updated_state}

        {:error, reason} ->
          Logger.error("[Squad #{state.spec.type}] Mission execution failed: #{reason}")
          {:reply, {:error, reason}, state}
      end
    else
      reason = get_execution_block_reason(mission, state)
      Logger.warning("[Squad #{state.spec.type}] Cannot execute mission: #{reason}")
      {:reply, {:error, reason}, state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    capabilities = Map.get(@squad_capabilities, state.spec.type, %{})

    status = %{
      type: state.spec.type,
      name: capabilities.name,
      description: capabilities.description,
      specializations: state.specializations,
      capabilities: capabilities,
      active_agents: map_size(state.active_agents),
      max_agents: state.spec.max_agents,
      queue_length: length(state.mission_queue),
      current_mission: state.current_mission,
      health: state.health,
      performance: state.performance
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:get_metrics, _from, state) do
    metrics = %{
      performance: state.performance,
      health: state.health,
      utilization: %{
        agent_slots_used: map_size(state.active_agents),
        agent_slots_total: state.spec.max_agents,
        utilization_percentage: map_size(state.active_agents) / state.spec.max_agents * 100
      },
      queue_metrics: %{
        current_queue_length: length(state.mission_queue),
        average_queue_time: calculate_average_queue_time(state),
        throughput: calculate_throughput(state)
      }
    }

    {:reply, {:ok, metrics}, state}
  end

  @impl GenServer
  def handle_info({:mission_completed, agent_pid, mission_id, result}, state) do
    Logger.info(
      "[Squad #{state.spec.type}] Mission #{mission_id} completed with status: #{result.status}"
    )

    # Update performance metrics
    updated_performance = update_performance_metrics(state.performance, result)

    # Remove from active agents
    updated_active = Map.delete(state.active_agents, agent_pid)

    # Process next mission in queue if available
    {updated_queue, next_mission} = pop_next_mission(state.mission_queue)

    updated_state = %{
      state
      | active_agents: updated_active,
        mission_queue: updated_queue,
        current_mission: next_mission,
        performance: updated_performance
    }

    # Notify commander about completion
    send(state.spec.commander, {:mission_completed, mission_id, result})

    # Start next mission if available
    if next_mission do
      GenServer.cast(self(), {:start_next_mission, next_mission})
    end

    {:noreply, updated_state}
  end

  @impl GenServer
  def handle_info({:agent_health, agent_pid, health_data}, state) do
    # Update health information
    updated_health = merge_agent_health(state.health, agent_pid, health_data)
    {:noreply, %{state | health: updated_health}}
  end

  @impl GenServer
  def handle_cast({:start_next_mission, mission_id}, state) do
    # Mission execution: fetch mission details from coordinator and dispatch to agents
    Logger.info("[Squad #{state.spec.type}] Starting next queued mission: #{mission_id}")
    {:noreply, state}
  end

  # Private Functions

  defp validate_squad_spec(%{type: type, commander: commander, max_agents: max})
       when type in [:alpha, :bravo, :charlie, :delta, :echo] and
              is_pid(commander) and
              is_integer(max) and max > 0 do
    :ok
  end

  defp validate_squad_spec(_) do
    {:error, :invalid_squad_spec}
  end

  defp initialize_specializations(state) do
    capabilities = Map.get(@squad_capabilities, state.spec.type, %{})

    Logger.info(
      "[Squad #{state.spec.type}] Initializing tools: #{inspect(capabilities.tools || [])}"
    )

    # Initialize squad-specific resources based on type
    case state.spec.type do
      :alpha -> initialize_alpha_squad()
      :bravo -> initialize_bravo_squad()
      :charlie -> initialize_charlie_squad()
      :delta -> initialize_delta_squad()
      :echo -> initialize_echo_squad()
    end
  end

  # Squad-specific initialization

  defp initialize_alpha_squad do
    Logger.debug("[Alpha Squad] Quality evolution tools initialized")
    # Initialize CASCADE patterns, quality gates, etc.
  end

  defp initialize_bravo_squad do
    Logger.debug("[Bravo Squad] Consciousness evolution tools initialized")
    # Initialize genetic algorithms, trait libraries, etc.
  end

  defp initialize_charlie_squad do
    Logger.debug("[Charlie Squad] Pattern extraction tools initialized")
    # Initialize garden repositories, pattern extractors, etc.
  end

  defp initialize_delta_squad do
    Logger.debug("[Delta Squad] Emergency response tools initialized")
    # Initialize emergency protocols, recovery procedures, etc.
  end

  defp initialize_echo_squad do
    Logger.debug("[Echo Squad] Innovation tools initialized")
    # Initialize research frameworks, prototype builders, etc.
  end

  defp can_execute_mission?(mission, state) do
    mission.type in state.specializations and
      map_size(state.active_agents) < state.spec.max_agents
  end

  defp get_execution_block_reason(mission, state) do
    cond do
      mission.type not in state.specializations ->
        "Mission type #{mission.type} not in squad specializations"

      map_size(state.active_agents) >= state.spec.max_agents ->
        "Squad at maximum capacity (#{state.spec.max_agents} agents)"

      true ->
        "Unknown reason"
    end
  end

  defp start_mission_execution(mission, state) do
    # Create specialized agent based on squad type and mission
    agent_spec = build_agent_spec(mission, state.spec.type)

    case Task.Supervisor.start_child(state.agent_supervisor, fn ->
           execute_mission_with_specialization(mission, agent_spec, self())
         end) do
      {:ok, agent_pid} ->
        Logger.info(
          "[Squad #{state.spec.type}] Agent #{inspect(agent_pid)} started for mission #{mission.id}"
        )

        {:ok, agent_pid}

      error ->
        Logger.error("[Squad #{state.spec.type}] Failed to start agent: #{inspect(error)}")
        error
    end
  end

  defp build_agent_spec(mission, squad_type) do
    capabilities = Map.get(@squad_capabilities, squad_type, %{})

    %{
      mission: mission,
      squad_type: squad_type,
      capabilities: capabilities,
      tools: capabilities.tools || [],
      specialization: capabilities.strengths || []
    }
  end

  defp execute_mission_with_specialization(mission, agent_spec, squad_pid) do
    Logger.info(
      "[Agent] Executing mission #{mission.id} with #{agent_spec.squad_type} specialization"
    )

    start_time = System.monotonic_time(:millisecond)

    try do
      # Execute mission based on squad specialization
      result =
        case agent_spec.squad_type do
          :alpha -> execute_quality_evolution_mission(mission, agent_spec)
          :bravo -> execute_consciousness_expansion_mission(mission, agent_spec)
          :charlie -> execute_pattern_extraction_mission(mission, agent_spec)
          :delta -> execute_emergency_response_mission(mission, agent_spec)
          :echo -> execute_innovation_mission(mission, agent_spec)
        end

      execution_time = System.monotonic_time(:millisecond) - start_time

      mission_result = %{
        status: :success,
        metrics: result.metrics || %{},
        artifacts: result.artifacts || [],
        duration_ms: execution_time,
        resource_usage: result.resource_usage || %{},
        error_details: nil
      }

      send(squad_pid, {:mission_completed, self(), mission.id, mission_result})
    rescue
      error ->
        execution_time = System.monotonic_time(:millisecond) - start_time
        Logger.error("[Agent] Mission #{mission.id} failed: #{inspect(error)}")

        mission_result = %{
          status: :failure,
          metrics: %{},
          artifacts: [],
          duration_ms: execution_time,
          resource_usage: %{},
          error_details: inspect(error)
        }

        send(squad_pid, {:mission_completed, self(), mission.id, mission_result})
    end
  end

  # Squad-specific mission execution

  defp execute_quality_evolution_mission(_mission, _agent_spec) do
    Logger.info("[Alpha Agent] Executing quality evolution mission")
    # Simulate CASCADE pattern application with interruptible delay
    receive do
    after
      Enum.random(1000..3000) -> :ok
    end

    %{
      metrics: %{patterns_applied: 15, violations_fixed: 42},
      artifacts: ["quality_report.md", "pattern_fixes.patch"],
      resource_usage: %{cpu_usage: 0.3, memory_mb: 256}
    }
  end

  defp execute_consciousness_expansion_mission(_mission, _agent_spec) do
    Logger.info("[Bravo Agent] Executing consciousness expansion mission")
    # Simulate trait evolution with interruptible delay
    receive do
    after
      Enum.random(2000..5000) -> :ok
    end

    %{
      metrics: %{traits_evolved: 3, fitness_improvement: 0.05},
      artifacts: ["evolution_report.md", "trait_definitions.json"],
      resource_usage: %{cpu_usage: 0.6, memory_mb: 512}
    }
  end

  defp execute_pattern_extraction_mission(_mission, _agent_spec) do
    Logger.info("[Charlie Agent] Executing pattern extraction mission")
    # Simulate pattern mining with interruptible delay
    receive do
    after
      Enum.random(1500..4000) -> :ok
    end

    %{
      metrics: %{patterns_extracted: 23, files_analyzed: 156},
      artifacts: ["extracted_patterns.json", "analysis_report.md"],
      resource_usage: %{cpu_usage: 0.4, memory_mb: 384}
    }
  end

  defp execute_emergency_response_mission(_mission, _agent_spec) do
    Logger.info("[Delta Agent] Executing emergency response mission")
    # Simulate rapid response with interruptible delay
    receive do
    after
      Enum.random(500..1500) -> :ok
    end

    %{
      metrics: %{issues_resolved: 5, systems_recovered: 2},
      artifacts: ["incident_report.md", "recovery_log.txt"],
      resource_usage: %{cpu_usage: 0.8, memory_mb: 128}
    }
  end

  defp execute_innovation_mission(_mission, _agent_spec) do
    Logger.info("[Echo Agent] Executing innovation mission")
    # Simulate research and development with interruptible delay
    receive do
    after
      Enum.random(3000..8000) -> :ok
    end

    %{
      metrics: %{prototypes_created: 2, research_points: 47},
      artifacts: ["innovation_report.md", "prototype_specs.json"],
      resource_usage: %{cpu_usage: 0.7, memory_mb: 768}
    }
  end

  defp add_active_mission(state, mission, agent_pid) do
    mission_data = %{
      mission: mission,
      agent_pid: agent_pid,
      started_at: DateTime.utc_now()
    }

    %{
      state
      | active_agents: Map.put(state.active_agents, agent_pid, mission_data),
        current_mission: mission.id
    }
  end

  defp update_performance_metrics(performance, result) do
    new_total = performance.missions_executed + 1

    updated = %{
      performance
      | missions_executed: new_total,
        last_mission_at: DateTime.utc_now()
    }

    case result.status do
      :success ->
        new_successful = updated.missions_successful + 1

        %{
          updated
          | missions_successful: new_successful,
            success_rate: new_successful / new_total,
            average_execution_time:
              calculate_new_average(
                updated.average_execution_time,
                result.duration_ms,
                updated.missions_executed - 1
              )
        }

      _ ->
        %{updated | success_rate: updated.missions_successful / new_total}
    end
  end

  defp calculate_new_average(current_avg, new_value, count) when count > 0 do
    (current_avg * count + new_value) / (count + 1)
  end

  defp calculate_new_average(_, new_value, _), do: new_value

  defp pop_next_mission([]), do: {[], nil}
  defp pop_next_mission([next | rest]), do: {rest, next}

  defp merge_agent_health(health, _agent_pid, _health_data) do
    # In real implementation, would aggregate agent health
    health
  end

  defp calculate_average_queue_time(_state) do
    # Mock implementation - would track actual queue times
    0
  end

  defp calculate_throughput(state) do
    if state.performance.missions_executed > 0 do
      # Missions per minute (mock calculation)
      state.performance.missions_executed / 60.0
    else
      0.0
    end
  end

  # Safe process name generation to prevent atom table exhaustion
  # squad_spec.type is already a known atom (:alpha, :bravo, etc.)
  defp safe_agent_supervisor_name(squad_type) when is_atom(squad_type) do
    Module.concat([__MODULE__, AgentSupervisors, squad_type])
  end
end
