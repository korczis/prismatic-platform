defmodule PrismaticNexus.Resolution.Confidence do
  @moduledoc """
  Confidence scoring engine for entity resolution matches.

  Computes match confidence using a multi-signal scoring model that considers:

  - Source reliability (category-based confidence weights)
  - Evidence plurality (number of independent sources agreeing)
  - Temporal freshness (recency of evidence)
  - Match strength (rule evaluation scores)
  - Identifier specificity (unique identifiers vs fuzzy name matches)

  ## Scoring Model

  The confidence score is computed as a weighted combination:

      confidence = w_source * source_score
                 + w_plurality * plurality_score
                 + w_temporal * temporal_score
                 + w_match * match_strength
                 + w_specificity * specificity_score

  All weights are configurable and sum to 1.0.

  ## Confidence Tiers

  - `0.95-1.0` - **Definitive**: Multiple high-confidence sources agree
  - `0.85-0.94` - **High**: Strong identifier match from reliable source
  - `0.70-0.84` - **Moderate**: Fuzzy match with supporting evidence
  - `0.50-0.69` - **Low**: Single source or weak match
  - `0.00-0.49` - **Uncertain**: Insufficient evidence for reliable resolution
  """

  alias PrismaticNexus.Entity.Evidence

  @type confidence_input :: %{
          source_confidences: [float()],
          source_categories: [atom()],
          evidence_count: non_neg_integer(),
          match_score: float(),
          matched_fields: [atom()],
          entity_type: atom(),
          evidence_ages_seconds: [non_neg_integer()]
        }

  @type confidence_result :: %{
          score: float(),
          tier: String.t(),
          components: %{
            source_reliability: float(),
            evidence_plurality: float(),
            temporal_freshness: float(),
            match_strength: float(),
            identifier_specificity: float()
          },
          explanation: String.t()
        }

  # Scoring weights (must sum to 1.0)
  @weight_source 0.25
  @weight_plurality 0.20
  @weight_temporal 0.10
  @weight_match 0.30
  @weight_specificity 0.15

  # Category reliability scores
  @category_reliability %{
    czech: 0.95,
    sanctions: 0.98,
    eu: 0.90,
    uk: 0.90,
    us: 0.90,
    global: 0.75,
    universal: 0.70,
    derived: 0.50
  }

  # Identifier specificity scores (how unique is this identifier type)
  @identifier_specificity %{
    ico: 1.0,
    dic: 0.95,
    cik: 0.95,
    company_number: 0.95,
    duns: 0.95,
    domain: 0.90,
    ip: 0.85,
    email: 0.90,
    normalized_name: 0.60,
    name: 0.50,
    country: 0.30,
    references: 0.40,
    raw_hash: 0.20
  }

  # Temporal decay: evidence older than this (seconds) loses freshness score
  @freshness_half_life 604_800

  # -- Public API --

  @doc """
  Computes the confidence score for an entity resolution match.

  ## Parameters

  - `input` - Map containing scoring signals

  ## Returns

  A confidence result with score, tier, components, and explanation.
  """
  @spec compute(confidence_input()) :: confidence_result()
  def compute(input) when is_map(input) do
    source_reliability = compute_source_reliability(input)
    evidence_plurality = compute_evidence_plurality(input)
    temporal_freshness = compute_temporal_freshness(input)
    match_strength = compute_match_strength(input)
    identifier_specificity = compute_identifier_specificity(input)

    raw_score =
      @weight_source * source_reliability +
        @weight_plurality * evidence_plurality +
        @weight_temporal * temporal_freshness +
        @weight_match * match_strength +
        @weight_specificity * identifier_specificity

    score = Float.round(clamp(raw_score, 0.0, 1.0), 4)
    tier = confidence_tier(score)

    %{
      score: score,
      tier: tier,
      components: %{
        source_reliability: Float.round(source_reliability, 4),
        evidence_plurality: Float.round(evidence_plurality, 4),
        temporal_freshness: Float.round(temporal_freshness, 4),
        match_strength: Float.round(match_strength, 4),
        identifier_specificity: Float.round(identifier_specificity, 4)
      },
      explanation: build_explanation(score, tier, input)
    }
  end

  @doc """
  Computes aggregate confidence from multiple evidence records.

  Uses Bayesian combination: P(A or B) = 1 - (1-P(A)) * (1-P(B))
  """
  @spec aggregate_evidence_confidence([Evidence.t()]) :: float()
  def aggregate_evidence_confidence(evidence_chain) when is_list(evidence_chain) do
    confidences =
      evidence_chain
      |> Enum.map(fn
        %Evidence{confidence: c} when is_number(c) and c > 0.0 -> c
        _ -> nil
      end)
      |> Enum.reject(&is_nil/1)

    case confidences do
      [] -> 0.0
      [single] -> Float.round(single, 4)
      multiple -> bayesian_combine(multiple)
    end
  end

  @doc """
  Returns the confidence tier label for a given score.
  """
  @spec confidence_tier(float()) :: String.t()
  def confidence_tier(score) when score >= 0.95, do: "definitive"
  def confidence_tier(score) when score >= 0.85, do: "high"
  def confidence_tier(score) when score >= 0.70, do: "moderate"
  def confidence_tier(score) when score >= 0.50, do: "low"
  def confidence_tier(_score), do: "uncertain"

  @doc """
  Returns the category reliability score.
  """
  @spec category_reliability(atom()) :: float()
  def category_reliability(category) when is_atom(category) do
    Map.get(@category_reliability, category, 0.50)
  end

  @doc """
  Returns the specificity score for an identifier field.
  """
  @spec field_specificity(atom()) :: float()
  def field_specificity(field) when is_atom(field) do
    Map.get(@identifier_specificity, field, 0.30)
  end

  # -- Private Functions --

  @spec compute_source_reliability(confidence_input()) :: float()
  defp compute_source_reliability(input) do
    categories = Map.get(input, :source_categories, [])
    confidences = Map.get(input, :source_confidences, [])

    category_scores = Enum.map(categories, &category_reliability/1)
    all_scores = category_scores ++ confidences

    case all_scores do
      [] -> 0.5
      scores -> Enum.max(scores)
    end
  end

  @spec compute_evidence_plurality(confidence_input()) :: float()
  defp compute_evidence_plurality(input) do
    count = Map.get(input, :evidence_count, 0)

    # Logarithmic scaling: 1 source = 0.3, 2 = 0.6, 3 = 0.8, 5+ = 1.0
    cond do
      count >= 5 -> 1.0
      count >= 3 -> 0.8
      count >= 2 -> 0.6
      count >= 1 -> 0.3
      true -> 0.0
    end
  end

  @spec compute_temporal_freshness(confidence_input()) :: float()
  defp compute_temporal_freshness(input) do
    ages = Map.get(input, :evidence_ages_seconds, [])

    case ages do
      [] ->
        0.5

      ages ->
        min_age = Enum.min(ages)
        # Exponential decay with half-life
        decay = :math.exp(-0.693 * min_age / @freshness_half_life)
        clamp(decay, 0.0, 1.0)
    end
  end

  @spec compute_match_strength(confidence_input()) :: float()
  defp compute_match_strength(input) do
    Map.get(input, :match_score, 0.0)
  end

  @spec compute_identifier_specificity(confidence_input()) :: float()
  defp compute_identifier_specificity(input) do
    fields = Map.get(input, :matched_fields, [])

    case fields do
      [] -> 0.0
      fields -> fields |> Enum.map(&field_specificity/1) |> Enum.max()
    end
  end

  @spec bayesian_combine([float()]) :: float()
  defp bayesian_combine(confidences) do
    combined = Enum.reduce(confidences, 1.0, fn c, acc -> acc * (1.0 - c) end)
    Float.round(1.0 - combined, 4)
  end

  @spec clamp(float(), float(), float()) :: float()
  defp clamp(value, min_val, max_val) do
    value |> max(min_val) |> min(max_val)
  end

  @spec build_explanation(float(), String.t(), confidence_input()) :: String.t()
  defp build_explanation(score, tier, input) do
    evidence_count = Map.get(input, :evidence_count, 0)
    matched_fields = Map.get(input, :matched_fields, [])
    field_str = Enum.join(matched_fields, ", ")

    "Confidence #{Float.round(score * 100, 1)}% (#{tier}): " <>
      "#{evidence_count} evidence source(s), " <>
      "matched on [#{field_str}]"
  end
end
