defmodule PVM.ProcessPool do
  @moduledoc """
  High-performance process pool for PVM execution with Poolboy integration.

  Provides pre-allocated worker processes for parallel instruction execution,
  dynamic sizing, overflow handling, and comprehensive monitoring.

  ## Features

  - Pre-allocated worker processes for zero-latency startup
  - Poolboy integration for battle-tested pool management
  - Dynamic pool sizing based on load
  - Overflow handling for burst capacity
  - Resource pooling for expensive operations
  - Health monitoring and auto-recovery
  - Telemetry integration for observability

  ## Performance Targets

  - 2-3× improvement over sequential execution
  - <1ms worker checkout latency
  - 95th percentile execution time under 10ms
  - Support for 1000+ concurrent executions

  ## Usage

      # Start pool supervisor
      {:ok, pool} = PVM.ProcessPool.start_link([
        pool_size: 10,
        max_overflow: 20,
        strategy: :lifo
      ])

      # Execute instruction with pooled worker
      {:ok, result} = PVM.ProcessPool.execute(pool, runtime, instruction)

      # Execute batch with parallel workers
      {:ok, results} = PVM.ProcessPool.execute_batch(pool, runtime, instructions)

  """

  use Supervisor

  require Logger

  alias PVM.ProcessPool.{PoolSupervisor, ResourceManager, Monitor, Stats}

  @type pool_config :: [
    pool_size: pos_integer(),
    max_overflow: non_neg_integer(),
    strategy: :lifo | :fifo,
    name: atom(),
    worker_module: module(),
    worker_args: list()
  ]

  @type execution_result :: {:ok, term()} | {:error, term()}

  @default_pool_config [
    pool_size: 10,
    max_overflow: 20,
    strategy: :lifo,
    worker_module: PVM.ProcessPool.Worker,
    worker_args: []
  ]

  # Client API

  @doc """
  Starts the process pool supervisor.
  """
  @spec start_link(pool_config()) :: Supervisor.on_start()
  @doc """
  Starts link.

    iex> PVM.ProcessPool.start_link(arg_1)
    result

    iex> PVM.ProcessPool.start_link(arg_2)
    result

    iex> PVM.ProcessPool.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    config = Keyword.merge(@default_pool_config, opts)
    pool_name = Keyword.get(config, :name, __MODULE__)

    Supervisor.start_link(__MODULE__, config, name: :"#{pool_name}.Supervisor")
  end

  @doc """
  Executes a single instruction using a pooled worker.
  """
  @spec execute(atom() | pid(), PVM.Runtime.t(), PVM.Instruction.t()) :: execution_result()
  @doc """
  Executes execute.

    iex> PVM.ProcessPool.execute("name_1", ~T[12:00:01], arg_1)
    result

    iex> PVM.ProcessPool.execute("name_2", ~T[12:00:02], arg_2)
    result

    iex> PVM.ProcessPool.execute("name_3", ~T[12:00:03], arg_3)
    result
  """
  def execute(pool_name, runtime, instruction) do
    start_time = System.monotonic_time(:microsecond)

    try do
      result = :poolboy.transaction(pool_name, fn worker ->
        PVM.ProcessPool.Worker.execute_instruction(worker, runtime, instruction)
      end, 5000)

      duration = System.monotonic_time(:microsecond) - start_time
      Stats.record_execution(pool_name, :single, duration)

      result
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time
        Stats.record_execution(pool_name, :single, duration, :error)

        Logger.error("Pool execution failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Executes multiple instructions in parallel using pooled workers.
  """
  @spec execute_batch(atom() | pid(), PVM.Runtime.t(), [PVM.Instruction.t()]) ::
          {:ok, [execution_result()]} | {:error, term()}
  def execute_batch(pool_name, runtime, instructions) when is_list(instructions) do
    start_time = System.monotonic_time(:microsecond)

    try do
      # Create execution tasks for parallel processing
      tasks = Enum.map(instructions, fn instruction ->
        Task.async(fn ->
          execute(pool_name, runtime, instruction)
        end)
      end)

      # Await all results with timeout
      results = Task.await_many(tasks, 30_000)

      duration = System.monotonic_time(:microsecond) - start_time
      Stats.record_execution(pool_name, :batch, duration, :success, length(instructions))

      {:ok, results}
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time
        Stats.record_execution(pool_name, :batch, duration, :error, length(instructions))

        Logger.error("Batch execution failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Executes instructions with pipeline parallelism.
  """
  @spec execute_pipeline(atom() | pid(), PVM.Runtime.t(), [PVM.Instruction.t()], keyword()) :: execution_result()
  @doc """
  Executes pipeline given pool name and given runtime and given instructions.

    iex> PVM.ProcessPool.execute_pipeline("name_1", ~T[12:00:01], arg_1, arg_1)
    result

    iex> PVM.ProcessPool.execute_pipeline("name_2", ~T[12:00:02], arg_2, arg_2)
    result

    iex> PVM.ProcessPool.execute_pipeline("name_3", ~T[12:00:03], arg_3, arg_3)
    result
  """
  def execute_pipeline(pool_name, runtime, instructions, opts \\ []) do
    pipeline_stages = Keyword.get(opts, :stages, 4)
    _timeout = Keyword.get(opts, :timeout, 60_000)

    start_time = System.monotonic_time(:microsecond)

    try do
      # Simple parallel execution using Task.async_stream
      # In a real implementation, would use GenStage for more sophisticated pipeline processing
      result = instructions
      |> Task.async_stream(
        &execute_instruction_flow(pool_name, runtime, &1),
        max_concurrency: pipeline_stages,
        ordered: true
      )
      |> Enum.map(fn {:ok, result} -> result end)

      duration = System.monotonic_time(:microsecond) - start_time
      Stats.record_execution(pool_name, :pipeline, duration)

      {:ok, result}
    rescue
      error ->
        duration = System.monotonic_time(:microsecond) - start_time
        Stats.record_execution(pool_name, :pipeline, duration, :error)

        Logger.error("Pipeline execution failed: #{inspect(error)}")
        {:error, error}
    end
  end

  @doc """
  Gets pool statistics and health information.
  """
  @spec get_stats(atom()) :: map()
  @doc """
  Gets stats given pool name.

    iex> PVM.ProcessPool.get_stats("name_1")
    {:ok, result}

    iex> PVM.ProcessPool.get_stats("name_2")
    {:ok, result}

    iex> PVM.ProcessPool.get_stats("name_3")
    {:ok, result}
  """
  def get_stats(pool_name) do
    pool_stats = :poolboy.status(pool_name)
    custom_stats = Stats.get_stats(pool_name)

    Map.merge(pool_stats, custom_stats)
  end

  @doc """
  Gets detailed pool information for monitoring.
  """
  @spec get_info(atom()) :: map()
  @doc """
  Gets info given pool name.

    iex> PVM.ProcessPool.get_info("name_1")
    {:ok, result}

    iex> PVM.ProcessPool.get_info("name_2")
    {:ok, result}

    iex> PVM.ProcessPool.get_info("name_3")
    {:ok, result}
  """
  def get_info(pool_name) do
    # Get worker count via status (child_count/1 is private in poolboy)
    status = :poolboy.status(pool_name)
    worker_count = Map.get(status, :workers, 0)

    %{
      pool_status: status,
      worker_count: worker_count,
      stats: Stats.get_stats(pool_name),
      resource_usage: ResourceManager.get_usage(pool_name),
      health: Monitor.get_health(pool_name)
    }
  end

  @doc """
  Dynamically adjusts pool size based on load.
  """
  @spec adjust_pool_size(atom(), pos_integer()) :: :ok | {:error, term()}
  @doc """
  Executes adjust pool size.

    iex> PVM.ProcessPool.adjust_pool_size("name_1", arg_1)
    result

    iex> PVM.ProcessPool.adjust_pool_size("name_2", arg_2)
    result

    iex> PVM.ProcessPool.adjust_pool_size("name_3", arg_3)
    result
  """
  def adjust_pool_size(pool_name, new_size) when new_size > 0 do
    case Monitor.adjust_pool_size(pool_name, new_size) do
      :ok ->
        Logger.info("Pool #{pool_name} resized to #{new_size} workers")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to resize pool #{pool_name}: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @doc """
  Gracefully stops the pool and all workers.
  """
  @spec stop(atom()) :: :ok
  @doc """
  Executes stop.

    iex> PVM.ProcessPool.stop("name_1")
    result

    iex> PVM.ProcessPool.stop("name_2")
    result

    iex> PVM.ProcessPool.stop("name_3")
    result
  """
  def stop(pool_name) do
    case Process.whereis(:"#{pool_name}.Supervisor") do
      nil ->
        :ok

      pid when is_pid(pid) ->
        Supervisor.stop(pid)
        :ok
    end
  end

  # Supervisor Callbacks

  @impl Supervisor
  @spec init(keyword() | map()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given config.

    iex> PVM.ProcessPool.init(%{})
    result

    iex> PVM.ProcessPool.init(%{})
    result

    iex> PVM.ProcessPool.init(%{})
    result
  """
  def init(config) do
    pool_name = Keyword.get(config, :name, __MODULE__)
    pool_size = Keyword.get(config, :pool_size)
    max_overflow = Keyword.get(config, :max_overflow)
    strategy = Keyword.get(config, :strategy)
    worker_module = Keyword.get(config, :worker_module)
    worker_args = Keyword.get(config, :worker_args)

    # Poolboy configuration
    poolboy_config = [
      name: {:local, pool_name},
      worker_module: worker_module,
      size: pool_size,
      max_overflow: max_overflow,
      strategy: strategy
    ]

    children = [
      # Poolboy pool
      :poolboy.child_spec(pool_name, poolboy_config, worker_args),

      # Resource manager for expensive operations
      {ResourceManager, name: :"#{pool_name}.ResourceManager", pool_name: pool_name},

      # Pool monitoring and health checks
      {Monitor, name: :"#{pool_name}.Monitor", pool_name: pool_name, config: config},

      # Statistics collection
      {Stats, name: :"#{pool_name}.Stats", pool_name: pool_name},

      # Pool supervisor for dynamic operations
      {PoolSupervisor, name: :"#{pool_name}.PoolSupervisor", pool_name: pool_name}
    ]

    Logger.info("Starting ProcessPool #{pool_name} with #{pool_size} workers (+#{max_overflow} overflow)")

    Supervisor.init(children, strategy: :one_for_one)
  end

  # Private Implementation

  defp execute_instruction_flow(pool_name, runtime, instruction) do
    case execute(pool_name, runtime, instruction) do
      {:ok, result} -> result
      {:error, reason} -> {:error, reason}
    end
  end
end
