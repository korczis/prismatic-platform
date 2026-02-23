defmodule AiComplianceAudit.StabilityScorerTest do
  use ExUnit.Case, async: false

  alias AiComplianceAudit.StabilityScorer

  @moduletag :stability_scoring

  describe "assess_stability/3" do
    test "performs comprehensive stability assessment with all dimensions" do
      ai_data = %{
        predictions: Nx.tensor([0.1, 0.3, 0.7, 0.9, 0.2, 0.8]),
        ground_truth: Nx.tensor([0, 0, 1, 1, 0, 1]),
        features: %{
          feature_names: ["engagement", "sentiment", "relevance"],
          feature_importance: [0.5, 0.3, 0.2],
          feature_correlations: %{
            "engagement" => 0.8,
            "sentiment" => 0.6,
            "relevance" => 0.4
          }
        },
        temporal_data: %{
          timestamps: [1, 2, 3, 4, 5, 6],
          performance_over_time: [0.85, 0.87, 0.86, 0.89, 0.88, 0.87]
        },
        performance_metrics: %{
          accuracy: 0.87,
          precision: 0.84,
          recall: 0.90,
          f1_score: 0.87
        }
      }

      system_config = %{
        name: "Content Recommendation System",
        type: :recommendation_engine,
        configuration: %{
          model_type: :neural_network,
          version: "2.1.0",
          parameters: %{learning_rate: 0.01, batch_size: 32}
        },
        operational_parameters: %{
          throughput: 1000,
          latency_ms: 150,
          resource_utilization: 0.75
        },
        assessment_requirements: [:ai_act, :gdpr]
      }

      opts = [
        confidence_level: 0.95,
        depth: :comprehensive,
        frameworks: [:ai_act, :gdpr]
      ]

      {:ok, stability_assessment} = StabilityScorer.assess_stability(ai_data, system_config, opts)

      # Validate comprehensive assessment structure
      assert is_float(stability_assessment.overall_score)

      assert stability_assessment.overall_score >= 0.0 and
               stability_assessment.overall_score <= 1.0

      # Validate all stability dimensions are assessed
      assert Map.has_key?(stability_assessment, :mathematical_stability)
      assert Map.has_key?(stability_assessment, :operational_stability)
      assert Map.has_key?(stability_assessment, :input_sensitivity)
      assert Map.has_key?(stability_assessment, :distribution_stability)
      assert Map.has_key?(stability_assessment, :regulatory_stability)

      # Validate mathematical stability analysis
      math_stability = stability_assessment.mathematical_stability
      assert Map.has_key?(math_stability, :hopf_bifurcation)
      assert Map.has_key?(math_stability, :saddle_node_bifurcation)
      assert Map.has_key?(math_stability, :lyapunov_stability)
      assert Map.has_key?(math_stability, :phase_space_topology)
      assert Map.has_key?(math_stability, :overall_mathematical_score)
      assert is_float(math_stability.overall_mathematical_score)

      # Validate operational stability analysis
      ops_stability = stability_assessment.operational_stability
      assert Map.has_key?(ops_stability, :prediction_consistency)
      assert Map.has_key?(ops_stability, :performance_metrics)
      assert Map.has_key?(ops_stability, :resource_utilization)
      assert Map.has_key?(ops_stability, :error_patterns)
      assert Map.has_key?(ops_stability, :overall_operational_score)
      assert is_float(ops_stability.overall_operational_score)

      # Validate input sensitivity analysis
      input_sensitivity = stability_assessment.input_sensitivity
      assert Map.has_key?(input_sensitivity, :perturbation_sensitivity)
      assert Map.has_key?(input_sensitivity, :adversarial_robustness)
      assert Map.has_key?(input_sensitivity, :feature_importance_stability)
      assert Map.has_key?(input_sensitivity, :boundary_condition_behavior)
      assert Map.has_key?(input_sensitivity, :overall_sensitivity_score)
      assert is_float(input_sensitivity.overall_sensitivity_score)

      # Validate distribution stability analysis
      dist_stability = stability_assessment.distribution_stability
      assert Map.has_key?(dist_stability, :population_drift_stability)
      assert Map.has_key?(dist_stability, :covariate_shift_robustness)
      assert Map.has_key?(dist_stability, :concept_drift_detection)
      assert Map.has_key?(dist_stability, :distribution_adaptation)
      assert Map.has_key?(dist_stability, :overall_distribution_score)
      assert is_float(dist_stability.overall_distribution_score)

      # Validate regulatory stability analysis
      reg_stability = stability_assessment.regulatory_stability
      assert Map.has_key?(reg_stability, :compliance_consistency)
      assert Map.has_key?(reg_stability, :regulatory_requirement_stability)
      assert Map.has_key?(reg_stability, :audit_trail_consistency)
      assert Map.has_key?(reg_stability, :documentation_stability)
      assert Map.has_key?(reg_stability, :overall_regulatory_score)
      assert is_float(reg_stability.overall_regulatory_score)

      # Validate metadata
      assert stability_assessment.confidence_level == 0.95
      assert is_list(stability_assessment.recommendations)
      assert %DateTime{} = stability_assessment.assessment_timestamp
    end

    test "handles different confidence levels correctly" do
      ai_data = generate_minimal_ai_data()
      system_config = generate_minimal_system_config()

      opts_95 = [confidence_level: 0.95]
      opts_99 = [confidence_level: 0.99]

      {:ok, assessment_95} = StabilityScorer.assess_stability(ai_data, system_config, opts_95)
      {:ok, assessment_99} = StabilityScorer.assess_stability(ai_data, system_config, opts_99)

      assert assessment_95.confidence_level == 0.95
      assert assessment_99.confidence_level == 0.99

      # Higher confidence should potentially yield more conservative scores
      # (Implementation detail - this depends on the specific algorithms used)
      assert is_float(assessment_95.overall_score)
      assert is_float(assessment_99.overall_score)
    end

    test "handles different assessment depths" do
      ai_data = generate_minimal_ai_data()
      system_config = generate_minimal_system_config()

      {:ok, standard_assessment} =
        StabilityScorer.assess_stability(ai_data, system_config, depth: :standard)

      {:ok, comprehensive_assessment} =
        StabilityScorer.assess_stability(ai_data, system_config, depth: :comprehensive)

      # Both should have the same structure but potentially different details
      assert Map.has_key?(standard_assessment, :mathematical_stability)
      assert Map.has_key?(comprehensive_assessment, :mathematical_stability)

      # Comprehensive assessment should have more detailed analysis
      assert Map.has_key?(comprehensive_assessment.mathematical_stability, :confidence_bounds)
    end

    test "mathematical stability assessment provides enterprise-grade analysis" do
      ai_data = generate_minimal_ai_data()
      system_config = generate_minimal_system_config()

      {:ok, stability_assessment} = StabilityScorer.assess_stability(ai_data, system_config, [])

      math_stability = stability_assessment.mathematical_stability

      # Validate Hopf bifurcation analysis
      hopf = math_stability.hopf_bifurcation
      assert Map.has_key?(hopf, :analysis)
      assert Map.has_key?(hopf, :stability_regions)
      assert Map.has_key?(hopf, :critical_parameters)
      assert Map.has_key?(hopf, :regulatory_implications)

      # Validate saddle-node bifurcation analysis
      saddle_node = math_stability.saddle_node_bifurcation
      assert Map.has_key?(saddle_node, :analysis)
      assert Map.has_key?(saddle_node, :critical_points)
      assert Map.has_key?(saddle_node, :resilience_metrics)
      assert Map.has_key?(saddle_node, :stability_margins)

      # Validate Lyapunov stability analysis
      lyapunov = math_stability.lyapunov_stability
      assert Map.has_key?(lyapunov, :analysis)
      assert Map.has_key?(lyapunov, :stability_classification)
      assert Map.has_key?(lyapunov, :convergence_rates)
      assert Map.has_key?(lyapunov, :attractor_characterization)

      # Validate phase space analysis
      phase_space = math_stability.phase_space_topology
      assert Map.has_key?(phase_space, :analysis)
      assert Map.has_key?(phase_space, :topological_invariants)
      assert Map.has_key?(phase_space, :basin_of_attraction)
      assert Map.has_key?(phase_space, :structural_stability)

      # Validate assessment rigor
      assert math_stability.assessment_rigor == :enterprise_grade
    end

    test "operational stability assessment covers all operational aspects" do
      ai_data = generate_comprehensive_ai_data()
      system_config = generate_minimal_system_config()

      {:ok, stability_assessment} = StabilityScorer.assess_stability(ai_data, system_config, [])

      ops_stability = stability_assessment.operational_stability

      # Validate prediction consistency analysis
      pred_consistency = ops_stability.prediction_consistency
      assert Map.has_key?(pred_consistency, :analysis)
      assert Map.has_key?(pred_consistency, :temporal_variance)
      assert Map.has_key?(pred_consistency, :consistency_score)
      assert Map.has_key?(pred_consistency, :trend_analysis)

      # Validate performance metrics analysis
      perf_metrics = ops_stability.performance_metrics
      assert Map.has_key?(perf_metrics, :analysis)
      assert Map.has_key?(perf_metrics, :metric_stability_scores)
      assert Map.has_key?(perf_metrics, :degradation_patterns)
      assert Map.has_key?(perf_metrics, :stability_trend)

      # Validate resource utilization analysis
      resource_util = ops_stability.resource_utilization
      assert Map.has_key?(resource_util, :analysis)
      assert Map.has_key?(resource_util, :utilization_patterns)
      assert Map.has_key?(resource_util, :resource_efficiency_stability)
      assert Map.has_key?(resource_util, :scalability_implications)

      # Validate error pattern analysis
      error_patterns = ops_stability.error_patterns
      assert Map.has_key?(error_patterns, :analysis)
      assert Map.has_key?(error_patterns, :error_consistency)
      assert Map.has_key?(error_patterns, :error_trend_stability)
      assert Map.has_key?(error_patterns, :failure_mode_stability)

      assert Map.has_key?(ops_stability, :operational_recommendations)
      assert is_list(ops_stability.operational_recommendations)
    end

    test "input sensitivity assessment provides comprehensive robustness analysis" do
      ai_data = generate_minimal_ai_data()
      system_config = generate_minimal_system_config()

      {:ok, stability_assessment} = StabilityScorer.assess_stability(ai_data, system_config, [])

      input_sensitivity = stability_assessment.input_sensitivity

      # Validate perturbation sensitivity analysis
      perturbation = input_sensitivity.perturbation_sensitivity
      assert Map.has_key?(perturbation, :analysis)
      assert Map.has_key?(perturbation, :sensitivity_metrics)
      assert Map.has_key?(perturbation, :robustness_score)
      assert Map.has_key?(perturbation, :sensitivity_patterns)

      # Validate adversarial robustness analysis
      adversarial = input_sensitivity.adversarial_robustness
      assert Map.has_key?(adversarial, :analysis)
      assert Map.has_key?(adversarial, :robustness_assessment)
      assert Map.has_key?(adversarial, :attack_resistance)
      assert Map.has_key?(adversarial, :vulnerability_profile)

      # Validate feature importance stability
      feature_stability = input_sensitivity.feature_importance_stability
      assert Map.has_key?(feature_stability, :analysis)
      assert Map.has_key?(feature_stability, :importance_consistency)
      assert Map.has_key?(feature_stability, :feature_sensitivity_ranking)
      assert Map.has_key?(feature_stability, :stability_over_time)

      # Validate boundary condition behavior
      boundary_analysis = input_sensitivity.boundary_condition_behavior
      assert Map.has_key?(boundary_analysis, :analysis)
      assert Map.has_key?(boundary_analysis, :boundary_stability)
      assert Map.has_key?(boundary_analysis, :edge_case_performance)
      assert Map.has_key?(boundary_analysis, :operational_boundaries)

      assert Map.has_key?(input_sensitivity, :sensitivity_recommendations)
      assert is_list(input_sensitivity.sensitivity_recommendations)
    end

    test "generates appropriate recommendations based on stability scores" do
      ai_data = generate_minimal_ai_data()
      system_config = generate_minimal_system_config()

      {:ok, stability_assessment} = StabilityScorer.assess_stability(ai_data, system_config, [])

      recommendations = stability_assessment.recommendations

      assert is_list(recommendations)

      # Should have at least base stability monitoring recommendation
      stability_monitoring =
        Enum.find(recommendations, fn rec ->
          rec.category == :stability_monitoring
        end)

      assert stability_monitoring != nil
      assert stability_monitoring.priority == :high
      assert is_binary(stability_monitoring.description)
      assert Map.has_key?(stability_monitoring, :implementation_effort)
      assert Map.has_key?(stability_monitoring, :regulatory_impact)
    end

    test "handles edge cases gracefully" do
      # Minimal data
      minimal_ai_data = %{
        predictions: Nx.tensor([0.5]),
        ground_truth: Nx.tensor([1])
      }

      minimal_system_config = %{
        name: "Minimal System",
        type: :simple
      }

      {:ok, stability_assessment} =
        StabilityScorer.assess_stability(minimal_ai_data, minimal_system_config, [])

      assert is_float(stability_assessment.overall_score)

      assert stability_assessment.overall_score >= 0.0 and
               stability_assessment.overall_score <= 1.0

      assert Map.has_key?(stability_assessment, :mathematical_stability)
    end
  end

  # Helper functions for test data generation

  defp generate_minimal_ai_data do
    %{
      predictions: Nx.tensor([0.2, 0.4, 0.6, 0.8]),
      ground_truth: Nx.tensor([0, 0, 1, 1]),
      features: %{
        feature_names: ["feature1", "feature2"],
        feature_importance: [0.6, 0.4]
      },
      temporal_data: %{
        timestamps: [1, 2, 3, 4],
        performance_over_time: [0.82, 0.84, 0.83, 0.85]
      },
      performance_metrics: %{
        accuracy: 0.82,
        f1_score: 0.79
      }
    }
  end

  defp generate_comprehensive_ai_data do
    %{
      predictions: Nx.tensor([0.1, 0.3, 0.7, 0.9, 0.2, 0.8, 0.4, 0.6]),
      ground_truth: Nx.tensor([0, 0, 1, 1, 0, 1, 0, 1]),
      features: %{
        feature_names: ["engagement", "sentiment", "relevance", "context"],
        feature_importance: [0.4, 0.3, 0.2, 0.1],
        feature_correlations: %{
          "engagement" => 0.8,
          "sentiment" => 0.6,
          "relevance" => 0.4,
          "context" => 0.3
        }
      },
      temporal_data: %{
        timestamps: [1, 2, 3, 4, 5, 6, 7, 8],
        performance_over_time: [0.85, 0.87, 0.86, 0.89, 0.88, 0.87, 0.90, 0.89],
        resource_usage: [0.7, 0.75, 0.73, 0.78, 0.76, 0.74, 0.79, 0.77]
      },
      performance_metrics: %{
        accuracy: 0.87,
        precision: 0.84,
        recall: 0.90,
        f1_score: 0.87,
        auc_roc: 0.92
      }
    }
  end

  defp generate_minimal_system_config do
    %{
      name: "Test AI System",
      type: :classification,
      configuration: %{
        model_type: :neural_network,
        version: "1.0.0"
      },
      operational_parameters: %{
        throughput: 500,
        latency_ms: 200
      }
    }
  end
end
