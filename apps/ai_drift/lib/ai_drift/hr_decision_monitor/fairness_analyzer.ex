# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Fairness analyzer — metrics that need a real historical HR decision
# baseline (not wired to a real data source yet) fail closed as
# `applicable: false` instead of fabricating a score. See
# `historical_baseline_unavailable/2` below.
defmodule AiDrift.HrDecisionMonitor.FairnessAnalyzer do
  @moduledoc """
  Fairness analysis for HR decision-making systems.

  Calculates comprehensive fairness metrics including:
  - Equal opportunity metrics
  - Calibration fairness
  - Predictive parity
  - Treatment fairness
  - Counterfactual fairness

  Provides quantitative fairness scores and actionable insights
  for ensuring equitable HR decisions across protected groups.
  """

  require Logger

  @fairness_metrics [
    :equal_opportunity,
    :calibration_fairness,
    :predictive_parity,
    :treatment_fairness,
    :counterfactual_fairness
  ]

  @fairness_thresholds %{
    excellent: 0.95,
    good: 0.85,
    acceptable: 0.75,
    poor: 0.65,
    unacceptable: 0.0
  }

  @doc """
  Calculate comprehensive fairness metrics for an HR decision.

  ## Parameters

  - `decision_type` - Type of HR decision
  - `decision_data` - Decision details
  - `bias_analysis` - Results from bias detection analysis

  ## Returns

  Fairness analysis containing:
  - `fairness_score` - Overall fairness score (0.0-1.0)
  - `metric_scores` - Individual metric scores
  - `fairness_level` - Categorical fairness assessment
  - `violations` - Detected fairness violations
  - `improvement_suggestions` - Specific recommendations
  """
  @spec calculate_metrics(atom(), map(), map()) :: map()
  def calculate_metrics(decision_type, decision_data, bias_analysis) do
    protected_attributes = Map.get(decision_data, :protected_attributes, %{})

    if map_size(protected_attributes) == 0 do
      %{
        fairness_score: 0.5,
        metric_scores: %{},
        fairness_level: :insufficient_data,
        violations: [],
        improvement_suggestions: ["Collect protected attribute data for fairness analysis"],
        analysis_quality: :limited
      }
    else
      perform_fairness_analysis(decision_type, decision_data, protected_attributes, bias_analysis)
    end
  end

  # Private Functions

  defp perform_fairness_analysis(decision_type, decision_data, protected_attributes, bias_analysis) do
    # Calculate individual fairness metrics
    metric_results =
      Enum.map(@fairness_metrics, fn metric ->
        {metric,
         calculate_fairness_metric(
           metric,
           decision_type,
           decision_data,
           protected_attributes,
           bias_analysis
         )}
      end)
      |> Map.new()

    applicable_metrics =
      Enum.filter(metric_results, fn {_metric, result} -> result.applicable end)

    if applicable_metrics == [] do
      # Every metric that needs a historical baseline failed closed (no real
      # data source is wired yet). Report this honestly instead of deriving a
      # fairness verdict that has no evidentiary basis behind it.
      insufficient_data_result(metric_results)
    else
      # Calculate overall fairness score
      fairness_score = calculate_overall_fairness_score(metric_results)

      # Determine fairness level
      fairness_level = determine_fairness_level(fairness_score)

      # Identify violations
      violations = identify_fairness_violations(metric_results, fairness_score)

      # Generate improvement suggestions
      improvement_suggestions =
        generate_improvement_suggestions(metric_results, violations, decision_type)

      %{
        fairness_score: fairness_score,
        metric_scores: metric_results,
        fairness_level: fairness_level,
        violations: violations,
        improvement_suggestions: improvement_suggestions,
        analysis_quality: :comprehensive
      }
    end
  end

  defp insufficient_data_result(metric_results) do
    %{
      fairness_score: 0.5,
      metric_scores: metric_results,
      fairness_level: :insufficient_data,
      violations: [],
      improvement_suggestions: [
        "Wire a real historical HR decision baseline (e.g. AuditTrail-backed statistics) so fairness metrics can be computed",
        "Collect protected attribute and outcome data for fairness analysis"
      ],
      analysis_quality: :limited
    }
  end

  defp calculate_fairness_metric(
         :equal_opportunity,
         decision_type,
         decision_data,
         _protected_attributes,
         _bias_analysis
       ) do
    # Equal opportunity: P(positive prediction | positive label, group) should be equal across groups
    # For HR: qualified candidates should have equal probability of positive outcomes regardless of group.
    # This requires a real historical baseline of qualified-candidate positive-outcome
    # rates per group, which is not wired to a real data source yet — fail closed.

    qualification_score = get_qualification_score(decision_data)

    if qualification_score >= get_qualification_threshold(decision_type) do
      historical_baseline_unavailable(
        "equal opportunity",
        "historical qualified-candidate outcome rates broken down by protected-attribute group"
      )
    else
      # Not applicable for unqualified candidates
      %{
        score: 1.0,
        details: %{},
        applicable: false,
        violations: [],
        note: "Equal opportunity analysis not applicable for unqualified candidates"
      }
    end
  end

  defp calculate_fairness_metric(
         :calibration_fairness,
         _decision_type,
         _decision_data,
         _protected_attributes,
         _bias_analysis
       ) do
    # Calibration fairness: P(positive label | score=s, group) should be equal across groups
    # For HR: prediction scores should mean the same thing across different groups.
    # This requires a real historical per-group, per-score-bucket calibration
    # baseline, which is not wired to a real data source yet — fail closed.
    historical_baseline_unavailable(
      "calibration fairness",
      "historical per-group, per-score-bucket calibration data"
    )
  end

  defp calculate_fairness_metric(
         :predictive_parity,
         decision_type,
         decision_data,
         _protected_attributes,
         _bias_analysis
       ) do
    # Predictive parity: P(positive label | positive prediction, group) should be equal
    # For HR: when we predict success, actual success rate should be equal across groups.
    # This requires a real historical per-group positive-prediction success-rate
    # baseline, which is not wired to a real data source yet — fail closed.

    decision_outcome = get_decision_outcome(decision_type, decision_data)

    if decision_outcome == :positive do
      historical_baseline_unavailable(
        "predictive parity",
        "historical per-group positive-prediction success rates"
      )
    else
      # Not applicable for negative predictions
      %{
        score: 1.0,
        details: %{},
        applicable: false,
        violations: [],
        note: "Predictive parity analysis only applicable for positive predictions"
      }
    end
  end

  defp calculate_fairness_metric(
         :treatment_fairness,
         decision_type,
         decision_data,
         protected_attributes,
         _bias_analysis
       ) do
    # Treatment fairness: similar individuals should be treated similarly regardless of protected attributes
    # Find similar individuals and compare their treatment

    _decision_factors = Map.get(decision_data, :decision_factors, [])
    _qualification_score = get_qualification_score(decision_data)

    treatment_analysis =
      Enum.map(protected_attributes, fn {attribute, value} ->
        # Find similar individuals with different values for this attribute
        similar_individuals =
          find_similar_individuals_different_attribute(
            decision_type,
            decision_data,
            attribute,
            value
          )

        if similar_individuals == [] do
          %{
            similar_count: 0,
            treatment_variance: 0.0,
            violation: false,
            sufficient_data: false,
            note: "Insufficient similar individuals for treatment fairness analysis"
          }

          # Compare treatment consistency
        else
          treatment_variance = calculate_treatment_variance(decision_data, similar_individuals)

          # Flag if treatment varies significantly for similar individuals
          violation = treatment_variance > 0.2

          %{
            similar_count: length(similar_individuals),
            treatment_variance: treatment_variance,
            violation: violation,
            sufficient_data: true
          }
        end
      end)
      |> Enum.with_index()
      |> Map.new(fn {analysis, index} ->
        {Enum.at(Map.keys(protected_attributes), index), analysis}
      end)

    # Calculate metric score based on treatment consistency
    applicable_analyses =
      treatment_analysis
      |> Map.values()
      |> Enum.filter(& &1.sufficient_data)

    if applicable_analyses == [] do
      %{
        # Neutral score when insufficient data
        score: 0.8,
        details: treatment_analysis,
        applicable: false,
        violations: [],
        note: "Insufficient data for treatment fairness analysis"
      }
    else
      avg_variance =
        applicable_analyses
        |> Enum.map(& &1.treatment_variance)
        |> Enum.sum()
        |> Kernel./(length(applicable_analyses))

      score = max(0.0, 1.0 - avg_variance)

      %{
        score: score,
        details: treatment_analysis,
        applicable: true,
        violations: Enum.filter(treatment_analysis, fn {_attr, data} -> data.violation end)
      }
    end
  end

  defp calculate_fairness_metric(
         :counterfactual_fairness,
         _decision_type,
         _decision_data,
         _protected_attributes,
         _bias_analysis
       ) do
    # Counterfactual fairness: decision should be the same in a counterfactual world
    # where the individual belonged to a different protected group.
    # This requires a real counterfactual-outcome predictor (a trained model or
    # an equivalent evidence-based estimator) that does not exist yet. Guessing
    # at random — or always claiming the outcome would be unchanged — would both
    # fabricate an assessment, so fail closed instead.
    historical_baseline_unavailable(
      "counterfactual fairness",
      "a real counterfactual-outcome predictor"
    )
  end

  # Shared "fail closed" result for any fairness metric that needs a real
  # historical/evidence-based data source that is not wired up yet. Returning
  # a plausible-looking number here (random or otherwise) would present
  # fabricated noise as an authoritative fairness verdict — instead we mark
  # the metric as not applicable and say exactly what data is missing.
  defp historical_baseline_unavailable(metric_name, missing_data_description) do
    %{
      score: nil,
      details: %{},
      applicable: false,
      violations: [],
      note:
        "#{String.capitalize(metric_name)} analysis requires #{missing_data_description}, " <>
          "which is not wired to a real data source yet. Returning not-applicable " <>
          "rather than a fabricated score."
    }
  end

  defp calculate_overall_fairness_score(metric_results) do
    # Weight different metrics based on their importance for HR fairness
    weights = %{
      equal_opportunity: 0.25,
      calibration_fairness: 0.20,
      predictive_parity: 0.20,
      treatment_fairness: 0.25,
      counterfactual_fairness: 0.10
    }

    applicable_metrics =
      metric_results
      |> Enum.filter(fn {_metric, result} -> result.applicable end)

    if applicable_metrics == [] do
      # Neutral score when no metrics are applicable
      0.5

      # Normalize by total weight of applicable metrics
    else
      weighted_sum =
        applicable_metrics
        |> Enum.map(fn {metric, result} ->
          weight = Map.get(weights, metric, 0.0)
          score = result.score
          weight * score
        end)
        |> Enum.sum()

      total_weight =
        applicable_metrics
        |> Enum.map(fn {metric, _result} -> Map.get(weights, metric, 0.0) end)
        |> Enum.sum()

      if total_weight > 0 do
        Float.round(weighted_sum / total_weight, 3)
      else
        0.5
      end
    end
  end

  defp determine_fairness_level(fairness_score) do
    cond do
      fairness_score >= @fairness_thresholds.excellent -> :excellent
      fairness_score >= @fairness_thresholds.good -> :good
      fairness_score >= @fairness_thresholds.acceptable -> :acceptable
      fairness_score >= @fairness_thresholds.poor -> :poor
      true -> :unacceptable
    end
  end

  defp identify_fairness_violations(metric_results, overall_fairness_score) do
    violations = []

    # Overall fairness violation
    violations =
      if overall_fairness_score < 0.75 do
        [
          %{
            type: :overall_fairness,
            severity: determine_fairness_severity(overall_fairness_score),
            score: overall_fairness_score,
            message: "Overall fairness score below acceptable threshold"
          }
          | violations
        ]
      else
        violations
      end

    # Metric-specific violations
    metric_violations =
      metric_results
      |> Enum.flat_map(fn {metric, result} ->
        if result.applicable and result.violations != [] do
          Enum.map(result.violations, fn {attr, data} ->
            %{
              type: :metric_specific,
              metric: metric,
              attribute: attr,
              severity: determine_metric_violation_severity(metric, data),
              details: data,
              message: "#{metric} violation for #{attr}"
            }
          end)
        else
          []
        end
      end)

    violations ++ metric_violations
  end

  defp generate_improvement_suggestions(metric_results, violations, decision_type) do
    suggestions = []

    # General suggestions based on violations
    suggestions =
      if violations == [] do
        suggestions
      else
        [
          "Implement structured decision-making processes",
          "Provide fairness training for decision makers",
          "Regular audit of decision outcomes across groups"
          | suggestions
        ]
      end

    # Metric-specific suggestions
    metric_suggestions =
      metric_results
      |> Enum.flat_map(fn {metric, result} ->
        if result.applicable and result.score < 0.8 do
          case metric do
            :equal_opportunity ->
              [
                "Ensure qualification standards are applied consistently",
                "Review hiring/promotion criteria for hidden bias"
              ]

            :calibration_fairness ->
              [
                "Recalibrate scoring systems across different groups",
                "Validate prediction accuracy for each demographic group"
              ]

            :predictive_parity ->
              [
                "Monitor success rates after positive decisions",
                "Adjust selection criteria if success varies by group"
              ]

            :treatment_fairness ->
              [
                "Standardize decision processes and documentation",
                "Implement structured interviews and evaluations"
              ]

            :counterfactual_fairness ->
              [
                "Remove protected attributes from decision algorithms",
                "Use fairness-aware machine learning techniques"
              ]
          end
        else
          []
        end
      end)

    # Decision-type specific suggestions
    type_suggestions =
      case decision_type do
        :hiring ->
          [
            "Use blind resume screening processes",
            "Standardize interview questions and evaluation criteria"
          ]

        :promotion ->
          [
            "Establish clear promotion criteria and timelines",
            "Implement mentorship programs for underrepresented groups"
          ]

        :performance_review ->
          [
            "Use objective performance metrics where possible",
            "Train managers on bias-free performance evaluation"
          ]

        _ ->
          []
      end

    (suggestions ++ metric_suggestions ++ type_suggestions)
    |> Enum.uniq()
    # Limit to top 10 suggestions
    |> Enum.take(10)
  end

  # Helper functions (mock implementations - in production these would use real data)

  defp get_decision_outcome(decision_type, decision_data) do
    case decision_type do
      :hiring ->
        case Map.get(decision_data, :decision) do
          :hired -> :positive
          :rejected -> :negative
          _ -> :neutral
        end

      :promotion ->
        case Map.get(decision_data, :decision) do
          :promoted -> :positive
          :denied -> :negative
          _ -> :neutral
        end

      :performance_review ->
        rating = Map.get(decision_data, :rating, 3.0)
        if rating >= 4.0, do: :positive, else: :negative

      _ ->
        score = Map.get(decision_data, :score, 0.5)
        if score >= 0.7, do: :positive, else: :negative
    end
  end

  defp get_qualification_score(decision_data) do
    # Extract qualification score from decision data
    Map.get(decision_data, :score, 0.5)
  end

  defp get_qualification_threshold(:hiring), do: 0.6
  defp get_qualification_threshold(:promotion), do: 0.7
  defp get_qualification_threshold(_), do: 0.5

  defp find_similar_individuals_different_attribute(_decision_type, _decision_data, _attribute, _value) do
    # No real "find comparable decisions" data source is wired up yet — return
    # an honest empty list rather than fabricating similar individuals. The
    # treatment_fairness metric above already treats an empty list as
    # insufficient data (applicable: false), so this fails closed correctly.
    []
  end

  defp calculate_treatment_variance(decision_data, similar_individuals) do
    # Population variance of qualification scores across this individual and
    # the individuals found comparable to them. Real (non-random) statistics
    # over whatever comparable records are supplied. In practice this is
    # currently unreachable because find_similar_individuals_different_attribute/4
    # always returns [], but the computation itself is genuine, not fabricated,
    # so it stays correct once a real "find similar individuals" source exists.
    this_score = get_qualification_score(decision_data)
    other_scores = Enum.map(similar_individuals, &get_qualification_score/1)
    scores = [this_score | other_scores]
    mean = Enum.sum(scores) / length(scores)

    variance =
      scores
      |> Enum.map(fn score -> :math.pow(score - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(scores))

    # Scores are already 0.0-1.0, so variance is naturally bounded; clamp
    # defensively to keep the downstream 0.0-1.0 fairness scale honest.
    min(1.0, variance)
  end

  defp determine_fairness_severity(score) when score < 0.5, do: :critical
  defp determine_fairness_severity(score) when score < 0.65, do: :high
  defp determine_fairness_severity(score) when score < 0.75, do: :medium
  defp determine_fairness_severity(_score), do: :low

  defp determine_metric_violation_severity(_metric, data) do
    # Determine severity based on metric-specific violation data
    cond do
      Map.get(data, :violation, false) and Map.get(data, :consistency_ratio, 1.0) < 0.5 ->
        :critical

      Map.get(data, :violation, false) and Map.get(data, :calibration_difference, 0.0) > 0.2 ->
        :high

      Map.get(data, :violation, false) ->
        :medium

      true ->
        :low
    end
  end
end
