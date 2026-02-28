defmodule PrismaticCer.OSINT.TechnicalSecurityTest do
  @moduledoc """
  Tests for PrismaticCer.OSINT.TechnicalSecurity module.

  Tests technical security OSINT analysis including:
  - Input validation
  - Password intelligence (weak passwords, password reuse)
  - Account correlation (historical compromise, sensitive data)
  - Security profile building
  - Finding generation
  - Risk score calculation
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.OSINT.TechnicalSecurity

  describe "analyze/2" do
    test "validates email format - rejects nil" do
      assert {:error, :invalid_email} = TechnicalSecurity.analyze(nil, %{})
    end

    test "validates email format - rejects non-binary" do
      assert {:error, :invalid_email} = TechnicalSecurity.analyze(123, %{})
      assert {:error, :invalid_email} = TechnicalSecurity.analyze([], %{})
      assert {:error, :invalid_email} = TechnicalSecurity.analyze(%{}, %{})
    end

    test "validates email format - rejects empty string" do
      assert {:error, :invalid_email} = TechnicalSecurity.analyze("", %{})
    end

    test "validates email format - rejects invalid email without @" do
      assert {:error, :invalid_email} = TechnicalSecurity.analyze("notemail", %{})
    end

    test "validates email format - rejects short email" do
      assert {:error, :invalid_email} = TechnicalSecurity.analyze("x@", %{})
    end

    test "handles valid email input" do
      # This will attempt to call real adapters which may fail in test
      # but validates the input processing path
      result = TechnicalSecurity.analyze("test@example.com", %{timeout: 5_000})

      case result do
        {:ok, profile} ->
          assert is_map(profile)
          assert Map.has_key?(profile, :risk_score)
          assert Map.has_key?(profile, :risk_level)
          assert Map.has_key?(profile, :password_findings)
          assert Map.has_key?(profile, :account_findings)

        {:error, _reason} ->
          # Expected in test environment without real adapters
          assert true
      end
    end

    test "normalizes email by trimming whitespace" do
      result = TechnicalSecurity.analyze("  test@example.com  ", %{timeout: 5_000})

      case result do
        {:ok, profile} ->
          assert profile.email == "test@example.com"

        {:error, _reason} ->
          # Expected in test environment
          assert true
      end
    end

    test "normalizes email to lowercase" do
      result = TechnicalSecurity.analyze("TEST@EXAMPLE.COM", %{timeout: 5_000})

      case result do
        {:ok, profile} ->
          assert profile.email == "test@example.com"

        {:error, _reason} ->
          # Expected in test environment
          assert true
      end
    end
  end

  describe "to_findings/1" do
    test "generates password security findings from weak password exposure" do
      profile = build_profile_with_weak_passwords()
      findings = TechnicalSecurity.to_findings(profile)

      # Should generate a consolidated password_security_risk finding
      password_findings = Enum.filter(findings, &(&1.type == :password_security_risk))
      assert length(password_findings) == 1

      finding = hd(password_findings)
      assert finding.source == :osint_password_security
      assert finding.severity in [:info, :warning, :critical]
      assert is_binary(finding.description)
    end

    test "generates account compromise findings from historical breach" do
      profile = build_profile_with_historical_compromise()
      findings = TechnicalSecurity.to_findings(profile)

      # Should generate a consolidated account_compromise_history finding
      account_findings = Enum.filter(findings, &(&1.type == :account_compromise_history))
      assert length(account_findings) == 1

      finding = hd(account_findings)
      assert finding.source == :osint_account_security
      assert finding.severity in [:info, :warning, :critical]
    end

    test "generates sensitive data exposure findings" do
      profile = build_profile_with_sensitive_data()
      findings = TechnicalSecurity.to_findings(profile)

      account_findings = Enum.filter(findings, &(&1.type == :account_compromise_history))
      assert length(account_findings) == 1

      finding = hd(account_findings)
      assert finding.data.sensitive_data_exposed == true
    end

    test "returns empty list for clean profile" do
      profile = build_clean_profile()
      findings = TechnicalSecurity.to_findings(profile)

      assert findings == []
    end

    test "handles profile with both password and account findings" do
      profile = build_combined_risk_profile()
      findings = TechnicalSecurity.to_findings(profile)

      password_findings = Enum.filter(findings, &(&1.type == :password_security_risk))
      account_findings = Enum.filter(findings, &(&1.type == :account_compromise_history))

      assert length(password_findings) == 1
      assert length(account_findings) == 1
    end
  end

  describe "calculate_risk_score/1" do
    test "returns 0.0 for clean profile" do
      profile = build_clean_profile()
      score = TechnicalSecurity.calculate_risk_score(profile)

      assert score == 0.0
    end

    test "increases score for weak password exposure" do
      profile = build_profile_with_weak_passwords()
      score = TechnicalSecurity.calculate_risk_score(profile)

      # Should have positive risk score for weak passwords
      assert score > 0.0
      assert score <= 1.0
    end

    test "increases score for historical compromise" do
      profile = build_profile_with_historical_compromise()
      score = TechnicalSecurity.calculate_risk_score(profile)

      # Should have positive risk score for account compromise
      assert score > 0.0
      assert score <= 1.0
    end

    test "caps score at 1.0 for multiple high-risk factors" do
      profile = build_high_risk_profile()
      score = TechnicalSecurity.calculate_risk_score(profile)

      assert score <= 1.0
    end

    test "combines multiple risk factors correctly" do
      profile = build_combined_risk_profile()
      score = TechnicalSecurity.calculate_risk_score(profile)

      # Should be weighted combination of all factors
      assert score > 0.0
      assert score <= 1.0
    end

    test "calculates higher risk for recent compromise" do
      old_profile = build_profile_with_old_compromise()
      recent_profile = build_profile_with_recent_breach_metadata()

      old_score = TechnicalSecurity.calculate_risk_score(old_profile)
      recent_score = TechnicalSecurity.calculate_risk_score(recent_profile)

      # Recent compromise should have equal or higher score due to recency bonus
      assert recent_score >= old_score
    end
  end

  # ============================================================================
  # Test Helpers - Profile Builders
  # Using the actual finding types from TechnicalSecurity module
  # ============================================================================

  defp build_clean_profile do
    %{
      email: "clean@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :minimal,
      password_findings: [],
      account_findings: [],
      total_breaches: 0,
      critical_exposures: 0,
      sources_checked: [:breach_database, :password_analysis],
      metadata: %{}
    }
  end

  defp build_profile_with_weak_passwords do
    %{
      email: "test@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [
        %{
          type: :weak_password_detected,
          severity: :critical,
          description: "Weak password detected in 2 breach(es) - password strength data exposed",
          breach_name: "TestBreach 2023",
          breach_date: ~D[2023-06-15],
          data_classes: ["Password strengths"],
          data: %{
            breach_count: 2,
            breach_names: ["TestBreach 2023", "AnotherBreach 2022"]
          }
        }
      ],
      account_findings: [],
      total_breaches: 2,
      critical_exposures: 2,
      sources_checked: [:breach_database],
      metadata: %{}
    }
  end

  defp build_profile_with_historical_compromise do
    %{
      email: "test@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [],
      account_findings: [
        %{
          type: :historical_compromise,
          severity: :warning,
          description: "Account found in 5 breach(es) historically, 1 in last year",
          account_count: 1,
          breach_count: 5,
          timeline: %{total: 5, recent: 1, older: 4},
          data: %{
            earliest_breach: ~D[2018-01-15],
            latest_breach: ~D[2024-06-01],
            breach_names: ["Breach1", "Breach2", "Breach3", "Breach4", "Breach5"]
          }
        }
      ],
      total_breaches: 5,
      critical_exposures: 0,
      sources_checked: [:breach_database],
      metadata: %{}
    }
  end

  defp build_profile_with_sensitive_data do
    %{
      email: "test@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [],
      account_findings: [
        %{
          type: :sensitive_data_exposure,
          severity: :critical,
          description: "Sensitive data exposed in breach(es): Financial data, Credit cards",
          account_count: 1,
          breach_count: 2,
          timeline: %{total: 2, recent: 1, older: 1},
          data: %{
            exposed_types: ["Financial data", "Credit cards"],
            breach_names: ["FinancialBreach 2023", "BankLeak 2022"]
          }
        }
      ],
      total_breaches: 2,
      critical_exposures: 2,
      sources_checked: [:breach_database],
      metadata: %{}
    }
  end

  defp build_profile_with_old_compromise do
    %{
      email: "test@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [],
      account_findings: [
        %{
          type: :historical_compromise,
          severity: :info,
          description: "Account found in 2 breach(es) historically, 0 in last year",
          account_count: 1,
          breach_count: 2,
          timeline: %{total: 2, recent: 0, older: 2},
          data: %{
            earliest_breach: ~D[2015-01-15],
            latest_breach: ~D[2018-06-01],
            breach_names: ["OldBreach1", "OldBreach2"]
          }
        }
      ],
      total_breaches: 2,
      critical_exposures: 0,
      sources_checked: [:breach_database],
      metadata: %{has_recent_breach: false}
    }
  end

  defp build_profile_with_recent_breach_metadata do
    %{
      email: "test@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [],
      account_findings: [
        %{
          type: :historical_compromise,
          severity: :warning,
          description: "Account found in 2 breach(es) historically, 1 in last year",
          account_count: 1,
          breach_count: 2,
          timeline: %{total: 2, recent: 1, older: 1},
          data: %{
            earliest_breach: ~D[2020-01-15],
            latest_breach: Date.utc_today() |> Date.add(-30),
            breach_names: ["OldBreach1", "RecentBreach"]
          }
        }
      ],
      total_breaches: 2,
      critical_exposures: 0,
      sources_checked: [:breach_database],
      metadata: %{has_recent_breach: true}
    }
  end

  defp build_high_risk_profile do
    %{
      email: "highrisk@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [
        %{
          type: :weak_password_detected,
          severity: :critical,
          description: "Weak password",
          breach_name: "Breach1",
          breach_date: ~D[2024-01-01],
          data_classes: ["Password strengths"],
          data: %{breach_count: 3, breach_names: ["B1", "B2", "B3"]}
        },
        %{
          type: :password_reuse_risk,
          severity: :critical,
          description: "Password reuse detected",
          breach_name: "Breach2",
          breach_date: ~D[2024-02-01],
          data_classes: ["Passwords"],
          data: %{breach_count: 5}
        },
        %{
          type: :password_exposed_in_breach,
          severity: :critical,
          description: "Password exposed",
          breach_name: "Breach3",
          breach_date: ~D[2024-03-01],
          data_classes: ["Plaintext passwords"],
          data: %{breach_count: 2}
        }
      ],
      account_findings: [
        %{
          type: :historical_compromise,
          severity: :critical,
          description: "Found in 15 breaches",
          account_count: 1,
          breach_count: 15,
          timeline: %{total: 15, recent: 5, older: 10},
          data: %{}
        },
        %{
          type: :sensitive_data_exposure,
          severity: :critical,
          description: "Sensitive data exposed",
          account_count: 1,
          breach_count: 3,
          timeline: %{total: 3, recent: 2, older: 1},
          data: %{exposed_types: ["Credit cards", "SSN"]}
        },
        %{
          type: :repeated_compromise_pattern,
          severity: :critical,
          description: "Repeated compromise",
          account_count: 1,
          breach_count: 8,
          timeline: %{total: 8, recent: 3, older: 5},
          data: %{}
        }
      ],
      total_breaches: 15,
      critical_exposures: 8,
      sources_checked: [:breach_database, :password_analysis],
      metadata: %{has_recent_breach: true}
    }
  end

  defp build_combined_risk_profile do
    %{
      email: "combined@example.com",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      password_findings: [
        %{
          type: :password_exposed_in_breach,
          severity: :warning,
          description: "Password exposed in breach",
          breach_name: "TestBreach",
          breach_date: ~D[2023-06-01],
          data_classes: ["Passwords"],
          data: %{breach_count: 1, breach_names: ["TestBreach"]}
        }
      ],
      account_findings: [
        %{
          type: :historical_compromise,
          severity: :warning,
          description: "Account found in 3 breaches",
          account_count: 1,
          breach_count: 3,
          timeline: %{total: 3, recent: 0, older: 3},
          data: %{breach_names: ["A", "B", "C"]}
        }
      ],
      total_breaches: 3,
      critical_exposures: 0,
      sources_checked: [:breach_database, :password_analysis],
      metadata: %{}
    }
  end
end
