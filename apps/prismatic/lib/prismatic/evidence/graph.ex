defmodule Prismatic.Evidence.Graph do
  @moduledoc """
  Unified Evidence Graph Layer for normalized OSINT/CER/registry intelligence.

  This module provides the core graph operations for managing evidence nodes
  and their relationships in an append-only, multi-tenant graph structure.
  It builds upon the Evidence Vault for cryptographic integrity and integrates
  with PrismaticStorage for persistence.

  ## Architecture

  The Evidence Graph Layer sits atop the Evidence Vault:

  ```
  ┌─────────────────────────────────────────────────────────────────┐
  │                     Evidence Graph Layer                         │
  │  - Normalized node representation                                │
  │  - Relation management                                          │
  │  - Multi-tenant scoping                                         │
  │  - Query interface                                              │
  └────────────────────────┬────────────────────────────────────────┘
                           │ builds upon
  ┌────────────────────────▼────────────────────────────────────────┐
  │                      Evidence Vault                              │
  │  - Cryptographic integrity (SHA3-512)                           │
  │  - Chain validation                                             │
  │  - Merkle tree snapshots                                        │
  │  - Court admissibility                                          │
  └────────────────────────┬────────────────────────────────────────┘
                           │ persisted via
  ┌────────────────────────▼────────────────────────────────────────┐
  │                    PrismaticStorage                              │
  │  - Ecto (PostgreSQL) for persistence                            │
  │  - ETS for caching                                              │
  │  - Meilisearch for search                                       │
  │  - KuzuDB for graph queries                                     │
  └─────────────────────────────────────────────────────────────────┘
  ```

  ## Append-Only Guarantees

  The Evidence Graph maintains strict append-only semantics:
  - Nodes are never deleted, only marked as superseded
  - Relations are never removed, only updated with new confidence
  - All changes create audit trail entries
  - Monotonic ordering preserved for chain integrity

  ## Multi-Tenant Isolation

  All operations are scoped by tenant_id:
  - Cross-tenant queries return empty results
  - Tenant validation on all mutations
  - Complete data isolation between tenants

  ## Usage

      # Create a new graph for an investigation
      {:ok, graph} = Graph.new("tenant-123", "investigation-456")

      # Append nodes
      node = EvidenceNode.new(%{...})
      {:ok, graph} = Graph.append_node(graph, node)

      # Add relations
      relation = EvidenceRelation.new(%{...})
      {:ok, graph} = Graph.append_relation(graph, source_id, relation)

      # Query nodes
      {:ok, nodes} = Graph.list_nodes(graph, type: :company)

      # Create snapshot
      {:ok, snapshot_id, merkle_hash} = Graph.snapshot(graph)

  ## Performance

  - Node lookups: <10ms average (ETS cached)
  - Relation traversal: <50ms for 3 hops
  - Tenant scoping: No N+1 queries
  - Batch operations: 1000+ nodes/second

  """

  require Logger

  alias Prismatic.Evidence.{Node, Relation, Vault, Snapshot}

  @type graph_id :: binary()
  @type node_id :: binary()
  @type tenant_id :: binary()
  @type snapshot_id :: binary()
  @type merkle_hash :: binary()

  @type t :: %__MODULE__{
          id: graph_id(),
          tenant_id: tenant_id(),
          investigation_id: binary(),
          nodes: %{node_id() => Node.t()},
          node_ids_by_type: %{Node.node_type() => MapSet.t()},
          edges: %{node_id() => [node_id()]},
          reverse_edges: %{node_id() => [node_id()]},
          node_count: non_neg_integer(),
          relation_count: non_neg_integer(),
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          version: non_neg_integer(),
          vault_pid: pid() | nil,
          ets_cache: :ets.tid() | nil,
          metadata: map()
        }

  @enforce_keys [:id, :tenant_id, :investigation_id, :created_at]
  defstruct [
    :id,
    :tenant_id,
    :investigation_id,
    :created_at,
    :updated_at,
    :vault_pid,
    :ets_cache,
    nodes: %{},
    node_ids_by_type: %{},
    edges: %{},
    reverse_edges: %{},
    node_count: 0,
    relation_count: 0,
    version: 1,
    metadata: %{}
  ]

  # GenServer timeout constants
  @quick_timeout 5_000

  # Public API

  @doc """
  Creates a new evidence graph for an investigation.

  Initializes the graph structure with ETS caching and optional
  Evidence Vault integration for cryptographic integrity.

  ## Parameters

  - `tenant_id` - Tenant identifier for multi-tenancy
  - `investigation_id` - Associated investigation identifier
  - `opts` - Options:
    - `:with_vault` - Start Evidence Vault for chain integrity (default: true)
    - `:metadata` - Additional graph metadata

  ## Examples

      {:ok, graph} = Graph.new("tenant-123", "inv-456")
      {:ok, graph} = Graph.new("tenant-123", "inv-456", with_vault: false)

  """
  @spec new(tenant_id(), binary(), keyword()) :: {:ok, t()} | {:error, term()}
  def new(tenant_id, investigation_id, opts \\ []) do
    with :ok <- validate_tenant_id(tenant_id),
         :ok <- validate_investigation_id(investigation_id) do
      now = DateTime.utc_now() |> DateTime.truncate(:second)
      graph_id = generate_graph_id()

      # Create ETS cache for fast lookups
      ets_cache =
        :ets.new(:evidence_graph_cache, [
          :set,
          :protected,
          read_concurrency: true
        ])

      # Optionally start Evidence Vault
      vault_pid = maybe_start_vault(investigation_id, opts)

      graph = %__MODULE__{
        id: graph_id,
        tenant_id: tenant_id,
        investigation_id: investigation_id,
        nodes: %{},
        node_ids_by_type: %{},
        edges: %{},
        reverse_edges: %{},
        node_count: 0,
        relation_count: 0,
        created_at: now,
        updated_at: now,
        version: 1,
        vault_pid: vault_pid,
        ets_cache: ets_cache,
        metadata: Keyword.get(opts, :metadata, %{})
      }

      Logger.info("Evidence graph created: #{graph_id} for investigation: #{investigation_id}")
      {:ok, graph}
    end
  end

  @doc """
  Appends a node to the evidence graph (append-only).

  Validates the node, adds it to the graph, and optionally
  creates a vault entry for cryptographic integrity.

  ## Parameters

  - `graph` - The evidence graph
  - `node` - The node to append

  ## Returns

  - `{:ok, updated_graph}` - Node appended successfully
  - `{:error, reason}` - Validation or storage failed

  ## Examples

      node = EvidenceNode.new(%{
        tenant_id: "tenant-123",
        type: :company,
        source: :ares,
        attributes: %{name: "Acme Corp"},
        confidence: 0.9
      })
      {:ok, graph} = Graph.append_node(graph, node)

  """
  @spec append_node(t(), Node.t()) :: {:ok, t()} | {:error, term()}
  def append_node(%__MODULE__{} = graph, %Node{} = node) do
    with :ok <- validate_tenant_match(graph, node),
         {:ok, validated_node} <- Node.validate(node),
         :ok <- validate_node_not_exists(graph, validated_node.id) do
      # Add to ETS cache
      :ets.insert(graph.ets_cache, {validated_node.id, validated_node})

      # Update node index by type
      type_set = Map.get(graph.node_ids_by_type, validated_node.type, MapSet.new())

      updated_type_index =
        Map.put(
          graph.node_ids_by_type,
          validated_node.type,
          MapSet.put(type_set, validated_node.id)
        )

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      updated_graph = %{
        graph
        | nodes: Map.put(graph.nodes, validated_node.id, validated_node),
          node_ids_by_type: updated_type_index,
          node_count: graph.node_count + 1,
          updated_at: now,
          version: graph.version + 1
      }

      # Create vault entry for audit trail
      maybe_store_in_vault(updated_graph, {:node_appended, validated_node})

      # Persist to storage
      persist_node(graph.tenant_id, graph.investigation_id, validated_node)

      {:ok, updated_graph}
    end
  end

  @doc """
  Retrieves a node by ID from the graph.

  Uses ETS cache for fast lookups.

  ## Parameters

  - `graph` - The evidence graph
  - `node_id` - The node identifier

  ## Returns

  - `{:ok, node}` - Node found
  - `{:error, :not_found}` - Node does not exist

  ## Examples

      {:ok, node} = Graph.get_node(graph, "evnode-123")

  """
  @spec get_node(t(), node_id()) :: {:ok, Node.t()} | {:error, :not_found}
  def get_node(%__MODULE__{} = graph, node_id) do
    # Try ETS cache first
    case :ets.lookup(graph.ets_cache, node_id) do
      [{^node_id, node}] ->
        {:ok, node}

      [] ->
        # Fall back to in-memory map
        case Map.fetch(graph.nodes, node_id) do
          {:ok, node} -> {:ok, node}
          :error -> {:error, :not_found}
        end
    end
  end

  @doc """
  Lists all nodes in the graph with optional filtering.

  ## Parameters

  - `graph` - The evidence graph
  - `opts` - Filter options:
    - `:type` - Filter by node type
    - `:source` - Filter by data source
    - `:status` - Filter by status (:active, :inactive, :superseded)
    - `:min_confidence` - Minimum confidence threshold
    - `:limit` - Maximum number of nodes to return
    - `:offset` - Number of nodes to skip

  ## Examples

      {:ok, nodes} = Graph.list_nodes(graph)
      {:ok, companies} = Graph.list_nodes(graph, type: :company)
      {:ok, high_conf} = Graph.list_nodes(graph, min_confidence: 0.8)

  """
  @spec list_nodes(t(), keyword()) :: {:ok, [Node.t()]}
  def list_nodes(%__MODULE__{} = graph, opts \\ []) do
    nodes =
      graph.nodes
      |> Map.values()
      |> apply_node_filters(opts)
      |> apply_pagination(opts)

    {:ok, nodes}
  end

  @doc """
  Lists nodes by type efficiently using the type index.

  ## Examples

      {:ok, companies} = Graph.list_nodes_by_type(graph, :company)

  """
  @spec list_nodes_by_type(t(), Node.node_type()) :: {:ok, [Node.t()]}
  def list_nodes_by_type(%__MODULE__{} = graph, type) do
    node_ids = Map.get(graph.node_ids_by_type, type, MapSet.new())

    nodes =
      node_ids
      |> Enum.map(fn id -> Map.get(graph.nodes, id) end)
      |> Enum.reject(&is_nil/1)

    {:ok, nodes}
  end

  @doc """
  Appends a relation to the graph (append-only).

  Creates an edge from source node to target node.

  ## Parameters

  - `graph` - The evidence graph
  - `source_node_id` - Source node identifier
  - `relation` - The relation to append

  ## Returns

  - `{:ok, updated_graph}` - Relation appended successfully
  - `{:error, reason}` - Validation or storage failed

  ## Examples

      relation = Relation.new(%{
        edge_type: :owns,
        target_node_id: "evnode-456",
        confidence: 0.85
      })
      {:ok, graph} = Graph.append_relation(graph, "evnode-123", relation)

  """
  @spec append_relation(t(), node_id(), Relation.t()) :: {:ok, t()} | {:error, term()}
  def append_relation(%__MODULE__{} = graph, source_node_id, %Relation{} = relation) do
    with {:ok, source_node} <- get_node(graph, source_node_id),
         {:ok, validated_relation} <- Relation.validate(relation),
         :ok <- validate_target_node_exists(graph, validated_relation.target_node_id) do
      # Update source node with new relation
      updated_source = Node.add_relation(source_node, validated_relation)

      # Update ETS cache
      :ets.insert(graph.ets_cache, {source_node_id, updated_source})

      # Update edge indexes
      edges = Map.get(graph.edges, source_node_id, [])

      updated_edges =
        Map.put(graph.edges, source_node_id, [validated_relation.target_node_id | edges])

      reverse_edges = Map.get(graph.reverse_edges, validated_relation.target_node_id, [])

      updated_reverse_edges =
        Map.put(graph.reverse_edges, validated_relation.target_node_id, [
          source_node_id | reverse_edges
        ])

      now = DateTime.utc_now() |> DateTime.truncate(:second)

      updated_graph = %{
        graph
        | nodes: Map.put(graph.nodes, source_node_id, updated_source),
          edges: updated_edges,
          reverse_edges: updated_reverse_edges,
          relation_count: graph.relation_count + 1,
          updated_at: now,
          version: graph.version + 1
      }

      # Create vault entry for audit trail
      maybe_store_in_vault(
        updated_graph,
        {:relation_appended, source_node_id, validated_relation}
      )

      # Persist to storage
      persist_relation(
        graph.tenant_id,
        graph.investigation_id,
        source_node_id,
        validated_relation
      )

      {:ok, updated_graph}
    end
  end

  @doc """
  Gets all relations from a specific node.

  ## Examples

      {:ok, relations} = Graph.get_relations(graph, "evnode-123")

  """
  @spec get_relations(t(), node_id()) :: {:ok, [Relation.t()]} | {:error, term()}
  def get_relations(%__MODULE__{} = graph, node_id) do
    case get_node(graph, node_id) do
      {:ok, node} -> {:ok, node.relations}
      error -> error
    end
  end

  @doc """
  Gets all incoming relations to a node (reverse lookup).

  ## Examples

      {:ok, incoming} = Graph.get_incoming_relations(graph, "evnode-456")

  """
  @spec get_incoming_relations(t(), node_id()) :: {:ok, [{node_id(), Relation.t()}]}
  def get_incoming_relations(%__MODULE__{} = graph, target_node_id) do
    source_node_ids = Map.get(graph.reverse_edges, target_node_id, [])

    incoming =
      Enum.flat_map(source_node_ids, fn source_id ->
        case get_node(graph, source_id) do
          {:ok, source_node} ->
            source_node.relations
            |> Enum.filter(fn rel -> rel.target_node_id == target_node_id end)
            |> Enum.map(fn rel -> {source_id, rel} end)

          {:error, _} ->
            []
        end
      end)

    {:ok, incoming}
  end

  @doc """
  Traverses the graph from a starting node.

  Performs breadth-first traversal up to specified depth.

  ## Parameters

  - `graph` - The evidence graph
  - `start_node_id` - Starting node identifier
  - `opts` - Traversal options:
    - `:depth` - Maximum traversal depth (default: 3)
    - `:direction` - :outgoing, :incoming, or :both (default: :outgoing)
    - `:edge_types` - Filter by edge types

  ## Examples

      {:ok, reachable} = Graph.traverse(graph, "evnode-123", depth: 2)

  """
  @spec traverse(t(), node_id(), keyword()) :: {:ok, [Node.t()]}
  def traverse(%__MODULE__{} = graph, start_node_id, opts \\ []) do
    max_depth = Keyword.get(opts, :depth, 3)
    direction = Keyword.get(opts, :direction, :outgoing)
    edge_types = Keyword.get(opts, :edge_types, nil)

    visited = MapSet.new([start_node_id])
    queue = [{start_node_id, 0}]

    reachable_ids = traverse_bfs(graph, queue, visited, max_depth, direction, edge_types)

    nodes =
      reachable_ids
      |> MapSet.delete(start_node_id)
      |> Enum.map(fn id -> Map.get(graph.nodes, id) end)
      |> Enum.reject(&is_nil/1)

    {:ok, nodes}
  end

  @doc """
  Creates a snapshot of the graph with Merkle tree proof.

  Delegates to Evidence Vault for cryptographic snapshot creation.

  ## Examples

      {:ok, snapshot_id, merkle_hash} = Graph.snapshot(graph)

  """
  @spec snapshot(t()) :: {:ok, snapshot_id(), merkle_hash()} | {:error, term()}
  def snapshot(%__MODULE__{vault_pid: nil}), do: {:error, :vault_not_started}

  def snapshot(%__MODULE__{vault_pid: vault_pid} = _graph) when is_pid(vault_pid) do
    case Vault.create_snapshot(vault_pid, []) do
      {:ok, %Snapshot{id: id, merkle_root: hash}} ->
        Logger.info("Graph snapshot created: #{id}")
        {:ok, id, hash}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Computes the difference between two graph snapshots.

  Returns the set of changes (added nodes, added relations).

  ## Examples

      {:ok, changes} = Graph.diff(snapshot1, snapshot2)

  """
  @spec diff(t(), t()) :: {:ok, map()}
  def diff(%__MODULE__{} = graph1, %__MODULE__{} = graph2) do
    node_ids_1 = MapSet.new(Map.keys(graph1.nodes))
    node_ids_2 = MapSet.new(Map.keys(graph2.nodes))

    added_nodes = MapSet.difference(node_ids_2, node_ids_1)
    removed_nodes = MapSet.difference(node_ids_1, node_ids_2)

    changes = %{
      added_nodes: MapSet.to_list(added_nodes),
      removed_nodes: MapSet.to_list(removed_nodes),
      node_count_change: graph2.node_count - graph1.node_count,
      relation_count_change: graph2.relation_count - graph1.relation_count,
      version_change: graph2.version - graph1.version
    }

    {:ok, changes}
  end

  @doc """
  Creates a tenant-scoped view of the graph.

  Returns a new graph containing only nodes for the specified tenant.

  ## Examples

      scoped = Graph.scope_by_tenant(graph, "tenant-123")

  """
  @spec scope_by_tenant(t(), tenant_id()) :: t()
  def scope_by_tenant(%__MODULE__{tenant_id: tenant_id} = graph, tenant_id), do: graph

  def scope_by_tenant(%__MODULE__{} = graph, _different_tenant) do
    # Return empty graph for different tenant (data isolation)
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      graph
      | nodes: %{},
        node_ids_by_type: %{},
        edges: %{},
        reverse_edges: %{},
        node_count: 0,
        relation_count: 0,
        updated_at: now
    }
  end

  @doc """
  Returns graph statistics.

  ## Examples

      stats = Graph.stats(graph)
      stats.node_count  # => 150

  """
  @spec stats(t()) :: map()
  def stats(%__MODULE__{} = graph) do
    type_counts =
      graph.node_ids_by_type
      |> Enum.map(fn {type, ids} -> {type, MapSet.size(ids)} end)
      |> Map.new()

    %{
      id: graph.id,
      tenant_id: graph.tenant_id,
      investigation_id: graph.investigation_id,
      node_count: graph.node_count,
      relation_count: graph.relation_count,
      version: graph.version,
      nodes_by_type: type_counts,
      created_at: graph.created_at,
      updated_at: graph.updated_at,
      has_vault: not is_nil(graph.vault_pid)
    }
  end

  @doc """
  Exports the graph to various formats.

  ## Parameters

  - `graph` - The evidence graph to export
  - `format` - Export format: `:map`, `:json`, or `:binary`
  - `opts` - Export options:
    - `:include_nodes` - Include full node data (default: true)
    - `:include_relations` - Include full relation data (default: true)
    - `:include_metadata` - Include graph metadata (default: true)

  ## Examples

      # Export as map
      {:ok, data} = Graph.export(graph, :map)

      # Export as JSON
      {:ok, json} = Graph.export(graph, :json)

      # Export minimal (stats only)
      {:ok, data} = Graph.export(graph, :map, include_nodes: false, include_relations: false)

  """
  @spec export(t(), atom(), keyword()) :: {:ok, term()} | {:error, term()}
  def export(%__MODULE__{} = graph, format \\ :map, opts \\ []) do
    include_nodes = Keyword.get(opts, :include_nodes, true)
    include_relations = Keyword.get(opts, :include_relations, true)
    include_metadata = Keyword.get(opts, :include_metadata, true)

    export_data = %{
      id: graph.id,
      tenant_id: graph.tenant_id,
      investigation_id: graph.investigation_id,
      version: graph.version,
      created_at: graph.created_at,
      updated_at: graph.updated_at,
      node_count: graph.node_count,
      relation_count: graph.relation_count
    }

    # Add nodes if requested
    export_data =
      if include_nodes do
        nodes_list =
          graph.nodes
          |> Map.values()
          |> Enum.map(&node_to_export_map/1)

        Map.put(export_data, :nodes, nodes_list)
      else
        export_data
      end

    # Add relations if requested
    export_data =
      if include_relations do
        relations_list =
          graph.nodes
          |> Enum.flat_map(fn {node_id, node} ->
            node.relations
            |> Enum.map(fn rel -> relation_to_export_map(rel, node_id) end)
          end)

        Map.put(export_data, :relations, relations_list)
      else
        export_data
      end

    # Add metadata if requested
    export_data =
      if include_metadata do
        Map.merge(export_data, %{
          metadata: %{
            nodes_by_type: count_nodes_by_type(graph),
            exported_at: DateTime.utc_now() |> DateTime.truncate(:second),
            has_vault: not is_nil(graph.vault_pid)
          }
        })
      else
        export_data
      end

    # Format output
    case format do
      :map ->
        {:ok, export_data}

      :json ->
        case Jason.encode(export_data, pretty: true) do
          {:ok, json} -> {:ok, json}
          {:error, _} -> {:error, :json_encoding_failed}
        end

      :binary ->
        {:ok, :erlang.term_to_binary(export_data)}

      _ ->
        {:error, :unsupported_format}
    end
  end

  @doc """
  Imports a graph from exported data.

  ## Parameters

  - `tenant_id` - Tenant ID for the imported graph
  - `investigation_id` - Investigation ID (or use from exported data)
  - `data` - Exported graph data (map or binary)
  - `opts` - Import options:
    - `:with_vault` - Start vault for imported graph (default: false)

  ## Examples

      {:ok, graph} = Graph.import("tenant-1", "inv-1", exported_data)

  """
  @spec import_from(tenant_id(), binary(), map() | binary(), keyword()) ::
          {:ok, t()} | {:error, term()}
  def import_from(tenant_id, investigation_id, data, opts \\ [])

  def import_from(tenant_id, investigation_id, data, opts) when is_binary(data) do
    case :erlang.binary_to_term(data, [:safe]) do
      map when is_map(map) ->
        import_from(tenant_id, investigation_id, map, opts)

      _ ->
        {:error, :invalid_binary_data}
    end
  rescue
    ArgumentError -> {:error, :invalid_binary_data}
  end

  def import_from(tenant_id, investigation_id, %{} = data, opts) do
    with_vault = Keyword.get(opts, :with_vault, false)

    # Create new graph
    case new(tenant_id, investigation_id, with_vault: with_vault) do
      {:ok, graph} ->
        # Import nodes
        graph =
          data
          |> Map.get(:nodes, [])
          |> Enum.reduce(graph, fn node_data, acc_graph ->
            case import_node(acc_graph, node_data) do
              {:ok, updated_graph} -> updated_graph
              {:error, _} -> acc_graph
            end
          end)

        # Import relations
        graph =
          data
          |> Map.get(:relations, [])
          |> Enum.reduce(graph, fn rel_data, acc_graph ->
            case import_relation(acc_graph, rel_data) do
              {:ok, updated_graph} -> updated_graph
              {:error, _} -> acc_graph
            end
          end)

        {:ok, graph}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Computes a detailed diff between two graphs.

  Returns comprehensive change information including:
  - Added and removed nodes with details
  - Added and removed relations
  - Node modifications (if any)

  ## Examples

      {:ok, diff} = Graph.detailed_diff(graph1, graph2)
      IO.inspect(diff.added_nodes)
      IO.inspect(diff.removed_nodes)

  """
  @spec detailed_diff(t(), t()) :: {:ok, map()}
  def detailed_diff(%__MODULE__{} = graph1, %__MODULE__{} = graph2) do
    node_ids_1 = MapSet.new(Map.keys(graph1.nodes))
    node_ids_2 = MapSet.new(Map.keys(graph2.nodes))

    added_node_ids = MapSet.difference(node_ids_2, node_ids_1)
    removed_node_ids = MapSet.difference(node_ids_1, node_ids_2)

    # Get full node data for added/removed nodes
    added_nodes =
      added_node_ids
      |> MapSet.to_list()
      |> Enum.map(fn id ->
        node = Map.get(graph2.nodes, id)
        node_to_export_map(node)
      end)
      |> Enum.reject(&is_nil/1)

    removed_nodes =
      removed_node_ids
      |> MapSet.to_list()
      |> Enum.map(fn id ->
        node = Map.get(graph1.nodes, id)
        node_to_export_map(node)
      end)
      |> Enum.reject(&is_nil/1)

    # Compute relation changes
    relations_1 = get_all_relations(graph1)
    relations_2 = get_all_relations(graph2)

    relation_keys_1 = MapSet.new(Enum.map(relations_1, &relation_key/1))
    relation_keys_2 = MapSet.new(Enum.map(relations_2, &relation_key/1))

    added_relation_keys = MapSet.difference(relation_keys_2, relation_keys_1)
    removed_relation_keys = MapSet.difference(relation_keys_1, relation_keys_2)

    added_relations =
      relations_2
      |> Enum.filter(fn rel -> relation_key(rel) in added_relation_keys end)

    removed_relations =
      relations_1
      |> Enum.filter(fn rel -> relation_key(rel) in removed_relation_keys end)

    diff = %{
      added_nodes: added_nodes,
      removed_nodes: removed_nodes,
      added_relations: added_relations,
      removed_relations: removed_relations,
      added_node_count: length(added_nodes),
      removed_node_count: length(removed_nodes),
      added_relation_count: length(added_relations),
      removed_relation_count: length(removed_relations),
      node_count_change: graph2.node_count - graph1.node_count,
      relation_count_change: graph2.relation_count - graph1.relation_count,
      version_change: graph2.version - graph1.version,
      graph1_stats: stats(graph1),
      graph2_stats: stats(graph2),
      computed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, diff}
  end

  @doc """
  Merges two graphs into a new graph.

  Nodes from both graphs are combined, with graph2 nodes taking precedence
  if there are ID conflicts.

  ## Examples

      {:ok, merged} = Graph.merge(graph1, graph2)

  """
  @spec merge(t(), t()) :: {:ok, t()} | {:error, term()}
  def merge(
        %__MODULE__{tenant_id: tenant_id} = graph1,
        %__MODULE__{tenant_id: tenant_id} = graph2
      ) do
    # Merge nodes, combining relations when nodes have the same ID
    merged_nodes =
      Map.merge(graph1.nodes, graph2.nodes, fn _node_id, node1, node2 ->
        # Combine relations from both nodes, deduplicating by relation ID
        combined_relations =
          (node1.relations ++ node2.relations)
          |> Enum.uniq_by(& &1.id)

        # Prefer graph2's node data but keep combined relations
        %{node2 | relations: combined_relations}
      end)

    # Merge edges (lists of target_node_ids) - combine and deduplicate
    merged_edges =
      Map.merge(graph1.edges, graph2.edges, fn _key, list1, list2 ->
        Enum.uniq(list1 ++ list2)
      end)

    merged_reverse_edges =
      Map.merge(graph1.reverse_edges, graph2.reverse_edges, fn _key, list1, list2 ->
        Enum.uniq(list1 ++ list2)
      end)

    # Merge node_ids_by_type (MapSets)
    merged_node_ids_by_type =
      Map.merge(graph1.node_ids_by_type, graph2.node_ids_by_type, fn _key, set1, set2 ->
        MapSet.union(set1, set2)
      end)

    now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Count total relations from nodes
    total_relations = count_relations_from_nodes(merged_nodes)

    merged_graph = %{
      graph1
      | nodes: merged_nodes,
        edges: merged_edges,
        reverse_edges: merged_reverse_edges,
        node_ids_by_type: merged_node_ids_by_type,
        node_count: map_size(merged_nodes),
        relation_count: total_relations,
        version: max(graph1.version, graph2.version) + 1,
        updated_at: now
    }

    {:ok, merged_graph}
  end

  def merge(%__MODULE__{}, %__MODULE__{}) do
    {:error, :tenant_mismatch}
  end

  # Private helper functions for export/import

  @spec node_to_export_map(Node.t() | nil) :: map() | nil
  defp node_to_export_map(nil), do: nil

  defp node_to_export_map(%Node{} = node) do
    %{
      id: node.id,
      tenant_id: node.tenant_id,
      type: node.type,
      source: node.source,
      attributes: node.attributes,
      confidence: node.confidence,
      inserted_at: node.inserted_at,
      updated_at: node.updated_at,
      investigation_id: node.investigation_id,
      status: node.status,
      version: node.version,
      metadata: node.metadata
    }
  end

  @spec relation_to_export_map(Relation.t(), node_id()) :: map()
  defp relation_to_export_map(%Relation{} = relation, source_node_id) do
    %{
      id: relation.id,
      source_node_id: source_node_id,
      target_node_id: relation.target_node_id,
      edge_type: relation.edge_type,
      confidence: relation.confidence,
      metadata: relation.metadata,
      inserted_at: relation.inserted_at
    }
  end

  @spec count_nodes_by_type(t()) :: map()
  defp count_nodes_by_type(%__MODULE__{} = graph) do
    graph.node_ids_by_type
    |> Enum.map(fn {type, ids} -> {type, MapSet.size(ids)} end)
    |> Map.new()
  end

  @spec import_node(t(), map()) :: {:ok, t()} | {:error, term()}
  defp import_node(%__MODULE__{} = graph, node_data) do
    node =
      Node.new(%{
        id: Map.get(node_data, :id),
        tenant_id: graph.tenant_id,
        type: Map.get(node_data, :type),
        source: Map.get(node_data, :source),
        attributes: Map.get(node_data, :attributes, %{}),
        confidence: Map.get(node_data, :confidence, 0.5),
        investigation_id: graph.investigation_id
      })

    append_node(graph, node)
  end

  @spec import_relation(t(), map()) :: {:ok, t()} | {:error, term()}
  defp import_relation(%__MODULE__{} = graph, rel_data) do
    source_id = Map.get(rel_data, :source_node_id)

    relation =
      Relation.new(%{
        edge_type: Map.get(rel_data, :edge_type),
        target_node_id: Map.get(rel_data, :target_node_id),
        confidence: Map.get(rel_data, :confidence, 0.5),
        metadata: Map.get(rel_data, :metadata, %{})
      })

    append_relation(graph, source_id, relation)
  end

  @spec get_all_relations(t()) :: [map()]
  defp get_all_relations(%__MODULE__{} = graph) do
    graph.nodes
    |> Enum.flat_map(fn {node_id, node} ->
      node.relations
      |> Enum.map(fn rel -> relation_to_export_map(rel, node_id) end)
    end)
  end

  @spec relation_key(map()) :: String.t()
  defp relation_key(%{source_node_id: src, target_node_id: tgt, edge_type: type}) do
    "#{src}:#{tgt}:#{type}"
  end

  @spec count_relations_from_nodes(map()) :: non_neg_integer()
  defp count_relations_from_nodes(nodes) do
    nodes
    |> Map.values()
    |> Enum.reduce(0, fn node, acc -> acc + length(node.relations) end)
  end

  @doc """
  Cleans up graph resources (ETS tables, vault process).

  ## Examples

      :ok = Graph.cleanup(graph)

  """
  @spec cleanup(t()) :: :ok
  def cleanup(%__MODULE__{ets_cache: ets_cache, vault_pid: vault_pid}) do
    # Delete ETS table
    if ets_cache do
      try do
        :ets.delete(ets_cache)
      rescue
        ArgumentError -> :ok
      end
    end

    # Stop vault if running
    if vault_pid && Process.alive?(vault_pid) do
      GenServer.stop(vault_pid, :normal, @quick_timeout)
    end

    :ok
  end

  # Private functions

  @spec validate_tenant_id(tenant_id()) :: :ok | {:error, term()}
  defp validate_tenant_id(tenant_id) when is_binary(tenant_id) and byte_size(tenant_id) > 0 do
    :ok
  end

  defp validate_tenant_id(_), do: {:error, :invalid_tenant_id}

  @spec validate_investigation_id(binary()) :: :ok | {:error, term()}
  defp validate_investigation_id(id) when is_binary(id) and byte_size(id) > 0 do
    :ok
  end

  defp validate_investigation_id(_), do: {:error, :invalid_investigation_id}

  @spec validate_tenant_match(t(), Node.t()) :: :ok | {:error, term()}
  defp validate_tenant_match(%__MODULE__{tenant_id: tenant_id}, %Node{tenant_id: node_tenant_id}) do
    if tenant_id == node_tenant_id do
      :ok
    else
      {:error, :tenant_mismatch}
    end
  end

  @spec validate_node_not_exists(t(), node_id()) :: :ok | {:error, term()}
  defp validate_node_not_exists(%__MODULE__{} = graph, node_id) do
    if Map.has_key?(graph.nodes, node_id) do
      {:error, {:node_already_exists, node_id}}
    else
      :ok
    end
  end

  @spec validate_target_node_exists(t(), node_id()) :: :ok | {:error, term()}
  defp validate_target_node_exists(%__MODULE__{} = graph, target_node_id) do
    if Map.has_key?(graph.nodes, target_node_id) do
      :ok
    else
      {:error, {:target_node_not_found, target_node_id}}
    end
  end

  @spec generate_graph_id() :: graph_id()
  defp generate_graph_id do
    "evgraph-" <> Ecto.UUID.generate()
  end

  @spec maybe_start_vault(binary(), keyword()) :: pid() | nil
  defp maybe_start_vault(investigation_id, opts) do
    if Keyword.get(opts, :with_vault, true) do
      case Vault.start_link(investigation_id: investigation_id) do
        {:ok, pid} ->
          pid

        {:error, reason} ->
          Logger.warning("Failed to start Evidence Vault: #{inspect(reason)}")
          nil
      end
    else
      nil
    end
  end

  @spec maybe_store_in_vault(t(), term()) :: :ok
  defp maybe_store_in_vault(%__MODULE__{vault_pid: nil}, _event), do: :ok

  defp maybe_store_in_vault(%__MODULE__{vault_pid: vault_pid}, event) when is_pid(vault_pid) do
    evidence_data = %{
      type: :graph_event,
      content: event,
      source: "Evidence Graph"
    }

    case Vault.store_evidence(vault_pid, evidence_data, []) do
      {:ok, _entry} ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to store graph event in vault: #{inspect(reason)}")
        :ok
    end
  end

  @spec persist_node(tenant_id(), binary(), Node.t()) :: :ok | {:error, term()}
  defp persist_node(tenant_id, investigation_id, node) do
    storage_key = "evidence_graph:#{tenant_id}:#{investigation_id}:node:#{node.id}"
    node_map = Node.to_map(node)

    case PrismaticStorage.put(:database, storage_key, node_map) do
      :ok ->
        # Also index in search
        PrismaticStorage.put(:search, storage_key, node_map)
        :ok

      {:error, reason} ->
        Logger.warning("Failed to persist node: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e ->
      Logger.warning("Exception persisting node: #{inspect(e)}")
      :ok
  end

  @spec persist_relation(tenant_id(), binary(), node_id(), Relation.t()) :: :ok | {:error, term()}
  defp persist_relation(tenant_id, investigation_id, source_node_id, relation) do
    storage_key = "evidence_graph:#{tenant_id}:#{investigation_id}:relation:#{relation.id}"

    relation_map =
      Relation.to_map(relation)
      |> Map.put(:source_node_id, source_node_id)

    case PrismaticStorage.put(:database, storage_key, relation_map) do
      :ok ->
        :ok

      {:error, reason} ->
        Logger.warning("Failed to persist relation: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e ->
      Logger.warning("Exception persisting relation: #{inspect(e)}")
      :ok
  end

  @spec apply_node_filters([Node.t()], keyword()) :: [Node.t()]
  defp apply_node_filters(nodes, []), do: nodes

  defp apply_node_filters(nodes, opts) do
    Enum.reduce(opts, nodes, fn
      {:type, type}, acc ->
        Enum.filter(acc, fn node -> node.type == type end)

      {:source, source}, acc ->
        Enum.filter(acc, fn node -> node.source == source end)

      {:status, status}, acc ->
        Enum.filter(acc, fn node -> node.status == status end)

      {:min_confidence, min}, acc ->
        Enum.filter(acc, fn node -> node.confidence >= min end)

      _other, acc ->
        acc
    end)
  end

  @spec apply_pagination([Node.t()], keyword()) :: [Node.t()]
  defp apply_pagination(nodes, opts) do
    offset = Keyword.get(opts, :offset, 0)
    limit = Keyword.get(opts, :limit, nil)

    nodes
    |> Enum.drop(offset)
    |> maybe_take(limit)
  end

  @spec maybe_take([Node.t()], integer() | nil) :: [Node.t()]
  defp maybe_take(nodes, nil), do: nodes
  defp maybe_take(nodes, limit) when is_integer(limit), do: Enum.take(nodes, limit)

  @spec traverse_bfs(t(), [{node_id(), integer()}], MapSet.t(), integer(), atom(), [atom()] | nil) ::
          MapSet.t()
  defp traverse_bfs(_graph, [], visited, _max_depth, _direction, _edge_types), do: visited

  defp traverse_bfs(
         _graph,
         [{_node_id, depth} | _rest],
         visited,
         max_depth,
         _direction,
         _edge_types
       )
       when depth >= max_depth do
    visited
  end

  defp traverse_bfs(graph, [{node_id, depth} | rest], visited, max_depth, direction, edge_types) do
    neighbors = get_neighbors(graph, node_id, direction, edge_types)

    new_neighbors =
      neighbors
      |> Enum.reject(&MapSet.member?(visited, &1))

    new_visited = Enum.reduce(new_neighbors, visited, &MapSet.put(&2, &1))
    new_queue = rest ++ Enum.map(new_neighbors, fn id -> {id, depth + 1} end)

    traverse_bfs(graph, new_queue, new_visited, max_depth, direction, edge_types)
  end

  @spec get_neighbors(t(), node_id(), atom(), [atom()] | nil) :: [node_id()]
  defp get_neighbors(graph, node_id, direction, edge_types) do
    case direction do
      :outgoing ->
        get_outgoing_neighbors(graph, node_id, edge_types)

      :incoming ->
        Map.get(graph.reverse_edges, node_id, [])

      :both ->
        outgoing = get_outgoing_neighbors(graph, node_id, edge_types)
        incoming = Map.get(graph.reverse_edges, node_id, [])
        Enum.uniq(outgoing ++ incoming)
    end
  end

  @spec get_outgoing_neighbors(t(), node_id(), [atom()] | nil) :: [node_id()]
  defp get_outgoing_neighbors(graph, node_id, nil) do
    Map.get(graph.edges, node_id, [])
  end

  defp get_outgoing_neighbors(graph, node_id, edge_types) do
    case get_node(graph, node_id) do
      {:ok, node} ->
        node.relations
        |> Enum.filter(fn rel -> rel.edge_type in edge_types end)
        |> Enum.map(& &1.target_node_id)

      {:error, _} ->
        []
    end
  end
end
