defmodule PrismaticWeb.McpController do
  @moduledoc """
  DEPRECATED: Use MCPProtocolController instead.

  This controller has been superseded by `PrismaticWeb.MCPProtocolController` which
  delegates to `Prismatic.MCP.Executor` for unified tool execution. All routes
  previously pointing to this controller have been removed from the router.

  This file is retained only because test files still reference it. It should be
  deleted once the test files are updated.

  ---

  Original: Model Context Protocol (MCP) API controller for Claude Code introspection and control.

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
  alias Prismatic.MCP.AgentInvoker
  alias Prismatic.MCP.Audit
  alias Prismatic.MCP.Auth
  alias Prismatic.MCP.Blackboard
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

  plug :authenticate_mcp
       when action in [
              :describe,
              :state,
              :tools,
              :events,
              :exec,
              :jsonrpc,
              :handshake,
              :pub,
              :sub,
              :unsub,
              :resources,
              :blackboard_put,
              :blackboard_get,
              :blackboard_query,
              :agent_invoke,
              :agent_list,
              :agent_get,
              :chat_post
            ]

  plug :authorize_mcp_exec when action in [:exec]

  tags(["MCP"])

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
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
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

  @spec state(term(), term()) :: term()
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
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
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

  @spec tools(term(), term()) :: term()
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
        generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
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
    start_time = System.monotonic_time()
    execution_id = generate_execution_id()

    tool = Map.get(params, "tool")
    args = Map.get(params, "args") || %{}
    dry_run = Map.get(params, "dry_run") || false
    timeout_ms = Map.get(params, "timeout_ms") || 30_000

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
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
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

  @spec events(term(), term()) :: term()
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

  @spec jsonrpc(term(), term()) :: term()
  def jsonrpc(conn, params) do
    start_time = System.monotonic_time()

    emit_telemetry(:jsonrpc, :start, %{}, %{})

    try do
      # Convert params map back to JSON for MCP.Server
      # (API pipeline already parsed JSON, but MCP.Server expects JSON string)
      body_json = Jason.encode!(params)

      # Pass JSON string to MCP.Server - returns JSON response string directly
      response_json = Server.handle_request(body_json)

      duration = System.monotonic_time() - start_time
      emit_telemetry(:jsonrpc, :stop, %{duration: duration}, %{})

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, response_json)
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

  @doc """
  MCP Handshake - Register Claude Code instance and receive instance_id.

  ## Request Body

      {
        "name": "claude-code-1",
        "host": "localhost:4000",
        "capabilities": ["code_generation", "testing", "debugging"]
      }

  ## Response

      {
        "instance_id": "mcp_instance_abc123",
        "capabilities": {...},
        "pubsub_topics": ["mcp:broadcast", "mcp:room:agents", ...],
        "heartbeat_interval_ms": 10000
      }
  """
  operation(:handshake,
    summary: "MCP Instance Handshake",
    description: "Register new Claude Code instance and receive configuration",
    request_body:
      {"Instance registration", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:name, :host],
         properties: %{
           name: %OpenApiSpex.Schema{type: :string, description: "Instance name"},
           host: %OpenApiSpex.Schema{type: :string, description: "Instance host:port"},
           capabilities: %OpenApiSpex.Schema{
             type: :array,
             items: %OpenApiSpex.Schema{type: :string},
             description: "Instance capabilities"
           }
         }
       }},
    responses: [
      ok:
        {"Instance registered successfully", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             instance_id: %OpenApiSpex.Schema{type: :string},
             capabilities: %OpenApiSpex.Schema{type: :object},
             pubsub_topics: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}},
             heartbeat_interval_ms: %OpenApiSpex.Schema{type: :integer}
           }
         }},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec handshake(term(), term()) :: term()
  def handshake(conn, params) do
    start_time = System.monotonic_time()
    emit_telemetry(:handshake, :start, %{}, %{})

    with {:ok, validated} <- validate_handshake_params(params),
         {:ok, instance_id} <- register_instance(validated) do
      duration = System.monotonic_time() - start_time
      emit_telemetry(:handshake, :stop, %{duration: duration}, %{instance_id: instance_id})

      mcp_config = Application.get_env(:prismatic, :mcp, %{})

      response = %{
        instance_id: instance_id,
        capabilities: get_system_capabilities(),
        pubsub_topics: get_available_topics(mcp_config),
        heartbeat_interval_ms: get_mcp_config_value(mcp_config, :heartbeat_interval_ms, 10_000)
      }

      conn
      |> put_status(:ok)
      |> json(response)
    else
      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:handshake, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "validation_error", message: to_string(reason)}})
    end
  end

  @doc """
  Publish message to PubSub topic.

  ## Request Body

      {
        "topic": "mcp:room:agents",
        "event_type": "task_completed",
        "data": {...},
        "correlation_id": "optional-correlation-id",
        "reply_to": "optional-reply-topic"
      }
  """
  operation(:pub,
    summary: "Publish to PubSub",
    description: "Publish event to specified PubSub topic",
    request_body:
      {"Publish request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:topic, :event_type, :data],
         properties: %{
           topic: %OpenApiSpex.Schema{type: :string},
           event_type: %OpenApiSpex.Schema{type: :string},
           data: %OpenApiSpex.Schema{type: :object},
           correlation_id: %OpenApiSpex.Schema{type: :string},
           reply_to: %OpenApiSpex.Schema{type: :string}
         }
       }},
    responses: [
      ok: {"Published successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec pub(term(), term()) :: term()
  def pub(conn, params) do
    start_time = System.monotonic_time()
    emit_telemetry(:pub, :start, %{topic: params["topic"]}, %{})

    with {:ok, topic} <- validate_topic(params["topic"]),
         {:ok, event} <- build_pubsub_event(params) do
      # Broadcast to PubSub
      event_type = Map.get(event, :event_type)
      Phoenix.PubSub.broadcast(Prismatic.PubSub, topic, {:pubsub_event, event_type, event})

      duration = System.monotonic_time() - start_time
      emit_telemetry(:pub, :stop, %{duration: duration, topic: topic}, %{})

      conn
      |> put_status(:ok)
      |> json(%{
        success: true,
        topic: topic,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })
    else
      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:pub, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "publish_error", message: to_string(reason)}})
    end
  end

  @doc """
  Subscribe to PubSub topic.

  ## Request Body

      {
        "topic": "mcp:room:agents",
        "instance_id": "mcp_instance_abc123"
      }
  """
  operation(:sub,
    summary: "Subscribe to PubSub",
    description: "Subscribe instance to PubSub topic",
    request_body:
      {"Subscribe request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:topic, :instance_id],
         properties: %{
           topic: %OpenApiSpex.Schema{type: :string},
           instance_id: %OpenApiSpex.Schema{type: :string}
         }
       }},
    responses: [
      ok: {"Subscribed successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec sub(term(), term()) :: term()
  def sub(conn, params) do
    start_time = System.monotonic_time()
    emit_telemetry(:sub, :start, %{topic: params["topic"]}, %{})

    with {:ok, topic} <- validate_topic(params["topic"]),
         {:ok, instance_id} <- validate_instance_id(params["instance_id"]),
         :ok <- subscribe_instance(instance_id, topic) do
      duration = System.monotonic_time() - start_time
      emit_telemetry(:sub, :stop, %{duration: duration, topic: topic}, %{instance_id: instance_id})

      conn
      |> put_status(:ok)
      |> json(%{
        success: true,
        topic: topic,
        instance_id: instance_id,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })
    else
      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:sub, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "subscribe_error", message: to_string(reason)}})
    end
  end

  @doc """
  Unsubscribe from PubSub topic.

  ## Request Body

      {
        "topic": "mcp:room:agents",
        "instance_id": "mcp_instance_abc123"
      }
  """
  operation(:unsub,
    summary: "Unsubscribe from PubSub",
    description: "Unsubscribe instance from PubSub topic",
    request_body:
      {"Unsubscribe request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:topic, :instance_id],
         properties: %{
           topic: %OpenApiSpex.Schema{type: :string},
           instance_id: %OpenApiSpex.Schema{type: :string}
         }
       }},
    responses: [
      ok: {"Unsubscribed successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec unsub(term(), term()) :: term()
  def unsub(conn, params) do
    start_time = System.monotonic_time()
    emit_telemetry(:unsub, :start, %{topic: params["topic"]}, %{})

    with {:ok, topic} <- validate_topic(params["topic"]),
         {:ok, instance_id} <- validate_instance_id(params["instance_id"]),
         :ok <- unsubscribe_instance(instance_id, topic) do
      duration = System.monotonic_time() - start_time
      emit_telemetry(:unsub, :stop, %{duration: duration, topic: topic}, %{instance_id: instance_id})

      conn
      |> put_status(:ok)
      |> json(%{
        success: true,
        topic: topic,
        instance_id: instance_id,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      })
    else
      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:unsub, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "unsubscribe_error", message: to_string(reason)}})
    end
  end

  @doc """
  List available MCP resources (blackboard frames, societies, rooms).
  """
  operation(:resources,
    summary: "List MCP Resources",
    description: "Get available blackboard frames, societies, and rooms",
    responses: [
      ok:
        {"Resources retrieved successfully", "application/json",
         %OpenApiSpex.Schema{
           type: :object,
           properties: %{
             blackboard_frames: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}},
             societies: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}},
             rooms: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}}
           }
         }}
    ]
  )

  @spec resources(term(), term()) :: term()
  def resources(conn, _params) do
    start_time = System.monotonic_time()
    emit_telemetry(:resources, :start, %{}, %{})

    resources = %{
      blackboard_frames: get_blackboard_frames(),
      societies: get_available_societies(),
      rooms: get_available_rooms(),
      pubsub_topics: get_available_topics(Application.get_env(:prismatic, :mcp, %{}))
    }

    duration = System.monotonic_time() - start_time
    emit_telemetry(:resources, :stop, %{duration: duration}, %{})

    conn
    |> put_status(:ok)
    |> json(resources)
  end

  # Private helper functions

  @spec ensure_mcp_enabled(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp ensure_mcp_enabled(conn, _opts) do
    mcp_config = Application.get_env(:prismatic, :mcp) || %{}
    mcp_enabled = if is_map(mcp_config), do: Map.get(mcp_config, :enabled), else: Keyword.get(mcp_config, :enabled)

    if mcp_enabled do
      conn
    else
      conn
      |> put_status(:not_found)
      |> json(%{error: %{type: "not_found", message: "MCP endpoint not available"}})
      |> halt()
    end
  end

  @spec rate_limit_mcp(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp rate_limit_mcp(conn, _opts) do
    # Bypass rate limiting in test environment when configured
    env = System.get_env("MIX_ENV") || "dev"
    mcp_config = Application.get_env(:prismatic, :mcp) || %{}

    require_auth =
      if is_map(mcp_config), do: Map.get(mcp_config, :require_auth), else: Keyword.get(mcp_config, :require_auth)

    if env == "test" and require_auth == false do
      conn
    else
      apply_mcp_rate_limiting(conn, mcp_config)
    end
  end

  defp apply_mcp_rate_limiting(conn, mcp_config) do
    # Use multi-strategy rate limiting (user + IP)
    # - If authenticated: primary limit by user, secondary by IP (30% of user limit)
    # - If not authenticated: limit by IP only
    mcp_user = Map.get(conn.assigns, :mcp_user)
    strategies = if mcp_user, do: [:user, :ip], else: [:ip]

    # MCP endpoints get 120 requests per minute (configurable)
    max_requests =
      if is_map(mcp_config),
        do: Map.get(mcp_config, :rate_limit_max_requests, 120),
        else: Keyword.get(mcp_config, :rate_limit_max_requests, 120)

    case RateLimiterHelpers.rate_limit_request(conn, "mcp:api",
           strategies: strategies,
           max_requests: max_requests,
           window_ms: 60_000,
           user_multiplier: 1.0,
           ip_multiplier: 0.3
         ) do
      :ok ->
        conn

      {:error, :rate_limited, retry_after_ms} ->
        # Log rate limit event
        Audit.log_rate_limit(%{
          user: mcp_user,
          endpoint: conn.request_path,
          limit_hit: true,
          retry_after_ms: retry_after_ms
        })

        # Return custom error response with proper Plug.Conn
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

      {:error, :disabled} ->
        # Rate limiting is disabled, allow request
        conn
    end
  end

  @spec authenticate_mcp(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp authenticate_mcp(conn, _opts) do
    mcp_config = Application.get_env(:prismatic, :mcp) || %{}

    require_auth =
      if is_map(mcp_config), do: Map.get(mcp_config, :require_auth), else: Keyword.get(mcp_config, :require_auth)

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

  @spec authorize_mcp_exec(Plug.Conn.t(), map()) :: Plug.Conn.t()
  defp authorize_mcp_exec(conn, _opts) do
    mcp_config = Application.get_env(:prismatic, :mcp) || %{}

    require_auth =
      if is_map(mcp_config), do: Map.get(mcp_config, :require_auth), else: Keyword.get(mcp_config, :require_auth)

    if require_auth do
      mcp_user = Map.get(conn.assigns, :mcp_user)

      case Auth.authorize_exec(mcp_user) do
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
      user: Map.get(conn.assigns, :mcp_user)
    }
  end

  # Catchall error handling - specific error types never used in practice
  defp determine_error_status(_), do: :internal_server_error
  defp classify_error(_), do: "internal_error"

  defp format_error_message(reason) when is_binary(reason), do: reason
  defp format_error_message(_), do: "An unexpected error occurred"
  # Diagnostic endpoints for healing system
  @spec compile_scan(term(), term()) :: term()
  def compile_scan(conn, _params) do
    alias Prismatic.Healing.Planner
    alias Prismatic.McpRunner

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

  @spec credo_scan(term(), term()) :: term()
  def credo_scan(conn, _params) do
    alias Prismatic.Healing.Planner
    alias Prismatic.McpRunner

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

  @spec tests_run(term(), term()) :: term()
  def tests_run(conn, _params) do
    alias Prismatic.Healing.Planner
    alias Prismatic.McpRunner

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

  @spec routes_snapshot(term(), term()) :: term()
  def routes_snapshot(conn, _params) do
    # Use BEAM introspection directly - instant response
    routes =
      PrismaticWeb.Router
      |> Phoenix.Router.routes()
      |> Enum.map(fn route ->
        %{
          verb: route.verb |> to_string() |> String.upcase(),
          path: route.path,
          controller: route.plug |> inspect() |> String.replace("Elixir.", ""),
          action: to_string(route.plug_opts),
          helper: to_string(route.helper)
        }
      end)
      |> Enum.sort_by(& &1.path)

    snapshot = %{
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      total_routes: length(routes),
      routes: routes
    }

    save_diag("routes_snapshot", snapshot)
    json(conn, %{status: "success", data: snapshot})
  end

  @spec routes_coverage(term(), term()) :: term()
  def routes_coverage(conn, _params) do
    # Use BEAM introspection + filesystem analysis
    routes = get_all_routes()
    test_files = find_all_test_files()
    coverage_data = analyze_coverage(routes, test_files)

    save_diag("routes_coverage", coverage_data)
    json(conn, %{status: "success", data: coverage_data})
  end

  @spec routes_scaffold(term(), term()) :: term()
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
    PrismaticWeb.Router
    |> Phoenix.Router.routes()
    |> Enum.filter(fn route ->
      not is_nil(route.plug_opts) and route.plug_opts != :not_found
    end)
    |> Enum.map(fn route ->
      controller = route.plug |> inspect() |> String.replace("Elixir.", "")
      action = to_string(route.plug_opts)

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
        list_test_files_via_git(dir)
      else
        []
      end
    end)
    |> Enum.map(&File.read!/1)
  end

  defp list_test_files_via_git(base_path) do
    case System.cmd("git", ["ls-tree", "-r", "--name-only", "HEAD", "--", base_path <> "/"], stderr_to_stdout: true) do
      {output, 0} ->
        output
        |> String.split("\n", trim: true)
        |> Enum.filter(&String.ends_with?(&1, "_test.exs"))

      _ ->
        []
    end
  end

  defp analyze_coverage(routes, test_files) do
    test_content = Enum.join(test_files, "\n")

    routes_with_coverage =
      Enum.map(routes, fn route ->
        has_test =
          test_content =~ route.controller or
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
      generated_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }
  end

  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    json(conn, %{
      status: "healthy",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    })
  end

  defp save_diag(kind, result) do
    dir = Path.join(["tmp", "diag"])
    File.mkdir_p!(dir)
    ts = :os.system_time(:second)
    File.write!(Path.join(dir, "#{kind}-#{ts}.json"), Jason.encode!(result))
  end

  # MCP Gateway Helper Functions

  defp validate_handshake_params(params) do
    cond do
      not is_binary(params["name"]) or String.trim(params["name"]) == "" ->
        {:error, :missing_name}

      not is_binary(params["host"]) or String.trim(params["host"]) == "" ->
        {:error, :missing_host}

      true ->
        {:ok,
         %{
           name: String.trim(params["name"]),
           host: String.trim(params["host"]),
           capabilities: params["capabilities"] || []
         }}
    end
  end

  defp register_instance(validated) do
    instance_id = "mcp_instance_" <> Base.encode16(:crypto.strong_rand_bytes(16), case: :lower)

    # Store instance in ETS (temporary - will be moved to Discovery service)
    :ets.insert(:mcp_instances, {
      instance_id,
      %{
        name: validated.name,
        host: validated.host,
        capabilities: validated.capabilities,
        registered_at: DateTime.truncate(DateTime.utc_now(), :second),
        last_heartbeat: DateTime.truncate(DateTime.utc_now(), :second)
      }
    })

    {:ok, instance_id}
  end

  defp get_system_capabilities do
    %{
      tools: [
        "blackboard.put",
        "blackboard.get",
        "blackboard.query",
        "pubsub.pub",
        "pubsub.sub",
        "pubsub.unsub",
        "agent.invoke",
        "chat.post"
      ],
      adapters: ["ets", "ecto", "meilisearch", "kuzudb"],
      agents: ["550+ specialized agents across 10 domains"],
      osint_sources: ["27,000+ EU data sources"]
    }
  end

  defp get_available_topics(mcp_config) do
    default_society = get_mcp_config_value(mcp_config, :default_society, "osint")
    default_room = get_mcp_config_value(mcp_config, :default_room, "agents")

    [
      "mcp:broadcast",
      "mcp:system",
      "mcp:blackboard",
      "mcp:agents",
      "mcp:exec",
      "mcp:coordination",
      "mcp:artifacts",
      "mcp:discovery",
      "mcp:society:#{default_society}",
      "mcp:room:#{default_room}"
    ]
  end

  defp validate_topic(topic) when is_binary(topic) do
    if String.starts_with?(topic, "mcp:") do
      {:ok, topic}
    else
      {:error, "Topic must start with 'mcp:'"}
    end
  end

  defp validate_topic(_), do: {:error, "Topic must be a string"}

  defp build_pubsub_event(params) do
    {:ok,
     %{
       event_type: params["event_type"],
       data: params["data"],
       correlation_id: params["correlation_id"],
       reply_to: params["reply_to"],
       timestamp: DateTime.truncate(DateTime.utc_now(), :second),
       source: params["instance_id"] || "unknown"
     }}
  end

  defp validate_instance_id(instance_id) when is_binary(instance_id) do
    if String.starts_with?(instance_id, "mcp_instance_") do
      {:ok, instance_id}
    else
      {:error, "Invalid instance_id format"}
    end
  end

  defp validate_instance_id(_), do: {:error, "instance_id must be a string"}

  defp subscribe_instance(instance_id, topic) do
    # Store subscription in ETS (temporary - will be moved to PubSubBridge service)
    :ets.insert(:mcp_subscriptions, {
      {instance_id, topic},
      %{
        subscribed_at: DateTime.truncate(DateTime.utc_now(), :second)
      }
    })

    # Actually subscribe via Phoenix.PubSub (this needs to be connected to instance process)
    # For now, just store the subscription metadata
    Logger.info("Instance #{instance_id} subscribed to #{topic}")
    :ok
  end

  defp unsubscribe_instance(instance_id, topic) do
    # Remove subscription from ETS
    :ets.delete(:mcp_subscriptions, {instance_id, topic})

    Logger.info("Instance #{instance_id} unsubscribed from #{topic}")
    :ok
  end

  defp get_blackboard_frames do
    Blackboard.list_frames()
  end

  defp get_available_societies do
    # Will be implemented with Society/Room management
    ["osint", "legal", "analytics", "development"]
  end

  defp get_available_rooms do
    # Will be implemented with Society/Room management
    ["agents", "coordination", "chat", "tasks"]
  end

  # Blackboard Operations

  @doc """
  Put message on Blackboard frame.

  ## Request Body

      {
        "frame": "agents",
        "key": "agent-123",
        "value": {"status": "running", "progress": 0.45},
        "priority": "high",
        "ttl": 300,
        "tags": ["critical", "active"],
        "metadata": {"source": "claude-1"}
      }
  """
  operation(:blackboard_put,
    summary: "Put message on Blackboard",
    description: "Store a message on the Blackboard for inter-instance coordination",
    request_body:
      {"Blackboard put request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:frame, :key, :value],
         properties: %{
           frame: %OpenApiSpex.Schema{type: :string, description: "Blackboard frame name"},
           key: %OpenApiSpex.Schema{type: :string, description: "Message key"},
           value: %OpenApiSpex.Schema{type: :object, description: "Message payload"},
           priority: %OpenApiSpex.Schema{type: :string, enum: ["critical", "high", "normal", "low"]},
           ttl: %OpenApiSpex.Schema{type: :integer, description: "Time-to-live in seconds"},
           tags: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}},
           metadata: %OpenApiSpex.Schema{type: :object}
         }
       }},
    responses: [
      ok: {"Message stored successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec blackboard_put(term(), term()) :: term()
  def blackboard_put(conn, params) do
    start_time = System.monotonic_time()
    emit_telemetry(:blackboard_put, :start, %{}, %{frame: params["frame"]})

    frame = params["frame"]
    key = params["key"]
    value = params["value"]

    opts = build_blackboard_opts(params)

    case Blackboard.put(frame, key, value, opts) do
      {:ok, message} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:blackboard_put, :stop, %{duration: duration}, %{frame: frame})

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          message: message,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:blackboard_put, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "blackboard_error", message: to_string(reason)}})
    end
  end

  @doc """
  Get message from Blackboard.

  ## Query Parameters

  - frame: Blackboard frame name
  - key: Message key
  """
  operation(:blackboard_get,
    summary: "Get message from Blackboard",
    description: "Retrieve a message from the Blackboard",
    parameters: [
      frame: [in: :query, description: "Frame name", schema: %OpenApiSpex.Schema{type: :string}, required: true],
      key: [in: :query, description: "Message key", schema: %OpenApiSpex.Schema{type: :string}, required: true]
    ],
    responses: [
      ok: {"Message retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      not_found: {"Message not found", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec blackboard_get(term(), term()) :: term()
  def blackboard_get(conn, params) do
    start_time = System.monotonic_time()
    frame = params["frame"]
    key = params["key"]

    emit_telemetry(:blackboard_get, :start, %{}, %{frame: frame})

    case Blackboard.get(frame, key) do
      {:ok, message} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:blackboard_get, :stop, %{duration: duration}, %{frame: frame})

        conn
        |> put_status(:ok)
        |> json(%{success: true, message: message})

      {:error, :not_found} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:blackboard_get, :exception, %{duration: duration}, %{error: :not_found})

        conn
        |> put_status(:not_found)
        |> json(%{error: %{type: "not_found", message: "Message not found"}})
    end
  end

  @doc """
  Query Blackboard with filters.

  ## Request Body

      {
        "frame": "agents",
        "priority": "high",
        "tags": ["critical"],
        "since": "2025-10-10T00:00:00Z",
        "limit": 50,
        "order_by": "timestamp"
      }
  """
  operation(:blackboard_query,
    summary: "Query Blackboard messages",
    description: "Query messages from Blackboard with filters",
    request_body:
      {"Blackboard query request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:frame],
         properties: %{
           frame: %OpenApiSpex.Schema{type: :string},
           priority: %OpenApiSpex.Schema{type: :string, enum: ["critical", "high", "normal", "low"]},
           tags: %OpenApiSpex.Schema{type: :array, items: %OpenApiSpex.Schema{type: :string}},
           since: %OpenApiSpex.Schema{type: :string, format: "date-time"},
           limit: %OpenApiSpex.Schema{type: :integer, default: 100},
           order_by: %OpenApiSpex.Schema{type: :string, enum: ["timestamp", "priority"]}
         }
       }},
    responses: [
      ok: {"Messages retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid query", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec blackboard_query(term(), term()) :: term()
  def blackboard_query(conn, params) do
    start_time = System.monotonic_time()
    frame = params["frame"]

    opts = build_query_opts(params)

    emit_telemetry(:blackboard_query, :start, %{}, %{frame: frame})

    # query always returns {:ok, _}
    {:ok, messages} = Blackboard.query(frame, opts)

    duration = System.monotonic_time() - start_time
    emit_telemetry(:blackboard_query, :stop, %{duration: duration}, %{frame: frame, count: length(messages)})

    conn
    |> put_status(:ok)
    |> json(%{success: true, messages: messages, count: length(messages)})
  end

  defp build_blackboard_opts(params) do
    []
    |> maybe_add_opt(:priority, params["priority"], &safe_parse_priority/1)
    |> maybe_add_opt(:ttl, params["ttl"])
    |> maybe_add_opt(:tags, params["tags"])
    |> maybe_add_opt(:metadata, params["metadata"])
  end

  defp build_query_opts(params) do
    []
    |> maybe_add_opt(:priority, params["priority"], &safe_parse_priority/1)
    |> maybe_add_opt(:tags, params["tags"])
    |> maybe_add_opt(:since, params["since"])
    |> maybe_add_opt(:limit, params["limit"])
    |> maybe_add_opt(:order_by, params["order_by"], &safe_parse_order_by/1)
  end

  # Memory-safe priority parsing
  defp safe_parse_priority(priority) when priority in ["low", "normal", "high", "critical"] do
    String.to_existing_atom(priority)
  end

  defp safe_parse_priority(_), do: :normal

  # Memory-safe order_by parsing
  defp safe_parse_order_by(field) when field in ["created_at", "updated_at", "priority", "namespace"] do
    String.to_existing_atom(field)
  end

  defp safe_parse_order_by(_), do: :created_at

  defp maybe_add_opt(opts, _key, nil, _transform), do: opts

  defp maybe_add_opt(opts, key, value, transform) when is_function(transform) do
    Keyword.put(opts, key, transform.(value))
  end

  defp maybe_add_opt(opts, key, value, _transform) do
    Keyword.put(opts, key, value)
  end

  defp maybe_add_opt(opts, key, value) do
    Keyword.put(opts, key, value)
  end

  # Agent Invocation Operations

  @doc """
  Invoke a specialized agent with a task.

  ## Request Body

      {
        "agent_type": "database_core_specialist",
        "task": "Optimize PostgreSQL query for user search",
        "priority": "high",
        "timeout": 300000,
        "async": false,
        "metadata": {"source": "claude-1"}
      }
  """
  operation(:agent_invoke,
    summary: "Invoke specialized agent",
    description: "Delegate task to one of 550+ specialized agents",
    request_body:
      {"Agent invocation request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:agent_type, :task],
         properties: %{
           agent_type: %OpenApiSpex.Schema{type: :string, description: "Agent type identifier"},
           task: %OpenApiSpex.Schema{type: :string, description: "Task description"},
           priority: %OpenApiSpex.Schema{type: :string, enum: ["critical", "high", "normal", "low"]},
           timeout: %OpenApiSpex.Schema{type: :integer, description: "Timeout in milliseconds"},
           async: %OpenApiSpex.Schema{type: :boolean, description: "Execute asynchronously"},
           metadata: %OpenApiSpex.Schema{type: :object}
         }
       }},
    responses: [
      ok: {"Agent invoked successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}},
      not_found: {"Agent not found", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec agent_invoke(term(), term()) :: term()
  def agent_invoke(conn, params) do
    start_time = System.monotonic_time()
    agent_type = params["agent_type"]
    task = params["task"]

    emit_telemetry(:agent_invoke, :start, %{}, %{agent_type: agent_type})

    opts = build_agent_invoke_opts(params)

    case AgentInvoker.invoke(agent_type, task, opts) do
      {:ok, result} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:agent_invoke, :stop, %{duration: duration}, %{agent_type: agent_type})

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          result: result,
          timestamp: DateTime.truncate(DateTime.utc_now(), :second)
        })

      {:error, :agent_not_found} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:agent_invoke, :exception, %{duration: duration}, %{error: :agent_not_found})

        conn
        |> put_status(:not_found)
        |> json(%{error: %{type: "agent_not_found", message: "Agent type not found: #{agent_type}"}})

      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:agent_invoke, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "invocation_error", message: to_string(reason)}})
    end
  end

  @doc """
  List all available agents.
  """
  operation(:agent_list,
    summary: "List all available agents",
    description: "Get list of all 550+ specialized agents with metadata",
    responses: [
      ok: {"Agents list retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}}
    ]
  )

  @spec agent_list(term(), term()) :: term()
  def agent_list(conn, _params) do
    start_time = System.monotonic_time()
    emit_telemetry(:agent_list, :start, %{}, %{})

    {:ok, agents} = AgentInvoker.list_agents()
    duration = System.monotonic_time() - start_time
    emit_telemetry(:agent_list, :stop, %{duration: duration}, %{count: length(agents)})

    conn
    |> put_status(:ok)
    |> json(%{success: true, agents: agents, count: length(agents)})
  end

  @doc """
  Get metadata for a specific agent.
  """
  operation(:agent_get,
    summary: "Get agent metadata",
    description: "Retrieve metadata for a specific agent type",
    parameters: [
      agent_type: [in: :query, description: "Agent type", schema: %OpenApiSpex.Schema{type: :string}, required: true]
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
        |> json(%{error: %{type: "not_found", message: "Agent not found: #{agent_type}"}})
    end
  end

  defp build_agent_invoke_opts(params) do
    []
    |> maybe_add_opt(:priority, params["priority"], &safe_parse_priority/1)
    |> maybe_add_opt(:timeout, params["timeout"])
    |> maybe_add_opt(:async, params["async"])
    |> maybe_add_opt(:metadata, params["metadata"])
  end

  # Chat Operations

  @doc """
  Post message to UI chat channel for transparency.

  ## Request Body

      {
        "channel": "mcp:broadcast",
        "message": "Task completed successfully",
        "message_type": "system",
        "priority": "normal",
        "instance_id": "mcp_instance_abc123",
        "metadata": {"agent_type": "database_core_specialist"}
      }
  """
  operation(:chat_post,
    summary: "Post message to UI chat",
    description: "Post message to UI chat channel for inter-instance transparency",
    request_body:
      {"Chat post request", "application/json",
       %OpenApiSpex.Schema{
         type: :object,
         required: [:channel, :message],
         properties: %{
           channel: %OpenApiSpex.Schema{type: :string, description: "Chat channel/topic"},
           message: %OpenApiSpex.Schema{type: :string, description: "Message content"},
           message_type: %OpenApiSpex.Schema{type: :string, enum: ["system", "agent", "user", "error", "info"]},
           priority: %OpenApiSpex.Schema{type: :string, enum: ["critical", "high", "normal", "low"]},
           instance_id: %OpenApiSpex.Schema{type: :string},
           metadata: %OpenApiSpex.Schema{type: :object}
         }
       }},
    responses: [
      ok: {"Message posted successfully", "application/json", %OpenApiSpex.Schema{type: :object}},
      bad_request: {"Invalid request", "application/json", %Reference{"$ref": "#/components/schemas/MCPError"}}
    ]
  )

  @spec chat_post(term(), term()) :: term()
  def chat_post(conn, params) do
    start_time = System.monotonic_time()
    channel = params["channel"]
    message = params["message"]

    emit_telemetry(:chat_post, :start, %{}, %{channel: channel})

    message_data = %{
      channel: channel,
      message: message,
      message_type: params["message_type"] || "system",
      priority: safe_parse_priority(params["priority"] || "normal"),
      instance_id: params["instance_id"],
      metadata: params["metadata"] || %{},
      timestamp: DateTime.truncate(DateTime.utc_now(), :second),
      message_id: generate_message_id()
    }

    # Store message in Blackboard for persistence
    case Blackboard.put("chat", message_data.message_id, message_data,
           priority: message_data.priority,
           tags: ["chat", message_data.message_type]
         ) do
      {:ok, _stored_message} ->
        # Broadcast to PubSub for real-time UI updates
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          channel,
          {:chat_message, message_data}
        )

        # Also broadcast to general mcp:chat topic
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:chat",
          {:chat_message, message_data}
        )

        duration = System.monotonic_time() - start_time
        emit_telemetry(:chat_post, :stop, %{duration: duration}, %{channel: channel})

        Logger.info("MCP chat message: #{channel} - #{String.slice(message, 0, 50)}")

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          message_id: message_data.message_id,
          timestamp: message_data.timestamp,
          blackboard_stored: true
        })

      {:error, reason} ->
        duration = System.monotonic_time() - start_time
        emit_telemetry(:chat_post, :exception, %{duration: duration}, %{error: reason})

        conn
        |> put_status(:bad_request)
        |> json(%{error: %{type: "chat_error", message: to_string(reason)}})
    end
  end

  defp generate_message_id do
    "msg_" <> Base.encode16(:crypto.strong_rand_bytes(12), case: :lower)
  end

  # Helper to get config values from either keyword list or map
  # MCP config can be keyword list (from config files) or map (from runtime)
  defp get_mcp_config_value(config, key, default)

  defp get_mcp_config_value(config, key, default) when is_list(config) do
    Keyword.get(config, key, default)
  end

  defp get_mcp_config_value(config, key, default) when is_map(config) do
    Map.get(config, key, default)
  end

  defp get_mcp_config_value(nil, _key, default), do: default
end
