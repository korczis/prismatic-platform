defmodule Prismatic.Epistemic.FalsePositiveDetector do
  @moduledoc """
  FALSE POSITIVE DETECTOR - PHASE 5 ALPINE TASK GRAPH
  ====================================================

  Kill excessive inference. Trust preservation through self-criticism.

  ## Core Principle

  Every conclusion should come with "why this might be wrong" analysis.
  The system actively searches for reasons to distrust its own conclusions.

  ## Detection Mechanisms

  1. **Evidence Sparsity Detection**
     - Too few evidence sources
     - Narrow evidence types
     - Single-source dependency

  2. **Contradiction Cluster Detection**
     - Groups of contradicting evidence
     - Temporal contradictions
     - Source contradictions

  3. **Ambiguity Spike Detection**
     - Multiple valid interpretations
     - Observer disagreement
     - Confidence spread

  4. **Self-Critical Analysis**
     - "Why this might be wrong" generation
     - Devil's advocate reasoning
     - Alternative explanation generation

  ## Usage

      alias Prismatic.Epistemic.FalsePositiveDetector

      # Analyze hypothesis for false positive risk
      {:ok, analysis} = FalsePositiveDetector.analyze(hypothesis)
      # => %{
      #   risk_score: 0.35,
      #   risk_level: :medium,
      #   why_might_be_wrong: [...],
      #   evidence_issues: [...],
      #   recommendations: [...]
      # }

      # Get devil's advocate analysis
      devils_advocate = FalsePositiveDetector.devils_advocate(hypothesis)
      # => "Here's why this conclusion could be completely wrong: ..."
  """

  require Logger

  alias Prismatic.Epistemic.Hypothesis

  # ============================================================================
  # CONFIGURATION
  # ============================================================================

  @min_evidence_sources 3
  # Different source types
  @min_evidence_diversity 2
  # Max 60% from one source
  @max_single_source_ratio 0.6
  @contradiction_cluster_threshold 3
  # Confidence spread > 35%
  @ambiguity_spike_threshold 0.35
  # >30% difference between observers
  @observer_disagreement_threshold 0.3

  # ============================================================================
  # ANALYSIS RESULT STRUCT
  # ============================================================================

  defmodule Analysis do
    @moduledoc "False positive analysis result."

    @enforce_keys [:hypothesis_id, :risk_score, :risk_level, :analyzed_at]
    defstruct [
      :hypothesis_id,
      :risk_score,
      :risk_level,
      :evidence_sparsity,
      :contradiction_clusters,
      :ambiguity_spikes,
      :observer_disagreement,
      :why_might_be_wrong,
      :alternative_explanations,
      :evidence_issues,
      :recommendations,
      :devils_advocate_summary,
      :analyzed_at
    ]

    @type risk_level :: :minimal | :low | :medium | :high | :critical
    @type t :: %__MODULE__{
            hypothesis_id: String.t(),
            risk_score: float(),
            risk_level: risk_level(),
            evidence_sparsity: map() | nil,
            contradiction_clusters: [map()] | nil,
            ambiguity_spikes: [map()] | nil,
            observer_disagreement: map() | nil,
            why_might_be_wrong: [String.t()] | nil,
            alternative_explanations: [String.t()] | nil,
            evidence_issues: [map()] | nil,
            recommendations: [String.t()] | nil,
            devils_advocate_summary: String.t() | nil,
            analyzed_at: DateTime.t()
          }
  end

  # ============================================================================
  # MAIN ANALYSIS
  # ============================================================================

  @doc """
  Performs comprehensive false positive analysis on a hypothesis.

  Returns detailed analysis including risk score, evidence issues,
  and "why this might be wrong" section.
  """
  @spec analyze(Hypothesis.t()) :: {:ok, Analysis.t()}
  def analyze(%Hypothesis{} = hypothesis) do
    # Run all detection mechanisms
    evidence_sparsity = detect_evidence_sparsity(hypothesis)
    contradiction_clusters = detect_contradiction_clusters(hypothesis)
    ambiguity_spikes = detect_ambiguity_spikes(hypothesis)
    observer_disagreement = detect_observer_disagreement(hypothesis)

    # Calculate composite risk score
    risk_score =
      calculate_risk_score(
        evidence_sparsity,
        contradiction_clusters,
        ambiguity_spikes,
        observer_disagreement
      )

    # Generate self-critical analysis
    why_wrong = generate_why_might_be_wrong(hypothesis, evidence_sparsity, contradiction_clusters)
    alternatives = generate_alternative_explanations(hypothesis)
    devils_advocate = generate_devils_advocate(hypothesis, risk_score)

    # Compile evidence issues
    evidence_issues = compile_evidence_issues(evidence_sparsity, contradiction_clusters)

    # Generate recommendations
    recommendations =
      generate_recommendations(risk_score, evidence_sparsity, contradiction_clusters)

    analysis = %Analysis{
      hypothesis_id: hypothesis.id,
      risk_score: Float.round(risk_score, 3),
      risk_level: score_to_level(risk_score),
      evidence_sparsity: evidence_sparsity,
      contradiction_clusters: contradiction_clusters,
      ambiguity_spikes: ambiguity_spikes,
      observer_disagreement: observer_disagreement,
      why_might_be_wrong: why_wrong,
      alternative_explanations: alternatives,
      evidence_issues: evidence_issues,
      recommendations: recommendations,
      devils_advocate_summary: devils_advocate,
      analyzed_at: DateTime.utc_now()
    }

    {:ok, analysis}
  end

  # ============================================================================
  # EVIDENCE SPARSITY DETECTION
  # ============================================================================

  @doc """
  Detects if evidence is too sparse for reliable conclusion.
  """
  @spec detect_evidence_sparsity(Hypothesis.t()) :: map()
  def detect_evidence_sparsity(%Hypothesis{} = hypothesis) do
    supporting = hypothesis.supporting_evidence || []
    contradicting = hypothesis.contradicting_evidence || []
    evidence_map = hypothesis.evidence_strength_map || %{}

    total_evidence = Enum.count(supporting) + Enum.count(contradicting)

    # Check source diversity
    sources =
      evidence_map
      |> Map.values()
      |> Enum.map(&Map.get(&1, :source_type, :unknown))
      |> Enum.uniq()

    source_diversity = Enum.count(sources)

    # Check single-source dominance
    source_counts =
      evidence_map
      |> Map.values()
      |> Enum.map(&Map.get(&1, :source_type, :unknown))
      |> Enum.frequencies()

    max_single_source =
      if map_size(source_counts) > 0 do
        source_counts |> Map.values() |> Enum.max()
      else
        0
      end

    single_source_ratio =
      if total_evidence > 0 do
        max_single_source / total_evidence
      else
        1.0
      end

    %{
      total_evidence: total_evidence,
      is_sparse: total_evidence < @min_evidence_sources,
      source_diversity: source_diversity,
      low_diversity: source_diversity < @min_evidence_diversity,
      single_source_ratio: Float.round(single_source_ratio, 2),
      single_source_dominated: single_source_ratio > @max_single_source_ratio,
      sparsity_score:
        calculate_sparsity_score(total_evidence, source_diversity, single_source_ratio)
    }
  end

  defp calculate_sparsity_score(total_evidence, source_diversity, single_source_ratio) do
    evidence_penalty =
      if total_evidence < @min_evidence_sources do
        0.4 * (1 - total_evidence / @min_evidence_sources)
      else
        0.0
      end

    diversity_penalty =
      if source_diversity < @min_evidence_diversity do
        0.3 * (1 - source_diversity / @min_evidence_diversity)
      else
        0.0
      end

    single_source_penalty =
      if single_source_ratio > @max_single_source_ratio do
        0.3 * (single_source_ratio - @max_single_source_ratio) / (1 - @max_single_source_ratio)
      else
        0.0
      end

    evidence_penalty + diversity_penalty + single_source_penalty
  end

  # ============================================================================
  # CONTRADICTION CLUSTER DETECTION
  # ============================================================================

  @doc """
  Detects clusters of contradicting evidence.
  """
  @spec detect_contradiction_clusters(Hypothesis.t()) :: [map()]
  def detect_contradiction_clusters(%Hypothesis{} = hypothesis) do
    contradicting = hypothesis.contradicting_evidence || []
    evidence_map = hypothesis.evidence_strength_map || %{}

    if Enum.count(contradicting) < 2 do
      []
    else
      # Group contradictions by type
      contradicting
      |> Enum.map(fn id -> {id, Map.get(evidence_map, id, %{})} end)
      |> Enum.group_by(fn {_id, info} -> Map.get(info, :contradiction_type, :general) end)
      |> Enum.filter(fn {_type, items} -> Enum.count(items) >= 2 end)
      |> Enum.map(fn {type, items} ->
        items_count = Enum.count(items)

        %{
          type: type,
          count: items_count,
          evidence_ids: Enum.map(items, fn {id, _} -> id end),
          is_cluster: items_count >= @contradiction_cluster_threshold,
          severity: cluster_severity(items_count)
        }
      end)
    end
  end

  defp cluster_severity(count) when count >= 5, do: :critical
  defp cluster_severity(count) when count >= @contradiction_cluster_threshold, do: :high
  defp cluster_severity(count) when count >= 2, do: :medium
  defp cluster_severity(_), do: :low

  # ============================================================================
  # AMBIGUITY SPIKE DETECTION
  # ============================================================================

  @doc """
  Detects ambiguity spikes where multiple interpretations are valid.
  """
  @spec detect_ambiguity_spikes(Hypothesis.t()) :: [map()]
  def detect_ambiguity_spikes(%Hypothesis{} = hypothesis) do
    {low, high} = hypothesis.confidence_range
    spread = high - low

    spikes = []

    # Check confidence spread
    spikes =
      if spread > @ambiguity_spike_threshold do
        [
          %{
            type: :confidence_spread,
            spread: Float.round(spread, 3),
            threshold: @ambiguity_spike_threshold,
            interpretation: "Confidence range too wide indicates fundamental ambiguity"
          }
          | spikes
        ]
      else
        spikes
      end

    # Check if hypothesis has multiple potential meanings
    counterfactuals = hypothesis.counterfactuals || []
    counterfactuals_count = Enum.count(counterfactuals)

    if counterfactuals_count > 3 do
      [
        %{
          type: :multiple_invalidation_paths,
          count: counterfactuals_count,
          interpretation: "Many ways to invalidate suggests hypothesis is fragile"
        }
        | spikes
      ]
    else
      spikes
    end
  end

  # ============================================================================
  # OBSERVER DISAGREEMENT DETECTION
  # ============================================================================

  @doc """
  Detects significant disagreement between observer models.
  """
  @spec detect_observer_disagreement(Hypothesis.t()) :: map()
  def detect_observer_disagreement(%Hypothesis{} = hypothesis) do
    # Simulate what other observers would conclude
    observers = [:recruiter, :investor, :regulator, :adversarial_analyst]

    interpretations =
      Enum.map(observers, fn observer ->
        {:ok, reinterpreted} = Hypothesis.reinterpret_for_observer(hypothesis, observer)
        {observer, reinterpreted.current_confidence}
      end)

    confidences = Enum.map(interpretations, fn {_, conf} -> conf end)
    max_conf = Enum.max(confidences)
    min_conf = Enum.min(confidences)
    spread = max_conf - min_conf

    %{
      interpretations: Map.new(interpretations),
      max_confidence: Float.round(max_conf, 3),
      min_confidence: Float.round(min_conf, 3),
      disagreement_spread: Float.round(spread, 3),
      significant_disagreement: spread > @observer_disagreement_threshold,
      most_skeptical: find_most_skeptical(interpretations),
      most_confident: find_most_confident(interpretations)
    }
  end

  defp find_most_skeptical(interpretations) do
    {observer, _} = Enum.min_by(interpretations, fn {_, conf} -> conf end)
    observer
  end

  defp find_most_confident(interpretations) do
    {observer, _} = Enum.max_by(interpretations, fn {_, conf} -> conf end)
    observer
  end

  # ============================================================================
  # SELF-CRITICAL ANALYSIS
  # ============================================================================

  @doc """
  Generates "why this might be wrong" analysis.

  This is the core self-criticism function that actively searches
  for reasons to distrust the conclusion.
  """
  @spec generate_why_might_be_wrong(Hypothesis.t(), map(), [map()]) :: [String.t()]
  def generate_why_might_be_wrong(%Hypothesis{} = hypothesis, sparsity, contradictions) do
    reasons = []

    # Evidence-based reasons
    reasons =
      if sparsity.is_sparse do
        [
          "Only #{sparsity.total_evidence} evidence sources - may miss important context"
          | reasons
        ]
      else
        reasons
      end

    reasons =
      if sparsity.low_diversity do
        ["Evidence comes from similar sources - confirmation bias possible" | reasons]
      else
        reasons
      end

    reasons =
      if sparsity.single_source_dominated do
        [
          "#{Float.round(sparsity.single_source_ratio * 100, 0)}% of evidence from single source - dependency risk"
          | reasons
        ]
      else
        reasons
      end

    # Contradiction-based reasons
    significant_clusters = Enum.filter(contradictions, & &1.is_cluster)

    reasons =
      if not Enum.empty?(significant_clusters) do
        cluster_desc =
          significant_clusters
          |> Enum.map(&"#{&1.count} #{&1.type} contradictions")
          |> Enum.join(", ")

        ["Contradiction clusters detected: #{cluster_desc}" | reasons]
      else
        reasons
      end

    # Confidence-based reasons
    {low, high} = hypothesis.confidence_range

    reasons =
      if high - low > 0.25 do
        [
          "Wide confidence range (#{format_percent(low)}-#{format_percent(high)}) indicates uncertainty"
          | reasons
        ]
      else
        reasons
      end

    # Time-based reasons
    if hypothesis.last_reinforced_at do
      days_since = DateTime.diff(DateTime.utc_now(), hypothesis.last_reinforced_at, :day)

      reasons =
        if days_since > 30 do
          ["Evidence is #{days_since} days old - may be outdated" | reasons]
        else
          reasons
        end

      reasons
    else
      reasons
    end

    # Observer-based reasons
    reasons = ["Different observers may interpret this evidence very differently" | reasons]

    Enum.reverse(reasons)
  end

  @doc """
  Generates alternative explanations for the same evidence.
  """
  @spec generate_alternative_explanations(Hypothesis.t()) :: [String.t()]
  def generate_alternative_explanations(%Hypothesis{} = _hypothesis) do
    [
      "The evidence could support the OPPOSITE conclusion if weighted differently",
      "A completely different hypothesis might explain the same evidence",
      "The patterns observed might be coincidental rather than meaningful",
      "Selection bias might have led to this particular evidence set",
      "The hypothesis might be true but for different reasons than assumed"
    ]
  end

  @doc """
  Generates devil's advocate summary.

  A pointed, critical summary of why the hypothesis could be wrong.
  """
  @spec generate_devils_advocate(Hypothesis.t(), float()) :: String.t()
  def generate_devils_advocate(%Hypothesis{} = hypothesis, risk_score) do
    {low, high} = hypothesis.confidence_range

    severity =
      cond do
        risk_score >= 0.7 -> "HIGHLY LIKELY TO BE WRONG"
        risk_score >= 0.5 -> "SIGNIFICANT DOUBT EXISTS"
        risk_score >= 0.3 -> "SOME CONCERNS"
        true -> "RELATIVELY RELIABLE"
      end

    """
    DEVIL'S ADVOCATE ANALYSIS - #{severity}

    This conclusion claims: "#{hypothesis.claim}"
    With confidence: #{format_percent(low)} - #{format_percent(high)}

    WHY THIS COULD BE COMPLETELY WRONG:

    1. The evidence might be cherry-picked. We don't see what was excluded.

    2. The confidence range is an estimate based on available data only.
       Reality could fall outside this range entirely.

    3. The observer model (#{hypothesis.observer_model}) has inherent biases.
       A #{alternative_observer(hypothesis.observer_model)} would see this differently.

    4. Time decay means this analysis gets less reliable every day.
       Evidence collected #{days_since_creation(hypothesis)} days ago.

    5. This is a HYPOTHESIS, not truth. No amount of evidence makes it certain.

    BOTTOM LINE: Treat this conclusion with healthy skepticism.
    Risk score: #{Float.round(risk_score * 100, 1)}%
    """
  end

  defp alternative_observer(:recruiter), do: "investor"
  defp alternative_observer(:investor), do: "regulator"
  defp alternative_observer(:regulator), do: "journalist"
  defp alternative_observer(:adversarial_analyst), do: "general_public"
  defp alternative_observer(_), do: "adversarial_analyst"

  defp days_since_creation(%{created_at: created_at}) do
    DateTime.diff(DateTime.utc_now(), created_at, :day)
  end

  # ============================================================================
  # RISK SCORE CALCULATION
  # ============================================================================

  defp calculate_risk_score(sparsity, contradictions, ambiguity_spikes, observer_disagreement) do
    # Weighted combination of risk factors
    sparsity_weight = 0.25
    contradiction_weight = 0.30
    ambiguity_weight = 0.25
    disagreement_weight = 0.20

    sparsity_score = Map.get(sparsity, :sparsity_score, 0)

    contradiction_score =
      if not Enum.empty?(contradictions) do
        significant = Enum.count(contradictions, & &1.is_cluster)
        min(1.0, significant * 0.3 + Enum.count(contradictions) * 0.1)
      else
        0.0
      end

    ambiguity_score =
      if not Enum.empty?(ambiguity_spikes) do
        min(1.0, Enum.count(ambiguity_spikes) * 0.25)
      else
        0.0
      end

    disagreement_score =
      if observer_disagreement.significant_disagreement do
        observer_disagreement.disagreement_spread
      else
        0.0
      end

    sparsity_weight * sparsity_score +
      contradiction_weight * contradiction_score +
      ambiguity_weight * ambiguity_score +
      disagreement_weight * disagreement_score
  end

  defp score_to_level(score) when score >= 0.7, do: :critical
  defp score_to_level(score) when score >= 0.5, do: :high
  defp score_to_level(score) when score >= 0.3, do: :medium
  defp score_to_level(score) when score >= 0.15, do: :low
  defp score_to_level(_), do: :minimal

  # ============================================================================
  # EVIDENCE ISSUES COMPILATION
  # ============================================================================

  defp compile_evidence_issues(sparsity, contradictions) do
    issues = []

    issues =
      if sparsity.is_sparse do
        [
          %{
            type: :insufficient_evidence,
            severity: :high,
            message:
              "Only #{sparsity.total_evidence} evidence sources (minimum #{@min_evidence_sources} recommended)"
          }
          | issues
        ]
      else
        issues
      end

    issues =
      if sparsity.single_source_dominated do
        [
          %{
            type: :single_source_dependency,
            severity: :medium,
            message:
              "#{Float.round(sparsity.single_source_ratio * 100, 0)}% evidence from single source"
          }
          | issues
        ]
      else
        issues
      end

    issues =
      Enum.reduce(contradictions, issues, fn cluster, acc ->
        if cluster.is_cluster do
          [
            %{
              type: :contradiction_cluster,
              severity: cluster.severity,
              message: "#{cluster.count} #{cluster.type} contradictions detected"
            }
            | acc
          ]
        else
          acc
        end
      end)

    Enum.reverse(issues)
  end

  # ============================================================================
  # RECOMMENDATIONS
  # ============================================================================

  defp generate_recommendations(risk_score, sparsity, contradictions) do
    recs = []

    recs =
      if risk_score >= 0.5 do
        ["Consider marking conclusion as UNDECIDABLE due to high false positive risk" | recs]
      else
        recs
      end

    recs =
      if sparsity.is_sparse do
        ["Gather #{@min_evidence_sources - sparsity.total_evidence} more evidence sources" | recs]
      else
        recs
      end

    recs =
      if sparsity.low_diversity do
        ["Seek evidence from different source types (documents, social, official records)" | recs]
      else
        recs
      end

    significant_clusters = Enum.filter(contradictions, & &1.is_cluster)

    recs =
      if not Enum.empty?(significant_clusters) do
        ["Investigate and resolve contradiction clusters before drawing conclusions" | recs]
      else
        recs
      end

    recs = ["Always present 'why this might be wrong' section with any conclusion" | recs]

    Enum.reverse(recs)
  end

  # ============================================================================
  # HELPERS
  # ============================================================================

  defp format_percent(value) when is_float(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  # ============================================================================
  # BATCH ANALYSIS
  # ============================================================================

  @doc """
  Analyzes multiple hypotheses and returns aggregate false positive metrics.
  """
  @spec analyze_batch([Hypothesis.t()]) :: map()
  def analyze_batch(hypotheses) when is_list(hypotheses) do
    analyses =
      Enum.map(hypotheses, fn h ->
        {:ok, analysis} = analyze(h)
        analysis
      end)

    risk_scores = Enum.map(analyses, & &1.risk_score)
    risk_levels = Enum.frequencies(Enum.map(analyses, & &1.risk_level))
    analyses_count = Enum.count(analyses)

    %{
      total_analyzed: analyses_count,
      average_risk_score: Float.round(Enum.sum(risk_scores) / analyses_count, 3),
      max_risk_score: Enum.max(risk_scores),
      min_risk_score: Enum.min(risk_scores),
      risk_level_distribution: risk_levels,
      high_risk_count: Enum.count(analyses, &(&1.risk_level in [:high, :critical])),
      needs_review: Enum.filter(analyses, &(&1.risk_score >= 0.4))
    }
  end
end
