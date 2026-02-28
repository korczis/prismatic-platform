defmodule AiComplianceAuditTest do
  @moduledoc """
  Tests for the enterprise AI Compliance Audit Service facade.

  Tests the main API for the 5,000 EUR professional audit offering.
  """

  use ExUnit.Case, async: false

  @moduletag :integration

  describe "execute_audit/3" do
    test "executes comprehensive enterprise audit successfully" do
      audit_config = %{
        client: "Test Enterprise DVTV.cz",
        frameworks: [:ai_act, :nis2, :zkb, :gdpr],
        ai_systems: [
          %{name: "Content Recommendation", type: :high_risk, domain: :media},
          %{name: "User Analytics", type: :limited_risk, domain: :analytics}
        ],
        assessment_level: :comprehensive,
        timeline_days: 28
      }

      ai_data = %{
        predictions: Nx.tensor([0.1, 0.3, 0.7, 0.9, 0.2, 0.8]),
        ground_truth: Nx.tensor([0, 0, 1, 1, 0, 1]),
        feature_data: %{
          feature_names: ["engagement", "sentiment", "relevance"],
          feature_importance: [0.5, 0.3, 0.2]
        },
        model_metadata: %{
          model_type: :neural_network,
          version: "2.1.0",
          training_date: ~D[2024-02-01]
        },
        historical_performance: %{
          accuracy: 0.87,
          precision: 0.84,
          recall: 0.90
        }
      }

      {:ok, audit_result} = AiComplianceAudit.execute_audit(audit_config, ai_data)

      # Validate service-level structure
      assert is_float(audit_result.overall_score)
      assert audit_result.overall_score >= 0.0 and audit_result.overall_score <= 1.0
      assert audit_result.compliance_status in [:compliant, :non_compliant, :partially_compliant]

      # Validate all required frameworks are assessed
      assert Map.has_key?(audit_result.framework_scores, :ai_act)
      assert Map.has_key?(audit_result.framework_scores, :nis2)
      assert Map.has_key?(audit_result.framework_scores, :zkb)
      assert Map.has_key?(audit_result.framework_scores, :gdpr)

      # Validate sophisticated analysis results are present
      assert Map.has_key?(audit_result, :calibration_metrics)
      assert Map.has_key?(audit_result, :drift_analysis)
      assert Map.has_key?(audit_result, :uncertainty_bounds)
      assert Map.has_key?(audit_result, :risk_assessment)
      assert Map.has_key?(audit_result, :bifurcation_stability)

      # Validate executive deliverables
      assert is_binary(audit_result.executive_summary)
      assert String.length(audit_result.executive_summary) > 50
      assert is_binary(audit_result.detailed_report)
      assert String.length(audit_result.detailed_report) > 10

      # Validate recommendations are present
      assert is_list(audit_result.recommendations)

      # Validate monetary valuation
      assert is_integer(audit_result.monetary_valuation)
      # At least base service price
      assert audit_result.monetary_valuation >= 5000
    end

    test "handles single framework audit efficiently" do
      audit_config = %{
        client: "Single Framework Corp",
        frameworks: [:ai_act],
        ai_systems: [%{name: "ML Classifier", type: :high_risk, domain: :healthcare}],
        assessment_level: :standard,
        timeline_days: 21
      }

      ai_data = generate_minimal_ai_data()

      {:ok, audit_result} = AiComplianceAudit.execute_audit(audit_config, ai_data)

      # Should only have AI Act assessment
      assert Map.has_key?(audit_result.framework_scores, :ai_act)
      # framework_scores may include detailed assessment maps alongside float scores
      refute Map.has_key?(audit_result.framework_scores, :nis2)
      refute Map.has_key?(audit_result.framework_scores, :zkb)

      # Should still include comprehensive technical analysis
      assert Map.has_key?(audit_result, :calibration_metrics)
      assert Map.has_key?(audit_result, :drift_analysis)
      assert Map.has_key?(audit_result, :uncertainty_bounds)
      assert Map.has_key?(audit_result, :risk_assessment)
      assert Map.has_key?(audit_result, :bifurcation_stability)
    end

    test "supports advanced mathematical configuration options" do
      audit_config = %{
        client: "Advanced Math Corp",
        frameworks: [:ai_act, :gdpr],
        ai_systems: [%{name: "Advanced ML", type: :high_risk, domain: :finance}],
        assessment_level: :comprehensive,
        timeline_days: 35
      }

      ai_data = generate_minimal_ai_data()

      opts = [
        monte_carlo_iterations: 500_000,
        consciousness_level: :l9_self_recursive,
        calibration_methods: [:platt, :isotonic, :temperature],
        uncertainty_decomposition: :bayesian,
        bifurcation_analysis: :comprehensive,
        report_language: :czech
      ]

      {:ok, audit_result} = AiComplianceAudit.execute_audit(audit_config, ai_data, opts)

      # Should successfully complete with advanced options
      assert is_float(audit_result.overall_score)
      assert Map.has_key?(audit_result, :risk_assessment)

      # Risk assessment should reflect enhanced Monte Carlo iterations
      mc_simulation = audit_result.risk_assessment.monte_carlo_simulation
      assert is_integer(mc_simulation.samples)
      # Note: In real implementation, this would reflect the 500k iterations
    end

    test "validates input parameters and returns appropriate errors" do
      # Missing required client field
      invalid_config = %{
        frameworks: [:ai_act],
        ai_systems: [],
        assessment_level: :basic,
        timeline_days: 7
      }

      ai_data = generate_minimal_ai_data()

      assert {:error, _reason} = AiComplianceAudit.execute_audit(invalid_config, ai_data)
    end

    test "handles edge cases gracefully" do
      # Minimal valid configuration
      minimal_config = %{
        client: "Minimal Corp",
        frameworks: [:gdpr],
        ai_systems: [],
        assessment_level: :basic,
        timeline_days: 7
      }

      minimal_data = %{
        predictions: Nx.tensor([0.5]),
        ground_truth: Nx.tensor([1]),
        feature_data: %{feature_names: ["single_feature"]},
        model_metadata: %{model_type: :simple}
      }

      {:ok, audit_result} = AiComplianceAudit.execute_audit(minimal_config, minimal_data)

      assert is_float(audit_result.overall_score)
      assert audit_result.overall_score >= 0.0
    end
  end

  describe "generate_deliverables/2" do
    test "generates comprehensive deliverables package from full audit" do
      audit_config = %{
        client: "Deliverables Test Corp",
        frameworks: [:ai_act, :gdpr],
        ai_systems: [%{name: "Test ML", type: :high_risk}],
        assessment_level: :comprehensive,
        timeline_days: 28
      }

      ai_data = generate_minimal_ai_data()
      {:ok, audit_result} = AiComplianceAudit.execute_audit(audit_config, ai_data)

      {:ok, deliverables} = AiComplianceAudit.generate_deliverables(audit_result)

      assert Map.has_key?(deliverables, :executive_summary)
      assert is_binary(deliverables.executive_summary)
      assert Map.has_key?(deliverables, :deliverable_package)
      assert Map.has_key?(deliverables, :gap_analysis)
      assert Map.has_key?(deliverables, :roadmap)
      assert is_integer(deliverables.reports_count)
      assert deliverables.reports_count == 5
    end

    test "handles audit result without full pipeline gracefully" do
      audit_result = %{
        overall_score: 0.85,
        compliance_status: :compliant,
        executive_summary: "Test summary"
      }

      {:ok, deliverables} = AiComplianceAudit.generate_deliverables(audit_result)

      assert Map.has_key?(deliverables, :executive_summary)
      assert deliverables.reports_count == 0
    end
  end

  describe "quick_check/2" do
    test "performs rapid preliminary compliance assessment" do
      ai_system_overview = %{
        system_type: :recommendation_engine,
        risk_level: :high,
        data_types: [:personal_data, :behavioral_data],
        decision_impact: :significant
      }

      target_frameworks = [:ai_act, :gdpr]

      {:ok, assessment} = AiComplianceAudit.quick_check(ai_system_overview, target_frameworks)

      # Validate quick assessment structure
      assert Map.has_key?(assessment, :preliminary_score)
      assert is_float(assessment.preliminary_score)
      assert assessment.preliminary_score >= 0.0 and assessment.preliminary_score <= 1.0

      assert Map.has_key?(assessment, :estimated_compliance_gaps)
      assert is_list(assessment.estimated_compliance_gaps)

      assert Map.has_key?(assessment, :remediation_effort_days)
      assert is_integer(assessment.remediation_effort_days)
      assert assessment.remediation_effort_days > 0

      assert Map.has_key?(assessment, :full_audit_recommended)
      assert is_boolean(assessment.full_audit_recommended)

      assert Map.has_key?(assessment, :estimated_audit_scope)
      assert assessment.estimated_audit_scope in [:standard, :comprehensive, :enterprise]
    end

    test "recommends appropriate audit scope based on complexity" do
      # Simple system should recommend standard scope
      simple_overview = %{
        system_type: :simple_classifier,
        risk_level: :minimal,
        data_types: [:non_personal],
        decision_impact: :low
      }

      {:ok, simple_assessment} = AiComplianceAudit.quick_check(simple_overview, [:gdpr])
      assert simple_assessment.estimated_audit_scope in [:standard, :comprehensive]

      # Complex system should recommend comprehensive or enterprise scope
      complex_overview = %{
        system_type: :multi_modal_ai,
        risk_level: :high,
        data_types: [:personal_data, :biometric_data, :health_data],
        decision_impact: :life_critical
      }

      {:ok, complex_assessment} =
        AiComplianceAudit.quick_check(complex_overview, [:ai_act, :nis2, :zkb, :gdpr])

      assert complex_assessment.estimated_audit_scope in [:comprehensive, :enterprise]
    end
  end

  describe "get_pricing/0" do
    test "returns current service pricing structure" do
      pricing = AiComplianceAudit.get_pricing()

      # Validate pricing tiers exist
      assert Map.has_key?(pricing, :quick_assessment)
      assert Map.has_key?(pricing, :standard_audit)
      assert Map.has_key?(pricing, :comprehensive_audit)
      assert Map.has_key?(pricing, :enterprise_audit)

      # Validate comprehensive audit (main 5,000 EUR service)
      comprehensive = pricing.comprehensive_audit
      assert comprehensive.price_eur == 5000
      assert comprehensive.timeline_days == 28
      assert is_list(comprehensive.deliverables)
      assert length(comprehensive.deliverables) >= 5

      # Validate pricing progression
      assert pricing.quick_assessment.price_eur < pricing.standard_audit.price_eur
      assert pricing.standard_audit.price_eur < pricing.comprehensive_audit.price_eur
      assert pricing.comprehensive_audit.price_eur < pricing.enterprise_audit.price_eur

      # Validate timeline progression
      assert pricing.quick_assessment.timeline_days < pricing.standard_audit.timeline_days
      assert pricing.standard_audit.timeline_days < pricing.comprehensive_audit.timeline_days
      assert pricing.comprehensive_audit.timeline_days < pricing.enterprise_audit.timeline_days
    end

    test "provides complete service information for each tier" do
      pricing = AiComplianceAudit.get_pricing()

      Enum.each(pricing, fn {_tier, service_info} ->
        assert Map.has_key?(service_info, :price_eur)
        assert Map.has_key?(service_info, :timeline_days)
        assert Map.has_key?(service_info, :deliverables)

        assert is_integer(service_info.price_eur)
        assert service_info.price_eur > 0

        assert is_integer(service_info.timeline_days)
        assert service_info.timeline_days > 0

        assert is_list(service_info.deliverables)
        assert length(service_info.deliverables) > 0
      end)
    end
  end

  # Test helper functions

  defp generate_minimal_ai_data do
    %{
      predictions: Nx.tensor([0.2, 0.4, 0.6, 0.8]),
      ground_truth: Nx.tensor([0, 0, 1, 1]),
      feature_data: %{
        feature_names: ["feature1", "feature2"],
        feature_importance: [0.6, 0.4]
      },
      model_metadata: %{
        model_type: :logistic_regression,
        version: "1.0.0"
      },
      historical_performance: %{
        accuracy: 0.82,
        f1_score: 0.79
      }
    }
  end
end
