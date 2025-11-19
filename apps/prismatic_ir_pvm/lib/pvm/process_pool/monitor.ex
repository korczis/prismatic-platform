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
      started_at: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    status = %{
      pool_name: state.pool_name,
      uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at),
      status: :healthy
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_info(_msg, state) do
    {:noreply, state}
  end
end
