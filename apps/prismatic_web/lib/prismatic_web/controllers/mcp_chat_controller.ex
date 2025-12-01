defmodule PrismaticWeb.MCPChatController do
  @moduledoc """
  MCP Chat Controller - Real-time chat operations for UI transparency.

  Provides endpoints for:
  - Posting chat messages to channels
  - Storing messages in Blackboard for persistence
  - Broadcasting messages to PubSub for real-time UI updates

  All chat messages are:
  1. Validated and assigned unique message IDs
  2. Stored in Blackboard with priority and tags
  3. Broadcast to both specific channel and general mcp:chat topic
  4. Logged for audit trail

  ## Example Request

      POST /api/mcp/chat/post
      {
        "channel": "mcp:agents",
        "message": "Task started: compile scan",
        "message_type": "info",
        "priority": "normal",
        "instance_id": "mcp_instance_abc123",
        "metadata": {"task_id": "exec_xyz"}
      }

  ## Example Response

      {
        "success": true,
        "message_id": "msg_a1b2c3d4e5f6",
        "timestamp": "2025-10-24T12:00:00Z",
        "blackboard_stored": true
      }
  """

  use PrismaticWeb, :controller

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
  Posts a chat message to a specific channel.

  The message is:
  1. Validated and enriched with metadata
  2. Stored in Blackboard for persistence
  3. Broadcast to the specified channel for UI updates
  4. Broadcast to "mcp:chat" topic for general monitoring

  ## Parameters

  - `channel` (required) - Target channel (e.g., "mcp:agents", "mcp:system")
  - `message` (required) - Message content
  - `message_type` (optional) - Type: "system", "agent", "user", "error", "info", "warning", "success" (default: "system")
  - `priority` (optional) - Priority: "low", "normal", "high", "critical" (default: "normal")
  - `instance_id` (optional) - MCP instance identifier
  - `metadata` (optional) - Additional metadata map

  ## Response

  Success (200):
      {
        "success": true,
        "message_id": "msg_...",
        "timestamp": "2025-10-24T12:00:00Z",
        "blackboard_stored": true
      }

  Error (400):
      {
        "error": {
          "type": "chat_error",
          "message": "Failed to store message"
        }
      }
  """
  @spec chat_post(term(), term()) :: term()
  def chat_post(conn, params) do
    with_telemetry(:chat_post, %{channel: params["channel"], caller: get_caller_info(conn)}, fn ->
      channel = params["channel"]
      message = params["message"]

      # Parse message type safely (default: system)
      {:ok, message_type} = parse_message_type(params["message_type"] || "system")

      # Parse priority safely (default: normal)
      {:ok, priority} = parse_priority(params["priority"] || "normal")

      message_data = %{
        channel: channel,
        message: message,
        message_type: message_type,
        priority: priority,
        instance_id: params["instance_id"],
        metadata: params["metadata"] || %{},
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        message_id: generate_message_id()
      }

      # Store message in Blackboard for persistence
      case Blackboard.put("chat", message_data.message_id, message_data,
             priority: message_data.priority,
             tags: ["chat", to_string(message_data.message_type)]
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

          Logger.info("MCP chat message: #{channel} - #{String.slice(message, 0, 50)}")

          conn
          |> put_status(:ok)
          |> json(%{
            success: true,
            message_id: message_data.message_id,
            timestamp: format_datetime(message_data.timestamp),
            blackboard_stored: true
          })

        {:error, reason} ->
          Logger.error("MCP chat post failed: #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("chat_error", to_string(reason)))
      end
    end)
  end
end
