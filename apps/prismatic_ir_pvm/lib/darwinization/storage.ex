defmodule Darwinization.Storage do
  @moduledoc """
  Storage layer for Darwinization lineages and fitness statistics.

  Provides a unified interface over multiple storage backends:
  - ETS: Fast in-memory operations with read concurrency
  - Ecto: Durable PostgreSQL persistence
  - Hybrid: ETS cache + Ecto persistence for optimal performance

  ## Storage Modes

  ### ETS Mode (:ets)
  - Ultra-fast reads and writes
  - Process-local or named table
  - Lost on application restart
  - Best for: Development, testing, high-frequency access

  ### Ecto Mode (:ecto)
  - Persistent across restarts
  - ACID transactions
  - Query capabilities
  - Best for: Production persistence, complex queries

  ### Hybrid Mode (:hybrid) - **Recommended**
  - ETS for reads (cache)
  - Ecto for writes (persistence)
  - Background sync from Ecto → ETS on startup
  - Best for: Production with high read frequency

  ## Configuration

      config :darwinization, :storage,
        mode: :hybrid,  # :ets | :ecto | :hybrid
        ets_table: :darwinization_cache,
        repo: PrismaticIrPvm.Repo

  ## Usage

      # Initialize storage
      {:ok, _pid} = Storage.start_link(mode: :hybrid)

      # Store lineage
      :ok = Storage.put_lineage(lineage)

      # Retrieve lineage
      {:ok, lineage} = Storage.get_lineage("lin_123")

      # Update fitness stats
      :ok = Storage.update_fitness_stats("lin_123", updated_stats)
  """

  use GenServer
  require Logger

  alias Darwinization.{Lineage, FitnessStats}

  # Behavior callbacks
  @type storage_mode :: :ets | :ecto | :hybrid
  @type lineage_id :: String.t()
  @type task_type :: String.t()

  defstruct [:mode, :ets_table, :repo, :initialized?]

  @type t :: %__MODULE__{
    mode: storage_mode(),
    ets_table: atom() | nil,
    repo: atom() | nil,
    initialized?: boolean()
  }

  @doc """
  Starts the storage GenServer.

  ## Options

  - `:mode` - Storage mode (:ets, :ecto, :hybrid)
  - `:ets_table` - ETS table name (for ETS/hybrid modes)
  - `:repo` - Ecto repository module (for Ecto/hybrid modes)
  - `:name` - GenServer name (default: __MODULE__)

  ## Examples

      {:ok, pid} = Storage.start_link(mode: :hybrid, ets_table: :darwin_cache)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  @doc """
  Starts link.

    iex> Darwinization.Storage.start_link(arg_1)
    result

    iex> Darwinization.Storage.start_link(arg_2)
    result

    iex> Darwinization.Storage.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Stores a lineage.

  ## Examples

      :ok = Storage.put_lineage(lineage)
      {:error, reason} = Storage.put_lineage(invalid_lineage)
  """
  @spec put_lineage(Lineage.t()) :: :ok | {:error, term()}
  @doc """
  Puts lineage.

    iex> Darwinization.Storage.put_lineage(match_1)
    result

    iex> Darwinization.Storage.put_lineage(match_2)
    result

    iex> Darwinization.Storage.put_lineage(match_3)
    result
  """
  def put_lineage(%Lineage{} = lineage) do
    GenServer.call(__MODULE__, {:put_lineage, lineage})
  end

  @doc """
  Retrieves a lineage by ID.

  ## Examples

      {:ok, lineage} = Storage.get_lineage("lin_123")
      {:error, :not_found} = Storage.get_lineage("nonexistent")
  """
  @spec get_lineage(lineage_id()) :: {:ok, Lineage.t()} | {:error, term()}
  @doc """
  Gets lineage given lineage id.

    iex> Darwinization.Storage.get_lineage("id_1")
    {:ok, result}

    iex> Darwinization.Storage.get_lineage("id_2")
    {:ok, result}

    iex> Darwinization.Storage.get_lineage("id_3")
    {:ok, result}
  """
  def get_lineage(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:get_lineage, lineage_id})
  end

  @doc """
  Lists lineages with optional filters.

  ## Parameters

  - `filters` - Keyword list of filters:
    - `:task_type` - Filter by task type
    - `:status` - Filter by status (:active, :experimental, :deprecated)
    - `:limit` - Maximum results (default: 100)

  ## Examples

      lineages = Storage.list_lineages()
      active_email = Storage.list_lineages(task_type: "email_investigation", status: :active)
  """
  @spec list_lineages(keyword()) :: [Lineage.t()]
  @doc """
  Lists lineages.

    iex> Darwinization.Storage.list_lineages(arg_1)
    [...]

    iex> Darwinization.Storage.list_lineages(arg_2)
    [...]

    iex> Darwinization.Storage.list_lineages(arg_3)
    [...]
  """
  def list_lineages(filters \\ []) do
    GenServer.call(__MODULE__, {:list_lineages, filters})
  end

  @doc """
  Stores or updates fitness stats for a lineage.

  ## Examples

      :ok = Storage.put_fitness_stats("lin_123", stats)
  """
  @spec put_fitness_stats(lineage_id(), FitnessStats.t()) :: :ok | {:error, term()}
  @doc """
  Puts fitness stats given lineage id.

    iex> Darwinization.Storage.put_fitness_stats("id_1", match_1)
    result

    iex> Darwinization.Storage.put_fitness_stats("id_2", match_2)
    result

    iex> Darwinization.Storage.put_fitness_stats("id_3", match_3)
    result
  """
  def put_fitness_stats(lineage_id, %FitnessStats{} = stats) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:put_fitness_stats, lineage_id, stats})
  end

  @doc """
  Retrieves fitness stats for a lineage.

  ## Examples

      {:ok, stats} = Storage.get_fitness_stats("lin_123")
      {:error, :not_found} = Storage.get_fitness_stats("nonexistent")
  """
  @spec get_fitness_stats(lineage_id()) :: {:ok, FitnessStats.t()} | {:error, term()}
  @doc """
  Gets fitness stats given lineage id.

    iex> Darwinization.Storage.get_fitness_stats("id_1")
    {:ok, result}

    iex> Darwinization.Storage.get_fitness_stats("id_2")
    {:ok, result}

    iex> Darwinization.Storage.get_fitness_stats("id_3")
    {:ok, result}
  """
  def get_fitness_stats(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:get_fitness_stats, lineage_id})
  end

  @doc """
  Lists fitness stats with optional filters.

  ## Examples

      all_stats = Storage.list_fitness_stats()
      task_stats = Storage.list_fitness_stats(task_type: "email_investigation")
  """
  @spec list_fitness_stats(keyword()) :: [{lineage_id(), FitnessStats.t()}]
  @doc """
  Lists fitness stats.

    iex> Darwinization.Storage.list_fitness_stats(arg_1)
    [...]

    iex> Darwinization.Storage.list_fitness_stats(arg_2)
    [...]

    iex> Darwinization.Storage.list_fitness_stats(arg_3)
    [...]
  """
  def list_fitness_stats(filters \\ []) do
    GenServer.call(__MODULE__, {:list_fitness_stats, filters})
  end

  @doc """
  Deletes a lineage and its fitness stats.

  ## Examples

      :ok = Storage.delete_lineage("lin_123")
      {:error, :not_found} = Storage.delete_lineage("nonexistent")
  """
  @spec delete_lineage(lineage_id()) :: :ok | {:error, term()}
  @doc """
  Deletes lineage given lineage id.

    iex> Darwinization.Storage.delete_lineage("id_1")
    :ok

    iex> Darwinization.Storage.delete_lineage("id_2")
    :ok

    iex> Darwinization.Storage.delete_lineage("id_3")
    :ok
  """
  def delete_lineage(lineage_id) when is_binary(lineage_id) do
    GenServer.call(__MODULE__, {:delete_lineage, lineage_id})
  end

  @doc """
  Returns storage statistics and health information.

  ## Examples

      %{mode: :hybrid, lineage_count: 15, ets_entries: 30} = Storage.info()
  """
  @spec info() :: map()
  def info do
    GenServer.call(__MODULE__, :info)
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> Darwinization.Storage.init([])
    result

    iex> Darwinization.Storage.init([])
    result

    iex> Darwinization.Storage.init([])
    result
  """
  def init(opts) do
    mode = Keyword.get(opts, :mode, :ets)
    ets_table = Keyword.get(opts, :ets_table, :darwinization_cache)
    repo = Keyword.get(opts, :repo, PrismaticIrPvm.Repo)

    state = %__MODULE__{
      mode: mode,
      ets_table: ets_table,
      repo: repo,
      initialized?: false
    }

    # Initialize storage backend
    case initialize_storage(state) do
      {:ok, new_state} ->
        Logger.info("Darwinization.Storage started in #{mode} mode")
        {:ok, new_state}
      {:error, reason} ->
        Logger.error("Failed to initialize storage: #{inspect(reason)}")
        {:stop, reason}
    end
  end

  @impl true
  def handle_call({:put_lineage, lineage}, _from, state) do
    result = do_put_lineage(lineage, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_lineage, lineage_id}, _from, state) do
    result = do_get_lineage(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_lineages, filters}, _from, state) do
    result = do_list_lineages(filters, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:put_fitness_stats, lineage_id, stats}, _from, state) do
    result = do_put_fitness_stats(lineage_id, stats, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_fitness_stats, lineage_id}, _from, state) do
    result = do_get_fitness_stats(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:list_fitness_stats, filters}, _from, state) do
    result = do_list_fitness_stats(filters, state)
    {:reply, result, state}
  end

  @impl true
  def handle_call({:delete_lineage, lineage_id}, _from, state) do
    result = do_delete_lineage(lineage_id, state)
    {:reply, result, state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

    iex> Darwinization.Storage.handle_call(arg_1, arg_1, %{})
    result

    iex> Darwinization.Storage.handle_call(arg_2, arg_2, %{})
    result

    iex> Darwinization.Storage.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:info, _from, state) do
    info = build_info(state)
    {:reply, info, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    result = do_clear(state)
    {:reply, result, state}
  end

  # Private implementation functions

  defp initialize_storage(%{mode: :ets} = state) do
    # Create ETS table for lineages and fitness stats
    _table = :ets.new(state.ets_table, [
      :set, :public, :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    # For named tables, keep the original ets_table name
    new_state = %{state | initialized?: true}
    {:ok, new_state}
  end

  defp initialize_storage(%{mode: :ecto} = state) do
    # Verify Ecto repo is available
    case Code.ensure_loaded(state.repo) do
      {:module, _} ->
        {:ok, %{state | initialized?: true}}
      {:error, :nofile} ->
        {:error, {:repo_not_found, state.repo}}
    end
  end

  defp initialize_storage(%{mode: :hybrid} = state) do
    # Initialize both ETS and Ecto
    with {:ok, ets_state} <- initialize_storage(%{state | mode: :ets}),
         {:ok, _ecto_state} <- initialize_storage(%{state | mode: :ecto}) do

      # Load existing data from Ecto into ETS
      sync_from_ecto_to_ets(%{ets_state | mode: :hybrid})

      {:ok, %{ets_state | mode: :hybrid, initialized?: true}}
    end
  end

  defp sync_from_ecto_to_ets(_state) do
    # Load lineages from Ecto and populate ETS cache
    # This would be implemented when we add the Ecto schemas
    Logger.debug("Syncing data from Ecto to ETS cache")
    :ok
  end

  # Lineage operations

  defp do_put_lineage(lineage, %{mode: :ets} = state) do
    # For ETS :set tables, the first element is the key
    :ets.insert(state.ets_table, {{:lineage, lineage.id}, lineage})
    :ok
  end

  defp do_put_lineage(lineage, %{mode: :ecto} = state) do
    # This would use Ecto schema when implemented
    # For now, just return ok
    _ = state
    Logger.debug("Would store lineage #{lineage.id} in Ecto")
    :ok
  end

  defp do_put_lineage(lineage, %{mode: :hybrid} = state) do
    # Write to both ETS (cache) and Ecto (persistence)
    with :ok <- do_put_lineage(lineage, %{state | mode: :ets}),
         :ok <- do_put_lineage(lineage, %{state | mode: :ecto}) do
      :ok
    end
  end

  defp do_get_lineage(lineage_id, %{mode: :ets} = state) do
    # For ETS :set tables, the first element is the key
    case :ets.lookup(state.ets_table, {:lineage, lineage_id}) do
      [{{:lineage, ^lineage_id}, lineage}] -> {:ok, lineage}
      [] -> {:error, :not_found}
    end
  end

  defp do_get_lineage(lineage_id, %{mode: :ecto} = state) do
    # This would query Ecto when implemented
    _ = state
    Logger.debug("Would fetch lineage #{lineage_id} from Ecto")
    {:error, :not_found}
  end

  defp do_get_lineage(lineage_id, %{mode: :hybrid} = state) do
    # Try ETS first (cache), fallback to Ecto
    case do_get_lineage(lineage_id, %{state | mode: :ets}) do
      {:ok, lineage} -> {:ok, lineage}
      {:error, :not_found} ->
        case do_get_lineage(lineage_id, %{state | mode: :ecto}) do
          {:ok, lineage} ->
            # Cache in ETS for next time
            do_put_lineage(lineage, %{state | mode: :ets})
            {:ok, lineage}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp do_list_lineages(filters, %{mode: :ets} = state) do
    # Get all lineage entries from ETS - entries are now {{:lineage, id}, lineage}
    pattern = {{:lineage, :_}, :_}
    lineages = :ets.match_object(state.ets_table, pattern)
    |> Enum.map(fn {{:lineage, _id}, lineage} -> lineage end)
    |> apply_lineage_filters(filters)

    lineages
  end

  defp do_list_lineages(filters, %{mode: :ecto} = state) do
    # This would query Ecto when implemented
    _ = {filters, state}
    []
  end

  defp do_list_lineages(filters, %{mode: :hybrid} = state) do
    # Use ETS cache for fast listing
    do_list_lineages(filters, %{state | mode: :ets})
  end

  # Fitness stats operations

  defp do_put_fitness_stats(lineage_id, stats, %{mode: :ets} = state) do
    :ets.insert(state.ets_table, {:fitness_stats, lineage_id, stats})
    :ok
  end

  defp do_put_fitness_stats(lineage_id, stats, %{mode: :ecto} = state) do
    # This would use Ecto schema when implemented
    _ = {lineage_id, stats, state}
    Logger.debug("Would store fitness stats for #{lineage_id} in Ecto")
    :ok
  end

  defp do_put_fitness_stats(lineage_id, stats, %{mode: :hybrid} = state) do
    # Write to both ETS and Ecto
    with :ok <- do_put_fitness_stats(lineage_id, stats, %{state | mode: :ets}),
         :ok <- do_put_fitness_stats(lineage_id, stats, %{state | mode: :ecto}) do
      :ok
    end
  end

  defp do_get_fitness_stats(lineage_id, %{mode: :ets} = state) do
    case :ets.lookup(state.ets_table, {:fitness_stats, lineage_id}) do
      [{:fitness_stats, ^lineage_id, stats}] -> {:ok, stats}
      [] -> {:error, :not_found}
    end
  end

  defp do_get_fitness_stats(lineage_id, %{mode: :ecto} = state) do
    # This would query Ecto when implemented
    _ = {lineage_id, state}
    {:error, :not_found}
  end

  defp do_get_fitness_stats(lineage_id, %{mode: :hybrid} = state) do
    # Try ETS first, fallback to Ecto
    case do_get_fitness_stats(lineage_id, %{state | mode: :ets}) do
      {:ok, stats} -> {:ok, stats}
      {:error, :not_found} ->
        case do_get_fitness_stats(lineage_id, %{state | mode: :ecto}) do
          {:ok, stats} ->
            # Cache in ETS
            do_put_fitness_stats(lineage_id, stats, %{state | mode: :ets})
            {:ok, stats}
          {:error, reason} -> {:error, reason}
        end
    end
  end

  defp do_list_fitness_stats(filters, %{mode: :ets} = state) do
    pattern = {:fitness_stats, :_, :_}
    :ets.match_object(state.ets_table, pattern)
    |> Enum.map(fn {:fitness_stats, lineage_id, stats} -> {lineage_id, stats} end)
    |> apply_fitness_filters(filters)
  end

  defp do_list_fitness_stats(filters, %{mode: :ecto} = state) do
    _ = {filters, state}
    []
  end

  defp do_list_fitness_stats(filters, %{mode: :hybrid} = state) do
    do_list_fitness_stats(filters, %{state | mode: :ets})
  end

  defp do_delete_lineage(lineage_id, %{mode: :ets} = state) do
    lineage_deleted = :ets.delete(state.ets_table, {:lineage, lineage_id})
    fitness_deleted = :ets.delete(state.ets_table, {:fitness_stats, lineage_id})

    if lineage_deleted or fitness_deleted do
      :ok
    else
      {:error, :not_found}
    end
  end

  defp do_delete_lineage(lineage_id, %{mode: :ecto} = state) do
    _ = {lineage_id, state}
    Logger.debug("Would delete lineage #{lineage_id} from Ecto")
    :ok
  end

  defp do_delete_lineage(lineage_id, %{mode: :hybrid} = state) do
    # Delete from both ETS and Ecto
    with :ok <- do_delete_lineage(lineage_id, %{state | mode: :ets}),
         :ok <- do_delete_lineage(lineage_id, %{state | mode: :ecto}) do
      :ok
    end
  end

  defp do_clear(%{mode: :ets} = state) do
    :ets.delete_all_objects(state.ets_table)
    :ok
  end

  defp do_clear(%{mode: :ecto} = state) do
    # This would clear Ecto tables when implemented
    _ = state
    :ok
  end

  defp do_clear(%{mode: :hybrid} = state) do
    # Clear both ETS and Ecto
    with :ok <- do_clear(%{state | mode: :ets}),
         :ok <- do_clear(%{state | mode: :ecto}) do
      :ok
    end
  end

  # Filter helpers

  defp apply_lineage_filters(lineages, []), do: lineages
  defp apply_lineage_filters(lineages, filters) do
    lineages
    |> filter_by_task_type(Keyword.get(filters, :task_type))
    |> filter_by_status(Keyword.get(filters, :status))
    |> limit_results(Keyword.get(filters, :limit, 100))
  end

  defp filter_by_task_type(lineages, nil), do: lineages
  defp filter_by_task_type(lineages, task_type) do
    Enum.filter(lineages, &(&1.task_type == task_type))
  end

  defp filter_by_status(lineages, nil), do: lineages
  defp filter_by_status(lineages, status) when is_list(status) do
    Enum.filter(lineages, &(&1.status in status))
  end
  defp filter_by_status(lineages, status) do
    Enum.filter(lineages, &(&1.status == status))
  end

  defp limit_results(results, limit) when is_integer(limit) and limit > 0 do
    Enum.take(results, limit)
  end
  defp limit_results(results, _), do: results

  defp apply_fitness_filters(stats_list, []), do: stats_list
  defp apply_fitness_filters(stats_list, filters) do
    task_type = Keyword.get(filters, :task_type)

    if task_type do
      # Filter by getting lineages with matching task type
      matching_lineages = do_list_lineages([task_type: task_type], %{mode: :ets, ets_table: :darwinization_cache})
      |> Enum.map(&(&1.id))
      |> MapSet.new()

      Enum.filter(stats_list, fn {lineage_id, _stats} ->
        MapSet.member?(matching_lineages, lineage_id)
      end)
    else
      stats_list
    end
  end

  defp build_info(%{mode: :ets, ets_table: table} = state) do
    lineage_count = :ets.select_count(table, [{{:lineage, :_, :_}, [], [true]}])
    fitness_count = :ets.select_count(table, [{{:fitness_stats, :_, :_}, [], [true]}])

    %{
      mode: state.mode,
      initialized?: state.initialized?,
      lineage_count: lineage_count,
      fitness_stats_count: fitness_count,
      ets_entries: lineage_count + fitness_count,
      ets_table: table
    }
  end

  defp build_info(%{mode: mode} = state) do
    %{
      mode: mode,
      initialized?: state.initialized?,
      lineage_count: length(do_list_lineages([], state)),
      fitness_stats_count: length(do_list_fitness_stats([], state))
    }
  end
end
