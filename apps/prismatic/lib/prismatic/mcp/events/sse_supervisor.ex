defmodule Prismatic.MCP.Events.SSESupervisor do
  @moduledoc """
  DynamicSupervisor for managing Server-Sent Events (SSE) connections.

  Provides fault-tolerant management of individual SSE stream processes with:
  - Dynamic process spawning for each client connection
  - Automatic cleanup on connection failure
  - Connection tracking and statistics
  - Graceful shutdown handling
  - Process isolation (failures don't affect other connections)

  ## Architecture

  ```
  SSESupervisor (DynamicSupervisor)
  ├── StreamWorker (client_1) - GenServer handling one SSE connection
  ├── StreamWorker (client_2) - GenServer handling one SSE connection
  └── StreamWorker (client_N) - GenServer handling one SSE connection
  ```

  Each StreamWorker is an isolated process managing one SSE connection's lifecycle.

  ## Examples

      # Start a new SSE stream
      {:ok, pid} = SSESupervisor.start_stream(conn, "client_123", nil, %{"filter" => "system"})

      # Get active connection count
      {:ok, count} = SSESupervisor.connection_count()

      # Terminate a specific connection
      :ok = SSESupervisor.stop_stream("client_123")
  """

  use DynamicSupervisor
  require Logger

  @registry_name :sse_connections_registry

  ## Client API

  @doc """
  Start the SSE supervisor.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(init_arg) do
    DynamicSupervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
  end

  @doc """
  Start a new SSE stream for a client.

  ## Parameters

    * `conn` - Plug.Conn with chunked response
    * `client_id` - Unique client identifier
    * `last_event_id` - Last received event ID (for reconnection)
    * `params` - Stream parameters (filter, topics, etc.)

  ## Returns

    * `{:ok, pid}` - StreamWorker process started successfully
    * `{:error, reason}` - Failed to start stream
  """
  @spec start_stream(Plug.Conn.t(), String.t(), String.t() | nil, map()) ::
          {:ok, pid()} | {:error, term()}
  @spec start_stream(term(), term(), term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_stream(conn, client_id, last_event_id, params) do
    # Check if client already has an active connection
    case get_stream_worker(client_id) do
      {:ok, _pid} ->
        Logger.warning("Client #{client_id} already has an active SSE connection")
        {:error, :already_connected}

      {:error, :not_found} ->
        child_spec = {
          Prismatic.MCP.Events.StreamWorker,
          [conn: conn, client_id: client_id, last_event_id: last_event_id, params: params]
        }

        case DynamicSupervisor.start_child(__MODULE__, child_spec) do
          {:ok, pid} ->
            # Register the worker with client_id
            Registry.register(@registry_name, client_id, pid)
            Logger.info("Started SSE stream for client #{client_id}", pid: inspect(pid))
            {:ok, pid}

          {:error, reason} = error ->
            Logger.error("Failed to start SSE stream for client #{client_id}: #{inspect(reason)}")
            error
        end
    end
  end

  @doc """
  Stop an SSE stream for a specific client.

  ## Parameters

    * `client_id` - Client identifier to disconnect

  ## Returns

    * `:ok` - Stream stopped successfully
    * `{:error, :not_found}` - Client not found
  """
  @spec stop_stream(String.t()) :: :ok | {:error, :not_found}
  def stop_stream(client_id) do
    case get_stream_worker(client_id) do
      {:ok, pid} ->
        DynamicSupervisor.terminate_child(__MODULE__, pid)
        Logger.info("Stopped SSE stream for client #{client_id}")
        :ok

      {:error, :not_found} = error ->
        error
    end
  end

  @doc """
  Get the count of active SSE connections.

  ## Returns

    * `{:ok, count}` - Number of active connections
  """
  @spec connection_count() :: {:ok, non_neg_integer()}
  def connection_count do
    count =
      DynamicSupervisor.which_children(__MODULE__)
      |> length()

    {:ok, count}
  end

  @doc """
  Get statistics about active SSE connections.

  ## Returns

    * `{:ok, stats}` - Map with connection statistics
  """
  @spec stats() :: {:ok, map()}
  def stats do
    children = DynamicSupervisor.which_children(__MODULE__)
    active_count = length(children)

    # Get memory usage of all stream workers
    memory_total =
      children
      |> Enum.reduce(0, fn {_, pid, _, _}, acc ->
        case Process.alive?(pid) do
          true ->
            info = Process.info(pid, :memory)
            acc + Map.get(info, :memory, 0)

          false ->
            acc
        end
      end)

    stats = %{
      active_connections: active_count,
      total_memory_bytes: memory_total,
      supervisor_pid: inspect(self())
    }

    {:ok, stats}
  end

  @doc """
  List all active client IDs.

  ## Returns

    * `{:ok, client_ids}` - List of active client identifiers
  """
  @spec list_clients() :: {:ok, [String.t()]}
  def list_clients do
    client_ids =
      Registry.select(@registry_name, [{{:"$1", :_, :_}, [], [:"$1"]}])

    {:ok, client_ids}
  end

  ## DynamicSupervisor Callbacks

  @impl true
  def init(_init_arg) do
    # Registry is started by Application supervision tree (see Prismatic.Application)
    # No need to create it here

    Logger.info("SSE Supervisor started")

    DynamicSupervisor.init(strategy: :one_for_one, max_restarts: 10, max_seconds: 5)
  end

  ## Private Functions

  defp get_stream_worker(client_id) do
    case Registry.lookup(@registry_name, client_id) do
      [{pid, _}] when is_pid(pid) ->
        if Process.alive?(pid) do
          {:ok, pid}
        else
          {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end
end
