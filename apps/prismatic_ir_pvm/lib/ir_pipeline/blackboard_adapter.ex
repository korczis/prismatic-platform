defmodule IRPipeline.BlackboardAdapter do
  @moduledoc """
  Blackboard persistence adapter for IR graphs and reasoning traces.

  Enables cross-investigation intelligence sharing via shared memory (ETS-based MCP Blackboard).

  This adapter bridges IR/PVM execution with the Mycelial Intelligence network, allowing:
  - IR graph persistence for cross-investigation querying
  - Complexity-based indexing for pattern discovery
  - Domain-based organization for specialized retrieval
  - Node count metrics for performance analysis
  - Similarity search for intelligence correlation

  ## Architecture

  ```
  IR.Case (Elixir struct)
       ↓ [serialize]
  IR JSON Map
       ↓ [store]
  MCP Blackboard (ETS)
       ↓ [retrieve]
  IR JSON Map
       ↓ [deserialize]
  IR.Case (Elixir struct)
  ```

  ## Blackboard Key Design

  ```
  # Primary storage
  ir:graphs:id:{graph_id}                    # Individual graph

  # Complexity index
  ir:graphs:complexity:{level}:list          # :simple, :moderate, :complex

  # Domain index
  ir:graphs:domain:{domain}:list             # Domain-specific graphs

  # Node count index
  ir:graphs:nodes:{range}:list               # Size-based retrieval

  # Metadata storage
  ir:graphs:metadata:{graph_id}              # Graph metadata only
  ```

  ## Performance Targets

  - Store graph: <50ms (p99)
  - Retrieve graph: <10ms (p99)
  - Query complexity: <20ms (p99)
  - Memory per graph: <100KB (typical 20-node graph)

  ## Usage

      # Store IR graph
      {:ok, graph_id} = IRPipeline.BlackboardAdapter.store_graph(ir_case, %{
        domain: "email_intelligence",
        session_id: "session-abc123",
        complexity: :moderate
      })

      # Retrieve graph
      {:ok, ir_case} = IRPipeline.BlackboardAdapter.get_graph(graph_id)

      # Query by complexity
      {:ok, graphs} = IRPipeline.BlackboardAdapter.query_by_complexity(:moderate)

      # Query by domain
      {:ok, graphs} = IRPipeline.BlackboardAdapter.query_by_domain("email_intelligence")

      # Find similar graphs
      {:ok, similar} = IRPipeline.BlackboardAdapter.find_similar_graphs(ir_case, 0.85)
  """

  alias IR.{Case, Serializer}
  alias Prismatic.MCP.Client, as: MCPClient
  require Logger

  @vsn "1.0.0"

  # Blackboard frame for IR graphs
  @frame "ir_graphs"

  # Complexity thresholds
  @simple_max_nodes 10
  @moderate_max_nodes 30

  # === Public API ===

  @doc """
  Store IR graph in blackboard with rich indexing.

  ## Parameters

  - `ir_case` - IR.Case struct to persist
  - `metadata` - Additional metadata map with keys:
    - `:domain` - Domain classification (e.g., "email_intelligence")
    - `:session_id` - SessionContext UUID (optional)
    - `:complexity` - Explicit complexity (:simple | :moderate | :complex), auto-computed if nil
    - `:tags` - List of string tags for categorization

  ## Returns

  - `{:ok, graph_id}` - Success with generated graph ID
  - `{:error, term()}` - Error details

  ## Performance

  - Target: <50ms (p99)
  - Operations: 1× serialize + 1× store + 4× index updates
  - Memory: O(n) where n = nodes + edges

  ## Examples

      {:ok, graph_id} = IRPipeline.BlackboardAdapter.store_graph(ir_case, %{
        domain: "email_intelligence",
        session_id: "session-abc123",
        complexity: :moderate,
        tags: ["osint", "email-breach"]
      })
  """
  @spec store_graph(Case.t(), map()) :: {:ok, String.t()} | {:error, term()}
  @doc """
  Executes store graph.

    iex> IRPipeline.BlackboardAdapter.store_graph(match_1, arg_1)
    result

    iex> IRPipeline.BlackboardAdapter.store_graph(match_2, arg_2)
    result

    iex> IRPipeline.BlackboardAdapter.store_graph(match_3, arg_3)
    result
  """
  def store_graph(%Case{} = ir_case, metadata) when is_map(metadata) do
    start_time = System.monotonic_time(:millisecond)

    # Generate graph ID
    graph_id = generate_graph_id(ir_case)

    # Compute complexity if not provided
    complexity = Map.get(metadata, :complexity) || compute_complexity(ir_case)

    # Serialize IR.Case to JSON
    case Serializer.to_json(ir_case) do
      {:ok, json_string} ->
        # Parse JSON to map for storage
        {:ok, graph_data} = Jason.decode(json_string)

        # Prepare metadata
        enriched_metadata = metadata
          |> Map.put(:graph_id, graph_id)
          |> Map.put(:complexity, complexity)
          |> Map.put(:node_count, length(ir_case.nodes))
          |> Map.put(:edge_count, length(ir_case.edges))
          |> Map.put(:stored_at, DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601())

        # Store primary graph data
        primary_key = "ir:graphs:id:#{graph_id}"

        with {:ok, _} <- MCPClient.store(primary_key, graph_data, frame: @frame, metadata: enriched_metadata),
             :ok <- update_complexity_index(graph_id, complexity),
             :ok <- update_domain_index(graph_id, Map.get(metadata, :domain)),
             :ok <- update_node_count_index(graph_id, length(ir_case.nodes)),
             :ok <- store_metadata(graph_id, enriched_metadata) do

          duration_ms = System.monotonic_time(:millisecond) - start_time

          Logger.info("[IRPipeline.BlackboardAdapter] Stored IR graph",
            graph_id: graph_id,
            complexity: complexity,
            node_count: length(ir_case.nodes),
            duration_ms: duration_ms
          )

          {:ok, graph_id}
        else
          {:error, reason} = error ->
            Logger.error("[IRPipeline.BlackboardAdapter] Failed to store graph",
              graph_id: graph_id,
              error: inspect(reason)
            )
            error
        end

      {:error, reason} = error ->
        Logger.error("[IRPipeline.BlackboardAdapter] Serialization failed",
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Retrieve IR graph by ID.

  ## Parameters

  - `graph_id` - Graph identifier (string)

  ## Returns

  - `{:ok, ir_case}` - Retrieved IR.Case struct
  - `{:error, :not_found}` - Graph not found
  - `{:error, term()}` - Other errors

  ## Performance

  - Target: <10ms (p99)
  - Operations: 1× retrieve + 1× deserialize

  ## Examples

      {:ok, ir_case} = IRPipeline.BlackboardAdapter.get_graph("graph-abc123")
  """
  @spec get_graph(String.t()) :: {:ok, Case.t()} | {:error, term()}
  @doc """
  Gets graph given graph id.

    iex> IRPipeline.BlackboardAdapter.get_graph("id_1")
    {:ok, result}

    iex> IRPipeline.BlackboardAdapter.get_graph("id_2")
    {:ok, result}

    iex> IRPipeline.BlackboardAdapter.get_graph("id_3")
    {:ok, result}
  """
  def get_graph(graph_id) when is_binary(graph_id) do
    primary_key = "ir:graphs:id:#{graph_id}"

    case MCPClient.retrieve(primary_key, frame: @frame) do
      {:ok, graph_data} ->
        # Re-serialize to JSON for Serializer.from_json
        case Jason.encode(graph_data) do
          {:ok, json_string} ->
            case Serializer.from_json(json_string) do
              {:ok, ir_case} ->
                {:ok, ir_case}

              {:error, reason} ->
                Logger.error("[IRPipeline.BlackboardAdapter] Deserialization failed",
                  graph_id: graph_id,
                  error: inspect(reason)
                )
                {:error, reason}
            end

          {:error, reason} ->
            {:error, {:json_encoding, reason}}
        end

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} = error ->
        Logger.error("[IRPipeline.BlackboardAdapter] Retrieval failed",
          graph_id: graph_id,
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Query graphs by complexity level.

  ## Parameters

  - `complexity` - Complexity level (:simple | :moderate | :complex)

  ## Returns

  - `{:ok, [ir_case]}` - List of matching IR.Case structs
  - `{:error, term()}` - Error details

  ## Performance

  - Target: <20ms (p99) for result sets <50 graphs
  - Operations: 1× index read + N× retrieve + N× deserialize

  ## Examples

      {:ok, moderate_graphs} = IRPipeline.BlackboardAdapter.query_by_complexity(:moderate)
  """
  @spec query_by_complexity(atom()) :: {:ok, [Case.t()]} | {:error, term()}
  @doc """
  Executes query by complexity.

    iex> IRPipeline.BlackboardAdapter.query_by_complexity(arg_1)
    result

    iex> IRPipeline.BlackboardAdapter.query_by_complexity(arg_2)
    result

    iex> IRPipeline.BlackboardAdapter.query_by_complexity(arg_3)
    result
  """
  def query_by_complexity(complexity) when complexity in [:simple, :moderate, :complex] do
    index_key = "ir:graphs:complexity:#{complexity}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        # Retrieve all graphs
        graphs = graph_ids
          |> Enum.map(&get_graph/1)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, graph} -> graph end)

        {:ok, graphs}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("[IRPipeline.BlackboardAdapter] Complexity query failed",
          complexity: complexity,
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Query graphs by domain.

  ## Parameters

  - `domain` - Domain classification string (e.g., "email_intelligence")

  ## Returns

  - `{:ok, [ir_case]}` - List of matching IR.Case structs
  - `{:error, term()}` - Error details

  ## Examples

      {:ok, email_graphs} = IRPipeline.BlackboardAdapter.query_by_domain("email_intelligence")
  """
  @spec query_by_domain(String.t()) :: {:ok, [Case.t()]} | {:error, term()}
  @doc """
  Executes query by domain.

    iex> IRPipeline.BlackboardAdapter.query_by_domain(arg_1)
    result

    iex> IRPipeline.BlackboardAdapter.query_by_domain(arg_2)
    result

    iex> IRPipeline.BlackboardAdapter.query_by_domain(arg_3)
    result
  """
  def query_by_domain(domain) when is_binary(domain) do
    # Sanitize domain for key usage
    sanitized_domain = sanitize_key_component(domain)
    index_key = "ir:graphs:domain:#{sanitized_domain}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        graphs = graph_ids
          |> Enum.map(&get_graph/1)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, graph} -> graph end)

        {:ok, graphs}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} = error ->
        Logger.error("[IRPipeline.BlackboardAdapter] Domain query failed",
          domain: domain,
          error: inspect(reason)
        )
        error
    end
  end

  @doc """
  Query graphs by node count range.

  ## Parameters

  - `min` - Minimum node count (integer)
  - `max` - Maximum node count (integer)

  ## Returns

  - `{:ok, [ir_case]}` - List of matching IR.Case structs
  - `{:error, term()}` - Error details

  ## Examples

      # Get medium-sized graphs (10-30 nodes)
      {:ok, graphs} = IRPipeline.BlackboardAdapter.query_by_node_count(10, 30)
  """
  @spec query_by_node_count(integer(), integer()) :: {:ok, [Case.t()]} | {:error, term()}
  @doc """
  Executes query by node count.

    iex> IRPipeline.BlackboardAdapter.query_by_node_count(arg_1, arg_1)
    result

    iex> IRPipeline.BlackboardAdapter.query_by_node_count(arg_2, arg_2)
    result

    iex> IRPipeline.BlackboardAdapter.query_by_node_count(arg_3, arg_3)
    result
  """
  def query_by_node_count(min, max) when is_integer(min) and is_integer(max) and min <= max do
    # Determine node count ranges to check
    ranges = compute_node_count_ranges(min, max)

    # Query each range
    graph_ids = ranges
      |> Enum.flat_map(fn range_key ->
        index_key = "ir:graphs:nodes:#{range_key}:list"

        case MCPClient.retrieve(index_key, frame: @frame) do
          {:ok, %{"graph_ids" => ids}} when is_list(ids) -> ids
          _ -> []
        end
      end)
      |> Enum.uniq()

    # Retrieve and filter graphs
    graphs = graph_ids
      |> Enum.map(&get_graph_with_metadata/1)
      |> Enum.filter(fn
        {:ok, _graph, metadata} ->
          node_count = Map.get(metadata, :node_count, 0)
          node_count >= min and node_count <= max
        _ ->
          false
      end)
      |> Enum.map(fn {:ok, graph, _metadata} -> graph end)

    {:ok, graphs}
  end

  @doc """
  Find similar graphs using structural similarity.

  Compares graphs based on:
  - Node count similarity
  - Edge count similarity
  - Complexity level match
  - Domain match (if available)

  ## Parameters

  - `ir_case` - Reference IR.Case to compare against
  - `similarity_threshold` - Minimum similarity score (0.0-1.0)

  ## Returns

  - `{:ok, [ir_case]}` - List of similar IR.Case structs
  - `{:error, term()}` - Error details

  ## Examples

      {:ok, similar_graphs} = IRPipeline.BlackboardAdapter.find_similar_graphs(ir_case, 0.85)
  """
  @spec find_similar_graphs(Case.t(), float()) :: {:ok, [Case.t()]} | {:error, term()}
  @doc """
  Finds similar graphs given similarity threshold.

    iex> IRPipeline.BlackboardAdapter.find_similar_graphs(match_1, arg_1)
    {:ok, result}

    iex> IRPipeline.BlackboardAdapter.find_similar_graphs(match_2, arg_2)
    {:ok, result}

    iex> IRPipeline.BlackboardAdapter.find_similar_graphs(match_3, arg_3)
    {:ok, result}
  """
  def find_similar_graphs(%Case{} = reference_case, similarity_threshold)
      when is_float(similarity_threshold) and similarity_threshold >= 0.0 and similarity_threshold <= 1.0 do

    # Compute reference metrics
    ref_node_count = length(reference_case.nodes)
    ref_edge_count = length(reference_case.edges)
    ref_complexity = compute_complexity(reference_case)

    # Query graphs of same complexity (primary filter)
    case query_by_complexity(ref_complexity) do
      {:ok, candidate_graphs} ->
        # Compute similarity for each candidate
        similar_graphs = candidate_graphs
          |> Enum.map(fn candidate ->
            similarity = compute_similarity(
              {ref_node_count, ref_edge_count},
              {length(candidate.nodes), length(candidate.edges)}
            )
            {candidate, similarity}
          end)
          |> Enum.filter(fn {_candidate, similarity} ->
            similarity >= similarity_threshold
          end)
          |> Enum.sort_by(fn {_candidate, similarity} -> similarity end, :desc)
          |> Enum.map(fn {candidate, _similarity} -> candidate end)

        {:ok, similar_graphs}

      {:error, reason} = error ->
        Logger.error("[IRPipeline.BlackboardAdapter] Similarity search failed",
          error: inspect(reason)
        )
        error
    end
  end

  # === Private Helpers ===

  # Generate deterministic graph ID from IR.Case
  @spec generate_graph_id(Case.t()) :: String.t()
  defp generate_graph_id(%Case{case_id: case_id}) do
    # Use case_id as base, add timestamp for uniqueness
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix(:millisecond)
    "graph-#{case_id}-#{timestamp}"
  end

  # Compute complexity level based on node count
  @spec compute_complexity(Case.t()) :: :simple | :moderate | :complex
  defp compute_complexity(%Case{nodes: nodes}) do
    node_count = length(nodes)

    cond do
      node_count <= @simple_max_nodes -> :simple
      node_count <= @moderate_max_nodes -> :moderate
      true -> :complex
    end
  end

  # Update complexity index
  @spec update_complexity_index(String.t(), atom()) :: :ok | {:error, term()}
  defp update_complexity_index(graph_id, complexity) do
    index_key = "ir:graphs:complexity:#{complexity}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        updated_ids = [graph_id | graph_ids] |> Enum.uniq()
        MCPClient.store(index_key, %{"graph_ids" => updated_ids}, frame: @frame)
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"graph_ids" => [graph_id]}, frame: @frame)
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"graph_ids" => [graph_id]}, frame: @frame)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Update domain index
  @spec update_domain_index(String.t(), String.t() | nil) :: :ok | {:error, term()}
  defp update_domain_index(_graph_id, nil), do: :ok

  defp update_domain_index(graph_id, domain) when is_binary(domain) do
    sanitized_domain = sanitize_key_component(domain)
    index_key = "ir:graphs:domain:#{sanitized_domain}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        updated_ids = [graph_id | graph_ids] |> Enum.uniq()
        MCPClient.store(index_key, %{"graph_ids" => updated_ids}, frame: @frame)
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"graph_ids" => [graph_id]}, frame: @frame)
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"graph_ids" => [graph_id]}, frame: @frame)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Update node count index
  @spec update_node_count_index(String.t(), integer()) :: :ok | {:error, term()}
  defp update_node_count_index(graph_id, node_count) do
    range_key = compute_node_count_range(node_count)
    index_key = "ir:graphs:nodes:#{range_key}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        updated_ids = [graph_id | graph_ids] |> Enum.uniq()
        MCPClient.store(index_key, %{"graph_ids" => updated_ids}, frame: @frame)
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"graph_ids" => [graph_id]}, frame: @frame)
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"graph_ids" => [graph_id]}, frame: @frame)
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Store graph metadata separately
  @spec store_metadata(String.t(), map()) :: :ok | {:error, term()}
  defp store_metadata(graph_id, metadata) do
    metadata_key = "ir:graphs:metadata:#{graph_id}"

    case MCPClient.store(metadata_key, metadata, frame: @frame) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # Get graph with metadata
  @spec get_graph_with_metadata(String.t()) :: {:ok, Case.t(), map()} | {:error, term()}
  defp get_graph_with_metadata(graph_id) do
    with {:ok, ir_case} <- get_graph(graph_id),
         {:ok, metadata} <- get_metadata(graph_id) do
      {:ok, ir_case, metadata}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Get graph metadata
  @spec get_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  defp get_metadata(graph_id) do
    metadata_key = "ir:graphs:metadata:#{graph_id}"

    case MCPClient.retrieve(metadata_key, frame: @frame) do
      {:ok, metadata} -> {:ok, metadata}
      {:error, :not_found} -> {:ok, %{}}
      {:error, reason} -> {:error, reason}
    end
  end

  # Compute node count range (0-10, 11-30, 31-100, 100+)
  @spec compute_node_count_range(integer()) :: String.t()
  defp compute_node_count_range(count) when count <= 10, do: "0-10"
  defp compute_node_count_range(count) when count <= 30, do: "11-30"
  defp compute_node_count_range(count) when count <= 100, do: "31-100"
  defp compute_node_count_range(_count), do: "100+"

  # Compute node count ranges for query
  @spec compute_node_count_ranges(integer(), integer()) :: [String.t()]
  defp compute_node_count_ranges(min, max) do
    all_ranges = ["0-10", "11-30", "31-100", "100+"]

    all_ranges
    |> Enum.filter(fn range ->
      {range_min, range_max} = parse_range(range)
      # Check if range overlaps with [min, max]
      range_min <= max and range_max >= min
    end)
  end

  # Parse range string to {min, max}
  @spec parse_range(String.t()) :: {integer(), integer()}
  defp parse_range("0-10"), do: {0, 10}
  defp parse_range("11-30"), do: {11, 30}
  defp parse_range("31-100"), do: {31, 100}
  defp parse_range("100+"), do: {100, 999_999}

  # Compute structural similarity
  @spec compute_similarity({integer(), integer()}, {integer(), integer()}) :: float()
  defp compute_similarity({ref_nodes, ref_edges}, {cand_nodes, cand_edges}) do
    # Node count similarity (0.0-1.0)
    node_sim = 1.0 - abs(ref_nodes - cand_nodes) / max(ref_nodes, cand_nodes)

    # Edge count similarity (0.0-1.0)
    edge_sim = 1.0 - abs(ref_edges - cand_edges) / max(ref_edges, cand_edges)

    # Weighted average (nodes weighted more heavily)
    (node_sim * 0.6 + edge_sim * 0.4)
  end

  # Sanitize key component for blackboard keys
  @spec sanitize_key_component(String.t()) :: String.t()
  defp sanitize_key_component(value) do
    value
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_-]/, "_")
  end
end
