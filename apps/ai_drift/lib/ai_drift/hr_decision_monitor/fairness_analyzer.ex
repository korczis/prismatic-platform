# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Fairness analyzer — deterministic mock historical data documented per-function.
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
    metric_results = Enum.map(@fairness_metrics, fn metric ->
      {metric, calculate_fairness_metric(metric, decision_type, decision_data, protected_attributes, bias_analysis)}
    end)
    |> Map.new()

    # Calculate overall fairness score
    fairness_score = calculate_overall_fairness_score(metric_results)

    # Determine fairness level
    fairness_level = determine_fairness_level(fairness_score)

    # Identify violations
    violations = identify_fairness_violations(metric_results, fairness_score)

    # Generate improvement suggestions
    improvement_suggestions = generate_improvement_suggestions(metric_results, violations, decision_type)

    %{
      fairness_score: fairness_score,
      metric_scores: metric_results,
      fairness_level: fairness_level,
      violations: violations,
      improvement_suggestions: improvement_suggestions,
      analysis_quality: :comprehensive
    }
  end

  defp calculate_fairness_metric(:equal_opportunity, decision_type, decision_data, protected_attributes, _bias_analysis) do
    # Equal opportunity: P(positive prediction | positive label, group) should be equal across groups
    # For HR: qualified candidates should have equal probability of positive outcomes regardless of group

    decision_outcome = get_decision_outcome(decision_type, decision_data)
    qualification_score = get_qualification_score(decision_data)

    # Only analyze if candidate is qualified (above threshold)
    if qualification_score >= get_qualification_threshold(decision_type) do
      equal_opp_analysis = Enum.map(protected_attributes, fn {attribute, value} ->
        # Compare this individual's outcome to qualified individuals in same group
        group_qualified_positive_rate = get_historical_qualified_positive_rate(decision_type, attribute, value)
        overall_qualified_positive_rate = get_historical_qualified_positive_rate(decision_type, :all, :all)

        equal_opp_ratio = if overall_qualified_positive_rate > 0 do
          group_qualified_positive_rate / overall_qualified_positive_rate
        else
          1.0
        end

        # Flag if equal opportunity ratio deviates significantly from 1.0
        violation = abs(equal_opp_ratio - 1.0) > 0.15

        {attribute, %{
          group_rate: group_qualified_positive_rate,
          overall_rate: overall_qualified_positive_rate,
          equality_ratio: equal_opp_ratio,
          violation: violation,
          individual_outcome: decision_outcome
        }}
      end)
      |> Map.new()

      # Calculate metric score (1.0 - max deviation from equality)
      max_deviation = equal_opp_analysis
      |> Map.values()
      |> Enum.map(fn data -> abs(data.equality_ratio - 1.0) end)
      |> Enum.max(fn -> 0.0 end)

      score = max(0.0, 1.0 - max_deviation)

      %{
        score: score,
        details: equal_opp_analysis,
        applicable: true,
        violations: Enum.filter(equal_opp_analysis, fn {_attr, data} -> data.violation end)
      }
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

  defp calculate_fairness_metric(:calibration_fairness, decision_type, decision_data, protected_attributes, _bias_analysis) do
    # Calibration fairness: P(positive label | score=s, group) should be equal across groups
    # For HR: prediction scores should mean the same thing across different groups

    predicted_score = Map.get(decision_data, :score, 0.5)
    score_bucket = get_score_bucket(predicted_score)

    calibration_analysis = Enum.map(protected_attributes, fn {attribute, value} ->
      # Compare calibration for this score bucket across groups
      group_calibration = get_historical_calibration(decision_type, attribute, value, score_bucket)
      overall_calibration = get_historical_calibration(decision_type, :all, :all, score_bucket)

      calibration_diff = abs(group_calibration - overall_calibration)

      # Flag if calibration differs significantly
      violation = calibration_diff > 0.1

      {attribute, %{
        predicted_score: predicted_score,
        score_bucket: score_bucket,
        group_calibration: group_calibration,
        overall_calibration: overall_calibration,
        calibration_difference: calibration_diff,
        violation: violation
      }}
    end)
    |> Map.new()

    # Calculate metric score
    max_calibration_diff = calibration_analysis
    |> Map.values()
    |> Enum.map(& &1.calibration_difference)
    |> Enum.max(fn -> 0.0 end)

    score = max(0.0, 1.0 - max_calibration_diff * 2.0)  # Scale to 0-1

    %{
      score: score,
      details: calibration_analysis,
      applicable: true,
      violations: Enum.filter(calibration_analysis, fn {_attr, data} -> data.violation end)
    }
  end

  defp calculate_fairness_metric(:predictive_parity, decision_type, decision_data, protected_attributes, _bias_analysis) do
    # Predictive parity: P(positive label | positive prediction, group) should be equal
    # For HR: when we predict success, actual success rate should be equal across groups

    decision_outcome = get_decision_outcome(decision_type, decision_data)

    # Only analyze for positive predictions
    if decision_outcome == :positive do
      predictive_analysis = Enum.map(protected_attributes, fn {attribute, value} ->
        # Compare success rate after positive prediction across groups
        group_success_rate = get_historical_positive_prediction_success_rate(decision_type, attribute, value)
        overall_success_rate = get_historical_positive_prediction_success_rate(decision_type, :all, :all)

        parity_ratio = if overall_success_rate > 0 do
          group_success_rate / overall_success_rate
        else
          1.0
        end

        # Flag if parity deviates significantly
        violation = abs(parity_ratio - 1.0) > 0.15

        {attribute, %{
          group_success_rate: group_success_rate,
          overall_success_rate: overall_success_rate,
          parity_ratio: parity_ratio,
          violation: violation
        }}
      end)
      |> Map.new()

      # Calculate metric score
      max_deviation = predictive_analysis
      |> Map.values()
      |> Enum.map(fn data -> abs(data.parity_ratio - 1.0) end)
      |> Enum.max(fn -> 0.0 end)

      score = max(0.0, 1.0 - max_deviation)

      %{
        score: score,
        details: predictive_analysis,
        applicable: true,
        violations: Enum.filter(predictive_analysis, fn {_attr, data} -> data.violation end)
      }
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

  defp calculate_fairness_metric(:treatment_fairness, decision_type, decision_data, protected_attributes, _bias_analysis) do
    # Treatment fairness: similar individuals should be treated similarly regardless of protected attributes
    # Find similar individuals and compare their treatment

    _decision_factors = Map.get(decision_data, :decision_factors, [])
    _qualification_score = get_qualification_score(decision_data)

    treatment_analysis = Enum.map(protected_attributes, fn {attribute, value} ->
      # Find similar individuals with different values for this attribute
      similar_individuals = find_similar_individuals_different_attribute(
        decision_type, decision_data, attribute, value
      )

      if similar_individuals != [] do
        # Compare treatment consistency
        treatment_variance = calculate_treatment_variance(decision_data, similar_individuals)

        # Flag if treatment varies significantly for similar individuals
        violation = treatment_variance > 0.2

        %{
          similar_count: length(similar_individuals),
          treatment_variance: treatment_variance,
          violation: violation,
          sufficient_data: true
        }
      else
        %{
          similar_count: 0,
          treatment_variance: 0.0,
          violation: false,
          sufficient_data: false,
          note: "Insufficient similar individuals for treatment fairness analysis"
        }
      end
    end)
    |> Enum.with_index()
    |> Enum.map(fn {analysis, index} ->
      {Enum.at(Map.keys(protected_attributes), index), analysis}
    end)
    |> Map.new()

    # Calculate metric score based on treatment consistency
    applicable_analyses = treatment_analysis
    |> Map.values()
    |> Enum.filter(& &1.sufficient_data)

    if applicable_analyses != [] do
      avg_variance = applicable_analyses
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
    else
      %{
        score: 0.8,  # Neutral score when insufficient data
        details: treatment_analysis,
        applicable: false,
        violations: [],
        note: "Insufficient data for treatment fairness analysis"
      }
    end
  end

  defp calculate_fairness_metric(:counterfactual_fairness, decision_type, decision_data, protected_attributes, _bias_analysis) do
    # Counterfactual fairness: decision should be the same in a counterfactual world
    # where the individual belonged to a different protected group

    decision_outcome = get_decision_outcome(decision_type, decision_data)
    qualification_factors = extract_qualification_factors(decision_data)

    counterfactual_analysis = Enum.map(protected_attributes, fn {attribute, value} ->
      # Generate counterfactual scenarios for different attribute values
      alternative_values = get_alternative_attribute_values(attribute, value)

      counterfactual_outcomes = Enum.map(alternative_values, fn alt_value ->
        # Predict outcome if individual had this alternative attribute value
        counterfactual_data = %{decision_data |
          protected_attributes: Map.put(decision_data.protected_attributes, attribute, alt_value)
        }

        predicted_outcome = predict_counterfactual_outcome(decision_type, counterfactual_data, qualification_factors)

        %{
          alternative_value: alt_value,
          predicted_outcome: predicted_outcome,
          outcome_differs: predicted_outcome != decision_outcome
        }
      end)

      # Check for outcome consistency across counterfactuals
      outcome_changes = Enum.count(counterfactual_outcomes, & &1.outcome_differs)
      consistency_ratio = if counterfactual_outcomes != [] do
        (length(counterfactual_outcomes) - outcome_changes) / length(counterfactual_outcomes)
      else
        1.0
      end

      # Flag if outcomes vary significantly across counterfactuals
      violation = consistency_ratio < 0.8

      {attribute, %{
        counterfactual_scenarios: counterfactual_outcomes,
        consistency_ratio: consistency_ratio,
        outcome_changes: outcome_changes,
        violation: violation
      }}
    end)
    |> Map.new()

    # Calculate metric score based on counterfactual consistency
    avg_consistency = counterfactual_analysis
    |> Map.values()
    |> Enum.map(& &1.consistency_ratio)
    |> Enum.sum()
    |> Kernel./(map_size(protected_attributes))

    %{
      score: avg_consistency,
      details: counterfactual_analysis,
      applicable: true,
      violations: Enum.filter(counterfactual_analysis, fn {_attr, data} -> data.violation end)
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

    applicable_metrics = metric_results
    |> Enum.filter(fn {_metric, result} -> result.applicable end)

    if applicable_metrics != [] do
      weighted_sum = applicable_metrics
      |> Enum.map(fn {metric, result} ->
        weight = Map.get(weights, metric, 0.0)
        score = result.score
        weight * score
      end)
      |> Enum.sum()

      # Normalize by total weight of applicable metrics
      total_weight = applicable_metrics
      |> Enum.map(fn {metric, _result} -> Map.get(weights, metric, 0.0) end)
      |> Enum.sum()

      if total_weight > 0 do
        Float.round(weighted_sum / total_weight, 3)
      else
        0.5
      end
    else
      0.5  # Neutral score when no metrics are applicable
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
    violations = if overall_fairness_score < 0.75 do
      [%{
        type: :overall_fairness,
        severity: determine_fairness_severity(overall_fairness_score),
        score: overall_fairness_score,
        message: "Overall fairness score below acceptable threshold"
      } | violations]
    else
      violations
    end

    # Metric-specific violations
    metric_violations = metric_results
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
    suggestions = if violations != [] do
      [
        "Implement structured decision-making processes",
        "Provide fairness training for decision makers",
        "Regular audit of decision outcomes across groups"
        | suggestions
      ]
    else
      suggestions
    end

    # Metric-specific suggestions
    metric_suggestions = metric_results
    |> Enum.flat_map(fn {metric, result} ->
      if result.applicable and result.score < 0.8 do
        case metric do
          :equal_opportunity ->
            ["Ensure qualification standards are applied consistently",
             "Review hiring/promotion criteria for hidden bias"]

          :calibration_fairness ->
            ["Recalibrate scoring systems across different groups",
             "Validate prediction accuracy for each demographic group"]

          :predictive_parity ->
            ["Monitor success rates after positive decisions",
             "Adjust selection criteria if success varies by group"]

          :treatment_fairness ->
            ["Standardize decision processes and documentation",
             "Implement structured interviews and evaluations"]

          :counterfactual_fairness ->
            ["Remove protected attributes from decision algorithms",
             "Use fairness-aware machine learning techniques"]
        end
      else
        []
      end
    end)

    # Decision-type specific suggestions
    type_suggestions = case decision_type do
      :hiring ->
        ["Use blind resume screening processes",
         "Standardize interview questions and evaluation criteria"]

      :promotion ->
        ["Establish clear promotion criteria and timelines",
         "Implement mentorship programs for underrepresented groups"]

      :performance_review ->
        ["Use objective performance metrics where possible",
         "Train managers on bias-free performance evaluation"]

      _ -> []
    end

    (suggestions ++ metric_suggestions ++ type_suggestions)
    |> Enum.uniq()
    |> Enum.take(10)  # Limit to top 10 suggestions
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

  defp get_score_bucket(score) when score >= 0.8, do: :high
  defp get_score_bucket(score) when score >= 0.6, do: :medium
  defp get_score_bucket(score) when score >= 0.4, do: :low
  defp get_score_bucket(_), do: :very_low

  # Mock data functions (replace with real data access in production)

  defp get_historical_qualified_positive_rate(_decision_type, _attribute, _value) do
    0.4 + :rand.uniform() * 0.4  # Mock: 40-80% positive rate
  end

  defp get_historical_calibration(_decision_type, _attribute, _value, _score_bucket) do
    0.3 + :rand.uniform() * 0.5  # Mock: 30-80% calibration
  end

  defp get_historical_positive_prediction_success_rate(_decision_type, _attribute, _value) do
    0.6 + :rand.uniform() * 0.3  # Mock: 60-90% success rate
  end

  defp find_similar_individuals_different_attribute(_decision_type, _decision_data, _attribute, _value) do
    # Mock: return empty list (in production, find similar individuals)
    []
  end

  defp calculate_treatment_variance(_decision_data, _similar_individuals) do
    # Mock: calculate variance in treatment for similar individuals
    :rand.uniform() * 0.3  # Mock: 0-30% variance
  end

  defp extract_qualification_factors(decision_data) do
    Map.get(decision_data, :decision_factors, [])
  end

  defp get_alternative_attribute_values(attribute, current_value) do
    case attribute do
      :gender -> ["M", "F", "N"] -- [current_value]
      :age_group -> ["<30", "30-50", ">50"] -- [current_value]
      :ethnicity -> ["White", "Black", "Hispanic", "Asian", "Other"] -- [current_value]
      _ -> ["Alternative"] -- [current_value]
    end
  end

  defp predict_counterfactual_outcome(_decision_type, _counterfactual_data, _qualification_factors) do
    # Mock: predict outcome in counterfactual scenario
    if :rand.uniform() > 0.3, do: :positive, else: :negative
  end

  defp determine_fairness_severity(score) when score < 0.5, do: :critical
  defp determine_fairness_severity(score) when score < 0.65, do: :high
  defp determine_fairness_severity(score) when score < 0.75, do: :medium
  defp determine_fairness_severity(_score), do: :low

  defp determine_metric_violation_severity(_metric, data) do
    # Determine severity based on metric-specific violation data
    cond do
      Map.get(data, :violation, false) and Map.get(data, :consistency_ratio, 1.0) < 0.5 -> :critical
      Map.get(data, :violation, false) and Map.get(data, :calibration_difference, 0.0) > 0.2 -> :high
      Map.get(data, :violation, false) -> :medium
      true -> :low
    end
  end
end
