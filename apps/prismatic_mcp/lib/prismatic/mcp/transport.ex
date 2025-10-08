defmodule Prismatic.MCP.Transport do
  @moduledoc """
  WebSocket transport layer for MCP communication.

  Handles connection management, message framing, and reconnection logic.
  """

  use GenServer
  require Logger

  alias :websock_adapter, as: WebSock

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
    GenServer.start_link(__MODULE__, opts, name: opts[:name] || __MODULE__)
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
    GenServer.call(server, :status)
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
    uri = opts[:uri] || raise ArgumentError, "uri is required"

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
  def handle_continue(:connect, state) do
    {:noreply, connect(state)}
  end

  @impl true
  def handle_call({:send, message}, _from, %{status: :connected, conn: conn} = state) do
    # :websock_adapter.send_frame/2 returns only :ok, never {:error, reason}
    case WebSock.send_frame(conn, {:text, message}) do
      :ok ->
        {:reply, :ok, state}

      # Defensive: treat any non-:ok as error, but this should never match
      other ->
        Logger.error("Unexpected return from send_frame: #{inspect(other)}")
        {:reply, {:error, :unexpected_send_frame_result}, disconnect(state)}
    end
  end

  def handle_call({:send, _message}, _from, %{status: status} = state) do
    {:reply, {:error, {:not_connected, status}}, state}
  end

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
    if handler = state.opts[:message_handler] do
      send(handler, {:mcp_message, message})
    end

    {:noreply, state}
  end

  def handle_info({:websock, conn, {:close, code, reason}}, %{conn: conn} = state) do
    Logger.info("WebSocket closed: #{code} - #{reason}")
    {:noreply, handle_disconnect(state)}
  end

  def handle_info({:websock, conn, {:error, reason}}, %{conn: conn} = state) do
    Logger.error("WebSocket error: #{inspect(reason)}")
    {:noreply, handle_disconnect(state)}
  end

  def handle_info(:reconnect, state) do
    Logger.info("Attempting to reconnect...")
    {:noreply, connect(%{state | reconnect_timer: nil})}
  end

  def handle_info(:ping, %{status: :connected, conn: conn} = state) do
    case WebSock.send_frame(conn, :ping) do
      :ok ->
        {:noreply, schedule_ping(state)}

      # Defensive: treat any non-:ok as error, but this should never match
      other ->
        Logger.error("Unexpected return from send_frame (ping): #{inspect(other)}")
        {:noreply, handle_disconnect(state)}
    end
  end

  def handle_info(:ping, state) do
    # Not connected, skip ping
    {:noreply, state}
  end

  def handle_info(msg, state) do
    Logger.warning("Unhandled message: #{inspect(msg)}")
    {:noreply, state}
  end

  # Private functions

  defp connect(state) do
    uri = state.uri
    url = "#{uri.scheme}://#{uri.host}:#{uri.port || default_port(uri.scheme)}#{uri.path || "/"}"

    headers = build_headers(state.opts)

    case WebSock.connect(url, headers, state.opts[:websock_opts] || []) do
      {:ok, conn} ->
        Logger.info("Connected to MCP server at #{url}")

        %{state | conn: conn, status: :connected}
        |> cancel_reconnect_timer()
        |> schedule_ping()

      # Defensive: treat any non-{:ok, conn} as error, but this should never match
      other ->
        Logger.error("Unexpected return from connect: #{inspect(other)}")
        schedule_reconnect(%{state | status: :disconnected})
    end
  end

  defp disconnect(state) do
    if state.conn do
      WebSock.close(state.conn)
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
      if token = opts[:token] do
        [{"Authorization", "Bearer #{token}"} | headers]
      else
        headers
      end

    headers ++ (opts[:headers] || [])
  end

  defp default_port("ws"), do: 80
  defp default_port("wss"), do: 443
  defp default_port(_), do: 80
end
