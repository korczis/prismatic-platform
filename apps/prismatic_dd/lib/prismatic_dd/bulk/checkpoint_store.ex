defmodule PrismaticDd.Bulk.CheckpointStore do
  @moduledoc """
  GenServer managing bulk DD operation checkpoints.

  Tracks per-entity processing status across named groups (e.g., :forbes, :parliament)
  enabling resumable bulk investigations. Uses ETS for fast in-memory lookups with
  JSON file persistence for durability across restarts.

  ## Storage

  - **ETS table** `:prismatic_dd_bulk_checkpoints` for O(1) lookups
  - **JSON files** at `priv/dd_bulk/checkpoints/<group>.json` for persistence

  ## Status Lifecycle

      :pending --> :loaded --> :investigated --> :scored
                      |              |              |
                      +-> :failed    +-> :failed    +-> :failed

  ## Usage

      # Get status of an entity
      {:ok, :pending} = CheckpointStore.get_status(:forbes, "entity_123")

      # Update status
      :ok = CheckpointStore.set_status(:forbes, "entity_123", :loaded)

      # Batch update
      :ok = CheckpointStore.batch_set_status(:forbes, [
        {"entity_1", :loaded},
        {"entity_2", :investigated}
      ])

      # Get group summary
      {:ok, %{pending: 5, loaded: 3, ...}} = CheckpointStore.group_summary(:forbes)
  """

  use GenServer

  require Logger

  @ets_table :prismatic_dd_bulk_checkpoints

  @valid_statuses [:pending, :loaded, :investigated, :scored, :failed]

  @valid_groups [
    :forbes,
    :parliament,
    :senate,
    :local_gov,
    :top_firms,
    :sanctions,
    :pep,
    :ares_sweep,
    :isir,
    :court_parties
  ]

  @type entity_status :: :pending | :loaded | :investigated | :scored | :failed
  @type group_name ::
          :forbes
          | :parliament
          | :senate
          | :local_gov
          | :top_firms
          | :sanctions
          | :pep
          | :ares_sweep
          | :isir
          | :court_parties

  @type group_summary :: %{
          pending: non_neg_integer(),
          loaded: non_neg_integer(),
          investigated: non_neg_integer(),
          scored: non_neg_integer(),
          failed: non_neg_integer(),
          total: non_neg_integer()
        }

  # -- Client API --

  @doc """
  Starts the checkpoint store GenServer.

  Initializes the ETS table and loads all persisted checkpoints from disk.

  ## Options

  - `:name` - Process name (default: `#{inspect(__MODULE__)}`)
  - `:checkpoint_dir` - Override checkpoint directory path
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets the current status of an entity within a group.

  Returns `{:ok, status}` if the entity exists in the group,
  or `{:error, :not_found}` if no checkpoint exists for this entity.
  """
  @spec get_status(group_name(), String.t()) :: {:ok, entity_status()} | {:error, :not_found}
  def get_status(group, entity_id) when is_atom(group) and is_binary(entity_id) do
    case :ets.lookup(@ets_table, {group, entity_id}) do
      [{{^group, ^entity_id}, status, _updated_at}] -> {:ok, status}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Sets the status of an entity within a group.

  Validates the group and status, updates the ETS table, and persists the
  entire group to disk asynchronously.
  """
  @spec set_status(group_name(), String.t(), entity_status()) ::
          :ok | {:error, :invalid_group | :invalid_status}
  def set_status(group, entity_id, status)
      when is_atom(group) and is_binary(entity_id) and is_atom(status) do
    with :ok <- validate_group(group),
         :ok <- validate_status(status) do
      GenServer.call(__MODULE__, {:set_status, group, entity_id, status})
    end
  end

  @doc """
  Batch updates multiple entity statuses within a single group.

  All updates are applied atomically within a single GenServer call,
  followed by a single disk persistence operation.
  """
  @spec batch_set_status(group_name(), [{String.t(), entity_status()}]) ::
          :ok | {:error, :invalid_group | :invalid_status}
  def batch_set_status(group, entity_status_pairs)
      when is_atom(group) and is_list(entity_status_pairs) do
    with :ok <- validate_group(group),
         :ok <- validate_status_pairs(entity_status_pairs) do
      GenServer.call(__MODULE__, {:batch_set_status, group, entity_status_pairs})
    end
  end

  @doc """
  Returns a summary of entity statuses for a group.

  Returns counts for each status plus the total number of entities.
  """
  @spec group_summary(group_name()) :: {:ok, group_summary()} | {:error, :invalid_group}
  def group_summary(group) when is_atom(group) do
    with :ok <- validate_group(group) do
      summary = build_group_summary(group)
      {:ok, summary}
    end
  end

  @doc """
  Returns summaries for all known groups.

  Only includes groups that have at least one checkpoint entry.
  """
  @spec all_groups_summary() :: {:ok, %{group_name() => group_summary()}}
  def all_groups_summary do
    summaries =
      @valid_groups
      |> Enum.map(fn group -> {group, build_group_summary(group)} end)
      |> Enum.reject(fn {_group, summary} -> summary.total == 0 end)
      |> Map.new()

    {:ok, summaries}
  end

  @doc """
  Returns a list of entity IDs that are still in `:pending` status for a group.
  """
  @spec pending_entities(group_name()) :: {:ok, [String.t()]} | {:error, :invalid_group}
  def pending_entities(group) when is_atom(group) do
    with :ok <- validate_group(group) do
      entities =
        match_spec_for_group_status(group, :pending)
        |> :ets.select(@ets_table)

      {:ok, entities}
    end
  end

  @doc """
  Clears all checkpoint entries for a group and removes the persisted file.
  """
  @spec reset_group(group_name()) :: :ok | {:error, :invalid_group}
  def reset_group(group) when is_atom(group) do
    with :ok <- validate_group(group) do
      GenServer.call(__MODULE__, {:reset_group, group})
    end
  end

  @doc """
  Forces an immediate write of a group's checkpoints to disk.
  """
  @spec persist_group(group_name()) :: :ok | {:error, :invalid_group | term()}
  def persist_group(group) when is_atom(group) do
    with :ok <- validate_group(group) do
      GenServer.call(__MODULE__, {:persist_group, group})
    end
  end

  # -- Server Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(opts) do
    table = :ets.new(@ets_table, [:named_table, :set, :public, read_concurrency: true])

    checkpoint_dir =
      Keyword.get_lazy(opts, :checkpoint_dir, fn -> default_checkpoint_dir() end)

    state = %{
      table: table,
      checkpoint_dir: checkpoint_dir
    }

    loaded_count = load_all_checkpoints(checkpoint_dir)
    Logger.info("CheckpointStore started, loaded #{loaded_count} checkpoints from disk")

    {:ok, state}
  end

  @impl true
  def handle_call({:set_status, group, entity_id, status}, _from, state) do
    now = DateTime.utc_now()
    :ets.insert(@ets_table, {{group, entity_id}, status, now})
    persist_group_to_disk(group, state.checkpoint_dir)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:batch_set_status, group, entity_status_pairs}, _from, state) do
    now = DateTime.utc_now()

    records =
      Enum.map(entity_status_pairs, fn {entity_id, status} ->
        {{group, entity_id}, status, now}
      end)

    :ets.insert(@ets_table, records)
    persist_group_to_disk(group, state.checkpoint_dir)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:reset_group, group}, _from, state) do
    delete_group_from_ets(group)
    delete_group_file(group, state.checkpoint_dir)
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:persist_group, group}, _from, state) do
    case persist_group_to_disk(group, state.checkpoint_dir) do
      :ok -> {:reply, :ok, state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  # -- Private Functions --

  @spec validate_group(atom()) :: :ok | {:error, :invalid_group}
  defp validate_group(group) when group in @valid_groups, do: :ok
  defp validate_group(_group), do: {:error, :invalid_group}

  @spec validate_status(atom()) :: :ok | {:error, :invalid_status}
  defp validate_status(status) when status in @valid_statuses, do: :ok
  defp validate_status(_status), do: {:error, :invalid_status}

  @spec validate_status_pairs([{String.t(), entity_status()}]) ::
          :ok | {:error, :invalid_status}
  defp validate_status_pairs(pairs) do
    all_valid? =
      Enum.all?(pairs, fn
        {entity_id, status} when is_binary(entity_id) -> status in @valid_statuses
        _ -> false
      end)

    if all_valid?, do: :ok, else: {:error, :invalid_status}
  end

  @spec build_group_summary(group_name()) :: group_summary()
  defp build_group_summary(group) do
    entries = get_all_entries_for_group(group)

    counts =
      Enum.reduce(entries, %{pending: 0, loaded: 0, investigated: 0, scored: 0, failed: 0}, fn
        {_key, status, _updated_at}, acc ->
          Map.update!(acc, status, &(&1 + 1))
      end)

    Map.put(counts, :total, map_size_total(counts))
  end

  @spec map_size_total(map()) :: non_neg_integer()
  defp map_size_total(counts) do
    counts.pending + counts.loaded + counts.investigated + counts.scored + counts.failed
  end

  @spec get_all_entries_for_group(group_name()) :: [tuple()]
  defp get_all_entries_for_group(group) do
    match_spec = [
      {{{group, :_}, :_, :_}, [], [:"$_"]}
    ]

    :ets.select(@ets_table, match_spec)
  end

  @spec match_spec_for_group_status(group_name(), entity_status()) :: list()
  defp match_spec_for_group_status(group, status) do
    [
      {{{group, :"$1"}, status, :_}, [], [:"$1"]}
    ]
  end

  @spec delete_group_from_ets(group_name()) :: :ok
  defp delete_group_from_ets(group) do
    match_spec = [
      {{{group, :_}, :_, :_}, [], [true]}
    ]

    :ets.select_delete(@ets_table, match_spec)
    :ok
  end

  @spec delete_group_file(group_name(), String.t()) :: :ok
  defp delete_group_file(group, checkpoint_dir) do
    path = checkpoint_file_path(group, checkpoint_dir)

    case File.rm(path) do
      :ok ->
        Logger.debug("Deleted checkpoint file for group #{group}")
        :ok

      {:error, :enoent} ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to delete checkpoint file for group #{group}: #{inspect(reason)}")
        :ok
    end
  end

  # -- Persistence --

  @spec persist_group_to_disk(group_name(), String.t()) :: :ok | {:error, term()}
  defp persist_group_to_disk(group, checkpoint_dir) do
    entries = get_all_entries_for_group(group)

    entities_map =
      Map.new(entries, fn {{_group, entity_id}, status, updated_at} ->
        {entity_id,
         %{
           "status" => Atom.to_string(status),
           "updated_at" => DateTime.to_iso8601(updated_at)
         }}
      end)

    json_data = %{
      "group" => Atom.to_string(group),
      "updated_at" => DateTime.to_iso8601(DateTime.utc_now()),
      "entities" => entities_map
    }

    path = checkpoint_file_path(group, checkpoint_dir)

    with :ok <- File.mkdir_p(checkpoint_dir),
         json_binary <- Jason.encode!(json_data, pretty: true),
         :ok <- safe_write_file(path, json_binary) do
      :ok
    else
      {:error, reason} = error ->
        Logger.error(
          "Failed to persist checkpoints for group #{group}: #{inspect(reason)}"
        )

        error
    end
  end

  @spec safe_write_file(String.t(), binary()) :: :ok | {:error, term()}
  defp safe_write_file(path, content) do
    tmp_path = path <> ".tmp"

    with :ok <- File.write(tmp_path, content),
         :ok <- File.rename(tmp_path, path) do
      :ok
    else
      {:error, _reason} = error ->
        File.rm(tmp_path)
        error
    end
  end

  @spec load_all_checkpoints(String.t()) :: non_neg_integer()
  defp load_all_checkpoints(checkpoint_dir) do
    case File.ls(checkpoint_dir) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".json"))
        |> Enum.map(fn file -> load_checkpoint_file(Path.join(checkpoint_dir, file)) end)
        |> Enum.sum()

      {:error, :enoent} ->
        Logger.debug("Checkpoint directory does not exist yet: #{checkpoint_dir}")
        0

      {:error, reason} ->
        Logger.warning("Failed to read checkpoint directory: #{inspect(reason)}")
        0
    end
  end

  @spec load_checkpoint_file(String.t()) :: non_neg_integer()
  defp load_checkpoint_file(path) do
    with {:ok, content} <- File.read(path),
         {:ok, data} <- Jason.decode(content),
         {:ok, group} <- parse_group_name(data["group"]),
         entities when is_map(entities) <- data["entities"] do
      count =
        Enum.reduce(entities, 0, fn {entity_id, entry}, acc ->
          case parse_entity_entry(entity_id, entry) do
            {:ok, status, updated_at} ->
              :ets.insert(@ets_table, {{group, entity_id}, status, updated_at})
              acc + 1

            :error ->
              Logger.warning(
                "Skipping invalid checkpoint entry in #{path}: entity_id=#{entity_id}"
              )

              acc
          end
        end)

      Logger.debug("Loaded #{count} checkpoints from #{Path.basename(path)}")
      count
    else
      error ->
        Logger.warning("Failed to load checkpoint file #{path}: #{inspect(error)}")
        0
    end
  end

  @spec parse_group_name(String.t() | nil) :: {:ok, group_name()} | {:error, :invalid_group}
  defp parse_group_name(nil), do: {:error, :invalid_group}

  defp parse_group_name(name) when is_binary(name) do
    atom =
      try do
        String.to_existing_atom(name)
      rescue
        ArgumentError -> nil
      end

    if atom in @valid_groups, do: {:ok, atom}, else: {:error, :invalid_group}
  end

  @spec parse_entity_entry(String.t(), map()) :: {:ok, entity_status(), DateTime.t()} | :error
  defp parse_entity_entry(_entity_id, %{"status" => status_str, "updated_at" => ts_str})
       when is_binary(status_str) and is_binary(ts_str) do
    with {:ok, status} <- parse_status(status_str),
         {:ok, datetime, _offset} <- DateTime.from_iso8601(ts_str) do
      {:ok, status, datetime}
    else
      _ -> :error
    end
  end

  defp parse_entity_entry(_entity_id, _entry), do: :error

  @spec parse_status(String.t()) :: {:ok, entity_status()} | :error
  defp parse_status(status_str) do
    atom =
      try do
        String.to_existing_atom(status_str)
      rescue
        ArgumentError -> nil
      end

    if atom in @valid_statuses, do: {:ok, atom}, else: :error
  end

  @spec checkpoint_file_path(group_name(), String.t()) :: String.t()
  defp checkpoint_file_path(group, checkpoint_dir) do
    Path.join(checkpoint_dir, "#{group}.json")
  end

  @spec default_checkpoint_dir() :: String.t()
  defp default_checkpoint_dir do
    Application.get_env(:prismatic_dd, :bulk_checkpoint_dir) ||
      Path.join(Application.app_dir(:prismatic_dd), "priv/dd_bulk/checkpoints")
  end
end
