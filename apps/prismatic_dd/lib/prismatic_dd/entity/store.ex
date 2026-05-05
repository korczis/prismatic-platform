defmodule PrismaticDd.Entity.Store do
  @moduledoc """
  GenServer for entity persistence.

  Storage strategy:
  - ETS table for fast reads (cache)
  - File-based JSON for durability (one file per entity)
  - Directory structure: data/entities/{type}/{id}.json

  Operations are synchronous for writes, async-friendly for reads.
  """

  use GenServer

  alias PrismaticDd.Entity

  require Logger

  @ets_table :prismatic_dd_entities

  # Client API

  @doc """
  Starts the entity store.
  """
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets an entity by ID.
  """
  @spec get(String.t()) :: {:ok, Entity.t()} | {:error, :not_found}
  def get(id) do
    case :ets.lookup(@ets_table, id) do
      [{^id, entity}] -> {:ok, entity}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all entities, optionally filtered by type.
  """
  @spec list(entity_type :: atom() | nil) :: [Entity.t()]
  def list(type \\ nil) do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {_id, entity} -> entity end)
    |> then(fn entities ->
      if type, do: Enum.filter(entities, &(&1.type == type)), else: entities
    end)
    |> sort_by_updated_at_desc()
  end

  # Safe DateTime descending sort. The naive `Enum.sort_by(&1.updated_at,
  # {:desc, DateTime})` form raises FunctionClauseError when any entity has
  # `updated_at = nil` (legacy ETS rows from before the timestamp was a
  # required field). Partition into "has DateTime" + "missing", sort the
  # former, append the latter at the end so they're still visible in the UI.
  defp sort_by_updated_at_desc(entities) do
    {with_ts, without_ts} =
      Enum.split_with(entities, fn entity ->
        match?(%DateTime{}, Map.get(entity, :updated_at))
      end)

    Enum.sort_by(with_ts, & &1.updated_at, {:desc, DateTime}) ++ without_ts
  end

  @doc """
  Saves an entity (create or update).
  """
  @spec save(Entity.t()) :: {:ok, Entity.t()} | {:error, term()}
  def save(%Entity{} = entity) do
    GenServer.call(__MODULE__, {:save, entity}, 15_000)
  end

  @doc """
  Deletes an entity by ID.
  """
  @spec delete(String.t()) :: :ok | {:error, :not_found}
  def delete(id) do
    GenServer.call(__MODULE__, {:delete, id}, 15_000)
  end

  @doc """
  Searches entities by name (case-insensitive partial match).
  """
  @spec search(String.t()) :: [Entity.t()]
  def search(query) do
    query_lower = String.downcase(query)

    list()
    |> Enum.filter(fn entity ->
      String.contains?(String.downcase(entity.name), query_lower)
    end)
  end

  @doc """
  Finds entities by identifier (exact match).
  """
  @spec find_by_identifier(String.t(), String.t()) :: [Entity.t()]
  def find_by_identifier(key, value) do
    list()
    |> Enum.filter(fn entity ->
      Map.get(entity.identifiers, key) == value
    end)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS table
    :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])

    # Entity priority: PostgreSQL (if enabled) > Disk
    # Loading is defered to handle_continue to avoid blocking startup
    # and to allow handling cases where dependent apps (Prismatic.Repo) are not yet up
    {:ok, %{}, {:continue, :load_entities}}
  end

  @impl true
  def handle_continue(:load_entities, state) do
    attempt_load_entities()
    {:noreply, state}
  end

  @impl true
  def handle_info(:retry_load_entities, state) do
    attempt_load_entities()
    {:noreply, state}
  end

  @impl true
  def handle_call({:save, entity}, _from, state) do
    # Update timestamp
    entity = %{entity | updated_at: DateTime.utc_now() |> DateTime.truncate(:second)}

    # Write to ETS
    :ets.insert(@ets_table, {entity.id, entity})

    # Persist to disk
    case persist_to_disk(entity) do
      :ok ->
        # Write-through to PostgreSQL if enabled
        write_through_entity(entity)
        # Sync to KuzuDB graph database
        sync_to_kuzu(entity)
        # Broadcast change for LiveView real-time updates
        broadcast_change({:entity_saved, entity})
        {:reply, {:ok, entity}, state}

      {:error, reason} ->
        Logger.error("[EntityStore] Failed to persist entity #{entity.id}: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:delete, id}, _from, state) do
    case :ets.lookup(@ets_table, id) do
      [{^id, entity}] ->
        :ets.delete(@ets_table, id)
        delete_from_disk(entity)
        broadcast_change({:entity_deleted, id})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  # Private functions

  @dd_entities_topic "dd:entities"

  defp broadcast_change(message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @dd_entities_topic, message)
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.warning("[EntityStore] PubSub broadcast failed: #{Exception.message(e)}")
      :ok
  end

  defp entities_dir do
    Path.join(PrismaticDd.Application.data_dir(), "entities")
  end

  defp entity_path(%Entity{type: type, id: id}) do
    Path.join([entities_dir(), to_string(type), "#{id}.json"])
  end

  defp persist_to_disk(%Entity{} = entity) do
    path = entity_path(entity)
    dir = Path.dirname(path)

    with :ok <- File.mkdir_p(dir) do
      json = Jason.encode!(Entity.to_map(entity), pretty: true)
      File.write(path, json)
    end
  end

  defp delete_from_disk(%Entity{} = entity) do
    path = entity_path(entity)

    case File.rm(path) do
      :ok -> :ok
      {:error, :enoent} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp attempt_load_entities do
    if PrismaticDd.Persistence.WriteThrough.enabled?() do
      # Check if Repo is available as it might be in an app starting later
      if Process.whereis(Prismatic.Repo) do
        try do
          do_load_from_postgres()
        rescue
          e in [DBConnection.ConnectionError, Ecto.QueryError, RuntimeError, ArgumentError] ->
            Logger.error("[EntityStore] Error loading from PostgreSQL: #{inspect(e)}")
            Logger.info("[EntityStore] Falling back to disk load due to DB error")
            load_all_from_disk()
        end
      else
        Logger.info("[EntityStore] Prismatic.Repo not ready. Retrying entity load in 1s...")
        Process.send_after(self(), :retry_load_entities, 1000)
      end
    else
      load_all_from_disk()
    end
  end

  defp do_load_from_postgres do
    case PrismaticDd.Persistence.WriteThrough.load_all_entities() do
      [] ->
        # If DB is empty, try loading from disk and migrate
        Logger.info("[EntityStore] PostgreSQL is empty, loading from disk...")
        load_all_from_disk()
        migrate_to_postgres()

      sql_entities ->
        Logger.info("[EntityStore] Loaded #{length(sql_entities)} entities from PostgreSQL")

        Enum.each(sql_entities, fn entity ->
          :ets.insert(@ets_table, {entity.id, entity})
        end)
    end
  end

  defp load_all_from_disk do
    dir = entities_dir()

    if File.dir?(dir) do
      dir
      |> File.ls!()
      |> Enum.flat_map(fn type_dir ->
        type_path = Path.join(dir, type_dir)

        if File.dir?(type_path) do
          type_path
          |> File.ls!()
          |> Enum.filter(&String.ends_with?(&1, ".json"))
          |> Enum.map(&Path.join(type_path, &1))
        else
          []
        end
      end)
      |> Enum.each(&load_entity_file/1)
    else
      File.mkdir_p!(dir)
    end
  end

  defp migrate_to_postgres do
    list()
    |> Enum.each(fn entity ->
      write_through_entity(entity)
    end)
  end

  defp load_entity_file(path) do
    case File.read(path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            entity = Entity.from_map(data)
            :ets.insert(@ets_table, {entity.id, entity})

          {:error, reason} ->
            Logger.warning("[EntityStore] Failed to parse #{path}: #{inspect(reason)}")
        end

      {:error, reason} ->
        Logger.warning("[EntityStore] Failed to read #{path}: #{inspect(reason)}")
    end
  rescue
    e in [ArgumentError, KeyError, BadMapError, FunctionClauseError] ->
      Logger.warning("[EntityStore] Skipping corrupt entity file #{path}: #{Exception.message(e)}")
  end

  defp sync_to_kuzu(entity) do
    if Code.ensure_loaded?(PrismaticDd.KuzuSync) do
      try do
        PrismaticDd.KuzuSync.sync_entity(entity)
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          Logger.debug("[EntityStore] KuzuSync failed: #{Exception.message(e)}")
          :ok
      end
    end
  end

  defp write_through_entity(entity) do
    if PrismaticDd.Persistence.WriteThrough.enabled?() do
      group = get_in(entity.metadata, ["group"]) || get_in(entity.attributes, ["group"])

      case PrismaticDd.Persistence.WriteThrough.upsert_entity(entity, group) do
        {:ok, _record} -> :ok
        {:error, reason} -> Logger.warning("[EntityStore] PostgreSQL write-through failed: #{inspect(reason)}")
        :disabled -> :ok
      end
    end
  end
end
