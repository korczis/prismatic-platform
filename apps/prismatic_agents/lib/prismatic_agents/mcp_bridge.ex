# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.MCPBridge do
  @moduledoc """
  Bridge between Agent Mycelium and MCP Layer.

  This module provides the core integration between the PrismaticAgents subsystem
  and the Model Context Protocol (MCP) layer, enabling agent discovery, execution,
  and coordination through MCP tools.

  ## Overview

  The MCPBridge acts as an adapter layer that:
  - Exposes agent capabilities to MCP tools
  - Routes MCP requests to appropriate agents
  - Provides health and status information for the agent ecosystem
  - Enables mycelial network coordination through MCP

  ## Architecture

  ```
  MCP Tools Layer
       |
  [MCPBridge] <-- This module
       |
  +----+----+
  |    |    |
  Registry  Mycelium  Orchestrator
  ```

  ## Usage

  The bridge is typically accessed through MCP tools rather than directly:

      # Via MCP tool execution
      {:ok, result} = Prismatic.MCP.Tools.Agents.execute_tool("agents.list", %{})

      # Direct usage for testing
      {:ok, agents} = PrismaticAgents.MCPBridge.list_agents()

  ## Runtime Module Resolution

  This module uses runtime module resolution via `Module.concat/1` to avoid
  circular compile-time dependencies in the umbrella application.
  """

  require Logger

  @vsn "1.0.0"

  # ===========================================================================
  # Type Specifications
  # ===========================================================================

  @type agent_id :: String.t() | atom()
  @type agent_info :: %{
          id: String.t(),
          type: String.t(),
          capabilities: [String.t()],
          status: atom(),
          task_count: non_neg_integer(),
          registered_at: DateTime.t() | nil
        }
  @type execution_result :: %{
          success: boolean(),
          agent_id: String.t(),
          result: term(),
          duration_ms: float(),
          timestamp: String.t()
        }
  @type health_status :: %{
          agent_id: String.t(),
          status: :healthy | :degraded | :unhealthy | :stale,
          last_heartbeat: DateTime.t() | nil,
          metrics: map()
        }

  # ===========================================================================
  # Agent Discovery Functions
  # ===========================================================================

  @doc """
  Lists all registered agents with their metadata.

  Returns a list of agent information maps containing id, type, capabilities,
  status, and task count.

  ## Options

    * `:status` - Filter by status (:idle, :busy, :error, or "all")
    * `:type` - Filter by agent type
    * `:capability` - Filter by capability
    * `:limit` - Maximum number of agents to return

  ## Examples

      iex> PrismaticAgents.MCPBridge.list_agents()
      {:ok, [%{id: "osint_specialist", type: "intelligence", ...}]}

      iex> PrismaticAgents.MCPBridge.list_agents(status: :idle, limit: 10)
      {:ok, [%{id: "analyst", status: :idle, ...}]}

  """
  @spec list_agents(keyword()) :: {:ok, [agent_info()]} | {:error, term()}
  def list_agents(opts \\ []) do
    registry_module = registry_module()

    if Code.ensure_loaded?(registry_module) do
      agents = registry_module.list_agents(opts)

      formatted_agents =
        Enum.map(agents, fn agent ->
          %{
            id: to_string(agent.id),
            name: Map.get(agent, :name, to_string(agent.id)),
            type: to_string(agent.type),
            capabilities: Enum.map(agent.capabilities, &to_string/1),
            status: agent.status,
            task_count: Map.get(agent, :task_count, 0),
            registered_at: format_datetime(Map.get(agent, :registered_at))
          }
        end)

      {:ok, formatted_agents}
    else
      {:error, {:module_not_available, registry_module}}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) registry module whose exports/return shapes cannot be
    # statically guaranteed; must survive arbitrary agent metadata.
  rescue
    error ->
      Logger.error("Failed to list agents: #{inspect(error)}")
      {:error, {:list_failed, error}}
  end

  @doc """
  Discovers agents matching specific capabilities.

  Finds all agents that have the specified capabilities.

  ## Parameters

    * `capabilities` - List of required capabilities (strings or atoms)

  ## Examples

      iex> PrismaticAgents.MCPBridge.discover_agents(["osint", "analysis"])
      {:ok, [%{id: "osint_specialist", ...}]}

  """
  @spec discover_agents([String.t() | atom()]) :: {:ok, [agent_info()]} | {:error, term()}
  def discover_agents(capabilities) when is_list(capabilities) do
    registry_module = registry_module()

    if Code.ensure_loaded?(registry_module) do
      # Normalize capabilities to strings
      normalized_caps = Enum.map(capabilities, &to_string/1)

      # Get all agents and filter by capabilities
      all_agents = registry_module.list_agents([])

      matching_agents =
        all_agents
        |> Enum.filter(fn agent ->
          agent_caps = Enum.map(agent.capabilities, &to_string/1)
          Enum.all?(normalized_caps, &(&1 in agent_caps))
        end)
        |> Enum.map(fn agent ->
          %{
            id: to_string(agent.id),
            name: Map.get(agent, :name, to_string(agent.id)),
            type: to_string(agent.type),
            capabilities: Enum.map(agent.capabilities, &to_string/1),
            status: agent.status,
            match_score: calculate_match_score(agent.capabilities, normalized_caps)
          }
        end)
        |> Enum.sort_by(& &1.match_score, :desc)

      {:ok, matching_agents}
    else
      {:error, {:module_not_available, registry_module}}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) registry module whose exports/return shapes cannot be
    # statically guaranteed; must survive arbitrary agent metadata.
  rescue
    error ->
      Logger.error("Failed to discover agents: #{inspect(error)}")
      {:error, {:discovery_failed, error}}
  end

  @doc """
  Gets detailed capabilities for a specific agent.

  ## Parameters

    * `agent_id` - Agent identifier

  ## Examples

      iex> PrismaticAgents.MCPBridge.get_agent_capabilities("osint_specialist")
      {:ok, %{capabilities: ["osint", "analysis"], version: "1.0.0", ...}}

  """
  @spec get_agent_capabilities(agent_id()) :: {:ok, map()} | {:error, term()}
  def get_agent_capabilities(agent_id) do
    registry_module = registry_module()
    normalized_id = normalize_agent_id(agent_id)

    if Code.ensure_loaded?(registry_module) do
      case registry_module.get_agent_capabilities(normalized_id) do
        {:ok, capabilities} ->
          {:ok,
           %{
             agent_id: normalized_id,
             capabilities: Enum.map(capabilities, &to_string/1),
             retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
           }}

        {:error, :not_found} ->
          {:error, {:agent_not_found, normalized_id}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, {:module_not_available, registry_module}}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) registry module; capability terms are stringified via
    # to_string/1 which can raise Protocol.UndefinedError for arbitrary terms.
  rescue
    error ->
      Logger.error("Failed to get agent capabilities: #{inspect(error)}")
      {:error, {:capabilities_failed, error}}
  end

  # ===========================================================================
  # Agent Execution Functions
  # ===========================================================================

  @doc """
  Executes a task on a specific agent.

  ## Parameters

    * `agent_id` - Target agent identifier
    * `task` - Task specification map with :type and :data keys
    * `opts` - Optional execution options

  ## Options

    * `:timeout` - Execution timeout in milliseconds (default: 30000)
    * `:priority` - Task priority (:low, :normal, :high, :critical)

  ## Examples

      iex> task = %{type: "analyze", data: %{target: "example.com"}}
      iex> PrismaticAgents.MCPBridge.execute_agent("osint_specialist", task)
      {:ok, %{success: true, result: %{...}, duration_ms: 150.5}}

  """
  @spec execute_agent(agent_id(), map(), keyword()) :: {:ok, execution_result()} | {:error, term()}
  def execute_agent(agent_id, task, opts \\ []) do
    start_time = System.monotonic_time(:microsecond)
    normalized_id = normalize_agent_id(agent_id)

    try do
      result = do_execute_agent(normalized_id, task, opts)
      end_time = System.monotonic_time(:microsecond)
      duration_ms = (end_time - start_time) / 1000

      case result do
        {:ok, data} ->
          {:ok,
           %{
             success: true,
             agent_id: normalized_id,
             result: data,
             duration_ms: Float.round(duration_ms, 2),
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
           }}

        {:error, reason} ->
          {:error,
           %{
             success: false,
             agent_id: normalized_id,
             error: reason,
             duration_ms: Float.round(duration_ms, 2),
             timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
           }}
      end

      # ZERO:RESCUE_OK - MCP bridge boundary around do_execute_agent/3, which
      # runs arbitrary agent business logic (agents_module.execute_task/2) via
      # Task; must survive any exception the executed agent code raises.
    rescue
      error ->
        end_time = System.monotonic_time(:microsecond)
        duration_ms = (end_time - start_time) / 1000
        Logger.error("Agent execution failed: #{inspect(error)}")

        {:error,
         %{
           success: false,
           agent_id: normalized_id,
           error: {:execution_exception, error},
           duration_ms: Float.round(duration_ms, 2),
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}
    end
  end

  @doc """
  Routes a task to the best available agent based on capabilities and load.

  ## Parameters

    * `task` - Task specification with :requirements and :data keys
    * `opts` - Routing options

  ## Options

    * `:strategy` - Routing strategy (:capability_and_load, :round_robin, :least_loaded)
    * `:timeout` - Execution timeout

  ## Examples

      iex> task = %{requirements: ["osint"], data: %{target: "example.com"}}
      iex> PrismaticAgents.MCPBridge.route_task(task)
      {:ok, %{agent_id: "osint_specialist", result: %{...}}}

  """
  @spec route_task(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def route_task(task, opts \\ []) do
    requirements = Map.get(task, :requirements, [])
    data = Map.get(task, :data, %{})
    task_type = Map.get(task, :type, "unknown")

    # Find capable agents
    case discover_agents(requirements) do
      {:ok, []} ->
        {:error, {:no_capable_agents, requirements}}

      {:ok, agents} ->
        # Select best agent (first one for now - could implement load balancing)
        selected = List.first(agents)

        # Execute on selected agent
        execute_task = %{type: task_type, data: data}

        case execute_agent(selected.id, execute_task, opts) do
          {:ok, result} ->
            {:ok, Map.put(result, :routed_to, selected.id)}

          {:error, reason} ->
            {:error, reason}
        end

      {:error, reason} ->
        {:error, reason}
    end

    # ZERO:RESCUE_OK - MCP bridge routing boundary composing discover_agents/1
    # and execute_agent/3 (each self-rescuing); retained as belt-and-suspenders
    # against unexpected agent map shapes from the routing decision.
  rescue
    error ->
      Logger.error("Task routing failed: #{inspect(error)}")
      {:error, {:routing_failed, error}}
  end

  @doc """
  Coordinates a multi-agent workflow.

  Executes a sequence of tasks across multiple agents, passing results between stages.

  ## Parameters

    * `workflow` - List of {step_name, agent_id, params} tuples
    * `opts` - Coordination options

  ## Examples

      iex> workflow = [
      ...>   {:gather, "osint_specialist", %{target: "example.com"}}, # REAL:DOCTEST_OK - documentation/test example
      ...>   {:analyze, "analyst", %{data: :previous}}
      ...> ]
      iex> PrismaticAgents.MCPBridge.coordinate_workflow(workflow)
      {:ok, %{status: :completed, steps: [...], duration_ms: 500.0}}

  """
  @spec coordinate_workflow([{atom(), agent_id(), map()}], keyword()) :: {:ok, map()} | {:error, term()}
  def coordinate_workflow(workflow, opts \\ []) when is_list(workflow) do
    start_time = System.monotonic_time(:microsecond)

    try do
      mycelium_module = mycelium_module()

      if Code.ensure_loaded?(mycelium_module) do
        case mycelium_module.coordinate_task(workflow) do
          {:ok, result} ->
            end_time = System.monotonic_time(:microsecond)
            duration_ms = (end_time - start_time) / 1000

            {:ok,
             %{
               status: Map.get(result, :status, :completed),
               steps: Map.get(result, :results, []),
               step_count: length(workflow),
               duration_ms: Float.round(duration_ms, 2),
               completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
             }}

          {:error, reason} ->
            {:error, reason}
        end
      else
        # Fallback to sequential execution
        execute_workflow_sequentially(workflow, opts, start_time)
      end

      # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
      # (Module.concat) mycelium module coordinating arbitrary multi-agent
      # workflow steps; must survive any exception from the coordination logic.
    rescue
      error ->
        Logger.error("Workflow coordination failed: #{inspect(error)}")
        {:error, {:coordination_failed, error}}
    end
  end

  # ===========================================================================
  # Health & Status Functions
  # ===========================================================================

  @doc """
  Gets the status of a specific agent.

  ## Parameters

    * `agent_id` - Agent identifier
    * `include_metrics` - Whether to include performance metrics (default: false)

  ## Examples

      iex> PrismaticAgents.MCPBridge.get_agent_status("osint_specialist")
      {:ok, %{agent_id: "osint_specialist", status: :idle, uptime_seconds: 3600}}

  """
  @spec get_agent_status(agent_id(), boolean()) :: {:ok, map()} | {:error, term()}
  def get_agent_status(agent_id, include_metrics \\ false) do
    registry_module = registry_module()
    normalized_id = normalize_agent_id(agent_id)

    if Code.ensure_loaded?(registry_module) do
      case registry_module.get_agent_status(normalized_id, include_metrics) do
        {:ok, status} ->
          {:ok, format_status(status)}

        {:error, :not_found} ->
          {:error, {:agent_not_found, normalized_id}}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, {:module_not_available, registry_module}}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) registry module; format_status/1 has a single is_map/1
    # guarded clause and will FunctionClauseError on unexpected status shapes.
  rescue
    error ->
      Logger.error("Failed to get agent status: #{inspect(error)}")
      {:error, {:status_failed, error}}
  end

  @doc """
  Performs a health check on a specific agent.

  ## Parameters

    * `agent_id` - Agent identifier

  ## Examples

      iex> PrismaticAgents.MCPBridge.check_agent_health("osint_specialist")
      {:ok, %{status: :healthy, response_time_ms: 1.5}}

  """
  @spec check_agent_health(agent_id()) :: {:ok, health_status()} | {:error, term()}
  def check_agent_health(agent_id) do
    registry_module = registry_module()
    normalized_id = normalize_agent_id(agent_id)

    if Code.ensure_loaded?(registry_module) do
      case registry_module.ping_agent(normalized_id, 5000) do
        {:ok, ping_result} ->
          {:ok,
           %{
             agent_id: normalized_id,
             status: :healthy,
             response_time_ms: Map.get(ping_result, :response_time_ms, 0),
             last_heartbeat: Map.get(ping_result, :timestamp),
             details: Map.get(ping_result, :details, %{})
           }}

        {:error, %{type: :timeout}} ->
          {:ok,
           %{
             agent_id: normalized_id,
             status: :unhealthy,
             reason: :timeout
           }}

        {:error, %{type: :not_found}} ->
          {:error, {:agent_not_found, normalized_id}}

        {:error, reason} ->
          {:ok,
           %{
             agent_id: normalized_id,
             status: :degraded,
             reason: reason
           }}
      end
    else
      {:error, {:module_not_available, registry_module}}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) registry module's ping_agent/2; must survive arbitrary
    # health-check response shapes from the target agent.
  rescue
    error ->
      Logger.error("Health check failed: #{inspect(error)}")
      {:error, {:health_check_failed, error}}
  end

  @doc """
  Gets the current state of the mycelial network.

  Returns network-wide statistics and health information.

  ## Examples

      iex> PrismaticAgents.MCPBridge.get_mycelium_state()
      {:ok, %{total_agents: 105, active_connections: 234, message_count: 5000}}

  """
  @spec get_mycelium_state() :: {:ok, map()} | {:error, term()}
  def get_mycelium_state do
    mycelium_module = mycelium_module()

    if Code.ensure_loaded?(mycelium_module) do
      case mycelium_module.network_stats() do
        {:ok, stats} ->
          {:ok,
           %{
             total_agents: Map.get(stats, :total_agents, 0),
             active_connections: Map.get(stats, :active_connections, 0),
             message_count: Map.get(stats, :message_count, 0),
             uptime_seconds: Map.get(stats, :uptime_seconds, 0),
             last_updated: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
           }}

        {:error, reason} ->
          {:error, reason}
      end
    else
      # Fallback when mycelium is not available
      {:ok,
       %{
         total_agents: 0,
         active_connections: 0,
         message_count: 0,
         uptime_seconds: 0,
         status: :mycelium_not_available
       }}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) mycelium module's network_stats/0; must survive
    # arbitrary network statistics response shapes.
  rescue
    error ->
      Logger.error("Failed to get mycelium state: #{inspect(error)}")
      {:error, {:mycelium_state_failed, error}}
  end

  @doc """
  Gets system-wide health status for all agents.

  ## Examples

      iex> PrismaticAgents.MCPBridge.get_system_health()
      {:ok, %{total_agents: 105, healthy: 100, degraded: 3, unhealthy: 2}}

  """
  @spec get_system_health() :: {:ok, map()} | {:error, term()}
  def get_system_health do
    agents_module = agents_module()

    if Code.ensure_loaded?(agents_module) do
      case agents_module.system_health() do
        {:ok, health} ->
          {:ok,
           %{
             total_agents: Map.get(health, :total_agents, 0),
             healthy: Map.get(health, :healthy, 0),
             degraded: Map.get(health, :degraded, 0),
             unhealthy: Map.get(health, :unhealthy, 0),
             stale: Map.get(health, :stale, 0),
             overall_status: Map.get(health, :overall_status, :unknown),
             checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
           }}

        {:error, reason} ->
          {:error, reason}
      end
    else
      # Fallback: build from registry
      build_system_health_from_registry()
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over a runtime-resolved
    # (Module.concat) agents module's system_health/0; must survive arbitrary
    # system-health response shapes.
  rescue
    error ->
      Logger.error("Failed to get system health: #{inspect(error)}")
      {:error, {:system_health_failed, error}}
  end

  @doc """
  Gets system-wide statistics.

  ## Examples

      iex> PrismaticAgents.MCPBridge.get_statistics()
      {:ok, %{total_agents: 105, total_tasks: 15000, success_rate: 0.985}}

  """
  @spec get_statistics() :: {:ok, map()} | {:error, term()}
  def get_statistics do
    registry_module = registry_module()

    if Code.ensure_loaded?(registry_module) do
      stats = registry_module.get_statistics()

      {:ok,
       %{
         total_agents: Map.get(stats, :total_agents, 0),
         by_status: Map.get(stats, :by_status, %{}),
         by_type: Map.get(stats, :by_type, %{}),
         total_tasks: Map.get(stats, :total_tasks, 0),
         active_tasks: Map.get(stats, :active_tasks, 0),
         completed_tasks: Map.get(stats, :completed_tasks, 0),
         average_tasks_per_agent: Map.get(stats, :average_tasks_per_agent, 0),
         generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
       }}
    else
      {:error, {:module_not_available, registry_module}}
    end

    # ZERO:RESCUE_OK - MCP bridge boundary over runtime-resolved get_statistics/0
    # (unwrapped, no {:ok,_}/{:error,_}); survives UndefinedFunctionError/non-map.
  rescue
    error ->
      Logger.error("Failed to get statistics: #{inspect(error)}")
      {:error, {:statistics_failed, error}}
  end

  # ===========================================================================
  # Private Helper Functions
  # ===========================================================================

  # Runtime module resolution using Module.concat/1 to avoid compile-time dependencies

  defp registry_module do
    Module.concat([PrismaticAgents, Registry])
  end

  defp mycelium_module do
    Module.concat([PrismaticAgents, Mycelium])
  end

  defp agents_module do
    Module.concat([PrismaticAgents])
  end

  defp normalize_agent_id(agent_id) when is_atom(agent_id) do
    Atom.to_string(agent_id)
  end

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    agent_id
  end

  defp normalize_agent_id(agent_id) do
    inspect(agent_id)
  end

  defp format_datetime(nil), do: nil

  defp format_datetime(%DateTime{} = dt) do
    DateTime.to_iso8601(dt)
  end

  defp format_datetime(other), do: inspect(other)

  defp calculate_match_score(agent_capabilities, required_capabilities) do
    agent_caps = MapSet.new(Enum.map(agent_capabilities, &to_string/1))
    required_caps = MapSet.new(required_capabilities)

    matched = agent_caps |> MapSet.intersection(required_caps) |> MapSet.size()
    total = MapSet.size(required_caps)

    if total > 0, do: matched / total, else: 1.0
  end

  defp format_status(status) when is_map(status) do
    %{
      agent_id: Map.get(status, :agent_id, "unknown"),
      name: Map.get(status, :name, Map.get(status, :agent_id, "unknown")),
      status: Map.get(status, :status, :unknown),
      type: Map.get(status, :type, "unknown"),
      uptime_seconds: Map.get(status, :uptime_seconds, 0),
      capabilities: Map.get(status, :capabilities, []),
      registered_at: Map.get(status, :registered_at),
      last_heartbeat: Map.get(status, :last_heartbeat),
      metrics: Map.get(status, :metrics)
    }
  end

  defp do_execute_agent(agent_id, task, opts) do
    agents_module = agents_module()
    timeout = Keyword.get(opts, :timeout, 30_000)

    if Code.ensure_loaded?(agents_module) and function_exported?(agents_module, :execute_task, 2) do
      # Use Task with timeout for controlled execution
      task_ref =
        Task.async(fn ->
          agents_module.execute_task(agent_id, task)
        end)

      case Task.yield(task_ref, timeout) || Task.shutdown(task_ref) do
        {:ok, result} -> result
        nil -> {:error, :timeout}
      end
    else
      {:error, {:module_not_available, agents_module}}
    end
  end

  defp execute_workflow_sequentially(workflow, _opts, start_time) do
    results =
      Enum.reduce_while(workflow, {:ok, []}, fn {step_name, agent_id, params}, {:ok, acc} ->
        case execute_agent(agent_id, %{type: step_name, data: params}) do
          {:ok, result} ->
            step_result = %{
              step: step_name,
              agent_id: to_string(agent_id),
              status: :completed,
              result: result
            }

            {:cont, {:ok, [step_result | acc]}}

          {:error, reason} ->
            step_result = %{
              step: step_name,
              agent_id: to_string(agent_id),
              status: :failed,
              error: reason
            }

            {:halt, {:error, {:step_failed, step_name, reason}, [step_result | acc]}}
        end
      end)

    end_time = System.monotonic_time(:microsecond)
    duration_ms = (end_time - start_time) / 1000

    case results do
      {:ok, steps} ->
        {:ok,
         %{
           status: :completed,
           steps: Enum.reverse(steps),
           step_count: length(workflow),
           duration_ms: Float.round(duration_ms, 2),
           completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}

      {:error, reason, partial_steps} ->
        {:error,
         %{
           status: :failed,
           error: reason,
           steps: Enum.reverse(partial_steps),
           duration_ms: Float.round(duration_ms, 2),
           failed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }}
    end
  end

  defp build_system_health_from_registry do
    case list_agents() do
      {:ok, agents} ->
        status_counts =
          Enum.reduce(agents, %{healthy: 0, degraded: 0, unhealthy: 0, stale: 0}, fn agent, acc ->
            status =
              case agent.status do
                :idle -> :healthy
                :busy -> :healthy
                :error -> :unhealthy
                :stopped -> :stale
                _ -> :degraded
              end

            Map.update(acc, status, 1, &(&1 + 1))
          end)

        total = length(agents)

        overall_status =
          cond do
            status_counts.unhealthy > total * 0.1 -> :critical
            status_counts.degraded > total * 0.2 -> :degraded
            true -> :healthy
          end

        {:ok,
         Map.merge(status_counts, %{
           total_agents: total,
           overall_status: overall_status,
           checked_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         })}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
