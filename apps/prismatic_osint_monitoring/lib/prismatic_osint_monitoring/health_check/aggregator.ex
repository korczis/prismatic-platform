defmodule PrismaticOsintMonitoring.HealthCheck.Aggregator do
  @moduledoc """
  Aggregates health check results across all OSINT adapters.

  Provides rollup statistics and status summaries for monitoring dashboards.
  """

  use GenServer

  require Logger

  @type health_status :: :healthy | :degraded | :unhealthy | :unknown
  @type adapter_id :: String.t()

  defmodule State do
    @moduledoc false
    @type t :: %__MODULE__{
            adapter_statuses: %{String.t() => :healthy | :degraded | :unhealthy | :unknown},
            last_updated: DateTime.t()
          }

    defstruct adapter_statuses: %{},
              last_updated: nil
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec update_adapter_status(adapter_id(), health_status()) :: :ok
  def update_adapter_status(adapter_id, status)
      when status in [:healthy, :degraded, :unhealthy, :unknown] do
    GenServer.cast(__MODULE__, {:update_status, adapter_id, status})
  end

  @spec current_status() :: {:ok, map()} | {:error, term()}
  def current_status do
    GenServer.call(__MODULE__, :get_status)
  end

  @spec adapter_status(adapter_id()) :: {:ok, health_status()} | {:error, :not_found}
  def adapter_status(adapter_id) do
    GenServer.call(__MODULE__, {:get_adapter_status, adapter_id})
  end

  ## Server Callbacks

  @impl true
  def init(_opts) do
    Logger.debug("Starting HealthCheck Aggregator")

    state = %State{
      adapter_statuses: %{},
      last_updated: DateTime.utc_now()
    }

    {:ok, state}
  end

  @impl true
  def handle_cast({:update_status, adapter_id, status}, state) do
    Logger.debug("Updating adapter health status",
      adapter_id: adapter_id,
      status: status
    )

    updated_statuses = Map.put(state.adapter_statuses, adapter_id, status)

    new_state = %State{
      adapter_statuses: updated_statuses,
      last_updated: DateTime.utc_now()
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status_summary = %{
      healthy: count_by_status(state.adapter_statuses, :healthy),
      degraded: count_by_status(state.adapter_statuses, :degraded),
      unhealthy: count_by_status(state.adapter_statuses, :unhealthy),
      unknown: count_by_status(state.adapter_statuses, :unknown),
      total: map_size(state.adapter_statuses),
      last_updated: state.last_updated
    }

    {:reply, {:ok, status_summary}, state}
  end

  def handle_call({:get_adapter_status, adapter_id}, _from, state) do
    case Map.fetch(state.adapter_statuses, adapter_id) do
      {:ok, status} -> {:reply, {:ok, status}, state}
      :error -> {:reply, {:error, :not_found}, state}
    end
  end

  ## Private Functions

  defp count_by_status(statuses, target_status) do
    Enum.count(statuses, fn {_id, status} -> status == target_status end)
  end
end
