defmodule PrismaticDd.Decision.ScoringEngine do
  @moduledoc """
  Deterministic multi-dimension scoring engine for the DD decision system.

  Computes a ScoreCard from evidence items by classifying evidence into
  four risk dimensions, applying weighted scoring with contradiction
  handling, and producing an overall risk assessment.

  ## Scoring Model

  Four dimensions, each scored 0-100 (higher = more risk):

  1. **Legal/Compliance** (weight: 0.30)
     - Computed from legal evidence items
     - Negative legal findings increase score
     - Positive findings decrease score

  2. **Financial/Operational** (weight: 0.25)
     - Computed from financial evidence items
     - Financial red flags increase score

  3. **Integrity/Transparency** (weight: 0.25)
     - Computed from integrity + reputation evidence
     - Opacity signals increase score

  4. **Evidence Completeness** (weight: 0.20)
     - Computed from evidence coverage across categories
     - Missing categories increase score (uncertainty = risk)

  ## Design Principles

  - Deterministic: same evidence → same score
  - No LLM: pure algorithmic computation
  - Configurable weights: stored in ScoreCard, not hardcoded at call sites
  - Contradiction-aware: conflicting evidence is flagged and penalizes confidence
  """

  require Logger

  alias PrismaticDd.Schemas.EvidenceItem

  @engine_version "1.0.0"

  # Base risk score when no evidence exists (uncertainty = moderate risk)
  @no_evidence_base 50

  # Evidence categories that map to each dimension
  @legal_categories ["legal"]
  @financial_categories ["financial"]
  @integrity_categories ["integrity", "reputation"]
  @all_critical_categories ["legal", "financial", "integrity", "reputation", "relationships", "technical"]

  # Weight per evidence item by direction
  @negative_weight 15
  @positive_weight -10
  @contradictory_weight 5
  @neutral_weight 2

  # Reliability multiplier range
  @min_reliability_multiplier 0.3
  @max_reliability_multiplier 1.0

  @doc """
  Computes a full ScoreCard from a list of evidence items.

  Returns a map of ScoreCard attributes ready for insertion.
  """
  @spec compute(list(EvidenceItem.t()), keyword()) :: map()
  def compute(evidence_items, opts \\ []) do
    weights = %{
      legal: Keyword.get(opts, :legal_weight, 0.3),
      financial: Keyword.get(opts, :financial_weight, 0.25),
      integrity: Keyword.get(opts, :integrity_weight, 0.25),
      evidence: Keyword.get(opts, :evidence_weight, 0.2)
    }

    # Classify evidence by dimension
    legal_evidence = filter_by_categories(evidence_items, @legal_categories)
    financial_evidence = filter_by_categories(evidence_items, @financial_categories)
    integrity_evidence = filter_by_categories(evidence_items, @integrity_categories)

    # Compute dimension scores
    legal_score = compute_dimension_score(legal_evidence)
    financial_score = compute_dimension_score(financial_evidence)
    integrity_score = compute_dimension_score(integrity_evidence)
    evidence_score = compute_evidence_completeness(evidence_items)

    # Weighted overall
    overall =
      round(
        legal_score * weights.legal +
          financial_score * weights.financial +
          integrity_score * weights.integrity +
          evidence_score * weights.evidence
      )

    # Epistemic metrics
    {confidence, contradiction_index, coverage} =
      compute_epistemic_metrics(evidence_items)

    # Build details
    top_drivers = build_top_drivers(evidence_items)
    missing = find_missing_evidence(evidence_items)
    contradictions = find_contradictions(evidence_items)

    dimension_details = %{
      "legal" => build_dimension_detail("Legal/Compliance", legal_evidence, legal_score),
      "financial" => build_dimension_detail("Financial/Operational", financial_evidence, financial_score),
      "integrity" => build_dimension_detail("Integrity/Transparency", integrity_evidence, integrity_score),
      "evidence" => %{
        "name" => "Evidence Completeness",
        "score" => evidence_score,
        "coverage" => coverage,
        "missing_categories" => missing
      }
    }

    scoring_hash = compute_scoring_hash(weights)

    %{
      engine_version: @engine_version,
      scoring_hash: scoring_hash,
      legal_compliance_score: legal_score,
      financial_operational_score: financial_score,
      integrity_transparency_score: integrity_score,
      evidence_completeness_score: evidence_score,
      legal_weight: weights.legal,
      financial_weight: weights.financial,
      integrity_weight: weights.integrity,
      evidence_weight: weights.evidence,
      overall_score: clamp(overall, 0, 100),
      confidence: confidence,
      contradiction_index: contradiction_index,
      evidence_coverage: coverage,
      dimension_details: dimension_details,
      top_drivers: top_drivers,
      missing_evidence: missing,
      contradictions: contradictions
    }
  end

  @doc """
  Returns the engine version.
  """
  @spec engine_version() :: String.t()
  def engine_version, do: @engine_version

  # --- Evidence Filtering ---

  @doc false
  @spec filter_by_categories(list(EvidenceItem.t()), list(String.t())) :: list(EvidenceItem.t())
  defp filter_by_categories(items, categories) do
    Enum.filter(items, fn item ->
      category = Map.get(item, :category, "")
      category in categories
    end)
  end

  # --- Dimension Scoring ---

  @doc false
  @spec compute_dimension_score(list(EvidenceItem.t())) :: non_neg_integer()
  def compute_dimension_score([]), do: @no_evidence_base

  def compute_dimension_score(items) do
    adjustments =
      Enum.map(items, fn item ->
        base =
          case Map.get(item, :direction, "neutral") do
            "negative" -> @negative_weight
            "positive" -> @positive_weight
            "contradictory" -> @contradictory_weight
            _ -> @neutral_weight
          end

        reliability = Map.get(item, :reliability, 0.5)
        multiplier = reliability_multiplier(reliability)
        round(base * multiplier)
      end)

    clamp(@no_evidence_base + Enum.sum(adjustments), 0, 100)
  end

  # --- Evidence Completeness ---

  defp compute_evidence_completeness(items) do
    covered =
      items
      |> Enum.map(&Map.get(&1, :category, "general"))
      |> Enum.uniq()
      |> MapSet.new()

    critical = MapSet.new(@all_critical_categories)
    covered_critical = MapSet.intersection(covered, critical)

    coverage_ratio = MapSet.size(covered_critical) / max(MapSet.size(critical), 1)

    # More coverage = lower risk score (inverted: 100 = worst)
    clamp(round((1.0 - coverage_ratio) * 100), 0, 100)
  end

  # --- Epistemic Metrics ---

  @doc false
  @spec compute_epistemic_metrics(list(EvidenceItem.t())) :: {float(), float(), float()}
  def compute_epistemic_metrics([]), do: {0.1, 0.0, 0.0}

  def compute_epistemic_metrics(items) do
    total = length(items)

    # Evidence coverage
    covered =
      items
      |> Enum.map(&Map.get(&1, :category, "general"))
      |> Enum.uniq()

    coverage = length(covered) / max(length(@all_critical_categories), 1)

    # Contradiction index
    contradictory_count = Enum.count(items, &(Map.get(&1, :direction) == "contradictory"))
    negative_count = Enum.count(items, &(Map.get(&1, :direction) == "negative"))
    positive_count = Enum.count(items, &(Map.get(&1, :direction) == "positive"))

    directional_conflict =
      if positive_count > 0 and negative_count > 0 do
        min_side = min(positive_count, negative_count)
        min_side / max(positive_count + negative_count, 1)
      else
        0.0
      end

    contradiction_index =
      Float.round(
        (contradictory_count / max(total, 1) + directional_conflict) / 2.0,
        3
      )

    # Confidence: base from coverage, penalized by contradictions and low evidence count
    quantity_factor = min(total / 10.0, 1.0)
    avg_reliability = items |> Enum.map(&Map.get(&1, :reliability, 0.5)) |> then(&(Enum.sum(&1) / max(length(&1), 1)))

    confidence =
      Float.round(
        coverage * 0.4 +
          quantity_factor * 0.3 +
          avg_reliability * 0.2 +
          (1.0 - contradiction_index) * 0.1,
        3
      )

    {clamp_float(confidence, 0.0, 1.0), clamp_float(contradiction_index, 0.0, 1.0),
     clamp_float(coverage, 0.0, 1.0)}
  end

  # --- Detail Builders ---

  defp build_top_drivers(items) do
    items
    |> Enum.filter(&(Map.get(&1, :direction) == "negative"))
    |> Enum.sort_by(&(-Map.get(&1, :reliability, 0.5)))
    |> Enum.take(5)
    |> Enum.map(fn item ->
      %{
        "title" => Map.get(item, :title, "Unknown"),
        "category" => Map.get(item, :category, "general"),
        "reliability" => Map.get(item, :reliability, 0.5),
        "direction" => "negative"
      }
    end)
  end

  defp find_missing_evidence(items) do
    covered =
      items
      |> Enum.map(&Map.get(&1, :category, "general"))
      |> MapSet.new()

    @all_critical_categories
    |> Enum.reject(&MapSet.member?(covered, &1))
  end

  defp find_contradictions(items) do
    # Group by category, find categories with both positive and negative
    items
    |> Enum.group_by(&Map.get(&1, :category, "general"))
    |> Enum.flat_map(fn {category, cat_items} ->
      has_positive = Enum.any?(cat_items, &(Map.get(&1, :direction) == "positive"))
      has_negative = Enum.any?(cat_items, &(Map.get(&1, :direction) == "negative"))

      if has_positive and has_negative do
        positive_titles =
          cat_items
          |> Enum.filter(&(Map.get(&1, :direction) == "positive"))
          |> Enum.map(&Map.get(&1, :title, "Unknown"))

        negative_titles =
          cat_items
          |> Enum.filter(&(Map.get(&1, :direction) == "negative"))
          |> Enum.map(&Map.get(&1, :title, "Unknown"))

        [%{
          "category" => category,
          "positive_evidence" => positive_titles,
          "negative_evidence" => negative_titles,
          "severity" => "medium"
        }]
      else
        []
      end
    end)
  end

  defp build_dimension_detail(name, items, score) do
    %{
      "name" => name,
      "score" => score,
      "evidence_count" => length(items),
      "negative_count" => Enum.count(items, &(Map.get(&1, :direction) == "negative")),
      "positive_count" => Enum.count(items, &(Map.get(&1, :direction) == "positive")),
      "avg_reliability" =>
        if items == [] do
          0.0
        else
          items
          |> Enum.map(&Map.get(&1, :reliability, 0.5))
          |> then(&(Float.round(Enum.sum(&1) / length(&1), 3)))
        end
    }
  end

  defp compute_scoring_hash(weights) do
    data = %{
      engine_version: @engine_version,
      weights: weights,
      no_evidence_base: @no_evidence_base,
      negative_weight: @negative_weight,
      positive_weight: @positive_weight,
      contradictory_weight: @contradictory_weight,
      neutral_weight: @neutral_weight
    }

    data
    |> :erlang.term_to_binary()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.hex_encode32(case: :lower, padding: false)
  end

  defp reliability_multiplier(reliability) when is_float(reliability) do
    clamp_float(reliability, @min_reliability_multiplier, @max_reliability_multiplier)
  end

  defp reliability_multiplier(_), do: 0.5

  defp clamp(value, min_val, max_val), do: value |> max(min_val) |> min(max_val)
  defp clamp_float(value, min_val, max_val), do: value |> max(min_val) |> min(max_val)
end
