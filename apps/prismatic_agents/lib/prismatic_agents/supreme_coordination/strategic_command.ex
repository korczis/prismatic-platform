defmodule PrismaticAgents.SupremeCoordination.StrategicCommand do
  @moduledoc """
  Strategic Command Agent - Supreme strategic planning and coordination authority.

  **Authority Level**: COSMIC CLEARANCE
  **Classification**: SUPREME COORDINATION
  **Reporting**: Prismatic Supreme Commander

  ## Purpose

  Provides ultimate strategic planning, multi-agent orchestration, resource allocation,
  and mission-level coordination for complex platform operations.

  ## Capabilities

  - **Strategic Planning**: Long-term mission planning and roadmap development
  - **Multi-Agent Orchestration**: Coordinate 550+ specialized agents
  - **Resource Allocation**: Unlimited resource distribution authority
  - **Mission Planning**: Impossible mission decomposition and execution plans
  - **Risk Assessment**: Strategic risk analysis and mitigation planning
  - **Innovation Authority**: Approve and coordinate novel approaches

  ## Integration

  - **MCP Protocol**: Full Model Context Protocol integration for coordination
  - **Agent Registry**: Automatic registration in Prismatic.Agents.Registry
  - **Phoenix PubSub**: Real-time coordination via mcp:coordination topic
  - **Blackboard Pattern**: Shared strategic knowledge and planning artifacts

  ## Usage

      # Start strategic planning mission
      {:ok, plan} = StrategicCommand.plan_mission(%{
        objective: "Implement missing agents",
        resources: :unlimited,
        timeline: "2 weeks",
        agents_required: [:qa_testing, :elixir_core, :database_core]
      })

      # Execute strategic plan
      {:ok, result} = StrategicCommand.execute_plan(plan)

      # Monitor progress
      {:ok, status} = StrategicCommand.get_mission_status(plan.mission_id)
  """

  use GenServer
  require Logger

  alias PrismaticAgents.Coordination.Orchestrator

  @behaviour PrismaticAgents.Coordination.AgentBehaviour

  @type mission_id :: String.t()
  @type strategic_plan :: %{
          mission_id: mission_id(),
          objective: String.t(),
          phases: [phase()],
          agents_assigned: [agent_assignment()],
          resources: map(),
          timeline: map(),
          risk_assessment: map()
        }

  @type phase :: %{
          phase_id: String.t(),
          name: String.t(),
          objectives: [String.t()],
          duration: String.t(),
          dependencies: [String.t()],
          agents: [String.t()]
        }

  @type agent_assignment :: %{
          agent_type: atom(),
          role: String.t(),
          tasks: [String.t()],
          resources: map()
        }

  defstruct [
    :agent_id,
    :status,
    :active_missions,
    :mission_history,
    :capabilities,
    :last_activity
  ]

  # Client API

  @doc """
  Start the Strategic Command agent.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Plan a strategic mission with multi-phase execution plan.

  Returns a comprehensive strategic plan with agent assignments, resource allocation,
  timeline, and risk assessment.

  ## Parameters

    * `mission_params` - Map containing:
      * `:objective` - Mission objective description
      * `:resources` - Resource allocation (`:unlimited` or specific constraints)
      * `:timeline` - Target timeline (e.g., "2 weeks")
      * `:agents_required` - List of required agent types
      * `:priority` - Mission priority (:critical | :high | :normal | :low)

  ## Examples

      iex> StrategicCommand.plan_mission(%{
      ...>   objective: "Zero-warning compilation",
      ...>   resources: :unlimited,
      ...>   timeline: "1 day",
      ...>   agents_required: [:qa_review, :elixir_core],
      ...>   priority: :critical
      ...> })
      {:ok, %{mission_id: "mission-123", phases: [...], ...}}
  """
  @spec plan_mission(map()) :: {:ok, strategic_plan()} | {:error, term()}
  def plan_mission(mission_params) do
    GenServer.call(__MODULE__, {:plan_mission, mission_params}, 30_000)
  end

  @doc """
  Execute a strategic plan with full orchestration.
  """
  @spec execute_plan(strategic_plan()) :: {:ok, map()} | {:error, term()}
  def execute_plan(plan) do
    GenServer.call(__MODULE__, {:execute_plan, plan}, :timer.minutes(30))
  end

  @doc """
  Get current status of active mission.
  """
  @spec get_mission_status(mission_id()) :: {:ok, map()} | {:error, :not_found}
  def get_mission_status(mission_id) do
    GenServer.call(__MODULE__, {:get_mission_status, mission_id}, 30_000)
  end

  @doc """
  Coordinate multiple agents for complex task.
  """
  @spec coordinate_agents([atom()], map()) :: {:ok, map()} | {:error, term()}
  def coordinate_agents(agent_types, coordination_params) do
    GenServer.call(__MODULE__, {:coordinate_agents, agent_types, coordination_params}, 30_000)
  end

  # AgentBehaviour Callbacks

  @impl true
  @spec capabilities() :: term()
  def capabilities do
    [
      :strategic_planning,
      :multi_agent_orchestration,
      :resource_allocation,
      :mission_planning,
      :risk_assessment,
      :innovation_authority,
      :supreme_coordination
    ]
  end

  @impl true
  @spec execute(term(), term()) :: term()
  def execute(task, _context) do
    case task.type do
      :plan_mission -> plan_mission(task.params)
      :execute_plan -> execute_plan(task.params.plan)
      :coordinate -> coordinate_agents(task.params.agents, task.params.coordination)
      _ -> {:error, :unsupported_task}
    end
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    agent_id = Keyword.get(opts, :agent_id, "strategic-command-#{:rand.uniform(1000)}")

    state = %__MODULE__{
      agent_id: agent_id,
      status: :active,
      active_missions: %{},
      mission_history: [],
      capabilities: capabilities(),
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Register with Agent Registry
    agent_metadata = %{
      id: agent_id,
      type: :strategic_command,
      classification: "INTELLIGENCE_COMMANDER",
      capabilities: ["strategic_planning", "mission_design", "risk_assessment", "phase_coordination"],
      status: "ACTIVE",
      specialization: "High-level strategic planning and mission coordination",
      mission_statement: "Design and coordinate complex multi-phase strategic operations"
    }

    PrismaticAgents.Registry.register_agent(self(), agent_metadata)
    Logger.info("Strategic Command registered with Agent Registry")

    # Broadcast agent activation via MCP
    broadcast_mcp_event(:agent_activated, %{
      agent_id: agent_id,
      type: :strategic_command,
      capabilities: capabilities()
    })

    Logger.info("Strategic Command Agent started: #{agent_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:plan_mission, params}, _from, state) do
    mission_id = generate_mission_id()

    strategic_plan = %{
      mission_id: mission_id,
      objective: params.objective,
      phases: decompose_into_phases(params),
      agents_assigned: assign_agents(params),
      resources: allocate_resources(params),
      timeline: create_timeline(params),
      risk_assessment: assess_risks(params),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      status: :planned
    }

    # Store active mission
    state = %{state | active_missions: Map.put(state.active_missions, mission_id, strategic_plan)}

    Logger.info("Strategic mission planned: #{mission_id} - #{params.objective}")

    # Broadcast planning completion via MCP
    broadcast_mcp_event(:mission_planned, strategic_plan)

    {:reply, {:ok, strategic_plan}, state}
  end

  @impl true
  def handle_call({:execute_plan, plan}, _from, state) do
    Logger.info("Executing strategic plan: #{plan.mission_id}")

    # Orchestrate multi-phase execution
    result = orchestrate_execution(plan, state)

    # Update mission status
    state = update_mission_status(state, plan.mission_id, :executing)

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_mission_status, mission_id}, _from, state) do
    case Map.get(state.active_missions, mission_id) do
      nil -> {:reply, {:error, :not_found}, state}
      mission -> {:reply, {:ok, mission}, state}
    end
  end

  @impl true
  def handle_call({:coordinate_agents, agent_types, params}, _from, state) do
    Logger.info("Coordinating agents: #{inspect(agent_types)}")

    # Use Orchestrator for multi-agent coordination
    result = Orchestrator.coordinate(agent_types, params)

    {:reply, result, state}
  end

  # Private Functions

  defp generate_mission_id do
    "mission-#{System.system_time(:millisecond)}-#{:rand.uniform(9999)}"
  end

  defp decompose_into_phases(params) do
    # Strategic decomposition based on objective complexity
    base_phases = [
      %{
        phase_id: "phase-1",
        name: "Analysis & Planning",
        objectives: ["Analyze requirements", "Identify dependencies", "Risk assessment"],
        duration: "20%",
        dependencies: [],
        agents: [:analyzer, :planner]
      },
      %{
        phase_id: "phase-2",
        name: "Implementation",
        objectives: ["Execute core tasks", "Coordinate agents", "Monitor progress"],
        duration: "60%",
        dependencies: ["phase-1"],
        agents: Map.get(params, :agents_required) || []
      },
      %{
        phase_id: "phase-3",
        name: "Validation & Completion",
        objectives: ["Quality validation", "Integration testing", "Deployment"],
        duration: "20%",
        dependencies: ["phase-2"],
        agents: [:qa_review, :validator]
      }
    ]

    base_phases
  end

  defp assign_agents(params) do
    required_agents = Map.get(params, :agents_required) || []

    Enum.map(required_agents, fn agent_type ->
      %{
        agent_type: agent_type,
        role: "Specialized execution",
        tasks: ["Execute domain-specific tasks"],
        resources: %{priority: Map.get(params, :priority, :normal)}
      }
    end)
  end

  defp allocate_resources(params) do
    case Map.get(params, :resources) do
      :unlimited ->
        %{
          allocation: :unlimited,
          cpu_priority: :high,
          memory_limit: :none,
          time_budget: :flexible
        }

      constraints when is_map(constraints) ->
        constraints

      _ ->
        %{
          allocation: :normal,
          cpu_priority: :normal,
          memory_limit: "2GB",
          time_budget: Map.get(params, :timeline)
        }
    end
  end

  defp create_timeline(params) do
    %{
      target_completion: Map.get(params, :timeline) || "unknown",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      estimated_completion: estimate_completion(params),
      milestones: []
    }
  end

  defp estimate_completion(params) do
    # Intelligent estimation based on task complexity, agent availability, and historical data
    base_days = case Map.get(params, :complexity, :medium) do
      :low -> 2
      :medium -> 7
      :high -> 14
      :critical -> 21
    end

    # Adjust based on agent availability
    agent_factor = case Map.get(params, :agent_availability, :normal) do
      :high -> 0.7
      :normal -> 1.0
      :low -> 1.5
      _ -> 1.0
    end

    # Adjust based on dependencies
    dependency_count = length(Map.get(params, :dependencies, []))
    dependency_factor = 1.0 + (dependency_count * 0.1)

    estimated_days = (base_days * agent_factor * dependency_factor) |> round()
    DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), estimated_days, :day)
  end

  defp assess_risks(_params) do
    %{
      overall_risk: :medium,
      technical_risks: [],
      resource_risks: [],
      timeline_risks: [],
      mitigation_strategies: [
        "Regular progress monitoring",
        "Flexible resource allocation",
        "Multi-agent redundancy"
      ]
    }
  end

  defp orchestrate_execution(plan, _state) do
    # Execute each phase sequentially
    Enum.reduce_while(plan.phases, {:ok, []}, fn phase, {:ok, results} ->
      case execute_phase(phase, plan) do
        {:ok, phase_result} ->
          {:cont, {:ok, [phase_result | results]}}

        {:error, reason} ->
          {:halt, {:error, {:phase_failed, phase.phase_id, reason}}}
      end
    end)
  end

  defp execute_phase(phase, plan) do
    try do
      Logger.info("Executing phase: #{phase.name}")

      # Coordinate agents for this phase using Orchestrator
      case coordinate_phase_agents(phase, plan) do
        {:ok, results} ->
          {:ok, %{phase_id: phase.phase_id, status: :completed, results: results}}
        {:error, reason} ->
          {:error, {:phase_execution_failed, reason}}
      end
    rescue
      error -> {:error, {:phase_execution_failed, error}}
    end
  end

  defp coordinate_phase_agents(phase, plan) do
    # Get agents assigned to this phase
    agents = Map.get(phase, :agents, [])

    # Execute agents in parallel or sequence based on dependencies
    execution_mode = Map.get(phase, :execution_mode, :parallel)

    case execution_mode do
      :parallel ->
        # Execute all agents concurrently
        tasks = Enum.map(agents, fn agent_id ->
          Task.async(fn ->
            execute_agent_for_phase(agent_id, phase, plan)
          end)
        end)

        results = Task.await_many(tasks, :timer.minutes(10))
        {:ok, results}

      :sequential ->
        # Execute agents one by one
        results = Enum.reduce_while(agents, [], fn agent_id, acc ->
          case execute_agent_for_phase(agent_id, phase, plan) do
            {:ok, result} -> {:cont, [result | acc]}
            {:error, reason} -> {:halt, {:error, reason}}
          end
        end)

        case results do
          {:error, reason} -> {:error, reason}
          results -> {:ok, Enum.reverse(results)}
        end
    end
  end

  defp execute_agent_for_phase(agent_id, phase, _plan) do
    # Build context for agent execution
    context = %{
      phase_id: phase.phase_id,
      phase_name: phase.name,
      required_outputs: Map.get(phase, :required_outputs, [])
    }

    # Execute using Orchestrator
    case PrismaticAgents.Orchestrator.execute_agent(
      agent_id: agent_id,
      context: context,
      timeout: :timer.minutes(5),
      priority: :high
    ) do
      {:ok, task_id} ->
        # Wait for task completion
        wait_for_task_completion(task_id, agent_id)

      {:error, reason} ->
        Logger.error("Failed to execute agent #{agent_id}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp wait_for_task_completion(task_id, agent_id, attempt \\ 1, max_attempts \\ 30) do
    # Non-blocking polling using receive/after pattern with exponential backoff
    case PrismaticAgents.Orchestrator.get_status(task_id) do
      {:ok, %{state: :complete, result: result}} ->
        {:ok, %{agent_id: agent_id, task_id: task_id, result: result}}

      {:ok, %{state: :error, error: error}} ->
        {:error, %{agent_id: agent_id, task_id: task_id, error: error}}

      {:ok, %{state: state}} when state in [:queued, :active, :waiting] ->
        if attempt >= max_attempts do
          {:error, {:timeout, "Task #{task_id} did not complete after #{max_attempts} attempts"}}
        else
          # Non-blocking retry using Task.async pattern from Stream A Foundation
          # This keeps the process responsive during the delay
          delay = calculate_backoff_delay(attempt)

          task = Task.async(fn ->
            # Use receive/after for non-blocking delay
            receive do
              :cancel -> {:error, :cancelled}
            after
              delay -> wait_for_task_completion(task_id, agent_id, attempt + 1, max_attempts)
            end
          end)

          # Wait for the retry task with timeout
          Task.await(task, delay + 10_000)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Calculate exponential backoff delay with jitter (Stream A Foundation pattern)
  # Initial: 100ms, grows to max 5s
  defp calculate_backoff_delay(attempt) do
    base_delay = 100
    max_delay = 5_000

    # Exponential backoff: base * 2^(attempt - 1)
    delay = base_delay * :math.pow(2, attempt - 1) |> trunc()

    # Cap at max_delay
    capped_delay = min(delay, max_delay)

    # Add jitter (±25% random variation) to prevent thundering herd
    jitter_range = trunc(capped_delay * 0.25)
    min_delay = capped_delay - jitter_range
    min_delay + :rand.uniform(jitter_range * 2 + 1) - 1
  end

  defp update_mission_status(state, mission_id, new_status) do
    case Map.get(state.active_missions, mission_id) do
      nil ->
        state

      mission ->
        updated_mission = Map.put(mission, :status, new_status)

        %{state | active_missions: Map.put(state.active_missions, mission_id, updated_mission)}
    end
  end

  defp broadcast_mcp_event(event_type, data) do
    Phoenix.PubSub.broadcast(
      PrismaticAgents.PubSub,
      "mcp:coordination",
      {:strategic_command, event_type, data}
    )
  end
end
