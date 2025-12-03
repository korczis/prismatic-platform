defmodule Prismatic.MCP.Transport do
  @moduledoc """
  WebSocket transport layer for MCP communication.

  Handles connection management, message framing, and reconnection logic.
  """

  use GenServer
  require Logger

  @reconnect_interval 5_000
  @ping_interval 30_000
  @timeout 10_000

  @type state :: %{
          uri: URI.t(),
          conn: pid() | nil,
          status: :connecting | :connected | :disconnected,
          reconnect_timer: reference() | nil,
          ping_timer: reference() | nil,
          pending_requests: %{String.t() => {from :: GenServer.from(), timer :: reference()}},
          opts: Keyword.t()
        }

  # Client API

  @doc """
  Starts the transport GenServer.
  """
  @spec start_link(Keyword.t()) :: GenServer.on_start()
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: Map.get(opts, :name) || __MODULE__)
  end

  @doc """
  Sends a message through the WebSocket connection.
  """
  @spec send_message(GenServer.server(), binary()) :: {:ok, term()} | {:error, term()}
  def send_message(server \\ __MODULE__, message) do
    GenServer.call(server, {:send, message}, @timeout)
  end

  @doc """
  Gets the current connection status.
  """
  @spec status(GenServer.server()) :: :connecting | :connected | :disconnected
  def status(server \\ __MODULE__) do
    GenServer.call(server, :status, 30_000)
  end

  @doc """
  Closes the WebSocket connection.
  """
  @spec close(GenServer.server()) :: :ok
  def close(server \\ __MODULE__) do
    GenServer.cast(server, :close)
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    uri = Map.get(opts, :uri) || raise ArgumentError, "uri is required"

    state = %{
      uri: URI.parse(uri),
      conn: nil,
      status: :disconnected,
      reconnect_timer: nil,
      ping_timer: nil,
      pending_requests: %{},
      opts: opts
    }

    {:ok, state, {:continue, :connect}}
  end

  @impl true
  @spec handle_continue(term(), term()) :: term()
  @impl true
  def handle_continue(:connect, state) do
    {:noreply, connect(state)}
  end

  @impl true
  def handle_call({:send, message}, _from, %{status: :connected, conn: conn} = state) do
    # Use HTTP POST for MCP JSON-RPC instead of WebSocket
    case http_send_request(conn, message) do
      {:ok, _response} ->
        {:reply, :ok, state}

      {:error, reason} ->
        Logger.error("HTTP request failed: #{inspect(reason)}")
        {:reply, {:error, reason}, disconnect(state)}
    end
  end

  @impl true
  def handle_call({:send, _message}, _from, %{status: status} = state) do
    {:reply, {:error, {:not_connected, status}}, state}
  end

  @impl true
  def handle_call(:status, _from, state) do
    {:reply, state.status, state}
  end

  @impl true
  def handle_cast(:close, state) do
    {:noreply, disconnect(state)}
  end

  @impl true
  def handle_info({:websock, conn, {:text, message}}, %{conn: conn} = state) do
    Logger.debug("Received message: #{message}")
    # Forward message to the parent process or registered handler
    if handler = Map.get(state.opts, :message_handler) do
      send(handler, {:mcp_message, message})
    end

    {:noreply, state}
  end

  @impl true
  def handle_info({:websock, conn, {:close, code, reason}}, %{conn: conn} = state) do
    Logger.info("WebSocket closed: #{code} - #{reason}")
    {:noreply, handle_disconnect(state)}
  end

  @impl true
  def handle_info({:websock, conn, {:error, reason}}, %{conn: conn} = state) do
    Logger.error("WebSocket error: #{inspect(reason)}")
    {:noreply, handle_disconnect(state)}
  end

  @impl true
  def handle_info(:reconnect, state) do
    Logger.info("Attempting to reconnect...")
    {:noreply, connect(%{state | reconnect_timer: nil})}
  end

  @impl true
  def handle_info(:ping, %{status: :connected, conn: conn} = state) do
    case http_ping_request(conn) do
      {:ok, _} ->
        {:noreply, schedule_ping(state)}

      {:error, reason} ->
        Logger.error("HTTP ping failed: #{inspect(reason)}")
        {:noreply, handle_disconnect(state)}
    end
  end

  @impl true
  def handle_info(:ping, state) do
    # Not connected, skip ping
    {:noreply, state}
  end

  @impl true
  def handle_info(msg, state) do
    Logger.warning("Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private functions

  defp connect(state) do
    uri = state.uri
    url = "#{uri.scheme}://#{uri.host}:#{uri.port || default_port(uri.scheme)}#{uri.path || "/"}"

    headers = build_headers(state.opts)

    case http_connect(url, headers, state.opts) do
      {:ok, conn} ->
        Logger.info("Connected to MCP server at #{url}")

        %{state | conn: conn, status: :connected}
        |> cancel_reconnect_timer()
        |> schedule_ping()

      {:error, reason} ->
        Logger.error("Failed to connect to MCP server: #{inspect(reason)}")
        schedule_reconnect(%{state | status: :disconnected})
    end
  end

  defp disconnect(state) do
    if state.conn do
      http_disconnect(state.conn)
    end

    %{state | conn: nil, status: :disconnected}
    |> cancel_ping_timer()
    |> cancel_reconnect_timer()
  end

  defp handle_disconnect(state) do
    state
    |> disconnect()
    |> schedule_reconnect()
  end

  defp schedule_reconnect(state) do
    if state.reconnect_timer do
      state
    else
      timer = Process.send_after(self(), :reconnect, @reconnect_interval)
      %{state | reconnect_timer: timer}
    end
  end

  defp cancel_reconnect_timer(%{reconnect_timer: nil} = state), do: state

  defp cancel_reconnect_timer(%{reconnect_timer: timer} = state) do
    Process.cancel_timer(timer)
    %{state | reconnect_timer: nil}
  end

  defp schedule_ping(state) do
    if state.ping_timer do
      Process.cancel_timer(state.ping_timer)
    end

    timer = Process.send_after(self(), :ping, @ping_interval)
    %{state | ping_timer: timer}
  end

  defp cancel_ping_timer(%{ping_timer: nil} = state), do: state

  defp cancel_ping_timer(%{ping_timer: timer} = state) do
    Process.cancel_timer(timer)
    %{state | ping_timer: nil}
  end

  defp build_headers(opts) do
    headers = [
      {"User-Agent", "Prismatic MCP Client/1.0"}
    ]

    headers =
      if token = Map.get(opts, :token) do
        [{"Authorization", "Bearer #{token}"} | headers]
      else
        headers
      end

    headers ++ (Map.get(opts, :headers) || [])
  end

  defp default_port("ws"), do: 80
  defp default_port("wss"), do: 443
  defp default_port("http"), do: 80
  defp default_port("https"), do: 443
  defp default_port(_), do: 80

  # HTTP-based MCP transport implementation
  defp http_connect(url, headers, opts) do
    case Req.new(
           base_url: url,
           headers: headers,
           connect_options: Map.get(opts, :connect_options) || []
         ) do
      %Req.Request{} = req ->
        {:ok, req}

      error ->
        {:error, error}
    end
  rescue
    error -> {:error, error}
  end

  defp http_send_request(conn, message) do
    Req.post(conn,
      url: "/mcp",
      json: Jason.decode!(message),
      headers: [{"content-type", "application/json"}]
    )
  rescue
    error -> {:error, error}
  end

  defp http_ping_request(conn) do
    Req.get(conn, url: "/health")
  rescue
    error -> {:error, error}
  end

  defp http_disconnect(_conn) do
    # HTTP connections don't need explicit disconnection
    :ok
  end
end
