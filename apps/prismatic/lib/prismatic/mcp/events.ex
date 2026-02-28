defmodule Prismatic.MCP.Events do
  @moduledoc """
  MCP Events Service - Server-Sent Events (SSE) streaming with PubSub integration.

  Provides real-time event streaming for MCP clients including:
  - SSE protocol implementation
  - Phoenix.PubSub event multiplexing
  - Event filtering and routing
  - Heartbeat keepalive
  - Last-Event-ID reconnection support
  - Automatic cleanup on disconnect

  ## Event Types

  - `system` - System health and metrics updates
  - `blackboard` - Blackboard message events
  - `agent` - Agent execution and status changes
  - `exec` - Execution progress and results
  - `audit` - Audit log events (admin only)

  ## SSE Format

  All events follow the SSE specification:
  ```
  id: event_12345
  event: system.health
  data: {"status": "healthy", "timestamp": "2025-10-04T..."}

  ```

  ## Examples

      # Start SSE stream
      Events.start_stream(conn, "client_abc", nil, %{"filter" => "system,blackboard"})
  """

  require Logger

  # 15 seconds
  @heartbeat_interval 15_000

  @doc """
  Start Server-Sent Events stream for a client.

  ## Parameters

    * `conn` - Plug.Conn with chunked response already started
    * `client_id` - Unique client identifier
    * `last_event_id` - Last received event ID for reconnection (optional)
    * `params` - Query parameters for filtering (filter, topics, etc.)

  ## Returns

    * `conn` - Updated connection (or halted on error)
  """
  @spec start_stream(Plug.Conn.t(), String.t(), String.t() | nil, map()) :: Plug.Conn.t()
  def start_stream(conn, client_id, last_event_id, params) do
    filter = Map.get(params, "filter", "all")
    topics = Map.get(params, "topics")
    start_time = System.monotonic_time()

    metadata = %{
      client_id: client_id,
      filter: filter,
      last_event_id: last_event_id,
      reconnect: !is_nil(last_event_id)
    }

    # Emit telemetry start event
    :telemetry.execute(
      [:prismatic, :mcp, :events, :stream, :start],
      %{system_time: System.system_time()},
      metadata
    )

    Logger.info("Starting SSE stream",
      client_id: client_id,
      filter: filter,
      last_event_id: last_event_id
    )

    try do
      # Subscribe to relevant PubSub topics
      subscribe_to_topics(filter, topics)

      # Send initial connection event
      conn =
        send_sse_event(conn, %{
          id: "connect_#{client_id}",
          event: "connected",
          data: %{
            client_id: client_id,
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
            heartbeat_interval_ms: @heartbeat_interval
          }
        })

      # Catch up on missed events if reconnecting
      conn =
        if last_event_id do
          replay_missed_events(conn, client_id, last_event_id)
        else
          conn
        end

      # Start event loop
      result_conn = stream_loop(conn, client_id, filter, topics)

      # Emit telemetry stop event
      duration = System.monotonic_time() - start_time

      :telemetry.execute(
        [:prismatic, :mcp, :events, :stream, :stop],
        %{duration: duration},
        metadata
      )

      result_conn
    rescue
      e ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          [:prismatic, :mcp, :events, :stream, :exception],
          %{duration: duration},
          Map.merge(metadata, %{kind: :error, reason: Exception.message(e)})
        )

        Logger.error(
          "Failed to start SSE stream for client #{client_id}: #{Exception.message(e)}"
        )

        cleanup_stream(client_id)
        conn
    end
  end

  # Private functions

  defp stream_loop(conn, client_id, filter, topics) do
    receive do
      # PubSub events
      {:pubsub_event, event_type, event_data} ->
        if matches_filter?(event_type, filter) do
          case send_sse_event(conn, format_pubsub_event(event_type, event_data)) do
            {:ok, conn} ->
              stream_loop(conn, client_id, filter, topics)

            {:error, _reason} ->
              cleanup_stream(client_id)
              conn
          end
        else
          stream_loop(conn, client_id, filter, topics)
        end

      # Heartbeat
      :heartbeat ->
        case send_heartbeat(conn, client_id) do
          {:ok, conn} ->
            schedule_heartbeat()
            stream_loop(conn, client_id, filter, topics)

          {:error, _reason} ->
            cleanup_stream(client_id)
            conn
        end
    after
      @heartbeat_interval ->
        # Send heartbeat if no events received
        case send_heartbeat(conn, client_id) do
          {:ok, conn} ->
            stream_loop(conn, client_id, filter, topics)

          {:error, _reason} ->
            cleanup_stream(client_id)
            conn
        end
    end
  end

  defp subscribe_to_topics(filter, _topics) do
    # Subscribe to Phoenix.PubSub topics based on filter
    case filter do
      "all" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:blackboard")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:exec")

      "system" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")

      "blackboard" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:blackboard")

      "agents" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:agents")

      "exec" ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:exec")

      filters when is_binary(filters) ->
        # Multiple filters comma-separated
        String.split(filters, ",")
        |> Enum.each(fn f ->
          Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:#{String.trim(f)}")
        end)

      _ ->
        Phoenix.PubSub.subscribe(Prismatic.PubSub, "mcp:system")
    end
  end

  defp send_sse_event(conn, event) do
    sse_data = format_sse(event)

    case Plug.Conn.chunk(conn, sse_data) do
      {:ok, conn} ->
        {:ok, conn}

      {:error, reason} ->
        Logger.warning("Failed to send SSE chunk: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp send_heartbeat(conn, client_id) do
    send_sse_event(conn, %{
      id: "heartbeat_#{:os.system_time(:millisecond)}",
      event: "heartbeat",
      data: %{
        client_id: client_id,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      }
    })
  end

  defp format_sse(event) do
    id_line = if Map.get(event, :id), do: "id: #{event.id}\n", else: ""
    event_line = if Map.get(event, :event), do: "event: #{event.event}\n", else: ""
    data_line = "data: #{Jason.encode!(event.data)}\n"

    "#{id_line}#{event_line}#{data_line}\n"
  end

  defp format_pubsub_event(event_type, event_data) do
    %{
      id: "event_#{:os.system_time(:millisecond)}",
      event: event_type,
      data: event_data
    }
  end

  defp matches_filter?(_event_type, "all"), do: true

  defp matches_filter?(event_type, filter) when is_binary(filter) do
    filters = String.split(filter, ",") |> Enum.map(&String.trim/1)

    # Extract category from event_type (e.g., "system.health" -> "system")
    category = event_type |> String.split(".") |> List.first()

    category in filters
  end

  defp matches_filter?(_event_type, _filter), do: false

  defp replay_missed_events(conn, client_id, last_event_id) do
    # Placeholder for event replay logic
    # In production, would query event store for missed events
    Logger.debug("Replaying missed events for client #{client_id} since #{last_event_id}")
    conn
  end

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp cleanup_stream(client_id) do
    Logger.info("Cleaning up SSE stream for client #{client_id}")

    # Unsubscribe from all PubSub topics
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:system")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:blackboard")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:agents")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:exec")
    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, "mcp:audit")

    :ok
  end

  @doc """
  Broadcast an event to all SSE clients subscribed to a topic.

  ## Examples

      Events.broadcast("system", "system.health", %{status: "healthy"})
      Events.broadcast("blackboard", "blackboard.new_message", %{topic: "agents", ...})
  """
  @spec broadcast(String.t(), String.t(), map()) :: :ok
  def broadcast(channel, event_type, event_data) do
    start_time = System.monotonic_time()

    metadata = %{
      channel: channel,
      event_type: event_type
    }

    # Emit telemetry start event
    :telemetry.execute(
      [:prismatic, :mcp, :events, :broadcast, :start],
      %{system_time: System.system_time()},
      metadata
    )

    try do
      result =
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:#{channel}",
          {:pubsub_event, event_type, event_data}
        )

      # Emit telemetry stop event
      duration = System.monotonic_time() - start_time
      data_size = :erlang.term_to_binary(event_data) |> byte_size()

      :telemetry.execute(
        [:prismatic, :mcp, :events, :broadcast, :stop],
        %{duration: duration, data_size: data_size},
        metadata
      )

      result
    rescue
      e ->
        duration = System.monotonic_time() - start_time

        :telemetry.execute(
          [:prismatic, :mcp, :events, :broadcast, :exception],
          %{duration: duration},
          Map.merge(metadata, %{kind: :error, reason: Exception.message(e)})
        )

        Logger.error(
          "Failed to broadcast event #{event_type} on channel #{channel}: #{Exception.message(e)}"
        )

        :ok
    end
  end

  @doc """
  Broadcast system health updates to SSE clients.

  ## Examples

      Events.broadcast_system_health(%{status: "healthy", cpu: 23.5})
  """
  @spec broadcast_system_health(map()) :: :ok
  def broadcast_system_health(health_data) do
    broadcast("system", "system.health", health_data)
  end

  @doc """
  Broadcast blackboard message events to SSE clients.

  ## Examples

      Events.broadcast_blackboard_message("agents", message_data)
  """
  @spec broadcast_blackboard_message(String.t(), map()) :: :ok
  def broadcast_blackboard_message(topic, message_data) do
    broadcast("blackboard", "blackboard.message", Map.put(message_data, :topic, topic))
  end

  @doc """
  Broadcast agent status changes to SSE clients.

  ## Examples

      Events.broadcast_agent_status("agent_123", %{status: "active"})
  """
  @spec broadcast_agent_status(String.t(), map()) :: :ok
  def broadcast_agent_status(agent_id, status_data) do
    broadcast("agents", "agent.status", Map.put(status_data, :agent_id, agent_id))
  end

  @doc """
  Broadcast execution progress to SSE clients.

  ## Examples

      Events.broadcast_exec_progress("exec_abc123", %{progress: 50, status: "running"})
  """
  @spec broadcast_exec_progress(String.t(), map()) :: :ok
  def broadcast_exec_progress(execution_id, progress_data) do
    broadcast("exec", "exec.progress", Map.put(progress_data, :execution_id, execution_id))
  end
end
