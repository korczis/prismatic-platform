defmodule Prismatic.Epistemic.SelfDeep.KuzuLayer do
  @moduledoc """
  KUZU EVIDENCE GRAPH LAYER FOR SELF-DEEP ANALYSIS
  =================================================

  Implements the OBSERVATION layer of the Self-Deep Epistemic pipeline.
  Stores and queries observable digital footprint evidence in KuzuDB graph.

  ## Node Types

  - `ContentArtifact` - Observable digital content
  - `Metadata` - Factual attributes
  - `WeakSignal` - Patterns requiring interpretation

  ## Edge Types

  - `:has_metadata` - ContentArtifact → Metadata
  - `:generates_signal` - ContentArtifact → WeakSignal
  - `:correlated_with` - WeakSignal → WeakSignal
  - `:observed_on` - ContentArtifact → Platform
  - `:same_subject` - ContentArtifact → ContentArtifact

  ## Usage

      alias Prismatic.Epistemic.SelfDeep.KuzuLayer

      # Store content artifact
      {:ok, node_id} = KuzuLayer.store_artifact(artifact)

      # Query artifacts by platform
      {:ok, artifacts} = KuzuLayer.query_artifacts_by_platform(:linkedin)

      # Find correlated signals
      {:ok, signals} = KuzuLayer.find_correlated_signals(signal_id)
  """

  alias Prismatic.Epistemic.SelfDeep.Types.{ContentArtifact, Metadata, WeakSignal}
  alias Prismatic.Mycelium.EpistemicGraph.{Node, Edge}

  require Logger

  @type artifact_id :: String.t()
  @type query_result :: {:ok, [map()]} | {:error, term()}

  # ===========================================================================
  # NODE STORAGE API
  # ===========================================================================

  @doc """
  Stores a ContentArtifact in the KUZU graph.

  ## Parameters

  - `artifact` - ContentArtifact struct

  ## Returns

  - `{:ok, node_id}` on success
  - `{:error, reason}` on failure
  """
  @spec store_artifact(ContentArtifact.t()) :: {:ok, String.t()} | {:error, term()}
  def store_artifact(%ContentArtifact{} = artifact) do
    content = %{
      platform: artifact.platform,
      content_type: artifact.content_type,
      raw_content: artifact.raw_content,
      url: artifact.url,
      hash: artifact.hash,
      metadata: artifact.metadata
    }

    with {:ok, node} <-
           insert_observation_node(:content_artifact, artifact.id, content, artifact.observed_at) do
      Logger.debug("Stored ContentArtifact: #{artifact.id}")
      {:ok, node.id}
    end
  end

  @doc """
  Stores a Metadata node and links it to its parent artifact.

  ## Parameters

  - `metadata` - Metadata struct
  """
  @spec store_metadata(Metadata.t()) :: {:ok, String.t()} | {:error, term()}
  def store_metadata(%Metadata{} = metadata) do
    content = %{
      attribute_type: metadata.attribute_type,
      attribute_key: metadata.attribute_key,
      attribute_value: metadata.attribute_value,
      verified: metadata.verified,
      verification_source: metadata.verification_source
    }

    with {:ok, node} <-
           insert_observation_node(:metadata, metadata.id, content, metadata.observed_at),
         :ok <- link_metadata_to_artifact(metadata.artifact_id, metadata.id) do
      Logger.debug("Stored Metadata: #{metadata.id} for artifact #{metadata.artifact_id}")
      {:ok, node.id}
    end
  end

  @doc """
  Stores a WeakSignal node and links it to source artifacts.

  ## Parameters

  - `signal` - WeakSignal struct
  """
  @spec store_signal(WeakSignal.t()) :: {:ok, String.t()} | {:error, term()}
  def store_signal(%WeakSignal{} = signal) do
    content = %{
      signal_type: signal.signal_type,
      signal_pattern: signal.signal_pattern,
      signal_strength: signal.signal_strength,
      potential_meanings: signal.potential_meanings,
      requires_interpretation: signal.requires_interpretation
    }

    with {:ok, node} <-
           insert_observation_node(:weak_signal, signal.id, content, signal.detected_at) do
      # Link to source artifacts
      Enum.each(signal.source_artifact_ids, fn artifact_id ->
        link_signal_to_artifact(artifact_id, signal.id)
      end)

      Logger.debug("Stored WeakSignal: #{signal.id}")
      {:ok, node.id}
    end
  end

  # ===========================================================================
  # QUERY API
  # ===========================================================================

  @doc """
  Queries all ContentArtifacts for a given platform.
  """
  @spec query_artifacts_by_platform(atom()) :: query_result()
  def query_artifacts_by_platform(platform) do
    filters = %{
      type: :observation,
      source: :self_deep,
      min_confidence: 0.0
    }

    case get_graph_impl().list_nodes(filters) do
      {:ok, nodes} ->
        artifacts =
          nodes
          |> Enum.filter(fn node ->
            Map.get(node.content, :subtype) == :content_artifact and
              Map.get(node.content, :platform) == platform
          end)
          |> Enum.map(&node_to_artifact/1)

        {:ok, artifacts}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Queries artifacts by content type.
  """
  @spec query_artifacts_by_type(atom()) :: query_result()
  def query_artifacts_by_type(content_type) do
    filters = %{
      type: :observation,
      source: :self_deep
    }

    case get_graph_impl().list_nodes(filters) do
      {:ok, nodes} ->
        artifacts =
          nodes
          |> Enum.filter(fn node ->
            Map.get(node.content, :subtype) == :content_artifact and
              Map.get(node.content, :content_type) == content_type
          end)
          |> Enum.map(&node_to_artifact/1)

        {:ok, artifacts}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Retrieves all weak signals for a given artifact.
  """
  @spec get_signals_for_artifact(artifact_id()) :: query_result()
  def get_signals_for_artifact(artifact_id) do
    case get_graph_impl().get_edges(artifact_id) do
      {:ok, edges} ->
        signal_ids =
          edges
          |> Enum.filter(&(&1.relation == :generates_signal))
          |> Enum.map(& &1.to)

        signals =
          Enum.map(signal_ids, fn id ->
            case get_graph_impl().get_node(id) do
              {:ok, node} -> node_to_signal(node)
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        {:ok, signals}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Finds correlated signals based on pattern similarity.
  """
  @spec find_correlated_signals(String.t()) :: query_result()
  def find_correlated_signals(signal_id) do
    case get_graph_impl().get_edges(signal_id) do
      {:ok, edges} ->
        correlated_ids =
          edges
          |> Enum.filter(&(&1.relation == :correlated_with))
          |> Enum.map(fn edge ->
            if edge.from == signal_id, do: edge.to, else: edge.from
          end)

        signals =
          Enum.map(correlated_ids, fn id ->
            case get_graph_impl().get_node(id) do
              {:ok, node} -> node_to_signal(node)
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        {:ok, signals}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Queries all metadata for a given artifact.
  """
  @spec get_metadata_for_artifact(artifact_id()) :: query_result()
  def get_metadata_for_artifact(artifact_id) do
    case get_graph_impl().get_edges(artifact_id) do
      {:ok, edges} ->
        metadata_ids =
          edges
          |> Enum.filter(&(&1.relation == :has_metadata))
          |> Enum.map(& &1.to)

        metadata =
          Enum.map(metadata_ids, fn id ->
            case get_graph_impl().get_node(id) do
              {:ok, node} -> node_to_metadata(node)
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        {:ok, metadata}

      {:error, _} = error ->
        error
    end
  end

  @doc """
  Finds all artifacts related to a subject (same_subject relationship).
  """
  @spec find_related_artifacts(artifact_id()) :: query_result()
  def find_related_artifacts(artifact_id) do
    case get_graph_impl().get_edges(artifact_id) do
      {:ok, edges} ->
        related_ids =
          edges
          |> Enum.filter(&(&1.relation == :same_subject))
          |> Enum.map(fn edge ->
            if edge.from == artifact_id, do: edge.to, else: edge.from
          end)

        artifacts =
          Enum.map(related_ids, fn id ->
            case get_graph_impl().get_node(id) do
              {:ok, node} -> node_to_artifact(node)
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)

        {:ok, artifacts}

      {:error, _} = error ->
        error
    end
  end

  # ===========================================================================
  # GRAPH TRAVERSAL
  # ===========================================================================

  @doc """
  Builds the evidence graph for a subject starting from seed artifacts.

  Returns a map containing:
  - `:artifacts` - List of ContentArtifacts
  - `:metadata` - List of Metadata
  - `:signals` - List of WeakSignals
  - `:edges` - List of relationships
  """
  @spec build_evidence_graph([artifact_id()]) :: {:ok, map()} | {:error, term()}
  def build_evidence_graph(seed_artifact_ids) do
    try do
      # Collect all artifacts (seeds + related)
      all_artifact_ids = expand_artifact_set(seed_artifact_ids, MapSet.new(seed_artifact_ids), 2)

      # Fetch all artifacts
      artifacts =
        Enum.map(all_artifact_ids, fn id ->
          case get_graph_impl().get_node(id) do
            {:ok, node} -> node_to_artifact(node)
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      # Fetch metadata for all artifacts
      metadata =
        Enum.flat_map(all_artifact_ids, fn id ->
          case get_metadata_for_artifact(id) do
            {:ok, md} -> md
            _ -> []
          end
        end)

      # Fetch signals for all artifacts
      signals =
        Enum.flat_map(all_artifact_ids, fn id ->
          case get_signals_for_artifact(id) do
            {:ok, sigs} -> sigs
            _ -> []
          end
        end)
        |> Enum.uniq_by(&Map.get(&1, :id))

      # Collect edges
      edges = collect_all_edges(all_artifact_ids)

      {:ok,
       %{
         artifacts: artifacts,
         metadata: metadata,
         signals: signals,
         edges: edges,
         stats: %{
           artifact_count: length(artifacts),
           metadata_count: length(metadata),
           signal_count: length(signals),
           edge_count: length(edges)
         }
       }}
    rescue
      error ->
        Logger.error("Failed to build evidence graph: #{Exception.message(error)}")
        {:error, {:graph_build_failed, Exception.message(error)}}
    end
  end

  # ===========================================================================
  # LINK CREATION
  # ===========================================================================

  @doc """
  Links two artifacts as belonging to the same subject.
  """
  @spec link_same_subject(artifact_id(), artifact_id(), float()) :: :ok | {:error, term()}
  def link_same_subject(artifact_id_1, artifact_id_2, confidence \\ 0.8) do
    case create_edge(artifact_id_1, artifact_id_2, :same_subject, confidence) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  @doc """
  Links two signals as correlated.
  """
  @spec link_correlated_signals(String.t(), String.t(), float()) :: :ok | {:error, term()}
  def link_correlated_signals(signal_id_1, signal_id_2, correlation_strength \\ 0.7) do
    case create_edge(signal_id_1, signal_id_2, :correlated_with, correlation_strength) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  # ===========================================================================
  # PRIVATE HELPERS
  # ===========================================================================

  defp insert_observation_node(subtype, id, content, timestamp) do
    full_content =
      Map.merge(content, %{
        subtype: subtype,
        epistemic_layer: :observation
      })

    # Use the EpistemicGraph behaviour implementation
    get_graph_impl().insert_node(
      :observation,
      full_content,
      # Observations have high confidence
      confidence: 1.0,
      entropy: 0.1,
      source: :self_deep,
      context: %{id: id, timestamp: timestamp}
    )
  end

  defp link_metadata_to_artifact(artifact_id, metadata_id) do
    case create_edge(artifact_id, metadata_id, :has_metadata, 1.0) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  defp link_signal_to_artifact(artifact_id, signal_id) do
    case create_edge(artifact_id, signal_id, :generates_signal, 0.9) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  defp create_edge(from_id, to_id, relation, weight) do
    get_graph_impl().link_nodes(from_id, to_id, relation, weight, %{
      created_at: DateTime.utc_now(),
      source: :self_deep
    })
  end

  defp node_to_artifact(%Node{} = node) do
    %{
      id: Map.get(node.context, :id) || node.id,
      platform: Map.get(node.content, :platform),
      content_type: Map.get(node.content, :content_type),
      raw_content: Map.get(node.content, :raw_content),
      url: Map.get(node.content, :url),
      hash: Map.get(node.content, :hash),
      observed_at: Map.get(node.context, :timestamp),
      metadata: Map.get(node.content, :metadata)
    }
  end

  defp node_to_artifact(_), do: nil

  defp node_to_metadata(%Node{} = node) do
    %{
      id: Map.get(node.context, :id) || node.id,
      attribute_type: Map.get(node.content, :attribute_type),
      attribute_key: Map.get(node.content, :attribute_key),
      attribute_value: Map.get(node.content, :attribute_value),
      verified: Map.get(node.content, :verified),
      verification_source: Map.get(node.content, :verification_source)
    }
  end

  defp node_to_metadata(_), do: nil

  defp node_to_signal(%Node{} = node) do
    %{
      id: Map.get(node.context, :id) || node.id,
      signal_type: Map.get(node.content, :signal_type),
      signal_pattern: Map.get(node.content, :signal_pattern),
      signal_strength: Map.get(node.content, :signal_strength),
      potential_meanings: Map.get(node.content, :potential_meanings),
      requires_interpretation: Map.get(node.content, :requires_interpretation)
    }
  end

  defp node_to_signal(_), do: nil

  defp expand_artifact_set(_to_visit, visited, 0), do: visited
  defp expand_artifact_set([], visited, _depth), do: visited

  defp expand_artifact_set([id | rest], visited, depth) do
    case find_related_artifacts(id) do
      {:ok, related} ->
        new_ids =
          related
          |> Enum.map(&Map.get(&1, :id))
          |> Enum.reject(&MapSet.member?(visited, &1))

        new_visited = Enum.reduce(new_ids, visited, &MapSet.put(&2, &1))
        expand_artifact_set(rest ++ new_ids, new_visited, depth - 1)

      _ ->
        expand_artifact_set(rest, visited, depth)
    end
  end

  defp collect_all_edges(artifact_ids) do
    Enum.flat_map(artifact_ids, fn id ->
      case get_graph_impl().get_edges(id) do
        {:ok, edges} -> Enum.map(edges, &edge_to_map/1)
        _ -> []
      end
    end)
    |> Enum.uniq_by(fn edge ->
      {Map.get(edge, :from), Map.get(edge, :to), Map.get(edge, :relation)}
    end)
  end

  defp edge_to_map(%Edge{} = edge) do
    %{
      from: edge.from,
      to: edge.to,
      relation: edge.relation,
      weight: edge.weight,
      metadata: edge.metadata
    }
  end

  defp edge_to_map(_), do: %{}

  # Get the graph implementation - allows for testing with mocks
  defp get_graph_impl do
    Application.get_env(:prismatic, :epistemic_graph_impl, Prismatic.Mycelium.KuzuStore)
  end
end
