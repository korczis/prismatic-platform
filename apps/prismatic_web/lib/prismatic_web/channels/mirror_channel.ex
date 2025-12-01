defmodule PrismaticWeb.MirrorChannel do
  @moduledoc """
  WebSocket mirror channel for bidirectional diagnostic echo.

  ## Features

  - **Bidirectional Echo**: Mirrors all client messages back with metadata
  - **Chaos Engineering**: Per-message delay, jitter, and drop rate
  - **Connection Tracking**: Join/leave timestamps, message counts
  - **PII Redaction**: Automatic redaction of sensitive data patterns
  - **Heartbeat**: Periodic connection health checks

  ## Usage

  ```javascript
  import {Socket} from "phoenix"

  const socket = new Socket("/socket", {});
  socket.connect();

  const channel = socket.channel("mirror:session123", {
    chaos_delay_ms: 100,
    chaos_jitter_ms: 50,
    chaos_drop_rate: 0.1
  });

  channel.join()
    .receive("ok", resp => console.log("Joined:", resp))
    .receive("error", resp => console.error("Failed:", resp));

  channel.on("mirror", msg => console.log("Mirror:", msg));
  channel.on("heartbeat", msg => console.log("Heartbeat:", msg));

  channel.push("echo", {test: "data"});
  ```

  ## Events

  - **Client → Server**: `echo` - Send data to mirror
  - **Server → Client**: `mirror` - Mirrored data with metadata
  - **Server → Client**: `heartbeat` - Connection health (every 30s)
  - **Server → Client**: `stats` - Session statistics
  """

  use PrismaticWeb, :channel

  alias Phoenix.PubSub

  require Logger

  @heartbeat_interval 30_000
  @max_delay_ms 5000
  @max_jitter_ms 2000

  # ============================================================================
  # Channel Lifecycle
  # ============================================================================

  @doc """
  Join mirror channel with optional chaos parameters.
  """
  @spec join(term(), term(), term()) :: term()
  def join("mirror:" <> session_id, params, socket) do
    Logger.info("Mirror: Channel join (session=#{session_id})")

    # Extract chaos parameters
    chaos_config = extract_chaos_config(params)

    # Initialize session state
    socket =
      socket
      |> assign(:session_id, session_id)
      |> assign(:chaos_config, chaos_config)
      |> assign(:joined_at, System.monotonic_time(:millisecond))
      |> assign(:message_count, 0)
      |> assign(:bytes_received, 0)
      |> assign(:bytes_sent, 0)

    # Schedule periodic heartbeat
    schedule_heartbeat()

    # Broadcast session joined
    session_info = %{
      id: session_id,
      protocol: "websocket",
      joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      chaos_config: chaos_config
    }

    PubSub.broadcast(Prismatic.PubSub, "mirror:sessions", {:session_joined, session_info})

    # Send join confirmation
    {:ok,
     %{
       session_id: session_id,
       joined_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
       chaos_config: chaos_config,
       heartbeat_interval_ms: @heartbeat_interval
     }, socket}
  end

  # ============================================================================
  # Message Handlers
  # ============================================================================

  @doc """
  Handle echo message from client.

  Mirrors the message back with metadata and applies chaos engineering.
  """
  @spec handle_in(term(), term(), term()) :: term()
  def handle_in("echo", payload, socket) do
    start_time = System.monotonic_time(:millisecond)

    # Apply chaos: should drop this message?
    if should_drop_message?(socket.assigns.chaos_config) do
      Logger.debug("Mirror: Message dropped (chaos, session=#{socket.assigns.session_id})")

      # Send drop notification
      push(socket, "dropped", %{
        reason: "chaos_drop",
        drop_rate: socket.assigns.chaos_config.drop_rate,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
      })

      {:noreply, socket}
    else
      # Apply chaos: delay + jitter
      apply_chaos_delay(socket.assigns.chaos_config)

      # Calculate message size
      payload_json = Jason.encode!(payload)
      payload_size = byte_size(payload_json)

      # Build mirror response
      end_time = System.monotonic_time(:millisecond)
      processing_time_ms = end_time - start_time

      mirror_response = %{
        # Original payload (PII redacted)
        payload: redact_pii_in_payload(payload),
        payload_size_bytes: payload_size,
        # Metadata
        session_id: socket.assigns.session_id,
        message_number: socket.assigns.message_count,
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
        processing_time_ms: processing_time_ms,
        uptime_ms: end_time - socket.assigns.joined_at,
        # Chaos engineering
        chaos_config: socket.assigns.chaos_config,
        chaos_applied: %{
          delay_applied: socket.assigns.chaos_config.delay_ms > 0 or socket.assigns.chaos_config.jitter_ms > 0,
          drop_risk: socket.assigns.chaos_config.drop_rate
        }
      }

      # Send mirror response
      push(socket, "mirror", mirror_response)

      # Broadcast event to LiveView
      broadcast_mirror_event("websocket", "echo", mirror_response)

      # Update statistics
      socket =
        socket
        |> assign(:message_count, socket.assigns.message_count + 1)
        |> assign(:bytes_received, socket.assigns.bytes_received + payload_size)
        |> assign(:bytes_sent, socket.assigns.bytes_sent + byte_size(Jason.encode!(mirror_response)))

      {:noreply, socket}
    end
  end

  @spec handle_in(term(), term(), term()) :: term()
  def handle_in("stats", _payload, socket) do
    current_time = System.monotonic_time(:millisecond)

    stats = %{
      session_id: socket.assigns.session_id,
      joined_at:
        DateTime.utc_now()
        |> DateTime.truncate(:second)
        |> DateTime.add(-div(current_time - socket.assigns.joined_at, 1000), :second),
      uptime_ms: current_time - socket.assigns.joined_at,
      message_count: socket.assigns.message_count,
      bytes_received: socket.assigns.bytes_received,
      bytes_sent: socket.assigns.bytes_sent,
      chaos_config: socket.assigns.chaos_config
    }

    {:reply, {:ok, stats}, socket}
  end

  # ============================================================================
  # System Messages
  # ============================================================================

  @doc """
  Handle periodic heartbeat.
  """
  def handle_info(:heartbeat, socket) do
    current_time = System.monotonic_time(:millisecond)

    heartbeat_data = %{
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second),
      uptime_ms: current_time - socket.assigns.joined_at,
      message_count: socket.assigns.message_count,
      session_id: socket.assigns.session_id
    }

    push(socket, "heartbeat", heartbeat_data)

    # Schedule next heartbeat
    schedule_heartbeat()

    {:noreply, socket}
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp extract_chaos_config(params) do
    %{
      delay_ms: parse_integer(params["chaos_delay_ms"], 0, 0, @max_delay_ms),
      jitter_ms: parse_integer(params["chaos_jitter_ms"], 0, 0, @max_jitter_ms),
      drop_rate: parse_float(params["chaos_drop_rate"], 0.0, 0.0, 1.0)
    }
  end

  defp should_drop_message?(%{drop_rate: drop_rate}) when drop_rate > 0 do
    :rand.uniform() < drop_rate
  end

  defp should_drop_message?(_), do: false

  defp apply_chaos_delay(%{delay_ms: delay, jitter_ms: jitter}) when delay > 0 or jitter > 0 do
    actual_jitter = if jitter > 0, do: :rand.uniform(jitter * 2) - jitter, else: 0
    total_delay = delay + actual_jitter

    if total_delay > 0 do
      Logger.debug("Mirror: Applying chaos delay #{total_delay}ms")
      # Safe: Chaos engineering delay simulation for testing resilience
      :timer.sleep(total_delay)
    end
  end

  defp apply_chaos_delay(_), do: :ok

  defp redact_pii_in_payload(payload) when is_map(payload) do
    Map.new(payload, fn {key, value} -> {key, redact_pii_value(value)} end)
  end

  defp redact_pii_in_payload(payload), do: payload

  defp redact_pii_value(value) when is_binary(value) do
    cond do
      # Email pattern
      String.contains?(value, "@") and String.match?(value, ~r/.+@.+\..+/) ->
        "[EMAIL_REDACTED]"

      # Bearer token pattern
      String.starts_with?(value, "Bearer ") ->
        "[TOKEN_REDACTED]"

      # Password pattern
      String.contains?(String.downcase(value), "password") ->
        "[PASSWORD_REDACTED]"

      true ->
        value
    end
  end

  defp redact_pii_value(value) when is_map(value), do: redact_pii_in_payload(value)
  defp redact_pii_value(value), do: value

  defp schedule_heartbeat do
    Process.send_after(self(), :heartbeat, @heartbeat_interval)
  end

  defp parse_integer(nil, default, _min, _max), do: default

  defp parse_integer(value, default, min, max) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> max(min, min(max, int))
      :error -> default
    end
  end

  defp parse_integer(value, _default, min, max) when is_integer(value) do
    max(min, min(max, value))
  end

  defp parse_integer(_, default, _, _), do: default

  defp parse_float(nil, default, _min, _max), do: default

  defp parse_float(value, default, min, max) when is_binary(value) do
    case Float.parse(value) do
      {float, _} -> max(min, min(max, float))
      :error -> default
    end
  end

  defp parse_float(value, _default, min, max) when is_float(value) do
    max(min, min(max, value))
  end

  defp parse_float(_, default, _, _), do: default

  # Broadcast mirror event to LiveView subscribers
  defp broadcast_mirror_event(protocol, type, data) do
    event = %{
      id: generate_event_id(),
      protocol: protocol,
      type: type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.truncate(:second)
    }

    PubSub.broadcast(Prismatic.PubSub, "mirror:events", {:mirror_event, event})
  end

  defp generate_event_id do
    "evt-" <> Base.encode16(:crypto.strong_rand_bytes(4), case: :lower)
  end
end
