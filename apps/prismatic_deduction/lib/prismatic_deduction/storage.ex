defmodule PrismaticDeduction.Storage do
  @moduledoc """
  Storage persistence layer for Prismatic Deduction.

  Implements PrismaticStorageCore traits (Storable, Queryable) for Graph
  persistence and loading. Enables deduction graphs to be persisted across
  sessions and shared between systems.

  ## Features

  - Graph serialization and persistence
  - Claim and relation indexing
  - Query interface for graph data
  - Multiple storage backend support

  ## Storage Backends

  Supports multiple backends via adapter pattern:
  - `:ets` - In-memory ETS tables (default)
  - `:file` - File-based persistence
  - `:external` - External storage adapter

  ## Usage

      # Save a graph
      :ok = Storage.save_graph("graph_1", graph)

      # Load a graph
      {:ok, graph} = Storage.load_graph("graph_1")

      # Query claims
      {:ok, claims} = Storage.query_claims("graph_1", {:predicate, :age})

      # List all graphs
      {:ok, graph_ids} = Storage.list_graphs()

  """

  alias PrismaticDeduction.{Graph, Claim, Relation}

  # Note: Behaviours are conditionally compiled when PrismaticStorageCore is available
  # @behaviour PrismaticStorageCore.Traits.Storable
  # @behaviour PrismaticStorageCore.Traits.Queryable

  @type adapter :: :ets | :file | :external | module()
  @type graph_id :: String.t()
  @type storage_opts :: [
          adapter: adapter(),
          namespace: String.t(),
          ttl: non_neg_integer() | nil,
          compress: boolean()
        ]

  # ETS table names
  @graphs_table :prismatic_deduction_graphs
  @claims_index :prismatic_deduction_claims_index
  @relations_index :prismatic_deduction_relations_index

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Initializes the storage system.

  Creates necessary ETS tables for in-memory storage.
  Should be called during application startup.

  ## Returns

  - `:ok` on success

  """
  @spec init() :: :ok
  def init do
    ensure_tables_exist()
    :ok
  end

  @doc """
  Saves a graph to storage.

  ## Parameters

  - `graph_id` - Unique identifier for the graph
  - `graph` - Graph struct to save
  - `opts` - Storage options

  ## Options

  - `:adapter` - Storage adapter (default: :ets)
  - `:namespace` - Namespace prefix (default: "deduction")
  - `:ttl` - Time to live in seconds (default: nil)
  - `:compress` - Compress data (default: false)

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      iex> graph = Graph.new()
      iex> Storage.save_graph("my_graph", graph)
      :ok

  """
  @spec save_graph(graph_id(), Graph.t(), storage_opts()) :: :ok | {:error, term()}
  def save_graph(graph_id, %Graph{} = graph, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :ets)
    compress = Keyword.get(opts, :compress, false)

    serialized = serialize_graph(graph, compress)

    case adapter do
      :ets ->
        save_to_ets(graph_id, serialized, graph)

      :file ->
        save_to_file(graph_id, serialized, opts)

      :external ->
        save_to_external(graph_id, serialized, opts)

      adapter_module when is_atom(adapter_module) ->
        adapter_module.put(graph_id, serialized, opts)
    end
  end

  @doc """
  Loads a graph from storage.

  ## Parameters

  - `graph_id` - Identifier of the graph to load
  - `opts` - Storage options

  ## Returns

  - `{:ok, graph}` on success
  - `{:error, :not_found}` if graph doesn't exist
  - `{:error, reason}` on failure

  ## Examples

      iex> {:ok, graph} = Storage.load_graph("my_graph")
      iex> is_struct(graph, Graph)
      true

  """
  @spec load_graph(graph_id(), storage_opts()) :: {:ok, Graph.t()} | {:error, term()}
  def load_graph(graph_id, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :ets)
    compress = Keyword.get(opts, :compress, false)

    case adapter do
      :ets ->
        load_from_ets(graph_id, compress)

      :file ->
        load_from_file(graph_id, opts)

      :external ->
        load_from_external(graph_id, opts)

      adapter_module when is_atom(adapter_module) ->
        case adapter_module.get(graph_id, opts) do
          {:ok, serialized} -> deserialize_graph(serialized, compress)
          error -> error
        end
    end
  end

  @doc """
  Deletes a graph from storage.

  ## Parameters

  - `graph_id` - Identifier of the graph to delete
  - `opts` - Storage options

  ## Returns

  - `:ok` on success (even if graph didn't exist)
  - `{:error, reason}` on failure

  """
  @spec delete_graph(graph_id(), storage_opts()) :: :ok | {:error, term()}
  def delete_graph(graph_id, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :ets)

    case adapter do
      :ets ->
        delete_from_ets(graph_id)

      :file ->
        delete_from_file(graph_id, opts)

      :external ->
        delete_from_external(graph_id, opts)

      adapter_module when is_atom(adapter_module) ->
        adapter_module.delete(graph_id, opts)
    end
  end

  @doc """
  Lists all stored graph IDs.

  ## Parameters

  - `opts` - Storage options

  ## Returns

  - `{:ok, [graph_id]}` list of graph IDs
  - `{:error, reason}` on failure

  """
  @spec list_graphs(storage_opts()) :: {:ok, [graph_id()]} | {:error, term()}
  def list_graphs(opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :ets)

    case adapter do
      :ets ->
        list_from_ets()

      :file ->
        list_from_file(opts)

      :external ->
        list_from_external(opts)

      adapter_module when is_atom(adapter_module) ->
        adapter_module.list_keys(opts)
    end
  end

  @doc """
  Checks if a graph exists in storage.

  ## Parameters

  - `graph_id` - Identifier to check
  - `opts` - Storage options

  ## Returns

  - `true` if exists
  - `false` if not exists

  """
  @spec graph_exists?(graph_id(), storage_opts()) :: boolean()
  def graph_exists?(graph_id, opts \\ []) do
    adapter = Keyword.get(opts, :adapter, :ets)

    case adapter do
      :ets ->
        ensure_tables_exist()
        :ets.member(@graphs_table, graph_id)

      :file ->
        file_path = graph_file_path(graph_id, opts)
        File.exists?(file_path)

      adapter_module when is_atom(adapter_module) ->
        adapter_module.exists?(graph_id, opts)

      _ ->
        false
    end
  end

  # ===========================================================================
  # Query Interface
  # ===========================================================================

  @doc """
  Queries claims from a stored graph.

  ## Parameters

  - `graph_id` - Graph to query
  - `query` - Query specification

  ## Query Types

  - `:all` - All claims
  - `{:predicate, pred}` - Claims with specific predicate
  - `{:subject, subj}` - Claims with specific subject
  - `{:confidence, {:gte, threshold}}` - Claims above confidence threshold

  ## Returns

  - `{:ok, [claim]}` matching claims
  - `{:error, reason}` on failure

  """
  @spec query_claims(graph_id(), term(), storage_opts()) ::
          {:ok, [Claim.t()]} | {:error, term()}
  def query_claims(graph_id, query, opts \\ []) do
    case load_graph(graph_id, opts) do
      {:ok, graph} ->
        claims = execute_claim_query(graph, query)
        {:ok, claims}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Queries relations from a stored graph.

  ## Parameters

  - `graph_id` - Graph to query
  - `query` - Query specification

  ## Query Types

  - `:all` - All relations
  - `{:type, type}` - Relations of specific type
  - `{:from, claim_id}` - Relations from specific claim
  - `{:to, claim_id}` - Relations to specific claim

  ## Returns

  - `{:ok, [relation]}` matching relations
  - `{:error, reason}` on failure

  """
  @spec query_relations(graph_id(), term(), storage_opts()) ::
          {:ok, [Relation.t()]} | {:error, term()}
  def query_relations(graph_id, query, opts \\ []) do
    case load_graph(graph_id, opts) do
      {:ok, graph} ->
        relations = execute_relation_query(graph, query)
        {:ok, relations}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Counts items matching a query.

  ## Parameters

  - `graph_id` - Graph to query
  - `query` - Query specification

  ## Returns

  - `{:ok, count}` number of matching items
  - `{:error, reason}` on failure

  """
  @spec count_graph(graph_id(), term(), storage_opts()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def count_graph(graph_id, query, opts \\ []) do
    case load_graph(graph_id, opts) do
      {:ok, graph} ->
        count =
          case query do
            :claims -> Graph.claim_count(graph)
            :relations -> Graph.relation_count(graph)
            {:claims, filter} -> length(execute_claim_query(graph, filter))
            {:relations, filter} -> length(execute_relation_query(graph, filter))
            _ -> 0
          end

        {:ok, count}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # ===========================================================================
  # Storable Trait Implementation
  # These functions implement the PrismaticStorageCore.Traits.Storable interface
  # when that dependency is available.
  # ===========================================================================

  @doc """
  Gets a graph from storage (Storable trait interface).

  ## Parameters

  - `_adapter` - Storage adapter (ignored, uses opts)
  - `key` - Graph identifier
  - `opts` - Storage options

  ## Returns

  - `{:ok, graph}` on success
  - `{:error, reason}` on failure
  """
  @spec get(term(), graph_id(), storage_opts()) :: {:ok, Graph.t()} | {:error, term()}
  def get(_adapter, key, opts \\ []) do
    load_graph(key, opts)
  end

  @doc """
  Puts a graph into storage (Storable trait interface).

  ## Parameters

  - `_adapter` - Storage adapter (ignored, uses opts)
  - `key` - Graph identifier
  - `value` - Graph to store
  - `opts` - Storage options

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure
  """
  @spec put(term(), graph_id(), Graph.t(), storage_opts()) :: :ok | {:error, term()}
  def put(_adapter, key, value, opts \\ []) do
    save_graph(key, value, opts)
  end

  @doc """
  Deletes a graph from storage (Storable trait interface).

  ## Parameters

  - `_adapter` - Storage adapter (ignored, uses opts)
  - `key` - Graph identifier
  - `opts` - Storage options

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure
  """
  @spec delete(term(), graph_id(), storage_opts()) :: :ok | {:error, term()}
  def delete(_adapter, key, opts \\ []) do
    delete_graph(key, opts)
  end

  # ===========================================================================
  # Queryable Trait Implementation
  # These functions implement the PrismaticStorageCore.Traits.Queryable interface
  # when that dependency is available.
  # ===========================================================================

  @doc """
  Executes a query against storage (Queryable trait interface).

  ## Parameters

  - `_adapter` - Storage adapter (ignored)
  - `query_spec` - Query specification

  ## Returns

  - `{:ok, results}` on success
  - `{:error, reason}` on failure
  """
  @spec query(term(), term()) :: {:ok, term()} | {:error, term()}
  def query(_adapter, query_spec) do
    case query_spec do
      :all ->
        list_graphs()

      {:graph, graph_id, claim_query} ->
        query_claims(graph_id, claim_query)

      {:relations, graph_id, relation_query} ->
        query_relations(graph_id, relation_query)

      _ ->
        {:error, :unsupported_query}
    end
  end

  @doc """
  Counts items matching a filter (Queryable trait interface).

  ## Parameters

  - `_adapter` - Storage adapter (ignored)
  - `filter` - Filter specification

  ## Returns

  - `{:ok, count}` on success
  - `{:error, reason}` on failure
  """
  @spec count(term(), term()) :: {:ok, non_neg_integer()} | {:error, term()}
  def count(_adapter, filter) do
    case filter do
      :all ->
        {:ok, graphs} = list_graphs()
        {:ok, length(graphs)}

      {:graph, graph_id, query_filter} ->
        count_graph(graph_id, query_filter)

      _ ->
        {:ok, 0}
    end
  end

  # ===========================================================================
  # Private: Serialization
  # ===========================================================================

  @spec serialize_graph(Graph.t(), boolean()) :: binary()
  defp serialize_graph(%Graph{} = graph, compress) do
    data = %{
      claims: Map.values(graph.claims),
      edges_out: graph.edges_out,
      edges_in: graph.edges_in,
      index: graph.index,
      serialized_at: DateTime.utc_now(),
      version: "1.0.0"
    }

    binary = :erlang.term_to_binary(data)

    if compress do
      :zlib.compress(binary)
    else
      binary
    end
  end

  @spec deserialize_graph(binary(), boolean()) :: {:ok, Graph.t()} | {:error, term()}
  defp deserialize_graph(binary, compress) do
    try do
      data =
        if compress do
          :zlib.uncompress(binary)
        else
          binary
        end
        |> :erlang.binary_to_term([:safe])

      # Rebuild claims map
      claims_map =
        data.claims
        |> Enum.map(fn claim -> {claim.id, claim} end)
        |> Enum.into(%{})

      graph = %Graph{
        claims: claims_map,
        edges_out: data.edges_out,
        edges_in: data.edges_in,
        index: data.index
      }

      {:ok, graph}
    rescue
      e -> {:error, {:deserialization_failed, e}}
    end
  end

  # ===========================================================================
  # Private: ETS Backend
  # ===========================================================================

  @spec ensure_tables_exist() :: :ok
  defp ensure_tables_exist do
    if :ets.whereis(@graphs_table) == :undefined do
      :ets.new(@graphs_table, [:named_table, :set, :public])
    end

    if :ets.whereis(@claims_index) == :undefined do
      :ets.new(@claims_index, [:named_table, :bag, :public])
    end

    if :ets.whereis(@relations_index) == :undefined do
      :ets.new(@relations_index, [:named_table, :bag, :public])
    end

    :ok
  end

  @spec save_to_ets(graph_id(), binary(), Graph.t()) :: :ok
  defp save_to_ets(graph_id, serialized, graph) do
    ensure_tables_exist()

    # Save serialized graph
    :ets.insert(@graphs_table, {graph_id, serialized, DateTime.utc_now()})

    # Update indexes
    update_claim_index(graph_id, graph)
    update_relation_index(graph_id, graph)

    :ok
  end

  @spec load_from_ets(graph_id(), boolean()) :: {:ok, Graph.t()} | {:error, :not_found}
  defp load_from_ets(graph_id, compress) do
    ensure_tables_exist()

    case :ets.lookup(@graphs_table, graph_id) do
      [{^graph_id, serialized, _timestamp}] ->
        deserialize_graph(serialized, compress)

      [] ->
        {:error, :not_found}
    end
  end

  @spec delete_from_ets(graph_id()) :: :ok
  defp delete_from_ets(graph_id) do
    ensure_tables_exist()
    :ets.delete(@graphs_table, graph_id)
    :ets.match_delete(@claims_index, {graph_id, :_, :_})
    :ets.match_delete(@relations_index, {graph_id, :_, :_})
    :ok
  end

  @spec list_from_ets() :: {:ok, [graph_id()]}
  defp list_from_ets do
    ensure_tables_exist()

    ids =
      :ets.tab2list(@graphs_table)
      |> Enum.map(fn {id, _, _} -> id end)

    {:ok, ids}
  end

  @spec update_claim_index(graph_id(), Graph.t()) :: :ok
  defp update_claim_index(graph_id, graph) do
    # Clear existing index entries for this graph
    :ets.match_delete(@claims_index, {graph_id, :_, :_})

    # Add new entries
    for claim <- Graph.all_claims(graph) do
      :ets.insert(@claims_index, {graph_id, claim.predicate, claim.id})
      :ets.insert(@claims_index, {graph_id, {:subject, claim.subject}, claim.id})
    end

    :ok
  end

  @spec update_relation_index(graph_id(), Graph.t()) :: :ok
  defp update_relation_index(graph_id, graph) do
    # Clear existing index entries for this graph
    :ets.match_delete(@relations_index, {graph_id, :_, :_})

    # Add new entries
    for relation <- Graph.all_relations(graph) do
      :ets.insert(@relations_index, {graph_id, relation.type, {relation.from_id, relation.to_id}})
    end

    :ok
  end

  # ===========================================================================
  # Private: File Backend
  # ===========================================================================

  @spec save_to_file(graph_id(), binary(), storage_opts()) :: :ok | {:error, term()}
  defp save_to_file(graph_id, serialized, opts) do
    file_path = graph_file_path(graph_id, opts)
    dir = Path.dirname(file_path)
    File.mkdir_p!(dir)
    File.write(file_path, serialized)
  end

  @spec load_from_file(graph_id(), storage_opts()) :: {:ok, Graph.t()} | {:error, term()}
  defp load_from_file(graph_id, opts) do
    file_path = graph_file_path(graph_id, opts)
    compress = Keyword.get(opts, :compress, false)

    case File.read(file_path) do
      {:ok, binary} -> deserialize_graph(binary, compress)
      {:error, :enoent} -> {:error, :not_found}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec delete_from_file(graph_id(), storage_opts()) :: :ok | {:error, term()}
  defp delete_from_file(graph_id, opts) do
    file_path = graph_file_path(graph_id, opts)

    case File.rm(file_path) do
      :ok -> :ok
      {:error, :enoent} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  @spec list_from_file(storage_opts()) :: {:ok, [graph_id()]} | {:error, term()}
  defp list_from_file(opts) do
    dir = graph_storage_dir(opts)

    case File.ls(dir) do
      {:ok, files} ->
        ids =
          files
          |> Enum.filter(&String.ends_with?(&1, ".graph"))
          |> Enum.map(&String.replace_suffix(&1, ".graph", ""))

        {:ok, ids}

      {:error, :enoent} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec graph_file_path(graph_id(), storage_opts()) :: String.t()
  defp graph_file_path(graph_id, opts) do
    dir = graph_storage_dir(opts)
    safe_id = String.replace(graph_id, ~r/[^a-zA-Z0-9_-]/, "_")
    Path.join(dir, "#{safe_id}.graph")
  end

  @spec graph_storage_dir(storage_opts()) :: String.t()
  defp graph_storage_dir(opts) do
    namespace = Keyword.get(opts, :namespace, "deduction")
    base_dir = Application.get_env(:prismatic_deduction, :storage_dir, "/tmp/prismatic_deduction")
    Path.join(base_dir, namespace)
  end

  # ===========================================================================
  # Private: External Backend (Placeholder)
  # ===========================================================================

  @spec save_to_external(graph_id(), binary(), storage_opts()) :: :ok | {:error, term()}
  defp save_to_external(_graph_id, _serialized, _opts) do
    {:error, :external_backend_not_configured}
  end

  @spec load_from_external(graph_id(), storage_opts()) :: {:ok, Graph.t()} | {:error, term()}
  defp load_from_external(_graph_id, _opts) do
    {:error, :external_backend_not_configured}
  end

  @spec delete_from_external(graph_id(), storage_opts()) :: :ok | {:error, term()}
  defp delete_from_external(_graph_id, _opts) do
    {:error, :external_backend_not_configured}
  end

  @spec list_from_external(storage_opts()) :: {:ok, [graph_id()]} | {:error, term()}
  defp list_from_external(_opts) do
    {:error, :external_backend_not_configured}
  end

  # ===========================================================================
  # Private: Query Execution
  # ===========================================================================

  @spec execute_claim_query(Graph.t(), term()) :: [Claim.t()]
  defp execute_claim_query(graph, query) do
    case query do
      :all ->
        Graph.all_claims(graph)

      {:predicate, pred} ->
        Graph.claims_with_predicate(graph, pred)

      {:subject, subj} ->
        Graph.filter_claims(graph, fn claim -> claim.subject == subj end)

      {:confidence, {:gte, threshold}} ->
        Graph.filter_claims(graph, fn claim -> claim.confidence >= threshold end)

      {:confidence, {:lte, threshold}} ->
        Graph.filter_claims(graph, fn claim -> claim.confidence <= threshold end)

      {:polarity, pol} ->
        Graph.filter_claims(graph, fn claim -> claim.polarity == pol end)

      {:scope, scope} ->
        Graph.filter_claims(graph, fn claim -> claim.scope == scope end)

      _ ->
        []
    end
  end

  @spec execute_relation_query(Graph.t(), term()) :: [Relation.t()]
  defp execute_relation_query(graph, query) do
    case query do
      :all ->
        Graph.all_relations(graph)

      {:type, type} ->
        Graph.relations_of_type(graph, type)

      {:from, claim_id} ->
        Graph.outbound_neighbors(graph, claim_id)

      {:to, claim_id} ->
        Graph.inbound_neighbors(graph, claim_id)

      {:weight, {:gte, threshold}} ->
        Graph.filter_relations(graph, fn rel -> rel.weight >= threshold end)

      {:weight, {:lte, threshold}} ->
        Graph.filter_relations(graph, fn rel -> rel.weight <= threshold end)

      _ ->
        []
    end
  end
end
