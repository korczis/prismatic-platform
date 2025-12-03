defmodule PVM.ProcessPool.Monitor do
  @moduledoc """
  Process pool monitoring and health checking (STUB - Phase 3).

  Monitors pool health, worker status, and triggers recovery actions.
  Full implementation deferred to Phase 3.
  """

  use GenServer

  require Logger

  defmodule State do
    @moduledoc false

    defstruct [
      :pool_name,
      :config,
      :started_at
    ]

    @type t :: %__MODULE__{
      pool_name: atom(),
      config: map(),
      started_at: DateTime.t()
    }
  end

  # Client API

  @doc """
  Starts the pool monitor.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    GenServer.start_link(__MODULE__, opts, name: Keyword.get(opts, :name, :"#{pool_name}.Monitor"))
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    pool_name = Keyword.fetch!(opts, :pool_name)
    config = Keyword.get(opts, :config, %{})

    Logger.debug("ProcessPool.Monitor started for pool #{pool_name} (stub implementation)")

    state = %State{
      pool_name: pool_name,
      config: config,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, state}
  end

  @doc """
  Gets the health status of a process pool.
  """
  @spec get_health(pool_name :: atom()) :: {:ok, map()} | {:error, term()}
  def get_health(pool_name) do
    case Process.whereis(:"#{pool_name}.Monitor") do
      nil -> {:error, :not_found}
      pid -> GenServer.call(pid, :get_status, 30_000)
    end
  end

  @doc """
  Adjusts the pool size dynamically.
  """
  @spec adjust_pool_size(pool_name :: atom(), new_size :: pos_integer()) :: :ok | {:error, term()}
  def adjust_pool_size(pool_name, new_size) when is_atom(pool_name) and is_integer(new_size) and new_size > 0 do
    case Process.whereis(:"#{pool_name}.Monitor") do
      nil -> {:error, :not_found}
      pid -> GenServer.call(pid, {:adjust_pool_size, new_size}, 30_000)
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      pool_name: state.pool_name,
      uptime_seconds: DateTime.diff(DateTime.utc_now() |> DateTime.truncate(:second), state.started_at),
      status: :healthy
    }

    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call({:adjust_pool_size, new_size}, _from, state) do
    # Stub implementation - just log the request
    Logger.info("Pool size adjustment requested for #{state.pool_name}: #{new_size} workers (stub)")
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end
end
