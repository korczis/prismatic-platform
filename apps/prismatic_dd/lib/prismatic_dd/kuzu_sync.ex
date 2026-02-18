defmodule PrismaticDd.KuzuSync do
  @moduledoc """
  Synchronizes DD entities and relationships to KuzuDB graph database.

  Provides write-through synchronization from the DD entity/relationship stores
  into KuzuDB for graph-native querying, traversal, and analysis. Designed for
  graceful degradation -- if KuzuDB is unavailable, all operations return `:ok`
  without crashing.

  ## Node Tables

  Creates dedicated node tables per DD entity type:
  - `DD_PERSON` - Person entities
  - `DD_COMPANY` - Company entities
  - `DD_DOMAIN` - Domain entities
  - `DD_ASSET` - Asset entities
  - `DD_DOCUMENT` - Document entities

  ## Edge Tables

  - `DD_RELATIONSHIP` - All relationship types between DD entities

  ## Usage

      # Sync a single entity after save
      PrismaticDd.KuzuSync.sync_entity(entity)

      # Sync a single relationship after save
      PrismaticDd.KuzuSync.sync_relationship(relationship)

      # Batch sync everything from ETS
      PrismaticDd.KuzuSync.sync_all()

      # Check sync status
      {:ok, status} = PrismaticDd.KuzuSync.get_status()
  """

  use GenServer
  require Logger

  alias PrismaticDd.Entity
  alias PrismaticDd.Graph.Relationship

  @type sync_result :: :ok | {:error, term()}

  @dd_node_tables ~w(DD_PERSON DD_COMPANY DD_DOMAIN DD_ASSET DD_DOCUMENT)
  @dd_edge_table "DD_RELATIONSHIP"

  @entity_type_to_table %{
    person: "DD_PERSON",
    company: "DD_COMPANY",
    domain: "DD_DOMAIN",
    asset: "DD_ASSET",
    document: "DD_DOCUMENT"
  }

  @db_path "priv/dd_kuzu"

  # Client API

  @doc """
  Starts the DD KuzuSync service.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Syncs a single DD entity to KuzuDB.

  Converts the entity to a Cypher MERGE statement targeting the appropriate
  node table based on entity type. Complex fields (identifiers, attributes,
  metadata, analysis, documents) are JSON-encoded as strings.

  Returns `:ok` on success or if KuzuDB is unavailable (graceful degradation).
  """
  @spec sync_entity(Entity.t()) :: sync_result()
  def sync_entity(%Entity{} = entity) do
    GenServer.call(__MODULE__, {:sync_entity, entity})
  catch
    :exit, _ -> :ok
  end

  @doc """
  Syncs a single DD relationship to KuzuDB.

  Creates an edge in the DD_RELATIONSHIP table connecting the source and target
  entity nodes. Both entities must already exist in KuzuDB for the edge creation
  to succeed.

  Returns `:ok` on success or if KuzuDB is unavailable (graceful degradation).
  """
  @spec sync_relationship(Relationship.t()) :: sync_result()
  def sync_relationship(%Relationship{} = rel) do
    GenServer.call(__MODULE__, {:sync_relationship, rel})
  catch
    :exit, _ -> :ok
  end

  @doc """
  Batch syncs all DD entities and relationships from ETS to KuzuDB.

  Reads all entities from `PrismaticDd.Entity.Store` and all relationships
  from `PrismaticDd.Graph.Store`, then syncs each to KuzuDB. Returns a
  summary map with counts of synced entities and relationships.
  """
  @spec sync_all() :: {:ok, map()} | {:error, term()}
  def sync_all do
    GenServer.call(__MODULE__, :sync_all, 120_000)
  catch
    :exit, _ -> {:error, :not_running}
  end

  @doc """
  Reports the current sync status including entity/relationship counts,
  error count, and KuzuDB adapter health.
  """
  @spec get_status() :: {:ok, map()}
  def get_status do
    GenServer.call(__MODULE__, :get_status)
  catch
    :exit, _ -> {:ok, %{status: :not_running}}
  end

  # GenServer callbacks

  @impl true
  def init(opts) do
    db_path = Keyword.get(opts, :db_path, @db_path)

    state = %{
      db_path: db_path,
      adapter: nil,
      schema_initialized: false,
      entities_synced: 0,
      relationships_synced: 0,
      error_count: 0,
      last_sync: nil,
      available: false
    }

    state = initialize_adapter(state)

    Logger.info("[DdKuzuSync] Started with database at #{db_path}, available: #{state.available}")
    {:ok, state}
  end

  @impl true
  def handle_call({:sync_entity, entity}, _from, state) do
    case do_sync_entity(state, entity) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call({:sync_relationship, rel}, _from, state) do
    case do_sync_relationship(state, rel) do
      {:ok, new_state} ->
        {:reply, :ok, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:sync_all, _from, state) do
    case do_sync_all(state) do
      {:ok, stats, new_state} ->
        {:reply, {:ok, stats}, new_state}

      {:error, reason, new_state} ->
        {:reply, {:error, reason}, new_state}
    end
  end

  @impl true
  def handle_call(:get_status, _from, state) do
    status = %{
      available: state.available,
      schema_initialized: state.schema_initialized,
      entities_synced: state.entities_synced,
      relationships_synced: state.relationships_synced,
      error_count: state.error_count,
      last_sync: state.last_sync,
      db_path: state.db_path
    }

    {:reply, {:ok, status}, state}
  end

  # Private - Adapter initialization

  defp initialize_adapter(state) do
    if kuzu_available?() do
      try do
        adapter = PrismaticStorageKuzudb.new(db_path: state.db_path)
        new_state = %{state | adapter: adapter, available: true}
        ensure_schema(new_state)
      rescue
        error ->
          Logger.warning("[DdKuzuSync] KuzuDB adapter init failed: #{inspect(error)}")
          %{state | available: false}
      end
    else
      Logger.info("[DdKuzuSync] KuzuDB adapter not available, running in degraded mode")
      %{state | available: false}
    end
  end

  defp kuzu_available? do
    Code.ensure_loaded?(PrismaticStorageKuzudb)
  end

  # Private - Schema management

  defp ensure_schema(%{available: false} = state), do: state

  defp ensure_schema(%{adapter: adapter} = state) do
    try do
      node_results =
        Enum.map(@dd_node_tables, fn table ->
          cypher = """
          CREATE NODE TABLE IF NOT EXISTS #{table}(
            id STRING,
            name STRING,
            entity_type STRING,
            identifiers STRING,
            attributes STRING,
            documents STRING,
            analysis STRING,
            metadata STRING,
            created_at STRING,
            updated_at STRING,
            PRIMARY KEY(id)
          );
          """

          PrismaticStorageKuzudb.query(adapter, cypher)
        end)

      edge_result = create_edge_table(adapter)

      failed =
        Enum.filter(node_results ++ [edge_result], fn
          {:error, _} -> true
          _ -> false
        end)

      if Enum.empty?(failed) do
        Logger.debug("[DdKuzuSync] Schema initialized successfully")
        %{state | schema_initialized: true}
      else
        Logger.warning("[DdKuzuSync] Some schema tables failed: #{inspect(failed)}")
        %{state | schema_initialized: true}
      end
    rescue
      error ->
        Logger.warning("[DdKuzuSync] Schema initialization failed: #{inspect(error)}")
        %{state | schema_initialized: true}
    end
  end

  defp create_edge_table(adapter) do
    from_tables = Enum.join(@dd_node_tables, ", ")

    cypher = """
    CREATE REL TABLE IF NOT EXISTS #{@dd_edge_table}(
      FROM #{from_tables}
      TO #{from_tables},
      rel_id STRING,
      rel_type STRING,
      attributes STRING,
      metadata STRING,
      created_at STRING,
      updated_at STRING
    );
    """

    PrismaticStorageKuzudb.query(adapter, cypher)
  end

  # Private - Entity sync

  defp do_sync_entity(%{available: false} = state, _entity) do
    {:ok, state}
  end

  defp do_sync_entity(%{adapter: adapter} = state, %Entity{} = entity) do
    try do
      table = Map.get(@entity_type_to_table, entity.type, "DD_PERSON")
      cypher = entity_to_cypher(table, entity)

      case PrismaticStorageKuzudb.query(adapter, cypher) do
        {:ok, _} ->
          {:ok, %{state | entities_synced: state.entities_synced + 1}}

        {:error, reason} ->
          Logger.warning("[DdKuzuSync] Entity sync failed for #{entity.id}: #{inspect(reason)}")
          {:error, reason, %{state | error_count: state.error_count + 1}}
      end
    rescue
      error ->
        Logger.warning("[DdKuzuSync] Entity sync error for #{entity.id}: #{inspect(error)}")
        {:error, error, %{state | error_count: state.error_count + 1}}
    end
  end

  defp entity_to_cypher(table, %Entity{} = entity) do
    id = escape_cypher(entity.id)
    name = escape_cypher(entity.name || "")
    entity_type = escape_cypher(to_string(entity.type))
    identifiers = escape_json(entity.identifiers)
    attributes = escape_json(entity.attributes)
    documents = escape_json(entity.documents)
    analysis = escape_json(entity.analysis)
    metadata = escape_json(entity.metadata)
    created_at = format_datetime(entity.created_at)
    updated_at = format_datetime(entity.updated_at)

    """
    MERGE (n:#{table} {id: '#{id}'})
    SET n.name = '#{name}',
        n.entity_type = '#{entity_type}',
        n.identifiers = '#{identifiers}',
        n.attributes = '#{attributes}',
        n.documents = '#{documents}',
        n.analysis = '#{analysis}',
        n.metadata = '#{metadata}',
        n.created_at = '#{created_at}',
        n.updated_at = '#{updated_at}';
    """
    |> String.trim()
  end

  # Private - Relationship sync

  defp do_sync_relationship(%{available: false} = state, _rel) do
    {:ok, state}
  end

  defp do_sync_relationship(%{adapter: adapter} = state, %Relationship{} = rel) do
    try do
      cypher = relationship_to_cypher(rel)

      case PrismaticStorageKuzudb.query(adapter, cypher) do
        {:ok, _} ->
          {:ok, %{state | relationships_synced: state.relationships_synced + 1}}

        {:error, reason} ->
          Logger.warning("[DdKuzuSync] Relationship sync failed for #{rel.id}: #{inspect(reason)}")
          {:error, reason, %{state | error_count: state.error_count + 1}}
      end
    rescue
      error ->
        Logger.warning("[DdKuzuSync] Relationship sync error for #{rel.id}: #{inspect(error)}")
        {:error, error, %{state | error_count: state.error_count + 1}}
    end
  end

  defp relationship_to_cypher(%Relationship{} = rel) do
    from_table = resolve_entity_table(rel.from_id)
    to_table = resolve_entity_table(rel.to_id)
    from_id = escape_cypher(rel.from_id)
    to_id = escape_cypher(rel.to_id)
    rel_id = escape_cypher(rel.id)
    rel_type = escape_cypher(to_string(rel.type))
    attributes = escape_json(rel.attributes)
    metadata = escape_json(rel.metadata)
    created_at = format_datetime(rel.created_at)
    updated_at = format_datetime(rel.updated_at)

    """
    MATCH (a:#{from_table} {id: '#{from_id}'}), (b:#{to_table} {id: '#{to_id}'})
    CREATE (a)-[:#{@dd_edge_table} {
      rel_id: '#{rel_id}',
      rel_type: '#{rel_type}',
      attributes: '#{attributes}',
      metadata: '#{metadata}',
      created_at: '#{created_at}',
      updated_at: '#{updated_at}'
    }]->(b);
    """
    |> String.trim()
  end

  defp resolve_entity_table(entity_id) when is_binary(entity_id) do
    cond do
      String.starts_with?(entity_id, "person-") -> "DD_PERSON"
      String.starts_with?(entity_id, "company-") -> "DD_COMPANY"
      String.starts_with?(entity_id, "domain-") -> "DD_DOMAIN"
      String.starts_with?(entity_id, "asset-") -> "DD_ASSET"
      String.starts_with?(entity_id, "document-") -> "DD_DOCUMENT"
      true -> "DD_PERSON"
    end
  end

  # Private - Batch sync

  defp do_sync_all(%{available: false} = state) do
    {:ok, %{entities: 0, relationships: 0, errors: 0, skipped: true}, state}
  end

  defp do_sync_all(state) do
    try do
      entities = PrismaticDd.Entity.Store.list()
      relationships = PrismaticDd.Graph.Store.list()

      {entity_ok, entity_err} =
        Enum.reduce(entities, {0, 0}, fn entity, {ok, err} ->
          case do_sync_entity(state, entity) do
            {:ok, _} -> {ok + 1, err}
            {:error, _, _} -> {ok, err + 1}
          end
        end)

      {rel_ok, rel_err} =
        Enum.reduce(relationships, {0, 0}, fn rel, {ok, err} ->
          case do_sync_relationship(state, rel) do
            {:ok, _} -> {ok + 1, err}
            {:error, _, _} -> {ok, err + 1}
          end
        end)

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      stats = %{
        entities: entity_ok,
        relationships: rel_ok,
        errors: entity_err + rel_err,
        total: entity_ok + rel_ok,
        duration_at: DateTime.to_iso8601(now)
      }

      new_state = %{
        state
        | entities_synced: state.entities_synced + entity_ok,
          relationships_synced: state.relationships_synced + rel_ok,
          error_count: state.error_count + entity_err + rel_err,
          last_sync: now
      }

      Logger.info(
        "[DdKuzuSync] Batch sync complete: #{entity_ok} entities, #{rel_ok} relationships, #{entity_err + rel_err} errors"
      )

      {:ok, stats, new_state}
    rescue
      error ->
        Logger.error("[DdKuzuSync] Batch sync failed: #{inspect(error)}")
        {:error, error, %{state | error_count: state.error_count + 1}}
    end
  end

  # Private - Cypher helpers

  defp escape_cypher(str) when is_binary(str) do
    str
    |> String.replace("\\", "\\\\")
    |> String.replace("'", "\\'")
  end

  defp escape_cypher(nil), do: ""
  defp escape_cypher(other), do: escape_cypher(to_string(other))

  defp escape_json(data) do
    case Jason.encode(data) do
      {:ok, json} -> escape_cypher(json)
      {:error, _} -> escape_cypher(inspect(data))
    end
  end

  defp format_datetime(%DateTime{} = dt), do: DateTime.to_iso8601(dt)
  defp format_datetime(nil), do: ""
  defp format_datetime(other), do: to_string(other)
end
