defmodule PrismaticWeb.Mcp.CoordinationController do
  @moduledoc """
  ✅ MANDATORY MCP COORDINATION CONTROLLER

  Implements Model Context Protocol (MCP) for agent coordination.
  Required by CLAUDE.md - all agent operations MUST use MCP for coordination.

  ## Endpoints

  - `GET /mcp/describe` - Discover MCP server capabilities
  - `GET /mcp/state` - Query current system and agent state
  - `GET /mcp/tools` - List available MCP tools
  - `POST /mcp/exec` - Execute agent deployment or coordination tasks
  - `GET /mcp/events` - SSE stream for real-time agent events
  - `POST /mcp/jsonrpc` - JSON-RPC 2.0 interface

  ## Real-time Integration

  This controller integrates with:
  - Phoenix PubSub (`mcp:agents`, `mcp:coordination`, `mcp:artifacts`)
  - MCP Blackboard (6 frames: agents, tasks, coordination, knowledge, artifacts, chat)
  - Live UI dashboards via LiveView

  ## Example Usage

  ```bash
  # Discover capabilities
  curl http://localhost:4000/mcp/describe

  # Register agent deployment
  curl -X POST http://localhost:4000/mcp/exec \\
    -H "Content-Type: application/json" \\
    -d '{"tool": "agent.deploy", "args": {"agent_name": "qa-specialist"}}'

  # Subscribe to agent events (SSE)
  curl -N http://localhost:4000/mcp/events?filter=agents
  ```
  """

  use PrismaticWeb, :controller

  alias Prismatic.MCP.Blackboard

  require Logger

  @doc """
  GET /mcp/describe - Discover MCP server capabilities

  Returns server metadata, available tools, and coordination features.
  """
  @spec describe(term(), term()) :: term()
  def describe(conn, _params) do
    capabilities = %{
      name: "Prismatic MCP Server",
      version: "1.0.0",
      protocol_version: "2024-11-05",
      capabilities: %{
        tools: true,
        logging: true,
        prompts: true,
        resources: true,
        sampling: false
      },
      server_info: %{
        name: "prismatic-platform",
        version: :prismatic |> Application.spec(:vsn) |> to_string()
      },
      coordination: %{
        pubsub_topics: ["mcp:system", "mcp:agents", "mcp:coordination", "mcp:artifacts"],
        blackboard_frames: ["agents", "tasks", "coordination", "shared_knowledge", "artifacts", "chat"],
        real_time_ui: true,
        inter_instance: true
      }
    }

    json(conn, capabilities)
  end

  @doc """
  GET /mcp/state - Query current system and agent state

  Returns active agents, tasks in progress, and system health.
  """
  @spec state(term(), term()) :: term()
  def state(conn, _params) do
    state = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      agents: get_active_agents(),
      tasks: get_active_tasks(),
      blackboard: get_blackboard_status(),
      system_health: get_system_health()
    }

    json(conn, state)
  end

  @doc """
  GET /mcp/tools - List available MCP tools

  Returns all tools available for agent coordination.
  """
  @spec tools(term(), term()) :: term()
  def tools(conn, _params) do
    tools = %{
      tools: [
        %{
          name: "agent.deploy",
          description: "Deploy specialized agent for task execution",
          inputSchema: %{
            type: "object",
            properties: %{
              agent_name: %{type: "string", description: "Agent type to deploy"},
              task: %{type: "string", description: "Task description"},
              coordinator: %{type: "string", description: "Coordinating instance"},
              estimated_duration: %{type: "string", description: "Estimated completion time"}
            },
            required: ["agent_name", "task"]
          }
        },
        %{
          name: "agent.complete",
          description: "Mark agent task as complete and share results",
          inputSchema: %{
            type: "object",
            properties: %{
              agent_name: %{type: "string"},
              status: %{type: "string", enum: ["success", "failure", "partial"]},
              artifacts: %{type: "array", items: %{type: "string"}},
              metrics: %{type: "object"}
            },
            required: ["agent_name", "status"]
          }
        },
        %{
          name: "coordination.request",
          description: "Request coordination with other agents or instances",
          inputSchema: %{
            type: "object",
            properties: %{
              task: %{type: "string"},
              required_capabilities: %{type: "array", items: %{type: "string"}},
              priority: %{type: "string", enum: ["low", "medium", "high", "critical"]}
            },
            required: ["task"]
          }
        }
      ]
    }

    json(conn, tools)
  end

  @doc """
  POST /mcp/exec - Execute agent deployment or coordination task

  Handles MCP tool execution and broadcasts via PubSub.
  """
  @spec exec(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def exec(conn, %{"tool" => tool_name, "args" => args}) do
    Logger.info("MCP exec: #{tool_name} with args: #{inspect(args)}")

    result =
      case tool_name do
        "agent.deploy" -> handle_agent_deploy(args)
        "agent.complete" -> handle_agent_complete(args)
        "coordination.request" -> handle_coordination_request(args)
        _ -> {:error, "Unknown tool: #{tool_name}"}
      end

    case result do
      {:ok, response} ->
        json(conn, %{success: true, result: response})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{success: false, error: reason})
    end
  end

  @doc """
  GET /mcp/events - SSE stream for real-time agent events

  Streams agent lifecycle, progress, and coordination events to clients.
  """
  @spec events(term(), term()) :: term()
  def events(conn, params) do
    filter = Map.get(params, "filter", "all")

    conn
    |> put_resp_content_type("text/event-stream")
    |> send_chunked(200)
    |> stream_events(filter)
  end

  @doc """
  POST /mcp/jsonrpc - JSON-RPC 2.0 interface for advanced operations

  Supports batch requests and full JSON-RPC 2.0 specification.
  """
  @spec jsonrpc(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def jsonrpc(conn, %{"jsonrpc" => "2.0", "method" => method, "params" => params, "id" => id}) do
    Logger.info("MCP JSON-RPC: #{method} with params: #{inspect(params)}")

    result =
      case method do
        "agent/list" -> list_agents()
        "agent/status" -> get_agent_status(params)
        "blackboard/read" -> read_blackboard_frame(params)
        "blackboard/write" -> write_blackboard_frame(params)
        _ -> {:error, %{code: -32_601, message: "Method not found"}}
      end

    case result do
      {:ok, response} ->
        json(conn, %{jsonrpc: "2.0", result: response, id: id})

      {:error, error} ->
        json(conn, %{jsonrpc: "2.0", error: error, id: id})
    end
  end

  # Private helper functions

  defp get_active_agents do
    # Query all agents from blackboard agents frame
    case Blackboard.query("agents") do
      {:ok, messages} -> Enum.map(messages, & &1.value)
      _ -> []
    end
  end

  defp get_active_tasks do
    # Query all tasks from blackboard tasks frame
    case Blackboard.query("tasks") do
      {:ok, messages} -> Enum.map(messages, & &1.value)
      _ -> []
    end
  end

  defp get_blackboard_status do
    %{
      frames: ["agents", "tasks", "coordination", "shared_knowledge", "artifacts", "chat"],
      status: "operational"
    }
  end

  defp get_system_health do
    %{
      status: "healthy",
      uptime_seconds: :wall_clock |> :erlang.statistics() |> elem(0) |> div(1000),
      memory_mb: :total |> :erlang.memory() |> div(1024 * 1024)
    }
  end

  defp handle_agent_deploy(%{"agent_name" => agent_name, "task" => task} = args) do
    # Register agent deployment in blackboard
    agent_data = %{
      agent_name: agent_name,
      task: task,
      coordinator: Map.get(args, "coordinator", "unknown"),
      estimated_duration: Map.get(args, "estimated_duration", "unknown"),
      status: "deploying",
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    # Write to blackboard agents frame using put/4
    case Blackboard.put("agents", agent_name, agent_data) do
      {:ok, _message} ->
        # Broadcast agent deployment event
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:agents",
          {:agent_deployed, agent_data}
        )

        {:ok, %{agent_id: agent_name, status: "deployed"}}

      error ->
        {:error, "Failed to register agent: #{inspect(error)}"}
    end
  end

  defp handle_agent_complete(%{"agent_name" => agent_name, "status" => status} = args) do
    # Update agent status in blackboard
    completion_data = %{
      agent_name: agent_name,
      status: status,
      artifacts: Map.get(args, "artifacts", []),
      metrics: Map.get(args, "metrics", %{}),
      completed_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    # Broadcast completion event
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:agents",
      {:agent_completed, completion_data}
    )

    # Share artifacts if any
    if artifacts = Map.get(args, "artifacts"), do: share_artifacts(agent_name, artifacts)

    {:ok, %{agent_id: agent_name, status: "completed"}}
  end

  defp handle_coordination_request(%{"task" => task} = args) do
    request_data = %{
      task: task,
      required_capabilities: Map.get(args, "required_capabilities", []),
      priority: Map.get(args, "priority", "medium"),
      requested_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    # Broadcast coordination request
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:coordination",
      {:coordination_request, request_data}
    )

    {:ok, %{request_id: generate_request_id(), status: "broadcast"}}
  end

  defp share_artifacts(agent_name, artifacts) do
    artifact_data = %{
      agent: agent_name,
      artifacts: artifacts,
      shared_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:artifacts",
      {:artifacts_shared, artifact_data}
    )
  end

  @spec stream_events(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp stream_events(conn, filter) do
    # Subscribe to appropriate PubSub topics based on filter
    topics =
      case filter do
        "agents" -> ["mcp:agents"]
        "coordination" -> ["mcp:coordination"]
        "artifacts" -> ["mcp:artifacts"]
        "all" -> ["mcp:system", "mcp:agents", "mcp:coordination", "mcp:artifacts"]
        _ -> ["mcp:system"]
      end

    Enum.each(topics, &Phoenix.PubSub.subscribe(Prismatic.PubSub, &1))

    # Send initial connection event
    chunk(conn, "event: connected\ndata: {\"status\": \"subscribed\", \"topics\": #{Jason.encode!(topics)}}\n\n")

    # Keep connection alive and stream events
    stream_loop(conn)
  end

  defp stream_loop(conn) do
    receive do
      {event_type, data} ->
        event_data = Jason.encode!(data)
        chunk(conn, "event: #{event_type}\ndata: #{event_data}\n\n")
        stream_loop(conn)
    after
      30_000 ->
        # Send keepalive ping every 30 seconds
        chunk(conn, ":keepalive\n\n")
        stream_loop(conn)
    end
  end

  defp list_agents do
    agents = get_active_agents()
    {:ok, agents}
  end

  defp get_agent_status(%{"agent_name" => agent_name}) do
    case Blackboard.get("agents", agent_name) do
      {:ok, message} ->
        {:ok, message.value}

      {:error, :not_found} ->
        {:error, %{code: -32_000, message: "Agent not found", data: agent_name}}

      error ->
        {:error, %{code: -32_000, message: "Failed to read agent status", data: error}}
    end
  end

  defp read_blackboard_frame(%{"frame" => frame_name}) do
    case Blackboard.query(frame_name) do
      {:ok, messages} ->
        # Convert messages to map keyed by message key
        data =
          Enum.reduce(messages, %{}, fn msg, acc ->
            Map.put(acc, msg.key, msg.value)
          end)

        {:ok, data}

      error ->
        {:error, %{code: -32_000, message: "Failed to read frame", data: error}}
    end
  end

  defp write_blackboard_frame(%{"frame" => frame_name, "key" => key, "value" => value}) do
    case Blackboard.put(frame_name, key, value) do
      {:ok, _message} -> {:ok, %{success: true}}
      error -> {:error, %{code: -32_000, message: "Failed to write frame", data: error}}
    end
  end

  defp generate_request_id do
    16 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower)
  end
end
