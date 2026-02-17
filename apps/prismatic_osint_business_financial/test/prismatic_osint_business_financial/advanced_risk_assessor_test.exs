defmodule PrismaticOsintBusinessFinancial.AdvancedRiskAssessorTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintBusinessFinancial.AdvancedRiskAssessor
  alias PrismaticOsintCore.Schemas.Finding

  describe "assess/2" do
    test "assesses low-risk profile correctly" do
      profile = %{
        status: "active",
        jurisdiction: "uk",
        filings: [%{year: 2025}, %{year: 2024}, %{year: 2023}, %{year: 2022}],
        persons_with_significant_control: [%{name: "John Doe", kind: "individual"}],
        sanctions_screening: %{match: false},
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert assessment.level in [:minimal, :low, :medium]
      assert assessment.overall_score < 0.4
      assert is_binary(assessment.grade)
      assert is_list(assessment.factors)
      assert is_list(assessment.flags)
    end

    test "flags sanctions match as critical" do
      profile = %{
        status: "active",
        jurisdiction: "uk",
        sanctions_screening: %{match: true, lists: [:ofac, :eu]},
        filings: [],
        persons_with_significant_control: [],
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert assessment.overall_score >= 0.2
      assert assessment.dimensions.sanctions.score == 1.0

      # Should have blocker flag
      blocker_flags = Enum.filter(assessment.flags, fn f -> f.severity == :blocker end)
      assert length(blocker_flags) > 0
    end

    test "detects high-risk jurisdiction" do
      profile = %{
        status: "active",
        jurisdiction: "cayman islands",
        filings: [%{year: 2025}],
        persons_with_significant_control: [],
        sanctions_screening: %{match: false},
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert assessment.dimensions.jurisdiction.score > 0.0

      jurisdiction_factors =
        Enum.filter(assessment.factors, fn f -> f.category == :jurisdiction end)

      assert length(jurisdiction_factors) > 0
    end

    test "detects FATF black list jurisdiction" do
      profile = %{
        status: "active",
        jurisdiction: "iran",
        sanctions_screening: %{match: false},
        filings: [],
        persons_with_significant_control: [],
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert assessment.dimensions.jurisdiction.score == 1.0

      blocker_flags = Enum.filter(assessment.flags, fn f -> f.code == "FATF_BLACK_LIST" end)
      assert length(blocker_flags) > 0
    end

    test "detects no ownership transparency" do
      profile = %{
        status: "active",
        jurisdiction: "uk",
        sanctions_screening: %{match: false},
        filings: [%{year: 2025}],
        persons_with_significant_control: [],
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert assessment.dimensions.ownership.score > 0.0

      ubo_flags = Enum.filter(assessment.flags, fn f -> f.code == "NO_UBO_DATA" end)
      assert length(ubo_flags) > 0
    end

    test "detects PEP exposure" do
      profile = %{
        status: "active",
        jurisdiction: "uk",
        sanctions_screening: %{match: false},
        filings: [%{year: 2025}],
        persons_with_significant_control: [%{name: "Official"}],
        pep_screening: %{match: true, level: :domestic},
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert assessment.dimensions.pep.score > 0.0

      pep_flags = Enum.filter(assessment.flags, fn f -> f.code == "PEP_EXPOSURE" end)
      assert length(pep_flags) > 0
    end

    test "generates recommendations" do
      profile = %{
        status: "active",
        jurisdiction: "panama",
        sanctions_screening: %{match: false},
        filings: [],
        persons_with_significant_control: [],
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert is_list(assessment.recommendations)
      assert length(assessment.recommendations) > 0
    end

    test "returns correct grade mapping" do
      low_risk_profile = %{
        status: "active",
        jurisdiction: "uk",
        filings: Enum.map(1..5, fn y -> %{year: 2020 + y} end),
        persons_with_significant_control: [%{name: "Owner", kind: "individual"}],
        sanctions_screening: %{match: false},
        officers: [%{name: "Director"}]
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(low_risk_profile)
      assert assessment.grade in ["A", "B", "C", "D", "E", "F"]
    end

    test "includes provenance" do
      profile = %{
        status: "active",
        jurisdiction: "uk",
        sanctions_screening: %{match: false},
        filings: [],
        persons_with_significant_control: [],
        officers: []
      }

      assert {:ok, assessment} = AdvancedRiskAssessor.assess(profile)
      assert is_list(assessment.provenance)
      assert length(assessment.provenance) > 0
    end
  end

  describe "assess_from_findings/2" do
    test "creates assessment from findings" do
      findings = [
        Finding.new(
          title: "Company Active",
          category: :legal,
          risk_level: :low,
          confidence: 0.9,
          metadata: %{jurisdiction: "uk", status: "active"}
        )
      ]

      assert {:ok, assessment} = AdvancedRiskAssessor.assess_from_findings(findings)
      assert is_float(assessment.overall_score)
      assert is_atom(assessment.level)
    end
  end

  describe "calculate_aml_indicator/1" do
    test "returns low score for clean entity" do
      entity = %{
        employee_count: 50,
        website: "https://example.com",
        address_type: "office",
        ownership_changes: [],
        connected_jurisdictions: ["uk", "germany"],
        subsidiaries: [],
        operating_jurisdictions: ["uk"],
        status_history: []
      }

      assert {:ok, score} = AdvancedRiskAssessor.calculate_aml_indicator(entity)
      assert score < 0.3
    end

    test "detects shell company indicators" do
      entity = %{
        employee_count: 0,
        website: nil,
        address_type: "registered_agent",
        ownership_changes: [],
        connected_jurisdictions: [],
        subsidiaries: [],
        operating_jurisdictions: [],
        status_history: []
      }

      assert {:ok, score} = AdvancedRiskAssessor.calculate_aml_indicator(entity)
      assert score > 0.0
    end

    test "detects high-risk jurisdiction connections" do
      entity = %{
        employee_count: 10,
        connected_jurisdictions: ["cayman islands", "panama"],
        ownership_changes: [],
        subsidiaries: [],
        operating_jurisdictions: [],
        status_history: []
      }

      assert {:ok, score} = AdvancedRiskAssessor.calculate_aml_indicator(entity)
      assert score > 0.0
    end

    test "score is bounded 0.0 to 1.0" do
      entity = %{
        employee_count: 0,
        website: nil,
        address_type: "registered_agent",
        ownership_changes: Enum.map(1..10, fn i -> %{date: "2026-0#{min(i, 9)}-01"} end),
        connected_jurisdictions: ["panama", "cayman islands", "bvi"],
        subsidiaries: Enum.map(1..20, fn _ -> %{} end),
        operating_jurisdictions: Enum.map(1..10, fn _ -> "test" end),
        status_history: [%{status: "dormant"}, %{status: "active"}, %{status: "dormant"}]
      }

      assert {:ok, score} = AdvancedRiskAssessor.calculate_aml_indicator(entity)
      assert score >= 0.0
      assert score <= 1.0
    end
  end
end
