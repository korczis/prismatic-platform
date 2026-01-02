defmodule PVM.ProcessPool.ResourceManager do
  @moduledoc """
  Resource manager for expensive operations in process pools.

  Manages shared resources like database connections, HTTP clients,
  and other expensive-to-create resources across pool workers.

  ## Features

  - Connection pooling for databases and external services
  - Resource lifecycle management
  - Health monitoring and auto-recovery
  - Resource usage tracking and optimization
  - Load balancing across resource pools

  ## Managed Resources

  - **Database Connections**: PostgreSQL, Redis, etc.
  - **HTTP Clients**: Reusable HTTP connection pools
  - **File Handles**: Managed file descriptor pools
  - **Crypto Resources**: Pre-initialized encryption contexts
  - **Memory Pools**: Pre-allocated memory regions

  """

  use GenServer

  require Logger

  alias PVM.ProcessPool.ResourceManager.{ConnectionPool, HealthMonitor, LoadBalancer}

  defmodule State do
    @moduledoc false

    defstruct [
      :pool_name,
      :resource_pools,
      :health_monitor,
      :load_balancer,
      :stats,
      :config
    ]

    @type t :: %__MODULE__{
      pool_name: atom(),
      resource_pools: map(),
      health_monitor: pid(),
      load_balancer: pid(),
      stats: map(),
      config: map()
    }
  end

  @type resource_type :: :database | :http | :file | :crypto | :memory
  @type resource_config :: [
    type: resource_type(),
    pool_size: pos_integer(),
    max_overflow: non_neg_integer(),
    connection_opts: keyword()
  ]

  @default_config %{
    database: [
      type: :database,
      pool_size: 5,
      max_overflow: 10,
      connection_opts: [
        database: "prismatic_dev",
        username: "postgres",
        password: "postgres",
        hostname: "localhost"
      ]
    ],
    http: [
      type: :http,
      pool_size: 10,
      max_overflow: 20,
      connection_opts: [
        timeout: 30_000,
        recv_timeout: 30_000,
        max_connections: 100
      ]
    ],
    file: [
      type: :file,
      pool_size: 20,
      max_overflow: 30,
      connection_opts: [
        max_open_files: 1000
      ]
    ]
  }

  # Client API

  @doc """
  Starts the resource manager.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link given opts.

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result

    iex> State.start_link([])
    result
  """
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    GenServer.start_link(__MODULE__, opts, name: :"#{pool_name}.ResourceManager")
  end

  @doc """
  Acquires a resource from the specified pool.
  """
  @spec acquire_resource(atom(), resource_type()) :: {:ok, term()} | {:error, term()}
  @doc """
  Executes acquire resource.

    iex> State.acquire_resource("name_1", arg_1)
    result

    iex> State.acquire_resource("name_2", arg_2)
    result

    iex> State.acquire_resource("name_3", arg_3)
    result
  """
  def acquire_resource(pool_name, resource_type) do
    manager = :"#{pool_name}.ResourceManager"
    GenServer.call(manager, {:acquire_resource, resource_type}, 10_000)
  end

  @doc """
  Releases a resource back to the pool.
  """
  @spec release_resource(atom(), resource_type(), term()) :: :ok
  @doc """
  Executes release resource.

    iex> State.release_resource("name_1", arg_1, arg_1)
    result

    iex> State.release_resource("name_2", arg_2, arg_2)
    result

    iex> State.release_resource("name_3", arg_3, arg_3)
    result
  """
  def release_resource(pool_name, resource_type, resource) do
    manager = :"#{pool_name}.ResourceManager"
    GenServer.cast(manager, {:release_resource, resource_type, resource})
  end

  @doc """
  Gets resource usage statistics.
  """
  @spec get_usage(atom()) :: map()
  @doc """
  Gets usage given pool name.

    iex> State.get_usage("name_1")
    {:ok, result}

    iex> State.get_usage("name_2")
    {:ok, result}

    iex> State.get_usage("name_3")
    {:ok, result}
  """
  def get_usage(pool_name) do
    manager = :"#{pool_name}.ResourceManager"
    GenServer.call(manager, :get_usage)
  end

  @doc """
  Gets health status of all resource pools.
  """
  @spec get_health(atom()) :: map()
  @doc """
  Gets health given pool name.

    iex> State.get_health("name_1")
    {:ok, result}

    iex> State.get_health("name_2")
    {:ok, result}

    iex> State.get_health("name_3")
    {:ok, result}
  """
  def get_health(pool_name) do
    manager = :"#{pool_name}.ResourceManager"
    GenServer.call(manager, :get_health)
  end

  @doc """
  Adds a new resource pool configuration.
  """
  @spec add_resource_pool(atom(), resource_type(), resource_config()) :: :ok | {:error, term()}
  @doc """
  Adds resource pool given pool name and given resource type and given config.

    iex> State.add_resource_pool("name_1", arg_1, %{})
    result

    iex> State.add_resource_pool("name_2", arg_2, %{})
    result

    iex> State.add_resource_pool("name_3", arg_3, %{})
    result
  """
  def add_resource_pool(pool_name, resource_type, config) do
    manager = :"#{pool_name}.ResourceManager"
    GenServer.call(manager, {:add_resource_pool, resource_type, config})
  end

  @doc """
  Removes a resource pool.
  """
  @spec remove_resource_pool(atom(), resource_type()) :: :ok | {:error, term()}
  @doc """
  Removes resource pool given pool name and given resource type.

    iex> State.remove_resource_pool("name_1", arg_1)
    result

    iex> State.remove_resource_pool("name_2", arg_2)
    result

    iex> State.remove_resource_pool("name_3", arg_3)
    result
  """
  def remove_resource_pool(pool_name, resource_type) do
    manager = :"#{pool_name}.ResourceManager"
    GenServer.call(manager, {:remove_resource_pool, resource_type})
  end

  @doc """
  Executes a function with a managed resource.
  """
  @spec with_resource(atom(), resource_type(), function()) :: term()
  @doc """
  Returns with resource given pool name and given resource type and given fun.

    iex> State.with_resource("name_1", arg_1, fn x -> x end)
    result

    iex> State.with_resource("name_2", arg_2, fn x -> x end)
    result

    iex> State.with_resource("name_3", arg_3, fn x -> x end)
    result
  """
  def with_resource(pool_name, resource_type, fun) do
    case acquire_resource(pool_name, resource_type) do
      {:ok, resource} ->
        try do
          fun.(resource)
        after
          release_resource(pool_name, resource_type, resource)
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  # GenServer Callbacks

  @impl GenServer
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> State.init([])
    result

    iex> State.init([])
    result

    iex> State.init([])
    result
  """
  def init(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    custom_config = Keyword.get(opts, :resource_config, %{})

    config = Map.merge(@default_config, custom_config)

    # Start health monitor
    {:ok, health_monitor} = HealthMonitor.start_link(pool_name: pool_name)

    # Start load balancer
    {:ok, load_balancer} = LoadBalancer.start_link(pool_name: pool_name)

    state = %State{
      pool_name: pool_name,
      resource_pools: %{},
      health_monitor: health_monitor,
      load_balancer: load_balancer,
      stats: initial_stats(),
      config: config
    }

    # Initialize configured resource pools
    new_state = initialize_resource_pools(state, config)

    Logger.info("ResourceManager started for pool #{pool_name}")

    {:ok, new_state}
  end

  @impl GenServer
  def handle_call({:acquire_resource, resource_type}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    result = case Map.get(state.resource_pools, resource_type) do
      nil ->
        {:error, :resource_pool_not_found}

      pool_pid ->
        acquire_from_pool(pool_pid, resource_type)
    end

    duration = System.monotonic_time(:microsecond) - start_time
    new_state = update_acquire_stats(state, resource_type, duration, result)

    {:reply, result, new_state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> State.handle_call(arg_1, arg_1, %{})
    result

    iex> State.handle_call(arg_2, arg_2, %{})
    result

    iex> State.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_usage, _from, state) do
    usage = calculate_usage_stats(state)
    {:reply, usage, state}
  end

  @impl true
  def handle_call(:get_health, _from, state) do
    health = HealthMonitor.get_all_health(state.health_monitor)
    {:reply, health, state}
  end

  @impl true
  def handle_call({:add_resource_pool, resource_type, config}, _from, state) do
    case create_resource_pool(resource_type, config, state.pool_name) do
      {:ok, pool_pid} ->
        new_pools = Map.put(state.resource_pools, resource_type, pool_pid)
        new_config = Map.put(state.config, resource_type, config)

        new_state = %{state |
          resource_pools: new_pools,
          config: new_config
        }

        Logger.info("Added resource pool #{resource_type} to #{state.pool_name}")
        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to create resource pool #{resource_type}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:remove_resource_pool, resource_type}, _from, state) do
    case Map.get(state.resource_pools, resource_type) do
      nil ->
        {:reply, {:error, :not_found}, state}

      pool_pid ->
        # Gracefully shut down the pool
        ConnectionPool.stop(pool_pid)

        new_pools = Map.delete(state.resource_pools, resource_type)
        new_config = Map.delete(state.config, resource_type)

        new_state = %{state |
          resource_pools: new_pools,
          config: new_config
        }

        Logger.info("Removed resource pool #{resource_type} from #{state.pool_name}")
        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_cast({:release_resource, resource_type, resource}, state) do
    case Map.get(state.resource_pools, resource_type) do
      nil ->
        Logger.warning("Attempted to release resource to non-existent pool: #{resource_type}")
        {:noreply, state}

      pool_pid ->
        ConnectionPool.checkin(pool_pid, resource)
        new_state = update_release_stats(state, resource_type)
        {:noreply, new_state}
    end
  end

  @impl true
  def handle_cast({:resource_health_update, resource_type, health_status}, state) do
    # Update health tracking
    HealthMonitor.update_health(state.health_monitor, resource_type, health_status)
    {:noreply, state}
  end

  @impl GenServer
  def handle_info({:health_check, resource_type}, state) do
    case Map.get(state.resource_pools, resource_type) do
      nil ->
        {:noreply, state}

      pool_pid ->
        health_status = ConnectionPool.health_check(pool_pid)
        HealthMonitor.update_health(state.health_monitor, resource_type, health_status)

        # Schedule next health check
        schedule_health_check(resource_type)

        {:noreply, state}
    end
  end

  @impl true
  @spec handle_info(term(), map() | term()) :: {:noreply, term()}
  @doc """
  Handles info given state.

    iex> State.handle_info(arg_1, %{})
    result

    iex> State.handle_info(arg_2, %{})
    result

    iex> State.handle_info(arg_3, %{})
    result
  """
  def handle_info(:collect_stats, state) do
    # Collect and update statistics
    new_stats = collect_pool_stats(state)
    new_state = %{state | stats: new_stats}

    # Schedule next collection
    Process.send_after(self(), :collect_stats, 60_000) # Every minute

    {:noreply, new_state}
  end

  @impl true
  def handle_info(message, state) do
    Logger.debug("ResourceManager received unexpected message: #{inspect(message)}")
    {:noreply, state}
  end

  @impl GenServer
  @spec terminate(atom() | term(), map() | term()) :: :ok
  @doc """
  Executes terminate.

    iex> State.terminate(arg_1, %{})
    result

    iex> State.terminate(arg_2, %{})
    result

    iex> State.terminate(arg_3, %{})
    result
  """
  def terminate(reason, state) do
    Logger.info("ResourceManager for #{state.pool_name} terminating: #{inspect(reason)}")

    # Gracefully shut down all resource pools
    Enum.each(state.resource_pools, fn {resource_type, pool_pid} ->
      Logger.debug("Shutting down #{resource_type} pool")
      ConnectionPool.stop(pool_pid)
    end)

    :ok
  end

  # Private Implementation

  defp initial_stats do
    %{
      total_acquisitions: 0,
      total_releases: 0,
      acquisition_times: %{},
      pool_utilization: %{},
      error_counts: %{},
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp initialize_resource_pools(state, config) do
    pools = Enum.reduce(config, %{}, fn {resource_type, pool_config}, acc ->
      case create_resource_pool(resource_type, pool_config, state.pool_name) do
        {:ok, pool_pid} ->
          # Schedule health check for this pool
          schedule_health_check(resource_type)
          Map.put(acc, resource_type, pool_pid)

        {:error, reason} ->
          Logger.error("Failed to create #{resource_type} pool: #{inspect(reason)}")
          acc
      end
    end)

    # Schedule periodic stats collection
    Process.send_after(self(), :collect_stats, 60_000)

    %{state | resource_pools: pools}
  end

  defp create_resource_pool(resource_type, config, pool_name) do
    pool_opts = [
      name: :"#{pool_name}.#{resource_type}",
      pool_size: Map.get(config, :pool_size),
      max_overflow: Map.get(config, :max_overflow),
      resource_type: resource_type,
      connection_opts: Map.get(config, :connection_opts)
    ]

    ConnectionPool.start_link(pool_opts)
  end

  defp acquire_from_pool(pool_pid, resource_type) do
    try do
      case ConnectionPool.checkout(pool_pid) do
        {:ok, resource} ->
          {:ok, resource}

        {:error, :timeout} ->
          {:error, :pool_timeout}

        {:error, reason} ->
          {:error, reason}
      end
    rescue
      error ->
        Logger.error("Failed to acquire #{resource_type} resource: #{inspect(error)}")
        {:error, error}
    end
  end

  defp update_acquire_stats(state, resource_type, duration, result) do
    stats = state.stats
    |> Map.update!(:total_acquisitions, &(&1 + 1))
    |> update_in([:acquisition_times, resource_type], fn times ->
      (times || []) ++ [duration]
    end)

    stats = case result do
      {:ok, _} -> stats
      {:error, _reason} ->
        update_in(stats, [:error_counts, resource_type], fn count ->
          (count || 0) + 1
        end)
    end

    %{state | stats: stats}
  end

  defp update_release_stats(state, _resource_type) do
    stats = Map.update!(state.stats, :total_releases, &(&1 + 1))
    %{state | stats: stats}
  end

  defp calculate_usage_stats(state) do
    pool_stats = Enum.map(state.resource_pools, fn {resource_type, pool_pid} ->
      pool_usage = ConnectionPool.get_stats(pool_pid)
      {resource_type, pool_usage}
    end)
    |> Enum.into(%{})

    %{
      pool_stats: pool_stats,
      total_acquisitions: state.stats.total_acquisitions,
      total_releases: state.stats.total_releases,
      avg_acquisition_times: calculate_avg_acquisition_times(state.stats.acquisition_times),
      error_rates: calculate_error_rates(state.stats),
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.stats.started_at)
    }
  end

  defp calculate_avg_acquisition_times(acquisition_times) do
    Enum.map(acquisition_times, fn {resource_type, times} ->
      avg_time = if times != [] do
        Enum.sum(times) / length(times)
      else
        0
      end
      {resource_type, avg_time}
    end)
    |> Enum.into(%{})
  end

  defp calculate_error_rates(stats) do
    Enum.map(stats.error_counts || %{}, fn {resource_type, error_count} ->
      total_requests = stats.total_acquisitions || 1
      error_rate = error_count / total_requests
      {resource_type, error_rate}
    end)
    |> Enum.into(%{})
  end

  defp collect_pool_stats(state) do
    # Collect current statistics from all pools
    pool_utilization = Enum.map(state.resource_pools, fn {resource_type, pool_pid} ->
      utilization = ConnectionPool.get_utilization(pool_pid)
      {resource_type, utilization}
    end)
    |> Enum.into(%{})

    Map.put(state.stats, :pool_utilization, pool_utilization)
  end

  defp schedule_health_check(resource_type) do
    # Schedule health check in 30 seconds
    Process.send_after(self(), {:health_check, resource_type}, 30_000)
  end
end
