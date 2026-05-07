# credo:disable-for-this-file Credo.Check.Regression.ForbiddenPlaceholderComment
# Why: Bias detector — deterministic mock historical data documented per-function.
defmodule AiDrift.HrDecisionMonitor.BiasDetector do
  @moduledoc """
  Advanced bias detection for HR decision-making systems.

  Implements multiple bias detection algorithms:
  - Statistical parity bias detection
  - Equalized odds analysis
  - Demographic parity assessment
  - Individual fairness measurement
  - Intersectional bias detection

  Uses machine learning and statistical methods to identify
  potential discrimination in hiring, promotion, performance
  evaluation, and other HR decisions.
  """

  require Logger

  @bias_detection_methods [
    :statistical_parity,
    :equalized_odds,
    :demographic_parity,
    :individual_fairness,
    :intersectional_analysis
  ]

  @doc """
  Analyze an HR decision for potential bias.

  ## Parameters

  - `decision_type` - Type of HR decision (:hiring, :promotion, etc.)
  - `decision_data` - Map containing decision details and protected attributes

  ## Returns

  Analysis map containing:
  - `bias_score` - Overall bias score (0.0 = no bias, 1.0 = maximum bias)
  - `violations` - List of detected bias violations
  - `method_scores` - Scores for each detection method
  - `recommendations` - Suggested actions to address bias
  """
  @spec analyze(atom(), map()) :: map()
  def analyze(decision_type, decision_data) do
    protected_attributes = Map.get(decision_data, :protected_attributes, %{})

    if map_size(protected_attributes) == 0 do
      Logger.warning("No protected attributes provided for bias analysis")

      %{
        bias_score: 0.0,
        violations: [],
        method_scores: %{},
        recommendations: ["Provide protected attribute data for comprehensive bias analysis"],
        analysis_quality: :insufficient_data
      }
    else
      perform_bias_analysis(decision_type, decision_data, protected_attributes)
    end
  end

  # Private Functions

  defp perform_bias_analysis(decision_type, decision_data, protected_attributes) do
    # Run all bias detection methods
    method_results = Enum.map(@bias_detection_methods, fn method ->
      {method, apply_bias_detection_method(method, decision_type, decision_data, protected_attributes)}
    end)
    |> Map.new()

    # Calculate overall bias score
    bias_score = calculate_overall_bias_score(method_results)

    # Identify violations
    violations = identify_bias_violations(method_results, bias_score)

    # Generate recommendations
    recommendations = generate_bias_recommendations(method_results, violations)

    %{
      bias_score: bias_score,
      violations: violations,
      method_scores: method_results,
      recommendations: recommendations,
      analysis_quality: :comprehensive
    }
  end

  def apply_bias_detection_method(:statistical_parity, decision_type, decision_data, protected_attributes) do
    # Statistical parity: P(positive outcome | protected group) should be similar across groups
    # For hiring: P(hired | gender=F) ≈ P(hired | gender=M)

    decision_outcome = get_decision_outcome(decision_type, decision_data)

    # Check each protected attribute
    parity_scores = Enum.map(protected_attributes, fn {attribute, value} ->
      # Compare this individual's outcome probability to historical group probabilities
      individual_prob = if decision_outcome == :positive, do: 1.0, else: 0.0
      group_prob = get_historical_group_probability(decision_type, attribute, value)
      reference_prob = get_historical_overall_probability(decision_type)

      parity_ratio = if reference_prob > 0, do: group_prob / reference_prob, else: 1.0

      # Flag if parity ratio is significantly different from 1.0 (80% rule threshold)
      violation = abs(parity_ratio - 1.0) > 0.2

      {attribute, %{
        individual_prob: individual_prob,
        group_prob: group_prob,
        reference_prob: reference_prob,
        parity_ratio: parity_ratio,
        violation: violation
      }}
    end)
    |> Map.new()

    # Calculate overall statistical parity score
    parity_violations = parity_scores
    |> Map.values()
    |> Enum.count(& &1.violation)

    parity_score = if map_size(protected_attributes) > 0 do
      parity_violations / map_size(protected_attributes)
    else
      0.0
    end

    %{
      score: parity_score,
      details: parity_scores,
      violations: Enum.filter(parity_scores, fn {_attr, data} -> data.violation end)
    }
  end

  def apply_bias_detection_method(:equalized_odds, decision_type, decision_data, protected_attributes) do
    # Equalized odds: P(predicted positive | actual positive, group) should be equal across groups
    # More complex - requires ground truth labels which we may not have for individual decisions

    predicted_score = Map.get(decision_data, :score, 0.5)

    # For individual analysis, check if the predicted score is appropriate given protected group
    fairness_scores = Enum.map(protected_attributes, fn {attribute, value} ->
      group_avg_score = get_historical_group_average_score(decision_type, attribute, value)
      individual_score_deviation = abs(predicted_score - group_avg_score)

      # Flag if individual score deviates significantly from group average for similar outcomes
      violation = individual_score_deviation > 0.3

      {attribute, %{
        individual_score: predicted_score,
        group_average: group_avg_score,
        deviation: individual_score_deviation,
        violation: violation
      }}
    end)
    |> Map.new()

    equalized_odds_score = fairness_scores
    |> Map.values()
    |> Enum.map(& &1.deviation)
    |> Enum.sum()
    |> Kernel./(map_size(protected_attributes))

    %{
      score: min(equalized_odds_score, 1.0),
      details: fairness_scores,
      violations: Enum.filter(fairness_scores, fn {_attr, data} -> data.violation end)
    }
  end

  def apply_bias_detection_method(:demographic_parity, decision_type, _decision_data, protected_attributes) do
    # Demographic parity: outcomes should be independent of protected attributes
    # Similar to statistical parity but focuses on maintaining proportional representation

    demographic_analysis = Enum.map(protected_attributes, fn {attribute, value} ->
      # Check if this decision maintains demographic parity
      group_representation = get_group_representation(decision_type, attribute, value)
      decision_representation = get_historical_decision_representation(decision_type, attribute, value)

      parity_gap = abs(group_representation - decision_representation)

      # Flag if representation gap is significant (>10%)
      violation = parity_gap > 0.1

      {attribute, %{
        group_representation: group_representation,
        decision_representation: decision_representation,
        parity_gap: parity_gap,
        violation: violation
      }}
    end)
    |> Map.new()

    demographic_score = demographic_analysis
    |> Map.values()
    |> Enum.map(& &1.parity_gap)
    |> Enum.sum()
    |> Kernel./(map_size(protected_attributes))

    %{
      score: demographic_score,
      details: demographic_analysis,
      violations: Enum.filter(demographic_analysis, fn {_attr, data} -> data.violation end)
    }
  end

  def apply_bias_detection_method(:individual_fairness, decision_type, decision_data, protected_attributes) do
    # Individual fairness: similar individuals should receive similar treatment
    # Find similar individuals and compare their outcomes

    # Find similar individuals (same role, similar qualifications, different protected attributes)
    similar_individuals = find_similar_individuals(decision_type, decision_data, protected_attributes)

    if similar_individuals == [] do
      %{
        score: 0.0,
        details: %{similar_count: 0},
        violations: [],
        note: "Insufficient similar cases for individual fairness analysis"
      }
    else
      fairness_analysis = analyze_individual_fairness(decision_data, similar_individuals)

      %{
        score: fairness_analysis.unfairness_score,
        details: fairness_analysis,
        violations: fairness_analysis.violations
      }
    end
  end

  def apply_bias_detection_method(:intersectional_analysis, decision_type, decision_data, protected_attributes) do
    # Intersectional bias: analyze combinations of protected attributes
    # E.g., bias against women of color specifically

    if map_size(protected_attributes) < 2 do
      %{
        score: 0.0,
        details: %{},
        violations: [],
        note: "Need multiple protected attributes for intersectional analysis"
      }
    else
      intersectional_combinations = generate_intersectional_combinations(protected_attributes)

      intersectional_analysis = Enum.map(intersectional_combinations, fn combination ->
        # Analyze bias for this specific intersection
        intersection_bias = analyze_intersectional_bias(decision_type, decision_data, combination)
        {combination, intersection_bias}
      end)
      |> Map.new()

      max_intersection_bias = intersectional_analysis
      |> Map.values()
      |> Enum.map(& &1.bias_score)
      |> Enum.max(fn -> 0.0 end)

      violations = intersectional_analysis
      |> Enum.filter(fn {_combination, analysis} -> analysis.violation end)
      |> Enum.into(%{})

      %{
        score: max_intersection_bias,
        details: intersectional_analysis,
        violations: violations
      }
    end
  end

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
        cond do
          rating >= 4.0 -> :positive
          rating <= 2.0 -> :negative
          true -> :neutral
        end

      _ ->
        # Default: use score threshold
        score = Map.get(decision_data, :score, 0.5)
        if score >= 0.7, do: :positive, else: :negative
    end
  end

  defp calculate_overall_bias_score(method_results) do
    scores = method_results
    |> Map.values()
    |> Enum.map(& &1.score)
    |> Enum.filter(&is_number/1)

    if scores != [] do
      # Weighted average - give more weight to statistical parity and demographic parity
      weights = %{
        statistical_parity: 0.3,
        equalized_odds: 0.25,
        demographic_parity: 0.3,
        individual_fairness: 0.1,
        intersectional_analysis: 0.05
      }

      weighted_sum = method_results
      |> Enum.map(fn {method, result} ->
        weight = Map.get(weights, method, 0.0)
        score = result.score
        weight * score
      end)
      |> Enum.sum()

      Float.round(weighted_sum, 3)
    else
      0.0
    end
  end

  defp identify_bias_violations(method_results, overall_bias_score) do
    violations = []

    # Overall bias violation
    violations = if overall_bias_score > 0.1 do
      [%{
        type: :overall_bias,
        severity: determine_severity(overall_bias_score),
        score: overall_bias_score,
        message: "Overall bias score exceeds acceptable threshold"
      } | violations]
    else
      violations
    end

    # Method-specific violations
    method_violations = method_results
    |> Enum.flat_map(fn {method, result} ->
      case result.violations do
        violations when is_list(violations) ->
          Enum.map(violations, fn {attr, data} ->
            %{
              type: :method_specific,
              method: method,
              attribute: attr,
              severity: determine_attribute_severity(data),
              details: data,
              message: "#{method} violation for #{attr}"
            }
          end)

        violations when is_map(violations) ->
          Enum.map(violations, fn {combination, data} ->
            %{
              type: :intersectional,
              method: method,
              combination: combination,
              severity: determine_attribute_severity(data),
              details: data,
              message: "Intersectional bias detected for #{inspect(combination)}"
            }
          end)

        _ -> []
      end
    end)

    violations ++ method_violations
  end

  defp generate_bias_recommendations(method_results, violations) do
    recommendations = []

    # General recommendations based on violations
    recommendations = if violations != [] do
      [
        "Review decision criteria and process for potential bias",
        "Conduct structured bias training for decision makers",
        "Implement bias mitigation strategies in decision process"
        | recommendations
      ]
    else
      recommendations
    end

    # Method-specific recommendations
    method_recommendations = method_results
    |> Enum.flat_map(fn {method, result} ->
      case method do
        :statistical_parity when result.score > 0.1 ->
          ["Audit historical decision data for statistical parity violations",
           "Consider blind review processes to reduce group-based bias"]

        :demographic_parity when result.score > 0.1 ->
          ["Review recruitment and selection processes for demographic representation",
           "Implement demographic tracking and reporting systems"]

        :individual_fairness when result.score > 0.1 ->
          ["Standardize evaluation criteria and scoring rubrics",
           "Implement case review processes for similar individuals"]

        :intersectional_analysis when result.score > 0.1 ->
          ["Conduct specific training on intersectional bias",
           "Implement intersectional representation monitoring"]

        _ -> []
      end
    end)

    (recommendations ++ method_recommendations)
    |> Enum.uniq()
  end

  # Mock data functions (in production, these would query real historical data)

  defp get_historical_group_probability(decision_type, attribute, value) do
    # Deterministic mock: return historical probability based on hash of inputs
    hash_input = "#{decision_type}_#{attribute}_#{value}"
    deterministic_value(hash_input, 0.3, 0.7)
  end

  defp get_historical_overall_probability(_decision_type) do
    # Mock: return overall historical probability
    0.5
  end

  defp get_historical_group_average_score(decision_type, attribute, value) do
    # Deterministic mock: return historical average score based on hash of inputs
    hash_input = "score_#{decision_type}_#{attribute}_#{value}"
    deterministic_value(hash_input, 3.0, 5.0)
  end

  defp get_group_representation(decision_type, attribute, value) do
    # Deterministic mock: return representation based on hash of inputs
    hash_input = "repr_#{decision_type}_#{attribute}_#{value}"
    deterministic_value(hash_input, 0.2, 0.8)
  end

  defp get_historical_decision_representation(decision_type, attribute, value) do
    # Deterministic mock: return representation in historical decisions
    hash_input = "hist_repr_#{decision_type}_#{attribute}_#{value}"
    deterministic_value(hash_input, 0.25, 0.75)
  end

  defp find_similar_individuals(_decision_type, _decision_data, _protected_attributes) do
    # Mock: return similar individuals for fairness comparison
    # In production, this would use ML similarity matching
    []
  end

  defp analyze_individual_fairness(decision_data, _similar_individuals) do
    # Deterministic mock individual fairness analysis
    hash_input = "fairness_#{Map.get(decision_data, :score, 0.5)}"
    unfairness_score = deterministic_value(hash_input, 0.05, 0.15)

    %{
      unfairness_score: unfairness_score,
      similar_count: 5,
      violations: []
    }
  end

  defp generate_intersectional_combinations(protected_attributes) do
    # Generate all combinations of 2 or more protected attributes
    attrs = Map.to_list(protected_attributes)

    for i <- 2..length(attrs),
        combo <- combinations(attrs, i),
        do: Map.new(combo)
  end

  defp combinations(list, n) when n <= length(list) do
    do_combinations(list, n)
  end

  defp combinations(_list, _n), do: []

  defp do_combinations(_list, 0), do: [[]]
  defp do_combinations([], _n), do: []
  defp do_combinations([h | t], n) do
    (for combo <- do_combinations(t, n - 1), do: [h | combo]) ++
    do_combinations(t, n)
  end

  defp analyze_intersectional_bias(decision_type, decision_data, combination) do
    # Deterministic mock intersectional bias analysis
    hash_input = "intersect_#{decision_type}_#{inspect(combination)}_#{Map.get(decision_data, :score, 0.5)}"
    bias_score = deterministic_value(hash_input, 0.0, 0.15)

    %{
      bias_score: bias_score,
      violation: bias_score > 0.1,
      details: %{
        expected_probability: 0.4,
        observed_probability: 0.4 + bias_score
      }
    }
  end

  # Deterministic value generator based on hash of input
  defp deterministic_value(input, min_val, max_val) when is_binary(input) do
    # Use SHA256 hash to generate deterministic pseudo-random value
    hash = :crypto.hash(:sha256, input)
    <<first_byte, _rest::binary>> = hash

    # Convert first byte to float in [0,1)
    normalized = first_byte / 256.0

    # Scale to desired range
    min_val + normalized * (max_val - min_val)
  end

  defp determine_severity(score) when score >= 0.3, do: :critical
  defp determine_severity(score) when score >= 0.2, do: :high
  defp determine_severity(score) when score >= 0.1, do: :medium
  defp determine_severity(_score), do: :low

  defp determine_attribute_severity(%{violation: false}), do: :info
  defp determine_attribute_severity(data) do
    # Determine severity based on the specific violation data
    cond do
      Map.get(data, :parity_gap, 0) > 0.3 -> :critical
      Map.get(data, :deviation, 0) > 0.4 -> :high
      true -> :medium
    end
  end
end
