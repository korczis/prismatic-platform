defmodule PrismaticWeb.SdkPlaygroundLive.WebSocketManager do
  @moduledoc """
  WebSocket connection management for the SDK Playground.

  Handles WebSocket connections, message routing, and connection monitoring
  for testing real-time features of the Prismatic API.
  """

  use GenServer

  require Logger

  @type connection_id :: String.t()
  @type websocket_config :: %{
          url: String.t(),
          protocols: list(String.t()),
          headers: map(),
          reconnect: boolean(),
          heartbeat_interval: integer()
        }

  @type connection_status :: %{
          id: connection_id(),
          status: :connecting | :connected | :disconnected | :error,
          url: String.t(),
          connected_at: DateTime.t() | nil,
          last_ping: DateTime.t() | nil,
          message_count: integer(),
          bytes_sent: integer(),
          bytes_received: integer()
        }

  # Client API

  @doc """
  Starts the WebSocket manager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Establishes a new WebSocket connection.
  """
  @spec connect(websocket_config()) :: {:ok, connection_id()} | {:error, String.t()}
  def connect(config) do
    GenServer.call(__MODULE__, {:connect, config}, 5_000)
  end

  @doc """
  Disconnects a WebSocket connection.
  """
  @spec disconnect(connection_id()) :: :ok
  def disconnect(connection_id) do
    GenServer.cast(__MODULE__, {:disconnect, connection_id})
  end

  @doc """
  Sends a message through a WebSocket connection.
  """
  @spec send_message(connection_id(), String.t()) :: :ok | {:error, String.t()}
  def send_message(connection_id, message) do
    GenServer.call(__MODULE__, {:send_message, connection_id, message}, 5_000)
  end

  @doc """
  Gets the status of a WebSocket connection.
  """
  @spec get_connection_status(connection_id()) :: {:ok, connection_status()} | {:error, String.t()}
  def get_connection_status(connection_id) do
    GenServer.call(__MODULE__, {:get_status, connection_id}, 5_000)
  end

  @doc """
  Lists all active WebSocket connections.
  """
  @spec list_connections() :: list(connection_status())
  def list_connections do
    GenServer.call(__MODULE__, :list_connections, 5_000)
  end

  # GenServer Implementation

  @impl true
  def init(_opts) do
    # Initialize ETS table for connection storage (only if it doesn't exist)
    case :ets.whereis(:websocket_connections) do
      :undefined ->
        :ets.new(:websocket_connections, [:named_table, :public, :set])

      _table ->
        # Table already exists, clear it
        :ets.delete_all_objects(:websocket_connections)
    end

    state = %{
      connections: %{},
      heartbeat_timer: nil
    }

    # Start heartbeat timer
    timer = Process.send_after(self(), :heartbeat, 10_000)
    {:ok, %{state | heartbeat_timer: timer}}
  end

  @impl true
  def handle_call({:connect, config}, _from, state) do
    connection_id = generate_connection_id()

    case establish_websocket_connection(connection_id, config) do
      {:ok, websocket_pid} ->
        connection_status = %{
          id: connection_id,
          status: :connected,
          url: config.url,
          websocket_pid: websocket_pid,
          config: config,
          connected_at: DateTime.utc_now(),
          last_ping: DateTime.utc_now(),
          message_count: 0,
          bytes_sent: 0,
          bytes_received: 0
        }

        # Store in ETS
        :ets.insert(:websocket_connections, {connection_id, connection_status})

        # Store in GenServer state
        connections = Map.put(state.connections, connection_id, connection_status)

        Logger.info("WebSocket connection established", connection_id: connection_id, url: config.url)
        {:reply, {:ok, connection_id}, %{state | connections: connections}}

      {:error, reason} ->
        Logger.warning("Failed to establish WebSocket connection", reason: reason, config: config)
        {:reply, {:error, "Connection failed: #{inspect(reason)}"}, state}
    end
  end

  @impl true
  def handle_call({:send_message, connection_id, message}, _from, state) do
    case Map.get(state.connections, connection_id) do
      nil ->
        {:reply, {:error, "Connection not found"}, state}

      %{status: :connected, websocket_pid: websocket_pid} = connection ->
        case send_websocket_message(websocket_pid, message) do
          :ok ->
            # Update message statistics
            updated_connection = %{
              connection
              | message_count: connection.message_count + 1,
                bytes_sent: connection.bytes_sent + byte_size(message)
            }

            :ets.insert(:websocket_connections, {connection_id, updated_connection})
            connections = Map.put(state.connections, connection_id, updated_connection)

            Logger.debug("WebSocket message sent", connection_id: connection_id, size: byte_size(message))
            {:reply, :ok, %{state | connections: connections}}

          {:error, reason} ->
            Logger.warning("Failed to send WebSocket message", connection_id: connection_id, reason: reason)
            {:reply, {:error, "Send failed: #{inspect(reason)}"}, state}
        end

      %{status: status} ->
        {:reply, {:error, "Connection not ready (status: #{status})"}, state}
    end
  end

  @impl true
  def handle_call({:get_status, connection_id}, _from, state) do
    case Map.get(state.connections, connection_id) do
      nil ->
        {:reply, {:error, "Connection not found"}, state}

      connection ->
        status = build_connection_status(connection)
        {:reply, {:ok, status}, state}
    end
  end

  @impl true
  def handle_call(:list_connections, _from, state) do
    connections =
      state.connections
      |> Map.values()
      |> Enum.map(&build_connection_status/1)

    {:reply, connections, state}
  end

  @impl true
  def handle_cast({:disconnect, connection_id}, state) do
    case Map.get(state.connections, connection_id) do
      nil ->
        Logger.warning("Attempted to disconnect unknown connection", connection_id: connection_id)
        {:noreply, state}

      %{websocket_pid: websocket_pid} = connection ->
        close_websocket_connection(websocket_pid)

        # Update status
        updated_connection = %{connection | status: :disconnected}
        :ets.insert(:websocket_connections, {connection_id, updated_connection})

        connections = Map.put(state.connections, connection_id, updated_connection)

        Logger.info("WebSocket connection closed", connection_id: connection_id)
        {:noreply, %{state | connections: connections}}
    end
  end

  @impl true
  def handle_info(:heartbeat, state) do
    # Send heartbeat to all connected WebSockets
    connected_count = send_heartbeat_to_connections(state.connections)

    Logger.debug("Heartbeat sent to WebSocket connections", count: connected_count)

    # Schedule next heartbeat
    timer = Process.send_after(self(), :heartbeat, 10_000)
    {:noreply, %{state | heartbeat_timer: timer}}
  end

  @impl true
  def handle_info({:websocket_message, connection_id, message}, state) do
    case Map.get(state.connections, connection_id) do
      nil ->
        Logger.warning("Received message for unknown connection", connection_id: connection_id)
        {:noreply, state}

      connection ->
        # Update receive statistics
        updated_connection = %{
          connection
          | bytes_received: connection.bytes_received + byte_size(message),
            last_ping: DateTime.utc_now()
        }

        :ets.insert(:websocket_connections, {connection_id, updated_connection})
        connections = Map.put(state.connections, connection_id, updated_connection)

        # Broadcast message to subscribers
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "websocket:status",
          {:websocket_message, connection_id, message}
        )

        Logger.debug("WebSocket message received", connection_id: connection_id, size: byte_size(message))
        {:noreply, %{state | connections: connections}}
    end
  end

  @impl true
  def handle_info({:websocket_closed, connection_id, reason}, state) do
    case Map.get(state.connections, connection_id) do
      nil ->
        {:noreply, state}

      connection ->
        updated_connection = %{connection | status: :disconnected}
        :ets.insert(:websocket_connections, {connection_id, updated_connection})

        connections = Map.put(state.connections, connection_id, updated_connection)

        # Broadcast disconnection to subscribers
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "websocket:status",
          {:websocket_disconnected, connection_id, reason}
        )

        Logger.info("WebSocket connection closed", connection_id: connection_id, reason: reason)
        {:noreply, %{state | connections: connections}}
    end
  end

  @impl true
  def handle_info({:websocket_error, connection_id, error}, state) do
    case Map.get(state.connections, connection_id) do
      nil ->
        {:noreply, state}

      connection ->
        updated_connection = %{connection | status: :error}
        :ets.insert(:websocket_connections, {connection_id, updated_connection})

        connections = Map.put(state.connections, connection_id, updated_connection)

        Logger.error("WebSocket connection error", connection_id: connection_id, error: error)
        {:noreply, %{state | connections: connections}}
    end
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("WebSocket manager shutting down", reason: reason)

    # Close all active connections
    Enum.each(state.connections, fn {_id, connection} ->
      if connection.websocket_pid do
        close_websocket_connection(connection.websocket_pid)
      end
    end)

    # Clean up heartbeat timer
    if state.heartbeat_timer do
      Process.cancel_timer(state.heartbeat_timer)
    end

    :ok
  end

  # Private Functions

  @spec generate_connection_id() :: connection_id()
  defp generate_connection_id do
    "ws_" <> (12 |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false))
  end

  @spec establish_websocket_connection(connection_id(), websocket_config()) ::
          {:ok, pid()} | {:error, term()}
  defp establish_websocket_connection(connection_id, config) do
    # In a real implementation, this would use a WebSocket client library
    # For the playground, we'll simulate the connection using a GenServer

    websocket_opts = [
      connection_id: connection_id,
      url: config.url,
      protocols: config.protocols,
      headers: config.headers,
      parent: self()
    ]

    case WebSocketConnection.start_link(websocket_opts) do
      {:ok, pid} -> {:ok, pid}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec send_websocket_message(pid(), String.t()) :: :ok | {:error, term()}
  defp send_websocket_message(websocket_pid, message) do
    GenServer.call(websocket_pid, {:send_message, message}, 5_000)
  catch
    :exit, reason -> {:error, reason}
  end

  @spec close_websocket_connection(pid()) :: :ok
  defp close_websocket_connection(websocket_pid) do
    GenServer.cast(websocket_pid, :close)
  catch
    :exit, _reason -> :ok
  end

  @spec build_connection_status(map()) :: connection_status()
  defp build_connection_status(connection) do
    %{
      id: connection.id,
      status: connection.status,
      url: connection.url,
      connected_at: connection.connected_at,
      last_ping: connection.last_ping,
      message_count: connection.message_count,
      bytes_sent: connection.bytes_sent,
      bytes_received: connection.bytes_received
    }
  end

  @spec send_heartbeat_to_connections(map()) :: integer()
  defp send_heartbeat_to_connections(connections) do
    connections
    |> Map.values()
    |> Enum.filter(&(&1.status == :connected and &1.config.reconnect))
    |> Enum.map(fn connection ->
      heartbeat_message =
        Jason.encode!(%{
          type: "ping",
          timestamp: DateTime.to_iso8601(DateTime.utc_now())
        })

      send_websocket_message(connection.websocket_pid, heartbeat_message)
    end)
    |> Enum.count(&(&1 == :ok))
  end
