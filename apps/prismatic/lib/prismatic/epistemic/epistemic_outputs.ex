defmodule Prismatic.Epistemic.EpistemicOutputs do
  @moduledoc """
  EPISTEMIC OUTPUTS - PHASE 6 ALPINE TASK GRAPH
  ==============================================

  Transform from "cool graphs" to decision-ready information.

  ## Core Principle

  Raw epistemic data is useless. Outputs must be:
  1. Human-readable
  2. Actionable
  3. Self-aware of limitations
  4. Provide clear next steps

  ## Output Types

  1. **Risk Maps** - Visual risk representation
  2. **Consistency Scores** - Data coherence metrics
  3. **Phase Shift Reports** - Temporal change analysis
  4. **Cleanup Suggestions** - Explain/Unify/Ignore options

  ## Usage

      alias Prismatic.Epistemic.EpistemicOutputs

      # Generate full epistemic report
      {:ok, report} = EpistemicOutputs.generate_report(hypotheses, analysis)

      # Get risk map
      risk_map = EpistemicOutputs.risk_map(hypotheses)

      # Get consistency analysis
      consistency = EpistemicOutputs.consistency_score(evidence_graph)

      # Get cleanup suggestions
      suggestions = EpistemicOutputs.cleanup_suggestions(hypotheses)
  """

  require Logger

  alias Prismatic.Epistemic.{FalsePositiveDetector, Hypothesis, ObserverModels}

  # ============================================================================
  # EPISTEMIC REPORT
  # ============================================================================

  defmodule Report do
    @moduledoc "Complete epistemic report structure."

    @enforce_keys [:id, :generated_at, :summary]
    defstruct [
      :id,
      :title,
      :summary,
      :executive_summary,
      :risk_map,
      :consistency_analysis,
      :hypothesis_summary,
      :why_might_be_wrong,
      :recommendations,
      :cleanup_suggestions,
      :phase_shifts,
      :observer_perspectives,
      :confidence_assessment,
      :metadata,
      :generated_at
    ]

    @type t :: %__MODULE__{}
  end

  # ============================================================================
  # REPORT GENERATION
  # ============================================================================

  @doc """
  Generates a comprehensive epistemic report.

  This is the main output function that transforms raw epistemic data
  into actionable human-readable information.
  """
  @spec generate_report([Hypothesis.t()], keyword()) :: {:ok, Report.t()}
  def generate_report(hypotheses, opts \\ []) when is_list(hypotheses) do
    title = Keyword.get(opts, :title, "Epistemic Analysis Report")
    include_details = Keyword.get(opts, :include_details, true)

    # Generate all components
    risk_map = risk_map(hypotheses)
    consistency = consistency_score(hypotheses)
    hypothesis_summary = summarize_hypotheses(hypotheses)
    why_wrong = aggregate_why_wrong(hypotheses)
    recommendations = generate_recommendations(hypotheses, risk_map, consistency)
    cleanup = cleanup_suggestions(hypotheses)
    phase_shifts = detect_phase_shifts(hypotheses)
    observer_perspectives = multi_observer_summary(hypotheses)
    confidence = confidence_assessment(hypotheses)

    # Generate executive summary
    hypothesis_count = Enum.count(hypotheses)

    executive =
      generate_executive_summary(
        risk_map,
        consistency,
        confidence,
        hypothesis_count
      )

    report = %Report{
      id: generate_id("report"),
      title: title,
      summary: executive.one_line,
      executive_summary: executive,
      risk_map: risk_map,
      consistency_analysis: consistency,
      hypothesis_summary: if(include_details, do: hypothesis_summary, else: nil),
      why_might_be_wrong: why_wrong,
      recommendations: recommendations,
      cleanup_suggestions: cleanup,
      phase_shifts: phase_shifts,
      observer_perspectives: observer_perspectives,
      confidence_assessment: confidence,
      metadata: %{
        hypothesis_count: hypothesis_count,
        generated_by: "Prismatic.Epistemic.EpistemicOutputs",
        version: "1.0.0"
      },
      generated_at: DateTime.utc_now()
    }

    {:ok, report}
  end

  # ============================================================================
  # RISK MAP
  # ============================================================================

  @doc """
  Generates a risk map showing risk levels across hypotheses.

  Returns a structure suitable for visualization.
  """
  @spec risk_map([Hypothesis.t()]) :: map()
  def risk_map(hypotheses) when is_list(hypotheses) do
    # Analyze each hypothesis for false positive risk
    analyses =
      Enum.map(hypotheses, fn h ->
        {:ok, analysis} = FalsePositiveDetector.analyze(h)
        {h, analysis}
      end)

    # Group by risk level
    by_level =
      analyses
      |> Enum.group_by(fn {_, a} -> a.risk_level end)
      |> Enum.map(fn {level, items} ->
        {level,
         %{
           count: Enum.count(items),
           hypotheses:
             Enum.map(items, fn {h, a} ->
               %{
                 id: h.id,
                 claim: truncate(h.claim, 80),
                 risk_score: a.risk_score,
                 top_concern: List.first(a.why_might_be_wrong)
               }
             end)
         }}
      end)
      |> Map.new()

    # Calculate aggregate metrics
    total = Enum.count(hypotheses)

    high_risk =
      Enum.count(Map.get(by_level, :high, %{hypotheses: []}).hypotheses) +
        Enum.count(Map.get(by_level, :critical, %{hypotheses: []}).hypotheses)

    %{
      total_hypotheses: total,
      high_risk_count: high_risk,
      high_risk_percentage: if(total > 0, do: Float.round(high_risk / total * 100, 1), else: 0),
      by_level: by_level,
      overall_risk: calculate_overall_risk(analyses),
      visualization_data: generate_risk_visualization_data(analyses)
    }
  end

  defp calculate_overall_risk(analyses) do
    case analyses do
      [] ->
        :unknown

      [_ | _] ->
        scores = Enum.map(analyses, fn {_, a} -> a.risk_score end)
        count = Enum.count(scores)
        avg = Enum.sum(scores) / count

        cond do
          avg >= 0.6 -> :high
          avg >= 0.4 -> :medium
          avg >= 0.2 -> :low
          true -> :minimal
        end
    end
  end

  defp generate_risk_visualization_data(analyses) do
    # Data formatted for chart visualization
    analyses
    |> Enum.map(fn {h, a} ->
      %{
        x: a.risk_score,
        y: h.current_confidence,
        label: truncate(h.claim, 30),
        risk_level: a.risk_level,
        observer: h.observer_model
      }
    end)
  end

  # ============================================================================
  # CONSISTENCY SCORE
  # ============================================================================

  @doc """
  Calculates data consistency/coherence metrics.

  Measures how well evidence agrees with itself and across sources.
  """
  @spec consistency_score([Hypothesis.t()]) :: map()
  def consistency_score(hypotheses) when is_list(hypotheses) do
    case hypotheses do
      [] ->
        %{status: :no_data, score: nil}

      [_ | _] ->
        # Calculate internal consistency
        internal = calculate_internal_consistency(hypotheses)

        # Calculate cross-hypothesis consistency
        cross = calculate_cross_hypothesis_consistency(hypotheses)

        # Calculate temporal consistency
        temporal = calculate_temporal_consistency(hypotheses)

        # Combined score
        combined = (internal.score + cross.score + temporal.score) / 3

        %{
          status: :complete,
          overall_score: Float.round(combined, 3),
          overall_assessment: score_to_assessment(combined),
          internal_consistency: internal,
          cross_hypothesis_consistency: cross,
          temporal_consistency: temporal,
          issues: identify_consistency_issues(internal, cross, temporal)
        }
    end
  end

  defp calculate_internal_consistency(hypotheses) do
    # Check if supporting and contradicting evidence ratios are reasonable
    ratios =
      Enum.map(hypotheses, fn h ->
        supporting = Enum.count(h.supporting_evidence || [])
        contradicting = Enum.count(h.contradicting_evidence || [])
        total = supporting + contradicting

        if total > 0 do
          # Extreme ratios indicate potential issues
          ratio = supporting / total
          # Expect ~70% supporting
          1 - abs(ratio - 0.7)
        else
          0.5
        end
      end)

    ratio_count = Enum.count(ratios)
    score = if ratio_count > 0, do: Enum.sum(ratios) / ratio_count, else: 0.5

    %{
      score: Float.round(score, 3),
      assessment: score_to_assessment(score),
      details: "Evidence ratio analysis across #{Enum.count(hypotheses)} hypotheses"
    }
  end

  defp calculate_cross_hypothesis_consistency(hypotheses) do
    if Enum.count(hypotheses) < 2 do
      %{score: 1.0, assessment: :not_applicable, details: "Need 2+ hypotheses for cross-analysis"}
    else
      # Check if related hypotheses have consistent confidence levels
      confidence_variance =
        hypotheses
        |> Enum.map(& &1.current_confidence)
        |> variance()

      # Lower variance = more consistent
      score = 1 - min(1.0, confidence_variance * 2)

      %{
        score: Float.round(score, 3),
        assessment: score_to_assessment(score),
        confidence_variance: Float.round(confidence_variance, 3),
        details: "Cross-hypothesis confidence analysis"
      }
    end
  end

  defp calculate_temporal_consistency(hypotheses) do
    if Enum.count(hypotheses) < 2 do
      %{
        score: 1.0,
        assessment: :not_applicable,
        details: "Need 2+ hypotheses for temporal analysis"
      }
    else
      # Check if confidence has been stable over time
      # Using confidence history if available
      histories =
        hypotheses
        |> Enum.filter(&(&1.confidence_history != nil))
        |> Enum.flat_map(& &1.confidence_history)

      history_count = Enum.count(histories)

      if history_count < 3 do
        %{
          score: 0.8,
          assessment: :limited_data,
          details: "Insufficient history for temporal analysis"
        }
      else
        # Calculate stability from history
        confidences = Enum.map(histories, &Map.get(&1, :confidence, 0.5))
        stability = 1 - min(1.0, variance(confidences) * 3)

        %{
          score: Float.round(stability, 3),
          assessment: score_to_assessment(stability),
          data_points: history_count,
          details: "Confidence stability over time"
        }
      end
    end
  end

  defp score_to_assessment(score) when score >= 0.8, do: :excellent
  defp score_to_assessment(score) when score >= 0.6, do: :good
  defp score_to_assessment(score) when score >= 0.4, do: :moderate
  defp score_to_assessment(score) when score >= 0.2, do: :poor
  defp score_to_assessment(_), do: :very_poor

  defp identify_consistency_issues(internal, cross, temporal) do
    issues = []

    issues =
      if internal.score < 0.5 do
        [
          %{type: :internal, message: "Internal evidence consistency is poor", severity: :high}
          | issues
        ]
      else
        issues
      end

    issues =
      if cross.score < 0.5 do
        [
          %{
            type: :cross_hypothesis,
            message: "Hypotheses show inconsistent conclusions",
            severity: :medium
          }
          | issues
        ]
      else
        issues
      end

    issues =
      if temporal.score < 0.5 do
        [
          %{type: :temporal, message: "Confidence has been unstable over time", severity: :medium}
          | issues
        ]
      else
        issues
      end

    Enum.reverse(issues)
  end

  # ============================================================================
  # PHASE SHIFT REPORTS
  # ============================================================================

  @doc """
  Detects phase shifts - significant changes in hypothesis status or confidence.
  """
  @spec detect_phase_shifts([Hypothesis.t()]) :: [map()]
  def detect_phase_shifts(hypotheses) when is_list(hypotheses) do
    hypotheses
    |> Enum.filter(&(&1.confidence_history != nil && Enum.count(&1.confidence_history) > 1))
    |> Enum.flat_map(&detect_shifts_in_history/1)
    |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
  end

  defp detect_shifts_in_history(hypothesis) do
    history = hypothesis.confidence_history || []

    history
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.filter(fn [newer, older] ->
      delta = abs(newer.confidence - older.confidence)
      # Significant change threshold
      delta > 0.15
    end)
    |> Enum.map(fn [newer, older] ->
      delta = newer.confidence - older.confidence
      direction = if delta > 0, do: :increase, else: :decrease

      %{
        hypothesis_id: hypothesis.id,
        claim: truncate(hypothesis.claim, 60),
        timestamp: newer.timestamp,
        from_confidence: Float.round(older.confidence, 3),
        to_confidence: Float.round(newer.confidence, 3),
        delta: Float.round(delta, 3),
        direction: direction,
        reason: newer.reason,
        significance: significance_level(abs(delta))
      }
    end)
  end

  defp significance_level(delta) when delta >= 0.3, do: :major
  defp significance_level(delta) when delta >= 0.2, do: :moderate
  defp significance_level(_), do: :minor

  # ============================================================================
  # CLEANUP SUGGESTIONS
  # ============================================================================

  @doc """
  Generates cleanup suggestions: explain, unify, or ignore.

  Helps users deal with messy epistemic data.
  """
  @spec cleanup_suggestions([Hypothesis.t()]) :: [map()]
  def cleanup_suggestions(hypotheses) when is_list(hypotheses) do
    suggestions = []

    # Find hypotheses that need explanation (low confidence + contradictions)
    need_explain =
      hypotheses
      |> Enum.filter(fn h ->
        h.current_confidence < 0.5 and
          (h.contradicting_evidence || []) != []
      end)

    suggestions =
      if need_explain != [] do
        explain_suggestions =
          Enum.map(need_explain, fn h ->
            %{
              action: :explain,
              hypothesis_id: h.id,
              claim: truncate(h.claim, 60),
              reason:
                "Low confidence (#{format_percent(h.current_confidence)}) with contradicting evidence",
              recommendation: "Investigate contradictions and document explanation"
            }
          end)

        suggestions ++ explain_suggestions
      else
        suggestions
      end

    # Find hypotheses that could be unified (similar claims, different observers)
    groups =
      hypotheses
      |> Enum.group_by(&String.downcase(String.slice(&1.claim, 0, 50)))
      |> Enum.filter(fn {_, group} -> Enum.count(group) > 1 end)

    suggestions =
      if groups != [] do
        unify_suggestions =
          Enum.map(groups, fn {_, group} ->
            group_count = Enum.count(group)

            %{
              action: :unify,
              hypothesis_ids: Enum.map(group, & &1.id),
              claim_pattern: truncate(List.first(group).claim, 60),
              count: group_count,
              reason: "#{group_count} similar hypotheses from different perspectives",
              recommendation:
                "Consider consolidating into single hypothesis with multi-observer analysis"
            }
          end)

        suggestions ++ unify_suggestions
      else
        suggestions
      end

    # Find hypotheses that could be ignored (decayed, very low confidence)
    ignore_candidates =
      hypotheses
      |> Enum.filter(fn h ->
        h.status in [:decayed, :refuted] or h.current_confidence < 0.2
      end)

    suggestions =
      if ignore_candidates != [] do
        ignore_suggestions =
          Enum.map(ignore_candidates, fn h ->
            %{
              action: :ignore,
              hypothesis_id: h.id,
              claim: truncate(h.claim, 60),
              reason:
                "#{h.status} status with #{format_percent(h.current_confidence)} confidence",
              recommendation: "Archive or remove to reduce noise"
            }
          end)

        suggestions ++ ignore_suggestions
      else
        suggestions
      end

    suggestions
  end

  # ============================================================================
  # MULTI-OBSERVER SUMMARY
  # ============================================================================

  defp multi_observer_summary(hypotheses) do
    observer_types = ObserverModels.list_standard_observers()

    Enum.map(observer_types, fn observer ->
      observer_hypotheses = Enum.filter(hypotheses, &(&1.observer_model == observer))

      if observer_hypotheses != [] do
        hypothesis_count = Enum.count(observer_hypotheses)

        avg_confidence =
          observer_hypotheses
          |> Enum.map(& &1.current_confidence)
          |> Enum.sum()
          |> Kernel./(hypothesis_count)

        %{
          observer: observer,
          hypothesis_count: hypothesis_count,
          average_confidence: Float.round(avg_confidence, 3),
          high_confidence_count: Enum.count(observer_hypotheses, &(&1.current_confidence >= 0.7)),
          low_confidence_count: Enum.count(observer_hypotheses, &(&1.current_confidence < 0.4))
        }
      else
        %{
          observer: observer,
          hypothesis_count: 0,
          average_confidence: nil,
          high_confidence_count: 0,
          low_confidence_count: 0
        }
      end
    end)
  end

  # ============================================================================
  # CONFIDENCE ASSESSMENT
  # ============================================================================

  defp confidence_assessment(hypotheses) do
    case hypotheses do
      [] ->
        %{status: :no_data}

      [_ | _] ->
        confidences = Enum.map(hypotheses, & &1.current_confidence)
        confidence_count = Enum.count(confidences)

        %{
          status: :complete,
          average: Float.round(Enum.sum(confidences) / confidence_count, 3),
          median: Float.round(median(confidences), 3),
          min: Float.round(Enum.min(confidences), 3),
          max: Float.round(Enum.max(confidences), 3),
          high_confidence_ratio: Enum.count(confidences, &(&1 >= 0.7)) / confidence_count,
          assessment: overall_confidence_assessment(confidences)
        }
    end
  end

  defp overall_confidence_assessment(confidences) do
    count = Enum.count(confidences)
    avg = Enum.sum(confidences) / count

    cond do
      avg >= 0.7 -> "High overall confidence - conclusions are relatively reliable"
      avg >= 0.5 -> "Moderate confidence - conclusions should be treated with caution"
      avg >= 0.3 -> "Low confidence - significant uncertainty exists"
      true -> "Very low confidence - conclusions are highly uncertain"
    end
  end

  # ============================================================================
  # EXECUTIVE SUMMARY
  # ============================================================================

  defp generate_executive_summary(risk_map, consistency, confidence, hypothesis_count) do
    # One-line summary
    risk_level = risk_map.overall_risk
    consistency_level = consistency.overall_assessment

    one_line =
      case {risk_level, consistency_level} do
        {:minimal, :excellent} -> "Analysis shows reliable conclusions with minimal risk"
        {:minimal, _} -> "Low risk but some consistency concerns"
        {:low, :excellent} -> "Generally reliable with low false positive risk"
        {:low, _} -> "Moderate reliability - review consistency issues"
        {:medium, _} -> "Caution advised - significant uncertainty exists"
        {:high, _} -> "HIGH RISK - conclusions are unreliable"
        _ -> "Analysis completed - review details below"
      end

    %{
      one_line: one_line,
      hypothesis_count: hypothesis_count,
      overall_risk: risk_level,
      high_risk_percentage: risk_map.high_risk_percentage,
      consistency_score: consistency.overall_score,
      average_confidence: confidence.average,
      key_points: [
        "#{hypothesis_count} hypotheses analyzed",
        "#{risk_map.high_risk_count} high-risk conclusions identified",
        "Consistency score: #{Float.round((consistency.overall_score || 0) * 100, 1)}%",
        "Average confidence: #{format_percent(confidence.average || 0)}"
      ],
      # Note: risk_level can be :high, :medium, :low, :minimal, or :unknown (no :critical level)
      action_required:
        if(risk_level == :high or consistency.overall_score < 0.5, do: true, else: false)
    }
  end

  # ============================================================================
  # HELPER SUMMARIES
  # ============================================================================

  defp summarize_hypotheses(hypotheses) do
    Enum.map(hypotheses, fn h ->
      %{
        id: h.id,
        claim: h.claim,
        observer: h.observer_model,
        confidence: Float.round(h.current_confidence, 3),
        confidence_range: h.confidence_range,
        status: h.status,
        supporting_count: Enum.count(h.supporting_evidence || []),
        contradicting_count: Enum.count(h.contradicting_evidence || []),
        created_at: h.created_at
      }
    end)
  end

  defp aggregate_why_wrong(hypotheses) do
    hypotheses
    |> Enum.flat_map(fn h ->
      {:ok, analysis} = FalsePositiveDetector.analyze(h)
      analysis.why_might_be_wrong || []
    end)
    |> Enum.frequencies()
    |> Enum.sort_by(fn {_, count} -> -count end)
    |> Enum.take(10)
    |> Enum.map(fn {reason, count} -> %{reason: reason, occurrences: count} end)
  end

  defp generate_recommendations(hypotheses, risk_map, consistency) do
    recs = []

    recs =
      if risk_map.high_risk_percentage > 30 do
        [
          "CRITICAL: Over 30% of conclusions are high-risk. Consider additional evidence gathering."
          | recs
        ]
      else
        recs
      end

    recs =
      if consistency.overall_score && consistency.overall_score < 0.5 do
        [
          "Data consistency is poor. Investigate and resolve contradictions before drawing conclusions."
          | recs
        ]
      else
        recs
      end

    recs =
      if Enum.count(hypotheses) < 5 do
        ["Limited hypothesis count. Results may not be representative." | recs]
      else
        recs
      end

    recs = [
      "Always review 'why this might be wrong' section before acting on conclusions." | recs
    ]

    recs = ["Consider multiple observer perspectives before making decisions." | recs]

    Enum.reverse(recs)
  end

  # ============================================================================
  # HELPERS
  # ============================================================================

  defp generate_id(prefix) do
    "#{prefix}_#{System.system_time(:nanosecond)}_#{:rand.uniform(999_999)}"
  end

  defp truncate(text, max_length) when is_binary(text) do
    if String.length(text) > max_length do
      String.slice(text, 0, max_length) <> "..."
    else
      text
    end
  end

  defp truncate(nil, _), do: ""

  defp format_percent(nil), do: "N/A"

  defp format_percent(value) when is_float(value) do
    "#{Float.round(value * 100, 1)}%"
  end

  defp variance(values) do
    count = Enum.count(values)

    if count < 2 do
      0.0
    else
      mean = Enum.sum(values) / count
      squared_diffs = Enum.map(values, fn v -> :math.pow(v - mean, 2) end)
      Enum.sum(squared_diffs) / count
    end
  end

  defp median([]), do: 0.0

  defp median(values) do
    sorted = Enum.sort(values)
    len = Enum.count(sorted)
    mid = div(len, 2)

    if rem(len, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2
    else
      Enum.at(sorted, mid)
    end
  end

  # ============================================================================
  # EXPORT FORMATS
  # ============================================================================

  @doc """
  Exports report to Markdown format.
  """
  @spec to_markdown(Report.t()) :: String.t()
  def to_markdown(%Report{} = report) do
    """
    # #{report.title}

    **Generated**: #{DateTime.to_iso8601(report.generated_at)}
    **Report ID**: #{report.id}

    ## Executive Summary

    #{report.summary}

    ### Key Metrics

    - **Hypotheses Analyzed**: #{report.metadata.hypothesis_count}
    - **High Risk**: #{report.risk_map.high_risk_percentage}%
    - **Consistency Score**: #{Float.round((report.consistency_analysis.overall_score || 0) * 100, 1)}%
    - **Average Confidence**: #{format_percent(report.confidence_assessment.average)}

    ## Risk Assessment

    **Overall Risk Level**: #{report.risk_map.overall_risk |> to_string() |> String.upcase()}

    ### Risk Distribution

    #{format_risk_distribution(report.risk_map.by_level)}

    ## Why These Conclusions Might Be Wrong

    #{format_why_wrong(report.why_might_be_wrong)}

    ## Recommendations

    #{format_list(report.recommendations)}

    ## Cleanup Suggestions

    #{format_cleanup(report.cleanup_suggestions)}

    ---

    *This report was generated by Prismatic Epistemic Engine v1.0.0*
    *All conclusions are hypotheses, not verified facts.*
    """
  end

  defp format_risk_distribution(nil), do: "No risk data available."

  defp format_risk_distribution(by_level) do
    by_level
    |> Enum.map(fn {level, data} ->
      "- **#{level |> to_string() |> String.capitalize()}**: #{data.count} hypotheses"
    end)
    |> Enum.join("\n")
  end

  defp format_why_wrong(nil), do: "No concerns identified."
  defp format_why_wrong([]), do: "No concerns identified."

  defp format_why_wrong(items) do
    items
    |> Enum.map(fn item -> "- #{item.reason} (#{item.occurrences}x)" end)
    |> Enum.join("\n")
  end

  defp format_list(nil), do: "None."
  defp format_list([]), do: "None."

  defp format_list(items) do
    items
    |> Enum.map(&("- " <> &1))
    |> Enum.join("\n")
  end

  defp format_cleanup(nil), do: "No cleanup needed."
  defp format_cleanup([]), do: "No cleanup needed."

  defp format_cleanup(suggestions) do
    suggestions
    |> Enum.map(fn s ->
      "- **#{s.action |> to_string() |> String.upcase()}**: #{s.recommendation}"
    end)
    |> Enum.join("\n")
  end
end
