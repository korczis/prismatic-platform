defmodule PrismaticCer.NomineeRiskTest do
  use ExUnit.Case
  alias PrismaticCer.NomineeRisk

  describe "assess/3" do
    setup do
      owner_data = %{
        name: "Mgr. David Thoma",
        ownership_percentage: 100.0,
        role: "jednatel",
        since: ~D[2016-01-01]
      }

      company_data = %{
        ico: "28433203",
        name: "CS Com Sys s.r.o.",
        founded: ~D[2008-01-01],
        revenue: Decimal.new("50000000"),
        employees: 15,
        business_activities: ["výroba", "obchod", "telekomunikace", "nemovitosti"]
      }

      {:ok, %{owner_data: owner_data, company_data: company_data}}
    end

    test "assesses low nominee risk for active operating business", %{owner_data: owner_data, company_data: company_data} do
      {:ok, assessment} = NomineeRisk.assess(owner_data, company_data, cache: false)

      assert assessment.risk_level in [:low, :low_medium]
      assert assessment.risk_score < 0.35
      assert Enum.any?(assessment.evidence_against_nominee, &(&1 =~ "revenue"))
      assert Enum.any?(assessment.evidence_against_nominee, &(&1 =~ "employees"))
      assert Enum.any?(assessment.evidence_against_nominee, &(&1 =~ "years as director"))
    end

    test "assesses high risk for legal professional with shell indicators", %{owner_data: owner_data} do
      shell_company = %{
        ico: "12345678",
        name: "Holding XYZ s.r.o.",
        founded: ~D[2020-01-01],
        revenue: nil,
        employees: 0,
        business_activities: ["správa majetku", "holding", "poradenství"]
      }

      lawyer_owner = Map.put(owner_data, :name, "JUDr. Jan Novák")

      {:ok, assessment} = NomineeRisk.assess(lawyer_owner, shell_company, cache: false)

      assert assessment.risk_level in [:medium, :high, :critical]
      assert assessment.risk_score >= 0.5
      assert Enum.any?(assessment.evidence_for_nominee, &(&1 =~ "legal professional"))
      assert Enum.any?(assessment.evidence_for_nominee, &(&1 =~ "shell"))
    end

    test "identifies missing verifications", %{owner_data: owner_data, company_data: company_data} do
      {:ok, assessment} = NomineeRisk.assess(owner_data, company_data, cache: false)

      assert Enum.any?(assessment.missing_verifications, &(&1 =~ "Beneficial Owner Register"))
      assert Enum.any?(assessment.missing_verifications, &(&1 =~ "company affiliations"))
      assert Enum.any?(assessment.missing_verifications, &(&1 =~ "Professional background"))
    end

    test "generates appropriate recommendations based on risk level", %{owner_data: owner_data} do
      # High risk scenario
      high_risk_company = %{
        ico: "99999999",
        name: "Shell Co s.r.o.",
        founded: ~D[2023-01-01],
        revenue: nil,
        employees: nil,
        business_activities: []
      }

      {:ok, high_assessment} = NomineeRisk.assess(owner_data, high_risk_company, cache: false)

      assert Enum.any?(high_assessment.recommendations, &(&1 =~ "due diligence"))
      assert high_assessment.compliance_impact =~ "CER"
    end
  end

  describe "assess_multiple/3" do
    test "assesses multiple owners and calculates overall risk" do
      owners = [
        %{
          name: "Jan Novák",
          ownership_percentage: 60.0,
          role: "jednatel",
          since: ~D[2015-01-01]
        },
        %{
          name: "Marie Nováková",
          ownership_percentage: 40.0,
          role: "společník",
          since: ~D[2015-01-01]
        }
      ]

      company_data = %{
        ico: "12345678",
        name: "Test Company s.r.o.",
        founded: ~D[2010-01-01],
        revenue: Decimal.new("10000000"),
        employees: 5,
        business_activities: ["obchod", "služby"]
      }

      {:ok, result} = NomineeRisk.assess_multiple(owners, company_data, cache: false)

      assert Map.has_key?(result, :owners)
      assert Map.has_key?(result, :overall_risk)
      assert length(result.owners) == 2
      assert result.overall_risk in [:low, :low_medium, :medium, :high, :critical]
    end
  end

  describe "check_legal_professional/1" do
    test "identifies legal professionals by title" do
      {:ok, is_legal, evidence} = NomineeRisk.check_legal_professional("JUDr. Jan Novák")
      assert is_legal == true
      assert Enum.any?(evidence, &(&1 =~ "legal professional title"))
    end

    test "returns false for non-legal professionals" do
      {:ok, is_legal, evidence} = NomineeRisk.check_legal_professional("Ing. Jan Novák")
      assert is_legal == false
      assert evidence == []
    end
  end

  describe "analyze_company_operations/1" do
    test "identifies real operating businesses" do
      company = %{
        revenue: Decimal.new("50000000"),
        employees: 20,
        business_activities: ["výroba", "obchod", "logistika"],
        founded: ~D[2005-01-01]
      }

      {:ok, analysis} = NomineeRisk.analyze_company_operations(company)

      assert analysis.is_operating == true
      assert Enum.any?(analysis.evidence, &(&1 =~ "revenue"))
      assert Enum.any?(analysis.evidence, &(&1 =~ "employees"))
      assert analysis.indicators.has_revenue == true
      assert analysis.indicators.has_employees == true
      assert analysis.indicators.has_real_activities == true
    end

    test "identifies shell companies" do
      shell = %{
        revenue: nil,
        employees: 0,
        business_activities: ["správa majetku", "holding"],
        founded: ~D[2022-01-01]
      }

      {:ok, analysis} = NomineeRisk.analyze_company_operations(shell)

      assert analysis.is_operating == false
      assert length(analysis.evidence) < 2
      refute analysis.indicators.has_revenue
      refute analysis.indicators.has_employees
      refute analysis.indicators.has_real_activities
    end
  end

  describe "caching" do
    setup do
      owner_data = %{
        name: "Test Owner",
        ownership_percentage: 100.0,
        role: "jednatel",
        since: ~D[2016-01-01]
      }

      company_data = %{
        ico: "28433203",
        name: "Test Company s.r.o.",
        founded: ~D[2008-01-01],
        revenue: Decimal.new("50000000"),
        employees: 15,
        business_activities: ["výroba", "obchod"]
      }

      {:ok, %{owner_data: owner_data, company_data: company_data}}
    end

    test "caches assessment results", %{owner_data: owner_data, company_data: company_data} do
      # First call should perform full assessment
      {:ok, first_result} = NomineeRisk.assess(owner_data, company_data)

      # Second call should use cache (will be faster)
      {:ok, cached_result} = NomineeRisk.assess(owner_data, company_data)

      assert first_result.risk_level == cached_result.risk_level
      assert first_result.risk_score == cached_result.risk_score
    end

    test "bypasses cache when requested", %{owner_data: owner_data, company_data: company_data} do
      # This should not use cache even if available
      {:ok, result} = NomineeRisk.assess(owner_data, company_data, cache: false)

      assert Map.has_key?(result, :risk_level)
      assert Map.has_key?(result, :risk_score)
    end
  end
end
