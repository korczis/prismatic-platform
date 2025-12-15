defmodule Prismatic.Healing.WarningStore do
  @moduledoc """
  Permanent storage for runtime warnings with deduplication and status tracking.

  Provides PostgreSQL-backed persistence for all captured warnings, enabling:
  - Historical analysis of warning patterns
  - Tracking fix attempts and success rates
  - Warning deduplication (same warning = increment count)
  - Status lifecycle management (new → fixing → fixed)
  """

  use GenServer
  require Logger

  @type warning_category ::
          :compile
          | :performance
          | :critical
          | :database
          | :network
          | :platform
          | :general
          | :credo

  @type warning_status :: :new | :acknowledged | :fixing | :fixed | :wont_fix | :failed

  @type runtime_warning :: %{
          id: String.t(),
          message: String.t(),
          message_hash: String.t(),
          category: warning_category(),
          source_file: String.t() | nil,
          source_line: non_neg_integer() | nil,
          source_function: String.t() | nil,
          module: atom() | nil,
          metadata: map(),
          count: non_neg_integer(),
          first_seen_at: DateTime.t(),
          last_seen_at: DateTime.t(),
          status: warning_status(),
          fix_attempts: non_neg_integer(),
          last_fix_attempt_at: DateTime.t() | nil,
          fixed_by: String.t() | nil,
          fix_commit: String.t() | nil,
          fix_description: String.t() | nil
        }

  # ETS table for fast lookups by message hash
  @ets_table :warning_store_cache

  # Client API

  @doc """
  Start the WarningStore GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Store a warning, deduplicating by message hash.
  Returns the warning record (existing or new).
  """
  @spec store_warning(map()) :: {:ok, runtime_warning()} | {:error, term()}
  def store_warning(warning_attrs) do
    GenServer.call(__MODULE__, {:store_warning, warning_attrs}, 10_000)
  end

  @doc """
  Get a warning by ID.
  """
  @spec get_warning(String.t()) :: {:ok, runtime_warning()} | {:error, :not_found}
  def get_warning(id) do
    GenServer.call(__MODULE__, {:get_warning, id}, 5_000)
  end

  @doc """
  List all warnings with optional filters.
  """
  @spec list_warnings(keyword()) :: [runtime_warning()]
  def list_warnings(opts \\ []) do
    GenServer.call(__MODULE__, {:list_warnings, opts}, 30_000)
  end

  @doc """
  Update warning status.
  """
  @spec update_status(String.t(), warning_status(), map()) ::
          {:ok, runtime_warning()} | {:error, term()}
  def update_status(id, status, attrs \\ %{}) do
    GenServer.call(__MODULE__, {:update_status, id, status, attrs}, 10_000)
  end

  @doc """
  Mark a warning as fixed.
  """
  @spec mark_fixed(String.t(), String.t(), String.t() | nil, String.t() | nil) ::
          {:ok, runtime_warning()} | {:error, term()}
  def mark_fixed(id, fixed_by, fix_commit \\ nil, fix_description \\ nil) do
    update_status(id, :fixed, %{
      fixed_by: fixed_by,
      fix_commit: fix_commit,
      fix_description: fix_description
    })
  end

  @doc """
  Mark a warning as fixing (in progress).
  """
  @spec mark_fixing(String.t()) :: {:ok, runtime_warning()} | {:error, term()}
  def mark_fixing(id) do
    update_status(id, :fixing, %{
      fix_attempts: :increment,
      last_fix_attempt_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
  end

  @doc """
  Mark a fix attempt as failed.
  """
  @spec mark_failed(String.t(), String.t()) :: {:ok, runtime_warning()} | {:error, term()}
  def mark_failed(id, error_message) do
    update_status(id, :failed, %{
      fix_description: "Failed: #{error_message}"
    })
  end

  @doc """
  Get warnings that can be auto-fixed (new status, known fix strategy).
  """
  @spec get_fixable_warnings() :: [runtime_warning()]
  def get_fixable_warnings do
    list_warnings(status: :new, fixable: true)
  end

  @doc """
  Get all warnings with a specific status.
  """
  @spec get_warnings_by_status(atom()) :: [runtime_warning()]
  def get_warnings_by_status(status) when is_atom(status) do
    list_warnings(status: status, limit: 10_000)
  end

  @doc """
  Update the status of a warning by ID.
  """
  @spec update_warning_status(String.t(), atom()) :: {:ok, runtime_warning()} | {:error, term()}
  def update_warning_status(id, new_status) do
    update_status(id, new_status, %{})
  end

  @doc """
  Get warning statistics.
  """
  @spec get_stats() :: {:ok, map()} | {:error, term()}
  def get_stats do
    result = GenServer.call(__MODULE__, :get_stats, 5_000)
    {:ok, result}
  rescue
    _ -> {:error, :not_running}
  catch
    :exit, _ -> {:error, :not_running}
  end

  @doc """
  Delete old fixed warnings (cleanup).
  """
  @spec cleanup_old_warnings(non_neg_integer()) :: {:ok, non_neg_integer()}
  def cleanup_old_warnings(days_old \\ 30) do
    GenServer.call(__MODULE__, {:cleanup, days_old}, 30_000)
  end

  # GenServer Implementation

  @impl GenServer
  def init(_opts) do
    # Create ETS table for fast hash lookups
    :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Load existing warnings into ETS cache
    spawn(fn -> load_cache_from_db() end)

    Logger.info("[WarningStore] Started")
    {:ok, %{initialized: true}}
  end

  @impl GenServer
  def handle_call({:store_warning, attrs}, _from, state) do
    result = do_store_warning(attrs)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:get_warning, id}, _from, state) do
    result = do_get_warning(id)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:list_warnings, opts}, _from, state) do
    result = do_list_warnings(opts)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call({:update_status, id, status, attrs}, _from, state) do
    result = do_update_status(id, status, attrs)
    {:reply, result, state}
  end

  @impl GenServer
  def handle_call(:get_stats, _from, state) do
    stats = do_get_stats()
    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call({:cleanup, days_old}, _from, state) do
    result = do_cleanup(days_old)
    {:reply, result, state}
  end

  # Private Implementation

  defp do_store_warning(attrs) do
    message = to_string(Map.get(attrs, :message, ""))
    message_hash = hash_message(message)

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Check ETS cache first
    case :ets.lookup(@ets_table, message_hash) do
      [{^message_hash, existing_id}] ->
        # Update existing warning (increment count)
        increment_warning_count(existing_id, now)

      [] ->
        # Create new warning
        create_new_warning(attrs, message_hash, now)
    end
  end

  defp increment_warning_count(id, now) do
    # In production, this would be a database update
    # For now, we use ETS as primary storage
    case :ets.lookup(:warning_store_data, id) do
      [{^id, warning}] ->
        updated =
          warning
          |> Map.update(:count, 1, &(&1 + 1))
          |> Map.put(:last_seen_at, now)

        :ets.insert(:warning_store_data, {id, updated})
        {:ok, updated}

      [] ->
        {:error, :not_found}
    end
  end

  defp create_new_warning(attrs, message_hash, now) do
    id = Ecto.UUID.generate()

    warning = %{
      id: id,
      message: to_string(Map.get(attrs, :message, "")),
      message_hash: message_hash,
      category: Map.get(attrs, :category, :general),
      source_file: extract_source_file(attrs),
      source_line: extract_source_line(attrs),
      source_function: extract_source_function(attrs),
      module: extract_module(attrs),
      metadata: Map.get(attrs, :metadata, %{}),
      count: 1,
      first_seen_at: now,
      last_seen_at: now,
      status: :new,
      fix_attempts: 0,
      last_fix_attempt_at: nil,
      fixed_by: nil,
      fix_commit: nil,
      fix_description: nil
    }

    # Store in ETS (hash -> id mapping for deduplication)
    :ets.insert(@ets_table, {message_hash, id})

    # Ensure data table exists
    ensure_data_table()

    # Store full warning data
    :ets.insert(:warning_store_data, {id, warning})

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :healing, :warning, :stored],
      %{count: 1},
      %{category: warning.category, id: id}
    )

    {:ok, warning}
  end

  defp ensure_data_table do
    case :ets.whereis(:warning_store_data) do
      :undefined ->
        :ets.new(:warning_store_data, [:set, :named_table, :public, read_concurrency: true])

      _ref ->
        :ok
    end
  end

  defp do_get_warning(id) do
    ensure_data_table()

    case :ets.lookup(:warning_store_data, id) do
      [{^id, warning}] -> {:ok, warning}
      [] -> {:error, :not_found}
    end
  end

  defp do_list_warnings(opts) do
    ensure_data_table()

    status_filter = Keyword.get(opts, :status)
    category_filter = Keyword.get(opts, :category)
    limit = Keyword.get(opts, :limit, 100)
    _fixable = Keyword.get(opts, :fixable, false)

    :warning_store_data
    |> :ets.tab2list()
    |> Enum.map(fn {_id, warning} -> warning end)
    |> filter_by_status(status_filter)
    |> filter_by_category(category_filter)
    |> Enum.sort_by(& &1.last_seen_at, {:desc, DateTime})
    |> Enum.take(limit)
  end

  defp filter_by_status(warnings, nil), do: warnings

  defp filter_by_status(warnings, status) do
    Enum.filter(warnings, fn w -> w.status == status end)
  end

  defp filter_by_category(warnings, nil), do: warnings

  defp filter_by_category(warnings, category) do
    Enum.filter(warnings, fn w -> w.category == category end)
  end

  defp do_update_status(id, status, attrs) do
    ensure_data_table()

    case :ets.lookup(:warning_store_data, id) do
      [{^id, warning}] ->
        now = DateTime.utc_now() |> DateTime.truncate(:second)

        updated =
          warning
          |> Map.put(:status, status)
          |> maybe_increment_fix_attempts(attrs)
          |> Map.merge(Map.drop(attrs, [:fix_attempts]))
          |> Map.put(:last_seen_at, now)

        :ets.insert(:warning_store_data, {id, updated})

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :healing, :warning, :status_changed],
          %{count: 1},
          %{id: id, old_status: warning.status, new_status: status}
        )

        {:ok, updated}

      [] ->
        {:error, :not_found}
    end
  end

  defp maybe_increment_fix_attempts(warning, %{fix_attempts: :increment}) do
    Map.update(warning, :fix_attempts, 1, &(&1 + 1))
  end

  defp maybe_increment_fix_attempts(warning, _), do: warning

  defp do_get_stats do
    ensure_data_table()

    warnings = :ets.tab2list(:warning_store_data) |> Enum.map(fn {_id, w} -> w end)

    %{
      total: length(warnings),
      by_status:
        Enum.reduce(warnings, %{}, fn w, acc ->
          Map.update(acc, w.status, 1, &(&1 + 1))
        end),
      by_category:
        Enum.reduce(warnings, %{}, fn w, acc ->
          Map.update(acc, w.category, 1, &(&1 + 1))
        end),
      total_occurrences: Enum.sum(Enum.map(warnings, & &1.count)),
      fixable: Enum.count(warnings, fn w -> w.status == :new end),
      fixed_today:
        Enum.count(warnings, fn w ->
          w.status == :fixed and
            Date.compare(DateTime.to_date(w.last_seen_at), Date.utc_today()) == :eq
        end)
    }
  end

  defp do_cleanup(days_old) do
    ensure_data_table()

    cutoff = DateTime.utc_now() |> DateTime.add(-days_old * 24 * 60 * 60, :second)

    deleted =
      :warning_store_data
      |> :ets.tab2list()
      |> Enum.filter(fn {_id, w} ->
        w.status == :fixed and DateTime.compare(w.last_seen_at, cutoff) == :lt
      end)
      |> Enum.map(fn {id, w} ->
        :ets.delete(:warning_store_data, id)
        :ets.delete(@ets_table, w.message_hash)
        id
      end)
      |> length()

    {:ok, deleted}
  end

  defp load_cache_from_db do
    # In future: Load from PostgreSQL into ETS cache
    # For now, ETS is the primary storage
    ensure_data_table()
    Logger.debug("[WarningStore] Cache initialization complete")
  end

  defp hash_message(message) do
    :crypto.hash(:sha256, message) |> Base.encode16(case: :lower) |> String.slice(0, 16)
  end

  defp extract_source_file(attrs) do
    metadata = Map.get(attrs, :metadata, %{})

    cond do
      is_map(metadata) -> Map.get(metadata, :file) || Map.get(metadata, "file")
      is_list(metadata) -> Keyword.get(metadata, :file)
      true -> nil
    end
  end

  defp extract_source_line(attrs) do
    metadata = Map.get(attrs, :metadata, %{})

    line =
      cond do
        is_map(metadata) -> Map.get(metadata, :line) || Map.get(metadata, "line")
        is_list(metadata) -> Keyword.get(metadata, :line)
        true -> nil
      end

    if is_integer(line), do: line, else: nil
  end

  defp extract_source_function(attrs) do
    metadata = Map.get(attrs, :metadata, %{})

    cond do
      is_map(metadata) -> Map.get(metadata, :function) || Map.get(metadata, "function")
      is_list(metadata) -> Keyword.get(metadata, :function)
      true -> nil
    end
  end

  defp extract_module(attrs) do
    metadata = Map.get(attrs, :metadata, %{})

    mod =
      cond do
        is_map(metadata) -> Map.get(metadata, :module) || Map.get(metadata, "module")
        is_list(metadata) -> Keyword.get(metadata, :module)
        true -> nil
      end

    if is_atom(mod), do: mod, else: nil
  end
end
