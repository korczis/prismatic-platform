defmodule AiDrift.Enterprise.CostModel do
  @moduledoc """
  Mathematical cost model for enterprise decision-making.

  Encapsulates cost functions, business impact calculations, and provides
  the mathematical foundation for Bayes decision rules. Eliminates magic
  constants by deriving all thresholds from explicit business costs.

  ## Mathematical Foundation

  The Bayes decision rule for binary classification:

  ```
  threshold* = cost_fp / (cost_fp + cost_fn)
  ```

  Where:
  - `cost_fp` = Cost of false positive decision
  - `cost_fn` = Cost of false negative decision
  - `threshold*` = Optimal decision threshold

  ## Cost Structure

  Costs are decomposed into specific business impact categories:

  - **False Negative Costs**: Financial loss, regulatory fines, reputation damage
  - **False Positive Costs**: Operational costs, investigation overhead, resource allocation

  ## Usage

      # Create from business impact specification
      {:ok, model} = CostModel.from_business_impact(%{
        false_negative: %{
          financial_loss: 50_000,
          regulatory_fine: 100_000,
          reputation_damage: 25_000
        },
        false_positive: %{
          operational_cost: 5_000,
          investigation_cost: 2_000,
          resource_allocation: 1_000
        }
      })

      # Calculate optimal threshold
      threshold = CostModel.bayes_threshold(model)
      # => 0.0457 (5000 + 2000 + 1000) / (8000 + 175000)

      # Evaluate decision costs
      {:ok, cost} = CostModel.evaluate_decision(model, 0.89, true)
  """

  @type cost_component :: non_neg_integer()

  @type false_negative_costs :: %{
          financial_loss: cost_component(),
          regulatory_fine: cost_component(),
          reputation_damage: cost_component()
        }

  @type false_positive_costs :: %{
          operational_cost: cost_component(),
          investigation_cost: cost_component(),
          resource_allocation: cost_component()
        }

  @type business_impact :: %{
          false_negative: false_negative_costs(),
          false_positive: false_positive_costs()
        }

  @type t :: %__MODULE__{
          cost_fn: float(),
          cost_fp: float(),
          fn_components: false_negative_costs(),
          fp_components: false_positive_costs(),
          total_cost_range: float(),
          cost_ratio: float(),
          created_at: DateTime.t(),
          metadata: map()
        }

  defstruct [
    :cost_fn,
    :cost_fp,
    :fn_components,
    :fp_components,
    :total_cost_range,
    :cost_ratio,
    :created_at,
    :metadata
  ]

  @doc """
  Creates a cost model from business impact specification.

  Aggregates cost components and calculates derived metrics for efficient
  decision evaluation.

  ## Examples

      {:ok, model} = CostModel.from_business_impact(%{
        false_negative: %{
          financial_loss: 50_000,
          regulatory_fine: 100_000,
          reputation_damage: 25_000,
          business_disruption: 15_000  # Optional additional component
        },
        false_positive: %{
          operational_cost: 5_000,
          investigation_cost: 2_000,
          resource_allocation: 1_000
        }
      })

      model.cost_fn     # => 190_000.0
      model.cost_fp     # => 8_000.0
      model.cost_ratio  # => 23.75 (fn/fp ratio)
  """
  @spec from_business_impact(business_impact()) :: {:ok, t()} | {:error, term()}
  def from_business_impact(%{false_negative: fn_costs, false_positive: fp_costs}) do
    with {:ok, cost_fn} <- aggregate_costs(fn_costs),
         {:ok, cost_fp} <- aggregate_costs(fp_costs),
         {:ok, _} <- validate_costs(cost_fn, cost_fp) do
      total_range = cost_fn + cost_fp
      cost_ratio = if cost_fp > 0, do: cost_fn / cost_fp, else: :infinity

      model = %__MODULE__{
        cost_fn: cost_fn,
        cost_fp: cost_fp,
        fn_components: fn_costs,
        fp_components: fp_costs,
        total_cost_range: total_range,
        cost_ratio: cost_ratio,
        created_at: DateTime.utc_now(),
        metadata: %{}
      }

      {:ok, model}
    end
  end

  @doc """
  Calculates the Bayes optimal threshold for the cost model.

  Implements the decision-theoretic optimal threshold:
  `threshold* = cost_fp / (cost_fp + cost_fn)`

  ## Examples

      threshold = CostModel.bayes_threshold(model)
      # => 0.0457  # FP much cheaper than FN, so high threshold

      # High FP costs (e.g., false alarms in medical diagnosis)
      medical_model = %CostModel{cost_fn: 10_000, cost_fp: 50_000}
      CostModel.bayes_threshold(medical_model)
      # => 0.833   # Lower threshold to avoid missing cases
  """
  @spec bayes_threshold(t()) :: float()
  def bayes_threshold(%__MODULE__{cost_fp: cost_fp, cost_fn: cost_fn}) do
    if cost_fp + cost_fn > 0 do
      cost_fp / (cost_fp + cost_fn)
    else
      # Fallback to neutral threshold if costs are zero
      0.5
    end
  end

  @doc """
  Evaluates the expected cost of a decision given probability and decision.

  Calculates the expected cost considering the uncertainty in the probability
  estimate and the business impact of potential errors.

  ## Examples

      # Positive decision with high confidence
      {:ok, cost_assessment} = CostModel.evaluate_decision(model, 0.95, true)
      cost_assessment.expected_cost          # => Low (confident in positive)
      cost_assessment.risk_type             # => :false_positive_risk

      # Negative decision with moderate confidence
      {:ok, cost_assessment} = CostModel.evaluate_decision(model, 0.6, false)
      cost_assessment.expected_cost          # => Higher (risk of false negative)
      cost_assessment.risk_type             # => :false_negative_risk
  """
  @spec evaluate_decision(t(), float(), boolean()) :: {:ok, map()} | {:error, term()}
  def evaluate_decision(%__MODULE__{} = model, probability, decision)
      when is_float(probability) and is_boolean(decision) do
    case validate_probability(probability) do
      {:ok, _} ->
        {expected_cost, primary_risk} =
          if decision do
            # Positive decision: risk of false positive
            fp_risk = 1.0 - probability
            cost = fp_risk * model.cost_fp
            {cost, :false_positive_risk}
          else
            # Negative decision: risk of false negative
            fn_risk = probability
            cost = fn_risk * model.cost_fn
            {cost, :false_negative_risk}
          end

        # Calculate cost efficiency relative to worst case
        worst_case_cost = max(model.cost_fp, model.cost_fn)

        cost_efficiency =
          if worst_case_cost > 0 do
            (worst_case_cost - expected_cost) / worst_case_cost
          else
            1.0
          end

        cost_assessment = %{
          expected_cost: expected_cost,
          risk_type: primary_risk,
          cost_efficiency: cost_efficiency,
          confidence_level: if(decision, do: probability, else: 1.0 - probability),
          cost_breakdown: %{
            false_positive_exposure: (1.0 - probability) * model.cost_fp,
            false_negative_exposure: probability * model.cost_fn
          },
          decision_quality: calculate_decision_quality(model, probability, decision)
        }

        {:ok, cost_assessment}

      {:error, reason} ->
        {:error, reason}
    end
  end

  def evaluate_decision(%__MODULE__{}, probability, _decision) do
    {:error, "Probability must be a float between 0.0 and 1.0, got: #{inspect(probability)}"}
  end

  @doc """
  Calculates cost sensitivity to threshold changes.

  Provides sensitivity analysis to understand how cost changes with
  small variations in the decision threshold.

  ## Examples

      {:ok, sensitivity} = CostModel.threshold_sensitivity(model, 0.8, 0.01)
      sensitivity.cost_gradient      # => Rate of cost change per threshold unit
      sensitivity.stability_region   # => Range where cost is stable
  """
  @spec threshold_sensitivity(t(), float(), float() | keyword()) :: {:ok, map()} | {:error, term()}
  def threshold_sensitivity(model, current_threshold, opts_or_delta \\ [])

  def threshold_sensitivity(%__MODULE__{} = model, current_threshold, delta) when is_float(delta) do
    threshold_sensitivity(model, current_threshold, delta: delta)
  end

  def threshold_sensitivity(%__MODULE__{} = model, current_threshold, delta) when is_integer(delta) do
    threshold_sensitivity(model, current_threshold, delta: delta / 1.0)
  end

  def threshold_sensitivity(%__MODULE__{} = model, current_threshold, opts) when is_list(opts) do
    delta = Keyword.get(opts, :delta, 0.01)
    tolerance = Keyword.get(opts, :tolerance, 0.05)
    search_step = Keyword.get(opts, :search_step, 0.01)
    max_radius = Keyword.get(opts, :max_radius, 0.5)

    with {:ok, _} <- validate_probability(current_threshold),
         {:ok, _} <- validate_positive(delta) do
      threshold_high = min(1.0, current_threshold + delta)
      threshold_low = max(0.0, current_threshold - delta)

      cost_high = estimate_threshold_cost(model, threshold_high)
      cost_low = estimate_threshold_cost(model, threshold_low)

      gradient = (cost_high - cost_low) / (threshold_high - threshold_low)

      stability_radius = find_stability_radius(model, current_threshold, tolerance, search_step, max_radius)

      sensitivity = %{
        current_threshold: current_threshold,
        cost_gradient: gradient,
        stability_region: {
          max(0.0, current_threshold - stability_radius),
          min(1.0, current_threshold + stability_radius)
        },
        gradient_magnitude: abs(gradient),
        cost_at_threshold: estimate_threshold_cost(model, current_threshold)
      }

      {:ok, sensitivity}
    end
  end

  @doc """
  Updates cost model with new business impact data.

  Allows dynamic adjustment of costs while preserving cost model structure
  and mathematical relationships.
  """
  @spec update_costs(t(), business_impact()) :: {:ok, t()} | {:error, term()}
  def update_costs(%__MODULE__{} = _model, new_business_impact) do
    from_business_impact(new_business_impact)
  end

  @doc """
  Compares two cost models for differences in decision boundaries.

  Useful for understanding the impact of cost model changes on
  decision-making behavior.
  """
  @spec compare_models(t(), t()) :: map()
  def compare_models(%__MODULE__{} = model1, %__MODULE__{} = model2) do
    threshold1 = bayes_threshold(model1)
    threshold2 = bayes_threshold(model2)

    %{
      threshold_shift: threshold2 - threshold1,
      cost_ratio_change: model2.cost_ratio - model1.cost_ratio,
      total_cost_change: model2.total_cost_range - model1.total_cost_range,
      impact_assessment: assess_decision_boundary_change(threshold1, threshold2)
    }
  end

  # Private helper functions

  defp aggregate_costs(cost_map) when is_map(cost_map) do
    numeric_values = cost_map |> Map.values() |> Enum.filter(&is_number/1)

    if Enum.any?(numeric_values, &(&1 < 0)) do
      {:error, "Costs cannot be negative"}
    else
      total = Enum.sum(numeric_values)

      if total >= 0 do
        {:ok, total * 1.0}
      else
        {:error, "Costs cannot be negative"}
      end
    end
  end

  defp validate_costs(cost_fn, cost_fp) do
    cond do
      cost_fn < 0 -> {:error, "False negative cost cannot be negative"}
      cost_fp < 0 -> {:error, "False positive cost cannot be negative"}
      cost_fn == 0 and cost_fp == 0 -> {:error, "At least one cost must be positive"}
      true -> {:ok, true}
    end
  end

  defp validate_probability(p) when is_float(p) and p >= 0.0 and p <= 1.0, do: {:ok, true}
  defp validate_probability(_), do: {:error, "Probability must be a float between 0.0 and 1.0"}

  defp validate_positive(x) when is_number(x) and x > 0, do: {:ok, true}
  defp validate_positive(_), do: {:error, "Value must be positive"}

  defp calculate_decision_quality(%__MODULE__{} = model, probability, decision, opts \\ []) do
    optimal_quality_base = Keyword.get(opts, :optimal_quality_base, 0.6)
    suboptimal_quality_base = Keyword.get(opts, :suboptimal_quality_base, 0.4)
    optimal_threshold = bayes_threshold(model)
    optimal_decision = probability >= optimal_threshold

    if decision == optimal_decision do
      confidence_margin = abs(probability - optimal_threshold)
      quality = min(1.0, optimal_quality_base + confidence_margin)
      %{quality: quality, alignment: :optimal, margin: confidence_margin}
    else
      distance_from_optimal = abs(probability - optimal_threshold)
      quality = max(0.0, suboptimal_quality_base - distance_from_optimal)
      %{quality: quality, alignment: :suboptimal, distance: distance_from_optimal}
    end
  end

  defp estimate_threshold_cost(%__MODULE__{} = model, threshold) do
    # Simplified cost estimation - would use actual calibration data in practice
    # Assumes linear relationship between threshold and FPR/TPR
    # Simplified
    fpr_estimate = 1.0 - threshold
    # Simplified
    tpr_estimate = threshold

    fnr_estimate = 1.0 - tpr_estimate

    # Expected cost = P(FP) * Cost_FP + P(FN) * Cost_FN
    fpr_estimate * model.cost_fp + fnr_estimate * model.cost_fn
  end

  defp find_stability_radius(%__MODULE__{} = model, threshold, tolerance, step, max_radius) do
    max_steps = round(max_radius / step)
    base_cost = estimate_threshold_cost(model, threshold)

    Enum.reduce_while(0..max_steps, 0.0, fn i, _acc ->
      test_radius = i * step

      if test_radius > max_radius do
        {:halt, test_radius}
      else
        high_cost = estimate_threshold_cost(model, min(1.0, threshold + test_radius))
        low_cost = estimate_threshold_cost(model, max(0.0, threshold - test_radius))

        max_deviation = max(abs(high_cost - base_cost), abs(low_cost - base_cost))

        if max_deviation > tolerance * base_cost do
          {:halt, test_radius}
        else
          {:cont, test_radius}
        end
      end
    end)
  end

  defp assess_decision_boundary_change(threshold1, threshold2) do
    change_magnitude = abs(threshold2 - threshold1)

    cond do
      change_magnitude < 0.05 -> :minimal_impact
      change_magnitude < 0.15 -> :moderate_impact
      change_magnitude < 0.30 -> :significant_impact
      true -> :major_impact
    end
  end
end
