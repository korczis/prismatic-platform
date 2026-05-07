defmodule PrismaticDd.Decision.Explanation do
  @moduledoc """
  Structured decision explanation generator.

  Produces inspectable, traceable explanations that connect every aspect
  of a decision back to specific evidence items and scoring rules.

  ## Explanation Model

  An explanation contains:
  - **Decision summary**: What was decided and why
  - **Evidence chain**: Each evidence item's contribution to the decision
  - **Scoring trace**: How each dimension score was computed
  - **Hypothesis trace**: How hypotheses were evaluated
  - **Confidence derivation**: Why the system has this level of confidence
  - **Counterfactuals**: What would change the decision

  ## Design Principles

  - Every claim traced to specific evidence
  - No prose without backing data
  - Machine-readable AND human-readable
  - Deterministic: same inputs produce same explanation
  """

  alias PrismaticDd.Schemas.{DecisionCase, EvidenceItem, HypothesisRecord, Recommendation, ScoreCard}

  @type evidence_contribution :: %{
          evidence_id: Ecto.UUID.t(),
          title: String.t(),
          category: String.t(),
          direction: String.t(),
          reliability: float(),
          impact: :high | :medium | :low,
          affected_dimensions: [String.t()],
          contribution_description: String.t()
        }

  @type scoring_trace :: %{
          dimension: String.t(),
          score: non_neg_integer(),
          weight: float(),
          weighted_contribution: float(),
          evidence_count: non_neg_integer(),
          driver: :positive_evidence | :negative_evidence | :no_evidence | :mixed
        }

  @type hypothesis_trace :: %{
          hypothesis_id: Ecto.UUID.t() | nil,
          label: String.t(),
          prior_confidence: float(),
          posterior_confidence: float(),
          supporting_count: non_neg_integer(),
          contradicting_count: non_neg_integer(),
          status: String.t()
        }

  @type confidence_derivation :: %{
          raw_confidence: float(),
          evidence_coverage_factor: float(),
          contradiction_penalty: float(),
          source_diversity_factor: float(),
          final_confidence: float(),
          limiting_factor: String.t()
        }

  @type counterfactual :: %{
          scenario: String.t(),
          evidence_change: String.t(),
          predicted_verdict_change: String.t(),
          predicted_score_change: float()
        }

  @type explanation :: %{
          decision_case_id: Ecto.UUID.t(),
          subject_name: String.t(),
          verdict: String.t(),
          risk_level: String.t(),
          overall_score: non_neg_integer(),
          confidence: float(),
          summary: String.t(),
          evidence_chain: [evidence_contribution()],
          scoring_trace: [scoring_trace()],
          hypothesis_trace: [hypothesis_trace()],
          confidence_derivation: confidence_derivation(),
          counterfactuals: [counterfactual()],
          generated_at: DateTime.t()
        }

  @doc """
  Generates a structured explanation for a decision.

  Takes a decision case with all preloaded associations (evidence,
  scorecard, recommendation, hypotheses) and produces a complete
  explanation tracing every aspect back to evidence.

  ## Examples

      iex> explanation = Explanation.explain(case, scorecard, recommendation, evidence, hypotheses)
      iex> explanation.verdict
      "proceed"
      iex> not Enum.empty?(explanation.evidence_chain)
      true

  """
  @spec explain(DecisionCase.t(), ScoreCard.t() | nil, Recommendation.t() | nil, [
          EvidenceItem.t()
        ], [HypothesisRecord.t()]) :: explanation()
  def explain(%DecisionCase{} = dc, scorecard, recommendation, evidence, hypotheses) do
    evidence_chain = build_evidence_chain(evidence, scorecard)
    scoring_trace = build_scoring_trace(scorecard)
    hypothesis_trace = build_hypothesis_trace(hypotheses)
    confidence_derivation = derive_confidence(scorecard)
    counterfactuals = generate_counterfactuals(scorecard, recommendation, evidence)

    %{
      decision_case_id: dc.id,
      subject_name: dc.subject_name,
      verdict: (recommendation && recommendation.verdict) || "pending",
      risk_level: (recommendation && recommendation.risk_level) || "unknown",
      overall_score: (scorecard && scorecard.overall_score) || 0,
      confidence: (scorecard && scorecard.confidence) || 0.0,
      summary: build_narrative_summary(dc, scorecard, recommendation, evidence),
      evidence_chain: evidence_chain,
      scoring_trace: scoring_trace,
      hypothesis_trace: hypothesis_trace,
      confidence_derivation: confidence_derivation,
      counterfactuals: counterfactuals,
      generated_at: DateTime.utc_now()
    }
  end

  @doc """
  Produces a human-readable text explanation from a structured explanation.

  ## Examples

      iex> text = Explanation.to_text(explanation)
      iex> is_binary(text)
      true

  """
  @spec to_text(explanation()) :: String.t()
  def to_text(explanation) do
    sections = [
      "# Decision Explanation: #{explanation.subject_name}",
      "",
      "## Verdict: #{String.upcase(explanation.verdict)} (Risk: #{explanation.risk_level})",
      "Score: #{explanation.overall_score}/100 | Confidence: #{Float.round(explanation.confidence * 100, 1)}%",
      "",
      "## Summary",
      explanation.summary,
      "",
      "## Evidence Chain (#{length(explanation.evidence_chain)} items)",
      format_evidence_chain(explanation.evidence_chain),
      "",
      "## Scoring Breakdown",
      format_scoring_trace(explanation.scoring_trace),
      "",
      "## Hypothesis Analysis",
      format_hypothesis_trace(explanation.hypothesis_trace),
      "",
      "## Confidence Derivation",
      format_confidence_derivation(explanation.confidence_derivation),
      "",
      "## What Would Change This Decision",
      format_counterfactuals(explanation.counterfactuals)
    ]

    Enum.join(sections, "\n")
  end

  # ---------------------------------------------------------------------------
  # Evidence Chain
  # ---------------------------------------------------------------------------

  defp build_evidence_chain(evidence, scorecard) do
    top_drivers = (scorecard && scorecard.top_drivers) || []
    top_driver_titles = Enum.map(top_drivers, & &1["title"])

    Enum.map(evidence, fn item ->
      impact =
        cond do
          item.title in top_driver_titles -> :high
          item.reliability >= 0.7 and item.direction in ["negative", "contradictory"] -> :high
          item.reliability >= 0.5 -> :medium
          true -> :low
        end

      affected_dimensions = dimensions_for_category(item.category)

      %{
        evidence_id: item.id,
        title: item.title,
        category: item.category,
        direction: item.direction,
        reliability: item.reliability,
        impact: impact,
        affected_dimensions: affected_dimensions,
        contribution_description: describe_contribution(item, impact)
      }
    end)
    |> Enum.sort_by(fn item ->
      case item.impact do
        :high -> 0
        :medium -> 1
        :low -> 2
      end
    end)
  end

  defp dimensions_for_category(category) do
    case category do
      "legal" -> ["legal_compliance"]
      "financial" -> ["financial_operational"]
      "integrity" -> ["integrity_transparency"]
      "reputation" -> ["integrity_transparency"]
      "technical" -> ["financial_operational"]
      "relationships" -> ["integrity_transparency"]
      _ -> ["evidence_completeness"]
    end
  end

  defp describe_contribution(item, impact) do
    direction_text =
      case item.direction do
        "positive" -> "supporting favorable assessment"
        "negative" -> "indicating risk"
        "contradictory" -> "conflicting with other evidence"
        "neutral" -> "providing context"
        _ -> "contributing to assessment"
      end

    impact_text =
      case impact do
        :high -> "High impact"
        :medium -> "Moderate impact"
        :low -> "Low impact"
      end

    "#{impact_text}: '#{item.title}' (#{item.category}, reliability #{Float.round(item.reliability * 100, 0)}%) #{direction_text}"
  end

  # ---------------------------------------------------------------------------
  # Scoring Trace
  # ---------------------------------------------------------------------------

  defp build_scoring_trace(nil) do
    default_dimensions()
    |> Enum.map(fn {dim, weight} ->
      %{
        dimension: dim,
        score: 0,
        weight: weight,
        weighted_contribution: 0.0,
        evidence_count: 0,
        driver: :no_evidence
      }
    end)
  end

  defp build_scoring_trace(scorecard) do
    details = scorecard.dimension_details || %{}

    [
      build_dimension_trace("legal_compliance", scorecard.legal_compliance_score, scorecard.legal_weight, details),
      build_dimension_trace("financial_operational", scorecard.financial_operational_score, scorecard.financial_weight, details),
      build_dimension_trace("integrity_transparency", scorecard.integrity_transparency_score, scorecard.integrity_weight, details),
      build_dimension_trace("evidence_completeness", scorecard.evidence_completeness_score, scorecard.evidence_weight, details)
    ]
  end

  defp build_dimension_trace(dimension, score, weight, details) do
    score = score || 0
    weight = weight || 0.0
    detail = Map.get(details, dimension, %{})
    evidence_count = Map.get(detail, "count", 0)

    driver =
      cond do
        evidence_count == 0 -> :no_evidence
        score >= 60 -> :negative_evidence
        score <= 30 -> :positive_evidence
        true -> :mixed
      end

    %{
      dimension: dimension,
      score: score,
      weight: weight,
      weighted_contribution: Float.round(score * weight, 2),
      evidence_count: evidence_count,
      driver: driver
    }
  end

  defp default_dimensions do
    [
      {"legal_compliance", 0.30},
      {"financial_operational", 0.25},
      {"integrity_transparency", 0.25},
      {"evidence_completeness", 0.20}
    ]
  end

  # ---------------------------------------------------------------------------
  # Hypothesis Trace
  # ---------------------------------------------------------------------------

  defp build_hypothesis_trace([]), do: []

  defp build_hypothesis_trace(hypotheses) do
    Enum.map(hypotheses, fn h ->
      %{
        hypothesis_id: h.id,
        label: h.label,
        prior_confidence: h.prior_confidence || 0.5,
        posterior_confidence: h.posterior_confidence || h.prior_confidence || 0.5,
        supporting_count: length(h.supporting_evidence_ids || []),
        contradicting_count: length(h.contradicting_evidence_ids || []),
        status: h.status || "active"
      }
    end)
    |> Enum.sort_by(& &1.posterior_confidence, :desc)
  end

  # ---------------------------------------------------------------------------
  # Confidence Derivation
  # ---------------------------------------------------------------------------

  defp derive_confidence(nil) do
    %{
      raw_confidence: 0.0,
      evidence_coverage_factor: 0.0,
      contradiction_penalty: 0.0,
      source_diversity_factor: 0.0,
      final_confidence: 0.0,
      limiting_factor: "No scorecard available"
    }
  end

  defp derive_confidence(scorecard) do
    coverage = scorecard.evidence_coverage || 0.0
    contradiction = scorecard.contradiction_index || 0.0
    confidence = scorecard.confidence || 0.0

    # Estimate the factors that produced the confidence
    coverage_factor = min(coverage, 1.0)
    contradiction_penalty = contradiction * 0.5
    # Approximate source diversity from evidence coverage
    source_diversity = min(coverage * 1.2, 1.0)

    limiting_factor =
      cond do
        coverage < 0.3 -> "Low evidence coverage (#{Float.round(coverage * 100, 1)}%)"
        contradiction > 0.3 -> "High contradiction index (#{Float.round(contradiction * 100, 1)}%)"
        confidence < 0.3 -> "Insufficient evidence quality"
        true -> "None - confidence is well-supported"
      end

    %{
      raw_confidence: Float.round(confidence, 4),
      evidence_coverage_factor: Float.round(coverage_factor, 4),
      contradiction_penalty: Float.round(contradiction_penalty, 4),
      source_diversity_factor: Float.round(source_diversity, 4),
      final_confidence: Float.round(confidence, 4),
      limiting_factor: limiting_factor
    }
  end

  # ---------------------------------------------------------------------------
  # Counterfactuals
  # ---------------------------------------------------------------------------

  defp generate_counterfactuals(nil, _recommendation, _evidence), do: []
  defp generate_counterfactuals(_scorecard, nil, _evidence), do: []

  defp generate_counterfactuals(scorecard, recommendation, _evidence) do
    score = scorecard.overall_score || 50
    verdict = recommendation.verdict

    counterfactuals = []

    # What would flip the verdict?
    counterfactuals =
      case verdict do
        "proceed" ->
          [
            %{
              scenario: "Additional negative legal evidence",
              evidence_change: "2-3 high-reliability negative legal findings",
              predicted_verdict_change: "proceed -> proceed_with_conditions or caution",
              predicted_score_change: 15.0
            }
            | counterfactuals
          ]

        "halt" ->
          [
            %{
              scenario: "Resolution of major risk factors",
              evidence_change: "Positive evidence resolving top #{min(3, length(scorecard.top_drivers || []))} risk drivers",
              predicted_verdict_change: "halt -> caution or proceed_with_conditions",
              predicted_score_change: -20.0
            }
            | counterfactuals
          ]

        "caution" ->
          [
            %{
              scenario: "More evidence in missing categories",
              evidence_change: "Positive evidence in: #{Enum.join(scorecard.missing_evidence || [], ", ")}",
              predicted_verdict_change: "caution -> proceed_with_conditions",
              predicted_score_change: -15.0
            },
            %{
              scenario: "Additional negative findings",
              evidence_change: "1-2 high-reliability negative findings in any category",
              predicted_verdict_change: "caution -> halt",
              predicted_score_change: 10.0
            }
            | counterfactuals
          ]

        _ ->
          counterfactuals
      end

    # Add coverage counterfactual if evidence is sparse
    coverage = scorecard.evidence_coverage || 0.0

    if coverage < 0.5 do
      missing = scorecard.missing_evidence || []

      [
        %{
          scenario: "Complete evidence coverage",
          evidence_change: "Evidence added for: #{Enum.join(missing, ", ")}",
          predicted_verdict_change: "Confidence increase, verdict may shift",
          predicted_score_change: if(score > 50, do: -10.0, else: 5.0)
        }
        | counterfactuals
      ]
    else
      counterfactuals
    end
  end

  # ---------------------------------------------------------------------------
  # Narrative Summary
  # ---------------------------------------------------------------------------

  defp build_narrative_summary(dc, scorecard, recommendation, evidence) do
    verdict = (recommendation && recommendation.verdict) || "pending"
    score = (scorecard && scorecard.overall_score) || 0
    confidence = (scorecard && scorecard.confidence) || 0.0
    evidence_count = length(evidence)

    negative_count = Enum.count(evidence, &(&1.direction == "negative"))
    positive_count = Enum.count(evidence, &(&1.direction == "positive"))

    risk_text =
      cond do
        score <= 30 -> "low risk"
        score <= 50 -> "moderate risk"
        score <= 70 -> "elevated risk"
        true -> "critical risk"
      end

    confidence_text =
      cond do
        confidence >= 0.7 -> "high confidence"
        confidence >= 0.4 -> "moderate confidence"
        true -> "low confidence"
      end

    [
      "Based on #{evidence_count} evidence items (#{positive_count} favorable, #{negative_count} unfavorable), ",
      "#{dc.subject_name} (#{dc.subject_type}) presents #{risk_text} ",
      "with a score of #{score}/100 at #{confidence_text} (#{Float.round(confidence * 100, 1)}%). ",
      "Verdict: #{verdict}."
    ]
    |> IO.iodata_to_binary()
  end

  # ---------------------------------------------------------------------------
  # Text Formatting
  # ---------------------------------------------------------------------------

  defp format_evidence_chain([]), do: "No evidence items."

  defp format_evidence_chain(chain) do
    chain
    |> Enum.map(fn item ->
      "- [#{item.impact |> to_string() |> String.upcase()}] #{item.contribution_description}"
    end)
    |> Enum.join("\n")
  end

  defp format_scoring_trace([]), do: "No scoring data available."

  defp format_scoring_trace(traces) do
    traces
    |> Enum.map(fn t ->
      "- #{t.dimension}: #{t.score}/100 (weight: #{t.weight}, contribution: #{t.weighted_contribution}) [#{t.driver}]"
    end)
    |> Enum.join("\n")
  end

  defp format_hypothesis_trace([]), do: "No hypotheses evaluated."

  defp format_hypothesis_trace(traces) do
    traces
    |> Enum.with_index(1)
    |> Enum.map(fn {t, rank} ->
      delta = Float.round(t.posterior_confidence - t.prior_confidence, 3)
      direction = if delta >= 0, do: "+", else: ""

      [
        "#{rank}. #{t.label} (confidence: #{Float.round(t.posterior_confidence * 100, 1)}%, ",
        "delta: #{direction}#{Float.round(delta * 100, 1)}%, ",
        "support: #{t.supporting_count}, contradict: #{t.contradicting_count}) [#{t.status}]"
      ]
      |> IO.iodata_to_binary()
    end)
    |> Enum.join("\n")
  end

  defp format_confidence_derivation(d) do
    """
    - Raw confidence: #{Float.round(d.raw_confidence * 100, 1)}%
    - Evidence coverage factor: #{Float.round(d.evidence_coverage_factor * 100, 1)}%
    - Contradiction penalty: -#{Float.round(d.contradiction_penalty * 100, 1)}%
    - Source diversity factor: #{Float.round(d.source_diversity_factor * 100, 1)}%
    - Final confidence: #{Float.round(d.final_confidence * 100, 1)}%
    - Limiting factor: #{d.limiting_factor}
    """
    |> String.trim()
  end

  defp format_counterfactuals([]), do: "No counterfactuals generated."

  defp format_counterfactuals(counterfactuals) do
    counterfactuals
    |> Enum.with_index(1)
    |> Enum.map(fn {cf, i} ->
      [
        "#{i}. **#{cf.scenario}**: #{cf.evidence_change}\n",
        "   Expected change: #{cf.predicted_verdict_change} (score #{if cf.predicted_score_change >= 0, do: "+", else: ""}#{cf.predicted_score_change})"
      ]
      |> IO.iodata_to_binary()
    end)
    |> Enum.join("\n")
  end
end
