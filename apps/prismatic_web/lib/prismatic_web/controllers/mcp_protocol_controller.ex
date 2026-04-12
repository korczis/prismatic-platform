defmodule PrismaticWeb.MCPProtocolController do
  @moduledoc """
  MCP Core Protocol Controller - Foundation MCP operations.

  Implements the core Model Context Protocol specification for Claude Code introspection
  and control. Provides the fundamental operations that enable MCP clients to understand
  and interact with the Prismatic Platform.

  ## Core Protocol Endpoints

  - **describe** - System manifest with complete capabilities overview
  - **state** - Real-time runtime state snapshot with metrics
  - **tools** - Complete tools registry with JSON schemas
  - **exec** - Secure tool execution with audit logging
  - **events** - Server-Sent Events stream for real-time updates
  - **jsonrpc** - Full JSON-RPC 2.0 protocol implementation

  ## MCP Protocol Overview

  The Model Context Protocol enables AI assistants like Claude Code to:
  - **Introspect** the running system (capabilities, state, tools)
  - **Execute** controlled operations with authorization and audit
  - **Stream** real-time events via Server-Sent Events
  - **Coordinate** through JSON-RPC 2.0 messaging

  ## Example: System Description

      GET /api/mcp/describe

      Response:
      {
        "ok": true,
        "data": {
          "system": {...},
          "agents": {...},
          "storage": {...},
          "osint": {...}
        },
        "generated_at": "2025-10-25T12:00:00Z"
      }

  ## Example: Tool Execution

      POST /api/mcp/exec
      {
        "tool": "system.health",
        "args": {},
        "dry_run": false,
        "timeout_ms": 30000
      }

      Response:
      {
        "ok": true,
        "execution_id": "exec_abc123...",
        "result": {...}
      }

  ## Example: Event Stream (SSE)

      GET /api/mcp/events?filter=system.*

      Stream response:
      id: evt_001
      event: system.health
      data: {"status": "healthy", "uptime": 3600}

      id: evt_002
      event: agent.started
      data: {"agent_id": "osint_001"}

  ## Security

  - Authentication required when configured
  - Tool execution requires additional authorization
  - Rate limiting: 120 requests/minute default
  - Comprehensive audit logging
  - Execution limits: Max 4 concurrent operations

  ## Performance

  - **describe**: Cached for 60 seconds
  - **state**: No caching (always fresh)
  - **tools**: Cached for 5 minutes
  - **exec**: Timeout configurable (default 30s, max 5min)
  - **events**: Long-lived SSE connection with keepalive
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  import PrismaticWeb.MCP.Auth
  import PrismaticWeb.MCP.Helpers
  import PrismaticWeb.MCP.Telemetry

  alias OpenApiSpex.Reference
  alias Prismatic.MCP.Events
  alias Prismatic.MCP.Manifest
  alias Prismatic.MCP.Server
  alias Prismatic.MCP.State

  require Logger

  # Plugs from shared Auth module
  plug :ensure_mcp_enabled
  plug :rate_limit_mcp
  plug :authenticate_mcp
  plug :authorize_mcp_exec when action in [:exec]

  tags(["MCP"])

  @doc """
  Get system manifest with comprehensive capabilities overview.

  Returns complete system description including:
  - System information (version, environment, uptime)
  - Agent capabilities (550+ agents)
  - Storage adapters (ETS, Ecto, Meilisearch, KuzuDB)
  - OSINT sources (27,000+ EU data sources)
  - Communication channels (PubSub, Blackboard)
  - Tool registry overview

  Cached for 60 seconds to optimize performance.
  """
  operation(:describe,
    summary: "Get System Manifest",
    description: """
    Returns comprehensive system manifest for Claude Code introspection.

    Provides complete system overview including:
    - **System Information**: Version, environment, node details, uptime
    - **Agent Capabilities**: 550+ agents, categories, active status
    - **Storage Adapters**: Available backends and capacity information
    - **OSINT Sources**: 27,000+ EU data sources and provider types
    - **Communication Channels**: PubSub topics, blackboard frames
    - **Tool Registry**: Available tools count and categories

    This endpoint enables Claude Code to understand the full system architecture
    and capabilities for intelligent development assistance.

    **Caching**: Response cached for 60 seconds to optimize performance.
    **Authentication**: Required when auth is enabled in configuration.
    **Rate Limiting**: Subject to 120 requests/minute default limit.
    """,
    responses: [
      ok:
        {"System manifest retrieved successfully", "application/json",
         %Reference{"$ref": "#/components/schemas/MCPResponse"}},
      internal_server_error:
        {"Failed to generate manifest", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec describe(term(), term()) :: term()
  def describe(conn, _params) do
    with_telemetry(:describe, %{caller: get_caller_info(conn)}, fn ->
      try do
        manifest = Manifest.generate()

        # Enrich manifest with canonical Executor capability summary
        all_tools = Prismatic.MCP.Executor.list_tools()
        read_only_count = Enum.count(all_tools, fn t -> t["name"] != "blackboard.write" end)

        executor_summary = %{
          executor: %{
            total_tools: length(all_tools),
            read_only_tools: read_only_count,
            mutating_tools: length(all_tools) - read_only_count,
            foundation_tools: 12,
            transports: ["stdio", "http"]
          }
        }

        enriched = Map.merge(manifest, executor_summary)

        conn
        |> put_resp_header("cache-control", "public, max-age=60")
        |> json(%{
          ok: true,
          data: enriched,
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
        })
      rescue
        error in [RuntimeError, ArgumentError, ErlangError] ->
          Logger.error("MCP describe failed: #{inspect(error)}")

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("internal_error", "Failed to generate system manifest"))
      end
    end)
  end

  @doc """
  Get runtime state snapshot with real-time metrics.

  Returns current system state with filtering options:
  - scope: all, system, agents, storage, blackboard
  - detail: minimal, normal, detailed

  No caching - always returns fresh data.
  """
  operation(:state,
    summary: "Get Runtime State Snapshot",
    description: """
    Returns comprehensive runtime state for system monitoring and debugging.

    Provides real-time system state including:
    - **System Metrics**: CPU usage, memory consumption, process counts
    - **Agent Status**: Active agents, executing tasks, recent completions
    - **Storage Health**: Adapter status, latency, operations per second
    - **Blackboard Activity**: Frame counts, subscriptions, recent activity

    **Scope Filtering**: Use `scope` parameter to limit response:
    - `all` (default): Complete system state
    - `system`: Only system metrics
    - `agents`: Only agent status
    - `storage`: Only storage health
    - `blackboard`: Only blackboard state

    **Detail Levels**: Use `detail` parameter to control verbosity:
    - `minimal`: Basic status indicators only
    - `normal` (default): Standard metrics
    - `detailed`: Full diagnostic information

    **No Caching**: Always returns fresh data for accurate monitoring.
    """,
    parameters: [
      scope: [
        in: :query,
        description: "Scope of state to include",
        schema: %OpenApiSpex.Schema{
          type: :string,
          enum: ["all", "system", "agents", "storage", "blackboard"],
          default: "all"
        }
      ],
      detail: [
        in: :query,
        description: "Level of detail to include",
        schema: %OpenApiSpex.Schema{
          type: :string,
          enum: ["minimal", "normal", "detailed"],
          default: "normal"
        }
      ]
    ],
    responses: [
      ok:
        {"Runtime state retrieved successfully", "application/json",
         %Reference{"$ref": "#/components/schemas/MCPResponse"}},
      internal_server_error:
        {"Failed to generate state snapshot", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec state(term(), term()) :: term()
  def state(conn, params) do
    with_telemetry(:state, %{caller: get_caller_info(conn)}, fn ->
      try do
        # Parse scope and detail parameters with safe atom conversion
        scope = parse_scope(Map.get(params, "scope", "all"))
        detail = parse_detail(Map.get(params, "detail", "normal"))

        case State.snapshot(scope: scope, detail: detail) do
          {:ok, state_data} ->
            conn
            |> put_resp_header("cache-control", "no-cache")
            |> json(%{
              ok: true,
              data: state_data,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime(),
              scope: to_string(scope),
              detail: to_string(detail)
            })

          {:error, reason} ->
            Logger.error("MCP state failed: #{inspect(reason)}")

            conn
            |> put_status(:internal_server_error)
            |> json(error_response("state_snapshot_failed", "Failed to generate state snapshot: #{inspect(reason)}"))
        end
      rescue
        error ->
          Logger.error("MCP state exception: #{Exception.message(error)}")

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("internal_error", "Failed to generate state snapshot"))
      end
    end)
  end

  @doc """
  Get complete tools registry with JSON schemas.

  Returns all available tools with:
  - Tool definitions and descriptions
  - Input/output JSON schemas
  - Usage examples
  - Permission requirements
  - Category organization

  Cached for 5 minutes.
  """
  operation(:tools,
    summary: "Get Tools Registry",
    description: """
    Returns complete registry of available tools with JSON schemas.

    Provides comprehensive tool catalog including:
    - **Tool Definitions**: Name, description, category for each tool
    - **Input Schemas**: JSON Schema validation for tool arguments
    - **Output Schemas**: Expected response structure validation
    - **Examples**: Working examples for each tool with sample I/O
    - **Permissions**: Required permissions for tool execution
    - **Categories**: Tools organized by functional area

    **Tool Categories Available**:
    - `system`: Health checks, metrics, diagnostics
    - `osint`: Intelligence gathering and analysis
    - `agents`: Multi-agent coordination and management
    - `storage`: Data operations and adapter management
    - `investigations`: Due diligence and research workflows

    **Caching**: Registry cached for 5 minutes as tools rarely change.
    **Validation**: All tools include comprehensive JSON Schema validation.
    """,
    responses: [
      ok:
        {"Tools registry retrieved successfully", "application/json",
         %Reference{"$ref": "#/components/schemas/MCPResponse"}},
      internal_server_error:
        {"Failed to generate tools registry", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec tools(term(), term()) :: term()
  def tools(conn, _params) do
    with_telemetry(:tools, %{caller: get_caller_info(conn)}, fn ->
      # Canonical: use Executor.list_tools which collects Foundation 12 + all legacy tools
      all_tools = Prismatic.MCP.Executor.list_tools()

      conn
      |> put_resp_header("cache-control", "public, max-age=300")
      |> json(%{
        ok: true,
        data: %{
          tools: all_tools,
          count: length(all_tools)
        },
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
      })
    end)
  end

  @doc """
  Get metadata for a single tool by name.

  Returns the tool's full metadata including safety classification,
  authorization requirements, and schema information.

  ## Parameters

  - `name` - Tool name (e.g. "platform.describe", "runtime.health")

  ## Response (200)

      %{
        "ok" => true,
        "data" => %{
          "name" => "platform.describe",
          "summary" => "Return platform identity...",
          "category" => "platform",
          "read_only" => true,
          ...
        }
      }

  ## Response (404)

      %{"error" => %{"type" => "not_found", "message" => "Tool not found: foo"}}
  """
  @spec tool_detail(term(), term()) :: term()
  def tool_detail(conn, %{"name" => name}) do
    case Prismatic.MCP.Executor.tool_metadata(name) do
      {:ok, meta} ->
        conn
        |> put_resp_header("cache-control", "public, max-age=300")
        |> json(%{
          ok: true,
          data: meta,
          generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
        })

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: %{type: "not_found", message: "Tool not found: #{name}"}})
    end
  end

  @doc """
  Execute tool with authorization and audit logging.

  Supports:
  - Dry run mode for execution planning
  - Timeout configuration (default 30s, max 5min)
  - Concurrency control (max 4 concurrent)
  - Complete audit trail
  - Request/response validation

  Returns execution ID for tracking.
  """
  operation(:exec,
    summary: "Execute Tool",
    description: """
    Execute authorized tools with comprehensive audit logging and security controls.

    **Execution Process**:
    1. **Validation**: Tool name and arguments validated against registry
    2. **Authorization**: Permissions checked for tool execution
    3. **Concurrency Control**: Maximum 4 concurrent executions enforced
    4. **Audit Logging**: All attempts logged with full context
    5. **Execution**: Tool executed with timeout and monitoring
    6. **Response**: Results or error returned with execution ID

    **Dry Run Mode**: Set `dry_run: true` to get execution plan without running.
    Returns estimated steps, duration, and required permissions.

    **Security Features**:
    - Tool whitelist validation
    - Permission-based authorization
    - Rate limiting and concurrency controls
    - Complete audit trail with caller information
    - Request/response validation against schemas

    **Timeout Configuration**: Default 30 seconds, maximum 5 minutes.
    **Execution ID**: Unique identifier returned for tracking and auditing.
    """,
    request_body:
      {"Tool execution request", "application/json", %Reference{"$ref": "#/components/schemas/MCPExecRequest"}},
    responses: [
      ok:
        {"Tool executed successfully", "application/json", %Reference{"$ref": "#/components/schemas/MCPExecResponse"}},
      bad_request:
        {"Invalid tool or arguments", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      unauthorized:
        {"Authentication required", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      forbidden: {"Insufficient permissions", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      not_found: {"Tool not found", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      request_timeout: {"Execution timed out", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      too_many_requests:
        {"Concurrency limit reached", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      internal_server_error:
        {"Execution failed", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec exec(term(), term()) :: term()
  def exec(conn, params) do
    tool = Map.get(params, "tool")
    args = Map.get(params, "args", %{})
    dry_run = Map.get(params, "dry_run", false)

    # Canonical: delegate to Prismatic.MCP.Executor for unified pipeline.
    # The Executor handles: validation, authorization, timeout, audit, telemetry.
    executor_opts = [
      source: :http,
      caller: get_caller_info(conn),
      dry_run: dry_run
    ]

    case Prismatic.MCP.Executor.execute(tool, args, executor_opts) do
      {:ok, envelope} ->
        response = %{
          ok: true,
          execution_id: envelope.audit_id,
          dry_run: dry_run,
          tool: tool,
          duration_ms: envelope.duration_ms
        }

        response =
          if dry_run do
            Map.put(response, :plan, envelope.data)
          else
            Map.put(response, :result, envelope.data)
          end

        json(conn, response)

      {:error, envelope} ->
        error_detail = List.first(envelope.errors) || %{code: "UNKNOWN", message: "Unknown error"}

        status =
          case error_detail[:code] do
            "TOOL_NOT_FOUND" -> :not_found
            "DANGEROUS_TOOL_BLOCKED" -> :forbidden
            "INSUFFICIENT_SCOPE" -> :forbidden
            "TIMEOUT" -> :gateway_timeout
            "DRY_RUN" -> :ok
            _ -> :unprocessable_entity
          end

        if status == :ok do
          json(conn, %{ok: true, execution_id: envelope.audit_id, dry_run: true, plan: "Validation passed"})
        else
          conn
          |> put_status(status)
          |> json(%{
            error: %{
              type: error_detail[:code],
              message: error_detail[:message],
              execution_id: envelope.audit_id
            }
          })
        end
    end
  end

  @doc """
  Stream real-time events via Server-Sent Events (SSE).

  Features:
  - Live system events via Phoenix.PubSub
  - Reconnection support with Last-Event-ID
  - Automatic keepalive every 15 seconds
  - Event filtering by type or source
  - Standard SSE format compliance

  Event types: system.*, agent.*, storage.*, osint.*, mcp.*
  """
  operation(:events,
    summary: "Event Stream (Server-Sent Events)",
    description: """
    Real-time event stream using Server-Sent Events (SSE) protocol.

    **Event Stream Features**:
    - **Real-time Updates**: Live system events via Phoenix.PubSub multiplexing
    - **Reconnection Support**: Last-Event-ID header for seamless reconnection
    - **Heartbeat Keepalive**: Automatic keepalive every 15 seconds
    - **Event Filtering**: Optional filtering by event type or source
    - **Proper SSE Format**: Standard id/event/data format compliance

    **Available Event Types**:
    - `system.*`: System health, metrics, status changes
    - `agent.*`: Agent lifecycle, task execution, coordination
    - `storage.*`: Storage operations, health, performance
    - `osint.*`: Intelligence operations, report generation
    - `mcp.*`: MCP-specific events, tool executions

    **Connection Management**:
    - Automatic client ID assignment for tracking
    - Connection cleanup on client disconnect
    - Graceful handling of network interruptions

    **Headers Required**:
    - `Accept: text/event-stream` for proper SSE handling
    - `Last-Event-ID: <id>` for reconnection (optional)

    **CORS**: Enabled for cross-origin access during development.
    """,
    parameters: [
      filter: [
        in: :query,
        description: "Event type filter (e.g., 'system', 'agent.*', 'mcp.exec')",
        schema: %OpenApiSpex.Schema{type: :string, example: "system.*"}
      ]
    ],
    responses: [
      ok:
        {"Event stream started", "text/event-stream",
         %OpenApiSpex.Schema{type: :string, description: "Server-Sent Events stream"}},
      internal_server_error:
        {"Failed to start event stream", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec events(term(), term()) :: term()
  def events(conn, params) do
    client_id = generate_client_id()
    last_event_id = get_last_event_id(conn)

    with_telemetry(:events, %{client_id: client_id, last_event_id: last_event_id}, fn ->
      try do
        conn =
          conn
          |> put_resp_content_type("text/event-stream")
          |> put_resp_header("cache-control", "no-cache")
          |> put_resp_header("connection", "keep-alive")
          |> put_resp_header("access-control-allow-origin", "*")
          |> send_chunked(200)

        # Start the SSE stream
        Events.start_stream(conn, client_id, last_event_id, params)
      rescue
        error ->
          Logger.error("MCP events failed: #{inspect(error)}")

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("internal_error", "Failed to start event stream"))
      end
    end)
  end

  @doc """
  SSE stream endpoint (alias for events).
  """
  def stream(conn, params), do: events(conn, params)

  @doc """
  Complete MCP protocol via JSON-RPC 2.0.

  Implements full Model Context Protocol specification with:
  - initialize - Session capability negotiation
  - ping - Health check
  - tools/list - Get all tools
  - tools/call - Execute a tool
  - introspect/* - BEAM VM introspection methods

  Follows JSON-RPC 2.0 specification.
  """
  operation(:jsonrpc,
    summary: "JSON-RPC 2.0 Endpoint (Full MCP Protocol)",
    description: """
    Complete Model Context Protocol implementation via JSON-RPC 2.0.

    **Protocol Specification**: https://modelcontextprotocol.io

    This endpoint exposes ALL Elixir/BEAM capabilities through MCP protocol:
    - **Tools** - 22+ tools including introspection, blackboard, agents, storage
    - **Resources** - Context resources for LLM assistance
    - **Prompts** - 27k+ prompt library integration
    - **Sampling** - LLM integration via Orchestrator
    - **Introspection** - Full BEAM VM capabilities (:code, :beam_lib, etc.)

    **Supported Methods**:
    - `initialize` - Start MCP session with capability negotiation
    - `ping` - Health check
    - `tools/list` - Get all available tools
    - `tools/call` - Execute a tool
    - `introspect/modules` - List all loaded Elixir/Erlang modules
    - `introspect/module/analyze` - Deep module analysis
    - `introspect/supervision_tree` - Get supervision hierarchy
    - `introspect/processes` - List GenServer processes
    - `introspect/dependencies` - Module dependency graph
    - `introspect/code_path` - Code path and application info

    **JSON-RPC 2.0 Format**:
    ```json
    {
      "jsonrpc": "2.0",
      "id": 1,
      "method": "tools/list",
      "params": {}
    }
    ```

    **Response**:
    ```json
    {
      "jsonrpc": "2.0",
      "id": 1,
      "result": {"tools": [...]}
    }
    ```

    **Error Response**:
    ```json
    {
      "jsonrpc": "2.0",
      "id": 1,
      "error": {
        "code": -32601,
        "message": "Method not found"
      }
    }
    ```
    """,
    request_body:
      {"JSON-RPC 2.0 request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:jsonrpc, :method],
         properties: %{
           jsonrpc: %OpenApiSpex.Schema{type: :string, enum: ["2.0"]},
           id: %OpenApiSpex.Schema{
             oneOf: [
               %OpenApiSpex.Schema{type: :string},
               %OpenApiSpex.Schema{type: :integer},
               %OpenApiSpex.Schema{type: :null}
             ]
           },
           method: %OpenApiSpex.Schema{type: :string, example: "tools/list"},
           params: %OpenApiSpex.Schema{type: :object}
         },
         example: %{
           "jsonrpc" => "2.0",
           "id" => 1,
           "method" => "tools/list",
           "params" => %{}
         }
       }},
    responses: [
      ok:
        {"JSON-RPC 2.0 response", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           required: [:jsonrpc],
           properties: %{
             jsonrpc: %OpenApiSpex.Schema{type: :string},
             id: %OpenApiSpex.Schema{
               oneOf: [%OpenApiSpex.Schema{type: :string}, %OpenApiSpex.Schema{type: :integer}]
             },
             result: %OpenApiSpex.Schema{type: :object},
             error: %OpenApiSpex.Schema{
               type: :object,
               properties: %{
                 code: %OpenApiSpex.Schema{type: :integer},
                 message: %OpenApiSpex.Schema{type: :string},
                 data: %OpenApiSpex.Schema{type: :object}
               }
             }
           }
         }},
      bad_request:
        {"Invalid JSON-RPC 2.0 request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec jsonrpc(term(), term()) :: term()
  def jsonrpc(conn, params) do
    with_telemetry(:jsonrpc, %{caller: get_caller_info(conn)}, fn ->
      try do
        # Convert params map back to JSON for MCP.Server
        # (API pipeline already parsed JSON, but MCP.Server expects JSON string)
        body_json = Jason.encode!(params)

        # Pass JSON string to MCP.Server - returns JSON response string directly
        response_json = Server.handle_request(body_json)

        conn
        |> put_resp_content_type("application/json")
        |> send_resp(200, response_json)
      rescue
        error ->
          Logger.error("MCP JSON-RPC exception: #{inspect(error)}")

          conn
          |> put_status(:internal_server_error)
          |> json(error_response("internal_error", "Internal server error"))
      end
    end)
  end

  # Private helper functions

  # Safe atom parsing for scope parameter
  defp parse_scope("all"), do: :all
  defp parse_scope("system"), do: :system
  defp parse_scope("agents"), do: :agents
  defp parse_scope("storage"), do: :storage
  defp parse_scope("blackboard"), do: :blackboard
  defp parse_scope(_), do: :all

  # Safe atom parsing for detail parameter
  defp parse_detail("minimal"), do: :minimal
  defp parse_detail("normal"), do: :normal
  defp parse_detail("detailed"), do: :detailed
  defp parse_detail(_), do: :normal
end
