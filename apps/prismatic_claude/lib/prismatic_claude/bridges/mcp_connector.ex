defmodule PrismaticClaude.Bridges.McpConnector do
  @moduledoc """
  MCP Connector - Bidirectional bridge between Claude Code and Prismatic MCP Server

  ## Architecture

  ```
  Claude Code (Client)
      ↕ (MCP Protocol)
  McpConnector (This Module)
      ↕ (HTTP/WebSocket)
  Prismatic MCP Server (localhost:4000/api/mcp)
  ```

  ## Features
  - Automatic connection establishment and reconnection
  - Request/response proxying
  - Event streaming (Server-Sent Events)
  - Tool discovery and execution
  - Blackboard integration
  - Context synchronization

  ## Usage

      # In Claude Code session
      # The connector automatically establishes connection on app startup

      # From Elixir/IEx
      iex> PrismaticClaude.Bridges.McpConnector.describe()
      {:ok, %{capabilities: [...], tools: [...]}}

      iex> PrismaticClaude.Bridges.McpConnector.exec_tool("compile_scan", %{})
      {:ok, %{warnings: 0, errors: 0}}

      iex> PrismaticClaude.Bridges.McpConnector.subscribe_events(["coordination", "artifacts"])
      :ok
  """

  use GenServer
  require Logger

  @mcp_base_url "http://localhost:4000/api/mcp"
  @reconnect_interval 5_000
  @request_timeout 30_000

  ## Client API

  @doc "Start the MCP Connector GenServer"
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> PrismaticClaude.Bridges.McpConnector.start_link(arg_1)
    result

    iex> PrismaticClaude.Bridges.McpConnector.start_link(arg_2)
    result

    iex> PrismaticClaude.Bridges.McpConnector.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get MCP server description and capabilities"
  @spec describe() :: term()
  def describe do
    GenServer.call(__MODULE__, :describe, 30_000)
  end

  @doc "Get current MCP server state"
  @spec state(term()) :: term()
  @doc """
  Executes state.

    iex> PrismaticClaude.Bridges.McpConnector.state(arg_1)
    result

    iex> PrismaticClaude.Bridges.McpConnector.state(arg_2)
    result

    iex> PrismaticClaude.Bridges.McpConnector.state(arg_3)
    result
  """
  def state(scope \\ :all) do
    GenServer.call(__MODULE__, {:state, scope}, 30_000)
  end

  @doc "List available MCP tools"
  @spec list_tools() :: list()
  def list_tools do
    GenServer.call(__MODULE__, :list_tools, 30_000)
  end

  @doc "Execute an MCP tool"
  @spec exec_tool(term(), term(), term()) :: term()
  @doc """
  Executes exec tool.

    iex> PrismaticClaude.Bridges.McpConnector.exec_tool("name_1", arg_1, arg_1)
    result

    iex> PrismaticClaude.Bridges.McpConnector.exec_tool("name_2", arg_2, arg_2)
    result

    iex> PrismaticClaude.Bridges.McpConnector.exec_tool("name_3", arg_3, arg_3)
    result
  """
  def exec_tool(tool_name, args, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    timeout = Keyword.get(opts, :timeout, @request_timeout)

    GenServer.call(__MODULE__, {:exec_tool, tool_name, args, dry_run}, timeout)
  end

  @doc "Subscribe to MCP event streams"
  @spec subscribe_events(term()) :: term()
  @doc """
  Subscribes events.

    iex> PrismaticClaude.Bridges.McpConnector.subscribe_events(arg_1)
    result

    iex> PrismaticClaude.Bridges.McpConnector.subscribe_events(arg_2)
    result

    iex> PrismaticClaude.Bridges.McpConnector.subscribe_events(arg_3)
    result
  """
  def subscribe_events(filters \\ ["all"]) do
    GenServer.call(__MODULE__, {:subscribe_events, filters}, 30_000)
  end

  @doc "Get connection status"
  @spec status() :: term()
  def status do
    GenServer.call(__MODULE__, :status, 30_000)
  end

  @doc "Reconnect to MCP server"
  @spec reconnect() :: term()
  def reconnect do
    GenServer.call(__MODULE__, :reconnect, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

    iex> PrismaticClaude.Bridges.McpConnector.init([])
    result

    iex> PrismaticClaude.Bridges.McpConnector.init([])
    result

    iex> PrismaticClaude.Bridges.McpConnector.init([])
    result
  """
  def init(_opts) do
    Logger.info("[McpConnector] Initializing MCP bridge to Prismatic server...")

    # Attempt initial connection
    send(self(), :connect)

    state = %{
      connected: false,
      last_ping: nil,
      tools: [],
      capabilities: [],
      event_subscribers: [],
      stats: %{
        requests: 0,
        errors: 0,
        events_received: 0
      }
    }

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from.

    iex> PrismaticClaude.Bridges.McpConnector.handle_call(:value, arg_1, match_1)
    result

    iex> PrismaticClaude.Bridges.McpConnector.handle_call(:value, arg_2, match_2)
    result

    iex> PrismaticClaude.Bridges.McpConnector.handle_call(:value, arg_3, match_3)
    result
  """
  def handle_call(:describe, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

  @impl GenServer
  def handle_call(:describe, _from, state) do
    case http_get("/describe") do
      {:ok, data} ->
        new_state = %{state |
          tools: Map.get(data, "tools", []),
          capabilities: Map.get(data, "capabilities", [])
        }
        {:reply, {:ok, data}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, update_in(state.stats.errors, &(&1 + 1))}
    end
  end

  @impl GenServer
  def handle_call({:state, _scope}, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

  @impl GenServer
  def handle_call({:state, scope}, _from, state) do
    case http_get("/state?scope=#{scope}") do
      {:ok, data} ->
        {:reply, {:ok, data}, update_in(state.stats.requests, &(&1 + 1))}

      {:error, reason} ->
        {:reply, {:error, reason}, update_in(state.stats.errors, &(&1 + 1))}
    end
  end

  @impl GenServer
  def handle_call(:list_tools, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

  @impl GenServer
  def handle_call(:list_tools, _from, state) do
    case http_get("/tools") do
      {:ok, tools} ->
        {:reply, {:ok, tools}, %{state | tools: tools}}

      {:error, reason} ->
        {:reply, {:error, reason}, update_in(state.stats.errors, &(&1 + 1))}
    end
  end

  @impl GenServer
  def handle_call({:exec_tool, _tool_name, _args, _dry_run}, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

  @impl GenServer
  def handle_call({:exec_tool, tool_name, args, dry_run}, _from, state) do
    payload = %{
      tool: tool_name,
      args: args,
      dry_run: dry_run
    }

    case http_post("/exec", payload) do
      {:ok, result} ->
        emit_telemetry(:tool_executed, %{tool: tool_name, dry_run: dry_run})
        {:reply, {:ok, result}, update_in(state.stats.requests, &(&1 + 1))}

      {:error, reason} ->
        emit_telemetry(:tool_failed, %{tool: tool_name, reason: reason})
        {:reply, {:error, reason}, update_in(state.stats.errors, &(&1 + 1))}
    end
  end

  @impl GenServer
  def handle_call({:subscribe_events, filters}, from, state) do
    # Start SSE stream in background
    Task.start(fn ->
      stream_events(filters, from)
    end)

    new_subscribers = [from | state.event_subscribers]
    {:reply, :ok, %{state | event_subscribers: new_subscribers}}
  end

  @impl GenServer
  def handle_call(:status, _from, state) do
    status = %{
      connected: state.connected,
      last_ping: state.last_ping,
      tools_count: length(state.tools),
      capabilities: state.capabilities,
      stats: state.stats
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:reconnect, _from, state) do
    send(self(), :connect)
    {:reply, :ok, state}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> PrismaticClaude.Bridges.McpConnector.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Bridges.McpConnector.handle_info(:value, %{})
    result

    iex> PrismaticClaude.Bridges.McpConnector.handle_info(:value, %{})
    result
  """
  def handle_info(:connect, state) do
    case attempt_connection() do
      :ok ->
        Logger.info("[McpConnector] ✓ Connected to Prismatic MCP server")

        # Fetch initial data
        send(self(), :fetch_capabilities)

        new_state = %{state |
          connected: true,
          last_ping: DateTime.utc_now() |> DateTime.truncate(:second)
        }

        emit_telemetry(:connected, %{})

        {:noreply, new_state}

      {:error, reason} ->
        Logger.warning("[McpConnector] Failed to connect: #{inspect(reason)}, retrying in #{@reconnect_interval}ms...")

        Process.send_after(self(), :connect, @reconnect_interval)

        {:noreply, %{state | connected: false}}
    end
  end

  @impl GenServer
  def handle_info(:fetch_capabilities, state) do
    case http_get("/describe") do
      {:ok, data} ->
        Logger.info("[McpConnector] Discovered #{length(Map.get(data, "tools", []))} tools")

        new_state = %{state |
          tools: Map.get(data, "tools", []),
          capabilities: Map.get(data, "capabilities", [])
        }

        {:noreply, new_state}

      {:error, _reason} ->
        {:noreply, state}
    end
  end

  @impl GenServer
  def handle_info({:event, event_data}, state) do
    # Broadcast event to subscribers
    Enum.each(state.event_subscribers, fn subscriber ->
      send(subscriber, {:mcp_event, event_data})
    end)

    new_state = update_in(state.stats.events_received, &(&1 + 1))

    {:noreply, new_state}
  end

  ## Private Functions

  defp attempt_connection do
    case http_get("/health") do
      {:ok, %{"status" => "ok"}} -> :ok
      {:ok, _} -> {:error, :unhealthy}
      {:error, reason} -> {:error, reason}
    end
  end

  defp http_get(path) do
    url = "#{@mcp_base_url}#{path}"
    headers = build_headers()

    case Finch.build(:get, url, headers) |> Finch.request(PrismaticClaude.Finch, receive_timeout: 10_000) do
      {:ok, %Finch.Response{status: 200, body: body}} ->
        Jason.decode(body)

      {:ok, %Finch.Response{status: status, body: body}} ->
        {:error, {:http_error, status, body}}

      {:error, reason} ->
        {:error, {:connection_error, reason}}
    end
  rescue
    exception ->
      {:error, {:exception, exception}}
  end

  defp http_post(path, payload) do
    url = "#{@mcp_base_url}#{path}"
    headers = build_headers() ++ [{"content-type", "application/json"}]

    case Jason.encode(payload) do
      {:ok, json} ->
        case Finch.build(:post, url, headers, json) |> Finch.request(PrismaticClaude.Finch, receive_timeout: @request_timeout) do
          {:ok, %Finch.Response{status: 200, body: body}} ->
            Jason.decode(body)

          {:ok, %Finch.Response{status: status, body: body}} ->
            {:error, {:http_error, status, body}}

          {:error, reason} ->
            {:error, {:connection_error, reason}}
        end

      {:error, reason} ->
        {:error, {:json_encode_error, reason}}
    end
  rescue
    exception ->
      {:error, {:exception, exception}}
  end

  defp build_headers do
    token = System.get_env("MCP_TOKEN") || Application.get_env(:prismatic_claude, :mcp_token, "")

    [
      {"x-mcp-token", token},
      {"Accept", "application/json"}
    ]
  end

  defp stream_events(filters, subscriber) do
    # Real SSE streaming implementation using Finch for MCP event streaming
    # Establishes persistent HTTP connection and parses Server-Sent Events

    url = "#{@mcp_base_url}/events"
    headers = build_headers() ++ [{"Accept", "text/event-stream"}]

    # Build query string for filters
    query_params = URI.encode_query(%{filters: Enum.join(filters, ",")})
    full_url = "#{url}?#{query_params}"

    Logger.info("[McpConnector] Starting SSE stream for filters: #{inspect(filters)}")

    # Use Finch.stream for SSE streaming
    request = Finch.build(:get, full_url, headers)

    # Accumulator for partial SSE chunks
    acc = %{buffer: "", subscriber: subscriber, filters: filters, event_count: 0}

    try do
      case Finch.stream(request, PrismaticClaude.Finch, acc, fn
        # Handle response headers
        {:status, status}, acc when status == 200 ->
          Logger.debug("[McpConnector] SSE connection established (status: #{status})")
          {:cont, acc}

        {:status, status}, acc ->
          Logger.error("[McpConnector] SSE connection failed (status: #{status})")
          {:halt, Map.put(acc, :error, {:bad_status, status})}

        # Handle response headers (informational)
        {:headers, _headers}, acc ->
          {:cont, acc}

        # Handle SSE data chunks
        {:data, chunk}, acc ->
          # Append chunk to buffer and process complete SSE events
          updated_buffer = acc.buffer <> chunk
          {events, remaining_buffer} = parse_sse_buffer(updated_buffer)

          # Send parsed events to subscriber
          Enum.each(events, fn event ->
            send_event_to_subscriber(event, acc.subscriber, acc.filters)
          end)

          # Update accumulator with remaining buffer and event count
          updated_acc = %{acc |
            buffer: remaining_buffer,
            event_count: acc.event_count + length(events)
          }

          {:cont, updated_acc}
      end) do
        {:ok, final_acc} ->
          Logger.info("[McpConnector] SSE stream completed",
            event_count: final_acc.event_count,
            filters: filters
          )

          # Emit telemetry for stream completion
          :telemetry.execute(
            [:prismatic_claude, :mcp_connector, :sse_stream, :complete],
            %{event_count: final_acc.event_count},
            %{filters: filters}
          )

          {:ok, final_acc.event_count}

        {:error, reason} ->
          Logger.error("[McpConnector] SSE stream error",
            reason: inspect(reason),
            filters: filters
          )
          {:error, reason}
      end
    rescue
      error ->
        Logger.error("[McpConnector] SSE stream exception",
          error: inspect(error),
          stacktrace: __STACKTRACE__
        )
        {:error, {:exception, error}}
    end
  end

  defp parse_sse_buffer(buffer) do
    # Parse SSE format: "data: {...}\n\n" (events separated by double newline)
    # Returns {parsed_events, remaining_buffer}

    # Split buffer by double newline (SSE event separator)
    parts = String.split(buffer, "\n\n")

    # Last part might be incomplete, keep it in buffer
    {complete_parts, remaining} = case parts do
      [] -> {[], ""}
      parts_list ->
        last_part = List.last(parts_list)
        complete = Enum.drop(parts_list, -1)
        {complete, last_part}
    end

    # Parse each complete SSE event
    events = complete_parts
      |> Enum.map(&parse_sse_event/1)
      |> Enum.filter(fn result -> match?({:ok, _}, result) end)
      |> Enum.map(fn {:ok, event} -> event end)

    {events, remaining}
  end

  defp parse_sse_event(raw_event) do
    # Parse single SSE event: extract data field and decode JSON
    # SSE format: "data: {...}\nevent: event_type\nid: event_id"

    lines = String.split(raw_event, "\n")

    # Extract fields
    event_data = lines
      |> Enum.find(&String.starts_with?(&1, "data: "))
      |> case do
        nil -> nil
        line -> String.replace_prefix(line, "data: ", "")
      end

    event_type = lines
      |> Enum.find(&String.starts_with?(&1, "event: "))
      |> case do
        nil -> "message"  # Default SSE event type
        line -> String.replace_prefix(line, "event: ", "")
      end

    event_id = lines
      |> Enum.find(&String.starts_with?(&1, "id: "))
      |> case do
        nil -> nil
        line -> String.replace_prefix(line, "id: ", "")
      end

    # Decode JSON data
    case event_data do
      nil ->
        {:error, :no_data_field}

      data_string ->
        case Jason.decode(data_string) do
          {:ok, data} ->
            {:ok, %{
              type: event_type,
              id: event_id,
              data: data,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }}

          {:error, reason} ->
            Logger.warning("[McpConnector] Failed to parse SSE event JSON",
              reason: inspect(reason),
              data: data_string
            )
            {:error, {:json_decode_failed, reason}}
        end
    end
  end

  defp send_event_to_subscriber(event, subscriber, filters) do
    # Send parsed SSE event to subscriber process
    # Subscriber is the {pid, tag} from GenServer.call

    case subscriber do
      {pid, _tag} when is_pid(pid) ->
        # Send event to subscriber process
        send(pid, {:mcp_event, event})

        # Also broadcast via PubSub for other listeners
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "mcp:events",
          {:mcp_event, event, filters}
        )

        # Emit telemetry for each event
        :telemetry.execute(
          [:prismatic_claude, :mcp_connector, :event_received],
          %{event_count: 1},
          %{event_type: event.type, filters: filters}
        )

      _ ->
        Logger.warning("[McpConnector] Invalid subscriber for SSE event",
          subscriber: inspect(subscriber)
        )
    end
  end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_claude, :mcp_connector, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end
end
