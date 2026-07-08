defmodule PrismaticDd.RE.Graph do
  @moduledoc """
  Evidence graph over the Postgres graph-of-record (`re_evidence_edges`).

  This is a pure-Elixir traversal layer — there is **no** KuzuDB or other graph
  database dependency. Edges live in Postgres; traversal (`paths/3`) loads the
  relevant edges and walks them in-memory with a depth-bounded DFS.

  ## Fail-closed write rules (anti-hallucination)

  `add_edge/1` enforces two invariants *before* persisting:

    1. **Evidence required.** Every edge must carry an `evidence_ref` that passes
       `PrismaticDd.RE.EvidenceRef.valid?/1`. Without it, `{:error, :missing_evidence}`.
       No edge without provenance ever reaches the graph-of-record.

    2. **Typed-edge invariant.** Each `edge_type` only permits certain
       `{from_node_type, to_node_type}` pairs. Node type is the prefix of the
       node id before the first `:` (e.g. `"assumption:..."` ⇒ `:assumption`).
       Disallowed pairs are rejected with `{:error, {:invalid_edge, details}}`.

  ## Node types

  Derived from the id prefix: `:assumption`, `:observation`, `:source`,
  `:finding`, `:project`, `:report`, `:evidence`. An id without a recognized
  prefix yields `:unknown` and is rejected by the typed-edge check.

  ## Typed-edge invariant table

  | edge_type     | allowed (from → to) pairs                                            |
  |---------------|---------------------------------------------------------------------|
  | `supports`    | observation→assumption, finding→assumption, source→observation, observation→finding, evidence→finding |
  | `contradicts` | evidence→assumption, observation→assumption, finding→assumption, finding→finding |
  | `depends_on`  | assumption→assumption, finding→assumption, finding→observation      |
  | `influences`  | assumption→assumption, observation→assumption, finding→finding      |
  | `correlates`  | observation→observation, finding→finding                            |
  | `predicts`    | finding→assumption, observation→assumption, finding→observation     |
  | `competes`    | project→project                                                     |
  | `derived_from`| finding→observation, finding→source, finding→finding, observation→source |
  """

  import Ecto.Query

  alias PrismaticDd.RE.EvidenceRef
  alias PrismaticDd.RE.Schemas.EvidenceEdge

  @typedoc "A node type derived from an id prefix."
  @type node_type ::
          :assumption
          | :observation
          | :source
          | :finding
          | :project
          | :report
          | :evidence
          | :unknown

  # Which {from_type, to_type} pairs are legal for each edge_type. Fail-closed:
  # anything not listed here is rejected.
  @typed_edges %{
    supports: [
      {:observation, :assumption},
      {:finding, :assumption},
      {:source, :observation},
      {:observation, :finding},
      {:evidence, :finding}
    ],
    contradicts: [
      {:evidence, :assumption},
      {:observation, :assumption},
      {:finding, :assumption},
      {:finding, :finding}
    ],
    depends_on: [
      {:assumption, :assumption},
      {:finding, :assumption},
      {:finding, :observation}
    ],
    influences: [
      {:assumption, :assumption},
      {:observation, :assumption},
      {:finding, :finding}
    ],
    correlates: [
      {:observation, :observation},
      {:finding, :finding}
    ],
    predicts: [
      {:finding, :assumption},
      {:observation, :assumption},
      {:finding, :observation}
    ],
    competes: [
      {:project, :project}
    ],
    derived_from: [
      {:finding, :observation},
      {:finding, :source},
      {:finding, :finding},
      {:observation, :source}
    ]
  }

  @doc """
  Returns the configured RE repo (same convention as `PrismaticDd.RE`).
  """
  @spec repo() :: module()
  def repo, do: Application.get_env(:prismatic_dd, :repo, Prismatic.Repo)

  @doc """
  Returns the typed-edge invariant table.
  """
  @spec typed_edges() :: %{atom() => [{node_type(), node_type()}]}
  def typed_edges, do: @typed_edges

  @doc """
  Returns the node type for a node id by reading its prefix.

  ## Examples

      iex> PrismaticDd.RE.Graph.node_type("assumption:7f3c")
      :assumption

      iex> PrismaticDd.RE.Graph.node_type("source:sreality")
      :source

      iex> PrismaticDd.RE.Graph.node_type("weird-id")
      :unknown
  """
  @spec node_type(String.t()) :: node_type()
  def node_type(node_id) when is_binary(node_id) do
    case String.split(node_id, ":", parts: 2) do
      [prefix, _rest] -> prefix_to_type(prefix)
      _ -> :unknown
    end
  end

  def node_type(_), do: :unknown

  @doc """
  Validates whether an edge of `edge_type` is allowed between two node ids,
  according to the typed-edge invariant table.

  Returns `:ok` or `{:error, {:invalid_edge, details}}`.
  """
  @spec validate_typed_edge(atom(), String.t(), String.t()) ::
          :ok | {:error, {:invalid_edge, map()}}
  def validate_typed_edge(edge_type, from_id, to_id) do
    from_type = node_type(from_id)
    to_type = node_type(to_id)
    allowed = Map.get(@typed_edges, edge_type, [])

    if {from_type, to_type} in allowed do
      :ok
    else
      {:error,
       {:invalid_edge,
        %{
          edge_type: edge_type,
          from_type: from_type,
          to_type: to_type,
          allowed: allowed
        }}}
    end
  end

  @doc """
  Builds and persists an evidence edge, enforcing the fail-closed write rules.

  `attrs` must contain `:from_node_id`, `:to_node_id`, `:edge_type`, and a valid
  `:evidence_ref`. Optional: `:confidence`, `:strength`.

  Order of checks (fail-closed):

    1. `evidence_ref` present and `EvidenceRef.valid?/1` ⇒ else `{:error, :missing_evidence}`.
    2. typed-edge invariant ⇒ else `{:error, {:invalid_edge, details}}`.
    3. changeset valid ⇒ else `{:error, changeset}`.

  Returns `{:ok, edge}` on success.
  """
  @spec add_edge(map()) ::
          {:ok, EvidenceEdge.t()}
          | {:error,
             :missing_evidence
             | {:invalid_edge, map() | :unknown_edge_type | :unknown_key}
             | Ecto.Changeset.t()}
  def add_edge(attrs) when is_map(attrs) do
    with {:ok, attrs} <- atomize(attrs),
         evidence_ref = Map.get(attrs, :evidence_ref),
         edge_type = Map.get(attrs, :edge_type),
         from_id = Map.get(attrs, :from_node_id),
         to_id = Map.get(attrs, :to_node_id),
         :ok <- check_evidence(evidence_ref),
         :ok <- check_endpoints(from_id, to_id, edge_type),
         {:ok, edge_type_atom} <- normalize_edge_type(edge_type),
         :ok <- validate_typed_edge(edge_type_atom, from_id, to_id) do
      %EvidenceEdge{}
      |> EvidenceEdge.changeset(attrs)
      |> repo().insert()
    end
  end

  @doc """
  Returns all edges originating at `node_id`.
  """
  @spec edges_from(String.t()) :: [EvidenceEdge.t()]
  def edges_from(node_id) do
    repo().all(from(e in EvidenceEdge, where: e.from_node_id == ^node_id))
  end

  @doc """
  Returns all edges pointing at `node_id`.
  """
  @spec edges_to(String.t()) :: [EvidenceEdge.t()]
  def edges_to(node_id) do
    repo().all(from(e in EvidenceEdge, where: e.to_node_id == ^node_id))
  end

  @doc """
  Returns neighbor node ids of `node_id`.

  `direction` is one of `:out` (default), `:in`, or `:both`.
  """
  @spec neighbors(String.t(), :out | :in | :both) :: [String.t()]
  def neighbors(node_id, direction \\ :out)

  def neighbors(node_id, :out),
    do: node_id |> edges_from() |> Enum.map(& &1.to_node_id) |> Enum.uniq()

  def neighbors(node_id, :in),
    do: node_id |> edges_to() |> Enum.map(& &1.from_node_id) |> Enum.uniq()

  def neighbors(node_id, :both) do
    (neighbors(node_id, :out) ++ neighbors(node_id, :in)) |> Enum.uniq()
  end

  @doc """
  Finds all simple paths from `from_id` to `to_id` up to `max_depth` edges,
  loading edges on demand from the repo. Returns a list of paths, each a list of
  `EvidenceEdge` structs.

  For pure (DB-free) traversal — e.g. tests — use `paths_in/4` with an explicit
  edge list.
  """
  @spec paths(String.t(), String.t(), pos_integer()) :: [[EvidenceEdge.t()]]
  def paths(from_id, to_id, max_depth) when is_integer(max_depth) and max_depth > 0 do
    edges = repo().all(EvidenceEdge)
    paths_in(edges, from_id, to_id, max_depth)
  end

  @doc """
  Pure, DB-free path finder over an in-memory `edges` list.

  Returns all simple paths (no repeated node) from `from_id` to `to_id` using at
  most `max_depth` edges. Each path is the ordered list of edges traversed. Edges
  may be `EvidenceEdge` structs or plain maps carrying `:from_node_id`,
  `:to_node_id`, `:edge_type`, and `:confidence`.

  Deterministic: edges are visited in list order, so output order is stable.

  ## Examples

      iex> edges = [
      ...>   %{from_node_id: "a:1", to_node_id: "b:1", edge_type: :supports, confidence: 0.9},
      ...>   %{from_node_id: "b:1", to_node_id: "c:1", edge_type: :supports, confidence: 0.8}
      ...> ]
      iex> PrismaticDd.RE.Graph.paths_in(edges, "a:1", "c:1", 3) |> length()
      1
  """
  @spec paths_in([EvidenceEdge.t() | map()], String.t(), String.t(), pos_integer()) ::
          [[EvidenceEdge.t() | map()]]
  def paths_in(edges, from_id, to_id, max_depth)
      when is_list(edges) and is_integer(max_depth) and max_depth > 0 do
    adjacency = build_adjacency(edges)
    dfs(adjacency, from_id, to_id, max_depth, MapSet.new([from_id]), [], [])
  end

  @doc """
  Renders a path (list of edges) as a human-readable provenance chain.

  Each hop is shown as `from ⟵edge_type⟵ to` so the chain reads as a reasoning
  trail, e.g.:

      "assumption:roi ⟵contradicts⟵ evidence:m1 ⟵derived_from⟵ observation:o1"

  An empty path renders as `"(empty path)"`.
  """
  @spec explain_path([EvidenceEdge.t() | map()]) :: String.t()
  def explain_path([]), do: "(empty path)"

  def explain_path(path) when is_list(path) do
    [first | _] = path
    head = edge_field(first, :from_node_id)

    # O(n) iodata build (was O(n^2) acc-concat in reduce); interpolation avoids <>.
    segments =
      Enum.map(path, fn edge ->
        et = edge |> edge_field(:edge_type) |> to_string()
        to = edge_field(edge, :to_node_id)
        " ⟵#{et}⟵ #{to}"
      end)

    IO.iodata_to_binary([head | segments])
  end

  # -- internals --------------------------------------------------------------

  defp check_evidence(evidence_ref) do
    if EvidenceRef.valid?(evidence_ref), do: :ok, else: {:error, :missing_evidence}
  end

  defp check_endpoints(from_id, to_id, edge_type) do
    cond do
      not is_binary(from_id) or String.trim(from_id) == "" ->
        {:error, {:invalid_edge, %{reason: :missing_from_node_id}}}

      not is_binary(to_id) or String.trim(to_id) == "" ->
        {:error, {:invalid_edge, %{reason: :missing_to_node_id}}}

      is_nil(edge_type) ->
        {:error, {:invalid_edge, %{reason: :missing_edge_type}}}

      true ->
        :ok
    end
  end

  # Normalize an edge_type to a known atom via an explicit whitelist (the keys of
  # @typed_edges). NEVER String.to_existing_atom/1 — that raises ArgumentError on
  # an unknown string and breaks the {:ok,_}|{:error,_} contract (F8). An atom not
  # in the whitelist, or an unknown string, fails closed with
  # {:error, {:invalid_edge, :unknown_edge_type}}.
  @known_edge_types Map.keys(@typed_edges)
  @known_edge_type_strings Map.new(@known_edge_types, fn et -> {Atom.to_string(et), et} end)

  defp normalize_edge_type(et) when is_atom(et) and not is_nil(et) do
    if et in @known_edge_types,
      do: {:ok, et},
      else: {:error, {:invalid_edge, :unknown_edge_type}}
  end

  defp normalize_edge_type(et) when is_binary(et) do
    case Map.fetch(@known_edge_type_strings, et) do
      {:ok, atom} -> {:ok, atom}
      :error -> {:error, {:invalid_edge, :unknown_edge_type}}
    end
  end

  defp normalize_edge_type(_), do: {:error, {:invalid_edge, :unknown_edge_type}}

  defp prefix_to_type("assumption"), do: :assumption
  defp prefix_to_type("observation"), do: :observation
  defp prefix_to_type("source"), do: :source
  defp prefix_to_type("finding"), do: :finding
  defp prefix_to_type("project"), do: :project
  defp prefix_to_type("report"), do: :report
  defp prefix_to_type("evidence"), do: :evidence
  defp prefix_to_type(_), do: :unknown

  defp build_adjacency(edges) do
    Enum.reduce(edges, %{}, fn edge, acc ->
      from = edge_field(edge, :from_node_id)
      Map.update(acc, from, [edge], fn existing -> existing ++ [edge] end)
    end)
  end

  # Depth-bounded DFS collecting all simple paths. `acc_edges` is the current
  # path (reversed); `visited` is the node set on the current path.
  defp dfs(_adjacency, current, target, _depth, _visited, acc_edges, results)
       when current == target and acc_edges != [] do
    [Enum.reverse(acc_edges) | results]
  end

  defp dfs(_adjacency, _current, _target, 0, _visited, _acc_edges, results), do: results

  defp dfs(adjacency, current, target, depth, visited, acc_edges, results) do
    outgoing = Map.get(adjacency, current, [])

    Enum.reduce(outgoing, results, fn edge, acc ->
      next = edge_field(edge, :to_node_id)

      if MapSet.member?(visited, next) do
        acc
      else
        dfs(
          adjacency,
          next,
          target,
          depth - 1,
          MapSet.put(visited, next),
          [edge | acc_edges],
          acc
        )
      end
    end)
  end

  defp edge_field(%{__struct__: _} = edge, field), do: Map.get(edge, field)

  defp edge_field(edge, field) when is_map(edge),
    do: Map.get(edge, field) || Map.get(edge, to_string(field))

  # The string keys add_edge/1 accepts, mapped to their atoms. An explicit
  # whitelist — NEVER String.to_existing_atom/1, which raises ArgumentError on an
  # unknown key and breaks the {:ok,_}|{:error,_} contract (F8).
  @known_attr_keys ~w(from_node_id to_node_id edge_type confidence strength evidence_ref)a
  @known_attr_strings Map.new(@known_attr_keys, fn k -> {Atom.to_string(k), k} end)

  # Normalize attr keys to atoms via the whitelist. Atom keys pass through
  # (caller-controlled). An unknown string key fails closed with
  # {:error, {:invalid_edge, :unknown_key}} rather than raising.
  defp atomize(map) do
    Enum.reduce_while(map, {:ok, %{}}, fn
      {k, v}, {:ok, acc} when is_atom(k) ->
        {:cont, {:ok, Map.put(acc, k, v)}}

      {k, v}, {:ok, acc} when is_binary(k) ->
        case Map.fetch(@known_attr_strings, k) do
          {:ok, atom} -> {:cont, {:ok, Map.put(acc, atom, v)}}
          :error -> {:halt, {:error, {:invalid_edge, :unknown_key}}}
        end

      {_k, _v}, {:ok, _acc} ->
        {:halt, {:error, {:invalid_edge, :unknown_key}}}
    end)
  end
end
