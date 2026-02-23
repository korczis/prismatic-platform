defmodule AiComplianceAudit.AuditOrchestratorTest do
  @moduledoc """
  Comprehensive tests for AI Compliance Audit Orchestrator leveraging Prismatic Platform capabilities.

  These tests validate the sophisticated orchestrator that uses:
  - PrismaticAlgorithms.Calibration for model calibration assessment
  - PrismaticAlgorithms.Drift for drift detection
  - PrismaticAlgorithms.Uncertainty for uncertainty quantification
  - PrismaticCore.MonteCarlo for risk assessment
  - PrismaticCore.Schema.ValidationChain for validation workflows
  - PrismaticCore.Bifurcation for stability analysis
  """

  use ExUnit.Case, async: false

  alias AiComplianceAudit.AuditOrchestrator

  @moduletag :integration

  describe "execute_compliance_audit/3" do
    test "executes comprehensive audit for enterprise client with all frameworks" do
      audit_config = %{
        client: "Test Enterprise Corp",
        frameworks: [:ai_act, :nis2, :zkb, :gdpr],
        ai_systems: [
          %{name: "ML Classifier", type: :high_risk, domain: :finance},
          %{name: "Recommendation Engine", type: :limited_risk, domain: :media}
        ],
        assessment_level: :comprehensive,
        timeline_days: 28
      }

      ai_data = %{
        predictions: generate_test_predictions(),
        ground_truth: generate_test_ground_truth(),
        feature_data: generate_test_features(),
        model_metadata: generate_test_metadata(),
        historical_performance: generate_test_metrics()
      }

      {:ok, audit_result} = AuditOrchestrator.execute_compliance_audit(audit_config, ai_data)

      # Validate overall structure
      assert is_float(audit_result.overall_score)
      assert audit_result.overall_score >= 0.0 and audit_result.overall_score <= 1.0
      assert audit_result.compliance_status in [:compliant, :non_compliant, :partially_compliant]
      assert is_integer(audit_result.monetary_valuation)
      assert audit_result.monetary_valuation > 0

      # Validate framework scores
      assert Map.has_key?(audit_result.framework_scores, :ai_act)
      assert Map.has_key?(audit_result.framework_scores, :nis2)
      assert Map.has_key?(audit_result.framework_scores, :zkb)
      assert Map.has_key?(audit_result.framework_scores, :gdpr)

      # Validate sophisticated analysis components
      assert Map.has_key?(audit_result, :calibration_metrics)
      assert Map.has_key?(audit_result, :drift_analysis)
      assert Map.has_key?(audit_result, :uncertainty_bounds)
      assert Map.has_key?(audit_result, :risk_assessment)
      assert Map.has_key?(audit_result, :bifurcation_stability)

      # Validate executive deliverables
      assert is_binary(audit_result.executive_summary)
      assert is_binary(audit_result.detailed_report)
      assert is_list(audit_result.recommendations)
    end

    test "handles single framework assessment efficiently" do
      audit_config = %{
        client: "AI Act Only Corp",
        frameworks: [:ai_act],
        ai_systems: [%{name: "Single ML Model", type: :high_risk, domain: :healthcare}],
        assessment_level: :standard,
        timeline_days: 14
      }

      ai_data = generate_minimal_ai_data()

      {:ok, audit_result} = AuditOrchestrator.execute_compliance_audit(audit_config, ai_data)

      assert Map.has_key?(audit_result.framework_scores, :ai_act)
      refute Map.has_key?(audit_result.framework_scores, :nis2)
      refute Map.has_key?(audit_result.framework_scores, :zkb)

      # Should still include all sophisticated analysis
      assert Map.has_key?(audit_result, :calibration_metrics)
      assert Map.has_key?(audit_result, :drift_analysis)
      assert Map.has_key?(audit_result, :uncertainty_bounds)
      assert Map.has_key?(audit_result, :risk_assessment)
    end

    test "validates input parameters strictly" do
      # Missing required client field
      invalid_config = %{
        frameworks: [:ai_act],
        ai_systems: [],
        assessment_level: :basic,
        timeline_days: 7
      }

      ai_data = generate_minimal_ai_data()

      assert {:error, _reason} =
               AuditOrchestrator.execute_compliance_audit(invalid_config, ai_data)
    end

    test "handles empty AI systems list gracefully" do
      audit_config = %{
        client: "Minimal Corp",
        frameworks: [:gdpr],
        ai_systems: [],
        assessment_level: :basic,
        timeline_days: 7
      }

      ai_data = generate_minimal_ai_data()

      {:ok, audit_result} = AuditOrchestrator.execute_compliance_audit(audit_config, ai_data)

      assert is_map(audit_result)
      assert audit_result.overall_score >= 0.0
    end
  end

  describe "setup_validation_chain/2" do
    test "creates enterprise-grade validation chain with L8 consciousness" do
      audit_config = %{
        client: "ValidationChain Test Corp",
        frameworks: [:ai_act, :nis2],
        ai_systems: [%{name: "Test System"}],
        assessment_level: :comprehensive,
        timeline_days: 28
      }

      {:ok, validation_chain} = AuditOrchestrator.setup_validation_chain(audit_config, [])

      assert validation_chain.chain_name == "AI Compliance Assessment - ValidationChain Test Corp"
      assert validation_chain.consciousness_level == :l8_epistemic_resonance
      assert is_map(validation_chain.dependency_graph)
      assert is_list(validation_chain.execution_order)
      assert validation_chain.total_steps > 0
      assert validation_chain.chain_data.client == "ValidationChain Test Corp"
    end

    test "builds sophisticated dependency graph for multiple frameworks" do
      audit_config = %{
        client: "Dependency Test Corp",
        frameworks: [:ai_act, :nis2, :zkb, :gdpr],
        ai_systems: [%{name: "Complex System"}],
        assessment_level: :enterprise,
        timeline_days: 35
      }

      {:ok, validation_chain} = AuditOrchestrator.setup_validation_chain(audit_config, [])

      dependency_graph = validation_chain.dependency_graph

      # Validate base dependencies exist
      assert Map.has_key?(dependency_graph, :data_quality_assessment)
      assert Map.has_key?(dependency_graph, :model_validation)
      assert Map.has_key?(dependency_graph, :calibration_analysis)
      assert Map.has_key?(dependency_graph, :drift_detection)
      assert Map.has_key?(dependency_graph, :uncertainty_quantification)
      assert Map.has_key?(dependency_graph, :risk_assessment)
      assert Map.has_key?(dependency_graph, :compliance_mapping)

      # Validate framework-specific dependencies are added
      assert Map.has_key?(dependency_graph, :ai_act_risk_classification)
      assert Map.has_key?(dependency_graph, :nis2_incident_response)
      assert Map.has_key?(dependency_graph, :zkb_security_measures)

      # Validate dependencies are lists
      assert is_list(dependency_graph[:data_quality_assessment])
      assert is_list(dependency_graph[:compliance_mapping])
    end
  end

  describe "analyze_ai_signals/2" do
    test "processes AI signals using sophisticated mycelial routing" do
      ai_data = %{
        predictions: generate_test_predictions(),
        confidence_scores: generate_test_confidence_scores(),
        feature_importance: generate_test_feature_importance(),
        decision_paths: generate_test_decision_paths()
      }

      {:ok, signal_analysis} = AuditOrchestrator.analyze_ai_signals(ai_data, [])

      assert Map.has_key?(signal_analysis, :raw_signals)
      assert Map.has_key?(signal_analysis, :processed_signals)
      assert Map.has_key?(signal_analysis, :signal_quality)
      assert Map.has_key?(signal_analysis, :routing_metadata)
      assert Map.has_key?(signal_analysis, :processing_timestamp)

      # Validate signal quality metrics
      assert is_map(signal_analysis.signal_quality)
      assert Map.has_key?(signal_analysis.signal_quality, :quality_score)

      # Validate routing metadata
      assert is_map(signal_analysis.routing_metadata)
      assert Map.has_key?(signal_analysis.routing_metadata, :routing_efficiency)
    end
  end

  describe "assess_model_calibration/2" do
    test "performs comprehensive calibration assessment using PrismaticAlgorithms.Calibration" do
      signal_analysis = %{
        processed_signals: %{
          predictions: Nx.tensor([0.1, 0.3, 0.7, 0.9]),
          ground_truth: Nx.tensor([0, 0, 1, 1])
        }
      }

      {:ok, calibration_assessment} =
        AuditOrchestrator.assess_model_calibration(signal_analysis, [])

      # Validate Platt scaling results
      assert Map.has_key?(calibration_assessment, :platt_scaling)
      platt = calibration_assessment.platt_scaling
      assert Map.has_key?(platt, :parameters)
      assert Map.has_key?(platt.parameters, :a)
      assert Map.has_key?(platt.parameters, :b)
      assert Map.has_key?(platt, :calibrated_probabilities)
      assert platt.method == :platt_newton_raphson

      # Validate isotonic regression results
      assert Map.has_key?(calibration_assessment, :isotonic_regression)
      isotonic = calibration_assessment.isotonic_regression
      assert Map.has_key?(isotonic, :thresholds)
      assert Map.has_key?(isotonic, :values)
      assert Map.has_key?(isotonic, :calibrated_probabilities)
      assert isotonic.method == :pool_adjacent_violators

      # Validate calibration metrics (ECE)
      assert Map.has_key?(calibration_assessment, :calibration_metrics)
      metrics = calibration_assessment.calibration_metrics
      assert Map.has_key?(metrics, :expected_calibration_error)
      assert Map.has_key?(metrics, :bin_accuracies)
      assert Map.has_key?(metrics, :bin_confidences)

      # Validate compliance assessment
      assert Map.has_key?(calibration_assessment, :compliance_rating)

      assert calibration_assessment.compliance_rating in [
               :compliant,
               :non_compliant,
               :partially_compliant
             ]

      # Validate recommendations
      assert Map.has_key?(calibration_assessment, :recommendations)
      assert is_list(calibration_assessment.recommendations)
    end
  end

  describe "detect_model_drift/2" do
    test "performs sophisticated drift detection using PrismaticAlgorithms.Drift" do
      signal_analysis = %{
        processed_signals: %{
          baseline_distribution: Nx.tensor([0.2, 0.3, 0.3, 0.2]),
          current_distribution: Nx.tensor([0.1, 0.4, 0.4, 0.1])
        }
      }

      {:ok, drift_analysis} = AuditOrchestrator.detect_model_drift(signal_analysis, [])

      # Validate Population Stability Index
      assert Map.has_key?(drift_analysis, :population_stability_index)
      psi = drift_analysis.population_stability_index
      assert Map.has_key?(psi, :score)
      assert Map.has_key?(psi, :interpretation)
      assert Map.has_key?(psi, :compliance_level)
      assert is_float(psi.score)

      # Validate KL Divergence analysis
      assert Map.has_key?(drift_analysis, :kl_divergence)
      kl = drift_analysis.kl_divergence
      assert Map.has_key?(kl, :score)
      assert Map.has_key?(kl, :bidirectional_analysis)
      assert Map.has_key?(kl, :temporal_evolution)

      # Validate drift severity classification
      assert Map.has_key?(drift_analysis, :drift_severity)
      assert drift_analysis.drift_severity in [:low, :moderate, :high, :critical]

      # Validate regulatory impact assessment
      assert Map.has_key?(drift_analysis, :regulatory_impact)
      assert is_map(drift_analysis.regulatory_impact)

      # Validate monitoring recommendations
      assert Map.has_key?(drift_analysis, :monitoring_recommendations)
      assert is_list(drift_analysis.monitoring_recommendations)
    end
  end

  describe "quantify_uncertainty/2" do
    test "performs comprehensive uncertainty analysis using PrismaticAlgorithms.Uncertainty" do
      signal_analysis = %{
        processed_signals: %{
          predictions: Nx.tensor([0.1, 0.3, 0.7, 0.9, 0.2, 0.8])
        }
      }

      {:ok, uncertainty_analysis} = AuditOrchestrator.quantify_uncertainty(signal_analysis, [])

      # Validate bootstrap analysis
      assert Map.has_key?(uncertainty_analysis, :bootstrap_analysis)
      bootstrap = uncertainty_analysis.bootstrap_analysis
      assert Map.has_key?(bootstrap, :variance)
      assert Map.has_key?(bootstrap, :standard_error)
      assert Map.has_key?(bootstrap, :confidence_level)
      assert bootstrap.confidence_level == 0.95

      # Validate confidence intervals
      assert Map.has_key?(uncertainty_analysis, :confidence_intervals)
      ci = uncertainty_analysis.confidence_intervals
      assert Map.has_key?(ci, :intervals)
      assert Map.has_key?(ci, :coverage_probability)
      assert Map.has_key?(ci, :method)
      assert ci.method == :conformal_prediction

      # Validate uncertainty decomposition
      assert Map.has_key?(uncertainty_analysis, :uncertainty_decomposition)

      # Validate regulatory assessment
      assert Map.has_key?(uncertainty_analysis, :regulatory_uncertainty_assessment)
      assert Map.has_key?(uncertainty_analysis, :uncertainty_compliance_rating)

      # Validate recommendations
      assert Map.has_key?(uncertainty_analysis, :recommendations)
      assert is_list(uncertainty_analysis.recommendations)
    end
  end

  describe "perform_risk_assessment/2" do
    test "executes Monte Carlo risk modeling using PrismaticCore.MonteCarlo" do
      signal_analysis = %{
        processed_signals: %{
          risk_indicators: %{
            compliance_risk: 0.2,
            operational_risk: 0.15,
            reputational_risk: 0.1
          }
        }
      }

      {:ok, risk_assessment} = AuditOrchestrator.perform_risk_assessment(signal_analysis, [])

      # Validate Monte Carlo simulation results
      assert Map.has_key?(risk_assessment, :monte_carlo_simulation)
      mc = risk_assessment.monte_carlo_simulation
      assert Map.has_key?(mc, :samples)
      assert Map.has_key?(mc, :execution_time_ms)
      assert Map.has_key?(mc, :mean_risk)
      assert Map.has_key?(mc, :risk_volatility)
      assert Map.has_key?(mc, :risk_distribution_summary)

      # Validate Value at Risk
      assert Map.has_key?(risk_assessment, :value_at_risk)
      var = risk_assessment.value_at_risk
      assert Map.has_key?(var, :var_95)
      assert Map.has_key?(var, :interpretation)
      assert is_float(var.var_95)

      # Validate Expected Shortfall
      assert Map.has_key?(risk_assessment, :expected_shortfall)
      es = risk_assessment.expected_shortfall
      assert Map.has_key?(es, :cvar_95)
      assert Map.has_key?(es, :interpretation)

      # Validate risk classification
      assert Map.has_key?(risk_assessment, :risk_rating)
      assert risk_assessment.risk_rating in [:low, :moderate, :high, :critical]

      # Validate regulatory risk profile
      assert Map.has_key?(risk_assessment, :regulatory_risk_profile)

      # Validate mitigation strategies
      assert Map.has_key?(risk_assessment, :risk_mitigation_strategies)
      assert is_list(risk_assessment.risk_mitigation_strategies)
    end
  end

  describe "assess_system_stability/2" do
    test "performs mathematical stability analysis using PrismaticCore.Bifurcation" do
      signal_analysis = %{
        processed_signals: %{
          system_parameters: %{stability_indicators: [0.8, 0.9, 0.85]}
        }
      }

      {:ok, bifurcation_analysis} = AuditOrchestrator.assess_system_stability(signal_analysis, [])

      # Validate Hopf bifurcation analysis
      assert Map.has_key?(bifurcation_analysis, :hopf_bifurcation)
      hopf = bifurcation_analysis.hopf_bifurcation
      assert Map.has_key?(hopf, :analysis)
      assert Map.has_key?(hopf, :stability_implications)
      assert Map.has_key?(hopf, :regulatory_relevance)

      # Validate Saddle Node bifurcation analysis
      assert Map.has_key?(bifurcation_analysis, :saddle_node_bifurcation)
      saddle = bifurcation_analysis.saddle_node_bifurcation
      assert Map.has_key?(saddle, :analysis)
      assert Map.has_key?(saddle, :critical_points)
      assert Map.has_key?(saddle, :system_resilience)

      # Validate overall stability assessment
      assert Map.has_key?(bifurcation_analysis, :overall_stability)
      stability = bifurcation_analysis.overall_stability
      assert Map.has_key?(stability, :assessment)
      assert Map.has_key?(stability, :stability_rating)
      assert Map.has_key?(stability, :compliance_implications)

      # Validate mathematical foundations documentation
      assert Map.has_key?(bifurcation_analysis, :mathematical_foundations)
      math = bifurcation_analysis.mathematical_foundations
      assert math.analysis_method == "Advanced Bifurcation Theory"
      assert math.mathematical_rigor == :enterprise_grade
      assert math.confidence_level == 0.95

      # Validate recommendations
      assert Map.has_key?(bifurcation_analysis, :recommendations)
      assert is_list(bifurcation_analysis.recommendations)
    end
  end

  # Test helper functions

  defp generate_test_predictions do
    Nx.tensor([0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9])
  end

  defp generate_test_ground_truth do
    Nx.tensor([0, 0, 0, 0, 1, 1, 1, 1, 1])
  end

  defp generate_test_features do
    %{
      feature_names: ["feature_1", "feature_2", "feature_3"],
      feature_importance: [0.4, 0.35, 0.25],
      feature_correlations: [[1.0, 0.2, 0.1], [0.2, 1.0, 0.3], [0.1, 0.3, 1.0]]
    }
  end

  defp generate_test_metadata do
    %{
      model_type: :random_forest,
      model_version: "1.2.3",
      training_date: ~D[2024-01-15],
      hyperparameters: %{n_estimators: 100, max_depth: 10}
    }
  end

  defp generate_test_metrics do
    %{
      accuracy: 0.85,
      precision: 0.82,
      recall: 0.88,
      f1_score: 0.85,
      auc_roc: 0.91
    }
  end

  defp generate_test_confidence_scores do
    [0.9, 0.85, 0.7, 0.6, 0.75, 0.8, 0.9, 0.95, 0.88]
  end

  defp generate_test_feature_importance do
    %{
      feature_1: 0.4,
      feature_2: 0.35,
      feature_3: 0.25
    }
  end

  defp generate_test_decision_paths do
    [
      %{path: [:root, :left, :left], confidence: 0.9},
      %{path: [:root, :right, :left], confidence: 0.85},
      %{path: [:root, :left, :right], confidence: 0.7}
    ]
  end

  defp generate_minimal_ai_data do
    %{
      predictions: generate_test_predictions(),
      ground_truth: generate_test_ground_truth(),
      feature_data: generate_test_features(),
      model_metadata: generate_test_metadata()
    }
  end
end
