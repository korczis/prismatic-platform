defmodule AiComplianceAudit.ReportGeneratorTest do
  use ExUnit.Case, async: false

  alias AiComplianceAudit.ReportGenerator

  @moduletag :report_generation

  describe "generate_package/5" do
    test "produces complete deliverable package" do
      audit_result = build_audit_result()
      gap_analysis = build_gap_analysis()
      roadmap = build_roadmap()

      config = %{
        client: "Test Enterprise Corp",
        frameworks: [:ai_act, :nis2, :zkb, :gdpr],
        assessment_level: :comprehensive,
        ai_systems: [%{name: "Test AI", type: :high_risk}]
      }

      {:ok, package} =
        ReportGenerator.generate_package(audit_result, gap_analysis, roadmap, config, [])

      assert is_binary(package.package_id)
      assert package.client == "Test Enterprise Corp"
      assert %DateTime{} = package.generated_at
      assert length(package.reports) == 5
      assert is_map(package.summary_statistics)
      assert is_map(package.audit_metadata)
    end

    test "includes all five report types" do
      {:ok, package} = generate_test_package()

      report_types = Enum.map(package.reports, & &1.type)

      assert :executive_summary in report_types
      assert :technical_report in report_types
      assert :regulatory_mapping in report_types
      assert :gap_analysis in report_types
      assert :remediation_roadmap in report_types
    end

    test "each report has proper structure" do
      {:ok, package} = generate_test_package()

      Enum.each(package.reports, fn report ->
        assert is_binary(report.id)
        assert is_atom(report.type)
        assert is_atom(report.format)
        assert is_binary(report.client)
        assert %DateTime{} = report.generated_at
        assert is_map(report.content)
        assert is_map(report.metadata)
        assert report.metadata.generator == "AiComplianceAudit.ReportGenerator"
      end)
    end

    test "summary statistics aggregate correctly" do
      {:ok, package} = generate_test_package()

      stats = package.summary_statistics
      assert is_float(stats.overall_score)
      assert stats.overall_grade in [:A, :B, :C, :D, :F]

      assert stats.compliance_status in [
               :compliant,
               :partially_compliant,
               :non_compliant,
               :unknown
             ]

      assert is_integer(stats.total_gaps)
      assert is_integer(stats.critical_gaps)
      assert is_integer(stats.total_penalty_exposure_eur)
      assert is_integer(stats.total_remediation_cost_eur)
      assert is_float(stats.roi_ratio)
    end
  end

  describe "generate_executive_summary/5" do
    test "produces executive-level content" do
      audit_result = build_audit_result()
      gap_analysis = build_gap_analysis()
      roadmap = build_roadmap()
      config = %{client: "Test Corp", frameworks: [:ai_act]}

      report =
        ReportGenerator.generate_executive_summary(audit_result, gap_analysis, roadmap, config)

      assert report.type == :executive_summary
      assert is_map(report.content.overall_compliance)
      assert is_map(report.content.key_findings)
      assert is_list(report.content.top_risks)
      assert is_list(report.content.recommended_immediate_actions)
      assert is_map(report.content.investment_overview)
      assert is_binary(report.content.conclusion)
    end

    test "compliance grade reflects score" do
      high_score_result = %{
        overall_score: 0.92,
        compliance_status: :compliant,
        framework_scores: %{ai_act: 0.92}
      }

      low_score_result = %{
        overall_score: 0.45,
        compliance_status: :non_compliant,
        framework_scores: %{ai_act: 0.45}
      }

      gap_analysis = build_gap_analysis()
      roadmap = build_roadmap()
      config = %{client: "Test", frameworks: [:ai_act]}

      high_report =
        ReportGenerator.generate_executive_summary(
          high_score_result,
          gap_analysis,
          roadmap,
          config
        )

      low_report =
        ReportGenerator.generate_executive_summary(
          low_score_result,
          gap_analysis,
          roadmap,
          config
        )

      assert high_report.content.overall_compliance.grade == :A
      assert low_report.content.overall_compliance.grade == :F
    end
  end

  describe "generate_technical_report/3" do
    test "includes all analysis dimensions" do
      audit_result = build_audit_result()
      config = %{client: "Test Corp", frameworks: [:ai_act]}

      report = ReportGenerator.generate_technical_report(audit_result, config)

      assert report.type == :technical_report
      assert Map.has_key?(report.content, :model_calibration)
      assert Map.has_key?(report.content, :drift_analysis)
      assert Map.has_key?(report.content, :uncertainty_quantification)
      assert Map.has_key?(report.content, :risk_assessment)
      assert Map.has_key?(report.content, :stability_assessment)
      assert Map.has_key?(report.content, :methodology)
      assert Map.has_key?(report.content, :limitations)
    end

    test "methodology section lists techniques" do
      audit_result = build_audit_result()
      config = %{client: "Test Corp"}

      report = ReportGenerator.generate_technical_report(audit_result, config)

      methodology = report.content.methodology
      assert is_list(methodology.techniques)
      assert length(methodology.techniques) >= 5
      assert is_list(methodology.standards)
    end
  end

  describe "generate_regulatory_mapping/3" do
    test "maps all requested frameworks" do
      audit_result = build_audit_result()
      config = %{client: "Test Corp", frameworks: [:ai_act, :nis2, :zkb, :gdpr]}

      report = ReportGenerator.generate_regulatory_mapping(audit_result, config)

      assert report.type == :regulatory_mapping
      assert length(report.content.frameworks_assessed) == 4
      assert length(report.content.framework_details) == 4
      assert is_map(report.content.cross_framework_matrix)
      assert is_list(report.content.regulatory_timeline)
      assert is_list(report.content.applicable_penalties)
    end

    test "framework details include penalty info" do
      audit_result = build_audit_result()
      config = %{client: "Test Corp", frameworks: [:ai_act]}

      report = ReportGenerator.generate_regulatory_mapping(audit_result, config)

      detail = hd(report.content.framework_details)
      assert detail.framework == :ai_act
      assert is_binary(detail.display_name)
      assert is_binary(detail.regulation)
      assert detail.applicable_penalties.max_penalty != nil
    end
  end

  describe "generate_gap_analysis_report/3" do
    test "structures gap data for presentation" do
      gap_analysis = build_gap_analysis()
      config = %{client: "Test Corp"}

      report = ReportGenerator.generate_gap_analysis_report(gap_analysis, config)

      assert report.type == :gap_analysis
      assert is_map(report.content.summary)
      assert is_map(report.content.gaps_by_severity)
      assert is_map(report.content.gaps_by_framework)
      assert is_map(report.content.penalty_exposure)
      assert is_map(report.content.remediation_effort)
    end
  end

  describe "generate_roadmap_report/3" do
    test "structures roadmap for presentation" do
      roadmap = build_roadmap()
      config = %{client: "Test Corp"}

      report = ReportGenerator.generate_roadmap_report(roadmap, config)

      assert report.type == :remediation_roadmap
      assert is_list(report.content.implementation_phases)
      assert length(report.content.implementation_phases) == 3
      assert is_list(report.content.immediate_actions)
      assert is_map(report.content.investment_summary)
      assert is_list(report.content.success_criteria)
      assert is_list(report.content.milestone_timeline)
    end
  end

  describe "to_json/1" do
    test "serializes report to valid JSON" do
      audit_result = build_audit_result()
      config = %{client: "Test Corp", frameworks: [:ai_act]}

      report = ReportGenerator.generate_technical_report(audit_result, config)
      {:ok, json} = ReportGenerator.to_json(report)

      assert is_binary(json)
      assert {:ok, decoded} = Jason.decode(json)
      assert is_map(decoded)
      assert decoded["type"] == "technical_report"
    end
  end

  # --- Test Helpers ---

  defp generate_test_package do
    audit_result = build_audit_result()
    gap_analysis = build_gap_analysis()
    roadmap = build_roadmap()

    config = %{
      client: "Test Enterprise Corp",
      frameworks: [:ai_act, :nis2, :zkb, :gdpr],
      assessment_level: :comprehensive,
      ai_systems: [%{name: "Test AI", type: :high_risk}]
    }

    ReportGenerator.generate_package(audit_result, gap_analysis, roadmap, config, [])
  end

  defp build_audit_result do
    %{
      overall_score: 0.72,
      framework_scores: %{ai_act: 0.68, nis2: 0.75, zkb: 0.73, gdpr: 0.70},
      risk_assessment: %{risk_rating: :moderate, value_at_risk: %{var_95: 0.15}},
      calibration_metrics: %{compliance_rating: :compliant, expected_calibration_error: 0.04},
      drift_analysis: %{drift_severity: :low, population_stability_index: 0.08},
      uncertainty_bounds: %{
        regulatory_uncertainty_assessment: :compliant,
        bootstrap_variance: 0.003
      },
      bifurcation_stability: %{overall_score: 0.85},
      compliance_status: :partially_compliant,
      recommendations: [],
      executive_summary: "Test executive summary",
      detailed_report: "Test detailed report",
      monetary_valuation: 5000
    }
  end

  defp build_gap_analysis do
    %{
      gaps: [
        %{
          id: "GAP-ai_act-risk_management-1",
          framework: :ai_act,
          requirement: :risk_management,
          requirement_label: "Risk Management System",
          current_score: 0.35,
          target_score: 0.85,
          gap_magnitude: 0.50,
          severity: :critical,
          regulatory_reference: "EU AI Act Article 9",
          description: "Critical gap in risk management",
          evidence: ["coverage: partial"],
          remediation_category: :risk_management,
          estimated_effort_days: 30,
          penalty_exposure_eur: 500_000,
          cross_framework_links: [:nis2, :zkb]
        },
        %{
          id: "GAP-nis2-incident_reporting-2",
          framework: :nis2,
          requirement: :incident_reporting,
          requirement_label: "Incident Reporting",
          current_score: 0.55,
          target_score: 0.80,
          gap_magnitude: 0.25,
          severity: :major,
          regulatory_reference: "NIS2 Article 23",
          description: "Major gap in incident reporting",
          evidence: ["readiness: limited"],
          remediation_category: :incident_management,
          estimated_effort_days: 21,
          penalty_exposure_eur: 150_000,
          cross_framework_links: [:zkb]
        }
      ],
      summary: %{total_gaps: 2, critical: 1, major: 1, minor: 0, observations: 0},
      cross_framework_findings: [],
      overall_gap_score: 0.65,
      total_penalty_exposure_eur: 650_000,
      total_remediation_effort_days: 51,
      analysis_timestamp: DateTime.utc_now()
    }
  end

  defp build_roadmap do
    %{
      client: "Test Enterprise Corp",
      generated_at: DateTime.utc_now(),
      immediate_actions: [
        %{
          id: "REM-1",
          gap_id: "GAP-1",
          title: "Remediate Risk Management",
          description: "Address critical gap",
          priority: :p0_immediate,
          horizon: :immediate,
          estimated_cost_eur: 44_000,
          estimated_effort_days: 30,
          responsible_role: "Risk Manager",
          dependencies: [],
          expected_score_improvement: 0.30,
          penalty_risk_reduction_eur: 350_000,
          roi_score: 7.95,
          milestones: [
            %{name: "Assessment", target_day: 7, description: "Gap validated"},
            %{name: "Plan approved", target_day: 14, description: "Signed off"},
            %{name: "Implemented", target_day: 45, description: "Core actions done"},
            %{name: "Verified", target_day: 75, description: "Evidence collected"},
            %{name: "Target met", target_day: 90, description: "Threshold passed"}
          ],
          resources_required: [%{type: :personnel, role: "Risk Manager"}],
          verification_criteria: ["Score >= 85%", "Evidence documented"]
        }
      ],
      medium_term_actions: [],
      long_term_actions: [],
      total_estimated_cost_eur: 44_000,
      total_estimated_effort_days: 30,
      expected_compliance_improvement: 0.30,
      total_penalty_risk_reduction_eur: 350_000,
      implementation_phases: [
        %{
          phase: 1,
          name: "Immediate (0-90d)",
          description: "Critical gaps",
          actions_count: 1,
          estimated_cost_eur: 44_000,
          key_deliverables: ["Risk Management"],
          success_metric: "Critical gaps closed"
        },
        %{
          phase: 2,
          name: "Medium (91-180d)",
          description: "Improvements",
          actions_count: 0,
          estimated_cost_eur: 0,
          key_deliverables: [],
          success_metric: "Frameworks above 70%"
        },
        %{
          phase: 3,
          name: "Long-term (181-365d)",
          description: "Optimization",
          actions_count: 0,
          estimated_cost_eur: 0,
          key_deliverables: [],
          success_metric: "All targets met"
        }
      ],
      resource_summary: %{
        unique_roles_required: 1,
        role_allocation: %{"Risk Manager" => 1},
        total_person_days: 30,
        estimated_fte_equivalent: 0.1
      },
      success_criteria: ["Critical gaps closed within 90 days"]
    }
  end
end
