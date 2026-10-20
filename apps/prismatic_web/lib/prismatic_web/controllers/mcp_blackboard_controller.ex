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
  alias PrismaticCore.Utils.EtsInfo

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
  @spec blackboard_put(term(), term()) :: term()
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
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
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
  @spec blackboard_get(term(), term()) :: term()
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

  @spec blackboard_query(term(), term()) :: term()
  def blackboard_query(conn, params) do
    frame = params["frame"]

    with_telemetry(:blackboard_query, %{frame: frame, caller: get_caller_info(conn)}, fn ->
      opts = build_query_opts(params)

      # query always returns {:ok, _}
      {:ok, messages} = Blackboard.query(frame, opts)

      Logger.debug("MCP blackboard query: #{frame} - #{length(messages)} messages")

      conn
      |> put_status(:ok)
      |> json(%{
        success: true,
        messages: messages,
        count: length(messages)
      })
    end)
  end

  @doc """
  Get Blackboard health status.

  Returns comprehensive health information about the Blackboard system including:
  - ETS table status and sizes
  - Frame counts
  - Topic counts
  - Message statistics
  - Memory usage

  ## Response

      {
        "status": "healthy",
        "tables": {
          "frames": {"status": "active", "size": 42},
          "history": {"status": "active", "size": 150},
          "metadata": {"status": "active", "size": 15}
        },
        "stats": {
          "frame_count": 42,
          "message_count": 150,
          "topic_count": 8
        },
        "memory_kb": 256
      }

  A table that does not exist is reported as `{"status": "missing", "size": null}`,
  its count in `stats` is `null`, `memory_kb` is `null` (a partial sum would
  understate it) and the overall status is `"degraded"`.
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    # The table readers below answer for a missing table instead of raising, so
    # there is no failure left for a catch-all rescue to turn into a 500.
    with_telemetry(:blackboard_health, %{}, fn ->
      # Get ETS table status
      tables_status = %{
        frames: get_table_status(:blackboard_frames),
        history: get_table_status(:blackboard_history),
        metadata: get_table_status(:blackboard_metadata),
        dependencies: get_table_status(:blackboard_dependencies),
        messages: get_table_status(:blackboard_messages),
        topics: get_table_status(:blackboard_topics)
      }

      # Calculate stats
      stats = %{
        frame_count: table_size(:blackboard_frames),
        message_count: table_size(:blackboard_messages),
        topic_count: table_size(:blackboard_topics),
        history_count: table_size(:blackboard_history)
      }

      memory_kb =
        tables_memory_kb([
          :blackboard_frames,
          :blackboard_history,
          :blackboard_metadata,
          :blackboard_dependencies,
          :blackboard_messages,
          :blackboard_topics
        ])

      # Determine overall health
      status =
        if Enum.all?(tables_status, fn {_, v} -> v.status == "active" end) do
          "healthy"
        else
          "degraded"
        end

      response = %{
        status: status,
        tables: tables_status,
        stats: stats,
        memory_kb: memory_kb,
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      json(conn, response)
    end)
  end

  # Private helpers

  # :ets.info/2 answers :undefined for a missing table; it does not raise. The
  # former rescue-based "missing" branch therefore never ran: every table read
  # as "active" with size :undefined, `|| 0` kept :undefined as well, and the
  # memory sum raised — so this endpoint answered 500 "unhealthy" whenever a
  # table was absent instead of reporting which one.
  defp get_table_status(table) do
    case EtsInfo.size(table) do
      {:ok, size} -> %{status: "active", size: size}
      {:error, :no_table} -> %{status: "missing", size: nil}
    end
  end

  defp table_size(table), do: EtsInfo.size_or(table, nil)

  # :ets.info/2 reports memory in words; converted to KiB here. nil when any
  # table is missing.
  defp tables_memory_kb(tables) do
    words = Enum.map(tables, &EtsInfo.memory_or(&1, nil))

    if !Enum.any?(words, &is_nil/1) do
      div(Enum.sum(words) * :erlang.system_info(:wordsize), 1024)
    end
  end
end
