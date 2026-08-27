defmodule PrismaticApi.Discovery.Registry do
  @moduledoc """
  GenServer that maintains an ETS-backed registry of discovered API endpoints.

  Performs a boot-time scan of all Prismatic facade modules and caches
  the results in an ETS table for fast O(1) lookup during request dispatch.
  """

  use GenServer

  alias PrismaticApi.Discovery.EndpointDef

  @ets_table :prismatic_api_registry

  # Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec lookup(String.t(), String.t()) :: {:ok, EndpointDef.t()} | {:error, :not_found}
  def lookup(app_name, action_name) do
    case :ets.lookup(@ets_table, {app_name, action_name}) do
      [{_, endpoint_def}] -> {:ok, endpoint_def}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @spec all_endpoints() :: [EndpointDef.t()]
  def all_endpoints do
    case :ets.lookup(@ets_table, :all_endpoints) do
      [{_, endpoints}] -> endpoints
      [] -> []
    end
  rescue
    ArgumentError -> []
  end

  @spec count() :: non_neg_integer()
  def count do
    length(all_endpoints())
  end

  @doc """
  Check the health status of the registry.

  Returns `:ok` if the registry is operational, `:error` otherwise.
  """
  @spec health() :: :ok | :error
  def health do
    if :ets.whereis(@ets_table) != :undefined do
      :ok
    else
      :error
    end
  rescue
    # `:ets.whereis/1` raises only on a malformed table name. @ets_table is a
    # compile-time atom, so this clause is defensive rather than reachable --
    # naming the type keeps it that way instead of silently swallowing a future
    # exception from whatever this function grows into.
    ArgumentError -> :error
  end

  @spec rescan() :: :ok
  def rescan do
    GenServer.cast(__MODULE__, :rescan)
  end

  @spec rescan_sync() :: :ok
  def rescan_sync do
    GenServer.call(__MODULE__, :rescan, 30_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])
    send(self(), :scan)
    {:ok, %{table: table, scan_count: 0}}
  end

  @impl true
  def handle_info(:scan, state) do
    endpoints = PrismaticApi.Discovery.Scanner.scan_all()
    populate_ets(endpoints)
    {:noreply, %{state | scan_count: state.scan_count + 1}}
  end

  @impl true
  def handle_cast(:rescan, state) do
    endpoints = PrismaticApi.Discovery.Scanner.scan_all()
    populate_ets(endpoints)
    {:noreply, %{state | scan_count: state.scan_count + 1}}
  end

  @impl true
  def handle_call(:rescan, _from, state) do
    endpoints = PrismaticApi.Discovery.Scanner.scan_all()
    populate_ets(endpoints)
    new_state = %{state | scan_count: state.scan_count + 1}
    {:reply, :ok, new_state}
  end

  defp populate_ets(endpoints) do
    :ets.delete_all_objects(@ets_table)

    for endpoint <- endpoints do
      :ets.insert(@ets_table, {{endpoint.app_name, endpoint.action_name}, endpoint})
    end

    :ets.insert(@ets_table, {:all_endpoints, endpoints})

    :telemetry.execute(
      [:prismatic_api, :discovery, :scan_complete],
      %{endpoint_count: length(endpoints)},
      %{modules: endpoints |> Enum.map(& &1.module) |> Enum.uniq()}
    )
  end
end
