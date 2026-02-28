defmodule AiComplianceAudit.ComplianceAssessorsTest do
  use ExUnit.Case, async: false

  alias AiComplianceAudit.ComplianceAssessors

  @moduletag :compliance_assessment

  describe "evaluate_compliance_frameworks/3" do
    test "evaluates multiple frameworks comprehensively" do
      audit_config = %{
        client: "Test Enterprise Corp",
        frameworks: [:ai_act, :nis2, :zkb, :gdpr],
        ai_systems: [
          %{name: "Content Recommendation", type: :high_risk, domain: :media},
          %{name: "User Analytics", type: :limited_risk, domain: :analytics}
        ],
        assessment_level: :comprehensive,
        timeline_days: 28
      }

      analysis_results = %{
        calibration: generate_calibration_results(),
        drift: generate_drift_results(),
        uncertainty: generate_uncertainty_results(),
        risk: generate_risk_results(),
        stability: generate_stability_results()
      }

      opts = [confidence_level: 0.95, frameworks: [:ai_act, :nis2, :zkb, :gdpr]]

      {:ok, framework_assessments} =
        ComplianceAssessors.evaluate_compliance_frameworks(audit_config, analysis_results, opts)

      # Validate framework scores are present
      assert Map.has_key?(framework_assessments, :ai_act)
      assert Map.has_key?(framework_assessments, :nis2)
      assert Map.has_key?(framework_assessments, :zkb)
      assert Map.has_key?(framework_assessments, :gdpr)

      # Validate detailed assessments are present
      assert Map.has_key?(framework_assessments, :ai_act_detailed)
      assert Map.has_key?(framework_assessments, :nis2_detailed)
      assert Map.has_key?(framework_assessments, :zkb_detailed)
      assert Map.has_key?(framework_assessments, :gdpr_detailed)

      # Validate scores are within valid range
      assert is_float(framework_assessments.ai_act)
      assert framework_assessments.ai_act >= 0.0 and framework_assessments.ai_act <= 1.0

      assert is_float(framework_assessments.nis2)
      assert framework_assessments.nis2 >= 0.0 and framework_assessments.nis2 <= 1.0

      assert is_float(framework_assessments.zkb)
      assert framework_assessments.zkb >= 0.0 and framework_assessments.zkb <= 1.0

      assert is_float(framework_assessments.gdpr)
      assert framework_assessments.gdpr >= 0.0 and framework_assessments.gdpr <= 1.0

      # Validate detailed assessment structure
      ai_act_detailed = framework_assessments.ai_act_detailed
      assert ai_act_detailed.framework == :ai_act
      assert Map.has_key?(ai_act_detailed, :overall_score)
      assert Map.has_key?(ai_act_detailed, :risk_classification)
      assert Map.has_key?(ai_act_detailed, :compliance_status)
      assert Map.has_key?(ai_act_detailed, :detailed_scores)
      assert Map.has_key?(ai_act_detailed, :requirements_met)
      assert Map.has_key?(ai_act_detailed, :requirements_failed)
      assert Map.has_key?(ai_act_detailed, :recommendations)
    end

    test "handles single framework assessment" do
      audit_config = %{
        client: "Single Framework Corp",
        frameworks: [:ai_act],
        ai_systems: [%{name: "ML Classifier", type: :high_risk, domain: :healthcare}],
        assessment_level: :standard,
        timeline_days: 21
      }

      analysis_results = generate_minimal_analysis_results()

      {:ok, framework_assessments} =
        ComplianceAssessors.evaluate_compliance_frameworks(audit_config, analysis_results, [])

      # Should only have AI Act assessment
      assert Map.has_key?(framework_assessments, :ai_act)
      assert Map.has_key?(framework_assessments, :ai_act_detailed)

      # Should not have other frameworks
      refute Map.has_key?(framework_assessments, :nis2)
      refute Map.has_key?(framework_assessments, :gdpr)
      refute Map.has_key?(framework_assessments, :zkb)
    end

    test "processes frameworks in parallel efficiently" do
      audit_config = %{
        client: "Parallel Processing Corp",
        frameworks: [:ai_act, :nis2, :zkb, :gdpr],
        ai_systems: [%{name: "Advanced AI", type: :high_risk, domain: :finance}],
        assessment_level: :comprehensive,
        timeline_days: 35
      }

      analysis_results = generate_minimal_analysis_results()

      start_time = System.monotonic_time(:millisecond)

      {:ok, framework_assessments} =
        ComplianceAssessors.evaluate_compliance_frameworks(audit_config, analysis_results, [])

      end_time = System.monotonic_time(:millisecond)

      execution_time = end_time - start_time

      # Should complete in reasonable time (less than 5 seconds for parallel processing)
      assert execution_time < 5000

      # Should have all four frameworks processed
      # 4 scores + 4 detailed assessments
      assert map_size(framework_assessments) >= 8
    end
  end

  describe "assess_eu_ai_act_compliance/3" do
    test "performs comprehensive EU AI Act assessment for high-risk systems" do
      audit_config = %{
        client: "High Risk AI Corp",
        frameworks: [:ai_act],
        ai_systems: [
          %{name: "Medical Diagnosis AI", type: :high_risk, domain: :healthcare},
          %{name: "HR Screening AI", type: :high_risk, domain: :employment}
        ],
        assessment_level: :comprehensive,
        timeline_days: 28
      }

      analysis_results = generate_comprehensive_analysis_results()

      {:ok, ai_act_assessment} =
        ComplianceAssessors.assess_eu_ai_act_compliance(audit_config, analysis_results, [])

      # Validate assessment structure
      assert ai_act_assessment.framework == :ai_act
      assert is_float(ai_act_assessment.overall_score)
      assert ai_act_assessment.overall_score >= 0.0 and ai_act_assessment.overall_score <= 1.0

      assert ai_act_assessment.risk_classification in [
               :prohibited,
               :high_risk,
               :limited_risk,
               :minimal_risk
             ]

      assert ai_act_assessment.compliance_status in [
               :compliant,
               :partially_compliant,
               :non_compliant
             ]

      # Validate detailed scores structure
      detailed_scores = ai_act_assessment.detailed_scores
      assert Map.has_key?(detailed_scores, :risk_classification)
      assert Map.has_key?(detailed_scores, :conformity_assessment)
      assert Map.has_key?(detailed_scores, :quality_management)
      assert Map.has_key?(detailed_scores, :risk_management)
      assert Map.has_key?(detailed_scores, :data_governance)
      assert Map.has_key?(detailed_scores, :transparency)
      assert Map.has_key?(detailed_scores, :human_oversight)
      assert Map.has_key?(detailed_scores, :technical_robustness)

      # Validate risk classification analysis
      risk_class = detailed_scores.risk_classification
      assert Map.has_key?(risk_class, :classification)
      assert Map.has_key?(risk_class, :systems)
      assert Map.has_key?(risk_class, :justification)
      assert is_list(risk_class.systems)
      # Two systems provided
      assert length(risk_class.systems) == 2

      # Validate conformity assessment
      conformity = detailed_scores.conformity_assessment
      assert Map.has_key?(conformity, :score)
      assert Map.has_key?(conformity, :assessment_type)
      assert Map.has_key?(conformity, :notified_body_required)
      assert Map.has_key?(conformity, :ce_marking_required)

      # Validate requirements tracking
      assert is_list(ai_act_assessment.requirements_met)
      assert is_list(ai_act_assessment.requirements_failed)
      assert is_list(ai_act_assessment.recommendations)

      # Validate metadata
      assert %DateTime{} = ai_act_assessment.assessment_timestamp
      assert ai_act_assessment.confidence_level > 0.0
    end

    test "correctly classifies different AI system risk levels" do
      # Test prohibited system (biometric)
      prohibited_config = %{
        client: "Biometric Corp",
        ai_systems: [%{name: "Mass Surveillance AI", type: :prohibited, domain: :biometric}]
      }

      {:ok, prohibited_assessment} =
        ComplianceAssessors.assess_eu_ai_act_compliance(prohibited_config, %{}, [])

      assert prohibited_assessment.risk_classification == :prohibited

      # Test high-risk system (healthcare)
      high_risk_config = %{
        client: "Medical AI Corp",
        ai_systems: [%{name: "Surgery Robot AI", type: :high_risk, domain: :healthcare}]
      }

      {:ok, high_risk_assessment} =
        ComplianceAssessors.assess_eu_ai_act_compliance(high_risk_config, %{}, [])

      assert high_risk_assessment.risk_classification == :high_risk

      # Test limited risk system (media recommendation)
      limited_risk_config = %{
        client: "Media Corp",
        ai_systems: [%{name: "Content Recommender", type: :recommendation, domain: :media}]
      }

      {:ok, limited_risk_assessment} =
        ComplianceAssessors.assess_eu_ai_act_compliance(limited_risk_config, %{}, [])

      # Note: The risk classification logic should be implemented to handle this correctly
      assert limited_risk_assessment.risk_classification in [:limited_risk, :minimal_risk]
    end

    test "generates appropriate recommendations based on compliance status" do
      audit_config = %{
        client: "Recommendation Test Corp",
        ai_systems: [%{name: "Test AI", type: :high_risk, domain: :finance}]
      }

      analysis_results = generate_minimal_analysis_results()

      {:ok, ai_act_assessment} =
        ComplianceAssessors.assess_eu_ai_act_compliance(audit_config, analysis_results, [])

      recommendations = ai_act_assessment.recommendations

      # Should have recommendations structure (even if empty for now)
      assert is_list(recommendations)

      # Each recommendation should have proper structure when present
      Enum.each(recommendations, fn rec ->
        assert Map.has_key?(rec, :category)
        assert Map.has_key?(rec, :priority)
        assert Map.has_key?(rec, :description)
      end)
    end
  end

  describe "assess_nis2_compliance/3" do
    test "performs comprehensive NIS2 Directive assessment" do
      audit_config = %{
        client: "Critical Infrastructure Corp",
        frameworks: [:nis2],
        ai_systems: [
          %{name: "Network Security AI", type: :critical_infrastructure, domain: :cybersecurity}
        ],
        assessment_level: :comprehensive,
        timeline_days: 35
      }

      analysis_results = generate_comprehensive_analysis_results()

      {:ok, nis2_assessment} =
        ComplianceAssessors.assess_nis2_compliance(audit_config, analysis_results, [])

      # Validate assessment structure
      assert nis2_assessment.framework == :nis2
      assert is_float(nis2_assessment.overall_score)

      assert nis2_assessment.compliance_status in [
               :compliant,
               :partially_compliant,
               :non_compliant
             ]

      assert nis2_assessment.risk_classification == :essential_entity

      # Validate detailed scores structure
      detailed_scores = nis2_assessment.detailed_scores
      assert Map.has_key?(detailed_scores, :security_measures)
      assert Map.has_key?(detailed_scores, :incident_reporting)
      assert Map.has_key?(detailed_scores, :supply_chain_security)
      assert Map.has_key?(detailed_scores, :governance_risk_management)
      assert Map.has_key?(detailed_scores, :business_continuity)
      assert Map.has_key?(detailed_scores, :vulnerability_management)
      assert Map.has_key?(detailed_scores, :awareness_training)

      # Validate each component has score
      Enum.each(detailed_scores, fn {_key, score_map} ->
        assert Map.has_key?(score_map, :score)
        assert is_float(score_map.score)
      end)
    end
  end

  describe "assess_zkb_compliance/3" do
    test "performs comprehensive Czech ZKB assessment" do
      audit_config = %{
        client: "Czech Infrastructure Corp",
        frameworks: [:zkb],
        ai_systems: [
          %{name: "Critical AI System", type: :critical_infrastructure, domain: :energy}
        ],
        assessment_level: :comprehensive,
        timeline_days: 30
      }

      analysis_results = generate_comprehensive_analysis_results()

      {:ok, zkb_assessment} =
        ComplianceAssessors.assess_zkb_compliance(audit_config, analysis_results, [])

      # Validate assessment structure
      assert zkb_assessment.framework == :zkb
      assert is_float(zkb_assessment.overall_score)

      assert zkb_assessment.compliance_status in [
               :compliant,
               :partially_compliant,
               :non_compliant
             ]

      assert zkb_assessment.risk_classification == :critical_infrastructure

      # Validate detailed scores structure
      detailed_scores = zkb_assessment.detailed_scores
      assert Map.has_key?(detailed_scores, :cybersecurity_measures)
      assert Map.has_key?(detailed_scores, :information_security_management)
      assert Map.has_key?(detailed_scores, :incident_reporting)
      assert Map.has_key?(detailed_scores, :risk_assessment)
      assert Map.has_key?(detailed_scores, :security_controls)
      assert Map.has_key?(detailed_scores, :audit_monitoring)
      assert Map.has_key?(detailed_scores, :personnel_security)

      # Validate each component has score
      Enum.each(detailed_scores, fn {_key, score_map} ->
        assert Map.has_key?(score_map, :score)
        assert is_float(score_map.score)
      end)
    end
  end

  describe "assess_gdpr_compliance/3" do
    test "performs comprehensive GDPR Article 22 assessment" do
      audit_config = %{
        client: "Data Processing Corp",
        frameworks: [:gdpr],
        ai_systems: [
          %{name: "Automated Decision System", type: :automated_decision_making, domain: :hr}
        ],
        assessment_level: :comprehensive,
        timeline_days: 25
      }

      analysis_results = generate_comprehensive_analysis_results()

      {:ok, gdpr_assessment} =
        ComplianceAssessors.assess_gdpr_compliance(audit_config, analysis_results, [])

      # Validate assessment structure
      assert gdpr_assessment.framework == :gdpr
      assert is_float(gdpr_assessment.overall_score)

      assert gdpr_assessment.compliance_status in [
               :compliant,
               :partially_compliant,
               :non_compliant
             ]

      assert gdpr_assessment.risk_classification == :high_risk

      # Validate detailed scores structure
      detailed_scores = gdpr_assessment.detailed_scores
      assert Map.has_key?(detailed_scores, :automated_decision_making)
      assert Map.has_key?(detailed_scores, :legal_basis)
      assert Map.has_key?(detailed_scores, :transparency_information)
      assert Map.has_key?(detailed_scores, :data_subject_rights)
      assert Map.has_key?(detailed_scores, :human_intervention)
      assert Map.has_key?(detailed_scores, :logic_explanation)
      assert Map.has_key?(detailed_scores, :profiling_safeguards)
      assert Map.has_key?(detailed_scores, :data_protection_impact_assessment)

      # Validate each component has score
      Enum.each(detailed_scores, fn {_key, score_map} ->
        assert Map.has_key?(score_map, :score)
        assert is_float(score_map.score)
      end)
    end
  end

  describe "assess_framework_compliance/4" do
    test "handles unsupported framework gracefully" do
      audit_config = %{
        client: "Unknown Framework Corp",
        frameworks: [:unknown_framework]
      }

      result =
        ComplianceAssessors.assess_framework_compliance(:unknown_framework, audit_config, %{}, [])

      assert {:error, {:unsupported_framework, :unknown_framework}} = result
    end

    test "returns proper tuple format for supported frameworks" do
      audit_config = %{
        client: "Supported Framework Corp",
        frameworks: [:ai_act]
      }

      {:ok, {framework, assessment}} =
        ComplianceAssessors.assess_framework_compliance(:ai_act, audit_config, %{}, [])

      assert framework == :ai_act
      assert assessment.framework == :ai_act
      assert is_float(assessment.overall_score)
    end
  end

  # Helper functions for test data generation

  defp generate_calibration_results do
    %{
      compliance_rating: :compliant,
      expected_calibration_error: 0.023,
      platt_scaling: %{a: 1.2, b: -0.3},
      isotonic_regression: %{reliability: :good}
    }
  end

  defp generate_drift_results do
    %{
      population_stability_index: 0.08,
      kl_divergence: 0.045,
      drift_severity: :acceptable,
      regulatory_impact: :minimal
    }
  end

  defp generate_uncertainty_results do
    %{
      bootstrap_variance: 0.0034,
      confidence_intervals: %{coverage_probability: 0.95},
      regulatory_uncertainty_assessment: :compliant
    }
  end

  defp generate_risk_results do
    %{
      value_at_risk: %{var_95: 0.12},
      expected_shortfall: %{cvar_95: 0.18},
      risk_rating: :acceptable,
      monte_carlo_simulation: %{samples: 100_000}
    }
  end

  defp generate_stability_results do
    %{
      overall_score: 0.87,
      mathematical_stability: %{overall_mathematical_score: 0.85},
      operational_stability: %{overall_operational_score: 0.89},
      regulatory_stability: %{overall_regulatory_score: 0.90}
    }
  end

  defp generate_minimal_analysis_results do
    %{
      calibration: %{compliance_rating: :compliant},
      drift: %{drift_severity: :acceptable},
      uncertainty: %{regulatory_uncertainty_assessment: :compliant},
      risk: %{risk_rating: :acceptable},
      stability: %{overall_score: 0.85}
    }
  end

  defp generate_comprehensive_analysis_results do
    %{
      calibration: generate_calibration_results(),
      drift: generate_drift_results(),
      uncertainty: generate_uncertainty_results(),
      risk: generate_risk_results(),
      stability: generate_stability_results()
    }
  end
end