end

defmodule WebSocketConnection do
  @moduledoc """
  Individual WebSocket connection process.

  Simulates a WebSocket connection for testing purposes in the SDK Playground.
  """

  use GenServer

  require Logger

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts)
  end

  @impl true
  def init(opts) do
    connection_id = Keyword.get(opts, :connection_id)
    url = Keyword.get(opts, :url)
    parent = Keyword.get(opts, :parent)

    Logger.info("Simulating WebSocket connection", connection_id: connection_id, url: url)

    # Simulate connection delay
    Process.send_after(self(), :simulate_connect, 100)

    state = %{
      connection_id: connection_id,
      url: url,
      parent: parent,
      connected: false,
      message_count: 0
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:send_message, message}, _from, state) do
    if state.connected do
      Logger.debug("Simulating WebSocket send",
        connection_id: state.connection_id,
        message: String.slice(message, 0, 100)
      )

      # Simulate message sending
      Process.send_after(self(), {:simulate_echo, message}, 50)

      {:reply, :ok, %{state | message_count: state.message_count + 1}}
    else
      {:reply, {:error, :not_connected}, state}
    end
  end

  @impl true
  def handle_cast(:close, state) do
    Logger.info("WebSocket connection closing", connection_id: state.connection_id)

    if state.parent do
      send(state.parent, {:websocket_closed, state.connection_id, :normal})
    end

    {:stop, :normal, state}
  end

  @impl true
  def handle_info(:simulate_connect, state) do
    Logger.info("WebSocket connection established", connection_id: state.connection_id)

    # Send initial message
    welcome_message =
      Jason.encode!(%{
        type: "welcome",
        connection_id: state.connection_id,
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })

    if state.parent do
      send(state.parent, {:websocket_message, state.connection_id, welcome_message})
    end

    # Schedule periodic status messages
    Process.send_after(self(), :send_status, 5000)

    {:noreply, %{state | connected: true}}
  end

  @impl true
  def handle_info({:simulate_echo, original_message}, state) do
    # Simulate echo response
    echo_message =
      Jason.encode!(%{
        type: "echo",
        original: original_message,
        timestamp: DateTime.to_iso8601(DateTime.utc_now()),
        connection_id: state.connection_id
      })

    if state.parent do
      send(state.parent, {:websocket_message, state.connection_id, echo_message})
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(:send_status, state) do
    # Send periodic status updates
    status_message =
      Jason.encode!(%{
        type: "status",
        connection_id: state.connection_id,
        message_count: state.message_count,
        uptime_seconds: System.system_time(:second),
        timestamp: DateTime.to_iso8601(DateTime.utc_now())
      })

    if state.parent do
      send(state.parent, {:websocket_message, state.connection_id, status_message})
    end

    # Schedule next status update
    Process.send_after(self(), :send_status, 30_000)

    {:noreply, state}
  end

  @impl true
  def terminate(reason, state) do
    Logger.info("WebSocket connection terminated", connection_id: state.connection_id, reason: reason)

    if state.parent do
      send(state.parent, {:websocket_closed, state.connection_id, reason})
    end

    :ok
  end
end
