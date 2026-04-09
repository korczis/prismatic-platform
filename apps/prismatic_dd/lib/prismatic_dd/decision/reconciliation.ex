defmodule PrismaticDd.Decision.Reconciliation do
  @moduledoc """
  Outcome reconciliation engine for the decision feedback loop.

  Compares predicted decision outcomes against actual results, computing
  structured reconciliation reports that enable calibration and learning.

  ## Reconciliation Model

  A reconciliation computes:
  - **Verdict alignment**: Did the recommendation match reality?
  - **Score delta**: How far off was the risk score?
  - **Confidence calibration**: Was the system's confidence justified?
  - **Evidence quality**: Which evidence categories were most/least predictive?
  - **Diagnostic summary**: Machine-readable analysis of what went right/wrong

  ## Design Principles

  - Deterministic: Same inputs produce same reconciliation
  - No LLM: Pure algorithmic analysis
  - Traceable: Every metric derived from inspectable evidence
  - Actionable: Identifies specific improvement opportunities
  """

  alias PrismaticDd.Schemas.{EvidenceItem, OutcomeRecord, Recommendation, ScoreCard}

  require Logger

  @type verdict_alignment :: :aligned | :partially_aligned | :misaligned | :indeterminate
  @type calibration_grade :: :well_calibrated | :overconfident | :underconfident | :insufficient_data

  @type reconciliation_report :: %{
          decision_case_id: Ecto.UUID.t(),
          outcome_id: Ecto.UUID.t(),
          trace_id: String.t() | nil,
          verdict_alignment: verdict_alignment(),
          structural_alignment: verdict_alignment(),
          operator_label: String.t() | nil,
          alignment_disagreement?: boolean(),
          score_delta: float() | nil,
          confidence_calibration: calibration_grade(),
          confidence_error: float() | nil,
          evidence_analysis: %{
            total_items: non_neg_integer(),
            direction_accuracy: %{String.t() => float()},
            category_predictiveness: %{String.t() => float()},
            missed_signals: [String.t()],
            false_alarms: [String.t()]
          },
          diagnostics: [diagnostic()],
          improvement_signals: [improvement_signal()],
          reconciled_at: DateTime.t()
        }

  @type diagnostic :: %{
          code: atom(),
          severity: :info | :warning | :critical,
          message: String.t(),
          data: map()
        }

  @type improvement_signal :: %{
          category: :scoring | :evidence | :confidence | :hypothesis,
          direction: :increase_weight | :decrease_weight | :add_coverage | :recalibrate,
          target: String.t(),
          magnitude: float(),
          reason: String.t()
        }

  @doc """
  Reconciles a completed outcome against the system's recommendation.

  Requires an OutcomeRecord with `actual_outcome` and `correctness` set,
  plus the associated ScoreCard and Recommendation.

  Returns a structured reconciliation report.

  ## Examples

      iex> report = Reconciliation.reconcile(outcome, scorecard, recommendation, evidence)
      iex> report.verdict_alignment
      :aligned

  """
  @spec reconcile(OutcomeRecord.t(), ScoreCard.t() | nil, Recommendation.t() | nil, [
          EvidenceItem.t()
        ]) :: reconciliation_report()
  def reconcile(%OutcomeRecord{} = outcome, scorecard, recommendation, evidence, opts \\ []) do
    # Two independent alignments:
    #   - structural_alignment: derived from verdict ↔ actual_outcome
    #   - operator_alignment: derived from the operator-supplied :correctness label
    # When they disagree, the operator may have miscategorized OR the
    # structural mapping is wrong — either way, the disagreement itself is
    # a high-value signal we surface explicitly instead of hiding.
    structural_alignment = compute_structural_alignment(outcome, recommendation)
    operator_alignment = operator_label_to_alignment(outcome)

    # Canonical alignment: prefer structural truth, fall back to operator
    # label only when the structural comparison is indeterminate (e.g.
    # verdict or outcome is nil).
    verdict_alignment =
      case {structural_alignment, operator_alignment} do
        {:indeterminate, op} when op != :indeterminate -> op
        {struct_a, _} -> struct_a
      end

    disagreement? =
      structural_alignment != :indeterminate and
        operator_alignment != :indeterminate and
        structural_alignment != operator_alignment

    score_delta = compute_score_delta(outcome, scorecard)
    {calibration_grade, confidence_error} = compute_confidence_calibration(outcome, recommendation)
    evidence_analysis = analyze_evidence_quality(outcome, evidence)
    diagnostics = generate_diagnostics(outcome, scorecard, recommendation, verdict_alignment)

    diagnostics =
      if disagreement?,
        do: [operator_disagreement_diagnostic(structural_alignment, operator_alignment) | diagnostics],
        else: diagnostics

    improvement_signals =
      derive_improvement_signals(verdict_alignment, calibration_grade, evidence_analysis, diagnostics)

    %{
      decision_case_id: outcome.decision_case_id,
      outcome_id: outcome.id,
      trace_id: Keyword.get(opts, :trace_id),
      verdict_alignment: verdict_alignment,
      structural_alignment: structural_alignment,
      operator_label: outcome.correctness,
      alignment_disagreement?: disagreement?,
      score_delta: score_delta,
      confidence_calibration: calibration_grade,
      confidence_error: confidence_error,
      evidence_analysis: evidence_analysis,
      diagnostics: diagnostics,
      improvement_signals: improvement_signals,
      reconciled_at: DateTime.utc_now()
    }
  end

  defp operator_disagreement_diagnostic(structural, operator) do
    %{
      code: :operator_alignment_disagreement,
      severity: :warning,
      message:
        "Structural alignment (#{structural}) disagrees with operator label (#{operator}). " <>
          "Either the operator miscategorized the outcome or the verdict↔outcome mapping is wrong.",
      data: %{structural: structural, operator: operator}
    }
  end

  # Pure structural comparison: verdict vs actual_outcome. No trust in
  # operator-supplied :correctness. This is what makes the feedback loop
  # non-tautological.
  defp compute_structural_alignment(_outcome, nil), do: :indeterminate
  defp compute_structural_alignment(%{actual_outcome: nil}, _rec), do: :indeterminate
  defp compute_structural_alignment(%{actual_outcome: "pending"}, _rec), do: :indeterminate

  defp compute_structural_alignment(outcome, recommendation) do
    case compare_verdict_to_outcome(recommendation.verdict, outcome.actual_outcome) do
      :aligned -> :aligned
      :misaligned -> :misaligned
      :partially_aligned -> :partially_aligned
      _ -> :indeterminate
    end
  end

  defp operator_label_to_alignment(%{correctness: nil}), do: :indeterminate
  defp operator_label_to_alignment(%{correctness: "correct"}), do: :aligned
  defp operator_label_to_alignment(%{correctness: "partially_correct"}), do: :partially_aligned
  defp operator_label_to_alignment(%{correctness: "incorrect"}), do: :misaligned
  defp operator_label_to_alignment(%{correctness: "indeterminate"}), do: :indeterminate
  defp operator_label_to_alignment(_), do: :indeterminate

  @doc """
  Computes aggregate reconciliation statistics across multiple outcomes.

  Produces a calibration report showing system accuracy over time.

  ## Examples

      iex> stats = Reconciliation.aggregate_stats(reconciliation_reports)
      iex> stats.alignment_rate
      0.75

  """
  @spec aggregate_stats([reconciliation_report()]) :: map()
  def aggregate_stats([]), do: %{total: 0, alignment_rate: nil, avg_confidence_error: nil}

  def aggregate_stats(reports) when is_list(reports) do
    total = length(reports)

    aligned_count =
      Enum.count(reports, fn r ->
        r.verdict_alignment in [:aligned, :partially_aligned]
      end)

    misaligned_count = Enum.count(reports, &(&1.verdict_alignment == :misaligned))

    confidence_errors =
      reports
      |> Enum.map(& &1.confidence_error)
      |> Enum.reject(&is_nil/1)

    avg_confidence_error =
      if confidence_errors != [] do
        (Enum.sum(confidence_errors) / length(confidence_errors))
        |> Float.round(4)
      end

    score_deltas =
      reports
      |> Enum.map(& &1.score_delta)
      |> Enum.reject(&is_nil/1)

    avg_score_delta =
      if score_deltas != [] do
        (Enum.sum(score_deltas) / length(score_deltas))
        |> Float.round(2)
      end

    calibration_distribution =
      reports
      |> Enum.map(& &1.confidence_calibration)
      |> Enum.frequencies()

    all_improvements =
      reports
      |> Enum.flat_map(& &1.improvement_signals)
      |> Enum.group_by(& &1.category)
      |> Map.new(fn {cat, signals} -> {cat, length(signals)} end)

    %{
      total: total,
      aligned: aligned_count,
      misaligned: misaligned_count,
      indeterminate: total - aligned_count - misaligned_count,
      alignment_rate: Float.round(aligned_count / total, 4),
      avg_confidence_error: avg_confidence_error,
      avg_score_delta: avg_score_delta,
      calibration_distribution: calibration_distribution,
      improvement_frequency: all_improvements
    }
  end

  # ---------------------------------------------------------------------------
  # Verdict Alignment
  # ---------------------------------------------------------------------------

  defp compare_verdict_to_outcome(nil, _outcome), do: :indeterminate
  defp compare_verdict_to_outcome(_verdict, nil), do: :indeterminate

  defp compare_verdict_to_outcome(verdict, actual_outcome) do
    positive_verdicts = ["proceed"]
    cautious_verdicts = ["proceed_with_conditions", "caution"]
    negative_verdicts = ["halt"]

    cond do
      verdict in positive_verdicts and actual_outcome == "positive" -> :aligned
      verdict in negative_verdicts and actual_outcome == "negative" -> :aligned
      verdict in cautious_verdicts and actual_outcome == "mixed" -> :aligned
      verdict in positive_verdicts and actual_outcome == "negative" -> :misaligned
      verdict in negative_verdicts and actual_outcome == "positive" -> :misaligned
      true -> :partially_aligned
    end
  end

  # ---------------------------------------------------------------------------
  # Score Delta
  # ---------------------------------------------------------------------------

  @spec compute_score_delta(OutcomeRecord.t(), ScoreCard.t() | nil) :: float() | nil
  defp compute_score_delta(%{actual_outcome: nil}, _scorecard), do: nil
  defp compute_score_delta(_outcome, nil), do: nil

  defp compute_score_delta(outcome, scorecard) do
    # Compute the "ideal" score given the actual outcome
    ideal_score =
      case outcome.actual_outcome do
        "positive" -> 20.0
        "negative" -> 80.0
        "mixed" -> 50.0
        "pending" -> nil
        _ -> nil
      end

    if ideal_score do
      Float.round(scorecard.overall_score - ideal_score, 2)
    end
  end

  # ---------------------------------------------------------------------------
  # Confidence Calibration
  # ---------------------------------------------------------------------------

  @spec compute_confidence_calibration(OutcomeRecord.t(), Recommendation.t() | nil) ::
          {calibration_grade(), float() | nil}
  defp compute_confidence_calibration(%{correctness: nil}, _rec), do: {:insufficient_data, nil}
  defp compute_confidence_calibration(_outcome, nil), do: {:insufficient_data, nil}

  defp compute_confidence_calibration(outcome, recommendation) do
    confidence = recommendation.confidence || 0.5

    # Map correctness to an "actual accuracy" score
    actual_accuracy =
      case outcome.correctness do
        "correct" -> 1.0
        "partially_correct" -> 0.6
        "incorrect" -> 0.0
        _ -> nil
      end

    if actual_accuracy do
      error = Float.round(confidence - actual_accuracy, 4)

      grade =
        cond do
          abs(error) <= 0.15 -> :well_calibrated
          error > 0.15 -> :overconfident
          error < -0.15 -> :underconfident
          true -> :well_calibrated
        end

      {grade, error}
    else
      {:insufficient_data, nil}
    end
  end

  # ---------------------------------------------------------------------------
  # Evidence Quality Analysis
  # ---------------------------------------------------------------------------

  @spec analyze_evidence_quality(OutcomeRecord.t(), [EvidenceItem.t()]) :: map()
  defp analyze_evidence_quality(%{actual_outcome: nil}, evidence) do
    %{
      total_items: length(evidence),
      direction_accuracy: %{},
      category_predictiveness: %{},
      missed_signals: [],
      false_alarms: []
    }
  end

  defp analyze_evidence_quality(outcome, evidence) do
    total = length(evidence)
    outcome_was_negative = outcome.actual_outcome in ["negative", "mixed"]

    # Direction accuracy: how well each direction predicted the outcome
    direction_accuracy =
      evidence
      |> Enum.group_by(& &1.direction)
      |> Map.new(fn {direction, items} ->
        correct_count =
          Enum.count(items, fn _item ->
            case {direction, outcome_was_negative} do
              {"negative", true} -> true
              {"positive", false} -> true
              {"negative", false} -> false
              {"positive", true} -> false
              {"contradictory", _} -> true
              {"neutral", _} -> true
              _ -> false
            end
          end)

        accuracy = if items == [], do: 0.0, else: correct_count / length(items)
        {direction, Float.round(accuracy, 3)}
      end)

    # Category predictiveness: which categories had the most accurate evidence
    category_predictiveness =
      evidence
      |> Enum.group_by(& &1.category)
      |> Map.new(fn {cat, items} ->
        avg_reliability = Enum.reduce(items, 0.0, &(&1.reliability + &2)) / length(items)
        {cat, Float.round(avg_reliability, 3)}
      end)

    # Missed signals: categories with no negative evidence when outcome was negative
    missed_signals =
      if outcome_was_negative do
        covered_categories =
          evidence
          |> Enum.filter(&(&1.direction == "negative"))
          |> Enum.map(& &1.category)
          |> Enum.uniq()

        all_categories = ["legal", "financial", "integrity", "reputation", "technical", "relationships"]
        Enum.reject(all_categories, &(&1 in covered_categories))
      else
        []
      end

    # False alarms: negative evidence in categories where outcome was positive
    false_alarms =
      if outcome_was_negative do
        []
      else
        evidence
        |> Enum.filter(&(&1.direction == "negative"))
        |> Enum.map(& &1.category)
        |> Enum.uniq()
      end

    %{
      total_items: total,
      direction_accuracy: direction_accuracy,
      category_predictiveness: category_predictiveness,
      missed_signals: missed_signals,
      false_alarms: false_alarms
    }
  end

  # ---------------------------------------------------------------------------
  # Diagnostics
  # ---------------------------------------------------------------------------

  @spec generate_diagnostics(
          OutcomeRecord.t(),
          ScoreCard.t() | nil,
          Recommendation.t() | nil,
          verdict_alignment()
        ) :: [diagnostic()]
  defp generate_diagnostics(outcome, scorecard, recommendation, alignment) do
    []
    |> maybe_add_misalignment_diagnostic(alignment, outcome, recommendation)
    |> maybe_add_overconfidence_diagnostic(outcome, recommendation)
    |> maybe_add_low_evidence_diagnostic(scorecard)
    |> maybe_add_high_contradiction_diagnostic(scorecard)
    |> Enum.reverse()
  end

  defp maybe_add_misalignment_diagnostic(diagnostics, :misaligned, outcome, recommendation) do
    [
      %{
        code: :verdict_misaligned,
        severity: :critical,
        message:
          "Recommendation '#{recommendation && recommendation.verdict}' was incorrect. " <>
            "Actual outcome: #{outcome.actual_outcome}. Decision taken: #{outcome.decision_taken}.",
        data: %{
          recommended_verdict: recommendation && recommendation.verdict,
          actual_outcome: outcome.actual_outcome,
          decision_taken: outcome.decision_taken
        }
      }
      | diagnostics
    ]
  end

  defp maybe_add_misalignment_diagnostic(diagnostics, _alignment, _outcome, _rec), do: diagnostics

  defp maybe_add_overconfidence_diagnostic(diagnostics, outcome, recommendation) do
    confidence = (recommendation && recommendation.confidence) || 0.5

    if outcome.correctness == "incorrect" and confidence > 0.7 do
      [
        %{
          code: :high_confidence_failure,
          severity: :critical,
          message:
            "System was #{Float.round(confidence * 100, 1)}% confident but incorrect. " <>
              "Indicates systematic calibration issue.",
          data: %{confidence: confidence, correctness: outcome.correctness}
        }
        | diagnostics
      ]
    else
      diagnostics
    end
  end

  defp maybe_add_low_evidence_diagnostic(diagnostics, nil), do: diagnostics

  defp maybe_add_low_evidence_diagnostic(diagnostics, scorecard) do
    coverage = scorecard.evidence_coverage || 0.0

    if coverage < 0.4 do
      [
        %{
          code: :low_evidence_coverage,
          severity: :warning,
          message:
            "Evidence coverage was only #{Float.round(coverage * 100, 1)}%. " <>
              "Decision made with significant information gaps.",
          data: %{
            coverage: coverage,
            missing: scorecard.missing_evidence || []
          }
        }
        | diagnostics
      ]
    else
      diagnostics
    end
  end

  defp maybe_add_high_contradiction_diagnostic(diagnostics, nil), do: diagnostics

  defp maybe_add_high_contradiction_diagnostic(diagnostics, scorecard) do
    contradiction_index = scorecard.contradiction_index || 0.0

    if contradiction_index > 0.3 do
      [
        %{
          code: :high_contradiction,
          severity: :warning,
          message:
            "Contradiction index was #{Float.round(contradiction_index * 100, 1)}%. " <>
              "Evidence was significantly conflicting.",
          data: %{
            contradiction_index: contradiction_index,
            contradictions: scorecard.contradictions || []
          }
        }
        | diagnostics
      ]
    else
      diagnostics
    end
  end

  # ---------------------------------------------------------------------------
  # Improvement Signals
  # ---------------------------------------------------------------------------

  @spec derive_improvement_signals(verdict_alignment(), calibration_grade(), map(), [
          diagnostic()
        ]) :: [improvement_signal()]
  defp derive_improvement_signals(alignment, calibration, evidence_analysis, diagnostics) do
    []
    |> add_alignment_signals(alignment)
    |> add_calibration_signals(calibration)
    |> add_evidence_signals(evidence_analysis)
    |> add_diagnostic_signals(diagnostics)
  end

  defp add_alignment_signals(signals, :misaligned) do
    [
      %{
        category: :scoring,
        direction: :recalibrate,
        target: "overall_scoring_weights",
        magnitude: 0.3,
        reason: "Verdict was misaligned with actual outcome"
      }
      | signals
    ]
  end

  defp add_alignment_signals(signals, _), do: signals

  defp add_calibration_signals(signals, :overconfident) do
    [
      %{
        category: :confidence,
        direction: :decrease_weight,
        target: "confidence_baseline",
        magnitude: 0.1,
        reason: "System was consistently overconfident"
      }
      | signals
    ]
  end

  defp add_calibration_signals(signals, :underconfident) do
    [
      %{
        category: :confidence,
        direction: :increase_weight,
        target: "confidence_baseline",
        magnitude: 0.1,
        reason: "System was consistently underconfident"
      }
      | signals
    ]
  end

  defp add_calibration_signals(signals, _), do: signals

  defp add_evidence_signals(signals, %{missed_signals: missed}) when missed != [] do
    Enum.reduce(missed, signals, fn category, acc ->
      [
        %{
          category: :evidence,
          direction: :add_coverage,
          target: category,
          magnitude: 0.5,
          reason: "Category '#{category}' had no negative evidence but outcome was negative"
        }
        | acc
      ]
    end)
  end

  defp add_evidence_signals(signals, _), do: signals

  defp add_diagnostic_signals(signals, diagnostics) do
    high_confidence_failures =
      Enum.filter(diagnostics, &(&1.code == :high_confidence_failure))

    if high_confidence_failures == [] do
      signals
    else
      [
        %{
          category: :hypothesis,
          direction: :recalibrate,
          target: "hypothesis_prior_confidence",
          magnitude: 0.2,
          reason: "High-confidence decisions failed; hypothesis priors may be biased"
        }
        | signals
      ]
    end
  end
end
