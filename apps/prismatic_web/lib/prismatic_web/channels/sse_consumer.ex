defmodule PrismaticWeb.SSEConsumer do
  @moduledoc """
  SSE (Server-Sent Events) consumer for /mcp/events endpoint.

  Establishes a persistent connection to the MCP events stream and broadcasts
  events to the Phoenix PubSub system for LiveView consumption.

  ## Architecture

  ```
  MCP /mcp/events (SSE) → SSEConsumer → PubSub → PromptIdeLive → UI
  ```

  ## Event Types

  - `execution.progress` - Execution progress updates
  - `execution.step_complete` - Individual step completion
  - `execution.complete` - Full execution completion
  - `execution.error` - Execution errors
  - `heartbeat` - Connection health check

  ## Usage

  ```elixir
  # Start consumer for an execution
  {:ok, pid} = SSEConsumer.start_link(execution_id)

  # Consumer automatically broadcasts events to:
  Phoenix.PubSub.broadcast(Prismatic.PubSub, "mcp:events", {:sse_event, event})

  # Stop consumer
  SSEConsumer.stop(pid)
  ```

  ## Configuration

  ```elixir
  config :prismatic_web, :mcp,
    base_url: "http://localhost:4001",
    timeout: 30_000,
    reconnect_interval: 5_000
  ```
  """

  use GenServer

  require Logger

  @reconnect_interval 5_000

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the SSE consumer for a specific execution.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(execution_id) do
    GenServer.start_link(__MODULE__, execution_id, name: via_tuple(execution_id))
  end

  @doc """
  Stops the SSE consumer.
  """
  @spec stop(term()) :: term()
  @impl true
  def stop(pid_or_execution_id) do
    pid =
      case pid_or_execution_id do
        pid when is_pid(pid) -> pid
        execution_id -> GenServer.whereis(via_tuple(execution_id))
      end

    if pid, do: GenServer.stop(pid)
  end

  # ============================================================================
  # Server Callbacks
  # ============================================================================

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(execution_id) do
    state = %{
      execution_id: execution_id,
      connection: nil,
      buffer: "",
      last_event_id: nil,
      reconnect_attempts: 0
    }

    # Start connection asynchronously
    send(self(), :connect)

    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:connect, state) do
    case establish_connection(state.execution_id, state.last_event_id) do
      {:ok, connection} ->
        Logger.info("SSE connected for execution: #{state.execution_id}")

        {:noreply, %{state | connection: connection, reconnect_attempts: 0}}

      {:error, reason} ->
        Logger.warning("SSE connection failed: #{inspect(reason)}, retrying...")

        Process.send_after(self(), :connect, reconnect_interval(state.reconnect_attempts))

        {:noreply, %{state | reconnect_attempts: state.reconnect_attempts + 1}}
    end
  end

  @impl GenServer
  def handle_info({:http_response, data}, state) do
    # Append to buffer and process SSE events
    buffer = state.buffer <> data
    {events, remaining_buffer} = parse_sse_events(buffer)

    # Broadcast each event to PubSub
    Enum.each(events, fn event ->
      broadcast_event(event)
    end)

    # Update last event ID if present
    last_event_id =
      case List.last(events) do
        %{id: id} when id != nil -> id
        _ -> state.last_event_id
      end

    {:noreply, %{state | buffer: remaining_buffer, last_event_id: last_event_id}}
  end

  @impl GenServer
  def handle_info({:http_error, reason}, state) do
    Logger.error("SSE connection error: #{inspect(reason)}")

    broadcast_error(reason)

    # Reconnect
    send(self(), :connect)

    {:noreply, %{state | connection: nil, buffer: ""}}
  end

  @impl GenServer
  def handle_info({:http_close}, state) do
    Logger.info("SSE connection closed for execution: #{state.execution_id}")

    # Try reconnecting if execution is still active
    send(self(), :connect)

    {:noreply, %{state | connection: nil, buffer: ""}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp establish_connection(execution_id, last_event_id) do
    url = build_sse_url(execution_id, last_event_id)

    headers =
      [
        {"Accept", "text/event-stream"},
        {"Cache-Control", "no-cache"}
      ] ++
        if last_event_id do
          [{"Last-Event-ID", last_event_id}]
        else
          []
        end

    # Use Req library for streaming HTTP
    case [url: url, headers: headers]
         |> Req.new()
         |> Req.Request.put_private(:async, true)
         |> Req.get(
           into: fn {:data, data}, {req, resp} ->
             send(self(), {:http_response, data})
             {:cont, {req, resp}}
           end
         ) do
      {:ok, _response} ->
        {:ok, :connected}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_sse_url(execution_id, last_event_id) do
    # Use centralized MCP configuration
    env = Application.get_env(:mix, :env, :dev)
    mcp_config = Application.get_env(:prismatic, :urls_mcp, %{})
    env_config = Map.get(mcp_config, env, %{})

    base_url =
      Application.get_env(:prismatic_web, :mcp)[:base_url] ||
        Map.get(env_config, :sse_base_url) ||
        "http://localhost:4001"

    url = "#{base_url}/mcp/events?execution_id=#{execution_id}"

    if last_event_id do
      "#{url}&last_event_id=#{last_event_id}"
    else
      url
    end
  end

  defp parse_sse_events(buffer) do
    # SSE format:
    # event: event_type
    # data: {"key": "value"}
    # id: event_id
    # <blank line>

    lines = String.split(buffer, "\n")
    {events, remaining} = extract_events(lines, [], [])

    remaining_buffer = Enum.join(remaining, "\n")

    {events, remaining_buffer}
  end

  defp extract_events([], events, current_lines) do
    {Enum.reverse(events), Enum.reverse(current_lines)}
  end

  defp extract_events(["" | rest], events, current_lines) do
    # Blank line indicates end of event
    case build_event(Enum.reverse(current_lines)) do
      {:ok, event} ->
        extract_events(rest, [event | events], [])

      :incomplete ->
        extract_events(rest, events, [])
    end
  end

  defp extract_events([line | rest], events, current_lines) do
    extract_events(rest, events, [line | current_lines])
  end

  defp build_event(lines) do
    event =
      Enum.reduce(lines, %{}, fn line, acc ->
        case String.split(line, ": ", parts: 2) do
          ["event", type] -> Map.put(acc, :type, type)
          ["data", data] -> Map.put(acc, :data, Jason.decode!(data))
          ["id", id] -> Map.put(acc, :id, id)
          _ -> acc
        end
      end)

    if Map.has_key?(event, :type) do
      {:ok, Map.put(event, :timestamp, System.system_time(:millisecond))}
    else
      :incomplete
    end
  end

  defp broadcast_event(%{type: "heartbeat"} = event) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:events",
      {:sse_heartbeat, event.timestamp}
    )
  end

  defp broadcast_event(event) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:events",
      {:sse_event, event}
    )
  end

  defp broadcast_error(reason) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:events",
      {:sse_error, inspect(reason)}
    )
  end

  defp reconnect_interval(attempts) do
    # Exponential backoff: 5s, 10s, 20s, 40s, max 60s
    (@reconnect_interval * :math.pow(2, attempts)) |> min(60_000) |> trunc()
  end

  defp via_tuple(execution_id) do
    {:via, Registry, {PrismaticWeb.SSERegistry, execution_id}}
  end
end
