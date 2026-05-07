defmodule PrismaticAgents.Pool do
  @moduledoc """
  Agent Pool Management System for the Prismatic Platform.

  Provides efficient resource management and scaling through:
  - Worker pool lifecycle management
  - Dynamic pool sizing based on demand
  - Checkout/checkin mechanism for worker instances
  - Overflow handling for burst capacity
  - Comprehensive metrics and telemetry

  ## Architecture

  The pool system consists of:

  - `PrismaticAgents.Pool.AgentPool` - Core pool GenServer
  - `PrismaticAgents.Pool.PoolSupervisor` - Worker process supervision
  - `PrismaticAgents.Pool.PoolMetrics` - Metrics collection

  ## Quick Start

      # Start a new pool
      {:ok, pool} = PrismaticAgents.Pool.start_pool(
        name: :osint_agents,
        worker_module: PrismaticAgents.Workers.OsintWorker,
        size: 10,
        overflow: 5
      )

      # Checkout a worker, do work, return it
      {:ok, worker} = PrismaticAgents.Pool.checkout(:osint_agents)
      result = GenServer.call(worker, {:analyze, target}, 5_000)
      :ok = PrismaticAgents.Pool.checkin(:osint_agents, worker)

      # Using the transaction helper
      result = PrismaticAgents.Pool.transaction(:osint_agents, fn worker ->
        GenServer.call(worker, {:analyze, target}, 5_000)
      end)

  ## Pool Configuration

  - `:name` - Pool identifier (atom)
  - `:worker_module` - Module implementing worker behavior
  - `:worker_args` - Arguments for worker initialization
  - `:size` - Core pool size (default: 10)
  - `:overflow` - Maximum overflow workers (default: 5)
  - `:checkout_timeout` - Default checkout timeout (default: 5000ms)
  - `:max_waiting` - Maximum queued requests (default: 100)

  ## Overflow Strategy

  When all core workers are busy:

  1. **Overflow workers** are spawned up to `overflow` limit
  2. **Waiting queue** holds requests when overflow is exhausted
  3. **Timeout** returns `{:error, :timeout}` if wait exceeds limit

  Overflow workers are terminated when checked in and core pool is full.

  ## Telemetry Events

  All pools emit telemetry under `[:prismatic_agents, :pool, ...]`:

  - `:checkout` - Worker checked out
  - `:checkin` - Worker returned
  - `:overflow_started` - Overflow worker created
  - `:overflow_stopped` - Overflow worker terminated
  - `:waiting_added` - Request queued
  - `:waiting_timeout` - Queued request timed out
  - `:metrics` - Periodic status snapshot

  ## Related Documentation

  - `PrismaticAgents.Pool.AgentPool` - Pool GenServer implementation
  - `PrismaticAgents.Pool.PoolSupervisor` - Worker supervision
  - `PrismaticAgents.Pool.PoolMetrics` - Metrics collection
  """

  alias PrismaticAgents.Pool.{AgentPool, PoolMetrics}

  @type pool_name :: atom() | pid()
  @type worker :: pid()

  @doc """
  Starts a new agent pool.

  ## Options

  - `:name` - Pool name for registration (required)
  - `:worker_module` - Worker module implementing start_link/1 (required)
  - `:worker_args` - Arguments passed to worker init (default: [])
  - `:size` - Core pool size (default: 10)
  - `:overflow` - Maximum overflow workers (default: 5)
  - `:checkout_timeout` - Checkout timeout in ms (default: 5000)
  - `:max_waiting` - Maximum waiting queue size (default: 100)

  ## Examples

      {:ok, pool} = PrismaticAgents.Pool.start_pool(
        name: :my_pool,
        worker_module: MyWorker,
        size: 20,
        overflow: 10
      )
  """
  @spec start_pool(keyword()) :: {:ok, pid()} | {:error, term()}
  def start_pool(opts) do
    AgentPool.start_link(opts)
  end

  @doc """
  Stops a pool and terminates all workers.

  ## Examples

      :ok = PrismaticAgents.Pool.stop_pool(:my_pool)
  """
  @spec stop_pool(pool_name()) :: :ok
  def stop_pool(pool) do
    AgentPool.stop(pool)
  end

  @doc """
  Checks out a worker from the pool.

  Blocks until a worker is available or timeout expires.

  ## Options

  - `:timeout` - Override default checkout timeout

  ## Examples

      {:ok, worker} = PrismaticAgents.Pool.checkout(:my_pool)
      {:ok, worker} = PrismaticAgents.Pool.checkout(:my_pool, timeout: 10_000)
      {:error, :timeout} = PrismaticAgents.Pool.checkout(:my_pool, timeout: 0)
  """
  @spec checkout(pool_name(), keyword()) :: {:ok, worker()} | {:error, :timeout | :full}
  def checkout(pool, opts \\ []) do
    AgentPool.checkout(pool, opts)
  end

  @doc """
  Returns a worker to the pool.

  The worker becomes available for future checkouts.

  ## Examples

      :ok = PrismaticAgents.Pool.checkin(:my_pool, worker)
  """
  @spec checkin(pool_name(), worker()) :: :ok
  def checkin(pool, worker) do
    AgentPool.checkin(pool, worker)
  end

  @doc """
  Executes a function with a checked-out worker.

  Automatically checks out a worker, executes the function,
  and returns the worker to the pool. Ensures the worker is
  returned even if the function raises an exception.

  ## Options

  - `:timeout` - Checkout timeout

  ## Examples

      result = PrismaticAgents.Pool.transaction(:my_pool, fn worker ->
        GenServer.call(worker, :do_work, 5_000)
      end)

      result = PrismaticAgents.Pool.transaction(:my_pool, fn worker ->
        expensive_operation(worker)
      end, timeout: 30_000)
  """
  @spec transaction(pool_name(), (worker() -> term()), keyword()) :: term() | {:error, term()}
  def transaction(pool, fun, opts \\ []) when is_function(fun, 1) do
    case checkout(pool, opts) do
      {:ok, worker} ->
        try do
          fun.(worker)
        after
          checkin(pool, worker)
        end

      {:error, _reason} = error ->
        error
    end
  end

  @doc """
  Gets the current status of a pool.

  Returns statistics including available workers, in-use count,
  overflow usage, waiting queue length, and historical stats.

  ## Examples

      status = PrismaticAgents.Pool.status(:my_pool)
      %{
        available: 5,
        in_use: 3,
        overflow: 2,
        waiting: 0,
        size: 10,
        max_overflow: 5,
        stats: %{
          total_checkouts: 1500,
          total_checkins: 1497,
          max_concurrent: 12
        }
      } = status
  """
  @spec status(pool_name()) :: map()
  def status(pool) do
    AgentPool.status(pool)
  end

  @doc """
  Resizes a pool dynamically.

  When growing, new workers are started immediately.
  When shrinking, excess workers are terminated on checkin.

  ## Examples

      :ok = PrismaticAgents.Pool.resize(:my_pool, 20)
  """
  @spec resize(pool_name(), pos_integer()) :: :ok
  def resize(pool, new_size) do
    AgentPool.resize(pool, new_size)
  end

  @doc """
  Gets metrics for a specific pool.

  ## Examples

      {:ok, metrics} = PrismaticAgents.Pool.get_metrics(:my_pool)
  """
  @spec get_metrics(pool_name()) :: {:ok, map()} | {:error, :not_found}
  def get_metrics(pool_name) when is_atom(pool_name) do
    PoolMetrics.get_metrics(pool_name)
  end

  @doc """
  Gets metrics for all pools.

  ## Examples

      {:ok, all_metrics} = PrismaticAgents.Pool.get_all_metrics()
  """
  @spec get_all_metrics() :: {:ok, map()}
  def get_all_metrics do
    PoolMetrics.get_all_metrics()
  end

  @doc """
  Checks if a pool exists and is running.

  ## Examples

      true = PrismaticAgents.Pool.pool_exists?(:my_pool)
      false = PrismaticAgents.Pool.pool_exists?(:nonexistent)
  """
  @spec pool_exists?(pool_name()) :: boolean()
  def pool_exists?(pool) when is_atom(pool) do
    case Process.whereis(pool) do
      nil -> false
      pid when is_pid(pid) -> Process.alive?(pid)
    end
  end

  def pool_exists?(pool) when is_pid(pool) do
    Process.alive?(pool)
  end

  @doc """
  Calculates pool utilization percentage.

  Returns value between 0.0 and 1.0 representing the ratio
  of workers currently in use to total capacity.

  ## Examples

      0.75 = PrismaticAgents.Pool.utilization(:my_pool)
  """
  @spec utilization(pool_name()) :: float()
  def utilization(pool) do
    status = status(pool)
    total_capacity = status.size + status.max_overflow
    in_use = status.in_use + status.overflow

    if total_capacity > 0 do
      Float.round(in_use / total_capacity, 3)
    else
      0.0
    end
  end

  @doc """
  Returns available worker count for a pool.

  ## Examples

      5 = PrismaticAgents.Pool.available_count(:my_pool)
  """
  @spec available_count(pool_name()) :: non_neg_integer()
  def available_count(pool) do
    status(pool).available
  end

  @doc """
  Returns in-use worker count for a pool.

  ## Examples

      7 = PrismaticAgents.Pool.in_use_count(:my_pool)
  """
  @spec in_use_count(pool_name()) :: non_neg_integer()
  def in_use_count(pool) do
    status(pool).in_use
  end

  @doc """
  Returns waiting queue length for a pool.

  ## Examples

      3 = PrismaticAgents.Pool.waiting_count(:my_pool)
  """
  @spec waiting_count(pool_name()) :: non_neg_integer()
  def waiting_count(pool) do
    status(pool).waiting
  end

  @doc """
  Checks if a pool has available workers.

  ## Examples

      true = PrismaticAgents.Pool.has_available?(:my_pool)
  """
  @spec has_available?(pool_name()) :: boolean()
  def has_available?(pool) do
    status = status(pool)
    status.available > 0 or status.overflow < status.max_overflow
  end
end
