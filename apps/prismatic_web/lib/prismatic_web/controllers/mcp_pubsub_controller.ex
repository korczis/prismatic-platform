defmodule PrismaticWeb.MCPPubSubController do
  @moduledoc """
  MCP PubSub Controller - Real-time event broadcasting and subscription.

  Provides endpoints for:
  - Handshake and instance registration
  - Publishing events to topics
  - Subscribing to topics
  - Unsubscribing from topics
  - Discovering available resources

  ## PubSub Overview

  The MCP PubSub Gateway enables real-time communication between MCP instances,
  agents, and the Prismatic Platform. It provides:
  - **Topic-based messaging**: Organized by mcp: prefixed topics
  - **Instance management**: Register and track MCP client instances
  - **Subscription tracking**: Per-instance topic subscriptions
  - **Resource discovery**: Available blackboard frames, societies, rooms

  ## Example: Handshake (Instance Registration)

      POST /api/mcp/pubsub/handshake
      {
        "name": "Claude Code Instance",
        "host": "localhost",
        "capabilities": ["blackboard", "agents", "chat"]
      }

      Response:
      {
        "instance_id": "mcp_instance_abc123...",
        "capabilities": {...},
        "pubsub_topics": ["mcp:system", "mcp:agents", ...],
        "heartbeat_interval_ms": 10000
      }

  ## Example: Publish Event

      POST /api/mcp/pubsub/pub
      {
        "topic": "mcp:agents",
        "event_type": "agent_started",
        "data": {"agent_id": "osint_001", "status": "ready"},
        "instance_id": "mcp_instance_abc123",
        "correlation_id": "task_456"
      }

  ## Example: Subscribe to Topic

      POST /api/mcp/pubsub/sub
      {
        "topic": "mcp:coordination",
        "instance_id": "mcp_instance_abc123"
      }

  ## Available Topics

  - `mcp:broadcast` - System-wide announcements
  - `mcp:system` - System events and status
  - `mcp:blackboard` - Blackboard operations
  - `mcp:agents` - Agent lifecycle and coordination
  - `mcp:exec` - Execution events
  - `mcp:coordination` - Multi-agent coordination
  - `mcp:artifacts` - Shared artifacts and results
  - `mcp:discovery` - Service discovery events
  - `mcp:society:*` - Society-specific topics
  - `mcp:room:*` - Room-specific topics
  """

  use PrismaticWeb, :controller
  use OpenApiSpex.ControllerSpecs

  import PrismaticWeb.MCP.Auth
  import PrismaticWeb.MCP.Helpers
  import PrismaticWeb.MCP.Telemetry
  import PrismaticWeb.MCP.Validation

  require Logger

  # Plugs from shared Auth module
  plug :ensure_mcp_enabled
  plug :rate_limit_mcp
  plug :authenticate_mcp

  @doc """
  Handshake and register MCP instance.

  Registers a new MCP client instance and returns connection details including
  instance_id, system capabilities, available topics, and heartbeat interval.

  ## Parameters

  - `name` (required) - Human-readable instance name
  - `host` (required) - Host identifier
  - `capabilities` (optional) - List of client capabilities

  ## Response

  Success (200):
      {
        "instance_id": "mcp_instance_...",
        "capabilities": {
          "tools": [...],
          "adapters": [...],
          "agents": [...]
        },
        "pubsub_topics": ["mcp:system", "mcp:agents", ...],
        "heartbeat_interval_ms": 10000
      }

  Error (400):
      {
        "error": {
          "type": "validation_error",
          "message": "Missing name"
        }
      }
  """
  @spec handshake(term(), term()) :: term()
  def handshake(conn, params) do
    with_telemetry(:handshake, %{caller: get_caller_info(conn)}, fn ->
      with {:ok, validated} <- validate_handshake_params(params),
           {:ok, instance_id} <- register_instance(validated) do
        mcp_config = Application.get_env(:prismatic, :mcp, %{})

        response = %{
          instance_id: instance_id,
          capabilities: get_system_capabilities(),
          pubsub_topics: get_available_topics(mcp_config),
          heartbeat_interval_ms: get_mcp_config_value(mcp_config, :heartbeat_interval_ms, 10_000)
        }

        Logger.info("MCP handshake: #{validated.name} (#{instance_id})")

        conn
        |> put_status(:ok)
        |> json(response)
      else
        {:error, reason} ->
          Logger.warning("MCP handshake failed: #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("validation_error", to_string(reason)))
      end
    end)
  end

  @doc """
  Publish event to PubSub topic.

  Broadcasts an event to all subscribers of the specified topic. Events include
  metadata for correlation, reply handling, and tracing.

  ## Parameters

  - `topic` (required) - Topic name (must start with "mcp:")
  - `event_type` (required) - Event type identifier
  - `data` (required) - Event payload
  - `instance_id` (optional) - Source instance ID
  - `correlation_id` (optional) - Correlation identifier for request tracing
  - `reply_to` (optional) - Reply topic for request/response patterns

  ## Response

  Success (200):
      {
        "success": true,
        "topic": "mcp:agents",
        "timestamp": "2025-10-25T12:00:00Z"
      }

  Error (400):
      {
        "error": {
          "type": "publish_error",
          "message": "Topic must start with 'mcp:'"
        }
      }
  """
  @spec pub(term(), term()) :: term()
  def pub(conn, params) do
    topic = params["topic"]

    with_telemetry(:pub, %{topic: topic, caller: get_caller_info(conn)}, fn ->
      with {:ok, validated_topic} <- validate_topic(topic),
           {:ok, event} <- build_pubsub_event(params) do
        # Broadcast to PubSub
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          validated_topic,
          {:pubsub_event, Map.get(event, :event_type), event}
        )

        Logger.info("MCP pub: #{validated_topic} - #{Map.get(event, :event_type)}")

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          topic: validated_topic,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
        })
      else
        {:error, reason} ->
          Logger.warning("MCP pub failed: #{topic} - #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("publish_error", to_string(reason)))
      end
    end)
  end

  @doc """
  Subscribe to PubSub topic.

  Registers a subscription for an MCP instance to receive events from the
  specified topic. Subscriptions are tracked per-instance.

  ## Parameters

  - `topic` (required) - Topic name (must start with "mcp:")
  - `instance_id` (required) - Instance identifier from handshake

  ## Response

  Success (200):
      {
        "success": true,
        "topic": "mcp:coordination",
        "instance_id": "mcp_instance_...",
        "timestamp": "2025-10-25T12:00:00Z"
      }

  Error (400):
      {
        "error": {
          "type": "subscribe_error",
          "message": "Invalid instance_id format"
        }
      }
  """
  @spec sub(term(), term()) :: term()
  def sub(conn, params) do
    topic = params["topic"]
    instance_id = params["instance_id"]

    with_telemetry(:sub, %{topic: topic, instance_id: instance_id, caller: get_caller_info(conn)}, fn ->
      with {:ok, validated_topic} <- validate_topic(topic),
           {:ok, validated_instance_id} <- validate_instance_id(instance_id),
           :ok <- subscribe_instance(validated_instance_id, validated_topic) do
        Logger.info("MCP sub: #{instance_id} -> #{validated_topic}")

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          topic: validated_topic,
          instance_id: validated_instance_id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
        })
      else
        {:error, reason} ->
          Logger.warning("MCP sub failed: #{topic} - #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("subscribe_error", to_string(reason)))
      end
    end)
  end

  @doc """
  Unsubscribe from PubSub topic.

  Removes a subscription for an MCP instance from the specified topic.

  ## Parameters

  - `topic` (required) - Topic name (must start with "mcp:")
  - `instance_id` (required) - Instance identifier from handshake

  ## Response

  Success (200):
      {
        "success": true,
        "topic": "mcp:coordination",
        "instance_id": "mcp_instance_...",
        "timestamp": "2025-10-25T12:00:00Z"
      }

  Error (400):
      {
        "error": {
          "type": "unsubscribe_error",
          "message": "Invalid instance_id format"
        }
      }
  """
  @spec unsub(term(), term()) :: term()
  def unsub(conn, params) do
    topic = params["topic"]
    instance_id = params["instance_id"]

    with_telemetry(:unsub, %{topic: topic, instance_id: instance_id, caller: get_caller_info(conn)}, fn ->
      with {:ok, validated_topic} <- validate_topic(topic),
           {:ok, validated_instance_id} <- validate_instance_id(instance_id),
           :ok <- unsubscribe_instance(validated_instance_id, validated_topic) do
        Logger.info("MCP unsub: #{instance_id} <- #{validated_topic}")

        conn
        |> put_status(:ok)
        |> json(%{
          success: true,
          topic: validated_topic,
          instance_id: validated_instance_id,
          timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> format_datetime()
        })
      else
        {:error, reason} ->
          Logger.warning("MCP unsub failed: #{topic} - #{inspect(reason)}")

          conn
          |> put_status(:bad_request)
          |> json(error_response("unsubscribe_error", to_string(reason)))
      end
    end)
  end

  @doc """
  List available MCP resources.

  Returns available blackboard frames, societies, rooms, and PubSub topics
  for resource discovery.

  ## Response

  Success (200):
      {
        "blackboard_frames": ["agents", "tasks", "coordination", ...],
        "societies": ["osint", "legal", "analytics", ...],
        "rooms": ["agents", "coordination", "chat", ...],
        "pubsub_topics": ["mcp:system", "mcp:agents", ...]
      }
  """
  operation(:resources,
    summary: "List MCP Resources",
    description: "Get available blackboard frames, societies, rooms, and topics",
    responses: [
      ok: {"Resources retrieved successfully", "application/json", %OpenApiSpex.Schema{type: :object}}
    ]
  )

  @spec resources(term(), term()) :: term()
  def resources(conn, _params) do
    with_telemetry(:resources, %{caller: get_caller_info(conn)}, fn ->
      mcp_config = Application.get_env(:prismatic, :mcp, %{})

      resources = %{
        blackboard_frames: get_blackboard_frames(),
        societies: get_available_societies(),
        rooms: get_available_rooms(),
        pubsub_topics: get_available_topics(mcp_config)
      }

      Logger.debug("MCP resources requested")

      conn
      |> put_status(:ok)
      |> json(resources)
    end)
  end

  # Private helper functions

  defp register_instance(validated) do
    instance_id = generate_instance_id()

    # Store instance in ETS (temporary - will be moved to Discovery service)
    :ets.insert(:mcp_instances, {
      instance_id,
      %{
        name: validated.name,
        host: validated.host,
        capabilities: validated.capabilities,
        registered_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      }
    })

    {:ok, instance_id}
  end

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
    Logger.debug("Instance #{instance_id} subscribed to #{topic}")
    :ok
  end

  defp unsubscribe_instance(instance_id, topic) do
    # Remove subscription from ETS
    :ets.delete(:mcp_subscriptions, {instance_id, topic})

    Logger.debug("Instance #{instance_id} unsubscribed from #{topic}")
    :ok
  end
end
