defmodule PrismaticStorageCore.Canonical.CzechEnterpriseIntelligencetest do
  use ExUnit.Case, async: true
  doctest PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence

  alias PrismaticStorageCore.Canonical.CzechEnterpriseIntelligence

  describe "new/1" do
    test "creates a new enterprise intelligence profile with valid data" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o.",
        classification: "hospitality_restaurant"
      }

      assert {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)
      assert profile.target_entity.entity_name == "KONOVO s.r.o."
      assert profile.target_entity.primary_identifier == "17846927"
      assert profile.canonical_type == "czech_enterprise_intelligence"
    end

    test "initializes with zero metrics for empty profile" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "12345678",
        entity_name: "Test Company"
      }

      assert {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)
      # New profile should have calculated metrics based on initial state
      assert is_float(profile.consolidation_score)
      assert is_float(profile.data_integration_completeness)
      assert is_float(profile.verification_confidence)
      assert is_float(profile.intelligence_reliability)
    end
  end

  describe "calculate_consolidation_score/1" do
    test "calculates consolidation score for profile with data" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o."
      }

      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)
      score = CzechEnterpriseIntelligence.calculate_consolidation_score(profile)

      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end

    test "score increases with more data populated" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o."
      }

      {:ok, base_profile} = CzechEnterpriseIntelligence.new(target_data)
      base_score = CzechEnterpriseIntelligence.calculate_consolidation_score(base_profile)

      # Add government data
      government_data = %{
        ares_registry: %{
          ico: "17846927",
          business_name: "KONOVO s.r.o.",
          legal_form: "s.r.o.",
          status: :active,
          registration_date: ~D[2022-01-15],
          address: "Praha 1"
        }
      }

      {:ok, enriched_profile} =
        CzechEnterpriseIntelligence.integrate_czech_government_data(base_profile, government_data)

      enriched_score = CzechEnterpriseIntelligence.calculate_consolidation_score(enriched_profile)

      # Enriched profile should have higher or equal score
      assert enriched_score >= base_score
    end
  end

  describe "integrate_czech_government_data/2" do
    test "integrates ARES registry data" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o."
      }

      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)

      government_data = %{
        ares_registry: %{
          ico: "17846927",
          business_name: "KONOVO s.r.o.",
          legal_form: "Společnost s ručením omezeným",
          status: :active,
          registration_date: ~D[2022-01-15],
          address: "Karlova 123, Praha 1",
          last_verified: DateTime.utc_now()
        }
      }

      assert {:ok, updated_profile} =
               CzechEnterpriseIntelligence.integrate_czech_government_data(
                 profile,
                 government_data
               )

      assert updated_profile.czech_government_data.ares_registry.ico == "17846927"
      assert updated_profile.czech_government_data.ares_registry.status == :active
    end
  end

  describe "consolidate_financial_intelligence/2" do
    test "consolidates financial data" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o."
      }

      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)

      financial_data = %{
        revenue_analysis: %{
          estimated_revenue: Decimal.new("5000000"),
          revenue_trends: [%{year: 2024, growth: 0.15}]
        },
        risk_assessment: %{
          credit_risk_score: 0.25,
          overall_risk_rating: :low
        }
      }

      assert {:ok, updated_profile} =
               CzechEnterpriseIntelligence.consolidate_financial_intelligence(
                 profile,
                 financial_data
               )

      assert updated_profile.financial_intelligence.risk_assessment.overall_risk_rating == :low
    end
  end

  describe "generate_intelligence_report/1" do
    test "generates comprehensive report" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o.",
        classification: "hospitality_restaurant"
      }

      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)
      report = CzechEnterpriseIntelligence.generate_intelligence_report(profile)

      assert is_map(report)
      assert Map.has_key?(report, :executive_summary)
      assert Map.has_key?(report, :risk_assessment_matrix)
      assert Map.has_key?(report, :consolidation_metrics)
      assert is_float(report.consolidation_metrics.overall_score)
    end
  end

  describe "setup_automated_monitoring/2" do
    test "configures monitoring for entity" do
      target_data = %{
        entity_type: :business,
        primary_identifier: "17846927",
        entity_name: "KONOVO s.r.o."
      }

      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)

      monitoring_config = %{
        frequency: "weekly",
        checks: ["ares_registry", "financial_indicators"],
        triggers: [%{type: :status_change, severity: :high}]
      }

      assert {:ok, monitored_profile} =
               CzechEnterpriseIntelligence.setup_automated_monitoring(profile, monitoring_config)

      assert monitored_profile.monitoring_status.monitoring_frequency == "weekly"
      assert "ares_registry" in monitored_profile.monitoring_status.automated_checks
    end
  end

  describe "metric calculation edge cases" do
    test "handles nil government data gracefully" do
      target_data = %{entity_type: :business, primary_identifier: "test"}
      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)

      # Force nil values
      profile_with_nils = %{profile | czech_government_data: nil}
      score = CzechEnterpriseIntelligence.calculate_consolidation_score(profile_with_nils)

      assert is_float(score)
      assert score >= 0.0
    end

    test "handles empty maps gracefully" do
      target_data = %{entity_type: :business, primary_identifier: "test"}
      {:ok, profile} = CzechEnterpriseIntelligence.new(target_data)

      score = CzechEnterpriseIntelligence.calculate_consolidation_score(profile)
      assert is_float(score)
    end
  end
end
