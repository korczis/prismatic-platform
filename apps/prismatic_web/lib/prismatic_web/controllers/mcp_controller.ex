defmodule PrismaticWeb.McpController do
  @moduledoc """
  Model Context Protocol (MCP) API controller for Claude Code introspection and control.

  This controller implements the MCP specification allowing Claude Code to:
  - Introspect the running Prismatic instance (describe, state, tools)
  - Execute controlled operations (exec)
  - Stream real-time events (events via SSE)

  ## Endpoints

  - `GET /api/mcp/describe` - System manifest and capabilities
  - `GET /api/mcp/state` - Runtime state and metrics snapshot
  - `GET /api/mcp/tools` - Available tools registry with schemas
  - `POST /api/mcp/exec` - Execute tools with authorization and audit
  - `GET /api/mcp/events` - Server-Sent Events stream

  ## Authentication

  All endpoints require authentication when `require_auth: true` is configured.
  The `/exec` endpoint requires additional `mcp.exec` role/permission.

  ## Security

  - Rate limiting: 120 requests per minute by default
  - Execution limits: Maximum 4 concurrent executions
  - Audit logging: All operations are logged with telemetry
  - Feature flag: Can be disabled via configuration

  ## Examples

      # Get system description
      curl -H "Authorization: Bearer <token>" http://localhost:4000/api/mcp/describe

      # Execute a tool with dry-run
      curl -X POST -H "Authorization: Bearer <token>" \\
           -H "Content-Type: application/json" \\
           -d '{"tool": "system.health", "dry_run": true}' \\
           http://localhost:4000/api/mcp/exec

      # Stream events
      curl -H "Authorization: Bearer <token>" \\
           -H "Accept: text/event-stream" \\
           http://localhost:4000/api/mcp/events
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias OpenApiSpex.Reference
  alias Prismatic.MCP.Audit
  alias Prismatic.MCP.Auth
  alias Prismatic.MCP.Events
  alias Prismatic.MCP.Exec
  alias Prismatic.MCP.Manifest
  alias Prismatic.MCP.Server
  alias Prismatic.MCP.State
  alias Prismatic.MCP.Tools
  alias PrismaticCore.Auth.RateLimiterHelpers

  require Logger

  # alias PrismaticWeb.Schemas.MCPSchemas  # Currently unused

  # MCP service modules (to be implemented)

  # PrismaticCore authentication and rate limiting

  # Feature flag and rate limiting plugs
  plug :ensure_mcp_enabled
  plug :rate_limit_mcp
  plug :authenticate_mcp when action in [:describe, :state, :tools, :events, :exec, :jsonrpc]
  plug :authorize_mcp_exec when action in [:exec]

  tags(["MCP"])

  operation(:describe,
    summary: "Get System Manifest",
    description: """
    Returns comprehensive system manifest for Claude Code introspection.

    Provides complete system overview including:
    - **System Information**: Version, environment, node details, uptime
    - **Agent Capabilities**: 180+ agents, categories, active status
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

  def describe(conn, _params) do
    start_time = System.monotonic_time()

    emit_telemetry(:describe, :start, %{}, %{})

    try do
      manifest = Manifest.generate()

      duration = System.monotonic_time() - start_time
      emit_telemetry(:describe, :stop, %{duration: duration}, %{})

      conn
      |> put_resp_header("cache-control", "public, max-age=60")
      |> json(%{
        ok: true,
        data: manifest,
        generated_at: DateTime.to_iso8601(DateTime.utc_now())
      })
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:describe, :exception, %{duration: duration}, %{error: error})

        Logger.error("MCP describe failed: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            type: "internal_error",
            message: "Failed to generate system manifest"
          }
        })
    end
  end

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
        schema: %OpenApiSpex.Schema{type: :string, enum: ["minimal", "normal", "detailed"], default: "normal"}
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

  def state(conn, params) do
    start_time = System.monotonic_time()

    try do
      # Convert string params to atoms for scope and detail
      scope =
        params
        |> Map.get("scope", "all")
        |> String.to_existing_atom()

      detail =
        params
        |> Map.get("detail", "normal")
        |> String.to_existing_atom()

      emit_telemetry(:state, :start, %{}, %{scope: scope, detail: detail})

      case State.snapshot(scope: scope, detail: detail) do
        {:ok, state_data} ->
          duration = System.monotonic_time() - start_time
          emit_telemetry(:state, :stop, %{duration: duration}, %{scope: scope, detail: detail})

          conn
          |> put_resp_header("cache-control", "no-cache")
          |> json(%{
            ok: true,
            data: state_data,
            timestamp: DateTime.to_iso8601(DateTime.utc_now()),
            scope: to_string(scope),
            detail: to_string(detail)
          })

        {:error, reason} ->
          duration = System.monotonic_time() - start_time
          emit_telemetry(:state, :exception, %{duration: duration}, %{error: reason})

          Logger.error("MCP state failed: #{inspect(reason)}")

          conn
          |> put_status(:internal_server_error)
          |> json(%{
            error: %{
              type: "state_snapshot_failed",
              message: "Failed to generate state snapshot: #{inspect(reason)}"
            }
          })
      end
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:state, :exception, %{duration: duration}, %{error: error})

        Logger.error("MCP state exception: #{Exception.message(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            type: "internal_error",
            message: "Failed to generate state snapshot"
          }
        })
    end
  end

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

  def tools(conn, _params) do
    start_time = System.monotonic_time()

    emit_telemetry(:tools, :start, %{}, %{})

    try do
      tools_registry = Tools.registry()

      duration = System.monotonic_time() - start_time
      emit_telemetry(:tools, :stop, %{duration: duration}, %{tool_count: length(tools_registry)})

      conn
      |> put_resp_header("cache-control", "public, max-age=300")
      |> json(%{
        ok: true,
        data: %{
          tools: tools_registry,
          count: length(tools_registry)
        },
        generated_at: DateTime.to_iso8601(DateTime.utc_now())
      })
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:tools, :exception, %{duration: duration}, %{error: error})

        Logger.error("MCP tools failed: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            type: "internal_error",
            message: "Failed to generate tools registry"
          }
        })
    end
  end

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
      ok: {"Tool executed successfully", "application/json", %Reference{"$ref": "#/components/schemas/MCPExecResponse"}},
      bad_request: {"Invalid tool or arguments", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      unauthorized: {"Authentication required", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      forbidden: {"Insufficient permissions", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      not_found: {"Tool not found", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      request_timeout: {"Execution timed out", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      too_many_requests:
        {"Concurrency limit reached", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      internal_server_error: {"Execution failed", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  def exec(conn, params) do
    start_time = System.monotonic_time()
    execution_id = generate_execution_id()

    tool = Map.get(params, "tool")
    args = Map.get(params, "args", %{})
    dry_run = Map.get(params, "dry_run", false)
    timeout_ms = Map.get(params, "timeout_ms", 30_000)

    emit_telemetry(:exec, :start, %{}, %{
      tool: tool,
      dry_run: dry_run,
      execution_id: execution_id
    })

    # Audit log the request
    Audit.log_exec_request(execution_id, %{
      tool: tool,
      args: args,
      dry_run: dry_run,
      caller: get_caller_info(conn),
      timestamp: DateTime.utc_now()
    })

    try do
      case Exec.execute(tool, args, dry_run: dry_run, timeout: timeout_ms, execution_id: execution_id) do
        {:ok, result} ->
          duration = System.monotonic_time() - start_time

          emit_telemetry(:exec, :stop, %{duration: duration}, %{
            tool: tool,
            dry_run: dry_run,
            execution_id: execution_id,
            success: true
          })

          Audit.log_exec_success(execution_id, result)

          response = %{
            ok: true,
            execution_id: execution_id,
            dry_run: dry_run,
            tool: tool
          }

          response =
            if dry_run do
              Map.put(response, :plan, result)
            else
              Map.put(response, :result, result)
            end

          json(conn, response)

        {:error, reason} ->
          duration = System.monotonic_time() - start_time

          emit_telemetry(:exec, :stop, %{duration: duration}, %{
            tool: tool,
            dry_run: dry_run,
            execution_id: execution_id,
            success: false
          })

          Audit.log_exec_error(execution_id, reason)

          conn
          |> put_status(determine_error_status(reason))
          |> json(%{
            error: %{
              type: classify_error(reason),
              message: format_error_message(reason),
              execution_id: execution_id
            }
          })
      end
    rescue
      error ->
        duration = System.monotonic_time() - start_time

        emit_telemetry(:exec, :exception, %{duration: duration}, %{
          tool: tool,
          execution_id: execution_id,
          error: error
        })

        Audit.log_exec_exception(execution_id, error)

        Logger.error("MCP exec failed: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            type: "internal_error",
            message: "Execution failed unexpectedly",
            execution_id: execution_id
          }
        })
    end
  end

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

  def events(conn, params) do
    start_time = System.monotonic_time()
    client_id = generate_client_id()

    last_event_id = get_last_event_id(conn)

    emit_telemetry(:events, :client_connected, %{}, %{
      client_id: client_id,
      last_event_id: last_event_id
    })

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
        duration = System.monotonic_time() - start_time

        emit_telemetry(:events, :exception, %{duration: duration}, %{
          client_id: client_id,
          error: error
        })

        Logger.error("MCP events failed: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            type: "internal_error",
            message: "Failed to start event stream"
          }
        })
    end
  end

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
             id: %OpenApiSpex.Schema{oneOf: [%OpenApiSpex.Schema{type: :string}, %OpenApiSpex.Schema{type: :integer}]},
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

  def jsonrpc(conn, params) do
    start_time = System.monotonic_time()

    emit_telemetry(:jsonrpc, :start, %{}, %{})

    try do
      # Convert params map back to JSON for MCP.Server
      # (API pipeline already parsed JSON, but MCP.Server expects JSON string)
      body_json = Jason.encode!(params)

      # Pass JSON string to MCP.Server
      case Server.handle_message(body_json) do
        {:ok, response_json} ->
          duration = System.monotonic_time() - start_time
          emit_telemetry(:jsonrpc, :stop, %{duration: duration}, %{})

          conn
          |> put_resp_content_type("application/json")
          |> send_resp(200, response_json)

        {:error, reason} ->
          duration = System.monotonic_time() - start_time
          emit_telemetry(:jsonrpc, :exception, %{duration: duration}, %{error: reason})

          Logger.error("MCP JSON-RPC failed: #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(%{
            error: %{
              type: "jsonrpc_error",
              message: "Failed to process JSON-RPC request",
              reason: inspect(reason)
            }
          })
      end
    rescue
      error ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:jsonrpc, :exception, %{duration: duration}, %{error: error})

        Logger.error("MCP JSON-RPC exception: #{inspect(error)}")

        conn
        |> put_status(:internal_server_error)
        |> json(%{
          error: %{
            type: "internal_error",
            message: "Internal server error"
          }
        })
    end
  end

  # Private helper functions

  defp ensure_mcp_enabled(conn, _opts) do
    if Application.get_env(:prismatic, :mcp)[:enabled] do
      conn
    else
      conn
      |> put_status(:not_found)
      |> json(%{error: %{type: "not_found", message: "MCP endpoint not available"}})
      |> halt()
    end
  end

  defp rate_limit_mcp(conn, _opts) do
    # Use multi-strategy rate limiting (user + IP)
    # - If authenticated: primary limit by user, secondary by IP (30% of user limit)
    # - If not authenticated: limit by IP only
    strategies = if conn.assigns[:mcp_user], do: [:user, :ip], else: [:ip]

    # MCP endpoints get 120 requests per minute (configurable)
    max_requests = Application.get_env(:prismatic, :mcp)[:rate_limit_max_requests] || 120

    case RateLimiterHelpers.rate_limit_request(conn, "mcp:api",
           strategies: strategies,
           max_requests: max_requests,
           window_ms: 60_000,
           user_multiplier: 1.0,
           ip_multiplier: 0.3,
           on_rate_limit: fn conn, _category, retry_after_ms ->
             # Log rate limit event
             Audit.log_rate_limit(%{
               user: conn.assigns[:mcp_user],
               endpoint: conn.request_path,
               limit_hit: true,
               retry_after_ms: retry_after_ms
             })

             # Return custom error response
             conn
             |> put_resp_header("retry-after", to_string(div(retry_after_ms, 1000)))
             |> put_resp_header("x-ratelimit-reset", to_string(System.system_time(:second) + div(retry_after_ms, 1000)))
             |> put_status(:too_many_requests)
             |> json(%{
               error: %{
                 type: "rate_limit_exceeded",
                 message: "Rate limit exceeded. Please retry after #{div(retry_after_ms, 1000)} seconds.",
                 retry_after_ms: retry_after_ms
               }
             })
             |> halt()
           end
         ) do
      :ok ->
        conn

      conn_with_error ->
        # Error response already set by on_rate_limit callback
        conn_with_error
    end
  end

  defp get_client_ip(conn) do
    # Try to get real IP from X-Forwarded-For header (if behind proxy)
    case Plug.Conn.get_req_header(conn, "x-forwarded-for") do
      [forwarded | _] ->
        # Take first IP in the chain
        forwarded
        |> String.split(",")
        |> List.first()
        |> String.trim()

      [] ->
        # Fallback to remote_ip
        conn.remote_ip
        |> :inet.ntoa()
        |> to_string()
    end
  end

  defp authenticate_mcp(conn, _opts) do
    require_auth = Application.get_env(:prismatic, :mcp)[:require_auth]

    if require_auth do
      case Auth.authenticate(conn) do
        {:ok, user_info} ->
          assign(conn, :mcp_user, user_info)

        {:error, _reason} ->
          conn
          |> put_status(:unauthorized)
          |> json(%{error: %{type: "unauthorized", message: "Authentication required"}})
          |> halt()
      end
    else
      conn
    end
  end

  defp authorize_mcp_exec(conn, _opts) do
    require_auth = Application.get_env(:prismatic, :mcp)[:require_auth]

    if require_auth do
      case Auth.authorize_exec(conn.assigns[:mcp_user]) do
        :ok ->
          conn

        {:error, _reason} ->
          conn
          |> put_status(:forbidden)
          |> json(%{error: %{type: "forbidden", message: "Insufficient permissions for exec"}})
          |> halt()
      end
    else
      # Bypass authorization when auth is disabled (test/dev environments)
      conn
    end
  end

  defp emit_telemetry(action, stage, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :mcp, action, stage],
      measurements,
      metadata
    )
  end

  defp generate_execution_id do
    "exec_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp generate_client_id do
    "client_" <> (8 |> :crypto.strong_rand_bytes() |> Base.encode16(case: :lower))
  end

  defp get_last_event_id(conn) do
    case get_req_header(conn, "last-event-id") do
      [id] -> id
      _ -> nil
    end
  end

  defp get_caller_info(conn) do
    %{
      ip: conn.remote_ip |> :inet.ntoa() |> to_string(),
      user_agent: conn |> get_req_header("user-agent") |> List.first(),
      user: conn.assigns[:mcp_user]
    }
  end

  defp determine_error_status(:unauthorized), do: :unauthorized
  defp determine_error_status(:forbidden), do: :forbidden
  defp determine_error_status(:not_found), do: :not_found
  defp determine_error_status(:invalid_tool), do: :bad_request
  defp determine_error_status(:invalid_args), do: :bad_request
  defp determine_error_status(:concurrency_limit), do: :too_many_requests
  defp determine_error_status(:timeout), do: :request_timeout
  defp determine_error_status(_), do: :internal_server_error

  defp classify_error(:unauthorized), do: "unauthorized"
  defp classify_error(:forbidden), do: "forbidden"
  defp classify_error(:not_found), do: "not_found"
  defp classify_error(:invalid_tool), do: "invalid_tool"
  defp classify_error(:invalid_args), do: "invalid_arguments"
  defp classify_error(:concurrency_limit), do: "concurrency_limit"
  defp classify_error(:timeout), do: "timeout"
  defp classify_error(_), do: "internal_error"

  defp format_error_message(:unauthorized), do: "Authentication required"
  defp format_error_message(:forbidden), do: "Insufficient permissions"
  defp format_error_message(:not_found), do: "Tool not found"
  defp format_error_message(:invalid_tool), do: "Invalid or unknown tool"
  defp format_error_message(:invalid_args), do: "Invalid arguments for tool"
  defp format_error_message(:concurrency_limit), do: "Maximum concurrent executions reached"
  defp format_error_message(:timeout), do: "Execution timed out"
  defp format_error_message(reason) when is_binary(reason), do: reason
  defp format_error_message(_), do: "An unexpected error occurred"

  # Diagnostic endpoints for healing system
  def compile_scan(conn, _params) do
    alias Prismatic.McpRunner
    alias Prismatic.Healing.Planner

    case McpRunner.run_command(:compile, timeout: 30_000) do
      {:ok, data} = result ->
        save_diag("compile", data)
        Planner.ingest_compile(result)
        json(conn, %{status: "success", data: data})
      {:error, error} ->
        save_diag("compile", error)
        json(conn, %{status: "error", error: error})
    end
  end

  def credo_scan(conn, _params) do
    alias Prismatic.McpRunner
    alias Prismatic.Healing.Planner

    case McpRunner.run_command(:credo, timeout: 30_000) do
      {:ok, data} = result ->
        save_diag("credo", data)
        Planner.ingest_credo(result)
        json(conn, %{status: "success", data: data})
      {:error, error} ->
        save_diag("credo", error)
        json(conn, %{status: "error", error: error})
    end
  end

  def tests_run(conn, _params) do
    alias Prismatic.McpRunner
    alias Prismatic.Healing.Planner

    case McpRunner.run_command(:tests, timeout: 30_000) do
      {:ok, data} = result ->
        save_diag("tests", data)
        Planner.ingest_tests(result)
        json(conn, %{status: "success", data: data})
      {:error, error} ->
        save_diag("tests", error)
        json(conn, %{status: "error", error: error})
    end
  end

  def routes_snapshot(conn, _params) do
    # Use BEAM introspection directly - instant response
    routes = Phoenix.Router.routes(PrismaticWeb.Router)
    |> Enum.map(fn route ->
      %{
        verb: route.verb |> to_string() |> String.upcase(),
        path: route.path,
        controller: route.plug |> inspect() |> String.replace("Elixir.", ""),
        action: route.plug_opts |> to_string(),
        helper: route.helper |> to_string()
      }
    end)
    |> Enum.sort_by(& &1.path)

    snapshot = %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      total_routes: length(routes),
      routes: routes
    }

    save_diag("routes_snapshot", snapshot)
    json(conn, %{status: "success", data: snapshot})
  end

  def routes_coverage(conn, _params) do
    # Use BEAM introspection + filesystem analysis
    routes = get_all_routes()
    test_files = find_all_test_files()
    coverage_data = analyze_coverage(routes, test_files)

    save_diag("routes_coverage", coverage_data)
    json(conn, %{status: "success", data: coverage_data})
  end

  def routes_scaffold(conn, _params) do
    # Scaffold generation via HTTP not recommended - use CLI instead
    routes = get_all_routes()
    test_files = find_all_test_files()
    coverage_data = analyze_coverage(routes, test_files)

    scaffold_info = %{
      message: "Use 'mix routes.scaffold' CLI task for file generation",
      uncovered_routes: coverage_data.uncovered_routes,
      missing_tests: coverage_data.missing_tests,
      note: "HTTP endpoint provides analysis only, CLI generates files"
    }

    save_diag("routes_scaffold", scaffold_info)
    json(conn, %{status: "success", data: scaffold_info})
  end

  # Helper functions for routes diagnostics using BEAM introspection
  defp get_all_routes do
    Phoenix.Router.routes(PrismaticWeb.Router)
    |> Enum.filter(fn route ->
      not is_nil(route.plug_opts) and route.plug_opts != :not_found
    end)
    |> Enum.map(fn route ->
      controller = route.plug |> inspect() |> String.replace("Elixir.", "")
      action = route.plug_opts |> to_string()

      %{
        verb: route.verb |> to_string() |> String.upcase(),
        path: route.path,
        controller: controller,
        action: action,
        test_key: "#{controller}##{action}"
      }
    end)
  end

  defp find_all_test_files do
    test_dirs = [
      "apps/prismatic_web/test",
      "test"
    ]

    test_dirs
    |> Enum.flat_map(fn dir ->
      if File.dir?(dir) do
        Path.wildcard("#{dir}/**/*_test.exs")
      else
        []
      end
    end)
    |> Enum.map(&File.read!/1)
  end

  defp analyze_coverage(routes, test_files) do
    test_content = Enum.join(test_files, "\n")

    routes_with_coverage = Enum.map(routes, fn route ->
      has_test = test_content =~ route.controller or
                 test_content =~ route.action or
                 test_content =~ route.path

      Map.put(route, :has_test, has_test)
    end)

    covered = Enum.count(routes_with_coverage, & &1.has_test)
    total = length(routes_with_coverage)
    percentage = if total > 0, do: Float.round(covered / total * 100, 2), else: 0.0

    missing_tests = Enum.reject(routes_with_coverage, & &1.has_test)

    %{
      total_routes: total,
      covered_routes: covered,
      uncovered_routes: total - covered,
      coverage_percentage: percentage,
      routes: routes_with_coverage,
      missing_tests: missing_tests,
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  def health(conn, _params) do
    json(conn, %{status: "healthy", timestamp: DateTime.utc_now()})
  end

  defp save_diag(kind, result) do
    dir = Path.join(["tmp","diag"])
    File.mkdir_p!(dir)
    ts = :os.system_time(:second)
    File.write!(Path.join(dir,"#{kind}-#{ts}.json"), Jason.encode!(result))
  end
end
