defmodule PVM.ProcessPool.ResourceManager.ConnectionPool do
  @moduledoc """
  Connection pool for managing specific resource types.

  Handles the lifecycle of connections for databases, HTTP clients,
  and other expensive resources using Poolboy.
  """

  use GenServer

  require Logger

  @type connection :: term()
  @type pool_stats :: %{
    size: non_neg_integer(),
    checked_out: non_neg_integer(),
    available: non_neg_integer(),
    max_overflow: non_neg_integer(),
    overflow: non_neg_integer()
  }

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.start_link([])
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.start_link([])
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.start_link([])
    result
  """
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :name)
    GenServer.start_link(__MODULE__, opts, name: pool_name)
  end

  @spec checkout(pid() | atom()) :: {:ok, connection()} | {:error, term()}
  @doc """
  Executes checkout.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.checkout(arg_1)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.checkout(arg_2)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.checkout(arg_3)
    result
  """
  def checkout(pool) do
    GenServer.call(pool, :checkout, 10_000)
  end

  @spec checkin(pid() | atom(), connection()) :: :ok
  @doc """
  Executes checkin.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.checkin(arg_1, conn)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.checkin(arg_2, conn)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.checkin(arg_3, conn)
    result
  """
  def checkin(pool, connection) do
    GenServer.cast(pool, {:checkin, connection})
  end

  @spec get_stats(pid() | atom()) :: pool_stats()
  @doc """
  Gets stats given pool.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.get_stats(arg_1)
    {:ok, result}

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.get_stats(arg_2)
    {:ok, result}

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.get_stats(arg_3)
    {:ok, result}
  """
  def get_stats(pool) do
    GenServer.call(pool, :get_stats)
  end

  @spec get_utilization(pid() | atom()) :: float()
  @doc """
  Gets utilization given pool.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.get_utilization(arg_1)
    {:ok, result}

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.get_utilization(arg_2)
    {:ok, result}

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.get_utilization(arg_3)
    {:ok, result}
  """
  def get_utilization(pool) do
    GenServer.call(pool, :get_utilization)
  end

  @spec health_check(pid() | atom()) :: :healthy | :degraded | :unhealthy
  @doc """
  Executes health check.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.health_check(arg_1)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.health_check(arg_2)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.health_check(arg_3)
    result
  """
  def health_check(pool) do
    GenServer.call(pool, :health_check)
  end

  @spec stop(pid() | atom()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.stop(arg_1)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.stop(arg_2)
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.stop(arg_3)
    result
  """
  def stop(pool) do
    GenServer.stop(pool)
  end

  # GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.init([])
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.init([])
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.init([])
    result
  """
  def init(opts) do
    resource_type = Keyword.fetch!(opts, :resource_type)
    pool_size = Keyword.get(opts, :pool_size, 5)
    max_overflow = Keyword.get(opts, :max_overflow, 10)
    connection_opts = Keyword.get(opts, :connection_opts, [])

    state = %{
      resource_type: resource_type,
      pool_size: pool_size,
      max_overflow: max_overflow,
      connection_opts: connection_opts,
      connections: :queue.new(),
      checked_out: MapSet.new(),
      stats: initial_stats(),
      health_status: :healthy
    }

    # Pre-create pool connections
    new_state = create_initial_connections(state)

    {:ok, new_state}
  end

  @impl GenServer
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.handle_call(:value, arg_1, %{})
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.handle_call(:value, arg_2, %{})
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.handle_call(:value, arg_3, %{})
    result
  """
  def handle_call(:checkout, _from, state) do
    case :queue.out(state.connections) do
      {{:value, connection}, new_queue} ->
        # Connection available
        new_checked_out = MapSet.put(state.checked_out, connection)
        new_stats = update_checkout_stats(state.stats)

        new_state = %{state |
          connections: new_queue,
          checked_out: new_checked_out,
          stats: new_stats
        }

        {:reply, {:ok, connection}, new_state}

      {:empty, _} ->
        # No connections available - check overflow
        if MapSet.size(state.checked_out) < state.pool_size + state.max_overflow do
          case create_connection(state.resource_type, state.connection_opts) do
            {:ok, connection} ->
              new_checked_out = MapSet.put(state.checked_out, connection)
              new_stats = update_checkout_stats(state.stats)

              new_state = %{state |
                checked_out: new_checked_out,
                stats: new_stats
              }

              {:reply, {:ok, connection}, new_state}

            {:error, reason} ->
              new_stats = update_error_stats(state.stats, :create_failed)
              new_state = %{state | stats: new_stats}

              {:reply, {:error, reason}, new_state}
          end
        else
          new_stats = update_error_stats(state.stats, :pool_exhausted)
          new_state = %{state | stats: new_stats}

          {:reply, {:error, :pool_exhausted}, new_state}
        end
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      size: state.pool_size,
      checked_out: MapSet.size(state.checked_out),
      available: :queue.len(state.connections),
      max_overflow: state.max_overflow,
      overflow: max(0, MapSet.size(state.checked_out) - state.pool_size),
      total_checkouts: state.stats.total_checkouts,
      total_checkins: state.stats.total_checkins,
      total_errors: state.stats.total_errors,
      health_status: state.health_status
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:get_utilization, _from, state) do
    total_capacity = state.pool_size + state.max_overflow
    checked_out = MapSet.size(state.checked_out)
    utilization = if total_capacity > 0, do: checked_out / total_capacity, else: 0.0

    {:reply, utilization, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    # Perform health check on a sample connection
    health_status = case :queue.peek(state.connections) do
      {:value, connection} ->
        validate_connection(connection, state.resource_type)

      :empty ->
        # Try to create a test connection
        case create_connection(state.resource_type, state.connection_opts) do
          {:ok, test_connection} ->
            health = validate_connection(test_connection, state.resource_type)
            cleanup_connection(test_connection, state.resource_type)
            health

          {:error, _} ->
            :unhealthy
        end
    end

    new_state = %{state | health_status: health_status}
    {:reply, health_status, new_state}
  end

  @impl GenServer
  def handle_cast({:checkin, connection}, state) do
    if MapSet.member?(state.checked_out, connection) do
      # Valid connection being returned
      case validate_connection(connection, state.resource_type) do
        :healthy ->
          new_queue = :queue.in(connection, state.connections)
          new_checked_out = MapSet.delete(state.checked_out, connection)
          new_stats = update_checkin_stats(state.stats)

          new_state = %{state |
            connections: new_queue,
            checked_out: new_checked_out,
            stats: new_stats
          }

          {:noreply, new_state}

        _ ->
          # Connection is unhealthy, discard it
          cleanup_connection(connection, state.resource_type)
          new_checked_out = MapSet.delete(state.checked_out, connection)
          new_stats = update_error_stats(state.stats, :unhealthy_connection)

          new_state = %{state |
            checked_out: new_checked_out,
            stats: new_stats
          }

          {:noreply, new_state}
      end
    else
      # Unknown connection, ignore
      Logger.warning("Attempted to check in unknown connection: #{inspect(connection)}")
      {:noreply, state}
    end
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.terminate(arg_1, %{})
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.terminate(arg_2, %{})
    result

    iex> PVM.ProcessPool.ResourceManager.ConnectionPool.terminate(arg_3, %{})
    result
  """
  def terminate(_reason, state) do
    # Clean up all connections
    :queue.to_list(state.connections)
    |> Enum.each(&cleanup_connection(&1, state.resource_type))

    MapSet.to_list(state.checked_out)
    |> Enum.each(&cleanup_connection(&1, state.resource_type))

    :ok
  end

  # Private Implementation

  defp initial_stats do
    %{
      total_checkouts: 0,
      total_checkins: 0,
      total_errors: 0,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp create_initial_connections(state) do
    connections = 0..(state.pool_size - 1)
    |> Enum.reduce(:queue.new(), fn _i, queue ->
      case create_connection(state.resource_type, state.connection_opts) do
        {:ok, connection} ->
          :queue.in(connection, queue)

        {:error, reason} ->
          Logger.error("Failed to create initial connection: #{inspect(reason)}")
          queue
      end
    end)

    %{state | connections: connections}
  end

  defp create_connection(:database, opts) do
    # Simulated database connection
    connection = %{
      type: :database,
      id: System.unique_integer(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: opts,
      status: :connected
    }

    Logger.debug("Created database connection: #{connection.id}")
    {:ok, connection}
  end

  defp create_connection(:http, opts) do
    # Simulated HTTP client connection
    connection = %{
      type: :http,
      id: System.unique_integer(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: opts,
      status: :connected,
      pool: :simulated_http_pool
    }

    Logger.debug("Created HTTP connection: #{connection.id}")
    {:ok, connection}
  end

  defp create_connection(:file, opts) do
    # Simulated file handle pool
    connection = %{
      type: :file,
      id: System.unique_integer(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: opts,
      status: :open,
      handles: []
    }

    Logger.debug("Created file connection: #{connection.id}")
    {:ok, connection}
  end

  defp create_connection(:crypto, opts) do
    # Simulated crypto context
    connection = %{
      type: :crypto,
      id: System.unique_integer(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: opts,
      status: :initialized,
      context: :crypto_context
    }

    Logger.debug("Created crypto connection: #{connection.id}")
    {:ok, connection}
  end

  defp create_connection(:memory, opts) do
    # Simulated memory pool
    connection = %{
      type: :memory,
      id: System.unique_integer(),
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: opts,
      status: :allocated,
      region: :memory_region
    }

    Logger.debug("Created memory connection: #{connection.id}")
    {:ok, connection}
  end

  defp create_connection(resource_type, _opts) do
    {:error, {:unsupported_resource_type, resource_type}}
  end

  defp validate_connection(connection, resource_type) do
    case {connection.type, resource_type} do
      {type, type} when type in [:database, :http, :file, :crypto, :memory] ->
        # Simulated health check
        case connection.status do
          status when status in [:connected, :open, :initialized, :allocated] ->
            :healthy
          _ ->
            :degraded
        end

      _ ->
        :unhealthy
    end
  end

  defp cleanup_connection(connection, resource_type) do
    Logger.debug("Cleaning up #{resource_type} connection: #{connection.id}")
    # In real implementation, would properly close connections
    :ok
  end

  defp update_checkout_stats(stats) do
    Map.update!(stats, :total_checkouts, &(&1 + 1))
  end

  defp update_checkin_stats(stats) do
    Map.update!(stats, :total_checkins, &(&1 + 1))
  end

  defp update_error_stats(stats, _error_type) do
    Map.update!(stats, :total_errors, &(&1 + 1))
  end
end
