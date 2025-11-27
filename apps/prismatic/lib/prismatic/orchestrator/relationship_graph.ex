defmodule Prismatic.Orchestrator.RelationshipGraph do
  @moduledoc """
  Artifact relationship tracking and lineage visualization.

  Provides directed graph capabilities for artifact relationships including
  lineage tracking, dependency resolution, and graph traversal.

  ## Relationship Types

  - **:derived_from** - Artifact derived from another (data transformation)
  - **:related_to** - General relationship (cross-reference)
  - **:part_of** - Part of larger collection (aggregation)
  - **:supersedes** - Replaces another artifact (versioning)
  - **:references** - References another artifact (citation)

  ## Graph Operations

  - Add/remove edges
  - Traverse relationships (BFS/DFS)
  - Find lineage chains
  - Detect cycles
  - Calculate artifact impact
  - Export graph visualizations

  ## Usage Examples

      # Add relationship
      {:ok, _} = RelationshipGraph.add_relationship(
        artifact1.id,
        artifact2.id,
        :derived_from,
        %{confidence: 0.95}
      )

      # Get all relationships for artifact
      {:ok, relationships} = RelationshipGraph.get_relationships(artifact.id)

      # Find lineage
      {:ok, lineage} = RelationshipGraph.get_lineage(artifact.id, :upstream)

      # Detect cycles
      {:ok, has_cycle} = RelationshipGraph.detect_cycle(artifact.id)
  """

  require Logger

  alias Prismatic.Orchestrator.Artifact
  alias Prismatic.Orchestrator.ArtifactStore

  @type relationship_type :: :derived_from | :related_to | :part_of | :supersedes | :references
  @type direction :: :upstream | :downstream | :both
  @type graph_format :: :dot | :json | :cytoscape

  @doc """
  Add relationship between two artifacts.

  ## Parameters

  - `source_id` - Source artifact ID
  - `target_id` - Target artifact ID
  - `type` - Relationship type
  - `metadata` - Relationship metadata (optional)

  ## Returns

  - `{:ok, relationship}` - Relationship added
  - `{:error, reason}` - Failed to add relationship

  ## Examples

      iex> {:ok, rel} = RelationshipGraph.add_relationship(
      ...>   "artifact-1",
      ...>   "artifact-2",
      ...>   :derived_from,
      ...>   %{confidence: 0.9}
      ...> )
      iex> rel.type
      :derived_from
  """
  @spec add_relationship(String.t(), String.t(), relationship_type(), map()) ::
          {:ok, map()} | {:error, term()}
  def add_relationship(source_id, target_id, type, metadata \\ %{})
      when type in [:derived_from, :related_to, :part_of, :supersedes, :references] do
    try do
      # Verify both artifacts exist
      with {:ok, source} <- ArtifactStore.get(source_id),
           {:ok, _target} <- ArtifactStore.get(target_id) do
        relationship = %{
          type: type,
          target_id: target_id,
          metadata:
            Map.put(metadata, :created_at, DateTime.utc_now() |> DateTime.truncate(:second))
        }

        # Update source artifact's relationships
        updated_relationships = [relationship | source.relationships]
        updated_artifact = %{source | relationships: updated_relationships}

        # Store updated artifact
        case ArtifactStore.store(updated_artifact) do
          {:ok, _} ->
            Logger.debug("Relationship added",
              source: source_id,
              target: target_id,
              type: type
            )

            {:ok, relationship}

          {:error, reason} ->
            {:error, {:store_failed, reason}}
        end
      else
        {:error, :not_found} ->
          {:error, :artifact_not_found}

        error ->
          error
      end
    rescue
      error ->
        Logger.error("Add relationship failed",
          source: source_id,
          target: target_id,
          error: inspect(error)
        )

        {:error, {:add_relationship_failed, error}}
    end
  end

  @doc """
  Remove relationship between artifacts.

  ## Parameters

  - `source_id` - Source artifact ID
  - `target_id` - Target artifact ID
  - `type` - Relationship type (optional, removes all if nil)

  ## Returns

  - `{:ok, removed_count}` - Number of relationships removed
  - `{:error, reason}` - Failed to remove

  ## Examples

      iex> {:ok, count} = RelationshipGraph.remove_relationship("artifact-1", "artifact-2")
      iex> is_integer(count)
      true
  """
  @spec remove_relationship(String.t(), String.t(), relationship_type() | nil) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def remove_relationship(source_id, target_id, type \\ nil) do
    try do
      case ArtifactStore.get(source_id) do
        {:ok, source} ->
          {removed, remaining} =
            Enum.split_with(source.relationships, fn rel ->
              rel.target_id == target_id and (is_nil(type) or rel.type == type)
            end)

          if length(removed) > 0 do
            updated_artifact = %{source | relationships: remaining}

            case ArtifactStore.store(updated_artifact) do
              {:ok, _} ->
                Logger.debug("Relationships removed",
                  source: source_id,
                  target: target_id,
                  count: length(removed)
                )

                {:ok, length(removed)}

              {:error, reason} ->
                {:error, {:store_failed, reason}}
            end
          else
            {:ok, 0}
          end

        {:error, :not_found} ->
          {:error, :artifact_not_found}
      end
    rescue
      error ->
        Logger.error("Remove relationship failed", error: inspect(error))
        {:error, {:remove_failed, error}}
    end
  end

  @doc """
  Get all relationships for artifact.

  ## Parameters

  - `artifact_id` - Artifact ID
  - `direction` - Relationship direction (:upstream, :downstream, :both)

  ## Returns

  - `{:ok, relationships}` - List of relationships
  - `{:error, reason}` - Failed to get relationships

  ## Examples

      iex> {:ok, rels} = RelationshipGraph.get_relationships("artifact-1")
      iex> is_list(rels)
      true

      iex> {:ok, rels} = RelationshipGraph.get_relationships("artifact-1", :upstream)
      iex> is_list(rels)
      true
  """
  @spec get_relationships(String.t(), direction()) ::
          {:ok, [map()]} | {:error, term()}
  def get_relationships(artifact_id, direction \\ :both) do
    try do
      case direction do
        :downstream ->
          # Get outgoing relationships (this artifact → others)
          case ArtifactStore.get(artifact_id) do
            {:ok, artifact} -> {:ok, artifact.relationships}
            error -> error
          end

        :upstream ->
          # Get incoming relationships (others → this artifact)
          # Query all artifacts to find references
          {:ok, all_artifacts} = ArtifactStore.query(%{})

          incoming =
            Enum.flat_map(all_artifacts, fn artifact ->
              Enum.filter(artifact.relationships, fn rel ->
                rel.target_id == artifact_id
              end)
              |> Enum.map(fn rel ->
                Map.put(rel, :source_id, artifact.id)
              end)
            end)

          {:ok, incoming}

        :both ->
          # Get both incoming and outgoing
          with {:ok, downstream} <- get_relationships(artifact_id, :downstream),
               {:ok, upstream} <- get_relationships(artifact_id, :upstream) do
            {:ok, %{downstream: downstream, upstream: upstream}}
          end
      end
    rescue
      error ->
        Logger.error("Get relationships failed",
          artifact_id: artifact_id,
          error: inspect(error)
        )

        {:error, {:get_relationships_failed, error}}
    end
  end

  @doc """
  Get artifact lineage (ancestry chain).

  Traverses relationships to build complete lineage graph.

  ## Parameters

  - `artifact_id` - Starting artifact ID
  - `direction` - Traverse direction (:upstream or :downstream)
  - `max_depth` - Maximum traversal depth (default: 10)

  ## Returns

  - `{:ok, lineage}` - Lineage graph
  - `{:error, reason}` - Traversal failed

  ## Lineage Structure

      %{
        artifact_id: "artifact-123",
        depth: 0,
        relationships: [...],
        children: [%{artifact_id: ..., depth: 1, ...}, ...]
      }

  ## Examples

      iex> {:ok, lineage} = RelationshipGraph.get_lineage("artifact-1", :upstream)
      iex> is_map(lineage)
      true
  """
  @spec get_lineage(String.t(), direction(), pos_integer()) ::
          {:ok, map()} | {:error, term()}
  def get_lineage(artifact_id, direction, max_depth \\ 10) do
    try do
      case ArtifactStore.get(artifact_id) do
        {:ok, artifact} ->
          lineage = build_lineage_tree(artifact, direction, 0, max_depth, MapSet.new())
          {:ok, lineage}

        error ->
          error
      end
    rescue
      error ->
        Logger.error("Get lineage failed", artifact_id: artifact_id, error: inspect(error))
        {:error, {:lineage_failed, error}}
    end
  end

  @doc """
  Detect cycles in relationship graph.

  ## Parameters

  - `artifact_id` - Starting artifact ID

  ## Returns

  - `{:ok, has_cycle}` - Boolean indicating cycle presence
  - `{:error, reason}` - Detection failed

  ## Examples

      iex> {:ok, has_cycle} = RelationshipGraph.detect_cycle("artifact-1")
      iex> is_boolean(has_cycle)
      true
  """
  @spec detect_cycle(String.t()) :: {:ok, boolean()} | {:error, term()}
  def detect_cycle(artifact_id) do
    try do
      has_cycle = detect_cycle_dfs(artifact_id, MapSet.new(), MapSet.new())
      {:ok, has_cycle}
    rescue
      error ->
        Logger.error("Cycle detection failed", artifact_id: artifact_id, error: inspect(error))
        {:error, {:cycle_detection_failed, error}}
    end
  end

  @doc """
  Export relationship graph to visualization format.

  ## Parameters

  - `artifact_ids` - List of artifact IDs to include in graph
  - `format` - Export format (:dot, :json, :cytoscape)

  ## Returns

  - `{:ok, graph_data}` - Exported graph
  - `{:error, reason}` - Export failed

  ## Examples

      iex> {:ok, dot} = RelationshipGraph.export_graph(["artifact-1", "artifact-2"], :dot)
      iex> String.contains?(dot, "digraph")
      true
  """
  @spec export_graph([String.t()], graph_format()) :: {:ok, String.t() | map()} | {:error, term()}
  def export_graph(artifact_ids, format \\ :dot) do
    try do
      case format do
        :dot -> export_to_dot(artifact_ids)
        :json -> export_to_json(artifact_ids)
        :cytoscape -> export_to_cytoscape(artifact_ids)
        _ -> {:error, {:unsupported_format, format}}
      end
    rescue
      error ->
        Logger.error("Graph export failed", format: format, error: inspect(error))
        {:error, {:export_failed, error}}
    end
  end

  # === Private Functions ===

  @spec build_lineage_tree(
          Artifact.t(),
          direction(),
          non_neg_integer(),
          pos_integer(),
          MapSet.t()
        ) :: map()
  defp build_lineage_tree(artifact, _direction, depth, max_depth, _visited)
       when depth >= max_depth do
    %{
      artifact_id: artifact.id,
      type: artifact.type,
      version: artifact.version,
      depth: depth,
      relationships: artifact.relationships,
      children: []
    }
  end

  defp build_lineage_tree(artifact, direction, depth, max_depth, visited) do
    if MapSet.member?(visited, artifact.id) do
      # Cycle detected - return stub
      %{
        artifact_id: artifact.id,
        type: artifact.type,
        version: artifact.version,
        depth: depth,
        cycle_detected: true,
        children: []
      }
    else
      visited = MapSet.put(visited, artifact.id)

      children =
        case direction do
          :upstream ->
            # Follow parent relationships
            if artifact.parent_id do
              case ArtifactStore.get(artifact.parent_id) do
                {:ok, parent} ->
                  [build_lineage_tree(parent, direction, depth + 1, max_depth, visited)]

                {:error, :not_found} ->
                  []
              end
            else
              []
            end

          :downstream ->
            # Follow target relationships
            Enum.flat_map(artifact.relationships, fn rel ->
              case ArtifactStore.get(rel.target_id) do
                {:ok, target} ->
                  [build_lineage_tree(target, direction, depth + 1, max_depth, visited)]

                {:error, :not_found} ->
                  []
              end
            end)
        end

      %{
        artifact_id: artifact.id,
        type: artifact.type,
        version: artifact.version,
        depth: depth,
        relationships: artifact.relationships,
        children: children
      }
    end
  end

  @spec detect_cycle_dfs(String.t(), MapSet.t(), MapSet.t()) :: boolean()
  defp detect_cycle_dfs(artifact_id, visiting, visited) do
    if MapSet.member?(visiting, artifact_id) do
      # Found a cycle
      true
    else
      if MapSet.member?(visited, artifact_id) do
        # Already processed - no cycle from this node
        false
      else
        visiting = MapSet.put(visiting, artifact_id)

        case ArtifactStore.get(artifact_id) do
          {:ok, artifact} ->
            # Check all targets
            cycle_found =
              Enum.any?(artifact.relationships, fn rel ->
                detect_cycle_dfs(rel.target_id, visiting, visited)
              end)

            if cycle_found do
              true
            else
              # Mark as visited and remove from visiting
              _visited = MapSet.put(visited, artifact_id)
              false
            end

          {:error, :not_found} ->
            false
        end
      end
    end
  end

  @spec export_to_dot([String.t()]) :: {:ok, String.t()} | {:error, term()}
  defp export_to_dot(artifact_ids) do
    edges =
      Enum.flat_map(artifact_ids, fn id ->
        case ArtifactStore.get(id) do
          {:ok, artifact} ->
            Enum.map(artifact.relationships, fn rel ->
              "  \"#{artifact.id}\" -> \"#{rel.target_id}\" [label=\"#{rel.type}\"];"
            end)

          {:error, :not_found} ->
            []
        end
      end)
      |> Enum.join("\n")

    dot = """
    digraph ArtifactGraph {
      rankdir=LR;
      node [shape=box, style=rounded];

    #{edges}
    }
    """

    {:ok, dot}
  end

  @spec export_to_json([String.t()]) :: {:ok, map()} | {:error, term()}
  defp export_to_json(artifact_ids) do
    nodes =
      Enum.map(artifact_ids, fn id ->
        case ArtifactStore.get(id) do
          {:ok, artifact} ->
            %{
              id: artifact.id,
              type: artifact.type,
              version: artifact.version,
              tags: artifact.tags
            }

          {:error, :not_found} ->
            nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    edges =
      Enum.flat_map(artifact_ids, fn id ->
        case ArtifactStore.get(id) do
          {:ok, artifact} ->
            Enum.map(artifact.relationships, fn rel ->
              %{
                source: artifact.id,
                target: rel.target_id,
                type: rel.type,
                metadata: rel.metadata
              }
            end)

          {:error, :not_found} ->
            []
        end
      end)

    graph = %{
      nodes: nodes,
      edges: edges
    }

    {:ok, graph}
  end

  @spec export_to_cytoscape([String.t()]) :: {:ok, map()} | {:error, term()}
  defp export_to_cytoscape(artifact_ids) do
    elements =
      Enum.flat_map(artifact_ids, fn id ->
        case ArtifactStore.get(id) do
          {:ok, artifact} ->
            node = %{
              data: %{
                id: artifact.id,
                type: artifact.type,
                version: artifact.version
              }
            }

            edges =
              Enum.map(artifact.relationships, fn rel ->
                %{
                  data: %{
                    source: artifact.id,
                    target: rel.target_id,
                    type: rel.type
                  }
                }
              end)

            [node | edges]

          {:error, :not_found} ->
            []
        end
      end)

    {:ok, %{elements: elements}}
  end
end
