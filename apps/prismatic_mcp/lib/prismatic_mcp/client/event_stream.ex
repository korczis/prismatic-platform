defmodule PrismaticMcp.Client.EventStream do
  @moduledoc """
  MCP Event Streaming Module.

  Supports multiple streaming strategies:
  1. **Server-Sent Events (SSE)** - Preferred HTTP-based streaming
  2. **WebSocket** - Full-duplex communication
  3. **Polling Fallback** - When streaming is unavailable (≤5s interval)

  ## Streaming Architecture

  ```
  ┌─────────────────────────────────────┐
  │ EventStream.subscribe()             │
  └────────────┬────────────────────────┘
               │
               ├─ Try SSE (/mcp/events)
               │     │
               │     ├─ Success → SSE Worker
               │     │              │
               │     │              ├─ Parse SSE events
               │     │              ├─ Send to subscriber
               │     │              └─ Handle reconnect
               │     │
               │     └─ Fail → Try WebSocket
               │
               ├─ Try WebSocket (/mcp/stream)
               │     │
               │     ├─ Success → WS Worker
               │     │              │
               │     │              ├─ Parse WS messages
               │     │              ├─ Send to subscriber
               │     │              └─ Handle reconnect
               │     │
               │     └─ Fail → Polling Fallback
               │
               └─ Polling (/mcp/events with last_event_id)
                     │
                     ├─ Poll every 5s
                     ├─ Track last_event_id
                     └─ Send events to subscriber
  ```

  ## Event Message Format

      {:mcp_event, event_type, payload}

  Sent to the subscriber process for all received events.

  ## Examples

      # Subscribe with SSE (preferred)
      {:ok, stream_pid} = EventStream.subscribe(
        "http://localhost:4000",
        %{events: "/mcp/events"},
        "auth_token_here",
        self()
      )

      # Start polling fallback
      {:ok, poll_pid} = EventStream.start_polling(
        "http://localhost:4000",
        %{events: "/mcp/events"},
        "auth_token_here",
        self(),
        interval: 5_000
      )

      # Receive events
      receive do
        {:mcp_event, "agent.started", %{"agent_id" => "osint_001"}} ->
          # Process the event (NOTE: never write to stdout in MCP stdio mode —
          # stdout is reserved for JSON-RPC; use Logger.info/2 instead).
          :ok
      end
  """

  use GenServer
  require Logger

  @polling_interval :timer.seconds(5)
  @reconnect_delay :timer.seconds(2)
  @max_reconnect_attempts 5

  # Client API

  @doc """
  Subscribes to MCP events via SSE or WebSocket.

  Returns `{:ok, stream_pid}` or `{:error, reason}`.
  """
  @spec subscribe(term(), term(), term(), term(), term()) :: term()
  def subscribe(base_url, endpoints, auth_token, subscriber_pid, timeout \\ :timer.seconds(30)) do
    # Try SSE first
    case try_sse_subscription(base_url, endpoints, auth_token, subscriber_pid, timeout) do
      {:ok, sse_pid} ->
        {:ok, sse_pid}

      {:error, _} ->
        # Try WebSocket
        case try_websocket_subscription(base_url, endpoints, auth_token, subscriber_pid) do
          {:ok, ws_pid} ->
            {:ok, ws_pid}

          {:error, _} ->
            # Streaming not available
            {:error, :streaming_unavailable}
        end
    end
  end

  @doc """
  Starts polling fallback when streaming is unavailable.

  Returns `{:ok, poll_pid}`.
  """
  @spec start_polling(term(), term(), term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_polling(base_url, endpoints, auth_token, subscriber_pid, opts \\ []) do
    interval = Keyword.get(opts, :interval, @polling_interval)

    state = %{
      base_url: base_url,
      endpoints: endpoints,
      auth_token: auth_token,
      subscriber_pid: subscriber_pid,
      interval: interval,
      last_event_id: nil,
      reconnect_attempts: 0
    }

    GenServer.start_link(__MODULE__, {:polling, state})
  end

  # SSE Subscription
  defp try_sse_subscription(base_url, endpoints, auth_token, subscriber_pid, timeout) do
    events_url = build_url(base_url, Map.get(endpoints, :events) || "/mcp/events")

    state = %{
      url: events_url,
      auth_token: auth_token,
      subscriber_pid: subscriber_pid,
      timeout: timeout,
      reconnect_attempts: 0,
      buffer: ""
    }

    GenServer.start_link(__MODULE__, {:sse, state})
  end

  # WebSocket Subscription
  defp try_websocket_subscription(base_url, endpoints, auth_token, subscriber_pid) do
    # WebSocket URL (convert http:// to ws://)
    stream_path = Map.get(endpoints, :stream) || Map.get(endpoints, :events) || "/mcp/stream"
    ws_url = build_ws_url(base_url, stream_path)

    state = %{
      url: ws_url,
      auth_token: auth_token,
      subscriber_pid: subscriber_pid,
      ws_conn: nil,
      reconnect_attempts: 0
    }

    GenServer.start_link(__MODULE__, {:websocket, state})
  end

  # Server Callbacks - SSE Mode

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  def init({:sse, state}) do
    Logger.info("[MCP EventStream] Starting SSE stream: #{state.url}")
    send(self(), :connect_sse)
    {:ok, Map.put(state, :mode, :sse)}
  end

  # Server Callbacks - WebSocket Mode

  @impl true
  def init({:websocket, state}) do
    Logger.info("[MCP EventStream] Starting WebSocket stream: #{state.url}")
    send(self(), :connect_ws)
    {:ok, Map.put(state, :mode, :websocket)}
  end

  # Server Callbacks - Polling Mode

  @impl true
  def init({:polling, state}) do
    Logger.info("[MCP EventStream] Starting polling mode (interval: #{state.interval}ms)")
    send(self(), :poll)
    {:ok, Map.put(state, :mode, :polling)}
  end

  # SSE Connection - Note: Req doesn't support streaming SSE out of the box
  # For production, consider using :gun or implement SSE parser manually
  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  def handle_info(:connect_sse, %{mode: :sse} = state) do
    # Simplified SSE connection - in production use proper SSE library
    Logger.warning(
      "[MCP EventStream] SSE streaming requires additional library (gun, eventsource_ex)"
    )

    Logger.info("[MCP EventStream] Falling back to polling mode")

    # Convert to polling mode instead
    send(self(), :poll)
    {:noreply, %{state | mode: :polling, interval: @polling_interval, last_event_id: nil}}
  end

  # Note: These SSE handlers are placeholders for when proper SSE support is added
  @impl true
  def handle_info({:sse_chunk, chunk}, %{mode: :sse} = state) do
    # Append chunk to buffer
    buffer = state.buffer <> chunk

    # Parse SSE events from buffer
    {events, remaining_buffer} = parse_sse_events(buffer)

    # Send events to subscriber
    Enum.each(events, fn event ->
      send(state.subscriber_pid, {:mcp_event, event.type, event.data})
    end)

    {:noreply, %{state | buffer: remaining_buffer}}
  end

  @impl true
  def handle_info(:sse_end, %{mode: :sse} = state) do
    Logger.warning("[MCP EventStream] SSE connection ended, reconnecting...")
    handle_reconnect(state)
  end

  # WebSocket Connection
  @impl true
  def handle_info(:connect_ws, %{mode: :websocket} = state) do
    # This is a simplified WebSocket connection
    # In production, use a proper WebSocket client like :gun or :websocket_client
    Logger.warning("[MCP EventStream] WebSocket support not yet implemented, use SSE or polling")
    {:stop, :normal, state}
  end

  # Polling Mode
  @impl true
  def handle_info(:poll, %{mode: :polling} = state) do
    events_url = build_url(state.base_url, Map.get(state.endpoints, :events) || "/mcp/events")

    # Add last_event_id query parameter if we have one
    url =
      if state.last_event_id do
        events_url <> "?since=#{state.last_event_id}"
      else
        events_url
      end

    headers = build_auth_headers(state.auth_token)

    case Req.get(url, headers: headers, receive_timeout: state.interval, retry: false) do
      {:ok, %Req.Response{status: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"ok" => true, "data" => %{"events" => events}}} when is_list(events) ->
            # Process events
            last_id = process_polled_events(events, state.subscriber_pid, state.last_event_id)

            # Schedule next poll
            Process.send_after(self(), :poll, state.interval)
            {:noreply, %{state | last_event_id: last_id, reconnect_attempts: 0}}

          {:ok, %{"events" => events}} when is_list(events) ->
            last_id = process_polled_events(events, state.subscriber_pid, state.last_event_id)
            Process.send_after(self(), :poll, state.interval)
            {:noreply, %{state | last_event_id: last_id, reconnect_attempts: 0}}

          _ ->
            # Empty or invalid response, continue polling
            Process.send_after(self(), :poll, state.interval)
            {:noreply, state}
        end

      {:ok, %Req.Response{status: status}} ->
        Logger.warning("[MCP EventStream] Polling returned status #{status}")
        Process.send_after(self(), :poll, state.interval)
        {:noreply, state}

      {:error, reason} ->
        Logger.error("[MCP EventStream] Polling failed: #{inspect(reason)}")
        Process.send_after(self(), :poll, state.interval * 2)
        {:noreply, %{state | reconnect_attempts: state.reconnect_attempts + 1}}
    end
  end

  # Helpers

  defp parse_sse_events(buffer) do
    # SSE format:
    # id: event_001
    # event: system.health
    # data: {"status": "healthy"}
    #
    # (blank line separates events)

    lines = String.split(buffer, "\n")

    {events, remaining} =
      Enum.reduce(lines, {[], %{current: %{}, buffer: []}}, fn line, {events, acc} ->
        cond do
          # Blank line = event complete
          String.trim(line) == "" and map_size(acc.current) > 0 ->
            event = %{
              id: Map.get(acc.current, "id"),
              type: Map.get(acc.current, "event", "message"),
              data: parse_sse_data(Map.get(acc.current, "data", "{}"))
            }

            {[event | events], %{current: %{}, buffer: []}}

          # Parse SSE field
          String.contains?(line, ":") ->
            [field, value] = String.split(line, ":", parts: 2)
            field = String.trim(field)
            value = String.trim(value)

            current = Map.put(acc.current, field, value)
            {events, %{acc | current: current}}

          # Incomplete line, add to buffer
          true ->
            {events, %{acc | buffer: [line | acc.buffer]}}
        end
      end)

    # Reconstruct remaining buffer
    remaining_buffer = Enum.reverse(remaining.buffer) |> Enum.join("\n")

    {Enum.reverse(events), remaining_buffer}
  end

  defp parse_sse_data(data_string) do
    case Jason.decode(data_string) do
      {:ok, data} -> data
      _ -> %{raw: data_string}
    end
  end

  defp process_polled_events(events, subscriber_pid, last_event_id) do
    Enum.reduce(events, last_event_id, fn event, current_last_id ->
      event_id = event["id"] || Map.get(event, :id)

      event_type =
        event["event_type"] || event["event"] || Map.get(event, :event_type) || "message"

      payload =
        Map.get(event, "data") || Map.get(event, "payload") || Map.get(event, :data) ||
          Map.get(event, :payload, %{})

      send(subscriber_pid, {:mcp_event, event_type, payload})

      event_id || current_last_id
    end)
  end

  defp handle_reconnect(state) do
    if state.reconnect_attempts < @max_reconnect_attempts do
      Logger.info(
        "[MCP EventStream] Reconnecting (attempt #{state.reconnect_attempts + 1}/#{@max_reconnect_attempts})"
      )

      Process.send_after(self(), :connect_sse, @reconnect_delay)
      {:noreply, %{state | reconnect_attempts: state.reconnect_attempts + 1}}
    else
      Logger.error("[MCP EventStream] Max reconnect attempts reached, stopping")
      {:stop, :normal, state}
    end
  end

  defp build_url(base_url, path) do
    URI.merge(base_url, path) |> to_string()
  end

  defp build_ws_url(base_url, path) do
    uri = URI.parse(base_url)

    ws_scheme =
      case uri.scheme do
        "https" -> "wss"
        "http" -> "ws"
        other -> other
      end

    %{uri | scheme: ws_scheme, path: path} |> to_string()
  end

  defp build_auth_headers(nil), do: []

  defp build_auth_headers(token) when is_binary(token) do
    [{"Authorization", "Bearer #{token}"}]
  end
end
