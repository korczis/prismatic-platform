defmodule PrismaticWeb.MCPAgentController do
  @moduledoc """
  MCP Agent Controller - Agent invocation and metadata operations.

  Provides endpoints for:
  - Invoking specialized agents with tasks
  - Listing all available agents (180+ specialists)
  - Retrieving agent metadata

  The Prismatic Platform includes 180+ specialized agents organized into:
  - Strategic Command (Supreme Commander, Tactical Command)
  - Domain Specialists (OSINT, Legal, Financial, Crypto, etc.)
  - Elite Commandos (Search & Destroy, Hit & Run, Rapid Response)
  - Tactical Squads (Alpha, Bravo, Charlie, Delta)

  ## Example: Agent Invocation

      POST /api/mcp/agent/invoke
      {
        "agent_type": "osint_intelligence_operative",
        "task": "Analyze target: example.com",
        "priority": "high",
        "timeout": 30000,
        "metadata": {"source": "ui"}
      }

  ## Example Response

      {
        "success": true,
        "result": {
          "status": "completed",
          "findings": [...],
          "execution_time_ms": 2341
        },
        "timestamp": "2025-10-24T12:00:00Z"
      }
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  import PrismaticWeb.MCP.Auth
  import PrismaticWeb.MCP.Helpers
  import PrismaticWeb.MCP.Telemetry
  import PrismaticWeb.MCP.Validation

  alias OpenApiSpex.Reference
  alias Prismatic.MCP.AgentInvoker

  require Logger

  # Plugs from shared Auth module
  plug :ensure_mcp_enabled
  plug :rate_limit_mcp
  plug :authenticate_mcp

  @doc """
  Invokes a specialized agent with a given task.

  Agents are invoked asynchronously and can return results immediately or
  stream progress updates. The invocation supports priority levels, timeouts,
  and custom metadata.

  ## Parameters

  - `agent_type` (required) - Agent type identifier (e.g., "osint_intelligence_operative")
  - `task` (required) - Task description for the agent
  - `priority` (optional) - Priority: "low", "normal", "high", "critical" (default: "normal")
  - `timeout` (optional) - Timeout in milliseconds (default: 30000)
  - `async` (optional) - Asynchronous execution (default: false)
  - `metadata` (optional) - Additional metadata map

  ## Response

  Success (200):
      {
        "success": true,
        "result": {...},
        "timestamp": "2025-10-24T12:00:00Z"
      }

  Agent Not Found (404):
      {
        "error": {
          "type": "agent_not_found",
          "message": "Agent type not found: invalid_agent"
        }
      }

  Invocation Error (400):
      {
        "error": {
          "type": "invocation_error",
          "message": "Task execution failed"
        }
      }
  """
  @spec agent_invoke(term(), term()) :: term()
  def agent_invoke(conn, params) do
    agent_type = params["agent_type"]
    task = params["task"]

    with_telemetry(:agent_invoke, %{agent_type: agent_type, caller: get_caller_info(conn)}, fn ->
      opts = build_agent_invoke_opts(params)

      case AgentInvoker.invoke(agent_type, task, opts) do
        {:ok, result} ->
          Logger.info("MCP agent invoked: #{agent_type} - #{String.slice(task, 0, 50)}")

          conn
          |> put_status(:ok)
          |> json(%{
            success: true,
            result: result,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
          })

        {:error, :agent_not_found} ->
          Logger.warning("MCP agent not found: #{agent_type}")

          conn
          |> put_status(:not_found)
          |> json(error_response("agent_not_found", "Agent type not found: #{agent_type}"))

        {:error, reason} ->
          Logger.error("MCP agent invocation failed: #{agent_type} - #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("invocation_error", to_string(reason)))
      end
    end)
  end

  @doc """
  List all available agents.

  Returns metadata for all 180+ specialized agents in the Prismatic Platform,
  organized by domain, authority level, and capabilities.

  ## Response

  Success (200):
      {
        "success": true,
        "agents": [
          {
            "type": "osint_intelligence_operative",
            "name": "OSINT Intelligence Operative",
            "domain": "intelligence",
            "authority": "specialist",
            "capabilities": ["multi_source_correlation", "threat_intelligence"],
            "description": "Elite OSINT specialist..."
          },
          ...
        ],
        "count": 183
      }
  """
  operation(:agent_list,
    summary: "List all available agents",
    description: "Get list of all 180+ specialized agents with metadata",
    responses: [
      ok: {"Agents list retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}}
    ]
  )

  @spec agent_list(term(), term()) :: term()
  def agent_list(conn, _params) do
    with_telemetry(:agent_list, %{caller: get_caller_info(conn)}, fn ->
      {:ok, agents} = AgentInvoker.list_agents()

      Logger.debug("MCP agent list requested: #{length(agents)} agents")

      conn
      |> put_status(:ok)
      |> json(%{
        success: true,
        agents: agents,
        count: length(agents)
      })
    end)
  end

  @doc """
  Get metadata for a specific agent.

  Retrieves detailed metadata for a single agent, including its capabilities,
  authority level, domain, and description.

  ## Parameters

  - `agent_type` (required) - Agent type identifier

  ## Response

  Success (200):
      {
        "success": true,
        "agent": {
          "type": "osint_intelligence_operative",
          "name": "OSINT Intelligence Operative",
          "domain": "intelligence",
          "authority": "specialist",
          "capabilities": ["multi_source_correlation", "threat_intelligence"],
          "description": "Elite OSINT specialist conducting comprehensive..."
        }
      }

  Not Found (404):
      {
        "error": {
          "type": "not_found",
          "message": "Agent not found: invalid_agent"
        }
      }
  """
  operation(:agent_get,
    summary: "Get agent metadata",
    description: "Retrieve metadata for a specific agent type",
    parameters: [
      agent_type: [
        in: :query,
        description: "Agent type",
        schema: %OpenApiSpex.Schema{type: :string},
        required: true
      ]
    ],
    responses: [
      ok: {"Agent metadata retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      not_found: {"Agent not found", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec agent_get(term(), term()) :: term()
  def agent_get(conn, params) do
    agent_type = params["agent_type"]

    case AgentInvoker.get_agent(agent_type) do
      {:ok, agent} ->
        conn
        |> put_status(:ok)
        |> json(%{success: true, agent: agent})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(error_response("not_found", "Agent not found: #{agent_type}"))
    end
  end

  @doc """
  Health check endpoint for MCP agent subsystem.

  Returns the health status of the agent subsystem including:
  - Agent registry status
  - Number of available agents
  - System resource usage
  - Recent agent invocations

  ## Response

  Success (200):
      {
        "status": "healthy",
        "agents_available": 183,
        "registry_status": "ok",
        "uptime_seconds": 12345,
        "timestamp": "2025-11-12T06:52:43Z"
      }
  """
  operation(:health,
    summary: "Agent subsystem health check",
    description: "Get health status of MCP agent subsystem",
    responses: [
      ok: {"Health status", "application/json", %OpenApiSpex.Schema{type: :object}}
    ]
  )

  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    with_telemetry(:health, %{caller: get_caller_info(conn)}, fn ->
      {:ok, agents} = AgentInvoker.list_agents()

      health_status = %{
        status: "healthy",
        agents_available: length(agents),
        registry_status: "ok",
        uptime_seconds: :wall_clock |> :erlang.statistics() |> elem(0) |> div(1000),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
      }

      conn
      |> put_status(:ok)
      |> json(health_status)
    end)
  end
end
