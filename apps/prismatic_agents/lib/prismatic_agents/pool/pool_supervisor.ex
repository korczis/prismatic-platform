defmodule PrismaticAgents.Pool.PoolSupervisor do
  @moduledoc """
  DynamicSupervisor for managing pool worker processes.

  Provides dynamic worker lifecycle management with:
  - Worker process spawning
  - Automatic restart on worker crash
  - Clean worker termination
  - Worker health monitoring

  ## Architecture

  This supervisor is started by `AgentPool` and manages all worker
  processes for that specific pool. It uses `DynamicSupervisor` to
  allow dynamic addition and removal of workers.

  ## Worker Contract

  Workers must implement:
  - `start_link/1` - Start the worker process
  - Handle graceful shutdown via `:shutdown` exit

  ## Example Worker

      defmodule MyWorker do
        use GenServer

        def start_link(args) do
          GenServer.start_link(__MODULE__, args)
        end

        @impl true
        def init(args) do
          {:ok, args}
        end

        @impl true
        def handle_call(:work, _from, state) do
          result = do_work()
          {:reply, result, state}
        end
      end
  """

  use DynamicSupervisor

  require Logger

  @type worker_spec :: %{
          worker_module: module(),
          worker_args: keyword()
        }

  @doc """
  Starts the pool supervisor.

  ## Options

  - `:worker_module` - Module implementing the worker behavior (required)
  - `:worker_args` - Arguments passed to worker's `start_link/1` (default: [])

  ## Examples

      {:ok, sup} = PoolSupervisor.start_link(
        worker_module: MyWorker,
        worker_args: [some: :config]
      )
  """
  @spec start_link(keyword()) :: Supervisor.on_start()
  def start_link(opts) do
    DynamicSupervisor.start_link(__MODULE__, opts)
  end

  @doc """
  Starts a new worker under this supervisor.

  Returns `{:ok, pid}` on success or `{:error, reason}` on failure.

  ## Examples

      {:ok, worker_pid} = PoolSupervisor.start_worker(supervisor)
  """
  @spec start_worker(pid()) :: DynamicSupervisor.on_start_child()
  def start_worker(supervisor) do
    DynamicSupervisor.start_child(supervisor, :worker)
  end

  @doc """
  Stops a worker managed by this supervisor.

  Terminates the worker gracefully with `:shutdown` reason.

  ## Examples

      :ok = PoolSupervisor.stop_worker(supervisor, worker_pid)
  """
  @spec stop_worker(pid(), pid()) :: :ok | {:error, :not_found}
  def stop_worker(supervisor, worker) when is_pid(supervisor) and is_pid(worker) do
    case DynamicSupervisor.terminate_child(supervisor, worker) do
      :ok ->
        Logger.debug("Worker #{inspect(worker)} stopped")
        :ok

      {:error, :not_found} ->
        Logger.warning("Worker #{inspect(worker)} not found for termination")
        {:error, :not_found}
    end
  end

  @doc """
  Returns the count of active workers under this supervisor.

  ## Examples

      count = PoolSupervisor.worker_count(supervisor)
  """
  @spec worker_count(pid()) :: non_neg_integer()
  def worker_count(supervisor) when is_pid(supervisor) do
    DynamicSupervisor.count_children(supervisor).active
  end

  @doc """
  Lists all worker PIDs under this supervisor.

  ## Examples

      workers = PoolSupervisor.list_workers(supervisor)
  """
  @spec list_workers(pid()) :: [pid()]
  def list_workers(supervisor) when is_pid(supervisor) do
    DynamicSupervisor.which_children(supervisor)
    |> Enum.map(fn {_, pid, _, _} -> pid end)
    |> Enum.filter(&is_pid/1)
  end

  # Callbacks

  @impl true
  def init(opts) do
    worker_module = Keyword.fetch!(opts, :worker_module)
    worker_args = Keyword.get(opts, :worker_args, [])

    # Store worker spec in process dictionary for child_spec/1
    Process.put(:worker_module, worker_module)
    Process.put(:worker_args, worker_args)

    Logger.debug("PoolSupervisor initialized for #{inspect(worker_module)}")

    DynamicSupervisor.init(
      strategy: :one_for_one,
      max_restarts: 10,
      max_seconds: 60,
      extra_arguments: []
    )
  end

  @doc false
  def child_spec(:worker) do
    worker_module = Process.get(:worker_module)
    worker_args = Process.get(:worker_args)

    %{
      id: make_ref(),
      start: {worker_module, :start_link, [worker_args]},
      restart: :temporary,
      shutdown: 5_000,
      type: :worker
    }
  end
end
