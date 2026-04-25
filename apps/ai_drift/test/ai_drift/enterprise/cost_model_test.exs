defmodule AiDrift.Enterprise.CostModelTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.CostModel

  describe "from_business_impact/1" do
    test "creates cost model from simple business impact" do
      business_impact = %{
        false_negative: %{
          financial_loss: 100_000,
          regulatory_fine: 50_000,
          reputation_damage: 25_000
        },
        false_positive: %{
          operational_cost: 5_000,
          investigation_cost: 2_000,
          resource_allocation: 1_000
        }
      }

      assert {:ok, model} = CostModel.from_business_impact(business_impact)

      # Sum of FN costs
      assert model.cost_fn == 175_000.0
      # Sum of FP costs
      assert model.cost_fp == 8_000.0
      assert model.fn_components == business_impact.false_negative
      assert model.fp_components == business_impact.false_positive
      # cost_fn + cost_fp
      assert model.total_cost_range == 183_000.0
      # cost_fn / cost_fp
      assert_in_delta model.cost_ratio, 21.875, 0.001
      assert %DateTime{} = model.created_at
      assert is_map(model.metadata)
    end

    test "creates cost model with additional cost components" do
      business_impact = %{
        false_negative: %{
          financial_loss: 50_000,
          regulatory_fine: 100_000,
          reputation_damage: 25_000,
          # Additional component
          business_disruption: 15_000,
          # Additional component
          legal_costs: 10_000
        },
        false_positive: %{
          operational_cost: 5_000,
          investigation_cost: 2_000,
          resource_allocation: 1_000,
          # Additional component
          false_alarm_cost: 500
        }
      }

      assert {:ok, model} = CostModel.from_business_impact(business_impact)

      # Includes additional FN costs
      assert model.cost_fn == 200_000.0
      # Includes additional FP cost
      assert model.cost_fp == 8_500.0
      assert model.fn_components == business_impact.false_negative
      assert model.fp_components == business_impact.false_positive
    end

    test "handles zero costs correctly" do
      # Zero FN costs (highly unusual but mathematically valid)
      business_impact = %{
        false_negative: %{financial_loss: 0, regulatory_fine: 0, reputation_damage: 0},
        false_positive: %{operational_cost: 1_000, investigation_cost: 500, resource_allocation: 250}
      }

      assert {:ok, model} = CostModel.from_business_impact(business_impact)
      assert model.cost_fn == 0.0
      assert model.cost_fp == 1_750.0
      # cost_fn / cost_fp when cost_fn is 0
      assert model.cost_ratio == 0.0
    end

    test "handles zero FP costs with infinity cost ratio" do
      business_impact = %{
        false_negative: %{financial_loss: 10_000, regulatory_fine: 5_000, reputation_damage: 2_500},
        false_positive: %{operational_cost: 0, investigation_cost: 0, resource_allocation: 0}
      }

      assert {:ok, model} = CostModel.from_business_impact(business_impact)
      assert model.cost_fn == 17_500.0
      assert model.cost_fp == 0.0
      assert model.cost_ratio == :infinity
    end

    test "fails when both costs are zero" do
      business_impact = %{
        false_negative: %{financial_loss: 0, regulatory_fine: 0, reputation_damage: 0},
        false_positive: %{operational_cost: 0, investigation_cost: 0, resource_allocation: 0}
      }

      assert {:error, reason} = CostModel.from_business_impact(business_impact)
      assert reason == "At least one cost must be positive"
    end

    test "fails when costs are negative" do
      business_impact = %{
        false_negative: %{financial_loss: -1000, regulatory_fine: 5000, reputation_damage: 1000},
        false_positive: %{operational_cost: 1000, investigation_cost: 500, resource_allocation: 250}
      }

      assert {:error, reason} = CostModel.from_business_impact(business_impact)
      assert reason == "Costs cannot be negative"
    end

    test "ignores non-numeric cost values" do
      business_impact = %{
        false_negative: %{
          financial_loss: 10_000,
          regulatory_fine: 5_000,
          reputation_damage: 2_000,
          # Non-numeric - ignored
          description: "High impact costs",
          # Non-numeric - ignored
          category: :financial
        },
        false_positive: %{
          operational_cost: 1_000,
          investigation_cost: 500,
          # Non-numeric - ignored
          notes: "Minimal FP costs"
        }
      }

      assert {:ok, model} = CostModel.from_business_impact(business_impact)
      # Only numeric values summed
      assert model.cost_fn == 17_000.0
      # Only numeric values summed
      assert model.cost_fp == 1_500.0
    end
  end

  describe "bayes_threshold/1" do
    test "calculates correct Bayes threshold for balanced costs" do
      model = %CostModel{cost_fn: 10_000, cost_fp: 10_000}
      threshold = CostModel.bayes_threshold(model)
      assert_in_delta threshold, 0.5, 0.001
    end

    test "calculates correct Bayes threshold when FP costs dominate" do
      model = %CostModel{cost_fn: 1_000, cost_fp: 9_000}
      threshold = CostModel.bayes_threshold(model)
      # = 0.9
      expected = 9_000 / (1_000 + 9_000)
      assert_in_delta threshold, expected, 0.001
    end

    test "calculates correct Bayes threshold when FN costs dominate" do
      model = %CostModel{cost_fn: 9_000, cost_fp: 1_000}
      threshold = CostModel.bayes_threshold(model)
      # = 0.1
      expected = 1_000 / (9_000 + 1_000)
      assert_in_delta threshold, expected, 0.001
    end

    test "handles extreme cost ratios" do
      # Very high FP cost relative to FN
      model = %CostModel{cost_fn: 1, cost_fp: 999_999}
      threshold = CostModel.bayes_threshold(model)
      assert_in_delta threshold, 0.999999, 0.000001

      # Very high FN cost relative to FP
      model = %CostModel{cost_fn: 999_999, cost_fp: 1}
      threshold = CostModel.bayes_threshold(model)
      assert_in_delta threshold, 0.000001, 0.000001
    end

    test "returns neutral threshold when both costs are zero" do
      model = %CostModel{cost_fn: 0, cost_fp: 0}
      threshold = CostModel.bayes_threshold(model)
      assert threshold == 0.5
    end
  end

  describe "evaluate_decision/3" do
    setup do
      business_impact = %{
        false_negative: %{financial_loss: 100_000, regulatory_fine: 50_000, reputation_damage: 25_000},
        false_positive: %{operational_cost: 5_000, investigation_cost: 2_000, resource_allocation: 1_000}
      }

      {:ok, model} = CostModel.from_business_impact(business_impact)
      %{model: model}
    end

    test "evaluates positive decision with high confidence", %{model: model} do
      # High confidence positive decision
      assert {:ok, assessment} = CostModel.evaluate_decision(model, 0.95, true)

      # Low FP risk
      assert assessment.expected_cost < 10_000
      assert assessment.risk_type == :false_positive_risk
      assert assessment.confidence_level == 0.95
      assert assessment.cost_efficiency > 0.9

      # Cost breakdown
      # (1-0.95) * 8_000
      assert assessment.cost_breakdown.false_positive_exposure < 1_000
      # 0.95 * 175_000
      assert assessment.cost_breakdown.false_negative_exposure > 100_000

      # Decision quality should be high for confident decision
      assert assessment.decision_quality.quality > 0.0
      assert is_atom(assessment.decision_quality.alignment)
    end

    test "evaluates negative decision with moderate confidence", %{model: model} do
      # Moderate confidence negative decision
      assert {:ok, assessment} = CostModel.evaluate_decision(model, 0.3, false)

      assert assessment.risk_type == :false_negative_risk
      # 1 - 0.3
      assert assessment.confidence_level == 0.7
      # 0.3 * 175_000
      assert assessment.expected_cost > 40_000

      # Cost breakdown
      assert assessment.cost_breakdown.false_negative_exposure > 40_000
      assert assessment.cost_breakdown.false_positive_exposure < 10_000
    end

    test "evaluates decision at optimal threshold", %{model: model} do
      optimal_threshold = CostModel.bayes_threshold(model)
      # optimal_threshold ≈ 8000 / (8000 + 175000) ≈ 0.0437

      # Decision exactly at optimal threshold
      assert {:ok, assessment} = CostModel.evaluate_decision(model, optimal_threshold, true)

      assert assessment.decision_quality.alignment == :optimal
      # High quality for optimal decision
      assert assessment.decision_quality.quality > 0.5
    end

    test "evaluates suboptimal decision", %{model: model} do
      optimal_threshold = CostModel.bayes_threshold(model)

      # Make a negative decision when probability is above optimal threshold
      probability = optimal_threshold + 0.2
      assert {:ok, assessment} = CostModel.evaluate_decision(model, probability, false)

      assert assessment.decision_quality.alignment == :suboptimal
      # Lower quality for suboptimal decision
      assert assessment.decision_quality.quality < 0.5
      assert is_number(assessment.decision_quality.distance)
    end

    test "validates probability bounds", %{model: model} do
      invalid_probabilities = [-0.1, 1.1, 2.0]

      for prob <- invalid_probabilities do
        assert {:error, reason} = CostModel.evaluate_decision(model, prob, true)
        assert reason == "Probability must be a float between 0.0 and 1.0"
      end
    end

    test "validates probability type", %{model: model} do
      invalid_types = ["0.5", :half]

      for prob <- invalid_types do
        assert {:error, _} = CostModel.evaluate_decision(model, prob, true)
      end
    end

    test "calculates cost efficiency correctly", %{model: model} do
      # High confidence positive decision - should be efficient
      {:ok, assessment} = CostModel.evaluate_decision(model, 0.99, true)
      assert assessment.cost_efficiency > 0.9

      # Low confidence negative decision - should be less efficient
      {:ok, assessment} = CostModel.evaluate_decision(model, 0.6, false)
      assert assessment.cost_efficiency < 0.5

      # Cost efficiency should be between 0 and 1
      for prob <- [0.1, 0.3, 0.5, 0.7, 0.9], decision <- [true, false] do
        {:ok, assessment} = CostModel.evaluate_decision(model, prob, decision)
        assert assessment.cost_efficiency >= 0.0
        assert assessment.cost_efficiency <= 1.0
      end
    end
  end

  describe "threshold_sensitivity/3" do
    setup do
      business_impact = %{
        false_negative: %{financial_loss: 50_000, regulatory_fine: 100_000, reputation_damage: 25_000},
        false_positive: %{operational_cost: 5_000, investigation_cost: 2_000, resource_allocation: 1_000}
      }

      {:ok, model} = CostModel.from_business_impact(business_impact)
      %{model: model}
    end

    test "calculates sensitivity around optimal threshold", %{model: model} do
      optimal_threshold = CostModel.bayes_threshold(model)

      assert {:ok, sensitivity} = CostModel.threshold_sensitivity(model, optimal_threshold)

      assert sensitivity.current_threshold == optimal_threshold
      assert is_number(sensitivity.cost_gradient)
      assert is_number(sensitivity.gradient_magnitude)
      assert sensitivity.gradient_magnitude >= 0

      # Stability region should contain the current threshold
      {low, high} = sensitivity.stability_region
      assert low <= optimal_threshold
      assert optimal_threshold <= high
      assert low >= 0.0
      assert high <= 1.0
    end

    test "calculates sensitivity with custom delta", %{model: model} do
      assert {:ok, sensitivity} = CostModel.threshold_sensitivity(model, 0.5, 0.05)

      assert sensitivity.current_threshold == 0.5
      assert is_number(sensitivity.cost_gradient)
      assert is_tuple(sensitivity.stability_region)
    end

    test "handles edge cases at boundaries", %{model: model} do
      # Test at threshold = 0.0
      assert {:ok, sensitivity} = CostModel.threshold_sensitivity(model, 0.0)
      assert sensitivity.current_threshold == 0.0
      {_low, _high} = sensitivity.stability_region
      assert elem(sensitivity.stability_region, 0) >= 0.0

      # Test at threshold = 1.0
      assert {:ok, sensitivity} = CostModel.threshold_sensitivity(model, 1.0)
      assert sensitivity.current_threshold == 1.0
      {_low, _high} = sensitivity.stability_region
      assert elem(sensitivity.stability_region, 1) <= 1.0
    end

    test "validates input parameters", %{model: model} do
      # Invalid threshold
      assert {:error, reason} = CostModel.threshold_sensitivity(model, -0.1)
      assert reason == "Probability must be a float between 0.0 and 1.0"

      assert {:error, reason} = CostModel.threshold_sensitivity(model, 1.1)
      assert reason == "Probability must be a float between 0.0 and 1.0"

      # Invalid delta
      assert {:error, reason} = CostModel.threshold_sensitivity(model, 0.5, -0.01)
      assert reason == "Value must be positive"

      assert {:error, reason} = CostModel.threshold_sensitivity(model, 0.5, 0)
      assert reason == "Value must be positive"
    end
  end

  describe "update_costs/2" do
    setup do
      initial_impact = %{
        false_negative: %{financial_loss: 10_000, regulatory_fine: 5_000, reputation_damage: 2_000},
        false_positive: %{operational_cost: 1_000, investigation_cost: 500, resource_allocation: 250}
      }

      {:ok, model} = CostModel.from_business_impact(initial_impact)
      %{model: model}
    end

    test "updates costs successfully", %{model: model} do
      new_impact = %{
        false_negative: %{financial_loss: 20_000, regulatory_fine: 10_000, reputation_damage: 5_000},
        false_positive: %{operational_cost: 2_000, investigation_cost: 1_000, resource_allocation: 500}
      }

      assert {:ok, updated_model} = CostModel.update_costs(model, new_impact)

      assert updated_model.cost_fn == 35_000.0
      assert updated_model.cost_fp == 3_500.0
      assert updated_model.fn_components == new_impact.false_negative
      assert updated_model.fp_components == new_impact.false_positive
      assert %DateTime{} = updated_model.created_at
    end

    test "preserves model structure", %{model: model} do
      new_impact = %{
        false_negative: %{financial_loss: 15_000, regulatory_fine: 7_500, reputation_damage: 3_000},
        false_positive: %{operational_cost: 1_500, investigation_cost: 750, resource_allocation: 375}
      }

      {:ok, updated_model} = CostModel.update_costs(model, new_impact)

      # Structure should be preserved
      assert is_struct(updated_model, CostModel)
      assert is_float(updated_model.cost_fn)
      assert is_float(updated_model.cost_fp)
      assert is_map(updated_model.metadata)
    end
  end

  describe "compare_models/2" do
    test "compares two similar cost models" do
      impact1 = %{
        false_negative: %{financial_loss: 10_000, regulatory_fine: 5_000, reputation_damage: 2_000},
        false_positive: %{operational_cost: 1_000, investigation_cost: 500, resource_allocation: 250}
      }

      impact2 = %{
        false_negative: %{financial_loss: 15_000, regulatory_fine: 7_500, reputation_damage: 3_000},
        false_positive: %{operational_cost: 2_000, investigation_cost: 1_000, resource_allocation: 500}
      }

      {:ok, model1} = CostModel.from_business_impact(impact1)
      {:ok, model2} = CostModel.from_business_impact(impact2)

      comparison = CostModel.compare_models(model1, model2)

      assert is_number(comparison.threshold_shift)
      assert is_number(comparison.cost_ratio_change)
      assert is_number(comparison.total_cost_change)
      assert comparison.impact_assessment in [:minimal_impact, :moderate_impact, :significant_impact, :major_impact]

      # Both models should have higher costs in model2, but similar ratios
      # Total costs increased
      assert comparison.total_cost_change > 0
    end

    test "compares models with dramatically different cost structures" do
      # Model 1: FN costs dominate
      impact1 = %{
        false_negative: %{financial_loss: 100_000, regulatory_fine: 50_000, reputation_damage: 25_000},
        false_positive: %{operational_cost: 1_000, investigation_cost: 500, resource_allocation: 250}
      }

      # Model 2: FP costs dominate
      impact2 = %{
        false_negative: %{financial_loss: 5_000, regulatory_fine: 2_500, reputation_damage: 1_250},
        false_positive: %{operational_cost: 50_000, investigation_cost: 25_000, resource_allocation: 12_500}
      }

      {:ok, model1} = CostModel.from_business_impact(impact1)
      {:ok, model2} = CostModel.from_business_impact(impact2)

      comparison = CostModel.compare_models(model1, model2)

      # Should show major structural changes
      # Dramatic threshold change
      assert abs(comparison.threshold_shift) > 0.5
      assert comparison.impact_assessment in [:significant_impact, :major_impact]

      # Threshold should flip dramatically
      # Low (FP cheap relative to FN)
      threshold1 = CostModel.bayes_threshold(model1)
      # High (FP expensive relative to FN)
      threshold2 = CostModel.bayes_threshold(model2)
      assert threshold2 > threshold1
    end

    test "compares identical models" do
      impact = %{
        false_negative: %{financial_loss: 10_000, regulatory_fine: 5_000, reputation_damage: 2_000},
        false_positive: %{operational_cost: 1_000, investigation_cost: 500, resource_allocation: 250}
      }

      {:ok, model1} = CostModel.from_business_impact(impact)
      {:ok, model2} = CostModel.from_business_impact(impact)

      comparison = CostModel.compare_models(model1, model2)

      assert comparison.threshold_shift == 0.0
      assert comparison.cost_ratio_change == 0.0
      assert comparison.total_cost_change == 0.0
      assert comparison.impact_assessment == :minimal_impact
    end
  end

  # Mathematical properties testing

  describe "mathematical properties" do
    test "Bayes threshold monotonicity with respect to cost ratio" do
      base_fn_cost = 10_000

      # Increase FP costs while keeping FN constant
      fp_costs = [1_000, 5_000, 10_000, 20_000, 50_000]

      thresholds =
        for fp_cost <- fp_costs do
          impact = %{
            false_negative: %{financial_loss: base_fn_cost, regulatory_fine: 0, reputation_damage: 0},
            false_positive: %{operational_cost: fp_cost, investigation_cost: 0, resource_allocation: 0}
          }

          {:ok, model} = CostModel.from_business_impact(impact)
          CostModel.bayes_threshold(model)
        end

      # As FP costs increase, threshold should increase monotonically
      assert thresholds == Enum.sort(thresholds)
    end

    test "cost evaluation symmetry property" do
      impact = %{
        false_negative: %{financial_loss: 10_000, regulatory_fine: 5_000, reputation_damage: 0},
        false_positive: %{operational_cost: 2_000, investigation_cost: 1_000, resource_allocation: 0}
      }

      {:ok, model} = CostModel.from_business_impact(impact)

      # Test symmetry: cost(p, true) + cost(1-p, false) should have specific relationship
      probability = 0.7

      {:ok, positive_assessment} = CostModel.evaluate_decision(model, probability, true)
      {:ok, negative_assessment} = CostModel.evaluate_decision(model, 1 - probability, false)

      # Both should have the same risk type (but different)
      assert positive_assessment.risk_type == :false_positive_risk
      assert negative_assessment.risk_type == :false_negative_risk

      # Expected costs should relate to the probabilities and cost structure
      assert positive_assessment.expected_cost == (1 - probability) * model.cost_fp
      assert negative_assessment.expected_cost == (1 - probability) * model.cost_fn
    end

    test "cost efficiency bounds" do
      impact = %{
        false_negative: %{financial_loss: 50_000, regulatory_fine: 25_000, reputation_damage: 0},
        false_positive: %{operational_cost: 5_000, investigation_cost: 2_500, resource_allocation: 0}
      }

      {:ok, model} = CostModel.from_business_impact(impact)

      # Test various probability and decision combinations
      test_cases = [
        {0.1, true},
        {0.1, false},
        {0.3, true},
        {0.3, false},
        {0.5, true},
        {0.5, false},
        {0.7, true},
        {0.7, false},
        {0.9, true},
        {0.9, false}
      ]

      for {prob, decision} <- test_cases do
        {:ok, assessment} = CostModel.evaluate_decision(model, prob, decision)

        # Cost efficiency should always be between 0 and 1
        assert assessment.cost_efficiency >= 0.0
        assert assessment.cost_efficiency <= 1.0
      end
    end
  end
end
