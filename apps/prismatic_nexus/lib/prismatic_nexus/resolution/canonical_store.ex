defmodule PrismaticNexus.Resolution.CanonicalStore do
  @moduledoc """
  High-performance indexed storage for resolved canonical entities.

  Extends the basic Entity.Store with advanced indexing for entity resolution:

  - **Name Index**: Normalized name lookup for fuzzy matching candidates
  - **Identifier Index**: Fast lookup by any typed identifier (ICO, domain, etc.)
  - **Type Index**: Efficient filtering by entity type
  - **Source Index**: Track which sources contributed to which entities

  ## Architecture

  Uses multiple ETS tables for O(1) lookups across different dimensions:

  - Primary table: entity_id -> entity (existing Store)
  - Name index: normalized_name -> [entity_id]
  - Identifier index: {identifier_key, identifier_value} -> [entity_id]
  - Source index: source_adapter -> [entity_id]

  All indexes are maintained automatically on put/delete operations.
  """

  use GenServer

  alias PrismaticNexus.Entity.Canonical
  alias PrismaticNexus.Entity.Evidence

  @primary_table :prismatic_nexus_canonical_primary
  @name_index :prismatic_nexus_canonical_name_idx
  @identifier_index :prismatic_nexus_canonical_id_idx
  @source_index :prismatic_nexus_canonical_source_idx
  @stats_key :__canonical_store_stats__

  # -- Public API --

  @doc """
  Starts the canonical store GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Stores a canonical entity with full index maintenance.

  If an entity with the same ID exists, it is updated and indexes are refreshed.
  """
  @spec put(Canonical.t()) :: :ok
  def put(%Canonical{} = entity) do
    GenServer.call(__MODULE__, {:put, entity}, 15_000)
  end

  @doc """
  Retrieves an entity by its canonical ID.
  """
  @spec get(String.t()) :: {:ok, Canonical.t()} | {:error, :not_found}
  def get(entity_id) when is_binary(entity_id) do
    case :ets.lookup(@primary_table, entity_id) do
      [{^entity_id, entity}] -> {:ok, entity}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Finds entities matching a normalized name.

  Returns all entities whose normalized name matches exactly.
  """
  @spec find_by_name(String.t()) :: [Canonical.t()]
  def find_by_name(normalized_name) when is_binary(normalized_name) do
    name_key = String.downcase(String.trim(normalized_name))

    case :ets.lookup(@name_index, name_key) do
      [{^name_key, entity_ids}] ->
        Enum.flat_map(entity_ids, fn id ->
          case get(id) do
            {:ok, entity} -> [entity]
            {:error, :not_found} -> []
          end
        end)

      [] ->
        []
    end
  end

  @doc """
  Finds entities by a specific identifier.

  For example: `find_by_identifier(:ico, "21893641")`
  """
  @spec find_by_identifier(atom(), term()) :: [Canonical.t()]
  def find_by_identifier(identifier_key, identifier_value) when is_atom(identifier_key) do
    lookup_key = {identifier_key, normalize_identifier_value(identifier_value)}

    case :ets.lookup(@identifier_index, lookup_key) do
      [{^lookup_key, entity_ids}] ->
        Enum.flat_map(entity_ids, fn id ->
          case get(id) do
            {:ok, entity} -> [entity]
            {:error, :not_found} -> []
          end
        end)

      [] ->
        []
    end
  end

  @doc """
  Finds entities contributed to by a specific source adapter.
  """
  @spec find_by_source(String.t()) :: [Canonical.t()]
  def find_by_source(source_adapter) when is_binary(source_adapter) do
    case :ets.lookup(@source_index, source_adapter) do
      [{^source_adapter, entity_ids}] ->
        Enum.flat_map(entity_ids, fn id ->
          case get(id) do
            {:ok, entity} -> [entity]
            {:error, :not_found} -> []
          end
        end)

      [] ->
        []
    end
  end

  @doc """
  Finds resolution candidates for a given entity.

  Searches all indexes to find entities that might be the same as the given entity.
  Returns candidates sorted by likelihood of being a match.
  """
  @spec find_candidates(Canonical.t()) :: [Canonical.t()]
  def find_candidates(%Canonical{} = entity) do
    # Search by identifiers (highest priority)
    id_candidates =
      entity.identifiers
      |> Enum.flat_map(fn {key, value} ->
        find_by_identifier(key, value)
      end)

    # Search by name
    name_candidates = find_by_name(entity.normalized_name)

    # Combine and deduplicate, excluding self
    (id_candidates ++ name_candidates)
    |> Enum.uniq_by(& &1.id)
    |> Enum.reject(fn candidate -> candidate.id == entity.id end)
    |> Enum.sort_by(& &1.confidence, :desc)
  end

  @doc """
  Checks if an entity exists.
  """
  @spec exists?(String.t()) :: boolean()
  def exists?(entity_id) when is_binary(entity_id) do
    :ets.member(@primary_table, entity_id)
  end

  @doc """
  Deletes an entity and removes all index entries.
  """
  @spec delete(String.t()) :: :ok
  def delete(entity_id) when is_binary(entity_id) do
    GenServer.call(__MODULE__, {:delete, entity_id}, 15_000)
  end

  @doc """
  Returns the total number of entities.
  """
  @spec count() :: non_neg_integer()
  def count do
    size = :ets.info(@primary_table, :size)
    max(size - 1, 0)
  end

  @doc """
  Returns store statistics.
  """
  @spec stats() :: map()
  def stats do
    case :ets.lookup(@primary_table, @stats_key) do
      [{@stats_key, stats}] -> stats
      [] -> initial_stats()
    end
  end

  @doc """
  Clears all entities and indexes.
  """
  @spec clear() :: :ok
  def clear do
    GenServer.call(__MODULE__, :clear, 15_000)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    primary =
      :ets.new(@primary_table, [
        :named_table,
        :set,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])

    :ets.new(@name_index, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@identifier_index, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.new(@source_index, [
      :named_table,
      :set,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    :ets.insert(primary, {@stats_key, initial_stats()})

    emit_telemetry(:canonical_store_started, %{})
    {:ok, %{table: primary}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:put, %Canonical{} = entity}, _from, state) do
    # Remove old index entries if entity exists
    case :ets.lookup(@primary_table, entity.id) do
      [{_id, old_entity}] -> remove_index_entries(old_entity)
      [] -> :ok
    end

    # Store entity
    :ets.insert(@primary_table, {entity.id, entity})

    # Build indexes
    index_entity(entity)

    increment_stat(:puts)

    emit_telemetry(:entity_stored, %{
      entity_id: entity.id,
      entity_type: entity.type,
      index_entries: count_index_entries(entity)
    })

    {:reply, :ok, state}
  end

  def handle_call({:delete, entity_id}, _from, state) do
    case :ets.lookup(@primary_table, entity_id) do
      [{_id, entity}] ->
        remove_index_entries(entity)
        :ets.delete(@primary_table, entity_id)
        increment_stat(:deletes)

      [] ->
        :ok
    end

    {:reply, :ok, state}
  end

  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(@primary_table)
    :ets.delete_all_objects(@name_index)
    :ets.delete_all_objects(@identifier_index)
    :ets.delete_all_objects(@source_index)
    :ets.insert(@primary_table, {@stats_key, initial_stats()})

    emit_telemetry(:canonical_store_cleared, %{})
    {:reply, :ok, state}
  end

  # -- Private Functions --

  @spec index_entity(Canonical.t()) :: :ok
  defp index_entity(entity) do
    # Name index
    name_key = String.downcase(String.trim(entity.normalized_name))
    add_to_index(@name_index, name_key, entity.id)

    # Identifier indexes
    Enum.each(entity.identifiers, fn {key, value} ->
      id_key = {key, normalize_identifier_value(value)}
      add_to_index(@identifier_index, id_key, entity.id)
    end)

    # Source indexes
    sources = extract_sources(entity.evidence_chain)

    Enum.each(sources, fn source ->
      add_to_index(@source_index, source, entity.id)
    end)

    :ok
  end

  @spec remove_index_entries(Canonical.t()) :: :ok
  defp remove_index_entries(entity) do
    # Remove from name index
    name_key = String.downcase(String.trim(entity.normalized_name))
    remove_from_index(@name_index, name_key, entity.id)

    # Remove from identifier indexes
    Enum.each(entity.identifiers, fn {key, value} ->
      id_key = {key, normalize_identifier_value(value)}
      remove_from_index(@identifier_index, id_key, entity.id)
    end)

    # Remove from source indexes
    sources = extract_sources(entity.evidence_chain)

    Enum.each(sources, fn source ->
      remove_from_index(@source_index, source, entity.id)
    end)

    :ok
  end

  @spec add_to_index(atom(), term(), String.t()) :: true
  defp add_to_index(table, key, entity_id) do
    case :ets.lookup(table, key) do
      [{^key, ids}] ->
        if entity_id not in ids do
          :ets.insert(table, {key, [entity_id | ids]})
        end

      [] ->
        :ets.insert(table, {key, [entity_id]})
    end
  end

  @spec remove_from_index(atom(), term(), String.t()) :: true | :ok
  defp remove_from_index(table, key, entity_id) do
    case :ets.lookup(table, key) do
      [{^key, ids}] ->
        new_ids = Enum.reject(ids, &(&1 == entity_id))

        if new_ids == [] do
          :ets.delete(table, key)
        else
          :ets.insert(table, {key, new_ids})
        end

      [] ->
        :ok
    end
  end

  @spec extract_sources([Evidence.t() | map()]) :: [String.t()]
  defp extract_sources(evidence_chain) do
    evidence_chain
    |> Enum.map(fn
      %Evidence{source_adapter: adapter} -> adapter
      %{source_adapter: adapter} -> adapter
      _ -> nil
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.uniq()
  end

  @spec normalize_identifier_value(term()) :: String.t()
  defp normalize_identifier_value(value) when is_binary(value) do
    value |> String.downcase() |> String.trim()
  end

  defp normalize_identifier_value(value), do: to_string(value)

  @spec count_index_entries(Canonical.t()) :: non_neg_integer()
  defp count_index_entries(entity) do
    # 1 name + N identifiers + M sources
    1 + map_size(entity.identifiers) + length(extract_sources(entity.evidence_chain))
  end

  @spec initial_stats() :: map()
  defp initial_stats do
    %{puts: 0, gets: 0, deletes: 0, index_lookups: 0}
  end

  @spec increment_stat(atom()) :: true
  defp increment_stat(field) do
    case :ets.lookup(@primary_table, @stats_key) do
      [{@stats_key, stats}] ->
        updated = Map.update(stats, field, 1, &(&1 + 1))
        :ets.insert(@primary_table, {@stats_key, updated})

      [] ->
        :ets.insert(@primary_table, {@stats_key, %{field => 1}})
    end
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_nexus, :canonical_store, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
