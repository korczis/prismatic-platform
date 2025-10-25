defmodule PrismaticWeb.MCPBlackboardController do
  @moduledoc """
  MCP Blackboard Controller - Shared storage and knowledge base operations.

  Provides endpoints for:
  - Storing data in Blackboard frames
  - Retrieving data by frame and key
  - Querying data with filters (priority, tags, time range)

  ## Blackboard Overview

  The Blackboard is a shared knowledge base inspired by the Blackboard architectural pattern.
  It provides:
  - **Frame-based namespacing**: Organize data by domain (agents, tasks, coordination, etc.)
  - **Priority-based access**: Critical messages processed first
  - **Tag-based filtering**: Quick retrieval by categories
  - **TTL support**: Automatic expiration of time-sensitive data
  - **Query API**: Flexible filtering by priority, tags, time range, ordering

  ## Example: Store Agent Coordination Message

      POST /api/mcp/blackboard/put
      {
        "frame": "coordination",
        "key": "task_assignment_123",
        "value": {
          "agent_id": "osint_operative_001",
          "task": "Analyze target: example.com",
          "status": "assigned"
        },
        "priority": "high",
        "tags": ["coordination", "assignment"],
        "ttl": 3600
      }

  ## Example: Query Recent High-Priority Messages

      POST /api/mcp/blackboard/query
      {
        "frame": "coordination",
        "priority": "high",
        "limit": 50,
        "order_by": "created_at"
      }

  ## Example Response

      {
        "success": true,
        "messages": [
          {
            "key": "task_assignment_123",
            "value": {...},
            "priority": "high",
            "tags": ["coordination", "assignment"],
            "created_at": "2025-10-25T12:00:00Z"
          }
        ],
        "count": 1
      }
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  import PrismaticWeb.MCP.Auth
  import PrismaticWeb.MCP.Helpers
  import PrismaticWeb.MCP.Telemetry
  import PrismaticWeb.MCP.Validation

  alias Prismatic.MCP.Blackboard

  require Logger

  # Plugs from shared Auth module
  plug :ensure_mcp_enabled
  plug :rate_limit_mcp
  plug :authenticate_mcp

  @doc """
  Store a message in Blackboard.

  Stores data in a specified frame with optional priority, TTL, tags, and metadata.
  The Blackboard provides shared storage for agent coordination, task management,
  and system-wide knowledge sharing.

  ## Parameters

  - `frame` (required) - Blackboard frame/namespace (e.g., "agents", "tasks", "coordination")
  - `key` (required) - Unique key within the frame
  - `value` (required) - Data to store (any JSON-serializable value)
  - `priority` (optional) - Priority: "low", "normal", "high", "critical" (default: "normal")
  - `ttl` (optional) - Time-to-live in seconds (automatic expiration)
  - `tags` (optional) - List of tags for categorization
  - `metadata` (optional) - Additional metadata map

  ## Response

  Success (200):
      {
        "success": true,
        "message": {...},
        "timestamp": "2025-10-25T12:00:00Z"
      }

  Error (400):
      {
        "error": {
          "type": "blackboard_error",
          "message": "Storage failed: ..."
        }
      }
  """
  def blackboard_put(conn, params) do
    frame = params["frame"]
    key = params["key"]
    value = params["value"]

    with_telemetry(:blackboard_put, %{frame: frame, caller: get_caller_info(conn)}, fn ->
      opts = build_blackboard_opts(params)

      case Blackboard.put(frame, key, value, opts) do
        {:ok, message} ->
          Logger.info("MCP blackboard put: #{frame}/#{key}")

          conn
          |> put_status(:ok)
          |> json(%{
            success: true,
            message: message,
            timestamp: format_datetime(DateTime.utc_now())
          })

        {:error, reason} ->
          Logger.error("MCP blackboard put failed: #{frame}/#{key} - #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("blackboard_error", to_string(reason)))
      end
    end)
  end

  @doc """
  Get a message from Blackboard.

  Retrieves data from a specified frame by key. Returns 404 if the key doesn't exist
  or has expired.

  ## Parameters

  - `frame` (required) - Blackboard frame/namespace
  - `key` (required) - Key to retrieve

  ## Response

  Success (200):
      {
        "success": true,
        "message": {
          "key": "task_123",
          "value": {...},
          "priority": "high",
          "created_at": "2025-10-25T12:00:00Z"
        }
      }

  Not Found (404):
      {
        "error": {
          "type": "not_found",
          "message": "Message not found"
        }
      }
  """
  def blackboard_get(conn, params) do
    frame = params["frame"]
    key = params["key"]

    with_telemetry(:blackboard_get, %{frame: frame, caller: get_caller_info(conn)}, fn ->
      case Blackboard.get(frame, key) do
        {:ok, message} ->
          Logger.debug("MCP blackboard get: #{frame}/#{key}")

          conn
          |> put_status(:ok)
          |> json(%{success: true, message: message})

        {:error, :not_found} ->
          Logger.warning("MCP blackboard not found: #{frame}/#{key}")

          conn
          |> put_status(:not_found)
          |> json(error_response("not_found", "Message not found"))
      end
    end)
  end

  @doc """
  Query Blackboard with filters.

  Retrieves multiple messages from a frame with optional filtering by priority,
  tags, time range, and ordering. Supports pagination via limit.

  ## Parameters

  - `frame` (required) - Blackboard frame/namespace to query
  - `priority` (optional) - Filter by priority: "low", "normal", "high", "critical"
  - `tags` (optional) - Filter by tags (array of strings)
  - `since` (optional) - ISO8601 timestamp - only messages after this time
  - `limit` (optional) - Maximum number of messages to return (default: all)
  - `order_by` (optional) - Sort field: "created_at", "updated_at", "priority" (default: "created_at")

  ## Response

  Success (200):
      {
        "success": true,
        "messages": [
          {
            "key": "task_123",
            "value": {...},
            "priority": "high",
            "tags": ["coordination", "urgent"],
            "created_at": "2025-10-25T12:00:00Z"
          },
          ...
        ],
        "count": 15
      }

  Error (400):
      {
        "error": {
          "type": "query_error",
          "message": "Invalid query parameters"
        }
      }
  """
  operation(:blackboard_query,
    summary: "Query Blackboard with filters",
    description: "Retrieve messages from Blackboard frame with filtering and ordering",
    parameters: [
      frame: [
        in: :query,
        description: "Blackboard frame/namespace",
        schema: %OpenApiSpex.Schema{type: :string},
        required: true
      ],
      priority: [
        in: :query,
        description: "Filter by priority level",
        schema: %OpenApiSpex.Schema{type: :string, enum: ["low", "normal", "high", "critical"]},
        required: false
      ],
      limit: [
        in: :query,
        description: "Maximum number of messages",
        schema: %OpenApiSpex.Schema{type: :integer},
        required: false
      ]
    ],
    responses: [
      ok: {"Messages retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}}
    ]
  )

  def blackboard_query(conn, params) do
    frame = params["frame"]

    with_telemetry(:blackboard_query, %{frame: frame, caller: get_caller_info(conn)}, fn ->
      opts = build_query_opts(params)

      case Blackboard.query(frame, opts) do
        {:ok, messages} ->
          Logger.debug("MCP blackboard query: #{frame} - #{length(messages)} messages")

          conn
          |> put_status(:ok)
          |> json(%{
            success: true,
            messages: messages,
            count: length(messages)
          })

        {:error, reason} ->
          Logger.error("MCP blackboard query failed: #{frame} - #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("query_error", to_string(reason)))
      end
    end)
  end
end
