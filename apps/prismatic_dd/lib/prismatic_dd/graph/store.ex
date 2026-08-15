defmodule PrismaticDd.Graph.Store do
  @moduledoc """
  GenServer for relationship graph persistence.

  Storage strategy:
  - ETS table for fast graph traversal
  - File-based JSON for durability (one file per case/graph)
  - Indexes for efficient lookups by entity

  Supports graph operations:
  - Get all relationships for an entity
  - Traverse N levels deep from an entity
  - Find paths between entities
  """

  use GenServer

  alias PrismaticDd.Graph.Relationship

  require Logger

  @ets_table :prismatic_dd_graph
  @ets_index_from :prismatic_dd_graph_from
  @ets_index_to :prismatic_dd_graph_to

  # Client API

  @doc """
  Starts the graph store.
  """
  def start_link(opts) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Gets a relationship by ID.
  """
  @spec get(String.t()) :: {:ok, Relationship.t()} | {:error, :not_found}
  def get(id) do
    case :ets.lookup(@ets_table, id) do
      [{^id, rel}] -> {:ok, rel}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Lists all relationships.
  """
  @spec list() :: [Relationship.t()]
  def list do
    :ets.tab2list(@ets_table)
    |> Enum.map(fn {_id, rel} -> rel end)
    |> sort_by_created_at_desc()
  end

  # Safe DateTime descending sort. The naive `Enum.sort_by(&1.created_at,
  # {:desc, DateTime})` form raises FunctionClauseError when any relationship
  # has `created_at = nil` (legacy ETS rows from before the timestamp was a
  # required field) — same class of bug as PrismaticDd.Entity.Store's
  # sort_by_updated_at_desc/1, mirrored here. Partition into "has DateTime" +
  # "missing", sort the former, append the latter at the end so they're
  # still visible instead of crashing every caller (including
  # PrismaticApi.Controllers.DdController's fail-closed entity-graph path).
  defp sort_by_created_at_desc(relationships) do
    {with_ts, without_ts} =
      Enum.split_with(relationships, fn rel ->
        match?(%DateTime{}, Map.get(rel, :created_at))
      end)

    Enum.sort_by(with_ts, & &1.created_at, {:desc, DateTime}) ++ without_ts
  end

  @doc """
  Gets all relationships FROM an entity.
  """
  @spec from_entity(String.t()) :: [Relationship.t()]
  def from_entity(entity_id) do
    case :ets.lookup(@ets_index_from, entity_id) do
      [{^entity_id, rel_ids}] ->
        Enum.map(rel_ids, fn id ->
          case :ets.lookup(@ets_table, id) do
            [{^id, rel}] -> rel
            [] -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      [] ->
        []
    end
  end

  @doc """
  Gets all relationships TO an entity.
  """
  @spec to_entity(String.t()) :: [Relationship.t()]
  def to_entity(entity_id) do
    case :ets.lookup(@ets_index_to, entity_id) do
      [{^entity_id, rel_ids}] ->
        Enum.map(rel_ids, fn id ->
          case :ets.lookup(@ets_table, id) do
            [{^id, rel}] -> rel
            [] -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      [] ->
        []
    end
  end

  @doc """
  Gets all relationships connected to an entity (both directions).
  """
  @spec connected_to(String.t()) :: [Relationship.t()]
  def connected_to(entity_id) do
    (from_entity(entity_id) ++ to_entity(entity_id))
    |> Enum.uniq_by(& &1.id)
  end

  @doc """
  Traverses the graph from an entity, returning all entities within N levels.
  Returns a map of %{entity_id => level} where level is the distance from start.
  """
  @spec traverse(String.t(), non_neg_integer()) :: %{String.t() => non_neg_integer()}
  def traverse(start_id, max_depth) do
    do_traverse([start_id], %{start_id => 0}, 0, max_depth)
  end

  @doc """
  Gets all entity IDs that are related to the given entity within N levels.
  """
  @spec related_entities(String.t(), non_neg_integer()) :: [String.t()]
  def related_entities(entity_id, max_depth \\ 1) do
    traverse(entity_id, max_depth)
    |> Map.keys()
    |> Enum.reject(&(&1 == entity_id))
  end

  @doc """
  Saves a relationship.
  """
  @spec save(Relationship.t()) :: {:ok, Relationship.t()} | {:error, term()}
  def save(%Relationship{} = rel) do
    GenServer.call(__MODULE__, {:save, rel}, 15_000)
  end

  @doc """
  Deletes a relationship by ID.
  """
  @spec delete(String.t()) :: :ok | {:error, :not_found}
  def delete(id) do
    GenServer.call(__MODULE__, {:delete, id}, 15_000)
  end

  @doc """
  Deletes all relationships for an entity.
  """
  @spec delete_for_entity(String.t()) :: :ok
  def delete_for_entity(entity_id) do
    GenServer.call(__MODULE__, {:delete_for_entity, entity_id}, 15_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables
    :ets.new(@ets_table, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@ets_index_from, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@ets_index_to, [:set, :public, :named_table, read_concurrency: true])

    # Defer graph loading to handle_continue so we don't block app startup
    # if Prismatic.Repo isn't ready yet (startup ordering in umbrella)
    {:ok, %{load_attempts: 0}, {:continue, :load_graph}}
  end

  @impl true
  def handle_continue(:load_graph, state) do
    attempt_load_graph(%{state | load_attempts: 0})
  end

  @impl true
  def handle_info(:retry_load_graph, state) do
    attempt_load_graph(state)
  end

  @impl true
  def handle_call({:save, rel}, _from, state) do
    # Update timestamp
    rel = %{rel | updated_at: DateTime.utc_now() |> DateTime.truncate(:second)}

    # Write to ETS
    :ets.insert(@ets_table, {rel.id, rel})

    # Update indexes
    update_index(@ets_index_from, rel.from_id, rel.id)
    update_index(@ets_index_to, rel.to_id, rel.id)

    # Persist to disk
    persist_to_disk()

    # Write-through to PostgreSQL if enabled
    write_through_relationship(rel)

    # Sync to KuzuDB graph database
    sync_relationship_to_kuzu(rel)

    # Broadcast change for LiveView real-time updates
    broadcast_change({:relationship_saved, rel})

    {:reply, {:ok, rel}, state}
  end

  @impl true
  def handle_call({:delete, id}, _from, state) do
    case :ets.lookup(@ets_table, id) do
      [{^id, rel}] ->
        :ets.delete(@ets_table, id)
        remove_from_index(@ets_index_from, rel.from_id, id)
        remove_from_index(@ets_index_to, rel.to_id, id)
        persist_to_disk()
        broadcast_change({:relationship_deleted, id})
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:delete_for_entity, entity_id}, _from, state) do
    # Get all relationships for this entity
    rels = connected_to(entity_id)

    # Delete each relationship
    Enum.each(rels, fn rel ->
      :ets.delete(@ets_table, rel.id)
      remove_from_index(@ets_index_from, rel.from_id, rel.id)
      remove_from_index(@ets_index_to, rel.to_id, rel.id)
    end)

    persist_to_disk()
    broadcast_change({:relationships_deleted_for_entity, entity_id})
    {:reply, :ok, state}
  end

  # Private functions

  @dd_graph_topic "dd:graph"

  defp broadcast_change(message) do
    Phoenix.PubSub.broadcast(Prismatic.PubSub, @dd_graph_topic, message)
  rescue
    e in [ArgumentError, RuntimeError] ->
      Logger.warning("[GraphStore] PubSub broadcast failed: #{Exception.message(e)}")
      :ok
  end

  defp graph_file do
    Path.join(PrismaticDd.Application.data_dir(), "graph.json")
  end

  defp persist_to_disk do
    rels = list()
    data = Enum.map(rels, &Relationship.to_map/1)
    json = Jason.encode!(data, pretty: true)

    dir = Path.dirname(graph_file())
    File.mkdir_p!(dir)
    File.write!(graph_file(), json)
  end

  defp attempt_load_graph(state) do
    load_graph()
    {:noreply, state}
  rescue
    e in [DBConnection.ConnectionError, Ecto.QueryError, RuntimeError, ArgumentError, File.Error, Jason.DecodeError] ->
      attempts = state.load_attempts

      if attempts < 5 do
        delay = (attempts + 1) * 1_000

        Logger.warning(
          "[GraphStore] Repo not ready, retrying in #{delay}ms (attempt #{attempts + 1}/5): #{Exception.message(e)}"
        )

        Process.send_after(self(), :retry_load_graph, delay)
        {:noreply, %{state | load_attempts: attempts + 1}}
      else
        Logger.warning(
          "[GraphStore] Failed to load from PostgreSQL after 5 attempts, falling back to disk: #{Exception.message(e)}"
        )

        load_from_disk()
        {:noreply, state}
      end
  end

  defp load_graph do
    if PrismaticDd.Persistence.WriteThrough.enabled?() do
      case PrismaticDd.Persistence.WriteThrough.load_all_relationships() do
        [] ->
          # If DB is empty, try loading from disk and migrate
          Logger.info("[GraphStore] PostgreSQL is empty, loading from disk...")
          load_from_disk()
          migrate_to_postgres()

        sql_rels ->
          Logger.info("[GraphStore] Loaded #{length(sql_rels)} relationships from PostgreSQL")

          Enum.each(sql_rels, fn rel ->
            :ets.insert(@ets_table, {rel.id, rel})
            update_index(@ets_index_from, rel.from_id, rel.id)
            update_index(@ets_index_to, rel.to_id, rel.id)
          end)
      end
    else
      load_from_disk()
    end
  end

  defp load_from_disk do
    path = graph_file()

    if File.exists?(path) do
      case File.read(path) do
        {:ok, content} ->
          case Jason.decode(content) do
            {:ok, data} when is_list(data) ->
              Enum.each(data, fn rel_data ->
                rel = Relationship.from_map(rel_data)
                :ets.insert(@ets_table, {rel.id, rel})
                update_index(@ets_index_from, rel.from_id, rel.id)
                update_index(@ets_index_to, rel.to_id, rel.id)
              end)

            _ ->
              Logger.warning("[GraphStore] Failed to parse graph file")
          end

        {:error, reason} ->
          Logger.warning("[GraphStore] Failed to read graph file: #{inspect(reason)}")
      end
    end
  end

  defp migrate_to_postgres do
    list()
    |> Enum.each(fn rel ->
      write_through_relationship(rel)
    end)
  end

  defp update_index(table, key, rel_id) do
    case :ets.lookup(table, key) do
      [{^key, ids}] ->
        if rel_id not in ids do
          :ets.insert(table, {key, [rel_id | ids]})
        end

      [] ->
        :ets.insert(table, {key, [rel_id]})
    end
  end

  defp remove_from_index(table, key, rel_id) do
    case :ets.lookup(table, key) do
      [{^key, ids}] ->
        new_ids = List.delete(ids, rel_id)

        if new_ids == [] do
          :ets.delete(table, key)
        else
          :ets.insert(table, {key, new_ids})
        end

      [] ->
        :ok
    end
  end

  defp sync_relationship_to_kuzu(rel) do
    if Code.ensure_loaded?(PrismaticDd.KuzuSync) do
      try do
        PrismaticDd.KuzuSync.sync_relationship(rel)
      rescue
        e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
          Logger.debug("[GraphStore] KuzuSync failed: #{Exception.message(e)}")
          :ok
      end
    end
  end

  defp write_through_relationship(rel) do
    if PrismaticDd.Persistence.WriteThrough.enabled?() do
      case PrismaticDd.Persistence.WriteThrough.upsert_relationship(rel) do
        {:ok, _record} -> :ok
        {:error, reason} -> Logger.warning("[GraphStore] PostgreSQL write-through failed: #{inspect(reason)}")
        :disabled -> :ok
      end
    end
  end

  defp do_traverse([], visited, _current_depth, _max_depth), do: visited

  defp do_traverse(_queue, visited, current_depth, max_depth) when current_depth >= max_depth, do: visited

  defp do_traverse(queue, visited, current_depth, max_depth) do
    # Get all connected entities for current queue
    next_entities =
      queue
      |> Enum.flat_map(fn entity_id ->
        rels = connected_to(entity_id)

        Enum.map(rels, fn rel ->
          if rel.from_id == entity_id, do: rel.to_id, else: rel.from_id
        end)
      end)
      |> Enum.uniq()
      |> Enum.reject(&Map.has_key?(visited, &1))

    # Add to visited with current depth + 1
    new_visited =
      Enum.reduce(next_entities, visited, fn entity_id, acc ->
        Map.put(acc, entity_id, current_depth + 1)
      end)

    # Continue traversal
    do_traverse(next_entities, new_visited, current_depth + 1, max_depth)
  end
end
