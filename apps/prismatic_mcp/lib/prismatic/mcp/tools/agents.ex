# TACH:EXEMPT - Pre-existing test gap, change was moduledoc or atom fix only
defmodule Prismatic.MCP.Tools.Agents do
  @moduledoc """
  MCP Tools for Agent Operations.

  NOTE: This module uses runtime module resolution via `Module.concat/1` to
  avoid compile-time dependencies on prismatic_agents. This is necessary
  because prismatic_mcp compiles before prismatic_agents in the umbrella.

  Provides Model Context Protocol (MCP) tools for agent discovery, execution,
  coordination, and monitoring through the MCPBridge integration layer.

  ## Overview

  This module bridges the MCP layer with the PrismaticAgents subsystem, enabling:
  - Agent discovery and capability search
  - Task execution on specific agents
  - Intelligent task routing
  - Multi-agent workflow coordination
  - Health monitoring and status reporting
  - System-wide statistics

  ## Tool Categories

  ### Discovery Tools
  - `agents.list` - List all registered agents
  - `agents.discover` - Find agents by capabilities
  - `agents.capabilities` - Get agent capabilities

  ### Execution Tools
  - `agents.execute` - Execute task on specific agent
  - `agents.route` - Route task to best agent
  - `agents.coordinate` - Coordinate multi-agent workflow

  ### Monitoring Tools
  - `agents.status` - Get agent status
  - `agents.health` - Check agent health
  - `agents.mycelium_state` - Get mycelial network state
  - `agents.system_health` - Get system-wide health
  - `agents.statistics` - Get system statistics

  ## Examples

      # Via MCP JSON-RPC
      {
        "jsonrpc": "2.0",
        "method": "tools/call",
        "params": {
          "name": "agents.list",
          "arguments": {"status": "idle", "limit": 10}
        }
      }

      # Via direct call
      {:ok, result} = Prismatic.MCP.Tools.Agents.execute_tool("agents.list", %{})

  """

  require Logger

  @vsn "1.0.0"

  # ===========================================================================
  # Tool Definitions
  # ===========================================================================

  @doc """
  Returns the list of available agent tools with their schemas.
  """
  @spec list_tools() :: [map()]
  def list_tools do
    [
      # Discovery Tools
      %{
        name: "agents.list",
        description: "List all registered agents with optional filtering",
        inputSchema: %{
          type: "object",
          properties: %{
            status: %{
              type: "string",
              description: "Filter by status (idle, busy, error, all)",
              enum: ["idle", "busy", "error", "all"]
            },
            type: %{
              type: "string",
              description: "Filter by agent type"
            },
            capability: %{
              type: "string",
              description: "Filter by capability"
            },
            limit: %{
              type: "integer",
              description: "Maximum number of agents to return",
              default: 50
            }
          },
          required: []
        }
      },
      %{
        name: "agents.discover",
        description: "Discover agents matching specific capabilities",
        inputSchema: %{
          type: "object",
          properties: %{
            capabilities: %{
              type: "array",
              items: %{type: "string"},
              description: "Required capabilities to match"
            }
          },
          required: ["capabilities"]
        }
      },
      %{
        name: "agents.capabilities",
        description: "Get detailed capabilities for a specific agent",
        inputSchema: %{
          type: "object",
          properties: %{
            agent_id: %{
              type: "string",
              description: "Agent identifier"
            }
          },
          required: ["agent_id"]
        }
      },

      # Execution Tools
      %{
        name: "agents.execute",
        description: "Execute a task on a specific agent",
        inputSchema: %{
          type: "object",
          properties: %{
            agent_id: %{
              type: "string",
              description: "Target agent identifier"
            },
            task_type: %{
              type: "string",
              description: "Type of task to execute"
            },
            task_data: %{
              type: "object",
              description: "Task data payload"
            },
            timeout: %{
              type: "integer",
              description: "Execution timeout in milliseconds",
              default: 30_000
            },
            priority: %{
              type: "string",
              description: "Task priority",
              enum: ["low", "normal", "high", "critical"],
              default: "normal"
            }
          },
          required: ["agent_id", "task_type"]
        }
      },
      %{
        name: "agents.route",
        description: "Route a task to the best available agent based on capabilities",
        inputSchema: %{
          type: "object",
          properties: %{
            requirements: %{
              type: "array",
              items: %{type: "string"},
              description: "Required capabilities for task execution"
            },
            task_type: %{
              type: "string",
              description: "Type of task to execute"
            },
            task_data: %{
              type: "object",
              description: "Task data payload"
            },
            timeout: %{
              type: "integer",
              description: "Execution timeout in milliseconds",
              default: 30_000
            }
          },
          required: ["requirements", "task_type"]
        }
      },
      %{
        name: "agents.coordinate",
        description: "Coordinate a multi-agent workflow with sequential task execution",
        inputSchema: %{
          type: "object",
          properties: %{
            workflow: %{
              type: "array",
              items: %{
                type: "object",
                properties: %{
                  step_name: %{type: "string"},
                  agent_id: %{type: "string"},
                  params: %{type: "object"}
                },
                required: ["step_name", "agent_id"]
              },
              description: "List of workflow steps"
            }
          },
          required: ["workflow"]
        }
      },

      # Monitoring Tools
      %{
        name: "agents.status",
        description: "Get detailed status for a specific agent",
        inputSchema: %{
          type: "object",
          properties: %{
            agent_id: %{
              type: "string",
              description: "Agent identifier"
            },
            include_metrics: %{
              type: "boolean",
              description: "Include performance metrics",
              default: false
            }
          },
          required: ["agent_id"]
        }
      },
      %{
        name: "agents.health",
        description: "Perform health check on a specific agent",
        inputSchema: %{
          type: "object",
          properties: %{
            agent_id: %{
              type: "string",
              description: "Agent identifier"
            }
          },
          required: ["agent_id"]
        }
      },
      %{
        name: "agents.mycelium_state",
        description: "Get current state of the mycelial network",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "agents.system_health",
        description: "Get system-wide health status for all agents",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      },
      %{
        name: "agents.statistics",
        description: "Get system-wide agent statistics",
        inputSchema: %{
          type: "object",
          properties: %{},
          required: []
        }
      }
    ]
  end

  # ===========================================================================
  # Tool Execution
  # ===========================================================================

  @doc """
  Execute an agent tool with the given arguments.
  """
  @spec execute_tool(String.t(), map()) :: {:ok, map()} | {:error, map()}
  def execute_tool(tool_name, args \\ %{}) do
    start_time = System.monotonic_time(:microsecond)

    result =
      case tool_name do
        "agents.list" -> execute_list(args)
        "agents.discover" -> execute_discover(args)
        "agents.capabilities" -> execute_capabilities(args)
        "agents.execute" -> execute_execute(args)
        "agents.route" -> execute_route(args)
        "agents.coordinate" -> execute_coordinate(args)
        "agents.status" -> execute_status(args)
        "agents.health" -> execute_health(args)
        "agents.mycelium_state" -> execute_mycelium_state(args)
        "agents.system_health" -> execute_system_health(args)
        "agents.statistics" -> execute_statistics(args)
        _ -> {:error, error_response("INVALID_TOOL", "Unknown tool: #{tool_name}")}
      end

    end_time = System.monotonic_time(:microsecond)
    execution_time_ms = (end_time - start_time) / 1000

    wrap_response(result, tool_name, execution_time_ms)
  end

  # ===========================================================================
  # Discovery Tool Implementations
  # ===========================================================================

  defp execute_list(args) do
    if not module_available?(mcp_bridge_module()) do
      {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
    else
      opts = build_list_opts(args)

      case mcp_bridge_module().list_agents(opts) do
        {:ok, agents} ->
          {:ok,
           %{
             "agents" => Enum.map(agents, &map_to_string_keys/1),
             "count" => length(agents),
             "filters" =>
               map_to_string_keys(Map.take(args, ["status", "type", "capability", "limit"]))
           }}

        {:error, reason} ->
          {:error, error_response("LIST_FAILED", "Failed to list agents: #{inspect(reason)}")}
      end
    end
  end

  defp execute_discover(args) do
    capabilities = Map.get(args, "capabilities", [])

    if capabilities == [] do
      {:error, error_response("INVALID_PARAMS", "capabilities is required and must be non-empty")}
    else
      if not module_available?(mcp_bridge_module()) do
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
      else
        case mcp_bridge_module().discover_agents(capabilities) do
          {:ok, agents} ->
            {:ok,
             %{
               "agents" => Enum.map(agents, &map_to_string_keys/1),
               "count" => length(agents),
               "requirements" => capabilities
             }}

          {:error, reason} ->
            {:error,
             error_response("DISCOVERY_FAILED", "Failed to discover agents: #{inspect(reason)}")}
        end
      end
    end
  end

  defp execute_capabilities(args) do
    agent_id = Map.get(args, "agent_id")

    if is_nil(agent_id) do
      {:error, error_response("INVALID_PARAMS", "agent_id is required")}
    else
      if not module_available?(mcp_bridge_module()) do
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
      else
        case mcp_bridge_module().get_agent_capabilities(agent_id) do
          {:ok, capabilities} ->
            {:ok, map_to_string_keys(capabilities)}

          {:error, {:agent_not_found, _}} ->
            {:error, error_response("AGENT_NOT_FOUND", "Agent not found: #{agent_id}")}

          {:error, reason} ->
            {:error,
             error_response(
               "CAPABILITIES_FAILED",
               "Failed to get capabilities: #{inspect(reason)}"
             )}
        end
      end
    end
  end

  # ===========================================================================
  # Execution Tool Implementations
  # ===========================================================================

  defp execute_execute(args) do
    agent_id = Map.get(args, "agent_id")
    task_type = Map.get(args, "task_type")

    cond do
      is_nil(agent_id) ->
        {:error, error_response("INVALID_PARAMS", "agent_id is required")}

      is_nil(task_type) ->
        {:error, error_response("INVALID_PARAMS", "task_type is required")}

      not module_available?(mcp_bridge_module()) ->
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}

      true ->
        task = %{
          type: task_type,
          data: Map.get(args, "task_data", %{})
        }

        opts = [
          timeout: Map.get(args, "timeout", 30_000),
          priority: parse_priority(Map.get(args, "priority", "normal"))
        ]

        case mcp_bridge_module().execute_agent(agent_id, task, opts) do
          {:ok, result} ->
            {:ok, map_to_string_keys(result)}

          {:error, result} when is_map(result) ->
            {:error,
             error_response(
               "EXECUTION_FAILED",
               "Task execution failed",
               map_to_string_keys(result)
             )}

          {:error, reason} ->
            {:error,
             error_response("EXECUTION_FAILED", "Task execution failed: #{inspect(reason)}")}
        end
    end
  end

  defp execute_route(args) do
    requirements = Map.get(args, "requirements", [])
    task_type = Map.get(args, "task_type")

    cond do
      requirements == [] ->
        {:error,
         error_response("INVALID_PARAMS", "requirements is required and must be non-empty")}

      is_nil(task_type) ->
        {:error, error_response("INVALID_PARAMS", "task_type is required")}

      not module_available?(mcp_bridge_module()) ->
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}

      true ->
        task = %{
          requirements: requirements,
          type: task_type,
          data: Map.get(args, "task_data", %{})
        }

        opts = [
          timeout: Map.get(args, "timeout", 30_000)
        ]

        case mcp_bridge_module().route_task(task, opts) do
          {:ok, result} ->
            {:ok, map_to_string_keys(result)}

          {:error, {:no_capable_agents, caps}} ->
            {:error,
             error_response(
               "NO_CAPABLE_AGENTS",
               "No agents found with capabilities: #{inspect(caps)}"
             )}

          {:error, reason} ->
            {:error, error_response("ROUTING_FAILED", "Task routing failed: #{inspect(reason)}")}
        end
    end
  end

  defp execute_coordinate(args) do
    workflow_spec = Map.get(args, "workflow", [])

    if workflow_spec == [] do
      {:error, error_response("INVALID_PARAMS", "workflow is required and must be non-empty")}
    else
      if not module_available?(mcp_bridge_module()) do
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
      else
        # Convert workflow spec to tuple format
        workflow =
          Enum.map(workflow_spec, fn step ->
            step_name = Map.get(step, "step_name", "unknown") |> String.to_existing_atom()
            agent_id = Map.get(step, "agent_id", "unknown")
            params = Map.get(step, "params", %{})
            {step_name, agent_id, params}
          end)

        case mcp_bridge_module().coordinate_workflow(workflow) do
          {:ok, result} ->
            {:ok, map_to_string_keys(result)}

          {:error, result} when is_map(result) ->
            {:error,
             error_response(
               "COORDINATION_FAILED",
               "Workflow coordination failed",
               map_to_string_keys(result)
             )}

          {:error, reason} ->
            {:error,
             error_response(
               "COORDINATION_FAILED",
               "Workflow coordination failed: #{inspect(reason)}"
             )}
        end
      end
    end
  end

  # ===========================================================================
  # Monitoring Tool Implementations
  # ===========================================================================

  defp execute_status(args) do
    agent_id = Map.get(args, "agent_id")

    if is_nil(agent_id) do
      {:error, error_response("INVALID_PARAMS", "agent_id is required")}
    else
      if not module_available?(mcp_bridge_module()) do
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
      else
        include_metrics = Map.get(args, "include_metrics", false)

        case mcp_bridge_module().get_agent_status(agent_id, include_metrics) do
          {:ok, status} ->
            {:ok, map_to_string_keys(status)}

          {:error, {:agent_not_found, _}} ->
            {:error, error_response("AGENT_NOT_FOUND", "Agent not found: #{agent_id}")}

          {:error, reason} ->
            {:error, error_response("STATUS_FAILED", "Failed to get status: #{inspect(reason)}")}
        end
      end
    end
  end

  defp execute_health(args) do
    agent_id = Map.get(args, "agent_id")

    if is_nil(agent_id) do
      {:error, error_response("INVALID_PARAMS", "agent_id is required")}
    else
      if not module_available?(mcp_bridge_module()) do
        {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
      else
        case mcp_bridge_module().check_agent_health(agent_id) do
          {:ok, health} ->
            {:ok, map_to_string_keys(health)}

          {:error, {:agent_not_found, _}} ->
            {:error, error_response("AGENT_NOT_FOUND", "Agent not found: #{agent_id}")}

          {:error, reason} ->
            {:error,
             error_response("HEALTH_CHECK_FAILED", "Health check failed: #{inspect(reason)}")}
        end
      end
    end
  end

  defp execute_mycelium_state(_args) do
    if not module_available?(mcp_bridge_module()) do
      {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
    else
      case mcp_bridge_module().get_mycelium_state() do
        {:ok, state} ->
          {:ok, map_to_string_keys(state)}

        {:error, reason} ->
          {:error,
           error_response(
             "MYCELIUM_STATE_FAILED",
             "Failed to get mycelium state: #{inspect(reason)}"
           )}
      end
    end
  end

  defp execute_system_health(_args) do
    if not module_available?(mcp_bridge_module()) do
      {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
    else
      case mcp_bridge_module().get_system_health() do
        {:ok, health} ->
          {:ok, map_to_string_keys(health)}

        {:error, reason} ->
          {:error,
           error_response(
             "SYSTEM_HEALTH_FAILED",
             "Failed to get system health: #{inspect(reason)}"
           )}
      end
    end
  end

  defp execute_statistics(_args) do
    if not module_available?(mcp_bridge_module()) do
      {:error, error_response("MODULE_NOT_AVAILABLE", "PrismaticAgents.MCPBridge not loaded")}
    else
      case mcp_bridge_module().get_statistics() do
        {:ok, stats} ->
          {:ok, map_to_string_keys(stats)}

        {:error, reason} ->
          {:error,
           error_response("STATISTICS_FAILED", "Failed to get statistics: #{inspect(reason)}")}
      end
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  # Use runtime module resolution to avoid compile-time dependency
  # Using Module.concat/1 defers module resolution to runtime
  defp mcp_bridge_module do
    Module.concat([PrismaticAgents, MCPBridge])
  end

  defp module_available?(module) do
    Code.ensure_loaded?(module)
  end

  defp build_list_opts(args) do
    opts = []

    opts =
      case Map.get(args, "status") do
        nil -> opts
        "all" -> opts
        status -> Keyword.put(opts, :status, String.to_existing_atom(status))
      end

    opts =
      case Map.get(args, "type") do
        nil -> opts
        type -> Keyword.put(opts, :type, type)
      end

    opts =
      case Map.get(args, "limit") do
        nil -> opts
        limit when is_integer(limit) -> Keyword.put(opts, :limit, limit)
        _ -> opts
      end

    opts
  end

  defp parse_priority("low"), do: :low
  defp parse_priority("normal"), do: :normal
  defp parse_priority("high"), do: :high
  defp parse_priority("critical"), do: :critical
  defp parse_priority(_), do: :normal

  defp wrap_response({:ok, data}, tool_name, execution_time_ms) do
    {:ok,
     %{
       "success" => true,
       "data" => data,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name,
         "version" => @vsn
       }
     }}
  end

  defp wrap_response({:error, error}, tool_name, execution_time_ms) do
    {:error,
     %{
       "success" => false,
       "error" => error,
       "metadata" => %{
         "timestamp" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
         "execution_time_ms" => Float.round(execution_time_ms, 2),
         "operation" => tool_name
       }
     }}
  end

  defp error_response(code, message, details \\ %{}) do
    %{
      "code" => code,
      "message" => message,
      "details" => details
    }
  end

  defp map_to_string_keys(map) when is_map(map) do
    Map.new(map, fn
      {k, v} when is_atom(k) -> {Atom.to_string(k), map_to_string_keys(v)}
      {k, v} when is_binary(k) -> {k, map_to_string_keys(v)}
      {k, v} -> {inspect(k), map_to_string_keys(v)}
    end)
  end

  defp map_to_string_keys(list) when is_list(list) do
    Enum.map(list, &map_to_string_keys/1)
  end

  defp map_to_string_keys(other), do: other
end
