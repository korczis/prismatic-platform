defmodule AiDrift.Enterprise.CostModelEngineTest do
  use ExUnit.Case, async: true

  alias AiDrift.Enterprise.CostModelEngine
  alias AiDrift.Enterprise.{CostModel, RegulatoryConstraints}

  describe "create/1" do
    test "creates SOX compliance engine with valid configuration" do
      config = %{
        framework: :sox,
        business_impact: %{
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
        },
        confidence_requirements: %{
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.02,
          confidence_level: 0.99
        }
      }

      assert {:ok, engine} = CostModelEngine.create(config)
      assert engine.framework == :sox
      assert engine.id != nil
      assert is_struct(engine.cost_model, CostModel)
      assert is_struct(engine.regulatory_constraints, RegulatoryConstraints)
      assert engine.business_impact == config.business_impact
      assert engine.confidence_requirements == config.confidence_requirements
      assert %DateTime{} = engine.created_at
      assert %DateTime{} = engine.updated_at
    end

    test "creates GDPR compliance engine with stricter requirements" do
      config = %{
        framework: :gdpr,
        business_impact: %{
          false_negative: %{
            financial_loss: 1_000_000,
            regulatory_fine: 20_000_000,
            reputation_damage: 5_000_000
          },
          false_positive: %{
            operational_cost: 10_000,
            investigation_cost: 5_000,
            resource_allocation: 2_000
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.99,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      }

      assert {:ok, engine} = CostModelEngine.create(config)
      assert engine.framework == :gdpr
      assert engine.confidence_requirements.minimum_threshold >= 0.99
      assert engine.confidence_requirements.uncertainty_tolerance <= 0.01
    end

    test "creates Basel III compliance engine with banking requirements" do
      config = %{
        framework: :basel_iii,
        business_impact: %{
          false_negative: %{
            financial_loss: 10_000_000,
            regulatory_fine: 50_000_000,
            reputation_damage: 15_000_000
          },
          false_positive: %{
            operational_cost: 25_000,
            investigation_cost: 15_000,
            resource_allocation: 10_000
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.975,
          uncertainty_tolerance: 0.015,
          confidence_level: 0.995
        }
      }

      assert {:ok, engine} = CostModelEngine.create(config)
      assert engine.framework == :basel_iii
      assert engine.confidence_requirements.minimum_threshold >= 0.975
    end

    test "creates custom framework engine with user-defined requirements" do
      config = %{
        framework: :custom,
        business_impact: %{
          false_negative: %{
            financial_loss: 10_000,
            regulatory_fine: 5_000,
            reputation_damage: 2_000
          },
          false_positive: %{
            operational_cost: 1_000,
            investigation_cost: 500,
            resource_allocation: 250
          }
        },
        confidence_requirements: %{
          minimum_threshold: 0.85,
          uncertainty_tolerance: 0.05,
          confidence_level: 0.95
        },
        metadata: %{
          organization: "Test Corp",
          policy_version: "v1.0"
        }
      }

      assert {:ok, engine} = CostModelEngine.create(config)
      assert engine.framework == :custom
      assert engine.metadata.organization == "Test Corp"
      assert engine.metadata.policy_version == "v1.0"
    end

    test "fails with invalid framework" do
      config = %{
        framework: :invalid_framework,
        business_impact: valid_business_impact(),
        confidence_requirements: valid_confidence_requirements()
      }

      assert {:error, reason} = CostModelEngine.create(config)
      assert reason =~ "Unknown regulatory framework"
    end

    test "fails with SOX threshold below minimum" do
      config = %{
        framework: :sox,
        business_impact: valid_business_impact(),
        confidence_requirements: %{
          # Below SOX minimum of 0.95
          minimum_threshold: 0.90,
          uncertainty_tolerance: 0.02,
          confidence_level: 0.99
        }
      }

      assert {:error, reason} = CostModelEngine.create(config)
      assert reason =~ "SOX requires minimum threshold of 0.95 or higher"
    end

    test "fails with GDPR threshold below minimum" do
      config = %{
        framework: :gdpr,
        business_impact: valid_business_impact(),
        confidence_requirements: %{
          # Below GDPR minimum of 0.99
          minimum_threshold: 0.95,
          uncertainty_tolerance: 0.01,
          confidence_level: 0.999
        }
      }

      assert {:error, reason} = CostModelEngine.create(config)
      assert reason =~ "GDPR requires minimum threshold of 0.99 or higher"
    end
  end

  describe "derive_threshold/2" do
    setup do
      {:ok, engine} =
        CostModelEngine.create(%{
          framework: :sox,
          business_impact: %{
            false_negative: %{
              financial_loss: 100_000,
              regulatory_fine: 200_000,
              reputation_damage: 50_000
            },
            false_positive: %{
              operational_cost: 10_000,
              investigation_cost: 5_000,
              resource_allocation: 2_000
            }
          },
          confidence_requirements: %{
            minimum_threshold: 0.95,
            uncertainty_tolerance: 0.02,
            confidence_level: 0.99
          }
        })

      calibration_data = %{
        calibration_data: %{method: :platt, params: %{a: 1.0, b: 0.0}},
        population_stats: %{base_rate: 0.1, sample_size: 1000}
      }

      %{engine: engine, calibration_data: calibration_data}
    end

    test "derives Bayes optimal threshold", %{engine: engine, calibration_data: calibration_data} do
      assert {:ok, result} = CostModelEngine.derive_threshold(engine, calibration_data)

      # Bayes optimal: cost_fp / (cost_fp + cost_fn) = 17000 / (17000 + 350000) ≈ 0.046
      expected_bayes = 17_000 / (17_000 + 350_000)
      assert_in_delta result.optimal_threshold, expected_bayes, 0.001

      # SOX regulatory floor should be 0.95
      assert result.regulatory_floor == 0.95

      # Final threshold should be max of Bayes and regulatory floor
      assert result.final_threshold == 0.95
      assert result.final_threshold >= result.optimal_threshold
      assert result.final_threshold >= result.regulatory_floor
    end

    test "includes cost breakdown", %{engine: engine, calibration_data: calibration_data} do
      assert {:ok, result} = CostModelEngine.derive_threshold(engine, calibration_data)

      assert is_map(result.cost_breakdown)
      assert is_number(result.cost_breakdown.expected_cost)
      assert is_number(result.cost_breakdown.false_positive_cost)
      assert is_number(result.cost_breakdown.false_negative_cost)
      assert is_number(result.cost_breakdown.threshold_sensitivity)
    end

    test "includes derivation metadata", %{engine: engine, calibration_data: calibration_data} do
      assert {:ok, result} = CostModelEngine.derive_threshold(engine, calibration_data)

      assert result.derivation_metadata.framework == :sox
      assert result.derivation_metadata.derivation_method == "bayes_with_regulatory_constraints"
      assert result.derivation_metadata.engine_id == engine.id
      assert %DateTime{} = result.derivation_metadata.timestamp
    end

    test "applies uncertainty adjustment", %{engine: engine, calibration_data: calibration_data} do
      assert {:ok, result} = CostModelEngine.derive_threshold(engine, calibration_data)

      # Uncertainty adjustment should be positive (conservative)
      assert result.uncertainty_adjustment > 0
      assert result.uncertainty_adjustment <= engine.confidence_requirements.uncertainty_tolerance
    end

    test "handles high false positive costs", %{calibration_data: calibration_data} do
      # Create engine where false positives are very expensive
      {:ok, engine} =
        CostModelEngine.create(%{
          framework: :custom,
          business_impact: %{
            false_negative: %{financial_loss: 10_000, regulatory_fine: 0, reputation_damage: 0},
            false_positive: %{operational_cost: 100_000, investigation_cost: 50_000, resource_allocation: 0}
          },
          confidence_requirements: %{minimum_threshold: 0.5, uncertainty_tolerance: 0.05, confidence_level: 0.95}
        })

      assert {:ok, result} = CostModelEngine.derive_threshold(engine, calibration_data)

      # With high FP costs, Bayes threshold should be high
      # Bayes = 150000 / (150000 + 10000) = 0.9375
      assert result.optimal_threshold > 0.9
    end
  end

  describe "evaluate_decision/2" do
    setup do
      {:ok, engine} =
        CostModelEngine.create(%{
          framework: :sox,
          business_impact: %{
            false_negative: %{financial_loss: 100_000, regulatory_fine: 50_000, reputation_damage: 25_000},
            false_positive: %{operational_cost: 5_000, investigation_cost: 2_000, resource_allocation: 1_000}
          },
          confidence_requirements: %{minimum_threshold: 0.95, uncertainty_tolerance: 0.02, confidence_level: 0.99}
        })

      %{engine: engine}
    end

    test "evaluates high-confidence positive decision", %{engine: engine} do
      decision_input = %{
        probability: 0.98,
        threshold: 0.95,
        case_metadata: %{case_id: "TEST_001", timestamp: DateTime.utc_now()}
      }

      assert {:ok, result} = CostModelEngine.evaluate_decision(engine, decision_input)

      # Above threshold
      assert result.decision == true
      assert result.probability == 0.98
      assert result.threshold == 0.95
      assert result.cost_assessment.risk_type == :false_positive_risk
      # Low FP risk
      assert result.cost_assessment.expected_cost < 1000
      assert result.confidence_assessment.meets_minimum == true
      # No violations
      assert result.regulatory_notes == []
    end

    test "evaluates low-confidence negative decision", %{engine: engine} do
      decision_input = %{
        probability: 0.60,
        threshold: 0.95,
        case_metadata: %{case_id: "TEST_002", timestamp: DateTime.utc_now()}
      }

      assert {:ok, result} = CostModelEngine.evaluate_decision(engine, decision_input)

      # Below threshold
      assert result.decision == false
      assert result.cost_assessment.risk_type == :false_negative_risk
      # High FN risk (0.6 * 175000)
      assert result.cost_assessment.expected_cost > 50_000
      assert result.confidence_assessment.meets_minimum == false
      # Has violations
      assert result.regulatory_notes != []
    end

    test "evaluates borderline decision at threshold", %{engine: engine} do
      decision_input = %{
        # Exactly at threshold
        probability: 0.95,
        threshold: 0.95,
        case_metadata: %{case_id: "TEST_003", timestamp: DateTime.utc_now()}
      }

      assert {:ok, result} = CostModelEngine.evaluate_decision(engine, decision_input)

      # At threshold counts as positive
      assert result.decision == true
      assert result.confidence_assessment.meets_minimum == true
      # Minimal FP risk
      assert result.cost_assessment.expected_cost < 1000
    end

    test "includes comprehensive cost assessment", %{engine: engine} do
      decision_input = %{
        probability: 0.85,
        threshold: 0.95,
        case_metadata: %{}
      }

      assert {:ok, result} = CostModelEngine.evaluate_decision(engine, decision_input)

      cost_assessment = result.cost_assessment
      assert is_number(cost_assessment.expected_cost)
      assert is_number(cost_assessment.cost_efficiency)
      assert cost_assessment.risk_type in [:false_positive_risk, :false_negative_risk]

      assert is_map(cost_assessment.cost_breakdown)
      assert is_number(cost_assessment.cost_breakdown.false_positive_exposure)
      assert is_number(cost_assessment.cost_breakdown.false_negative_exposure)
    end

    test "includes decision metadata", %{engine: engine} do
      case_metadata = %{case_id: "CASE_123", timestamp: DateTime.utc_now(), case_type: "financial_risk"}

      decision_input = %{
        probability: 0.92,
        threshold: 0.95,
        case_metadata: case_metadata
      }

      assert {:ok, result} = CostModelEngine.evaluate_decision(engine, decision_input)

      assert result.decision_metadata.engine_id == engine.id
      assert result.decision_metadata.case_metadata == case_metadata
      assert %DateTime{} = result.decision_metadata.timestamp
      assert result.framework == :sox
    end

    test "validates probability bounds", %{engine: engine} do
      # Test invalid probabilities
      invalid_inputs = [
        %{probability: -0.1, threshold: 0.95},
        %{probability: 1.1, threshold: 0.95},
        %{probability: "0.5", threshold: 0.95}
      ]

      for input <- invalid_inputs do
        assert {:error, reason} = CostModelEngine.evaluate_decision(engine, input)
        assert reason =~ "Probability must be"
      end
    end
  end

  describe "update_business_impact/2" do
    setup do
      {:ok, engine} =
        CostModelEngine.create(%{
          framework: :sox,
          business_impact: valid_business_impact(),
          confidence_requirements: valid_confidence_requirements()
        })

      %{engine: engine}
    end

    test "updates business impact successfully", %{engine: engine} do
      new_impact = %{
        false_negative: %{
          # Increased
          financial_loss: 200_000,
          # Increased
          regulatory_fine: 150_000,
          # Increased
          reputation_damage: 75_000
        },
        false_positive: %{
          # Increased
          operational_cost: 7_500,
          # Increased
          investigation_cost: 3_000,
          # Increased
          resource_allocation: 1_500
        }
      }

      assert {:ok, updated_engine} = CostModelEngine.update_business_impact(engine, new_impact)

      assert updated_engine.business_impact == new_impact
      # Sum of FN costs
      assert updated_engine.cost_model.cost_fn == 425_000
      # Sum of FP costs
      assert updated_engine.cost_model.cost_fp == 12_000
      assert updated_engine.updated_at != engine.updated_at
      # Same engine ID
      assert updated_engine.id == engine.id
      # Same framework
      assert updated_engine.framework == engine.framework
    end

    test "validates framework compatibility with new costs", %{engine: engine} do
      # For SOX, minimum threshold must be >= 0.95
      # This should still be valid since the engine already has proper confidence requirements
      new_impact = %{
        false_negative: %{financial_loss: 10, regulatory_fine: 10, reputation_damage: 10},
        false_positive: %{operational_cost: 10, investigation_cost: 10, resource_allocation: 10}
      }

      assert {:ok, updated_engine} = CostModelEngine.update_business_impact(engine, new_impact)
      assert updated_engine.business_impact == new_impact
    end

    test "maintains regulatory constraints", %{engine: engine} do
      new_impact = %{
        false_negative: %{financial_loss: 300_000, regulatory_fine: 100_000, reputation_damage: 50_000},
        false_positive: %{operational_cost: 20_000, investigation_cost: 10_000, resource_allocation: 5_000}
      }

      assert {:ok, updated_engine} = CostModelEngine.update_business_impact(engine, new_impact)

      # Regulatory constraints should remain the same
      assert updated_engine.regulatory_constraints.minimum_threshold ==
               engine.regulatory_constraints.minimum_threshold

      assert updated_engine.confidence_requirements == engine.confidence_requirements
    end
  end

  # Helper functions for test setup

  defp valid_business_impact do
    %{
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
    }
  end

  defp valid_confidence_requirements do
    %{
      minimum_threshold: 0.95,
      uncertainty_tolerance: 0.02,
      confidence_level: 0.99
    }
  end

  # Property-based tests for mathematical properties

  describe "mathematical properties" do
    test "Bayes threshold is always between 0 and 1" do
      # Test with various cost combinations
      cost_combinations = [
        {1, 1},
        {1, 10},
        {10, 1},
        {100, 1},
        {1, 100},
        {1000, 1},
        {1, 1000},
        {50_000, 10_000}
      ]

      for {cost_fn, cost_fp} <- cost_combinations do
        business_impact = %{
          false_negative: %{financial_loss: cost_fn, regulatory_fine: 0, reputation_damage: 0},
          false_positive: %{operational_cost: cost_fp, investigation_cost: 0, resource_allocation: 0}
        }

        {:ok, engine} =
          CostModelEngine.create(%{
            framework: :custom,
            business_impact: business_impact,
            confidence_requirements: %{minimum_threshold: 0.5, uncertainty_tolerance: 0.1, confidence_level: 0.9}
          })

        {:ok, result} = CostModelEngine.derive_threshold(engine, %{})

        assert result.optimal_threshold >= 0.0
        assert result.optimal_threshold <= 1.0

        # Verify Bayes formula: threshold = cost_fp / (cost_fp + cost_fn)
        expected = cost_fp / (cost_fp + cost_fn)
        assert_in_delta result.optimal_threshold, expected, 0.001
      end
    end

    test "regulatory floor is always respected" do
      frameworks = [:sox, :gdpr, :basel_iii, :iso_27001, :pci_dss, :hipaa]

      for framework <- frameworks do
        # Use very low costs to ensure Bayes threshold would be low
        business_impact = %{
          false_negative: %{financial_loss: 1, regulatory_fine: 0, reputation_damage: 0},
          false_positive: %{operational_cost: 1000, investigation_cost: 0, resource_allocation: 0}
        }

        confidence_reqs =
          case framework do
            :sox -> %{minimum_threshold: 0.95, uncertainty_tolerance: 0.02, confidence_level: 0.99}
            :gdpr -> %{minimum_threshold: 0.99, uncertainty_tolerance: 0.01, confidence_level: 0.999}
            :basel_iii -> %{minimum_threshold: 0.975, uncertainty_tolerance: 0.015, confidence_level: 0.995}
            :iso_27001 -> %{minimum_threshold: 0.95, uncertainty_tolerance: 0.02, confidence_level: 0.99}
            :pci_dss -> %{minimum_threshold: 0.98, uncertainty_tolerance: 0.015, confidence_level: 0.99}
            :hipaa -> %{minimum_threshold: 0.99, uncertainty_tolerance: 0.01, confidence_level: 0.999}
          end

        {:ok, engine} =
          CostModelEngine.create(%{
            framework: framework,
            business_impact: business_impact,
            confidence_requirements: confidence_reqs
          })

        {:ok, result} = CostModelEngine.derive_threshold(engine, %{})

        # Final threshold must meet or exceed regulatory floor
        assert result.final_threshold >= result.regulatory_floor
        assert result.final_threshold >= confidence_reqs.minimum_threshold
      end
    end

    test "cost monotonicity: higher FN costs lead to lower thresholds (when not constrained by regulatory floor)" do
      base_fp_cost = 10_000

      fn_costs = [1_000, 5_000, 10_000, 50_000]

      thresholds =
        for fn_cost <- fn_costs do
          business_impact = %{
            false_negative: %{financial_loss: fn_cost, regulatory_fine: 0, reputation_damage: 0},
            false_positive: %{operational_cost: base_fp_cost, investigation_cost: 0, resource_allocation: 0}
          }

          {:ok, engine} =
            CostModelEngine.create(%{
              # No regulatory floor
              framework: :custom,
              business_impact: business_impact,
              confidence_requirements: %{minimum_threshold: 0.1, uncertainty_tolerance: 0.1, confidence_level: 0.9}
            })

          {:ok, result} = CostModelEngine.derive_threshold(engine, %{})
          result.optimal_threshold
        end

      # As FN costs increase, optimal threshold should decrease (more sensitive to catch positives)
      assert thresholds == Enum.sort(thresholds, :desc)
    end
  end
end
