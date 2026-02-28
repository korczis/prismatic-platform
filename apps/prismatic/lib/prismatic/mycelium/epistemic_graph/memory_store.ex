defmodule Prismatic.Mycelium.EpistemicGraph.MemoryStore do
  @moduledoc """
  In-memory ETS-based implementation of the Epistemic Graph.

  Provides high-performance storage and retrieval of nodes and edges using
  Erlang Term Storage (ETS). This implementation is suitable for development,
  testing, and production scenarios where graph data fits in memory.

  ## Storage Structure

  - Nodes table: `:epistemic_nodes` - `{node_id, %Node{}}`
  - Edges table: `:epistemic_edges` - `{{from_id, to_id, relation}, %Edge{}}`
  - Index tables for efficient queries:
    - `:epistemic_nodes_by_type` - `{type, node_id}`
    - `:epistemic_nodes_by_source` - `{source, node_id}`
    - `:epistemic_edges_from` - `{from_id, to_id, relation}`
    - `:epistemic_edges_to` - `{to_id, from_id, relation}`

  ## Concurrency

  All ETS tables use `:public` access and `:set` type with concurrent read/write
  semantics. Operations are atomic but not transactional across multiple tables.

  ## Examples

      # Initialize tables (typically done at application startup)
      MemoryStore.init()

      # Insert a node
      {:ok, node} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.9)

      # Query nodes
      {:ok, beliefs} = MemoryStore.list_nodes(%{type: :belief})

      # Link nodes
      {:ok, edge} = MemoryStore.link_nodes(obs_id, belief_id, :supports, 0.8)
  """

  @behaviour Prismatic.Mycelium.EpistemicGraph

  alias Prismatic.Mycelium.EpistemicGraph.{Node, Edge}

  @nodes_table :epistemic_nodes
  @edges_table :epistemic_edges
  @nodes_by_type_table :epistemic_nodes_by_type
  @nodes_by_source_table :epistemic_nodes_by_source
  @edges_from_table :epistemic_edges_from
  @edges_to_table :epistemic_edges_to

  @doc """
  Initializes all ETS tables for the epistemic graph.

  Creates the following tables:
  - `:epistemic_nodes` - Primary node storage
  - `:epistemic_edges` - Primary edge storage
  - `:epistemic_nodes_by_type` - Type index (bag)
  - `:epistemic_nodes_by_source` - Source index (bag)
  - `:epistemic_edges_from` - Outgoing edges index (bag)
  - `:epistemic_edges_to` - Incoming edges index (bag)

  This function is idempotent and safe to call multiple times.

  ## Returns

  - `:ok`
  """
  @spec init() :: :ok
  def init do
    # Primary tables
    :ets.new(@nodes_table, [:set, :public, :named_table, read_concurrency: true])
    :ets.new(@edges_table, [:set, :public, :named_table, read_concurrency: true])

    # Index tables (bag type for multiple entries per key)
    :ets.new(@nodes_by_type_table, [:bag, :public, :named_table, read_concurrency: true])
    :ets.new(@nodes_by_source_table, [:bag, :public, :named_table, read_concurrency: true])
    :ets.new(@edges_from_table, [:bag, :public, :named_table, read_concurrency: true])
    :ets.new(@edges_to_table, [:bag, :public, :named_table, read_concurrency: true])

    :ok
  rescue
    ArgumentError ->
      # Tables already exist
      :ok
  end

  @doc """
  Clears all data from epistemic graph tables.

  Useful for testing and development. Does not delete the tables themselves.

  ## Returns

  - `:ok`
  """
  @spec clear() :: :ok
  def clear do
    :ets.delete_all_objects(@nodes_table)
    :ets.delete_all_objects(@edges_table)
    :ets.delete_all_objects(@nodes_by_type_table)
    :ets.delete_all_objects(@nodes_by_source_table)
    :ets.delete_all_objects(@edges_from_table)
    :ets.delete_all_objects(@edges_to_table)
    :ok
  end

  @impl true
  @spec insert_node(term(), term(), term()) :: {:ok, term()} | {:error, term()}
  def insert_node(type, content, opts \\ []) do
    with {:ok, node} <- Node.new(type, content, opts) do
      # Insert into primary table
      :ets.insert(@nodes_table, {node.id, node})

      # Insert into indexes
      :ets.insert(@nodes_by_type_table, {node.type, node.id})

      if node.source do
        :ets.insert(@nodes_by_source_table, {node.source, node.id})
      end

      {:ok, node}
    end
  end

  @impl true
  @spec link_nodes(term(), term(), term(), term()) :: term()
  def link_nodes(from_id, to_id, relation, weight \\ 1.0, meta \\ %{}) do
    with {:ok, _from_node} <- get_node(from_id),
         {:ok, _to_node} <- get_node(to_id),
         {:ok, edge} <- Edge.new(from_id, to_id, relation, weight: weight, metadata: meta) do
      # Insert into primary table
      edge_key = {edge.from, edge.to, edge.relation}
      :ets.insert(@edges_table, {edge_key, edge})

      # Insert into indexes
      :ets.insert(@edges_from_table, {edge.from, edge.to, edge.relation})
      :ets.insert(@edges_to_table, {edge.to, edge.from, edge.relation})

      {:ok, edge}
    else
      {:error, :not_found} -> {:error, :node_not_found}
      error -> error
    end
  end

  @impl true
  @spec get_node(term()) :: {:ok, term()} | {:error, term()}
  def get_node(id) do
    case :ets.lookup(@nodes_table, id) do
      [{^id, node}] -> {:ok, node}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError ->
      {:error, :not_found}
  end

  @impl true
  @spec get_edges(term()) :: {:ok, term()} | {:error, term()}
  def get_edges(node_id) do
    # Get outgoing edges
    outgoing =
      @edges_from_table
      |> :ets.lookup(node_id)
      |> Enum.flat_map(fn {_from, to, relation} ->
        case :ets.lookup(@edges_table, {node_id, to, relation}) do
          [{_, edge}] -> [edge]
          _ -> []
        end
      end)

    # Get incoming edges
    incoming =
      @edges_to_table
      |> :ets.lookup(node_id)
      |> Enum.flat_map(fn {_to, from, relation} ->
        case :ets.lookup(@edges_table, {from, node_id, relation}) do
          [{_, edge}] -> [edge]
          _ -> []
        end
      end)

    {:ok, outgoing ++ incoming}
  rescue
    ArgumentError ->
      {:ok, []}
  end

  @impl true
  @spec list_nodes(term()) :: list()
  def list_nodes(filters \\ %{}) do
    nodes =
      case filters do
        %{type: type} when not is_nil(type) ->
          @nodes_by_type_table
          |> :ets.lookup(type)
          |> Enum.flat_map(fn {_type, node_id} ->
            case :ets.lookup(@nodes_table, node_id) do
              [{_, node}] -> [node]
              _ -> []
            end
          end)

        %{source: source} when not is_nil(source) ->
          @nodes_by_source_table
          |> :ets.lookup(source)
          |> Enum.flat_map(fn {_source, node_id} ->
            case :ets.lookup(@nodes_table, node_id) do
              [{_, node}] -> [node]
              _ -> []
            end
          end)

        _ ->
          @nodes_table
          |> :ets.tab2list()
          |> Enum.map(fn {_id, node} -> node end)
      end

    # Apply additional filters
    filtered_nodes =
      nodes
      |> filter_by_confidence(Map.get(filters, :min_confidence))
      |> filter_by_entropy(Map.get(filters, :max_entropy))
      |> filter_by_context(Map.get(filters, :context))
      |> filter_by_timestamp(Map.get(filters, :since))

    {:ok, filtered_nodes}
  rescue
    ArgumentError ->
      {:ok, []}
  end

  @impl true
  @spec delete_node(term()) :: :ok | {:error, term()}
  def delete_node(id) do
    case get_node(id) do
      {:ok, node} ->
        # Delete all connected edges
        {:ok, edges} = get_edges(id)

        Enum.each(edges, fn edge ->
          edge_key = {edge.from, edge.to, edge.relation}
          :ets.delete(@edges_table, edge_key)
          :ets.delete_object(@edges_from_table, {edge.from, edge.to, edge.relation})
          :ets.delete_object(@edges_to_table, {edge.to, edge.from, edge.relation})
        end)

        # Delete node from indexes
        :ets.delete_object(@nodes_by_type_table, {node.type, id})

        if node.source do
          :ets.delete_object(@nodes_by_source_table, {node.source, id})
        end

        # Delete node
        :ets.delete(@nodes_table, id)
        :ok

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  @impl true
  @spec update_confidence(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_confidence(id, new_confidence) do
    with {:ok, node} <- get_node(id),
         {:ok, updated_node} <- Node.update_confidence(node, new_confidence) do
      :ets.insert(@nodes_table, {id, updated_node})
      {:ok, updated_node}
    end
  end

  @doc """
  Returns statistics about the epistemic graph.

  ## Returns

  Map with the following keys:
  - `:node_count` - Total number of nodes
  - `:edge_count` - Total number of edges
  - `:nodes_by_type` - Map of node counts per type
  - `:edges_by_relation` - Map of edge counts per relation

  ## Examples

      iex> MemoryStore.stats()
      %{
        node_count: 42,
        edge_count: 87,
        nodes_by_type: %{belief: 15, observation: 20, ...},
        edges_by_relation: %{supports: 40, contradicts: 5, ...}
      }
  """
  @spec stats() :: map()
  def stats do
    nodes = :ets.tab2list(@nodes_table)
    edges = :ets.tab2list(@edges_table)

    nodes_by_type =
      nodes
      |> Enum.map(fn {_id, node} -> node.type end)
      |> Enum.frequencies()

    edges_by_relation =
      edges
      |> Enum.map(fn {_key, edge} -> edge.relation end)
      |> Enum.frequencies()

    %{
      node_count: length(nodes),
      edge_count: length(edges),
      nodes_by_type: nodes_by_type,
      edges_by_relation: edges_by_relation
    }
  end

  # Private filter functions

  defp filter_by_confidence(nodes, nil), do: nodes

  defp filter_by_confidence(nodes, min_confidence) do
    Enum.filter(nodes, fn node -> node.confidence >= min_confidence end)
  end

  defp filter_by_entropy(nodes, nil), do: nodes

  defp filter_by_entropy(nodes, max_entropy) do
    Enum.filter(nodes, fn node -> node.entropy <= max_entropy end)
  end

  defp filter_by_context(nodes, nil), do: nodes

  defp filter_by_context(nodes, context) do
    Enum.filter(nodes, fn node -> node.context == context end)
  end

  defp filter_by_timestamp(nodes, nil), do: nodes

  defp filter_by_timestamp(nodes, since) do
    Enum.filter(nodes, fn node ->
      DateTime.compare(node.timestamp, since) in [:gt, :eq]
    end)
  end
end
