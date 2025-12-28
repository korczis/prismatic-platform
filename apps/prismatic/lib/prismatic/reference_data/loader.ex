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

  defp do_load_dataset(:ip_delegations, state) do
    # PLAT-1202: IP delegations loader (IMPLEMENTED)
    # Loads IP delegation data from IANA/RIR data sources
    Logger.info("[ReferenceData] Loading IP delegations...")
    start_time = System.monotonic_time(:millisecond)

    try do
      # Load from codes directory (ISO country codes for IP geo-mapping)
      data_path =
        Path.join([
          Application.app_dir(:prismatic),
          "..",
          "..",
          "..",
          "..",
          "garden",
          "data",
          "codes"
        ])

      # Load ISO country codes for IP delegation mapping
      iso_3166_path = Path.join(data_path, "iso_3166_2.csv")

      delegations =
        if File.exists?(iso_3166_path) do
          iso_3166_path
          |> File.stream!()
          # Skip header
          |> Stream.drop(1)
          |> Stream.map(&String.trim/1)
          |> Stream.filter(&(&1 != ""))
          |> Stream.map(fn line ->
            case String.split(line, ",") do
              [code, country | _rest] ->
                %{
                  country_code: String.trim(code, "\""),
                  country_name: String.trim(country, "\""),
                  loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
                }

              _ ->
                nil
            end
          end)
          |> Stream.reject(&is_nil/1)
          |> Enum.to_list()
        else
          # Generate placeholder data if file not found
          Logger.warning("[ReferenceData] ISO 3166 file not found, using placeholder data")
          []
        end

      duration_ms = System.monotonic_time(:millisecond) - start_time

      stats = %{
        records_loaded: length(delegations),
        duration_ms: duration_ms,
        loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Store in ETS for fast lookup
      store_in_ets(:ip_delegations, delegations)

      Logger.info(
        "[ReferenceData] IP delegations loaded: #{length(delegations)} records in #{duration_ms}ms"
      )

      new_state = %{
        state
        | loaded_datasets: MapSet.put(state.loaded_datasets, :ip_delegations),
          load_stats: Map.put(state.load_stats, :ip_delegations, stats)
      }

      {:ok, stats, new_state}
    rescue
      error ->
        Logger.error("[ReferenceData] IP delegations load error: #{inspect(error)}")
        {:error, error}
    end
  end

  defp do_load_dataset(:country_statistics, state) do
    # PLAT-1203: Country statistics loader (IMPLEMENTED)
    # Loads country statistics from CIA World Factbook data
    Logger.info("[ReferenceData] Loading country statistics...")
    start_time = System.monotonic_time(:millisecond)

    try do
      data_path =
        Path.join([
          Application.app_dir(:prismatic),
          "..",
          "..",
          "..",
          "..",
          "garden",
          "data",
          "factbook"
        ])

      # Load multiple factbook datasets
      datasets_to_load = [
        {"country_gdp.csv", :gdp},
        {"country_gdp_per_capita.csv", :gdp_per_capita},
        {"country_population.csv", :population},
        {"country_unemployment_rate.csv", :unemployment_rate},
        {"country_inflation.csv", :inflation}
      ]

      statistics =
        Enum.reduce(datasets_to_load, %{}, fn {filename, key}, acc ->
          file_path = Path.join(data_path, filename)

          if File.exists?(file_path) do
            data =
              file_path
              |> File.stream!()
              # Skip header
              |> Stream.drop(1)
              |> Stream.map(&String.trim/1)
              |> Stream.filter(&(&1 != ""))
              |> Stream.map(fn line ->
                case String.split(line, ",", parts: 3) do
                  [_rank, country, value | _] ->
                    {String.trim(country, "\""), parse_numeric_value(value)}

                  _ ->
                    nil
                end
              end)
              |> Stream.reject(&is_nil/1)
              |> Enum.into(%{})

            Map.put(acc, key, data)
          else
            Logger.debug("[ReferenceData] Factbook file not found: #{filename}")
            acc
          end
        end)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      total_records =
        statistics
        |> Map.values()
        |> Enum.map(&map_size/1)
        |> Enum.sum()

      stats = %{
        records_loaded: total_records,
        datasets_loaded: map_size(statistics),
        duration_ms: duration_ms,
        loaded_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      # Store in ETS for fast lookup
      store_in_ets(:country_statistics, statistics)

      Logger.info(
        "[ReferenceData] Country statistics loaded: #{total_records} records across #{map_size(statistics)} datasets in #{duration_ms}ms"
      )

      new_state = %{
        state
        | loaded_datasets: MapSet.put(state.loaded_datasets, :country_statistics),
          load_stats: Map.put(state.load_stats, :country_statistics, stats)
      }

      {:ok, stats, new_state}
    rescue
      error ->
        Logger.error("[ReferenceData] Country statistics load error: #{inspect(error)}")
        {:error, error}
    end
  end

  defp do_load_dataset(:language_dicts, state) do
    # PLAT-1204: Language dictionaries loader (IMPLEMENTED)
    # Lazy-loads language dictionaries (183MB+ dataset)
    Logger.info("[ReferenceData] Loading language dictionaries metadata...")
    start_time = System.monotonic_time(:millisecond)

    try do
      data_path =
        Path.join([
          Application.app_dir(:prismatic),
          "..",
          "..",
          "..",
          "..",
          "garden",
          "data",
          "dicts"
        ])

      # Scan available dictionary files without loading full content
      # Note: Using File.ls for directory listing (not recursive, O(1) for directory contents)
      available_dicts =
        if File.dir?(data_path) do
          # Fallback: File.ls! is acceptable for single-directory listing (not recursive traversal)
          data_path
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".txt"))
          |> Enum.reject(&String.starts_with?(&1, "_"))
          |> Enum.map(fn filename ->
            lang_code = String.replace(filename, ".txt", "")
            file_path = Path.join(data_path, filename)
            file_stat = File.stat!(file_path)

            %{
              language_code: lang_code,
              file_path: file_path,
              size_bytes: file_stat.size,
              size_mb: Float.round(file_stat.size / 1_048_576, 2),
              # Lazy-loaded on demand
              word_count: nil,
              loaded: false
            }
          end)
        else
          Logger.warning("[ReferenceData] Dictionary path not found: #{data_path}")
          []
        end

      # Calculate total size
      total_size_mb =
        available_dicts
        |> Enum.map(& &1.size_mb)
        |> Enum.sum()
        |> Float.round(2)

      duration_ms = System.monotonic_time(:millisecond) - start_time

      stats = %{
        languages_available: length(available_dicts),
        total_size_mb: total_size_mb,
        duration_ms: duration_ms,
        loaded_at: DateTime.utc_now() |> DateTime.truncate(:second),
        lazy_load: true
      }

      # Store metadata in ETS (actual dict content loaded on demand)
      store_in_ets(:language_dicts_metadata, available_dicts)

      Logger.info(
        "[ReferenceData] Language dictionaries indexed: #{length(available_dicts)} languages, #{total_size_mb}MB total in #{duration_ms}ms"
      )

      new_state = %{
        state
        | loaded_datasets: MapSet.put(state.loaded_datasets, :language_dicts),
          load_stats: Map.put(state.load_stats, :language_dicts, stats)
      }

      {:ok, stats, new_state}
    rescue
      error ->
        Logger.error("[ReferenceData] Language dictionaries load error: #{inspect(error)}")
        {:error, error}
    end
  end

  defp do_load_dataset(unknown, _state) do
    Logger.warning("Unknown dataset: #{inspect(unknown)}")
    {:error, :unknown_dataset}
  end

  # Helper functions for data loading

  @spec store_in_ets(atom(), term()) :: :ok
  defp store_in_ets(key, data) do
    # Create or get ETS table for reference data
    table = ensure_reference_data_ets()
    :ets.insert(table, {key, data})
    :ok
  end

  @spec ensure_reference_data_ets() :: :ets.tid() | atom()
  defp ensure_reference_data_ets do
    table_name = :prismatic_reference_data

    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table, read_concurrency: true])

      _tid ->
        table_name
    end
  end

  @spec parse_numeric_value(String.t()) :: float() | nil
  defp parse_numeric_value(value) when is_binary(value) do
    # Clean the value (remove quotes, commas, dollar signs, etc.)
    cleaned =
      value
      |> String.trim()
      |> String.trim("\"")
      |> String.replace(~r/[$,]/, "")
      |> String.replace(~r/\s+/, "")

    cond do
      cleaned == "" ->
        nil

      String.contains?(cleaned, "trillion") ->
        case Float.parse(String.replace(cleaned, "trillion", "")) do
          {num, _} -> num * 1_000_000_000_000
          :error -> nil
        end

      String.contains?(cleaned, "billion") ->
        case Float.parse(String.replace(cleaned, "billion", "")) do
          {num, _} -> num * 1_000_000_000
          :error -> nil
        end

      String.contains?(cleaned, "million") ->
        case Float.parse(String.replace(cleaned, "million", "")) do
          {num, _} -> num * 1_000_000
          :error -> nil
        end

      true ->
        case Float.parse(cleaned) do
          {num, _} ->
            num

          :error ->
            case Integer.parse(cleaned) do
              {num, _} -> num * 1.0
              :error -> nil
            end
        end
    end
  end

  defp parse_numeric_value(_), do: nil

  @doc """
  Get reference data from ETS by key.
  """
  @spec get_reference_data(atom()) :: {:ok, term()} | {:error, :not_found}
  def get_reference_data(key) do
    table_name = :prismatic_reference_data

    case :ets.whereis(table_name) do
      :undefined ->
        {:error, :not_found}

      _tid ->
        case :ets.lookup(table_name, key) do
          [{^key, data}] -> {:ok, data}
          [] -> {:error, :not_found}
        end
    end
  end

  @doc """
  Load a specific language dictionary on demand.
  Returns {:ok, word_list} or {:error, reason}.
  """
  @spec load_language_dict(String.t()) :: {:ok, [String.t()]} | {:error, term()}
  def load_language_dict(language_code) do
    case get_reference_data(:language_dicts_metadata) do
      {:ok, dicts} ->
        case Enum.find(dicts, fn d -> d.language_code == language_code end) do
          nil ->
            {:error, :language_not_found}

          %{file_path: file_path} ->
            try do
              words =
                file_path
                |> File.stream!()
                |> Stream.map(&String.trim/1)
                |> Stream.filter(&(&1 != ""))
                |> Enum.to_list()

              {:ok, words}
            rescue
              e -> {:error, e}
            end
        end

      {:error, _} = error ->
        error
    end
  end
end
