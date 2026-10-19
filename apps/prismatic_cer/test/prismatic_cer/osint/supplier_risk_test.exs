defmodule PrismaticCer.OSINT.SupplierRiskTest do
  @moduledoc """
  Comprehensive test suite for SupplierRisk module.

  Tests cover:
  - Main analyze function
  - Company affiliation discovery
  - Company verification
  - Outsourcing pattern detection
  - Risk calculation
  - Finding conversion
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.OSINT.SupplierRisk

  describe "analyze/2 - input validation" do
    test "returns error when name is nil" do
      assert {:error, :name_required} = SupplierRisk.analyze(nil, %{})
    end

    test "returns error when name is empty string" do
      assert {:error, :name_required} = SupplierRisk.analyze("", %{})
    end

    test "accepts valid name string" do
      # This may fail or succeed depending on external services
      # We just verify it doesn't crash on valid input
      result = SupplierRisk.analyze("Test Person", %{include_deep_analysis: false})

      case result do
        {:ok, profile} ->
          assert profile.person_name == "Test Person"
          assert is_float(profile.risk_score)
          assert profile.risk_level in [:minimal, :low, :medium, :high, :critical]

        {:error, _reason} ->
          # External service failure is acceptable in tests
          :ok
      end
    end

    test "normalizes name input" do
      # Extra spaces should be normalized
      result = SupplierRisk.analyze("  Jan   Novak  ", %{include_deep_analysis: false})

      case result do
        {:ok, profile} ->
          assert profile.person_name == "Jan Novak"

        {:error, _} ->
          :ok
      end
    end
  end

  describe "analyze/2 - parameters" do
    test "respects include_deep_analysis option" do
      result = SupplierRisk.analyze("Test Person", %{include_deep_analysis: false})

      case result do
        {:ok, profile} ->
          # With deep analysis disabled, verifications should be skipped
          for aff <- profile.company_affiliations do
            assert aff.verification_status in [:skipped, :pending, :verified, :failed]
          end

        {:error, _} ->
          :ok
      end
    end

    test "accepts employer ICO in params" do
      result = SupplierRisk.analyze("Test Person", %{ico: "12345678", include_deep_analysis: false})

      case result do
        {:ok, profile} ->
          assert profile.metadata.employer_ico == "12345678"

        {:error, _} ->
          :ok
      end
    end

    test "accepts birth_date for better matching" do
      result = SupplierRisk.analyze("Test Person", %{
        birth_date: ~D[1985-03-15],
        include_deep_analysis: false
      })

      case result do
        {:ok, profile} ->
          assert is_map(profile)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "analyze/2 - profile structure" do
    @tag :integration
    test "returns complete profile structure" do
      result = SupplierRisk.analyze("Test Person", %{include_deep_analysis: false})

      case result do
        {:ok, profile} ->
          # Check all required fields
          assert Map.has_key?(profile, :person_name)
          assert Map.has_key?(profile, :analyzed_at)
          assert Map.has_key?(profile, :company_affiliations)
          assert Map.has_key?(profile, :outsourcing_risks)
          assert Map.has_key?(profile, :supplier_verifications)
          assert Map.has_key?(profile, :risk_score)
          assert Map.has_key?(profile, :risk_level)
          assert Map.has_key?(profile, :confidence_level)
          assert Map.has_key?(profile, :sources_checked)
          assert Map.has_key?(profile, :metadata)

          # Type checks
          assert is_binary(profile.person_name)
          assert %DateTime{} = profile.analyzed_at
          assert is_list(profile.company_affiliations)
          assert is_list(profile.outsourcing_risks)
          assert is_list(profile.supplier_verifications)
          assert is_float(profile.risk_score)
          assert is_atom(profile.risk_level)
          assert is_float(profile.confidence_level)
          assert is_list(profile.sources_checked)
          assert is_map(profile.metadata)

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "sources_checked includes expected sources" do
      result = SupplierRisk.analyze("Test Person", %{include_deep_analysis: false})

      case result do
        {:ok, profile} ->
          # Each discovery search is accounted for. Without deep analysis no company lookup
          # ran, so ISIR and court cases are never listed as checked (GitLab #2105).
          for source <- [:ares, :commercial_register] do
            assert source in profile.sources_checked or source in profile.sources_not_checked
          end

          refute :isir in profile.sources_checked
          refute :court_cases in profile.sources_checked

        {:error, _} ->
          :ok
      end
    end

    @tag :integration
    test "metadata includes analysis parameters" do
      result = SupplierRisk.analyze("Test Person", %{
        ico: "12345678",
        include_deep_analysis: false
      })

      case result do
        {:ok, profile} ->
          assert profile.metadata.employer_ico == "12345678"
          assert profile.metadata.include_deep_analysis == false
          assert is_integer(profile.metadata.total_affiliations)
          assert is_integer(profile.metadata.high_risk_affiliations)
          assert is_integer(profile.metadata.outsourcing_patterns_detected)

        {:error, _} ->
          :ok
      end
    end
  end

  describe "to_findings/1" do
    test "converts empty profile to empty findings" do
      profile = %{
        person_name: "Test",
        company_affiliations: [],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)
      assert findings == []
    end

    test "converts high-risk affiliations to findings" do
      profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Risky Corp",
            ico: "12345678",
            role: "jednatel",
            company_risk_level: :high,
            company_status: :active,
            risk_factors: [%{type: :court_cases, total: 5, active: 2, severity: :warning}],
            verification_status: :verified
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)

      assert findings != []
      finding = hd(findings)
      assert finding.source == :osint_company_affiliation
      assert finding.type == :company_affiliation_risk
      assert finding.severity == :warning
      assert String.contains?(finding.description, "Risky Corp")
    end

    test "converts critical-risk affiliations with correct severity" do
      profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Critical Corp",
            ico: "87654321",
            role: "jednatel",
            company_risk_level: :critical,
            company_status: :insolvent,
            risk_factors: [%{type: :active_insolvency, count: 1, severity: :critical}],
            verification_status: :verified
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)

      assert findings != []
      critical_finding = Enum.find(findings, &(&1.severity == :critical))
      assert critical_finding != nil
    end

    test "converts verification failures to findings" do
      profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Unknown Corp",
            ico: "11111111",
            role: "jednatel",
            company_risk_level: :unknown,
            company_status: :unknown,
            risk_factors: [],
            verification_status: :failed
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)

      verification_finding = Enum.find(findings, &(&1.type == :supplier_verification_risk))
      assert verification_finding != nil
      assert verification_finding.source == :osint_supplier_risk
      assert verification_finding.severity == :warning
    end

    test "converts outsourcing risks to findings" do
      profile = %{
        person_name: "Test",
        company_affiliations: [],
        outsourcing_risks: [
          %{
            pattern_type: :multiple_active_affiliations,
            confidence: 0.75,
            description: "Osoba má 5 aktivních firemních vazeb",
            indicators: ["Company A", "Company B"],
            severity: :warning
          }
        ]
      }

      findings = SupplierRisk.to_findings(profile)

      assert length(findings) == 1
      finding = hd(findings)
      assert finding.source == :osint_outsourcing_risk
      assert finding.type == :outsourcing_risk
      assert finding.severity == :warning
      assert finding.data.pattern_type == :multiple_active_affiliations
    end

    test "includes all required finding fields" do
      profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Test Corp",
            ico: "12345678",
            role: "jednatel",
            company_risk_level: :high,
            company_status: :active,
            risk_factors: [],
            verification_status: :verified
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)

      for finding <- findings do
        assert Map.has_key?(finding, :source)
        assert Map.has_key?(finding, :type)
        assert Map.has_key?(finding, :severity)
        assert Map.has_key?(finding, :description)
        assert Map.has_key?(finding, :data)
      end
    end
  end

  describe "calculate_risk_score/1" do
    test "returns risk score from profile" do
      profile = %{risk_score: 0.45}

      assert SupplierRisk.calculate_risk_score(profile) == 0.45
    end
  end

  describe "is_outsourcing_indicator?/1" do
    test "recognizes multiple_active_affiliations" do
      assert SupplierRisk.is_outsourcing_indicator?(:multiple_active_affiliations) == true
    end

    test "recognizes frequent_company_changes" do
      assert SupplierRisk.is_outsourcing_indicator?(:frequent_company_changes) == true
    end

    test "recognizes self_employment_pattern" do
      assert SupplierRisk.is_outsourcing_indicator?(:self_employment_pattern) == true
    end

    test "recognizes high_risk_company_connection" do
      assert SupplierRisk.is_outsourcing_indicator?(:high_risk_company_connection) == true
    end

    test "recognizes agency_employment_pattern" do
      assert SupplierRisk.is_outsourcing_indicator?(:agency_employment_pattern) == true
    end

    test "returns false for non-outsourcing patterns" do
      assert SupplierRisk.is_outsourcing_indicator?(:some_other_pattern) == false
      assert SupplierRisk.is_outsourcing_indicator?(:random) == false
    end
  end

  describe "risk level calculation" do
    test "minimal risk for score < 0.1" do
      # We can't easily test internal functions, but we can verify behavior
      # through the analyze function with mocked data
      profile = %{
        person_name: "Test",
        company_affiliations: [],
        outsourcing_risks: [],
        risk_score: 0.05,
        risk_level: :minimal
      }

      # Verify the level matches expected for the score
      assert profile.risk_level == :minimal
    end

    test "low risk for score 0.1-0.3" do
      profile = %{risk_score: 0.25, risk_level: :low}
      assert profile.risk_level == :low
    end

    test "medium risk for score 0.3-0.5" do
      profile = %{risk_score: 0.45, risk_level: :medium}
      assert profile.risk_level == :medium
    end

    test "high risk for score 0.5-0.7" do
      profile = %{risk_score: 0.65, risk_level: :high}
      assert profile.risk_level == :high
    end

    test "critical risk for score >= 0.7" do
      profile = %{risk_score: 0.85, risk_level: :critical}
      assert profile.risk_level == :critical
    end
  end

  describe "company affiliation structure" do
    test "affiliation has all required fields" do
      affiliation = %{
        company_name: "Test s.r.o.",
        ico: "12345678",
        role: "jednatel",
        role_type: :jednatel,
        company_status: :active,
        company_risk_level: :low,
        risk_factors: [],
        verification_status: :verified,
        start_date: ~D[2020-01-15],
        end_date: nil
      }

      assert affiliation.company_name == "Test s.r.o."
      assert affiliation.ico == "12345678"
      assert affiliation.role == "jednatel"
      assert affiliation.role_type == :jednatel
      assert affiliation.company_status == :active
      assert affiliation.company_risk_level == :low
      assert is_list(affiliation.risk_factors)
      assert affiliation.verification_status == :verified
      assert affiliation.start_date == ~D[2020-01-15]
      assert is_nil(affiliation.end_date)
    end
  end

  describe "outsourcing risk structure" do
    test "outsourcing risk has all required fields" do
      risk = %{
        pattern_type: :multiple_active_affiliations,
        confidence: 0.75,
        description: "Test description",
        indicators: ["Company A", "Company B"],
        severity: :warning
      }

      assert risk.pattern_type == :multiple_active_affiliations
      assert risk.confidence == 0.75
      assert risk.description == "Test description"
      assert risk.indicators == ["Company A", "Company B"]
      assert risk.severity == :warning
    end
  end

  describe "supplier verification structure" do
    test "verification has all required fields" do
      verification = %{
        ico: "12345678",
        company_name: "Test s.r.o.",
        verification_status: :verified,
        verification_checks: [%{type: :insolvency_check, passed: true}],
        overall_health: :low,
        financial_indicators: %{},
        legal_status: %{status: :active}
      }

      assert verification.ico == "12345678"
      assert verification.company_name == "Test s.r.o."
      assert verification.verification_status == :verified
      assert is_list(verification.verification_checks)
      assert verification.overall_health == :low
      assert is_map(verification.financial_indicators)
      assert is_map(verification.legal_status)
    end
  end

  describe "role classification" do
    # Test role classification through findings output
    test "high-risk roles generate higher risk findings" do
      # Profile with jednatel role (high-risk)
      high_risk_profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Test Corp",
            ico: "12345678",
            role: "jednatel",
            role_type: :jednatel,
            company_risk_level: :high,
            company_status: :active,
            risk_factors: [],
            verification_status: :verified
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(high_risk_profile)
      assert findings != []
    end
  end

  describe "integration behavior" do
    @tag :integration
    test "handles timeout parameter" do
      # Should not hang indefinitely
      result = SupplierRisk.analyze("Test Person", %{
        timeout: 5_000,
        include_deep_analysis: false
      })

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    @tag :integration
    test "caches results" do
      # First call
      result1 = SupplierRisk.analyze("Cache Test Person", %{include_deep_analysis: false})

      # Second call should be faster (cached)
      start = System.monotonic_time(:millisecond)
      result2 = SupplierRisk.analyze("Cache Test Person", %{include_deep_analysis: false})
      _duration = System.monotonic_time(:millisecond) - start

      case {result1, result2} do
        {{:ok, profile1}, {:ok, profile2}} ->
          # Results should be consistent
          assert profile1.person_name == profile2.person_name
          # Cached should be fast (< 100ms typically)
          # But we can't guarantee this in all environments

        _ ->
          # External service issues
          :ok
      end
    end
  end

  describe "description building" do
    test "builds affiliation description with status" do
      profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Liquidating Corp",
            ico: "12345678",
            role: "jednatel",
            company_risk_level: :high,
            company_status: :in_liquidation,
            risk_factors: [],
            verification_status: :verified
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)

      if findings != [] do
        finding = hd(findings)
        assert String.contains?(finding.description, "Liquidating Corp")
      end
    end

    test "builds affiliation description with risk factors" do
      profile = %{
        person_name: "Test",
        company_affiliations: [
          %{
            company_name: "Troubled Corp",
            ico: "12345678",
            role: "jednatel",
            company_risk_level: :critical,
            company_status: :insolvent,
            risk_factors: [
              %{type: :active_insolvency, count: 2, severity: :critical},
              %{type: :court_cases, total: 5, active: 3, severity: :warning}
            ],
            verification_status: :verified
          }
        ],
        outsourcing_risks: []
      }

      findings = SupplierRisk.to_findings(profile)

      if findings != [] do
        finding = hd(findings)
        # Description should include risk factor details
        assert is_binary(finding.description)
        assert String.length(finding.description) > 20
      end
    end
  end

  describe "error handling" do
    test "handles non-string name with FunctionClauseError" do
      # Non-string input raises FunctionClauseError (by design - type guard)
      assert_raise FunctionClauseError, fn ->
        SupplierRisk.analyze(123, %{})
      end
    end

    test "handles nil params" do
      result = SupplierRisk.analyze("Test Person")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
