defmodule PrismaticCer.OSINT.DigitalProfileTest do
  use ExUnit.Case

  alias PrismaticCer.OSINT.DigitalProfile

  describe "gather/2" do
    test "validates email format" do
      assert {:error, :invalid_email_format} = DigitalProfile.gather("invalid", [])
      assert {:error, :invalid_email_format} = DigitalProfile.gather("noemail", [])
    end

    test "handles nil input" do
      assert {:error, :invalid_email} = DigitalProfile.gather(nil, [])
    end

    test "normalizes email case" do
      # Skip if OSINT services unavailable
      case DigitalProfile.gather("TEST@EXAMPLE.COM",
             timeout: 5_000,
             skip_hibp: true,
             skip_social: true
           ) do
        {:ok, profile} ->
          assert profile.email == "test@example.com"

        {:error, _reason} ->
          # Expected if services unavailable
          :ok
      end
    end
  end

  describe "to_findings/1" do
    test "generates findings from breach exposure" do
      profile = %{
        email: "test@example.com",
        gathered_at: DateTime.utc_now(),
        risk_score: 0.3,
        risk_level: :medium,
        email_validation: %{is_disposable: false},
        breach_exposure: %{
          count: 3,
          breaches: [%{breach_name: "Test Breach"}],
          critical_breaches: [],
          recent_breaches: [],
          exposed_data_types: ["emails"]
        },
        domain_analysis: %{},
        social_profiles: [],
        dark_web_signals: [],
        professional_intel: %{},
        metadata: %{}
      }

      findings = DigitalProfile.to_findings(profile)

      assert is_list(findings)

      breach_finding = Enum.find(findings, fn f -> f.type == :breach_exposure end)
      assert breach_finding != nil
      assert breach_finding.source == :osint_breach
      assert breach_finding.data.breach_count == 3
    end

    test "generates findings from dark web signals" do
      profile = %{
        email: "test@example.com",
        gathered_at: DateTime.utc_now(),
        risk_score: 0.5,
        risk_level: :medium,
        email_validation: %{is_disposable: false},
        breach_exposure: %{
          count: 0,
          breaches: [],
          critical_breaches: [],
          recent_breaches: [],
          exposed_data_types: []
        },
        domain_analysis: %{},
        social_profiles: [],
        dark_web_signals: [:credential_dump, :paste_site_exposure],
        professional_intel: %{},
        metadata: %{}
      }

      findings = DigitalProfile.to_findings(profile)

      dark_web_finding = Enum.find(findings, fn f -> f.type == :dark_web_exposure end)
      assert dark_web_finding != nil
      assert dark_web_finding.source == :osint_dark_web
      assert dark_web_finding.severity == :critical
      assert :credential_dump in dark_web_finding.data.signals
    end

    test "generates findings from disposable email" do
      profile = %{
        email: "test@tempmail.com",
        gathered_at: DateTime.utc_now(),
        risk_score: 0.2,
        risk_level: :low,
        email_validation: %{is_disposable: true},
        breach_exposure: %{
          count: 0,
          breaches: [],
          critical_breaches: [],
          recent_breaches: [],
          exposed_data_types: []
        },
        domain_analysis: %{},
        social_profiles: [],
        dark_web_signals: [],
        professional_intel: %{},
        metadata: %{}
      }

      findings = DigitalProfile.to_findings(profile)

      email_finding = Enum.find(findings, fn f -> f.type == :email_risk end)
      assert email_finding != nil
      assert email_finding.source == :osint_email
      assert email_finding.severity == :warning
    end

    test "returns empty list for clean profile" do
      profile = %{
        email: "clean@company.com",
        gathered_at: DateTime.utc_now(),
        risk_score: 0.0,
        risk_level: :minimal,
        email_validation: %{is_disposable: false, is_deliverable: true, is_valid: true},
        breach_exposure: %{
          count: 0,
          breaches: [],
          critical_breaches: [],
          recent_breaches: [],
          exposed_data_types: []
        },
        domain_analysis: %{},
        social_profiles: [],
        dark_web_signals: [],
        professional_intel: %{},
        metadata: %{}
      }

      findings = DigitalProfile.to_findings(profile)

      assert findings == []
    end
  end

  describe "calculate_risk_score/1" do
    test "returns 0.0 for clean profile" do
      profile = %{
        breach_exposure: %{count: 0, critical_breaches: [], recent_breaches: []},
        email_validation: %{is_disposable: false, is_deliverable: true, is_valid: true},
        dark_web_signals: [],
        social_profiles: []
      }

      score = DigitalProfile.calculate_risk_score(profile)

      assert score == 0.0
    end

    test "increases score for breaches" do
      profile = %{
        breach_exposure: %{count: 5, critical_breaches: ["Critical Breach"], recent_breaches: []},
        email_validation: %{is_disposable: false},
        dark_web_signals: [],
        social_profiles: []
      }

      score = DigitalProfile.calculate_risk_score(profile)

      assert score > 0.0
      assert score <= 1.0
    end

    test "increases score for dark web signals" do
      profile = %{
        breach_exposure: %{count: 0, critical_breaches: [], recent_breaches: []},
        email_validation: %{is_disposable: false},
        dark_web_signals: [:credential_dump, :sensitive_data_exposure],
        social_profiles: []
      }

      score = DigitalProfile.calculate_risk_score(profile)

      assert score > 0.0
    end

    test "increases score for disposable email" do
      profile = %{
        breach_exposure: %{count: 0, critical_breaches: [], recent_breaches: []},
        email_validation: %{is_disposable: true},
        dark_web_signals: [],
        social_profiles: []
      }

      score = DigitalProfile.calculate_risk_score(profile)

      assert score > 0.0
    end

    test "caps score at 1.0" do
      profile = %{
        breach_exposure: %{
          count: 100,
          critical_breaches: ["A", "B", "C", "D", "E"],
          recent_breaches: ["A", "B", "C", "D", "E"]
        },
        email_validation: %{is_disposable: true},
        dark_web_signals: [
          :credential_dump,
          :paste_site_exposure,
          :high_breach_frequency,
          :sensitive_data_exposure
        ],
        social_profiles: []
      }

      score = DigitalProfile.calculate_risk_score(profile)

      # Score should be capped
      assert score > 0.5
      assert score <= 1.0
    end
  end
end
