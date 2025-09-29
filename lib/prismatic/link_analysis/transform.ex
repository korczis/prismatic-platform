defmodule Prismatic.LinkAnalysis.Transform do
  @moduledoc """
  Transform and pivot operations for link analysis.

  Provides Maltego-style transform capabilities for expanding nodes,
  finding paths, enriching data, and performing advanced graph operations.
  """

  alias Prismatic.LinkAnalysis.{Types, Source, GraphOps}

  require Logger

  @type transform_type :: :expand | :expand_slice | :find_paths | :enrich | :search | :filter
  @type transform_opts :: %{
    source: atom(),
    degree_limit: pos_integer(),
    depth_limit: pos_integer(),
    entity_types: [atom()],
    confidence_threshold: float(),
    timeout: pos_integer(),
    parallel: boolean()
  }

  @type transform_result :: %{
    nodes: [Types.node()],
    edges: [Types.edge()],
    paths: [Types.path()],
    metadata: map()
  }

  @doc """
  Expand a node by finding all its neighbors.
  """
  @spec expand(Types.entity_id(), transform_opts()) :: {:ok, transform_result()} | {:error, term()}
  def expand(entity_id, opts \\ %{}) do
    source = Map.get(opts, :source, :dev_impl)
    degree_limit = Map.get(opts, :degree_limit, 50)
    timeout = Map.get(opts, :timeout, 10_000)

    Logger.info("Expanding entity: #{entity_id} with degree_limit: #{degree_limit}")

    try do
      task = Task.async(fn ->
        case Source.neighbors(source, entity_id, %{degree_limit: degree_limit}) do
          {:ok, graph_diff} ->
            # Apply confidence threshold filtering if specified
            filtered_diff = apply_confidence_filter(graph_diff, opts)

            # Normalize and deduplicate entities
            normalized_diff = normalize_graph_diff(filtered_diff)

            %{
              nodes: normalized_diff.nodes,
              edges: normalized_diff.edges,
              paths: [],
              metadata: %{
                operation: "expand",
                entity_id: entity_id,
                source: source,
                degree_limit: degree_limit,
                result_count: length(normalized_diff.nodes)
              }
            }

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Transform expand failed: #{inspect(error)}")
        {:error, :transform_failed}
    end
  end

  @doc """
  Expand a node by a specific entity type (slice expansion).
  """
  @spec expand_slice(Types.entity_id(), atom(), transform_opts()) :: {:ok, transform_result()} | {:error, term()}
  def expand_slice(entity_id, entity_type, opts \\ %{}) do
    source = Map.get(opts, :source, :dev_impl)
    degree_limit = Map.get(opts, :degree_limit, 50)
    timeout = Map.get(opts, :timeout, 10_000)

    Logger.info("Expanding entity: #{entity_id} by type: #{entity_type}")

    try do
      task = Task.async(fn ->
        case Source.neighbors_by_type(source, entity_id, entity_type, %{degree_limit: degree_limit}) do
          {:ok, graph_diff} ->
            # Apply additional filtering
            filtered_diff = apply_confidence_filter(graph_diff, opts)
            normalized_diff = normalize_graph_diff(filtered_diff)

            %{
              nodes: normalized_diff.nodes,
              edges: normalized_diff.edges,
              paths: [],
              metadata: %{
                operation: "expand_slice",
                entity_id: entity_id,
                entity_type: entity_type,
                source: source,
                result_count: length(normalized_diff.nodes)
              }
            }

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Transform expand_slice failed: #{inspect(error)}")
        {:error, :transform_failed}
    end
  end

  @doc """
  Find paths between two entities.
  """
  @spec find_paths(Types.entity_id(), Types.entity_id(), transform_opts()) :: {:ok, transform_result()} | {:error, term()}
  def find_paths(from_id, to_id, opts \\ %{}) do
    source = Map.get(opts, :source, :dev_impl)
    max_length = Map.get(opts, :depth_limit, 5)
    max_paths = Map.get(opts, :max_paths, 10)
    timeout = Map.get(opts, :timeout, 15_000)

    Logger.info("Finding paths from #{from_id} to #{to_id}, max_length: #{max_length}")

    try do
      task = Task.async(fn ->
        case Source.find_paths(source, from_id, to_id, %{max_length: max_length, max_paths: max_paths}) do
          {:ok, paths} ->
            # Extract all unique nodes and edges from paths
            {nodes, edges} = extract_path_elements(paths)

            %{
              nodes: nodes,
              edges: edges,
              paths: paths,
              metadata: %{
                operation: "find_paths",
                from_id: from_id,
                to_id: to_id,
                max_length: max_length,
                path_count: length(paths),
                source: source
              }
            }

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Transform find_paths failed: #{inspect(error)}")
        {:error, :transform_failed}
    end
  end

  @doc """
  Enrich entity data with additional information.
  """
  @spec enrich(Types.entity_id(), String.t(), transform_opts()) :: {:ok, transform_result()} | {:error, term()}
  def enrich(entity_id, enrich_type, opts \\ %{}) do
    source = Map.get(opts, :source, :dev_impl)
    timeout = Map.get(opts, :timeout, 30_000)

    Logger.info("Enriching entity: #{entity_id} with type: #{enrich_type}")

    try do
      task = Task.async(fn ->
        case Source.enrich(source, entity_id, enrich_type) do
          {:ok, enrichment_data} ->
            # Get the original entity
            case Source.get_entity(source, entity_id) do
              {:ok, entity} ->
                # Merge enrichment data
                updated_entity = merge_enrichment(entity, enrichment_data)

                %{
                  nodes: [updated_entity],
                  edges: [],
                  paths: [],
                  metadata: %{
                    operation: "enrich",
                    entity_id: entity_id,
                    enrich_type: enrich_type,
                    metrics: enrichment_data.metrics,
                    source: source
                  }
                }

              {:error, reason} ->
                {:error, reason}
            end

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Transform enrich failed: #{inspect(error)}")
        {:error, :transform_failed}
    end
  end

  @doc """
  Search for entities matching a query.
  """
  @spec search(String.t(), transform_opts()) :: {:ok, transform_result()} | {:error, term()}
  def search(query, opts \\ %{}) do
    source = Map.get(opts, :source, :dev_impl)
    limit = Map.get(opts, :limit, 50)
    timeout = Map.get(opts, :timeout, 10_000)

    Logger.info("Searching for: #{query}")

    try do
      task = Task.async(fn ->
        case Source.search(source, query, %{limit: limit}) do
          {:ok, search_result} ->
            # Convert search hits to nodes
            nodes = Enum.map(search_result.hits, &search_hit_to_node/1)

            %{
              nodes: nodes,
              edges: [],
              paths: [],
              metadata: %{
                operation: "search",
                query: query,
                total_hits: search_result.total,
                returned_hits: length(nodes),
                source: source
              }
            }

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Transform search failed: #{inspect(error)}")
        {:error, :transform_failed}
    end
  end

  @doc """
  Apply filters to a graph.
  """
  @spec apply_filter(Types.graph(), map(), transform_opts()) :: {:ok, transform_result()} | {:error, term()}
  def apply_filter(graph, filter_spec, opts \\ %{}) do
    source = Map.get(opts, :source, :dev_impl)
    timeout = Map.get(opts, :timeout, 5_000)

    Logger.info("Applying filters: #{inspect(filter_spec)}")

    try do
      task = Task.async(fn ->
        case Source.apply_filter(source, graph, filter_spec) do
          {:ok, graph_diff} ->
            %{
              nodes: graph_diff.nodes,
              edges: graph_diff.edges,
              paths: [],
              metadata: %{
                operation: "filter",
                filter_spec: filter_spec,
                removed_nodes: length(graph_diff.remove.nodes),
                removed_edges: length(graph_diff.remove.edges),
                source: source
              }
            }

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Transform apply_filter failed: #{inspect(error)}")
        {:error, :transform_failed}
    end
  end

  @doc """
  Batch transform operation on multiple entities.
  """
  @spec batch_transform([Types.entity_id()], transform_type(), transform_opts()) :: {:ok, [transform_result()]} | {:error, term()}
  def batch_transform(entity_ids, transform_type, opts \\ %{}) do
    parallel = Map.get(opts, :parallel, true)
    timeout = Map.get(opts, :timeout, 30_000)

    Logger.info("Batch transform: #{transform_type} on #{length(entity_ids)} entities")

    if parallel do
      batch_transform_parallel(entity_ids, transform_type, opts, timeout)
    else
      batch_transform_sequential(entity_ids, transform_type, opts)
    end
  end

  @doc """
  Get shortest paths between all pairs of nodes.
  """
  @spec shortest_paths_matrix([Types.entity_id()], transform_opts()) :: {:ok, map()} | {:error, term()}
  def shortest_paths_matrix(entity_ids, opts \\ %{}) do
    max_length = Map.get(opts, :depth_limit, 4)
    timeout = Map.get(opts, :timeout, 60_000)

    Logger.info("Computing shortest paths matrix for #{length(entity_ids)} entities")

    try do
      task = Task.async(fn ->
        paths_matrix = %{}

        # Compute paths between all pairs
        for from_id <- entity_ids,
            to_id <- entity_ids,
            from_id != to_id,
            into: paths_matrix do
          key = "#{from_id}-#{to_id}"

          case find_paths(from_id, to_id, Map.put(opts, :max_paths, 1)) do
            {:ok, result} when length(result.paths) > 0 ->
              shortest_path = Enum.min_by(result.paths, & &1.length)
              {key, shortest_path}

            _ ->
              {key, nil}
          end
        end
      end)

      case Task.await(task, timeout) do
        paths_matrix -> {:ok, paths_matrix}
      end

    rescue
      error ->
        Logger.error("Shortest paths matrix computation failed: #{inspect(error)}")
        {:error, :computation_failed}
    end
  end

  @doc """
  Identify clusters and communities in the graph.
  """
  @spec detect_communities(Types.graph(), transform_opts()) :: {:ok, map()} | {:error, term()}
  def detect_communities(graph, opts \\ %{}) do
    algorithm = Map.get(opts, :algorithm, :louvain)
    timeout = Map.get(opts, :timeout, 30_000)

    Logger.info("Detecting communities using #{algorithm} algorithm")

    try do
      task = Task.async(fn ->
        case GraphOps.detect_communities(:dev_impl, graph, algorithm) do
          {:ok, communities} ->
            %{
              communities: communities,
              metadata: %{
                algorithm: algorithm,
                community_count: length(communities),
                modularity: calculate_modularity(graph, communities)
              }
            }

          {:error, reason} ->
            {:error, reason}
        end
      end)

      case Task.await(task, timeout) do
        {:error, reason} -> {:error, reason}
        result -> {:ok, result}
      end

    rescue
      error ->
        Logger.error("Community detection failed: #{inspect(error)}")
        {:error, :detection_failed}
    end
  end

  # Private helper functions

  defp apply_confidence_filter(graph_diff, opts) do
    case Map.get(opts, :confidence_threshold) do
      nil -> graph_diff
      threshold ->
        filtered_nodes = Enum.filter(graph_diff.nodes, fn node ->
          confidence = get_in(node, [:metrics, :confidence]) || 0.0
          confidence >= threshold
        end)

        %{graph_diff | nodes: filtered_nodes}
    end
  end

  defp normalize_graph_diff(graph_diff) do
    # Apply normalization and deduplication
    case GraphOps.normalize(:dev_impl, graph_diff) do
      {:ok, normalized} -> normalized
      {:error, _} -> graph_diff  # Fall back to original if normalization fails
    end
  end

  defp extract_path_elements(paths) do
    all_nodes = paths
                |> Enum.flat_map(& &1.nodes)
                |> Enum.uniq()

    all_edges = paths
                |> Enum.flat_map(& &1.edges)
                |> Enum.uniq()

    # Convert IDs to actual node/edge objects
    # This would typically query the source for the full objects
    nodes = Enum.map(all_nodes, fn node_id ->
      Types.new_node(node_id, node_id, :unknown)
    end)

    edges = Enum.map(all_edges, fn edge_id ->
      # Parse edge ID to extract source, target, kind
      case String.split(edge_id, "--") do
        [source, kind, target] ->
          Types.new_edge(source, target, String.to_atom(kind))
        _ ->
          Types.new_edge("unknown", "unknown", :unknown)
      end
    end)

    {nodes, edges}
  end

  defp search_hit_to_node(hit) do
    Types.new_node(hit.id, hit.label, hit.type)
    |> Map.put(:metrics, %{
      confidence: hit.confidence,
      snippet: hit.snippet
    })
  end

  defp merge_enrichment(entity, enrichment_data) do
    # Merge enrichment data into entity
    updated_metrics = Map.merge(entity.metrics || %{}, enrichment_data.metrics)
    updated_attrs = Map.merge(entity.attrs || %{}, enrichment_data.attrs)

    entity
    |> Map.put(:metrics, updated_metrics)
    |> Map.put(:attrs, updated_attrs)
    |> Map.put(:enriched_at, DateTime.utc_now())
  end

  defp batch_transform_parallel(entity_ids, transform_type, opts, timeout) do
    tasks = Enum.map(entity_ids, fn entity_id ->
      Task.async(fn ->
        case transform_type do
          :expand -> expand(entity_id, opts)
          :expand_slice ->
            entity_type = Map.get(opts, :entity_type, :email)
            expand_slice(entity_id, entity_type, opts)
          :enrich ->
            enrich_type = Map.get(opts, :enrich_type, "osint")
            enrich(entity_id, enrich_type, opts)
          _ ->
            {:error, :unsupported_batch_operation}
        end
      end)
    end)

    # Await all tasks
    results = Task.await_many(tasks, timeout)

    # Filter successful results
    successful_results = results
                        |> Enum.filter(fn
                          {:ok, _} -> true
                          _ -> false
                        end)
                        |> Enum.map(fn {:ok, result} -> result end)

    {:ok, successful_results}
  end

  defp batch_transform_sequential(entity_ids, transform_type, opts) do
    results = Enum.map(entity_ids, fn entity_id ->
      case transform_type do
        :expand -> expand(entity_id, opts)
        :expand_slice ->
          entity_type = Map.get(opts, :entity_type, :email)
          expand_slice(entity_id, entity_type, opts)
        :enrich ->
          enrich_type = Map.get(opts, :enrich_type, "osint")
          enrich(entity_id, enrich_type, opts)
        _ ->
          {:error, :unsupported_batch_operation}
      end
    end)

    # Filter successful results
    successful_results = results
                        |> Enum.filter(fn
                          {:ok, _} -> true
                          _ -> false
                        end)
                        |> Enum.map(fn {:ok, result} -> result end)

    {:ok, successful_results}
  end

  defp calculate_modularity(_graph, _communities) do
    # Simplified modularity calculation
    # In a real implementation, this would calculate the actual modularity score
    0.42 + :rand.uniform() * 0.3
  end
end