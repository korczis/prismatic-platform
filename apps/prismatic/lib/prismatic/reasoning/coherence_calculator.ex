defmodule Prismatic.Reasoning.CoherenceCalculator do
  @moduledoc """
  Calculates system coherence metrics for the epistemic graph.

  Coherence measures the logical consistency and integrity of the knowledge graph:
  - **Coherence Index**: `1 - (contradictions / total_relations)` (0.0-1.0)
  - **Average Confidence**: Mean confidence across all nodes
  - **Relationship Balance**: Distribution of support/contradiction/derivation edges
  - **Node Type Distribution**: Balance of beliefs/observations/hypotheses

  ## Coherence Levels

  - **0.95-1.0**: Excellent (highly coherent system)
  - **0.85-0.95**: Good (minor inconsistencies)
  - **0.70-0.85**: Moderate (noticeable conflicts)
  - **0.50-0.70**: Poor (significant contradictions)
  - **<0.50**: Critical (severely incoherent)

  ## Performance

  - <300ms for graphs with 1000 nodes
  - <100ms for graphs with 100 nodes

  ## Examples

      iex> CoherenceCalculator.calculate(MemoryStore)
      {:ok, %{
        coherence_index: 0.92,
        total_nodes: 45,
        total_edges: 87,
        contradictions: 3,
        avg_confidence: 0.85,
        nodes_by_type: %{belief: 15, observation: 20, ...}
      }}
  """

  alias Prismatic.Reasoning.ContradictionDetector

  require Logger

  @type coherence_report :: %{
          coherence_index: float(),
          coherence_level: :excellent | :good | :moderate | :poor | :critical,
          total_nodes: non_neg_integer(),
          total_edges: non_neg_integer(),
          contradictions: non_neg_integer(),
          support_count: non_neg_integer(),
          contradiction_count: non_neg_integer(),
          derivation_count: non_neg_integer(),
          explanation_count: non_neg_integer(),
          observation_count: non_neg_integer(),
          avg_confidence: float(),
          confidence_std_dev: float(),
          nodes_by_type: map(),
          edge_distribution: map(),
          health_status: :healthy | :degraded | :unhealthy,
          recommendations: [binary()],
          timestamp: DateTime.t()
        }

  @doc """
  Calculates comprehensive coherence report for the graph.

  ## Parameters

  - `store` - Graph store module

  ## Returns

  - `{:ok, coherence_report}` - Detailed coherence analysis
  - `{:error, term()}` - Error with reason
  """
  @spec calculate(module()) :: {:ok, coherence_report()} | {:error, term()}
  def calculate(store) do
    with {:ok, stats} <- {:ok, store.stats()},
         {:ok, nodes} <- store.list_nodes(),
         {:ok, contradictions} <- ContradictionDetector.detect(store) do
      # Calculate coherence metrics
      total_edges = stats.edge_count
      contradiction_edge_count = Map.get(stats.edges_by_relation, :contradicts, 0)

      coherence_idx =
        if total_edges > 0 do
          1.0 - contradiction_edge_count / total_edges
        else
          1.0
        end

      # Calculate confidence statistics
      confidences = Enum.map(nodes, & &1.confidence)
      avg_conf = calculate_average(confidences)
      std_dev = calculate_std_dev(confidences, avg_conf)

      # Build comprehensive report
      report = %{
        coherence_index: coherence_idx,
        coherence_level: coherence_level(coherence_idx),
        total_nodes: stats.node_count,
        total_edges: total_edges,
        contradictions: length(contradictions),
        support_count: Map.get(stats.edges_by_relation, :supports, 0),
        contradiction_count: contradiction_edge_count,
        derivation_count: Map.get(stats.edges_by_relation, :derives, 0),
        explanation_count: Map.get(stats.edges_by_relation, :explains, 0),
        observation_count: Map.get(stats.edges_by_relation, :observes, 0),
        avg_confidence: avg_conf,
        confidence_std_dev: std_dev,
        nodes_by_type: stats.nodes_by_type,
        edge_distribution: calculate_edge_distribution(stats.edges_by_relation, total_edges),
        health_status: determine_health_status(coherence_idx, avg_conf, length(contradictions)),
        recommendations: generate_recommendations(coherence_idx, avg_conf, contradictions, stats),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      Logger.debug(
        "Coherence calculation complete: index=#{Float.round(coherence_idx, 3)}, level=#{report.coherence_level}"
      )

      {:ok, report}
    end
  end

  @doc """
  Calculates coherence index only (optimized).

  ## Parameters

  - `store` - Graph store module

  ## Returns

  - `{:ok, float()}` - Coherence index (0.0-1.0)
  - `{:error, term()}` - Error with reason
  """
  @spec index(module()) :: {:ok, float()} | {:error, term()}
  def index(store) do
    case store.stats() do
      %{edge_count: 0} ->
        {:ok, 1.0}

      %{edge_count: total_edges, edges_by_relation: edges_by_relation} ->
        contradiction_count = Map.get(edges_by_relation, :contradicts, 0)
        coherence_idx = 1.0 - contradiction_count / total_edges
        {:ok, coherence_idx}

      _ ->
        {:error, :invalid_stats}
    end
  end

  @doc """
  Calculates support-to-contradiction ratio.

  Higher ratio indicates healthier knowledge base.

  ## Parameters

  - `store` - Graph store module

  ## Returns

  - `{:ok, float()}` - Support/contradiction ratio
  - `{:error, term()}` - Error with reason
  """
  @spec support_ratio(module()) :: {:ok, float()} | {:error, term()}
  def support_ratio(store) do
    case store.stats() do
      %{edges_by_relation: edges_by_relation} ->
        supports = Map.get(edges_by_relation, :supports, 0)
        contradicts = Map.get(edges_by_relation, :contradicts, 0)

        ratio =
          if contradicts > 0 do
            supports / contradicts
          else
            if supports > 0, do: :infinity, else: 0.0
          end

        {:ok, ratio}

      _ ->
        {:error, :invalid_stats}
    end
  end

  # Private functions

  defp coherence_level(index) when index >= 0.95, do: :excellent
  defp coherence_level(index) when index >= 0.85, do: :good
  defp coherence_level(index) when index >= 0.70, do: :moderate
  defp coherence_level(index) when index >= 0.50, do: :poor
  defp coherence_level(_index), do: :critical

  defp calculate_average([]), do: 0.0

  defp calculate_average(values) do
    Enum.sum(values) / length(values)
  end

  defp calculate_std_dev([], _mean), do: 0.0
  defp calculate_std_dev([_], _mean), do: 0.0

  defp calculate_std_dev(values, mean) do
    variance =
      Enum.reduce(values, 0.0, fn val, acc ->
        diff = val - mean
        acc + diff * diff
      end) / length(values)

    :math.sqrt(variance)
  end

  defp calculate_edge_distribution(_edges, 0), do: %{}

  defp calculate_edge_distribution(edges_by_relation, total) do
    Enum.reduce(edges_by_relation, %{}, fn {relation, count}, acc ->
      percentage = count / total * 100.0

      Map.put(acc, relation, %{
        count: count,
        percentage: Float.round(percentage, 2)
      })
    end)
  end

  defp determine_health_status(coherence, avg_confidence, contradiction_count) do
    cond do
      # Healthy: high coherence, high confidence, few contradictions
      coherence >= 0.85 && avg_confidence >= 0.7 && contradiction_count < 5 ->
        :healthy

      # Degraded: moderate coherence or confidence issues
      coherence >= 0.70 && avg_confidence >= 0.5 ->
        :degraded

      # Unhealthy: low coherence or many contradictions
      true ->
        :unhealthy
    end
  end

  defp generate_recommendations(coherence, avg_conf, contradictions, stats) do
    recommendations = []

    # Coherence recommendations
    recommendations =
      if coherence < 0.85 do
        [
          "Coherence index is #{coherence_level(coherence)}. Review and resolve #{length(contradictions)} detected contradictions."
          | recommendations
        ]
      else
        recommendations
      end

    # Confidence recommendations
    recommendations =
      if avg_conf < 0.7 do
        [
          "Average confidence is low (#{Float.round(avg_conf, 2)}). Consider gathering more evidence to support beliefs."
          | recommendations
        ]
      else
        recommendations
      end

    # Critical contradiction recommendations
    critical_contradictions =
      Enum.count(contradictions, fn c ->
        c.severity == :critical
      end)

    recommendations =
      if critical_contradictions > 0 do
        [
          "#{critical_contradictions} critical contradictions detected. Immediate review required."
          | recommendations
        ]
      else
        recommendations
      end

    # Node balance recommendations
    total_nodes = stats.node_count
    belief_count = Map.get(stats.nodes_by_type, :belief, 0)
    obs_count = Map.get(stats.nodes_by_type, :observation, 0)

    recommendations =
      if total_nodes > 0 do
        belief_ratio = belief_count / total_nodes
        obs_ratio = obs_count / total_nodes

        cond do
          belief_ratio > 0.7 ->
            [
              "High proportion of beliefs (#{Float.round(belief_ratio * 100, 1)}%). Consider gathering more observational evidence."
              | recommendations
            ]

          obs_ratio > 0.7 ->
            [
              "High proportion of observations (#{Float.round(obs_ratio * 100, 1)}%). Consider forming beliefs from observations."
              | recommendations
            ]

          true ->
            recommendations
        end
      else
        recommendations
      end

    # Edge balance recommendations
    support_count = Map.get(stats.edges_by_relation, :supports, 0)
    contra_count = Map.get(stats.edges_by_relation, :contradicts, 0)

    recommendations =
      if support_count > 0 && contra_count > 0 do
        ratio = support_count / contra_count

        cond do
          ratio < 2.0 ->
            [
              "Support-to-contradiction ratio is low (#{Float.round(ratio, 2)}:1). High degree of conflict in knowledge base."
              | recommendations
            ]

          ratio > 20.0 ->
            [
              "Support-to-contradiction ratio is very high (#{Float.round(ratio, 2)}:1). Knowledge base may lack critical analysis."
              | recommendations
            ]

          true ->
            recommendations
        end
      else
        recommendations
      end

    # If everything is good
    if Enum.empty?(recommendations) do
      ["Knowledge graph is in excellent health. No immediate actions required."]
    else
      Enum.reverse(recommendations)
    end
  end
end
