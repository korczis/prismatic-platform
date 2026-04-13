defmodule PrismaticDd.Decision.AnomalyIntegration do
  @moduledoc """
  Anomaly detection integration layer for the Decision Engine runtime.

  Anomalies are first-class citizens in this system. When an anomaly is detected,
  it does NOT get filtered out — instead, it increases the investigation weight
  and triggers deeper analysis.

  ## Anomaly Types

  - **Pattern Deviation**: Observation differs from expected pattern by > 2 sigma
  - **Missing Expected**: Expected data point is absent
  - **Temporal Anomaly**: Event timing violates expected sequence/frequency
  - **Cross-Source Conflict**: Sources disagree on the same factual claim
  - **Statistical Outlier**: Value falls outside expected distribution bounds

  ## Scoring Formula

  Anomaly score per item:
  `A(x) = max(deviation_score, missing_score, temporal_score, conflict_score)`

  Where:
  - deviation_score = |x - mu| / sigma, normalized to [0,1] via sigmoid((|x-mu|/sigma - 2) * 2)
  - missing_score = 1.0 if expected and absent, 0.0 otherwise
  - temporal_score = |t_actual - t_expected| / t_window, clamped to [0,1]
  - conflict_score = 1 - cross_source_agreement on this claim

  ## Investigation Weight Amplification

  When anomaly_score > threshold (default 0.5):
  - Evidence weight is INCREASED by anomaly_score * amplification_factor (default 1.5)
  - The anomaly is tagged for human review
  - Downstream uncertainty is increased proportionally

  ## Key Principle

  In adversarial environments, the most important information often appears
  as anomalies. Suppressing anomalies is equivalent to suppressing intelligence.
  """

  require Logger

  @type anomaly_type ::
          :pattern_deviation
          | :missing_expected
          | :temporal_anomaly
          | :cross_source_conflict
          | :statistical_outlier

  @type anomaly :: %{
          id: String.t(),
          type: anomaly_type(),
          source_id: String.t(),
          description: String.t(),
          score: float(),
          evidence_refs: [String.t()],
          expected: term(),
          observed: term(),
          deviation_magnitude: float()
        }

  @type amplifier :: %{
          evidence_id: String.t(),
          original_weight: float(),
          amplified_weight: float(),
          reason: String.t()
        }

  @type anomaly_result :: %{
          anomalies: [anomaly()],
          anomaly_score: float(),
          investigation_amplifiers: [amplifier()],
          adjusted_evidence: [map()],
          uncertainty_increase: float(),
          summary: String.t()
        }

  @default_threshold 0.5
  @default_amplification_factor 1.5

  # Temporal clustering: events within 1 hour when median gap > 24 hours
  @clustering_window_seconds 3_600
  # Gap anomaly: gap > 10x median gap
  @gap_anomaly_multiplier 10

  @doc """
  Detects anomalies across a list of evidence items and amplifies investigation weight.

  Runs all anomaly detectors (pattern deviation, missing expected, temporal, cross-source
  conflict), computes an aggregate anomaly score, and amplifies the weight of evidence
  items associated with detected anomalies.

  ## Options

  - `:threshold` - Minimum anomaly score to trigger amplification (default: 0.5)
  - `:amplification_factor` - Weight multiplier for anomalous evidence (default: 1.5)
  - `:expected_categories` - List of expected evidence categories for missing detection

  ## Examples

      iex> evidence = [
      ...>   %{id: "e1", category: "legal", direction: "negative", reliability: 0.8,
      ...>     source_id: "src1", title: "Legal finding", scores: %{"risk" => 0.9}},
      ...>   %{id: "e2", category: "financial", direction: "positive", reliability: 0.7,
      ...>     source_id: "src2", title: "Financial report", scores: %{"risk" => 0.2}}
      ...> ]
      iex> {:ok, result} = PrismaticDd.Decision.AnomalyIntegration.detect(evidence)
      iex> is_float(result.anomaly_score)
      true
      iex> is_list(result.anomalies)
      true

  """
  @spec detect(list(map()), keyword()) :: {:ok, anomaly_result()} | {:error, term()}
  def detect(evidence, opts \\ []) do
    if not is_list(evidence) do
      {:error, {:invalid_input, "evidence must be a list"}}
    else
      threshold = Keyword.get(opts, :threshold, @default_threshold)
      amplification_factor = Keyword.get(opts, :amplification_factor, @default_amplification_factor)
      expected_categories = Keyword.get(opts, :expected_categories, [])

      pattern_anomalies = pattern_deviations(evidence, opts)
      missing_anomalies = missing_expected(evidence, expected_categories)
      temporal_anoms = temporal_anomalies(evidence)
      conflict_anomalies = cross_source_conflicts(evidence)

      all_anomalies = pattern_anomalies ++ missing_anomalies ++ temporal_anoms ++ conflict_anomalies

      anomaly_score = compute_aggregate_score(all_anomalies)

      {adjusted_evidence, amplifiers} =
        amplify_evidence(evidence, all_anomalies, threshold: threshold, amplification_factor: amplification_factor)

      uncertainty_increase = compute_uncertainty_increase(all_anomalies, anomaly_score)

      summary = build_summary(all_anomalies, anomaly_score, length(amplifiers))

      Logger.debug(
        "AnomalyIntegration: detected #{length(all_anomalies)} anomalies, " <>
          "score=#{Float.round(anomaly_score, 3)}, amplifiers=#{length(amplifiers)}"
      )

      {:ok,
       %{
         anomalies: all_anomalies,
         anomaly_score: Float.round(anomaly_score, 4),
         investigation_amplifiers: amplifiers,
         adjusted_evidence: adjusted_evidence,
         uncertainty_increase: Float.round(uncertainty_increase, 4),
         summary: summary
       }}
    end
  end

  @doc """
  Detects pattern deviations in evidence items with numeric scores.

  Given a list of evidence items, each optionally containing a `:scores` map
  with numeric values per dimension, identifies items deviating more than
  2 standard deviations from the mean for any dimension.

  The deviation score is normalized to [0,1] via sigmoid: `1 / (1 + e^(-(z - 2) * 2))`
  where z = |x - mean| / sigma.

  ## Options

  - `:min_sample_size` - Minimum number of items with a dimension to compute stats (default: 3)

  ## Examples

      iex> evidence = [
      ...>   %{id: "a", scores: %{"risk" => 0.1}, source_id: "s1"},
      ...>   %{id: "b", scores: %{"risk" => 0.15}, source_id: "s1"},
      ...>   %{id: "c", scores: %{"risk" => 0.12}, source_id: "s1"},
      ...>   %{id: "d", scores: %{"risk" => 0.9}, source_id: "s1"}
      ...> ]
      iex> anomalies = PrismaticDd.Decision.AnomalyIntegration.pattern_deviations(evidence)
      iex> length(anomalies) >= 1
      true
      iex> hd(anomalies).type
      :pattern_deviation

  """
  @spec pattern_deviations(list(map()), keyword()) :: [anomaly()]
  def pattern_deviations(evidence, opts \\ []) do
    min_sample = Keyword.get(opts, :min_sample_size, 3)

    # Collect all dimension keys from scores maps
    all_dimensions =
      evidence
      |> Enum.flat_map(fn item ->
        scores = Map.get(item, :scores) || Map.get(item, "scores", %{})
        if is_map(scores), do: Map.keys(scores), else: []
      end)
      |> Enum.uniq()

    Enum.flat_map(all_dimensions, fn dim ->
      # Extract values for this dimension
      items_with_values =
        evidence
        |> Enum.map(fn item ->
          scores = Map.get(item, :scores) || Map.get(item, "scores", %{})
          value = if is_map(scores), do: Map.get(scores, dim), else: nil
          {item, value}
        end)
        |> Enum.filter(fn {_item, v} -> is_number(v) end)

      values = Enum.map(items_with_values, fn {_item, v} -> v end)

      if length(values) < min_sample do
        []
      else
        mean = Enum.sum(values) / length(values)

        variance =
          values
          |> Enum.reduce(0.0, fn v, acc -> acc + (v - mean) * (v - mean) end)
          |> Kernel./(length(values))

        sigma = :math.sqrt(max(variance, 1.0e-10))

        items_with_values
        |> Enum.flat_map(fn {item, value} ->
          z_score = abs(value - mean) / sigma

          if z_score > 2.0 do
            deviation_score = sigmoid((z_score - 2.0) * 2.0)
            item_id = Map.get(item, :id) || Map.get(item, "id", "unknown")
            source_id = Map.get(item, :source_id) || Map.get(item, "source_id", "unknown")

            [
              %{
                id: "pd_#{item_id}_#{dim}",
                type: :pattern_deviation,
                source_id: to_string(source_id),
                description:
                  "Value #{value} in dimension '#{dim}' deviates #{Float.round(z_score, 2)} sigma " <>
                    "from mean #{Float.round(mean, 4)} (sigma=#{Float.round(sigma, 4)})",
                score: Float.round(deviation_score, 4),
                evidence_refs: [to_string(item_id)],
                expected: Float.round(mean, 4),
                observed: value,
                deviation_magnitude: Float.round(z_score, 4)
              }
            ]
          else
            []
          end
        end)
      end
    end)
  end

  @doc """
  Detects missing expected evidence categories.

  Given evidence items and a list of expected category strings, returns an anomaly
  for each expected category that has no corresponding evidence item.

  ## Examples

      iex> evidence = [%{id: "e1", category: "legal", source_id: "s1"}]
      iex> anomalies = PrismaticDd.Decision.AnomalyIntegration.missing_expected(evidence, ["legal", "financial", "integrity"])
      iex> length(anomalies)
      2
      iex> Enum.all?(anomalies, &(&1.type == :missing_expected))
      true

  """
  @spec missing_expected(list(map()), list(String.t())) :: [anomaly()]
  def missing_expected(_evidence, []), do: []

  def missing_expected(evidence, expected_categories) when is_list(expected_categories) do
    present_categories =
      evidence
      |> Enum.map(fn item ->
        Map.get(item, :category) || Map.get(item, "category", "")
      end)
      |> MapSet.new()

    expected_categories
    |> Enum.reject(&MapSet.member?(present_categories, &1))
    |> Enum.map(fn category ->
      %{
        id: "me_#{category}",
        type: :missing_expected,
        source_id: "system",
        description: "Expected evidence category '#{category}' is absent from the evidence set",
        score: 1.0,
        evidence_refs: [],
        expected: category,
        observed: nil,
        deviation_magnitude: 1.0
      }
    end)
  end

  @doc """
  Detects temporal anomalies in evidence items.

  Identifies two patterns:
  1. **Clustering**: Multiple events within 1 hour when the median inter-event gap
     exceeds 24 hours. This may indicate coordinated activity.
  2. **Large gaps**: Inter-event gaps exceeding 10x the median gap, suggesting
     missing data or deliberate suppression.

  Evidence items must have a `:timestamp` (DateTime) or `:inserted_at` field.
  Items without timestamps are ignored.

  ## Examples

      iex> base = ~U[2026-01-01 00:00:00Z]
      iex> evidence = [
      ...>   %{id: "e1", timestamp: base, source_id: "s1"},
      ...>   %{id: "e2", timestamp: DateTime.add(base, 86400 * 30, :second), source_id: "s1"},
      ...>   %{id: "e3", timestamp: DateTime.add(base, 86400 * 60, :second), source_id: "s1"},
      ...>   %{id: "e4", timestamp: DateTime.add(base, 86400 * 61, :second), source_id: "s1"},
      ...>   %{id: "e5", timestamp: DateTime.add(base, 86400 * 61 + 1800, :second), source_id: "s1"}
      ...> ]
      iex> anomalies = PrismaticDd.Decision.AnomalyIntegration.temporal_anomalies(evidence)
      iex> is_list(anomalies)
      true

  """
  @spec temporal_anomalies(list(map())) :: [anomaly()]
  def temporal_anomalies(evidence) do
    timestamped =
      evidence
      |> Enum.map(fn item ->
        ts =
          Map.get(item, :timestamp) ||
            Map.get(item, "timestamp") ||
            Map.get(item, :inserted_at) ||
            Map.get(item, "inserted_at")

        {item, ts}
      end)
      |> Enum.filter(fn {_item, ts} -> match?(%DateTime{}, ts) end)
      |> Enum.sort_by(fn {_item, ts} -> DateTime.to_unix(ts) end)

    if length(timestamped) < 3 do
      []
    else
      gaps = compute_gaps(timestamped)
      median_gap = median(gaps)

      clustering_anomalies = detect_clustering(timestamped, gaps, median_gap)
      gap_anomalies = detect_large_gaps(timestamped, gaps, median_gap)

      clustering_anomalies ++ gap_anomalies
    end
  end

  @doc """
  Detects cross-source conflicts where different sources make contradictory claims
  about the same topic.

  Groups evidence by category, then within each category checks if different sources
  provide conflicting directions (one positive, another negative) on the same topic.

  ## Examples

      iex> evidence = [
      ...>   %{id: "e1", category: "financial", direction: "positive", source_id: "auditor",
      ...>     title: "Clean audit", topic: "financial_health"},
      ...>   %{id: "e2", category: "financial", direction: "negative", source_id: "analyst",
      ...>     title: "Debt concerns", topic: "financial_health"}
      ...> ]
      iex> conflicts = PrismaticDd.Decision.AnomalyIntegration.cross_source_conflicts(evidence)
      iex> length(conflicts) >= 1
      true
      iex> hd(conflicts).type
      :cross_source_conflict

  """
  @spec cross_source_conflicts(list(map())) :: [anomaly()]
  def cross_source_conflicts(evidence) do
    # Group by topic (or category if no topic), then check for conflicting directions
    # from different sources
    evidence
    |> Enum.group_by(fn item ->
      topic = Map.get(item, :topic) || Map.get(item, "topic")
      category = Map.get(item, :category) || Map.get(item, "category", "general")
      topic || category
    end)
    |> Enum.flat_map(fn {topic, items} ->
      # Only consider items with explicit directional stance
      directional =
        Enum.filter(items, fn item ->
          direction = Map.get(item, :direction) || Map.get(item, "direction")
          direction in ["positive", "negative"]
        end)

      # Group by source
      by_source =
        Enum.group_by(directional, fn item ->
          Map.get(item, :source_id) || Map.get(item, "source_id", "unknown")
        end)

      # Need at least 2 different sources
      if map_size(by_source) < 2 do
        []
      else
        # Check for direction disagreement across sources
        source_directions =
          Map.new(by_source, fn {source, source_items} ->
            directions =
              source_items
              |> Enum.map(fn item -> Map.get(item, :direction) || Map.get(item, "direction") end)
              |> Enum.uniq()

            {source, directions}
          end)

        positive_sources =
          source_directions
          |> Enum.filter(fn {_src, dirs} -> "positive" in dirs end)
          |> Enum.map(fn {src, _} -> src end)

        negative_sources =
          source_directions
          |> Enum.filter(fn {_src, dirs} -> "negative" in dirs end)
          |> Enum.map(fn {src, _} -> src end)

        if positive_sources != [] and negative_sources != [] do
          total_sources = map_size(by_source)
          agreeing = max(length(positive_sources), length(negative_sources))
          agreement = agreeing / max(total_sources, 1)
          conflict_score = Float.round(1.0 - agreement, 4)

          all_ids =
            directional
            |> Enum.map(fn item -> to_string(Map.get(item, :id) || Map.get(item, "id", "unknown")) end)

          [
            %{
              id: "csc_#{topic}",
              type: :cross_source_conflict,
              source_id: "multi",
              description:
                "Cross-source conflict on '#{topic}': " <>
                  "sources #{inspect(positive_sources)} report positive, " <>
                  "sources #{inspect(negative_sources)} report negative",
              score: conflict_score,
              evidence_refs: all_ids,
              expected: :consensus,
              observed: %{positive_sources: positive_sources, negative_sources: negative_sources},
              deviation_magnitude: conflict_score
            }
          ]
        else
          []
        end
      end
    end)
  end

  @doc """
  Amplifies the weight of evidence items associated with detected anomalies.

  For each evidence item that is referenced by an anomaly with score >= threshold,
  its weight (`:reliability` field) is increased by `anomaly_score * amplification_factor`.
  The amplified weight is clamped to [0.0, 1.0].

  Returns a tuple of `{adjusted_evidence, amplifiers}`.

  ## Options

  - `:threshold` - Minimum anomaly score to trigger amplification (default: 0.5)
  - `:amplification_factor` - Multiplier for weight increase (default: 1.5)

  ## Examples

      iex> evidence = [%{id: "e1", reliability: 0.5, source_id: "s1"}]
      iex> anomalies = [%{id: "a1", type: :pattern_deviation, score: 0.8,
      ...>   evidence_refs: ["e1"], source_id: "s1", description: "deviation",
      ...>   expected: 0.1, observed: 0.9, deviation_magnitude: 3.0}]
      iex> {adjusted, amplifiers} = PrismaticDd.Decision.AnomalyIntegration.amplify_evidence(evidence, anomalies)
      iex> hd(adjusted).reliability > 0.5
      true
      iex> length(amplifiers)
      1

  """
  @spec amplify_evidence(list(map()), [anomaly()], keyword()) :: {list(map()), [amplifier()]}
  def amplify_evidence(evidence, anomalies, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, @default_threshold)
    amplification_factor = Keyword.get(opts, :amplification_factor, @default_amplification_factor)

    # Build a map of evidence_id -> max anomaly score from relevant anomalies
    anomaly_scores_by_evidence =
      anomalies
      |> Enum.filter(fn a -> a.score >= threshold end)
      |> Enum.flat_map(fn a ->
        Enum.map(a.evidence_refs, fn ref -> {ref, a} end)
      end)
      |> Enum.group_by(fn {ref, _a} -> ref end, fn {_ref, a} -> a end)
      |> Map.new(fn {ref, anoms} ->
        max_score = anoms |> Enum.map(& &1.score) |> Enum.max()
        {ref, {max_score, anoms}}
      end)

    {adjusted, amplifiers} =
      Enum.reduce(evidence, {[], []}, fn item, {adj_acc, amp_acc} ->
        item_id = to_string(Map.get(item, :id) || Map.get(item, "id", ""))

        case Map.get(anomaly_scores_by_evidence, item_id) do
          {max_score, anoms} ->
            original_weight = Map.get(item, :reliability) || Map.get(item, "reliability", 0.5)
            weight_increase = max_score * amplification_factor * 0.3
            amplified_weight = clamp(original_weight + weight_increase, 0.0, 1.0)

            adjusted_item = Map.put(item, :reliability, amplified_weight)

            anomaly_types =
              anoms
              |> Enum.map(& &1.type)
              |> Enum.uniq()
              |> Enum.map(&Atom.to_string/1)
              |> Enum.join(", ")

            amplifier = %{
              evidence_id: item_id,
              original_weight: Float.round(original_weight * 1.0, 4),
              amplified_weight: Float.round(amplified_weight, 4),
              reason: "Anomaly detected (#{anomaly_types}), score=#{Float.round(max_score, 3)}"
            }

            {[adjusted_item | adj_acc], [amplifier | amp_acc]}

          nil ->
            {[item | adj_acc], amp_acc}
        end
      end)

    {Enum.reverse(adjusted), Enum.reverse(amplifiers)}
  end

  # --- Private Helpers ---

  defp sigmoid(x) do
    1.0 / (1.0 + :math.exp(-x))
  end

  defp compute_aggregate_score([]), do: 0.0

  defp compute_aggregate_score(anomalies) do
    # Aggregate: use the complement product (1 - product of (1 - score_i))
    # This gives higher weight when multiple anomalies are present
    complement_product =
      anomalies
      |> Enum.map(fn a -> 1.0 - a.score end)
      |> Enum.reduce(1.0, &(&1 * &2))

    clamp(1.0 - complement_product, 0.0, 1.0)
  end

  defp compute_uncertainty_increase([], _score), do: 0.0

  defp compute_uncertainty_increase(anomalies, aggregate_score) do
    # Uncertainty increase is proportional to aggregate anomaly score
    # weighted by the diversity of anomaly types
    type_count =
      anomalies
      |> Enum.map(& &1.type)
      |> Enum.uniq()
      |> length()

    type_diversity_factor = min(type_count / 4.0, 1.0)

    clamp(aggregate_score * 0.3 * (1.0 + type_diversity_factor * 0.5), 0.0, 0.5)
  end

  defp build_summary([], _score, _amplifier_count) do
    "No anomalies detected. Evidence set appears consistent."
  end

  defp build_summary(anomalies, score, amplifier_count) do
    type_counts =
      anomalies
      |> Enum.group_by(& &1.type)
      |> Enum.map(fn {type, items} -> "#{length(items)} #{type}" end)
      |> Enum.join(", ")

    "Detected #{length(anomalies)} anomalies (#{type_counts}). " <>
      "Aggregate anomaly score: #{Float.round(score * 100, 1)}%. " <>
      "#{amplifier_count} evidence items amplified for deeper investigation."
  end

  defp compute_gaps(timestamped) do
    timestamped
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [{_item1, ts1}, {_item2, ts2}] ->
      abs(DateTime.diff(ts2, ts1, :second))
    end)
  end

  defp detect_clustering(timestamped, _gaps, median_gap) do
    # Only detect clustering if median gap > 24 hours
    if median_gap < 86_400 do
      []
    else
      # Find consecutive items within @clustering_window_seconds
      timestamped
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.with_index()
      |> Enum.flat_map(fn {[{item1, ts1}, {item2, ts2}], idx} ->
        gap = abs(DateTime.diff(ts2, ts1, :second))

        if gap <= @clustering_window_seconds do
          temporal_score =
            clamp(1.0 - gap / max(@clustering_window_seconds, 1), 0.0, 1.0)

          id1 = to_string(Map.get(item1, :id) || Map.get(item1, "id", "#{idx}"))
          id2 = to_string(Map.get(item2, :id) || Map.get(item2, "id", "#{idx + 1}"))
          source1 = to_string(Map.get(item1, :source_id) || Map.get(item1, "source_id", "unknown"))

          [
            %{
              id: "ta_cluster_#{idx}",
              type: :temporal_anomaly,
              source_id: source1,
              description:
                "Temporal clustering: #{gap}s gap between events when median gap is " <>
                  "#{round(median_gap)}s (#{Float.round(median_gap / 3600, 1)} hours)",
              score: Float.round(temporal_score, 4),
              evidence_refs: [id1, id2],
              expected: round(median_gap),
              observed: gap,
              deviation_magnitude: Float.round(median_gap / max(gap, 1), 2)
            }
          ]
        else
          []
        end
      end)
    end
  end

  defp detect_large_gaps(timestamped, gaps, median_gap) do
    if median_gap == 0 do
      []
    else
      threshold = median_gap * @gap_anomaly_multiplier

      gaps
      |> Enum.with_index()
      |> Enum.flat_map(fn {gap, idx} ->
        if gap > threshold do
          {item_before, _ts_before} = Enum.at(timestamped, idx)
          {item_after, _ts_after} = Enum.at(timestamped, idx + 1)

          id_before = to_string(Map.get(item_before, :id) || Map.get(item_before, "id", "#{idx}"))
          id_after = to_string(Map.get(item_after, :id) || Map.get(item_after, "id", "#{idx + 1}"))
          source_id = to_string(Map.get(item_before, :source_id) || Map.get(item_before, "source_id", "unknown"))

          gap_ratio = gap / max(median_gap, 1)
          temporal_score = clamp(sigmoid((gap_ratio / @gap_anomaly_multiplier - 1.0) * 2.0), 0.0, 1.0)

          [
            %{
              id: "ta_gap_#{idx}",
              type: :temporal_anomaly,
              source_id: source_id,
              description:
                "Large temporal gap: #{round(gap / 3600)} hours between events " <>
                  "(#{Float.round(gap_ratio, 1)}x median gap), suggesting missing data",
              score: Float.round(temporal_score, 4),
              evidence_refs: [id_before, id_after],
              expected: round(median_gap),
              observed: gap,
              deviation_magnitude: Float.round(gap_ratio, 2)
            }
          ]
        else
          []
        end
      end)
    end
  end

  defp median([]), do: 0
  defp median([single]), do: single

  defp median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
    else
      Enum.at(sorted, mid) * 1.0
    end
  end

  defp clamp(value, min_val, max_val), do: value |> max(min_val) |> min(max_val)
end
