defmodule PrismaticWeb.Contexts.FraudInvestigationTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.FraudInvestigation

  @sample_subjects [
    %{
      id: "subject_1",
      type: :individual,
      identifiers: %{
        ico: "12345678",
        name: "Test Subject Alpha",
        address: "123 Main St"
      },
      roles: [:primary_suspect],
      risk_level: :high
    },
    %{
      id: "subject_2",
      type: :individual,
      identifiers: %{
        ico: "12345678",
        name: "Test Subject Beta",
        address: "123 Main St"
      },
      roles: [:co_conspirator],
      risk_level: :medium
    }
  ]

  @sample_case %{
    case_type: :general_fraud,
    subjects: @sample_subjects,
    authorization: %{type: :warrant, issued_by: "Test Court"},
    scope: %{
      time_range: {~D[2025-01-01], ~D[2026-01-01]},
      data_sources: [:ares, :justice_cz],
      analysis_depth: :comprehensive
    },
    priority: :high
  }

  describe "initialize_case/1" do
    test "creates case with proper structure" do
      assert {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)
      assert is_binary(case_data.case_id)
      assert String.starts_with?(case_data.case_id, "FI-")
      assert case_data.case_type == :general_fraud
      assert case_data.status == :initiated
      assert length(case_data.subjects) == 2
      assert case_data.priority == :high
      assert %DateTime{} = case_data.created_at
    end

    test "generates unique case IDs" do
      {:ok, case1} = FraudInvestigation.initialize_case(@sample_case)
      Process.sleep(10)
      {:ok, case2} = FraudInvestigation.initialize_case(@sample_case)
      assert case1.case_id != case2.case_id
    end
  end

  describe "analyze_partnership_structure/1" do
    test "detects shared business entities between subjects" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)
      assert {:ok, result} = FraudInvestigation.analyze_partnership_structure(case_data)

      assert result.partnership_count >= 1
      assert result.shared_entity_count >= 1
      assert is_float(result.network_density)
      assert is_float(result.complexity_score)
      assert %DateTime{} = result.analyzed_at
    end

    test "handles single subject case" do
      case_params = %{@sample_case | subjects: [List.first(@sample_subjects)]}
      {:ok, case_data} = FraudInvestigation.initialize_case(case_params)
      assert {:ok, result} = FraudInvestigation.analyze_partnership_structure(case_data)
      assert result.partnership_count == 0
      assert result.network_density == 0.0
    end

    test "handles empty subject list" do
      case_params = %{@sample_case | subjects: []}
      {:ok, case_data} = FraudInvestigation.initialize_case(case_params)
      assert {:ok, result} = FraudInvestigation.analyze_partnership_structure(case_data)
      assert result.partnership_count == 0
    end
  end

  describe "map_financial_relationships/1" do
    test "builds financial link matrix" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)
      assert {:ok, result} = FraudInvestigation.map_financial_relationships(case_data)

      assert is_list(result.financial_links)
      assert is_list(result.flow_patterns)
      assert is_list(result.anomalies)
      assert is_float(result.total_exposure)
      assert %DateTime{} = result.analyzed_at
    end

    test "detects anomalies for high-risk subjects" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)
      {:ok, result} = FraudInvestigation.map_financial_relationships(case_data)

      assert result.anomaly_count >= 0
      assert is_list(result.risk_indicators)
    end
  end

  describe "assess_legal_relationships/1" do
    test "finds legal connections between subjects" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)
      assert {:ok, result} = FraudInvestigation.assess_legal_relationships(case_data)

      assert is_list(result.legal_connections)
      assert is_list(result.court_records)
      assert is_list(result.regulatory_flags)
      assert is_float(result.legal_risk_score)
    end

    test "flags high-risk subjects in regulatory check" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)
      {:ok, result} = FraudInvestigation.assess_legal_relationships(case_data)

      assert result.regulatory_flag_count >= 1
    end
  end

  describe "analyze_conspiracy_risk/1" do
    test "calculates conspiracy score from accumulated findings" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)

      # Simulate pipeline accumulation
      case_data =
        Map.put(case_data, :investigation_findings, %{
          "Partnership Structure Analysis" => %{partnership_count: 2, shared_entity_count: 1},
          "Financial Relationship Mapping" => %{link_count: 3, anomaly_count: 1},
          "Legal Relationship Assessment" => %{connection_count: 1}
        })

      assert {:ok, result} = FraudInvestigation.analyze_conspiracy_risk(case_data)
      assert is_float(result.conspiracy_score)
      assert result.risk_level in [:minimal, :low, :medium, :high, :critical]
      assert is_list(result.contributing_factors)
    end
  end

  describe "correlate_evidence/1" do
    test "builds cross-references from findings" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)

      case_data =
        Map.put(case_data, :investigation_findings, %{
          "Step A" => %{partnerships: [%{subject_a: "subject_1", subject_b: "subject_2"}]},
          "Step B" => %{financial_links: [%{from: "subject_1", to: "subject_2"}]}
        })

      assert {:ok, result} = FraudInvestigation.correlate_evidence(case_data)
      assert is_list(result.cross_references)
      assert is_list(result.corroborated_findings)
      assert is_float(result.evidence_strength)
      assert result.confidence_level in [:insufficient, :low, :medium, :high]
    end
  end

  describe "generate_risk_assessment/1" do
    test "generates overall risk score" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)

      case_data =
        Map.put(case_data, :investigation_findings, %{
          "Conspiracy" => %{conspiracy_score: 0.6},
          "Legal" => %{legal_risk_score: 0.4}
        })

      assert {:ok, result} = FraudInvestigation.generate_risk_assessment(case_data)
      assert is_float(result.overall_risk_score)
      assert result.overall_risk_level in [:minimal, :low, :medium, :high, :critical]
      assert is_list(result.subject_risk_scores)
      assert is_list(result.recommendations)
      assert result.confidence in [:medium, :high]
    end
  end

  describe "generate_investigation_report/1" do
    test "generates structured report" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)

      assert {:ok, report} = FraudInvestigation.generate_investigation_report(case_data)
      assert is_binary(report.report_id)
      assert String.starts_with?(report.report_id, "RPT-")
      assert is_binary(report.executive_summary)
      assert is_list(report.subject_profiles)
      assert is_list(report.findings_summary)
      assert %DateTime{} = report.generated_at
    end
  end

  describe "full pipeline execution" do
    test "runs complete investigation pipeline" do
      {:ok, case_data} = FraudInvestigation.initialize_case(@sample_case)

      # Run pipeline steps sequentially
      {:ok, partnership} = FraudInvestigation.analyze_partnership_structure(case_data)
      case_data = put_in(case_data, [:investigation_findings, "Partnership Structure Analysis"], partnership)

      {:ok, financial} = FraudInvestigation.map_financial_relationships(case_data)
      case_data = put_in(case_data, [:investigation_findings, "Financial Relationship Mapping"], financial)

      {:ok, legal} = FraudInvestigation.assess_legal_relationships(case_data)
      case_data = put_in(case_data, [:investigation_findings, "Legal Relationship Assessment"], legal)

      {:ok, conspiracy} = FraudInvestigation.analyze_conspiracy_risk(case_data)
      case_data = put_in(case_data, [:investigation_findings, "Conspiracy Risk Analysis"], conspiracy)

      {:ok, evidence} = FraudInvestigation.correlate_evidence(case_data)
      case_data = put_in(case_data, [:investigation_findings, "Evidence Correlation"], evidence)

      {:ok, risk} = FraudInvestigation.generate_risk_assessment(case_data)
      case_data = Map.put(case_data, :risk_assessment, risk)

      {:ok, report} = FraudInvestigation.generate_investigation_report(case_data)
      assert is_binary(report.report_id)
      assert report.metadata.analysis_steps_completed >= 5
      assert report.metadata.total_subjects == 2
    end
  end
end
