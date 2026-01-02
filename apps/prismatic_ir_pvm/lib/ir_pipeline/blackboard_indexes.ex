defmodule IRPipeline.BlackboardIndexes do
  @moduledoc """
  Efficient multi-dimensional indexing strategy for IR/PVM blackboard data.

  Provides fast lookups for:
  - Complexity × Domain queries (e.g., "all moderate email_intelligence graphs")
  - Performance × Complexity (e.g., "all slow complex graphs")
  - Domain × Node count (e.g., "all medium-sized legal graphs")

  ## Architecture

  Uses denormalized indexes in blackboard for O(1) lookups:
  - Primary indexes (single dimension)
  - Composite indexes (two dimensions)
  - Inverted indexes (reverse lookups)

  ## Index Structures

  ```
  # Primary indexes (managed by BlackboardAdapter and BlackboardTracer)
  ir:graphs:complexity:{level}:list
  ir:graphs:domain:{domain}:list
  ir:graphs:nodes:{range}:list
  pvm:traces:performance:{percentile}:list

  # Composite indexes (managed by this module)
  ir:composite:complexity-domain:{level}-{domain}:list
  ir:composite:performance-complexity:{percentile}-{level}:list
  ir:composite:domain-nodecount:{domain}-{range}:list

  # Inverted indexes (graph_id → metadata)
  ir:inverted:graph:{graph_id}:indexes    # Which indexes contain this graph
  ```

  ## Performance Targets

  - Index update: <10ms (p99)
  - Composite query: <20ms (p99)
  - Memory per graph: <1KB indexes
  - Index consistency: 100% (no orphaned entries)

  ## Usage

      # Update composite indexes after storing graph
      :ok = BlackboardIndexes.update_composite_indexes(graph_id, %{
        complexity: :moderate,
        domain: "email_intelligence",
        node_range: "11-30"
      })

      # Query by complexity and domain
      {:ok, graph_ids} = BlackboardIndexes.query_composite(:complexity_domain,
        complexity: :moderate,
        domain: "email_intelligence"
      )

      # Remove graph from all indexes
      :ok = BlackboardIndexes.remove_from_all_indexes(graph_id)
  """

  alias Prismatic.MCP.Client, as: MCPClient
  require Logger

  @vsn "1.0.0"

  @frame "ir_graphs"

  # === Public API ===

  @doc """
  Update composite indexes for a graph.

  Creates or updates multi-dimensional index entries for fast cross-dimension queries.

  ## Parameters

  - `graph_id` - Graph identifier
  - `attributes` - Map with indexable attributes:
    - `:complexity` - Complexity level (:simple | :moderate | :complex)
    - `:domain` - Domain string
    - `:node_range` - Node count range ("0-10", "11-30", "31-100", "100+")
    - `:performance` - Performance percentile (:p50 | :p95 | :p99) (for PVM traces)

  ## Returns

  - `:ok` - Indexes updated successfully
  - `{:error, term()}` - Error details

  ## Examples

      :ok = BlackboardIndexes.update_composite_indexes("graph-123", %{
        complexity: :moderate,
        domain: "email_intelligence",
        node_range: "11-30"
      })
  """
  @spec update_composite_indexes(String.t(), map()) :: :ok | {:error, term()}
  @doc """
  Updates composite indexes given graph id and given attributes.

    iex> IRPipeline.BlackboardIndexes.update_composite_indexes("id_1", arg_1)
    {:ok, updated}

    iex> IRPipeline.BlackboardIndexes.update_composite_indexes("id_2", arg_2)
    {:ok, updated}

    iex> IRPipeline.BlackboardIndexes.update_composite_indexes("id_3", arg_3)
    {:ok, updated}
  """
  def update_composite_indexes(graph_id, attributes)
      when is_binary(graph_id) and is_map(attributes) do
    with :ok <- update_complexity_domain_index(graph_id, attributes),
         :ok <- update_domain_nodecount_index(graph_id, attributes),
         :ok <- update_inverted_index(graph_id, attributes) do
      :ok
    else
      {:error, reason} = error ->
        Logger.error("[BlackboardIndexes] Failed to update composite indexes",
          graph_id: graph_id,
          error: inspect(reason)
        )

        error
    end
  end

  @doc """
  Query composite index.

  ## Parameters

  - `index_type` - Composite index type (:complexity_domain | :domain_nodecount | :performance_complexity)
  - `query_params` - Query parameters matching index type

  ## Returns

  - `{:ok, [graph_id]}` - List of matching graph IDs
  - `{:error, term()}` - Error details

  ## Examples

      # Query by complexity and domain
      {:ok, graph_ids} = BlackboardIndexes.query_composite(:complexity_domain,
        complexity: :moderate,
        domain: "email_intelligence"
      )

      # Query by domain and node count range
      {:ok, graph_ids} = BlackboardIndexes.query_composite(:domain_nodecount,
        domain: "legal_analysis",
        node_range: "31-100"
      )
  """
  @spec query_composite(atom(), keyword()) :: {:ok, [String.t()]} | {:error, term()}
  @doc """
  Executes query composite.

    iex> IRPipeline.BlackboardIndexes.query_composite(arg_1, %{})
    result

    iex> IRPipeline.BlackboardIndexes.query_composite(arg_2, %{})
    result

    iex> IRPipeline.BlackboardIndexes.query_composite(arg_3, %{})
    result
  """
  def query_composite(index_type, query_params) do
    case index_type do
      :complexity_domain ->
        complexity = Keyword.fetch!(query_params, :complexity)
        domain = Keyword.fetch!(query_params, :domain)
        query_complexity_domain_index(complexity, domain)

      :domain_nodecount ->
        domain = Keyword.fetch!(query_params, :domain)
        node_range = Keyword.fetch!(query_params, :node_range)
        query_domain_nodecount_index(domain, node_range)

      :performance_complexity ->
        performance = Keyword.fetch!(query_params, :performance)
        complexity = Keyword.fetch!(query_params, :complexity)
        query_performance_complexity_index(performance, complexity)

      _ ->
        {:error, :invalid_index_type}
    end
  end

  @doc """
  Remove graph from all indexes.

  Cleans up all index entries for a graph when it's deleted.

  ## Parameters

  - `graph_id` - Graph identifier

  ## Returns

  - `:ok` - Graph removed from all indexes
  - `{:error, term()}` - Error details

  ## Examples

      :ok = BlackboardIndexes.remove_from_all_indexes("graph-123")
  """
  @spec remove_from_all_indexes(String.t()) :: :ok | {:error, term()}
  @doc """
  Removes from all indexes given graph id.

    iex> IRPipeline.BlackboardIndexes.remove_from_all_indexes("id_1")
    result

    iex> IRPipeline.BlackboardIndexes.remove_from_all_indexes("id_2")
    result

    iex> IRPipeline.BlackboardIndexes.remove_from_all_indexes("id_3")
    result
  """
  def remove_from_all_indexes(graph_id) when is_binary(graph_id) do
    # Get inverted index to find which indexes contain this graph
    inverted_key = "ir:inverted:graph:#{graph_id}:indexes"

    case MCPClient.retrieve(inverted_key, frame: @frame) do
      {:ok, %{"index_keys" => index_keys}} when is_list(index_keys) ->
        # Remove from each index
        Enum.each(index_keys, fn index_key ->
          remove_from_index(index_key, graph_id)
        end)

        # Remove inverted index entry
        MCPClient.delete(inverted_key, frame: @frame)

        :ok

      {:ok, _other} ->
        :ok

      {:error, :not_found} ->
        :ok

      {:error, reason} = error ->
        Logger.error("[BlackboardIndexes] Failed to remove from indexes",
          graph_id: graph_id,
          error: inspect(reason)
        )

        error
    end
  end

  @doc """
  Rebuild all indexes from existing graphs.

  Useful for recovery or after index corruption.

  ## Returns

  - `{:ok, stats}` - Rebuild statistics
  - `{:error, term()}` - Error details

  ## Examples

      {:ok, stats} = BlackboardIndexes.rebuild_indexes()
      # => %{graphs_processed: 150, indexes_created: 450, duration_ms: 1234}
  """
  @spec rebuild_indexes() :: {:ok, map()} | {:error, term()}
  def rebuild_indexes do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[BlackboardIndexes] Starting index rebuild")

    # Query all graphs
    case MCPClient.query(@frame, limit: 10_000) do
      {:ok, entries} ->
        graphs_processed =
          entries
          |> Enum.filter(fn entry ->
            key = entry["key"] || Map.get(entry, :key)
            String.starts_with?(key, "ir:graphs:id:")
          end)
          |> Enum.map(fn entry ->
            # Extract graph_id from key
            key = entry["key"] || Map.get(entry, :key)
            graph_id = String.replace(key, "ir:graphs:id:", "")

            # Get metadata
            metadata_key = "ir:graphs:metadata:#{graph_id}"

            case MCPClient.retrieve(metadata_key, frame: @frame) do
              {:ok, metadata} ->
                # Rebuild indexes
                attributes = %{
                  complexity: string_to_atom(metadata["complexity"] || Map.get(metadata, :complexity)),
                  domain: metadata["domain"] || Map.get(metadata, :domain),
                  node_range:
                    compute_node_range(metadata["node_count"] || Map.get(metadata, :node_count, 0))
                }

                update_composite_indexes(graph_id, attributes)
                1

              _ ->
                0
            end
          end)
          |> Enum.sum()

        duration_ms = System.monotonic_time(:millisecond) - start_time

        stats = %{
          graphs_processed: graphs_processed,
          indexes_created: graphs_processed * 3,
          duration_ms: duration_ms
        }

        Logger.info("[BlackboardIndexes] Index rebuild complete",
          stats: stats
        )

        {:ok, stats}

      {:error, reason} = error ->
        Logger.error("[BlackboardIndexes] Index rebuild failed",
          error: inspect(reason)
        )

        error
    end
  end

  # === Private Helpers ===

  # Update complexity-domain composite index
  @spec update_complexity_domain_index(String.t(), map()) :: :ok | {:error, term()}
  defp update_complexity_domain_index(graph_id, %{complexity: complexity, domain: domain})
       when not is_nil(complexity) and not is_nil(domain) do
    sanitized_domain = sanitize_key_component(domain)
    index_key = "ir:composite:complexity-domain:#{complexity}-#{sanitized_domain}:list"

    add_to_index(index_key, graph_id)
  end

  defp update_complexity_domain_index(_graph_id, _attributes), do: :ok

  # Update domain-nodecount composite index
  @spec update_domain_nodecount_index(String.t(), map()) :: :ok | {:error, term()}
  defp update_domain_nodecount_index(graph_id, %{domain: domain, node_range: node_range})
       when not is_nil(domain) and not is_nil(node_range) do
    sanitized_domain = sanitize_key_component(domain)
    index_key = "ir:composite:domain-nodecount:#{sanitized_domain}-#{node_range}:list"

    add_to_index(index_key, graph_id)
  end

  defp update_domain_nodecount_index(_graph_id, _attributes), do: :ok

  # Update inverted index (graph_id → list of index keys)
  @spec update_inverted_index(String.t(), map()) :: :ok | {:error, term()}
  defp update_inverted_index(graph_id, attributes) do
    index_keys = build_index_key_list(graph_id, attributes)

    inverted_key = "ir:inverted:graph:#{graph_id}:indexes"

    case MCPClient.store(inverted_key, %{"index_keys" => index_keys}, frame: @frame) do
      {:ok, _} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  # Build list of index keys for inverted index
  @spec build_index_key_list(String.t(), map()) :: [String.t()]
  defp build_index_key_list(_graph_id, attributes) do
    index_keys = []
    complexity = Map.get(attributes, :complexity)
    domain = Map.get(attributes, :domain)
    node_range = Map.get(attributes, :node_range)

    # Add complexity-domain key
    index_keys =
      if complexity && domain do
        sanitized_domain = sanitize_key_component(domain)
        key = "ir:composite:complexity-domain:#{complexity}-#{sanitized_domain}:list"
        [key | index_keys]
      else
        index_keys
      end

    # Add domain-nodecount key
    index_keys =
      if domain && node_range do
        sanitized_domain = sanitize_key_component(domain)
        key = "ir:composite:domain-nodecount:#{sanitized_domain}-#{node_range}:list"
        [key | index_keys]
      else
        index_keys
      end

    index_keys
  end

  # Query complexity-domain composite index
  @spec query_complexity_domain_index(atom(), String.t()) ::
          {:ok, [String.t()]} | {:error, term()}
  defp query_complexity_domain_index(complexity, domain) do
    sanitized_domain = sanitize_key_component(domain)
    index_key = "ir:composite:complexity-domain:#{complexity}-#{sanitized_domain}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        {:ok, graph_ids}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Query domain-nodecount composite index
  @spec query_domain_nodecount_index(String.t(), String.t()) ::
          {:ok, [String.t()]} | {:error, term()}
  defp query_domain_nodecount_index(domain, node_range) do
    sanitized_domain = sanitize_key_component(domain)
    index_key = "ir:composite:domain-nodecount:#{sanitized_domain}-#{node_range}:list"

    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        {:ok, graph_ids}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Query performance-complexity composite index (for PVM traces)
  @spec query_performance_complexity_index(atom(), atom()) ::
          {:ok, [String.t()]} | {:error, term()}
  defp query_performance_complexity_index(performance, complexity) do
    index_key = "pvm:composite:performance-complexity:#{performance}-#{complexity}:list"

    case MCPClient.retrieve(index_key, frame: "pvm_traces") do
      {:ok, %{"trace_refs" => trace_refs}} when is_list(trace_refs) ->
        {:ok, trace_refs}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Add graph_id to index
  @spec add_to_index(String.t(), String.t()) :: :ok | {:error, term()}
  defp add_to_index(index_key, graph_id) do
    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        # Add if not already present
        updated_ids =
          if graph_id in graph_ids do
            graph_ids
          else
            [graph_id | graph_ids]
          end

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

  # Remove graph_id from index
  @spec remove_from_index(String.t(), String.t()) :: :ok
  defp remove_from_index(index_key, graph_id) do
    case MCPClient.retrieve(index_key, frame: @frame) do
      {:ok, %{"graph_ids" => graph_ids}} when is_list(graph_ids) ->
        updated_ids = List.delete(graph_ids, graph_id)

        if updated_ids == [] do
          # Delete empty index
          MCPClient.delete(index_key, frame: @frame)
        else
          MCPClient.store(index_key, %{"graph_ids" => updated_ids}, frame: @frame)
        end

      _ ->
        :ok
    end

    :ok
  end

  # Sanitize key component
  @spec sanitize_key_component(String.t()) :: String.t()
  defp sanitize_key_component(value) when is_binary(value) do
    value
    |> String.downcase()
    |> String.replace(~r/[^a-z0-9_-]/, "_")
  end

  defp sanitize_key_component(_), do: "unknown"

  # Memory Safety: Valid complexity levels for IR graphs
  @valid_complexity_levels ~w(simple moderate complex)a

  # Convert string to atom safely with whitelist validation
  # Memory Safety: Only allows pre-defined complexity levels
  @spec string_to_atom(any()) :: atom() | nil
  defp string_to_atom(value) when is_binary(value) do
    case String.downcase(value) do
      "simple" -> :simple
      "moderate" -> :moderate
      "complex" -> :complex
      # Return nil for unknown values instead of creating atoms
      _other -> nil
    end
  end

  defp string_to_atom(value) when is_atom(value) do
    if value in @valid_complexity_levels, do: value, else: nil
  end

  defp string_to_atom(_), do: nil

  # Compute node count range
  @spec compute_node_range(integer()) :: String.t()
  defp compute_node_range(count) when count <= 10, do: "0-10"
  defp compute_node_range(count) when count <= 30, do: "11-30"
  defp compute_node_range(count) when count <= 100, do: "31-100"
  defp compute_node_range(_count), do: "100+"
end
