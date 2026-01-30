defmodule PrismaticNarrative.Transformer do
  @moduledoc """
  Structure transformation between epistemic and narrative formats.

  The Transformer handles conversion between various data formats used
  throughout the platform, enabling seamless integration between:

  - Bifurcation outputs
  - Deduction results
  - Epistemic graphs
  - Narrative structures

  ## Supported Transformations

  | Source Type | Target Formats |
  |-------------|----------------|
  | Bifurcation | narrative, summary, timeline, graph |
  | Deduction | narrative, summary, graph |
  | Epistemic Graph | narrative, summary, timeline |
  | Belief Network | narrative, summary |

  ## Format Specifications

  ### Narrative Format
  Full narrative structure with primary line and alternatives.

  ### Summary Format
  Condensed representation with key points and confidence.

  ### Timeline Format
  Temporal sequence of events with markers.

  ### Graph Format
  Node-edge representation for visualization.

  """

  alias PrismaticNarrative.Composer

  @type source :: map()
  @type format :: :narrative | :summary | :timeline | :graph
  @type transform_result :: map()

  @doc """
  Transform source data to target format.

  ## Parameters

  - `source` - Source data to transform
  - `format` - Target format

  ## Returns

  - `{:ok, transformed}` - Successfully transformed data
  - `{:error, reason}` - Transformation failed

  ## Examples

      iex> bifurcation = %{type: :bifurcation, branches: [...]}
      iex> {:ok, narrative} = PrismaticNarrative.Transformer.transform(bifurcation, :narrative)

  """
  @spec transform(source(), format()) :: {:ok, transform_result()} | {:error, term()}
  def transform(source, format) when is_map(source) and is_atom(format) do
    with {:ok, source_type} <- detect_source_type(source),
         {:ok, normalized} <- normalize_source(source, source_type),
         {:ok, transformed} <- apply_transformation(normalized, source_type, format) do
      {:ok, transformed}
    end
  end

  def transform(_, _), do: {:error, :invalid_input}

  @doc """
  Transform bifurcation result to narrative format.

  Specialized transformation for bifurcation outputs.

  ## Examples

      iex> {:ok, narrative} = PrismaticNarrative.Transformer.from_bifurcation(result)

  """
  @spec from_bifurcation(map()) :: {:ok, Composer.narrative()} | {:error, term()}
  def from_bifurcation(bifurcation_result) do
    transform(bifurcation_result, :narrative)
  end

  @doc """
  Transform deduction result to narrative format.

  ## Examples

      iex> {:ok, narrative} = PrismaticNarrative.Transformer.from_deduction(result)

  """
  @spec from_deduction(map()) :: {:ok, Composer.narrative()} | {:error, term()}
  def from_deduction(deduction_result) do
    transform(deduction_result, :narrative)
  end

  @doc """
  Extract summary from any source.

  Quick extraction of key points without full transformation.

  ## Examples

      iex> {:ok, summary} = PrismaticNarrative.Transformer.summarize(source)
      iex> summary.key_points
      ["Point 1", "Point 2"]

  """
  @spec summarize(source()) :: {:ok, map()} | {:error, term()}
  def summarize(source) do
    transform(source, :summary)
  end

  @doc """
  Extract timeline from source.

  ## Examples

      iex> {:ok, timeline} = PrismaticNarrative.Transformer.to_timeline(source)
      iex> length(timeline.events)
      5

  """
  @spec to_timeline(source()) :: {:ok, map()} | {:error, term()}
  def to_timeline(source) do
    transform(source, :timeline)
  end

  @doc """
  Convert to graph format for visualization.

  ## Examples

      iex> {:ok, graph} = PrismaticNarrative.Transformer.to_graph(source)
      iex> length(graph.nodes)
      10

  """
  @spec to_graph(source()) :: {:ok, map()} | {:error, term()}
  def to_graph(source) do
    transform(source, :graph)
  end

  # Private implementation

  @spec detect_source_type(map()) :: {:ok, atom()} | {:error, term()}
  defp detect_source_type(source) do
    source_type =
      cond do
        # Explicit type field
        Map.has_key?(source, :type) ->
          Map.get(source, :type)

        # Bifurcation detection
        Map.has_key?(source, :bifurcation_type) or
          Map.has_key?(source, :branches) or
            (Map.has_key?(source, :detected) and Map.has_key?(source, :confidence)) ->
          :bifurcation

        # Deduction detection
        Map.has_key?(source, :conclusion) or
          Map.has_key?(source, :premises) or
            Map.has_key?(source, :deductions) ->
          :deduction

        # Epistemic graph detection
        Map.has_key?(source, :nodes) and Map.has_key?(source, :edges) ->
          :epistemic_graph

        # Belief network detection
        Map.has_key?(source, :beliefs) or
            (Map.has_key?(source, :propositions) and Map.has_key?(source, :credences)) ->
          :belief_network

        # Narrative detection (already a narrative)
        Map.has_key?(source, :primary_line) and Map.has_key?(source, :alternatives) ->
          :narrative

        true ->
          :unknown
      end

    if source_type == :unknown do
      {:error, :unknown_source_type}
    else
      {:ok, source_type}
    end
  end

  @spec normalize_source(map(), atom()) :: {:ok, map()} | {:error, term()}
  defp normalize_source(source, :bifurcation) do
    normalized = %{
      type: :bifurcation,
      branches: extract_bifurcation_branches(source),
      confidence: Map.get(source, :confidence, 0.5),
      detected: Map.get(source, :detected, false),
      evidence: Map.get(source, :evidence, %{}),
      metadata: Map.get(source, :metadata, %{})
    }

    {:ok, normalized}
  end

  defp normalize_source(source, :deduction) do
    normalized = %{
      type: :deduction,
      conclusions: extract_conclusions(source),
      premises: Map.get(source, :premises, []),
      confidence: Map.get(source, :confidence, 0.5),
      metadata: Map.get(source, :metadata, %{})
    }

    {:ok, normalized}
  end

  defp normalize_source(source, :epistemic_graph) do
    normalized = %{
      type: :epistemic_graph,
      nodes: Map.get(source, :nodes, []),
      edges: Map.get(source, :edges, []),
      metadata: Map.get(source, :metadata, %{})
    }

    {:ok, normalized}
  end

  defp normalize_source(source, :belief_network) do
    normalized = %{
      type: :belief_network,
      beliefs: Map.get(source, :beliefs, Map.get(source, :propositions, [])),
      credences: Map.get(source, :credences, %{}),
      metadata: Map.get(source, :metadata, %{})
    }

    {:ok, normalized}
  end

  defp normalize_source(source, :narrative) do
    # Already a narrative, pass through
    {:ok, source}
  end

  defp normalize_source(_source, _type), do: {:error, :normalization_failed}

  @spec apply_transformation(map(), atom(), format()) :: {:ok, map()} | {:error, term()}
  defp apply_transformation(normalized, source_type, :narrative) do
    case source_type do
      :narrative ->
        # Already a narrative
        {:ok, normalized}

      _ ->
        # Use Composer to build narrative
        Composer.compose(normalized)
    end
  end

  defp apply_transformation(normalized, _source_type, :summary) do
    summary = %{
      type: :summary,
      source_type: normalized.type,
      key_points: extract_key_points(normalized),
      overall_confidence: extract_overall_confidence(normalized),
      element_count: count_elements(normalized),
      generated_at: DateTime.utc_now()
    }

    {:ok, summary}
  end

  defp apply_transformation(normalized, _source_type, :timeline) do
    events = extract_timeline_events(normalized)

    timeline = %{
      type: :timeline,
      source_type: normalized.type,
      events: events,
      earliest: earliest_event(events),
      latest: latest_event(events),
      generated_at: DateTime.utc_now()
    }

    {:ok, timeline}
  end

  defp apply_transformation(normalized, _source_type, :graph) do
    {nodes, edges} = build_graph_structure(normalized)

    graph = %{
      type: :graph,
      source_type: normalized.type,
      nodes: nodes,
      edges: edges,
      node_count: length(nodes),
      edge_count: length(edges),
      generated_at: DateTime.utc_now()
    }

    {:ok, graph}
  end

  # Helper functions for bifurcation

  defp extract_bifurcation_branches(source) do
    cond do
      Map.has_key?(source, :branches) ->
        Map.get(source, :branches)

      Map.has_key?(source, :bifurcation_type) ->
        [
          %{
            id: "branch_main",
            type: Map.get(source, :bifurcation_type),
            confidence: Map.get(source, :confidence, 0.5),
            content: Map.get(source, :evidence, %{})
          }
        ]

      true ->
        [
          %{
            id: "branch_default",
            type: :unknown,
            confidence: 0.5,
            content: source
          }
        ]
    end
  end

  # Helper functions for deduction

  defp extract_conclusions(source) do
    cond do
      Map.has_key?(source, :deductions) ->
        Map.get(source, :deductions)

      Map.has_key?(source, :conclusion) ->
        [Map.get(source, :conclusion)]

      true ->
        []
    end
  end

  # Summary helpers

  defp extract_key_points(normalized) do
    case normalized.type do
      :bifurcation ->
        normalized.branches
        |> Enum.take(5)
        |> Enum.map(fn branch ->
          "Branch: #{Map.get(branch, :type, :unknown)} (confidence: #{Map.get(branch, :confidence, 0.5)})"
        end)

      :deduction ->
        normalized.conclusions
        |> Enum.take(5)
        |> Enum.map(fn conclusion ->
          if is_binary(conclusion), do: conclusion, else: inspect(conclusion)
        end)

      :epistemic_graph ->
        normalized.nodes
        |> Enum.take(5)
        |> Enum.map(fn node ->
          "Node: #{Map.get(node, :id, "unknown")}"
        end)

      :belief_network ->
        normalized.beliefs
        |> Enum.take(5)
        |> Enum.map(fn belief ->
          if is_binary(belief), do: belief, else: inspect(belief)
        end)

      _ ->
        ["Source type: #{normalized.type}"]
    end
  end

  defp extract_overall_confidence(normalized) do
    case normalized do
      %{confidence: c} when is_number(c) -> c
      %{branches: branches} when is_list(branches) ->
        confidences = Enum.map(branches, &Map.get(&1, :confidence, 0.5))
        if length(confidences) > 0, do: Enum.sum(confidences) / length(confidences), else: 0.5
      _ -> 0.5
    end
  end

  defp count_elements(normalized) do
    case normalized.type do
      :bifurcation -> length(Map.get(normalized, :branches, []))
      :deduction -> length(Map.get(normalized, :conclusions, []))
      :epistemic_graph -> length(Map.get(normalized, :nodes, []))
      :belief_network -> length(Map.get(normalized, :beliefs, []))
      _ -> 0
    end
  end

  # Timeline helpers

  defp extract_timeline_events(normalized) do
    base_events =
      case normalized.type do
        :bifurcation ->
          normalized.branches
          |> Enum.with_index()
          |> Enum.map(fn {branch, idx} ->
            %{
              id: "event_#{idx}",
              type: :bifurcation_branch,
              content: branch,
              timestamp: DateTime.utc_now(),
              confidence: Map.get(branch, :confidence, 0.5)
            }
          end)

        :epistemic_graph ->
          normalized.nodes
          |> Enum.with_index()
          |> Enum.map(fn {node, idx} ->
            %{
              id: "event_#{idx}",
              type: :graph_node,
              content: node,
              timestamp: Map.get(node, :timestamp, DateTime.utc_now()),
              confidence: Map.get(node, :weight, 0.5)
            }
          end)

        _ ->
          [
            %{
              id: "event_0",
              type: :generic,
              content: normalized,
              timestamp: DateTime.utc_now(),
              confidence: extract_overall_confidence(normalized)
            }
          ]
      end

    Enum.sort_by(base_events, & &1.timestamp, DateTime)
  end

  defp earliest_event([]), do: nil
  defp earliest_event(events), do: List.first(events).timestamp

  defp latest_event([]), do: nil
  defp latest_event(events), do: List.last(events).timestamp

  # Graph helpers

  defp build_graph_structure(normalized) do
    case normalized.type do
      :epistemic_graph ->
        {normalized.nodes, normalized.edges}

      :bifurcation ->
        nodes =
          normalized.branches
          |> Enum.with_index()
          |> Enum.map(fn {branch, idx} ->
            %{
              id: "node_#{idx}",
              type: :branch,
              data: branch,
              weight: Map.get(branch, :confidence, 0.5)
            }
          end)

        # Connect all branches to root
        edges =
          nodes
          |> Enum.drop(1)
          |> Enum.map(fn node ->
            %{
              source: "node_0",
              target: node.id,
              type: :bifurcation,
              weight: 1.0
            }
          end)

        root = %{id: "root", type: :root, data: %{}, weight: 1.0}
        {[root | nodes], edges}

      :deduction ->
        # Build premise -> conclusion graph
        conclusion_nodes =
          normalized.conclusions
          |> Enum.with_index()
          |> Enum.map(fn {conclusion, idx} ->
            %{
              id: "conclusion_#{idx}",
              type: :conclusion,
              data: conclusion,
              weight: normalized.confidence
            }
          end)

        premise_nodes =
          normalized.premises
          |> Enum.with_index()
          |> Enum.map(fn {premise, idx} ->
            %{
              id: "premise_#{idx}",
              type: :premise,
              data: premise,
              weight: 1.0
            }
          end)

        # Connect premises to all conclusions
        edges =
          for premise <- premise_nodes, conclusion <- conclusion_nodes do
            %{
              source: premise.id,
              target: conclusion.id,
              type: :inference,
              weight: normalized.confidence
            }
          end

        {premise_nodes ++ conclusion_nodes, edges}

      _ ->
        {[%{id: "root", type: :unknown, data: normalized, weight: 1.0}], []}
    end
  end
end
