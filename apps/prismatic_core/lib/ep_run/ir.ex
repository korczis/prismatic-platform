defmodule IRNode.V1 do
  @moduledoc """
  Version 1 of the IRNode data structure for epistemic intermediate representation.

  Represents a single node in the epistemic reasoning graph with enforced
  kind constraints and metadata support.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:id, :kind, :text]
  defstruct [:id, :kind, :text, meta: %{}]

  @type t :: %__MODULE__{
          id: String.t(),
          kind: :query | :evidence | :synthesis,
          text: String.t(),
          meta: map()
        }

  @doc """
  Smart constructor for IRNode.V1.

  Validates all fields and ensures invariants:
  - id must be a non-empty binary string
  - kind must be one of: :query, :evidence, :synthesis
  - text must be a non-empty binary string
  - meta must be a map (defaults to empty map)

  ## Examples

      iex> IRNode.V1.new(%{
      ...>   id: "node_001",
      ...>   kind: :query,
      ...>   text: "What is the capital of France?",
      ...>   meta: %{source: "user_input"}
      ...> })
      {:ok, %IRNode.V1{
        id: "node_001",
        kind: :query,
        text: "What is the capital of France?",
        meta: %{source: "user_input"}
      }}

      iex> IRNode.V1.new(%{id: "", kind: :query, text: "test"})
      {:error, {:invalid, :id, :empty}}

      iex> IRNode.V1.new(%{id: "test", kind: :invalid, text: "test"})
      {:error, {:invalid, :kind, :unsupported}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, id} <- validate_id(attrs),
         {:ok, kind} <- validate_kind(attrs),
         {:ok, text} <- validate_text(attrs),
         {:ok, meta} <- validate_meta(attrs) do
      node = %__MODULE__{
        id: id,
        kind: kind,
        text: text,
        meta: meta
      }

      {:ok, node}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  # Private validation functions

  @spec validate_id(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_id(%{id: id}) when is_valid_node_id(id) do
    {:ok, id}
  end

  defp validate_id(%{id: id}) when is_binary(id) do
    {:error, Error.invalid(:id, :empty)}
  end

  defp validate_id(%{id: _id}) do
    {:error, Error.invalid(:id, :not_binary)}
  end

  defp validate_id(%{}) do
    {:error, Error.invalid(:id, :missing)}
  end

  @spec validate_kind(map()) :: {:ok, atom()} | {:error, Error.ep_error()}
  defp validate_kind(%{kind: kind}) when is_valid_node_kind(kind) do
    {:ok, kind}
  end

  defp validate_kind(%{kind: kind}) when is_atom(kind) do
    {:error, Error.invalid(:kind, :unsupported)}
  end

  defp validate_kind(%{kind: _kind}) do
    {:error, Error.invalid(:kind, :not_atom)}
  end

  defp validate_kind(%{}) do
    {:error, Error.invalid(:kind, :missing)}
  end

  @spec validate_text(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_text(%{text: text}) when is_nonempty_bin(text) do
    {:ok, text}
  end

  defp validate_text(%{text: text}) when is_binary(text) do
    {:error, Error.invalid(:text, :empty)}
  end

  defp validate_text(%{text: _text}) do
    {:error, Error.invalid(:text, :not_binary)}
  end

  defp validate_text(%{}) do
    {:error, Error.invalid(:text, :missing)}
  end

  @spec validate_meta(map()) :: {:ok, map()} | {:error, Error.ep_error()}
  defp validate_meta(%{meta: meta}) when is_map(meta) do
    {:ok, meta}
  end

  defp validate_meta(%{meta: _meta}) do
    {:error, Error.invalid(:meta, :not_map)}
  end

  defp validate_meta(%{}) do
    {:ok, %{}}
  end
end

defmodule IREdge.V1 do
  @moduledoc """
  Version 1 of the IREdge data structure for epistemic intermediate representation.

  Represents a directed edge between nodes in the epistemic reasoning graph
  with relationship type constraints.
  """

  import EpRun.Guards

  alias EpRun.Error

  @enforce_keys [:from, :to, :kind]
  defstruct [:from, :to, :kind]

  @type t :: %__MODULE__{
          from: String.t(),
          to: String.t(),
          kind: :supports | :contradicts | :derives
        }

  @doc """
  Smart constructor for IREdge.V1.

  Validates all fields and ensures invariants:
  - from must be a non-empty binary string (node ID)
  - to must be a non-empty binary string (node ID)
  - kind must be one of: :supports, :contradicts, :derives
  - from and to must be different (no self-loops)

  ## Examples

      iex> IREdge.V1.new(%{
      ...>   from: "node_001",
      ...>   to: "node_002",
      ...>   kind: :supports
      ...> })
      {:ok, %IREdge.V1{
        from: "node_001",
        to: "node_002",
        kind: :supports
      }}

      iex> IREdge.V1.new(%{from: "node_001", to: "node_001", kind: :supports})
      {:error, {:invalid, :edge, :self_loop}}

      iex> IREdge.V1.new(%{from: "test", to: "test2", kind: :invalid})
      {:error, {:invalid, :kind, :unsupported}}
  """
  @spec new(map()) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(attrs) when is_map(attrs) do
    with {:ok, from} <- validate_from(attrs),
         {:ok, to} <- validate_to(attrs),
         {:ok, kind} <- validate_kind(attrs),
         :ok <- validate_no_self_loop(from, to) do
      edge = %__MODULE__{
        from: from,
        to: to,
        kind: kind
      }

      {:ok, edge}
    end
  end

  @spec new(term()) :: t()
  def new(_attrs) do
    {:error, Error.invalid(:attrs, :not_map)}
  end

  # Private validation functions

  @spec validate_from(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_from(%{from: from}) when is_valid_node_id(from) do
    {:ok, from}
  end

  defp validate_from(%{from: from}) when is_binary(from) do
    {:error, Error.invalid(:from, :empty)}
  end

  defp validate_from(%{from: _from}) do
    {:error, Error.invalid(:from, :not_binary)}
  end

  defp validate_from(%{}) do
    {:error, Error.invalid(:from, :missing)}
  end

  @spec validate_to(map()) :: {:ok, String.t()} | {:error, Error.ep_error()}
  defp validate_to(%{to: to}) when is_valid_node_id(to) do
    {:ok, to}
  end

  defp validate_to(%{to: to}) when is_binary(to) do
    {:error, Error.invalid(:to, :empty)}
  end

  defp validate_to(%{to: _to}) do
    {:error, Error.invalid(:to, :not_binary)}
  end

  defp validate_to(%{}) do
    {:error, Error.invalid(:to, :missing)}
  end

  @spec validate_kind(map()) :: {:ok, atom()} | {:error, Error.ep_error()}
  defp validate_kind(%{kind: kind}) when is_valid_edge_kind(kind) do
    {:ok, kind}
  end

  defp validate_kind(%{kind: kind}) when is_atom(kind) do
    {:error, Error.invalid(:kind, :unsupported)}
  end

  defp validate_kind(%{kind: _kind}) do
    {:error, Error.invalid(:kind, :not_atom)}
  end

  defp validate_kind(%{}) do
    {:error, Error.invalid(:kind, :missing)}
  end

  @spec validate_no_self_loop(String.t(), String.t()) :: :ok | {:error, Error.ep_error()}
  defp validate_no_self_loop(from, to) when from == to do
    {:error, Error.invalid(:edge, :self_loop)}
  end

  defp validate_no_self_loop(_from, _to) do
    :ok
  end
end

defmodule IR.V1 do
  @moduledoc """
  Version 1 of the IR (Intermediate Representation) data structure.

  Represents a complete epistemic reasoning graph with nodes and edges,
  including validation for graph integrity (acyclicity, endpoint existence).
  """

  alias EpRun.Error
  alias IREdge.V1, as: IREdge
  alias IRNode.V1, as: IRNode

  @enforce_keys [:nodes, :edges]
  defstruct [:nodes, :edges]

  @type t :: %__MODULE__{
          nodes: [IRNode.t()],
          edges: [IREdge.t()]
        }

  @doc """
  Smart constructor for IR.V1.

  Validates graph structure and ensures invariants:
  - All nodes must be valid IRNode.V1 structs
  - All edges must be valid IREdge.V1 structs
  - All edge endpoints must reference existing nodes
  - Graph must be acyclic
  - No duplicate node IDs

  ## Examples

      iex> {:ok, node1} = IRNode.V1.new(%{id: "n1", kind: :query, text: "Q1"})
      iex> {:ok, node2} = IRNode.V1.new(%{id: "n2", kind: :evidence, text: "E1"})
      iex> {:ok, edge1} = IREdge.V1.new(%{from: "n1", to: "n2", kind: :supports})
      iex> {:ok, %IR.V1{}} = IR.V1.new([node1, node2], [edge1])
      iex> true
      true

      iex> {:ok, node1} = IRNode.V1.new(%{id: "n1", kind: :query, text: "Q1"})
      iex> {:ok, edge1} = IREdge.V1.new(%{from: "n1", to: "n_missing", kind: :supports})
      iex> IR.V1.new([node1], [edge1])
      {:error, {:invalid, :edges, :dangling}}
  """
  @spec new([IRNode.t()], [IREdge.t()]) :: {:ok, t()} | {:error, Error.ep_error()}
  def new(nodes, edges) when is_list(nodes) and is_list(edges) do
    with :ok <- validate_nodes(nodes),
         :ok <- validate_edges(edges),
         :ok <- validate_unique_node_ids(nodes),
         :ok <- validate_edge_endpoints(nodes, edges),
         :ok <- validate_acyclic(edges) do
      ir = %__MODULE__{
        nodes: nodes,
        edges: edges
      }

      {:ok, ir}
    end
  end

  @spec new(term(), term()) :: t()
  def new(_nodes, _edges) do
    {:error, Error.invalid(:ir, :invalid_structure)}
  end

  @doc """
  Gets all node IDs in the IR.

  ## Examples

      iex> {:ok, node1} = IRNode.V1.new(%{id: "n1", kind: :query, text: "Q1"})
      iex> {:ok, node2} = IRNode.V1.new(%{id: "n2", kind: :evidence, text: "E1"})
      iex> {:ok, ir} = IR.V1.new([node1, node2], [])
      iex> IR.V1.node_ids(ir)
      ["n1", "n2"]
  """
  @spec node_ids(t()) :: [String.t()]
  def node_ids(%__MODULE__{nodes: nodes}) do
    Enum.map(nodes, & &1.id)
  end

  @doc """
  Finds a node by ID.

  ## Examples

      iex> {:ok, node1} = IRNode.V1.new(%{id: "n1", kind: :query, text: "Q1"})
      iex> {:ok, ir} = IR.V1.new([node1], [])
      iex> {:ok, found} = IR.V1.find_node(ir, "n1")
      iex> found.id
      "n1"

      iex> {:ok, ir} = IR.V1.new([], [])
      iex> IR.V1.find_node(ir, "missing")
      {:error, :not_found}
  """
  @spec find_node(t(), String.t()) :: {:ok, IRNode.t()} | {:error, :not_found}
  def find_node(%__MODULE__{nodes: nodes}, node_id) do
    case Enum.find(nodes, &(&1.id == node_id)) do
      nil -> {:error, :not_found}
      node -> {:ok, node}
    end
  end

  # Private validation functions

  @spec validate_nodes([term()]) :: :ok | {:error, Error.ep_error()}
  defp validate_nodes(nodes) do
    if Enum.all?(nodes, &is_struct(&1, IRNode)) do
      :ok
    else
      {:error, Error.invalid(:nodes, :invalid_node_type)}
    end
  end

  @spec validate_edges([term()]) :: :ok | {:error, Error.ep_error()}
  defp validate_edges(edges) do
    if Enum.all?(edges, &is_struct(&1, IREdge)) do
      :ok
    else
      {:error, Error.invalid(:edges, :invalid_edge_type)}
    end
  end

  @spec validate_unique_node_ids([IRNode.t()]) :: :ok | {:error, Error.ep_error()}
  defp validate_unique_node_ids(nodes) do
    node_ids = Enum.map(nodes, & &1.id)
    unique_ids = Enum.uniq(node_ids)

    if length(node_ids) == length(unique_ids) do
      :ok
    else
      {:error, Error.invalid(:nodes, :duplicate_ids)}
    end
  end

  @spec validate_edge_endpoints([IRNode.t()], [IREdge.t()]) :: :ok | {:error, Error.ep_error()}
  defp validate_edge_endpoints(nodes, edges) do
    node_ids = MapSet.new(nodes, & &1.id)

    dangling_edges =
      Enum.find(edges, fn edge ->
        not MapSet.member?(node_ids, edge.from) or not MapSet.member?(node_ids, edge.to)
      end)

    case dangling_edges do
      nil -> :ok
      _edge -> {:error, Error.invalid(:edges, :dangling)}
    end
  end

  @spec validate_acyclic([IREdge.t()]) :: :ok | {:error, Error.ep_error()}
  defp validate_acyclic(edges) do
    # Build adjacency list
    graph =
      Enum.reduce(edges, %{}, fn edge, acc ->
        Map.update(acc, edge.from, [edge.to], &[edge.to | &1])
      end)

    # DFS-based cycle detection
    if has_cycle?(graph) do
      {:error, :invariant_violation}
    else
      :ok
    end
  end

  # Cycle detection using DFS with three colors:
  # :white (unvisited), :gray (visiting), :black (visited)
  @spec has_cycle?(map()) :: boolean()
  defp has_cycle?(graph) do
    nodes = MapSet.new(Map.keys(graph) ++ Enum.flat_map(Map.values(graph), &(&1)))

    colors = Map.new(nodes, &{&1, :white})

    Enum.any?(nodes, fn node ->
      case Map.get(colors, node) do
        :white -> dfs_has_cycle?(graph, node, colors)
        _ -> false
      end
    end)
  end

  @spec dfs_has_cycle?(map(), String.t(), map()) :: boolean()
  defp dfs_has_cycle?(graph, node, colors) do
    colors = Map.put(colors, node, :gray)
    neighbors = Map.get(graph, node, [])

    cycle_found = Enum.any?(neighbors, fn neighbor ->
      case Map.get(colors, neighbor) do
        :gray -> true  # Back edge found - cycle detected
        :white -> dfs_has_cycle?(graph, neighbor, colors)
        :black -> false
      end
    end)

    if cycle_found do
      true
    else
      Map.put(colors, node, :black)
      false
    end
  end
end
