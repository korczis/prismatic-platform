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
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc "Get MCP server description and capabilities"
  def describe do
    GenServer.call(__MODULE__, :describe)
  end

  @doc "Get current MCP server state"
  def state(scope \\ :all) do
    GenServer.call(__MODULE__, {:state, scope})
  end

  @doc "List available MCP tools"
  def list_tools do
    GenServer.call(__MODULE__, :list_tools)
  end

  @doc "Execute an MCP tool"
  def exec_tool(tool_name, args, opts \\ []) do
    dry_run = Keyword.get(opts, :dry_run, false)
    timeout = Keyword.get(opts, :timeout, @request_timeout)

    GenServer.call(__MODULE__, {:exec_tool, tool_name, args, dry_run}, timeout)
  end

  @doc "Subscribe to MCP event streams"
  def subscribe_events(filters \\ ["all"]) do
    GenServer.call(__MODULE__, {:subscribe_events, filters})
  end

  @doc "Get connection status"
  def status do
    GenServer.call(__MODULE__, :status)
  end

  @doc "Reconnect to MCP server"
  def reconnect do
    GenServer.call(__MODULE__, :reconnect)
  end

  ## Server Callbacks

  @impl true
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
  def handle_call(:describe, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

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

  @impl true
  def handle_call({:state, _scope}, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

  def handle_call({:state, scope}, _from, state) do
    case http_get("/state?scope=#{scope}") do
      {:ok, data} ->
        {:reply, {:ok, data}, update_in(state.stats.requests, &(&1 + 1))}

      {:error, reason} ->
        {:reply, {:error, reason}, update_in(state.stats.errors, &(&1 + 1))}
    end
  end

  @impl true
  def handle_call(:list_tools, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

  def handle_call(:list_tools, _from, state) do
    case http_get("/tools") do
      {:ok, tools} ->
        {:reply, {:ok, tools}, %{state | tools: tools}}

      {:error, reason} ->
        {:reply, {:error, reason}, update_in(state.stats.errors, &(&1 + 1))}
    end
  end

  @impl true
  def handle_call({:exec_tool, _tool_name, _args, _dry_run}, _from, %{connected: false} = state) do
    {:reply, {:error, :not_connected}, state}
  end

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

  @impl true
  def handle_call({:subscribe_events, filters}, from, state) do
    # Start SSE stream in background
    Task.start(fn ->
      stream_events(filters, from)
    end)

    new_subscribers = [from | state.event_subscribers]
    {:reply, :ok, %{state | event_subscribers: new_subscribers}}
  end

  @impl true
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

  @impl true
  def handle_call(:reconnect, _from, state) do
    send(self(), :connect)
    {:reply, :ok, state}
  end

  @impl true
  def handle_info(:connect, state) do
    case attempt_connection() do
      :ok ->
        Logger.info("[McpConnector] ✓ Connected to Prismatic MCP server")

        # Fetch initial data
        send(self(), :fetch_capabilities)

        new_state = %{state |
          connected: true,
          last_ping: DateTime.utc_now()
        }

        emit_telemetry(:connected, %{})

        {:noreply, new_state}

      {:error, reason} ->
        Logger.warning("[McpConnector] Failed to connect: #{inspect(reason)}, retrying in #{@reconnect_interval}ms...")

        Process.send_after(self(), :connect, @reconnect_interval)

        {:noreply, %{state | connected: false}}
    end
  end

  @impl true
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

  @impl true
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

  defp stream_events(filters, _subscriber) do
    # TODO(PLAT-3010): Implement proper SSE streaming with Finch when needed [priority:medium, streaming]
    # For now, return a mock implementation - proper SSE requires careful stream handling
    Logger.info("[McpConnector] Mock event stream started for filters: #{inspect(filters)}")
    {:ok, :mock_stream}
  end

  # TODO(PLAT-3011): Implement SSE chunk parsing when event streaming is needed [priority:low, streaming]
  # defp parse_sse_chunk(chunk) do
  #   # Basic SSE parsing
  #   chunk
  #   |> String.split("\n")
  #   |> Enum.filter(&String.starts_with?(&1, "data: "))
  #   |> Enum.each(fn line ->
  #     data = String.replace_prefix(line, "data: ", "")
  #
  #     case Jason.decode(data) do
  #       {:ok, event} ->
  #         send(self(), {:event, event})
  #
  #       {:error, _} ->
  #         :ignore
  #     end
  #   end)
  # end

  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_claude, :mcp_connector, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end
end
