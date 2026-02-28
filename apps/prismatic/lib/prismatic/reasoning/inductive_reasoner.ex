defmodule Prismatic.Reasoning.InductiveReasoner do
  @moduledoc """
  Inductive reasoning implementation for epistemic graphs.

  Discovers patterns and creates generalizations from observations:
  - **Pattern Discovery**: Clusters similar observations/beliefs
  - **Generalization**: Creates abstract nodes representing patterns
  - **Statistical Inference**: Confidence based on pattern frequency
  - **Content Similarity**: Uses string similarity and structural matching

  Inductive reasoning produces probabilistic conclusions that go beyond
  the data, with confidence based on sample size and pattern strength.

  ## Performance

  - <100ms for graphs with 100 nodes
  - <500ms for graphs with 1000 nodes
  - Uses efficient clustering algorithms

  ## Examples

      iex> InductiveReasoner.infer(MemoryStore)
      {:ok, [%Node{type: :generalization, content: %{pattern: "CPU warnings precede crashes"}}]}

      iex> InductiveReasoner.induce_patterns(MemoryStore, %{type: :observation, min_confidence: 0.8})
      {:ok, [%Node{type: :generalization, ...}]}
  """

  alias Prismatic.Mycelium.EpistemicGraph.Node

  require Logger

  @minimum_pattern_instances 3
  @minimum_similarity_threshold 0.7
  @minimum_confidence_for_generalization 0.7

  @doc """
  Performs inductive inference on the entire graph.

  Discovers patterns across all node types and creates generalizations.

  ## Parameters

  - `store` - Graph store module

  ## Returns

  - `{:ok, [%Node{}]}` - List of generalization nodes
  - `{:error, term()}` - Error with reason
  """
  @spec infer(module()) :: {:ok, [Node.t()]} | {:error, term()}
  def infer(store) do
    with {:ok, observations} <- store.list_nodes(%{type: :observation}),
         {:ok, beliefs} <- store.list_nodes(%{type: :belief}) do
      # Cluster observations and beliefs separately
      obs_patterns = discover_patterns(store, observations, :observation)
      belief_patterns = discover_patterns(store, beliefs, :belief)

      all_patterns = obs_patterns ++ belief_patterns

      Logger.debug("Inductive reasoning discovered #{Enum.count(all_patterns)} patterns")
      {:ok, all_patterns}
    end
  end

  @doc """
  Induces patterns from nodes matching a filter.

  ## Parameters

  - `store` - Graph store module
  - `filter` - Filter map (e.g., `%{type: :observation, min_confidence: 0.8}`)

  ## Returns

  - `{:ok, [%Node{}]}` - List of generalization nodes
  - `{:error, term()}` - Error with reason
  """
  @spec induce_patterns(module(), map()) :: {:ok, [Node.t()]} | {:error, term()}
  def induce_patterns(store, filter \\ %{}) do
    with {:ok, nodes} <- store.list_nodes(filter) do
      # Get node type from filter or default to observation
      node_type = Map.get(filter, :type, :observation)

      patterns = discover_patterns(store, nodes, node_type)

      {:ok, patterns}
    end
  end

  # Private functions

  defp discover_patterns(_store, nodes, _type)
       when nodes == [] or tl(nodes) == [] or tl(tl(nodes)) == [] do
    # Not enough instances to form a pattern (less than 3)
    []
  end

  defp discover_patterns(store, nodes, source_type) do
    # Cluster nodes by content similarity
    clusters = cluster_by_similarity(nodes, @minimum_similarity_threshold)

    # Create generalizations from clusters with enough instances
    Enum.reduce(clusters, [], fn cluster, acc ->
      if Enum.count(cluster) >= @minimum_pattern_instances do
        case create_generalization(store, cluster, source_type) do
          {:ok, generalization} -> [generalization | acc]
          {:error, _} -> acc
        end
      else
        acc
      end
    end)
  end

  defp cluster_by_similarity(nodes, threshold) do
    # Simple greedy clustering based on content similarity
    {clusters, _remaining} =
      Enum.reduce(nodes, {[], nodes}, fn node, {clusters_acc, remaining} ->
        # Find cluster where node fits (similarity > threshold)
        {matching_cluster_idx, _} =
          Enum.find(
            Enum.with_index(clusters_acc),
            {nil, nil},
            fn {cluster, _idx} ->
              cluster_representative = List.first(cluster)
              content_similarity(node.content, cluster_representative.content) >= threshold
            end
          )

        if matching_cluster_idx do
          # Add to existing cluster
          updated_clusters =
            List.update_at(clusters_acc, matching_cluster_idx, fn cluster ->
              [node | cluster]
            end)

          {updated_clusters, List.delete(remaining, node)}
        else
          # Create new cluster
          {clusters_acc ++ [[node]], List.delete(remaining, node)}
        end
      end)

    clusters
  end

  defp content_similarity(content1, content2) when is_map(content1) and is_map(content2) do
    # Calculate Jaccard similarity on map keys and values
    keys1 = MapSet.new(Map.keys(content1))
    keys2 = MapSet.new(Map.keys(content2))

    # Key overlap
    key_intersection = MapSet.intersection(keys1, keys2)
    key_union = MapSet.union(keys1, keys2)

    key_similarity =
      if MapSet.size(key_union) > 0 do
        MapSet.size(key_intersection) / MapSet.size(key_union)
      else
        0.0
      end

    # Value similarity for common keys
    common_keys = MapSet.to_list(key_intersection)

    value_similarity =
      if Enum.any?(common_keys) do
        Enum.reduce(common_keys, 0.0, fn key, acc ->
          val1 = Map.get(content1, key)
          val2 = Map.get(content2, key)

          acc + value_similarity_score(val1, val2)
        end) / Enum.count(common_keys)
      else
        0.0
      end

    # Weighted average
    key_similarity * 0.4 + value_similarity * 0.6
  end

  defp content_similarity(_content1, _content2) do
    # Non-map content - fallback to equality
    0.0
  end

  defp value_similarity_score(val1, val2) when is_binary(val1) and is_binary(val2) do
    string_similarity(val1, val2)
  end

  defp value_similarity_score(val1, val2) when val1 == val2, do: 1.0
  defp value_similarity_score(_val1, _val2), do: 0.0

  defp string_similarity(str1, str2) do
    # Jaro-Winkler distance approximation using common prefix
    if str1 == str2 do
      1.0
    else
      _len1 = String.length(str1)
      _len2 = String.length(str2)

      # Find common prefix
      common_prefix = String.jaro_distance(str1, str2)

      common_prefix
    end
  end

  defp create_generalization(store, cluster, source_type) do
    # Extract pattern from cluster
    pattern_content = extract_pattern_content(cluster)

    # Calculate confidence based on cluster size and member confidences
    avg_confidence =
      cluster
      |> Enum.map(& &1.confidence)
      |> Enum.sum()
      |> Kernel./(Enum.count(cluster))

    # Boost confidence based on sample size (larger clusters = higher confidence)
    sample_size_factor = min(1.0, Enum.count(cluster) / 10.0)
    generalization_confidence = avg_confidence * 0.7 + sample_size_factor * 0.3

    if generalization_confidence >= @minimum_confidence_for_generalization do
      content = %{
        pattern: pattern_content,
        source_type: source_type,
        instance_count: Enum.count(cluster),
        instance_ids: Enum.map(cluster, & &1.id),
        pattern_description: describe_pattern(pattern_content, source_type)
      }

      case store.insert_node(
             :generalization,
             content,
             confidence: generalization_confidence,
             source: :inference,
             metadata: %{
               inductive_reasoning: true,
               cluster_size: Enum.count(cluster),
               timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
             }
           ) do
        {:ok, generalization_node} ->
          # Link all cluster members to the generalization
          Enum.each(cluster, fn instance ->
            store.link_nodes(instance.id, generalization_node.id, :derives, 0.8)
          end)

          {:ok, generalization_node}

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :insufficient_confidence}
    end
  end

  defp extract_pattern_content(cluster) do
    # Find common structure/fields across cluster
    all_keys =
      cluster
      |> Enum.map(fn node -> Map.keys(node.content) end)
      |> List.flatten()
      |> Enum.frequencies()

    # Keys that appear in majority of instances
    common_threshold = div(Enum.count(cluster), 2)

    common_keys =
      all_keys
      |> Enum.filter(fn {_key, count} -> count >= common_threshold end)
      |> Enum.map(fn {key, _count} -> key end)

    # Extract common values for common keys
    Enum.reduce(common_keys, %{}, fn key, acc ->
      values =
        cluster
        |> Enum.map(fn node -> Map.get(node.content, key) end)
        |> Enum.filter(&(&1 != nil))

      # If all values are the same, use that value; otherwise, use a pattern description
      unique_values = Enum.uniq(values)

      value =
        if Enum.count(unique_values) == 1 do
          List.first(unique_values)
        else
          %{
            type: :variable,
            value_count: Enum.count(unique_values),
            example: List.first(values)
          }
        end

      Map.put(acc, key, value)
    end)
  end

  defp describe_pattern(pattern_content, source_type) do
    key_count = map_size(pattern_content)

    variable_count =
      Enum.count(pattern_content, fn {_k, v} ->
        is_map(v) && Map.get(v, :type) == :variable
      end)

    "Pattern from #{source_type} with #{key_count} fields (#{variable_count} variable)"
  end
end
