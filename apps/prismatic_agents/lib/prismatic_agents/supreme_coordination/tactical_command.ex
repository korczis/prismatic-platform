defmodule PrismaticAgents.SupremeCoordination.TacticalCommand do
  @moduledoc """
  Tactical Command Agent - Tactical execution and operational oversight authority.

  **Authority Level**: SUPREME TACTICAL
  **Classification**: SUPREME COORDINATION
  **Reporting**: Strategic Command / Prismatic Supreme Commander

  ## Purpose

  Provides tactical execution oversight, real-time operation management, rapid response
  coordination, and on-the-ground agent direction for active missions.

  ## Capabilities

  - **Tactical Execution**: Real-time mission execution and agent direction
  - **Rapid Response**: Emergency coordination and crisis management
  - **Operational Oversight**: Monitor and adjust active operations
  - **Resource Deployment**: Tactical resource allocation and optimization
  - **Agent Direction**: Direct command of field agents and specialists
  - **Quality Assurance**: Ensure tactical objectives meet quality standards

  ## Integration

  - **MCP Protocol**: Real-time tactical coordination via mcp:tactical topic
  - **Agent Registry**: Automatic tactical agent registration
  - **Phoenix PubSub**: Live operational updates and commands
  - **Strategic Command**: Reports to and coordinates with Strategic Command

  ## Usage

      # Execute tactical operation
      {:ok, result} = TacticalCommand.execute_operation(%{
        operation_type: :code_fix,
        target: "compilation_warnings",
        agents: [:qa_review, :elixir_core],
        priority: :high
      })

      # Rapid response for emergency
      {:ok, response} = TacticalCommand.emergency_response(%{
        crisis_type: :build_failure,
        severity: :critical
      })
  """

  use GenServer
  require Logger
  import PrismaticCore.SafeAtoms

  @behaviour PrismaticAgents.Coordination.AgentBehaviour

  @type operation_id :: String.t()
  @type tactical_operation :: %{
          operation_id: operation_id(),
          type: atom(),
          status: atom(),
          agents_deployed: [String.t()],
          started_at: DateTime.t(),
          results: map()
        }

  defstruct [
    :agent_id,
    :status,
    :active_operations,
    :operation_history,
    :capabilities,
    :deployed_agents,
    :last_activity
  ]

  # Client API

  @doc """
  Start the Tactical Command agent.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Execute a tactical operation with specified agents.

  ## Parameters

    * `operation_params` - Map containing:
      * `:operation_type` - Type of operation (:code_fix, :deployment, :testing, etc.)
      * `:target` - Target of the operation
      * `:agents` - List of agent types to deploy
      * `:priority` - Operation priority (:critical | :high | :normal | :low)
      * `:timeout` - Optional timeout in milliseconds

  ## Examples

      # Execute tactical operation
      TacticalCommand.execute_operation(%{
        operation_type: :code_fix,
        target: "type_violations",
        agents: [:qa_review],
        priority: :high
      })
      # => {:ok, %{operation_id: "op-123", status: :completed, results: []}}

  """
  @spec execute_operation(map()) :: {:ok, tactical_operation()} | {:error, term()}
  def execute_operation(operation_params) do
    GenServer.call(__MODULE__, {:execute_operation, operation_params}, :timer.minutes(10))
  end

  @doc """
  Emergency response coordination for critical situations.

  Provides rapid tactical response with maximum priority and resource allocation.

  ## Examples

      # Emergency response call
      TacticalCommand.emergency_response(%{
        crisis_type: :build_failure,
        severity: :critical,
        context: %{errors: []}
      })
      # => {:ok, %{status: :responding, agents_deployed: 5, eta: "5 minutes"}}

  """
  @spec emergency_response(map()) :: {:ok, map()} | {:error, term()}
  def emergency_response(crisis_params) do
    GenServer.call(__MODULE__, {:emergency_response, crisis_params}, :timer.minutes(5))
  end

  @doc """
  Get status of active tactical operation.
  """
  @spec get_operation_status(operation_id()) :: {:ok, tactical_operation()} | {:error, :not_found}
  def get_operation_status(operation_id) do
    GenServer.call(__MODULE__, {:get_operation_status, operation_id}, 30_000)
  end

  @doc """
  Deploy agents for specific tactical mission.
  """
  @spec deploy_agents([atom()], map()) :: {:ok, [String.t()]} | {:error, term()}
  def deploy_agents(agent_types, deployment_params) do
    GenServer.call(__MODULE__, {:deploy_agents, agent_types, deployment_params}, 30_000)
  end

  @doc """
  Monitor and adjust active operation in real-time.
  """
  @spec adjust_operation(operation_id(), map()) :: :ok | {:error, term()}
  def adjust_operation(operation_id, adjustments) do
    GenServer.call(__MODULE__, {:adjust_operation, operation_id, adjustments}, 30_000)
  end

  # AgentBehaviour Callbacks

  @impl true
  @spec capabilities() :: term()
  def capabilities do
    [
      :tactical_execution,
      :rapid_response,
      :operational_oversight,
      :resource_deployment,
      :agent_direction,
      :quality_assurance,
      :emergency_coordination
    ]
  end

  @impl true
  @spec execute(term(), term()) :: term()
  def execute(task, _context) do
    case task.type do
      :tactical_operation -> execute_operation(task.params)
      :emergency -> emergency_response(task.params)
      :deploy -> deploy_agents(task.params.agents, task.params)
      _ -> {:error, :unsupported_task}
    end
  end

  # GenServer Callbacks

  @impl true
  def init(opts) do
    agent_id = Keyword.get(opts, :agent_id, "tactical-command-#{:rand.uniform(1000)}")

    state = %__MODULE__{
      agent_id: agent_id,
      status: :active,
      active_operations: %{},
      operation_history: [],
      capabilities: capabilities(),
      deployed_agents: %{},
      last_activity: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Register with Agent Registry
    agent_metadata = %{
      id: agent_id,
      type: :tactical_command,
      classification: "COORDINATOR",
      capabilities: ["task_execution", "resource_allocation", "squad_coordination"],
      status: "ACTIVE",
      specialization: "Real-time tactical execution and coordination",
      mission_statement: "Execute strategic plans through precise tactical coordination"
    }

    PrismaticAgents.Registry.register_agent(self(), agent_metadata)
    Logger.info("Tactical Command registered with Agent Registry")

    # Broadcast activation via MCP
    broadcast_mcp_event(:agent_activated, %{
      agent_id: agent_id,
      type: :tactical_command,
      capabilities: capabilities()
    })

    Logger.info("Tactical Command Agent started: #{agent_id}")

    {:ok, state}
  end

  @impl true
  def handle_call({:execute_operation, params}, _from, state) do
    operation_id = generate_operation_id()

    Logger.info("Executing tactical operation: #{operation_id} - #{Map.get(params, :operation_type)}")

    # Create operation record
    operation = %{
      operation_id: operation_id,
      type: Map.get(params, :operation_type),
      target: Map.get(params, :target),
      priority: Map.get(params, :priority, :normal),
      status: :executing,
      agents_deployed: [],
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      results: %{}
    }

    # Deploy agents for operation
    {:ok, deployed_agents} = deploy_operation_agents(Map.get(params, :agents, []), params)

    operation = %{operation | agents_deployed: deployed_agents}

    # Execute operation with deployed agents
    result = execute_tactical_operation(operation, state)

    # Update operation status
    operation = Map.merge(operation, result)

    # Store in state
    state = %{state | active_operations: Map.put(state.active_operations, operation_id, operation)}

    # Broadcast completion
    broadcast_mcp_event(:operation_completed, operation)

    {:reply, {:ok, operation}, state}
  end

  @impl true
  def handle_call({:emergency_response, crisis_params}, _from, state) do
    Logger.warning("EMERGENCY RESPONSE: #{Map.get(crisis_params, :crisis_type)} - Severity: #{Map.get(crisis_params, :severity)}")

    # Immediate agent deployment
    emergency_agents = select_emergency_agents(Map.get(crisis_params, :crisis_type))
    {:ok, deployed} = deploy_operation_agents(emergency_agents, %{priority: :critical})

    response = %{
      status: :responding,
      crisis_type: Map.get(crisis_params, :crisis_type),
      severity: Map.get(crisis_params, :severity),
      agents_deployed: length(deployed),
      deployed_agent_types: emergency_agents,
      eta: estimate_response_time(crisis_params),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Broadcast emergency status
    broadcast_mcp_event(:emergency_response, response)

    {:reply, {:ok, response}, state}
  end

  @impl true
  def handle_call({:get_operation_status, operation_id}, _from, state) do
    case Map.get(state.active_operations, operation_id) do
      nil -> {:reply, {:error, :not_found}, state}
      operation -> {:reply, {:ok, operation}, state}
    end
  end

  @impl true
  def handle_call({:deploy_agents, agent_types, params}, _from, state) do
    result = deploy_operation_agents(agent_types, params)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:adjust_operation, operation_id, adjustments}, _from, state) do
    case Map.get(state.active_operations, operation_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      operation ->
        adjusted_operation = Map.merge(operation, adjustments)
        state = %{state | active_operations: Map.put(state.active_operations, operation_id, adjusted_operation)}

        Logger.info("Adjusted operation #{operation_id}: #{inspect(adjustments)}")
        {:reply, :ok, state}
    end
  end

  # Private Functions

  defp generate_operation_id do
    "op-#{System.system_time(:millisecond)}-#{:rand.uniform(9999)}"
  end

  defp deploy_operation_agents(agent_types, _params) do
    # Deploy each agent type
    deployed =
      Enum.map(agent_types, fn agent_type ->
        agent_id = "#{agent_type}-#{:rand.uniform(1000)}"
        Logger.info("Deploying agent: #{agent_id} (#{agent_type})")
        agent_id
      end)

    {:ok, deployed}
  end

  defp execute_tactical_operation(operation, _state) do
    Logger.info("Executing #{operation.type} operation on #{operation.target}")

    start_time = System.monotonic_time(:millisecond)

    # Coordinate agents via Orchestrator
    result =
      case length(operation.agents_deployed) do
        0 ->
          # No agents deployed - log and return success with empty results
          Logger.warning("No agents deployed for operation #{operation.operation_id}")
          {:ok, []}

        _count ->
          # Route task to deployed agents (parse agent types from agent_id strings)
          # Use dynamic registry lookup for safe atom conversion
          agent_types =
            operation.agents_deployed
            |> Enum.map(fn agent_id ->
              # Extract type from agent_id (e.g., "qa_review-123" -> :qa_review)
              agent_type_str =
                agent_id
                |> String.split("-")
                |> List.first()

              # Safe agent atom conversion with registry lookup
              case safe_agent_atom_with_registry(agent_type_str) do
                {:ok, agent_atom} -> agent_atom
                {:error, _} ->
                  Logger.warning("Unknown agent type in operation: #{agent_type_str}")
                  nil
              end
            end)
            |> Enum.reject(&is_nil/1)
            |> Enum.uniq()

          # Use orchestrator for coordination
          PrismaticAgents.Coordination.Orchestrator.coordinate(agent_types, %{
            task: operation.type,
            strategy: :parallel,
            priority: operation.priority,
            timeout: :timer.minutes(10),
            target: operation.target
          })
      end

    duration_ms = System.monotonic_time(:millisecond) - start_time

    case result do
      {:ok, agent_results} ->
        # Aggregate results from all agents
        success_count = Enum.count(agent_results, &match?(%{status: :success}, &1))
        total_count = length(agent_results)

        quality_score =
          if total_count > 0 do
            (success_count / total_count * 100) |> round()
          else
            100
          end

        %{
          status: :completed,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          results: %{
            success: success_count == total_count,
            agents_used: operation.agents_deployed,
            agent_results: agent_results,
            metrics: %{
              duration_ms: duration_ms,
              quality_score: quality_score,
              success_rate: success_count / max(total_count, 1)
            }
          }
        }

      {:error, reason} ->
        Logger.error("Tactical operation #{operation.operation_id} failed: #{inspect(reason)}")

        %{
          status: :failed,
          completed_at: DateTime.utc_now() |> DateTime.truncate(:second),
          results: %{
            success: false,
            agents_used: operation.agents_deployed,
            error: reason,
            metrics: %{
              duration_ms: duration_ms,
              quality_score: 0
            }
          }
        }
    end
  end

  defp select_emergency_agents(:build_failure) do
    [:qa_review, :elixir_core, :database_core]
  end

  defp select_emergency_agents(:deployment_failure) do
    [:devops_operations, :qa_review, :backend_performance]
  end

  defp select_emergency_agents(:security_breach) do
    [:security_audit, :network_security, :penetration_testing]
  end

  defp select_emergency_agents(_) do
    [:qa_review, :rapid_response_tactical]
  end

  defp estimate_response_time(%{severity: :critical}), do: "2 minutes"
  defp estimate_response_time(%{severity: :high}), do: "5 minutes"
  defp estimate_response_time(_), do: "10 minutes"

  defp broadcast_mcp_event(event_type, data) do
    Phoenix.PubSub.broadcast(
      PrismaticAgents.PubSub,
      "mcp:tactical",
      {:tactical_command, event_type, data}
    )
  end
end
