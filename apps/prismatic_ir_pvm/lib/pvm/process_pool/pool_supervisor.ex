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
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    DynamicSupervisor.start_link(__MODULE__, opts, name: :"#{pool_name}.PoolSupervisor")
  end

  @spec start_worker(atom(), keyword()) :: DynamicSupervisor.on_start_child()
  def start_worker(pool_name, worker_opts \\ []) do
    supervisor = :"#{pool_name}.PoolSupervisor"
    worker_spec = {PVM.ProcessPool.Worker, worker_opts}

    DynamicSupervisor.start_child(supervisor, worker_spec)
  end

  @spec stop_worker(atom(), pid()) :: :ok | {:error, term()}
  def stop_worker(pool_name, worker_pid) do
    supervisor = :"#{pool_name}.PoolSupervisor"
    DynamicSupervisor.terminate_child(supervisor, worker_pid)
  end

  @spec get_worker_count(atom()) :: non_neg_integer()
  def get_worker_count(pool_name) do
    supervisor = :"#{pool_name}.PoolSupervisor"
    DynamicSupervisor.count_children(supervisor).active
  end

  @spec get_workers(atom()) :: [pid()]
  def get_workers(pool_name) do
    supervisor = :"#{pool_name}.PoolSupervisor"

    DynamicSupervisor.which_children(supervisor)
    |> Enum.map(fn {_id, pid, _type, _modules} -> pid end)
    |> Enum.filter(&is_pid/1)
  end

  # DynamicSupervisor Callbacks

  @impl DynamicSupervisor
  @spec init(list()) :: {:ok, term()} | {:error, term()}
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
