defmodule PVM.ProcessPool.PoolSupervisor do
  @moduledoc """
  Supervisor for dynamic process pool operations.

  Handles dynamic pool resizing, worker lifecycle management,
  and supervision strategies for process pools.
  """

  use DynamicSupervisor

  require Logger

  # Client API

  @spec start_link(keyword()) :: Supervisor.on_start()
  @doc """
  Starts link given opts.

    iex> PVM.ProcessPool.PoolSupervisor.start_link([])
    result

    iex> PVM.ProcessPool.PoolSupervisor.start_link([])
    result

    iex> PVM.ProcessPool.PoolSupervisor.start_link([])
    result
  """
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    DynamicSupervisor.start_link(__MODULE__, opts, name: :"#{pool_name}.PoolSupervisor")
  end

  @spec start_worker(atom(), keyword()) :: DynamicSupervisor.on_start_child()
  @doc """
  Starts worker given pool name.

    iex> PVM.ProcessPool.PoolSupervisor.start_worker("name_1", arg_1)
    result

    iex> PVM.ProcessPool.PoolSupervisor.start_worker("name_2", arg_2)
    result

    iex> PVM.ProcessPool.PoolSupervisor.start_worker("name_3", arg_3)
    result
  """
  def start_worker(pool_name, worker_opts \\ []) do
    supervisor = :"#{pool_name}.PoolSupervisor"
    worker_spec = {PVM.ProcessPool.Worker, worker_opts}

    DynamicSupervisor.start_child(supervisor, worker_spec)
  end

  @spec stop_worker(atom(), pid()) :: :ok | {:error, term()}
  @doc """
  Stops worker given pool name and given worker pid.

    iex> PVM.ProcessPool.PoolSupervisor.stop_worker("name_1", "id_1")
    result

    iex> PVM.ProcessPool.PoolSupervisor.stop_worker("name_2", "id_2")
    result

    iex> PVM.ProcessPool.PoolSupervisor.stop_worker("name_3", "id_3")
    result
  """
  def stop_worker(pool_name, worker_pid) do
    supervisor = :"#{pool_name}.PoolSupervisor"
    DynamicSupervisor.terminate_child(supervisor, worker_pid)
  end

  @spec get_worker_count(atom()) :: non_neg_integer()
  @doc """
  Gets worker count given pool name.

    iex> PVM.ProcessPool.PoolSupervisor.get_worker_count("name_1")
    {:ok, result}

    iex> PVM.ProcessPool.PoolSupervisor.get_worker_count("name_2")
    {:ok, result}

    iex> PVM.ProcessPool.PoolSupervisor.get_worker_count("name_3")
    {:ok, result}
  """
  def get_worker_count(pool_name) do
    supervisor = :"#{pool_name}.PoolSupervisor"
    DynamicSupervisor.count_children(supervisor).active
  end

  @spec get_workers(atom()) :: [pid()]
  @doc """
  Gets workers given pool name.

    iex> PVM.ProcessPool.PoolSupervisor.get_workers("name_1")
    {:ok, result}

    iex> PVM.ProcessPool.PoolSupervisor.get_workers("name_2")
    {:ok, result}

    iex> PVM.ProcessPool.PoolSupervisor.get_workers("name_3")
    {:ok, result}
  """
  def get_workers(pool_name) do
    supervisor = :"#{pool_name}.PoolSupervisor"

    DynamicSupervisor.which_children(supervisor)
    |> Enum.map(fn {_id, pid, _type, _modules} -> pid end)
    |> Enum.filter(&is_pid/1)
  end

  # DynamicSupervisor Callbacks

  @impl DynamicSupervisor
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PVM.ProcessPool.PoolSupervisor.init([])
    result

    iex> PVM.ProcessPool.PoolSupervisor.init([])
    result

    iex> PVM.ProcessPool.PoolSupervisor.init([])
    result
  """
  def init(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)

    Logger.debug("PoolSupervisor started for pool #{pool_name}")

    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60
    )
  end
end
