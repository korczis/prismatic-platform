defmodule PrismaticIssueIntel.Graph do
  @moduledoc """
  Issue Intelligence Knowledge Graph — JSON file persistence.

  Per fork-point #2 (single graph) and fork-point #5 (synchronous
  persistence). Backend is a single JSON file at
  `priv/issue_intel/graph.json` (configurable via `:db_path`).

  KuzuDB integration is **deferred to Phase 3.F** (or later, when
  `KUZU_ENABLED=true` is the production reality per recon-A audit). The
  same public API will remain stable; only the backend swaps.

  ## Atomic write strategy

  Per ZERO pillar (no half-written files): writes go to a `<path>.tmp` file
  then `File.rename!/2` for atomic swap. On any error during the write, the
  primary file is untouched.

  ## Public API

    * `persist_node/2` — insert or update a node
    * `persist_edges/2` — insert edges (skips duplicates per `{from, to, type}`)
    * `get_node/2` — fetch by id
    * `query_neighbors/3` — outgoing/incoming neighbors of a node
    * `query_by_type/2` — all nodes of a given type
    * `init_db/1` — initialize empty graph (idempotent)
    * `clear/1` — wipe graph (test-only; raises in :prod)

  All operations are **synchronous** per fork-point #5.

  ## Failure modes

    * Path unwritable → `{:error, {:write_failed, reason}}`
    * Corrupted JSON → `{:error, {:corrupted, reason}}`; previous valid file
      preserved (atomic write semantics)
    * Node not found → `{:error, :not_found}`

  No bare `rescue _`. NMND honest about errors.
  """

  @default_path "priv/issue_intel/graph.json"

  @typedoc "Node payload. Required keys: 'type', 'id'. Other keys free-form."
  @type node_payload :: %{required(String.t()) => term()}

  @typedoc "Edge payload. Required: 'from', 'to', 'type'. Optional: 'confidence', timestamps, etc."
  @type edge_payload :: %{required(String.t()) => term()}

  @typedoc "Graph state on disk."
  @type graph_state :: %{
          required(:nodes) => %{String.t() => node_payload()},
          required(:edges) => [edge_payload()],
          required(:schema_version) => String.t(),
          required(:updated_at) => String.t()
        }

  @doc "Initialize an empty graph at `path` if it doesn't exist."
  @spec init_db(String.t()) :: :ok | {:error, term()}
  def init_db(path \\ @default_path) do
    if File.exists?(path) do
      :ok
    else
      with :ok <- ensure_dir(path),
           {:ok, _} <- write_state(path, empty_state()) do
        :ok
      end
    end
  end

  @doc "Persist a node (insert or upsert by id)."
  @spec persist_node(node_payload(), String.t()) :: {:ok, node_payload()} | {:error, term()}
  def persist_node(node, path \\ @default_path) when is_map(node) do
    with :ok <- validate_node(node),
         {:ok, state} <- read_state(path) do
      id = Map.fetch!(node, "id")
      new_nodes = Map.put(state.nodes, id, node)
      new_state = %{state | nodes: new_nodes, updated_at: now_iso()}

      case write_state(path, new_state) do
        {:ok, _} -> {:ok, node}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  @doc """
  Persist a list of edges (deduplicated by `{from, to, type}` triple).

  Returns `{:ok, count_added}`.
  """
  @spec persist_edges([edge_payload()], String.t()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def persist_edges(edges, path \\ @default_path) when is_list(edges) do
    with :ok <- validate_edges(edges),
         {:ok, state} <- read_state(path) do
      existing_keys = MapSet.new(Enum.map(state.edges, &edge_key/1))

      new_edges =
        edges
        |> Enum.reject(&MapSet.member?(existing_keys, edge_key(&1)))
        |> Enum.uniq_by(&edge_key/1)

      merged = state.edges ++ new_edges
      new_state = %{state | edges: merged, updated_at: now_iso()}

      case write_state(path, new_state) do
        {:ok, _} -> {:ok, length(new_edges)}
        {:error, reason} -> {:error, reason}
      end
    end
  end

  @doc "Fetch a node by id."
  @spec get_node(String.t(), String.t()) :: {:ok, node_payload()} | {:error, :not_found | term()}
  def get_node(id, path \\ @default_path) when is_binary(id) do
    case read_state(path) do
      {:ok, %{nodes: nodes}} ->
        case Map.fetch(nodes, id) do
          {:ok, node} -> {:ok, node}
          :error -> {:error, :not_found}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Outgoing or incoming neighbors of a node.

  `direction` is `:outgoing` (default), `:incoming`, or `:both`.
  Returns list of `{neighbor_node, edge}` tuples.
  """
  @spec query_neighbors(String.t(), :outgoing | :incoming | :both, String.t()) ::
          {:ok, [{node_payload(), edge_payload()}]} | {:error, term()}
  def query_neighbors(id, direction \\ :outgoing, path \\ @default_path) when is_binary(id) do
    case read_state(path) do
      {:ok, %{nodes: nodes, edges: edges}} ->
        matched =
          edges
          |> Enum.filter(fn edge -> matches_direction?(edge, id, direction) end)
          |> Enum.flat_map(fn edge ->
            neighbor_id = neighbor_id_for(edge, id, direction)

            case Map.fetch(nodes, neighbor_id) do
              {:ok, neighbor} -> [{neighbor, edge}]
              :error -> []
            end
          end)

        {:ok, matched}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc "All nodes of a given type."
  @spec query_by_type(String.t(), String.t()) :: {:ok, [node_payload()]} | {:error, term()}
  def query_by_type(type, path \\ @default_path) when is_binary(type) do
    case read_state(path) do
      {:ok, %{nodes: nodes}} ->
        result =
          nodes
          |> Map.values()
          |> Enum.filter(fn node -> Map.get(node, "type") == type end)

        {:ok, result}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defmodule ProductionGuardError do
    @moduledoc "Raised when destructive operations are attempted in :prod."
    defexception [:message]
  end

  @env Mix.env()

  @doc "Wipe graph (TEST ONLY — raises in :prod)."
  @spec clear(String.t()) :: :ok
  def clear(path \\ @default_path) do
    case @env do
      :prod ->
        raise ProductionGuardError, message: "Graph.clear/1 forbidden in :prod"

      _ ->
        File.rm_rf!(path) && :ok
    end
  end

  # ── Internal ──────────────────────────────────────────────────────

  @spec empty_state() :: graph_state()
  defp empty_state do
    %{
      schema_version: "1.0.0",
      nodes: %{},
      edges: [],
      updated_at: now_iso()
    }
  end

  @spec ensure_dir(String.t()) :: :ok | {:error, term()}
  defp ensure_dir(path) do
    case File.mkdir_p(Path.dirname(path)) do
      :ok -> :ok
      {:error, reason} -> {:error, {:mkdir_failed, reason}}
    end
  end

  @spec read_state(String.t()) :: {:ok, graph_state()} | {:error, term()}
  defp read_state(path) do
    case File.read(path) do
      {:ok, body} -> decode_state(body)
      {:error, :enoent} -> {:ok, empty_state()}
      {:error, reason} -> {:error, {:read_failed, reason}}
    end
  end

  @spec decode_state(String.t()) :: {:ok, graph_state()} | {:error, term()}
  defp decode_state(body) do
    case Jason.decode(body) do
      {:ok, decoded} ->
        {:ok,
         %{
           schema_version: Map.get(decoded, "schema_version", "1.0.0"),
           nodes: Map.get(decoded, "nodes", %{}),
           edges: Map.get(decoded, "edges", []),
           updated_at: Map.get(decoded, "updated_at", now_iso())
         }}

      {:error, reason} ->
        {:error, {:corrupted, reason}}
    end
  end

  @spec write_state(String.t(), graph_state()) :: {:ok, graph_state()} | {:error, term()}
  defp write_state(path, state) do
    encoded = Jason.encode!(string_keyed_state(state), pretty: true)
    tmp_path = path <> ".tmp"

    with :ok <- ensure_dir(path),
         :ok <- File.write(tmp_path, encoded),
         :ok <- File.rename(tmp_path, path) do
      {:ok, state}
    else
      {:error, reason} -> {:error, {:write_failed, reason}}
    end
  end

  @spec string_keyed_state(graph_state()) :: map()
  defp string_keyed_state(state) do
    %{
      "schema_version" => state.schema_version,
      "nodes" => state.nodes,
      "edges" => state.edges,
      "updated_at" => state.updated_at
    }
  end

  @spec validate_node(node_payload()) :: :ok | {:error, term()}
  defp validate_node(node) do
    cond do
      not is_map(node) -> {:error, :node_not_a_map}
      not Map.has_key?(node, "id") -> {:error, :missing_node_id}
      not Map.has_key?(node, "type") -> {:error, :missing_node_type}
      true -> :ok
    end
  end

  @spec validate_edges([edge_payload()]) :: :ok | {:error, term()}
  defp validate_edges(edges) do
    invalid =
      Enum.reject(edges, fn e ->
        is_map(e) and Map.has_key?(e, "from") and Map.has_key?(e, "to") and
          Map.has_key?(e, "type")
      end)

    case invalid do
      [] -> :ok
      _ -> {:error, {:invalid_edges, length(invalid)}}
    end
  end

  @spec edge_key(edge_payload()) :: {String.t(), String.t(), String.t()}
  defp edge_key(edge) do
    {Map.fetch!(edge, "from"), Map.fetch!(edge, "to"), Map.fetch!(edge, "type")}
  end

  @spec matches_direction?(edge_payload(), String.t(), :outgoing | :incoming | :both) :: boolean()
  defp matches_direction?(edge, id, :outgoing), do: Map.get(edge, "from") == id
  defp matches_direction?(edge, id, :incoming), do: Map.get(edge, "to") == id

  defp matches_direction?(edge, id, :both),
    do: Map.get(edge, "from") == id or Map.get(edge, "to") == id

  @spec neighbor_id_for(edge_payload(), String.t(), :outgoing | :incoming | :both) :: String.t()
  defp neighbor_id_for(edge, _id, :outgoing), do: Map.get(edge, "to")
  defp neighbor_id_for(edge, _id, :incoming), do: Map.get(edge, "from")

  defp neighbor_id_for(edge, id, :both) do
    if Map.get(edge, "from") == id, do: Map.get(edge, "to"), else: Map.get(edge, "from")
  end

  @spec now_iso() :: String.t()
  defp now_iso do
    DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
  end
end
