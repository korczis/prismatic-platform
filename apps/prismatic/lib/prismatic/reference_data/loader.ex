defmodule Prismatic.ReferenceData.Loader do
  @moduledoc """
  Main orchestrator for loading reference data from the korczis/data submodule.

  Coordinates loading of various reference datasets with support for:
  - Preloading critical data at startup
  - Lazy loading large datasets on demand
  - Background refresh from submodule updates

  ## Usage

      # Load all preload datasets at startup
      Loader.load_preload_datasets()

      # Load specific dataset on demand
      Loader.load_dataset(:country_info)

      # Check if dataset is loaded
      Loader.loaded?(:country_info)
  """

  use GenServer
  require Logger

  alias Prismatic.ReferenceData.Loaders.CountryDataLoader

  @preload_datasets [:country_info]
  # Reserved for future lazy loading implementation
  # @lazy_datasets [:ip_delegations, :country_statistics, :language_dicts]

  # Client API

  @doc """
  Start the loader GenServer.
  """
  @spec start_link(term()) :: {:ok, pid()} | {:error, term()}
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Load all preload datasets.

  This is typically called at application startup.
  """
  @spec load_preload_datasets() :: :ok
  def load_preload_datasets do
    GenServer.call(__MODULE__, :load_preload, :timer.seconds(30))
  end

  @doc """
  Load a specific dataset.

  Returns `{:ok, stats}` on success or `{:error, reason}` on failure.
  """
  @spec load_dataset(atom()) :: {:ok, map()} | {:error, term()}
  def load_dataset(dataset_name) do
    GenServer.call(__MODULE__, {:load_dataset, dataset_name}, :timer.seconds(30))
  end

  @doc """
  Check if a dataset is loaded.
  """
  @spec loaded?(atom()) :: boolean()
  def loaded?(dataset_name) do
    GenServer.call(__MODULE__, {:loaded?, dataset_name}, 30_000)
  end

  @doc """
  Ensure a dataset is loaded, loading it if necessary.

  Returns `:ok` if already loaded or successfully loaded, `{:error, reason}` otherwise.
  """
  @spec ensure_loaded(atom()) :: :ok | {:error, term()}
  def ensure_loaded(dataset_name) do
    case loaded?(dataset_name) do
      true ->
        :ok

      false ->
        case load_dataset(dataset_name) do
          {:ok, _stats} -> :ok
          error -> error
        end
    end
  end

  @doc """
  Get loading statistics for all datasets.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("Reference data loader initialized")

    state = %{
      loaded_datasets: MapSet.new(),
      load_stats: %{},
      preload_on_startup: Application.get_env(:prismatic, :reference_data_preload, true)
    }

    # Schedule preload if enabled
    if state.preload_on_startup do
      send(self(), :preload)
    end

    {:ok, state}
  end

  @impl true
  def handle_call(:load_preload, _from, state) do
    {results, new_state} = load_datasets(@preload_datasets, state)

    reply =
      if Enum.all?(results, fn {_name, result} -> match?({:ok, _}, result) end) do
        :ok
      else
        {:error, :partial_load_failure, results}
      end

    {:reply, reply, new_state}
  end

  @impl true
  def handle_call({:load_dataset, dataset_name}, _from, state) do
    case do_load_dataset(dataset_name, state) do
      {:ok, stats, new_state} ->
        {:reply, {:ok, stats}, new_state}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:loaded?, dataset_name}, _from, state) do
    loaded = MapSet.member?(state.loaded_datasets, dataset_name)
    {:reply, loaded, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    {:reply, state.load_stats, state}
  end

  @impl true
  def handle_info(:preload, state) do
    Logger.info("Starting preload of datasets: #{inspect(@preload_datasets)}")
    {_results, new_state} = load_datasets(@preload_datasets, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # Private Functions

  defp load_datasets(dataset_names, state) do
    results =
      Enum.map(dataset_names, fn name ->
        case do_load_dataset(name, state) do
          {:ok, stats, new_state} -> {name, {:ok, stats}, new_state}
          {:error, reason} -> {name, {:error, reason}, state}
        end
      end)

    # Take the last state (all updates applied)
    final_state =
      results
      |> List.last()
      |> elem(2)

    results_map = Enum.map(results, fn {name, result, _} -> {name, result} end)

    {results_map, final_state}
  end

  defp do_load_dataset(:country_info, state) do
    case CountryDataLoader.load() do
      {:ok, stats} ->
        new_state = %{
          state
          | loaded_datasets: MapSet.put(state.loaded_datasets, :country_info),
            load_stats: Map.put(state.load_stats, :country_info, stats)
        }

        {:ok, stats, new_state}

      error ->
        error
    end
  end

  defp do_load_dataset(:ip_delegations, _state) do
    # IP delegations loader placeholder (tracked in PLAT-1202)
    # Future implementation: Load IP delegation data from korczis/data submodule
    # Priority: High | Category: data
    Logger.warning("IP delegations loader not yet implemented")
    {:error, :not_implemented}
  end

  defp do_load_dataset(:country_statistics, _state) do
    # Country statistics loader placeholder (tracked in PLAT-1203)
    # Future implementation: Load country statistics from korczis/data submodule
    # Priority: High | Category: data
    Logger.warning("Country statistics loader not yet implemented")
    {:error, :not_implemented}
  end

  defp do_load_dataset(:language_dicts, _state) do
    # Language dictionaries loader placeholder (tracked in PLAT-1204)
    # Future implementation: Lazy-load language dictionaries (183MB dataset)
    # Priority: High | Category: data
    Logger.warning("Language dictionaries loader not yet implemented")
    {:error, :not_implemented}
  end

  defp do_load_dataset(unknown, _state) do
    Logger.warning("Unknown dataset: #{inspect(unknown)}")
    {:error, :unknown_dataset}
  end
end
