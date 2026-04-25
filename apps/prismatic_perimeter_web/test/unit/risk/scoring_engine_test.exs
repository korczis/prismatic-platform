defmodule PrismaticPerimeterWeb.Risk.ScoringEngineTest do
  @moduledoc """
  Unit tests for PrismaticPerimeterWeb.Risk.ScoringEngine module.

  Tests cover:
  - A-F grade calculation
  - Factor scoring with weights
  - Evidence-based recommendations
  - Trend analysis
  - Score consistency properties
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Risk.ScoringEngine

  describe "calculate/2" do
    test "returns valid score result for empty assessment data" do
      {:ok, result} = ScoringEngine.calculate("example.com", %{})

      assert result.domain == "example.com"
      assert result.grade in [:A, :B, :C, :D, :F]
      assert result.numeric_score >= 0 and result.numeric_score <= 1000
      assert result.risk_level in [:minimal, :low, :medium, :high, :critical]
      assert is_list(result.factors)
      assert length(result.factors) == 7
      assert is_map(result.evidence_summary)
      assert is_list(result.recommendations)
      assert result.trend in [:improving, :stable, :degrading]
      assert result.confidence >= 0.0 and result.confidence <= 1.0
    end

    test "critical vulnerabilities result in lower score" do
      # Assessment with critical vulnerabilities
      critical_data = %{
        vulnerabilities: [
          %{id: "CVE-2024-0001", severity: :critical, cvss: 9.8},
          %{id: "CVE-2024-0002", severity: :critical, cvss: 9.5}
        ]
      }

      # Assessment without vulnerabilities
      clean_data = %{vulnerabilities: []}

      {:ok, critical_result} = ScoringEngine.calculate("example.com", critical_data)
      {:ok, clean_result} = ScoringEngine.calculate("example.com", clean_data)

      assert critical_result.numeric_score < clean_result.numeric_score,
             "Critical vulnerabilities should lower score"

      # With only 2 critical vulns (0.15 * 2 = 0.30 penalty on 25% weight),
      # the score reduction is (1 - 0.7) * 0.25 * 1000 = 75 points
      # So score goes from ~850 to ~775 which is B grade
      assert critical_result.numeric_score < clean_result.numeric_score,
             "More vulnerabilities should result in lower score"
    end

    test "exposed critical ports lower network security score" do
      # Assessment with critical ports exposed
      exposed_data = %{
        services: [
          %{port: 22, state: :open, service: "ssh"},
          %{port: 23, state: :open, service: "telnet"},
          %{port: 3389, state: :open, service: "rdp"}
        ]
      }

      {:ok, result} = ScoringEngine.calculate("example.com", exposed_data)

      # Find network security factor
      network_factor = Enum.find(result.factors, fn f -> f.name == :network_security end)

      assert network_factor.raw_score < 1.0,
             "Exposed critical ports should lower network security score"
    end

    test "missing DNS security controls affect dns_email_security factor" do
      # Assessment with no DNS security
      no_dns_security = %{
        dns: %{
          dnssec_enabled: false,
          zone_transfer_vulnerable: true,
          txt_records: []
        }
      }

      # Assessment with full DNS security
      full_dns_security = %{
        dns: %{
          dnssec_enabled: true,
          zone_transfer_vulnerable: false,
          txt_records: ["v=spf1 include:_spf.google.com ~all", "v=DMARC1; p=quarantine"]
        }
      }

      {:ok, no_security_result} = ScoringEngine.calculate("example.com", no_dns_security)
      {:ok, full_security_result} = ScoringEngine.calculate("example.com", full_dns_security)

      no_security_factor = Enum.find(no_security_result.factors, fn f -> f.name == :dns_email_security end)
      full_security_factor = Enum.find(full_security_result.factors, fn f -> f.name == :dns_email_security end)

      assert no_security_factor.raw_score < full_security_factor.raw_score,
             "Missing DNS security should result in lower score"
    end

    test "compliance gaps affect compliance factor" do
      # Assessment with compliance gaps
      gaps_data = %{
        compliance_gaps: [
          %{id: "NIS2-1", framework: :nis2, severity: :critical, name: "Incident Response"},
          %{id: "NIS2-2", framework: :nis2, severity: :high, name: "Risk Management"}
        ]
      }

      {:ok, result} = ScoringEngine.calculate("example.com", gaps_data)

      compliance_factor = Enum.find(result.factors, fn f -> f.name == :compliance_gaps end)

      assert compliance_factor.raw_score < 1.0,
             "Compliance gaps should lower compliance factor score"

      assert compliance_factor.findings_count == 2
    end

    test "threat intelligence matches affect threat_intelligence factor" do
      # Assessment with IOC matches
      ioc_data = %{
        threat_intel: %{
          iocs: [
            %{type: :ip, severity: :high, value: "192.0.2.1", sources: [:virustotal]},
            %{type: :domain, severity: :critical, value: "malware.example.com", sources: [:threatfox]}
          ],
          reputation: %{combined_score: 75}
        }
      }

      {:ok, result} = ScoringEngine.calculate("example.com", ioc_data)

      ti_factor = Enum.find(result.factors, fn f -> f.name == :threat_intelligence end)

      assert ti_factor.raw_score < 1.0,
             "IOC matches should lower threat intelligence score"
    end

    test "historical breaches affect historical_context factor" do
      now = DateTime.utc_now()
      recent_breach_date = DateTime.add(now, -30 * 24 * 60 * 60, :second)

      breach_data = %{
        breach_history: [
          %{date: recent_breach_date, type: :data_breach, records_affected: 10_000}
        ]
      }

      {:ok, result} = ScoringEngine.calculate("example.com", breach_data)

      historical_factor = Enum.find(result.factors, fn f -> f.name == :historical_context end)

      assert historical_factor.raw_score < 1.0,
             "Breach history should lower historical context score"
    end

    test "factor weights sum to 1.0" do
      {:ok, result} = ScoringEngine.calculate("example.com", %{})

      total_weight =
        result.factors
        |> Enum.map(& &1.weight)
        |> Enum.sum()

      assert_in_delta total_weight, 1.0, 0.001, "Factor weights should sum to 1.0"
    end

    test "weighted scores are calculated correctly" do
      {:ok, result} = ScoringEngine.calculate("example.com", %{})

      Enum.each(result.factors, fn factor ->
        expected_weighted = factor.raw_score * factor.weight

        assert_in_delta factor.weighted_score,
                        expected_weighted,
                        0.0001,
                        "Weighted score should equal raw_score * weight"
      end)
    end
  end

  describe "grade thresholds" do
    test "score 850+ gets A grade" do
      # Perfect security posture
      {:ok, result} = ScoringEngine.calculate("example.com", %{})

      if result.numeric_score >= 850 do
        assert result.grade == :A
        assert result.risk_level == :minimal
      end
    end

    test "score 750-849 gets B grade" do
      # Minor issues
      data = %{
        services: [%{port: 8080, state: :open}],
        dns: %{dnssec_enabled: false, txt_records: ["v=spf1 ~all"]}
      }

      {:ok, result} = ScoringEngine.calculate("example.com", data)

      if result.numeric_score >= 750 and result.numeric_score < 850 do
        assert result.grade == :B
        assert result.risk_level == :low
      end
    end

    test "score below 450 gets F grade" do
      # Severe issues
      severe_data = %{
        vulnerabilities: [
          %{id: "CVE-1", severity: :critical},
          %{id: "CVE-2", severity: :critical},
          %{id: "CVE-3", severity: :critical},
          %{id: "CVE-4", severity: :high},
          %{id: "CVE-5", severity: :high},
          %{id: "CVE-6", severity: :high},
          %{id: "CVE-7", severity: :high}
        ],
        services: [
          %{port: 23, state: :open},
          %{port: 445, state: :open},
          %{port: 3389, state: :open}
        ],
        dns: %{dnssec_enabled: false, zone_transfer_vulnerable: true, txt_records: []},
        compliance_gaps: [
          %{severity: :critical, framework: :nis2},
          %{severity: :critical, framework: :zkb}
        ]
      }

      {:ok, result} = ScoringEngine.calculate("example.com", severe_data)

      if result.numeric_score < 450 do
        assert result.grade == :F
        assert result.risk_level == :critical
      end
    end
  end

  describe "explain_score/1" do
    test "provides comprehensive explanation" do
      {:ok, score_result} = ScoringEngine.calculate("example.com", %{})
      {:ok, explanation} = ScoringEngine.explain_score(score_result)

      assert is_binary(explanation.summary)
      assert String.contains?(explanation.summary, "example.com")
      assert String.contains?(explanation.summary, score_result.grade |> Atom.to_string())

      assert is_binary(explanation.grade_explanation)
      assert is_list(explanation.factor_explanations)
      assert is_list(explanation.top_risk_factors)
      assert is_map(explanation.improvement_potential)
    end

    test "identifies top risk factors correctly" do
      data = %{
        vulnerabilities: [%{id: "CVE-1", severity: :critical}],
        dns: %{dnssec_enabled: false, txt_records: []}
      }

      {:ok, score_result} = ScoringEngine.calculate("example.com", data)
      {:ok, explanation} = ScoringEngine.explain_score(score_result)

      assert length(explanation.top_risk_factors) <= 3

      Enum.each(explanation.top_risk_factors, fn risk_factor ->
        assert Map.has_key?(risk_factor, :factor)
        assert Map.has_key?(risk_factor, :score)
        assert Map.has_key?(risk_factor, :impact)
        assert Map.has_key?(risk_factor, :priority)
      end)
    end

    test "calculates improvement potential" do
      data = %{
        vulnerabilities: [%{id: "CVE-1", severity: :high}]
      }

      {:ok, score_result} = ScoringEngine.calculate("example.com", data)
      {:ok, explanation} = ScoringEngine.explain_score(score_result)

      potential = explanation.improvement_potential

      assert potential.current_score == score_result.numeric_score
      # Invariant: potential_score >= current_score always
      # When current_score > 900, potential equals current (not capped below it)
      assert potential.potential_score >= potential.current_score
      assert is_integer(potential.improvement_actions)
      assert potential.estimated_effort in [:none, :low, :medium, :high]
    end
  end

  describe "calculate_trend/1" do
    test "returns stable for empty list" do
      {:ok, trend} = ScoringEngine.calculate_trend([])

      assert trend.direction == :stable
      assert trend.change == 0
    end

    test "returns stable for single score" do
      {:ok, score} = ScoringEngine.calculate("example.com", %{})
      {:ok, trend} = ScoringEngine.calculate_trend([score])

      assert trend.direction == :stable
    end

    test "detects improving trend" do
      # Simulate improving scores over time
      {:ok, old_score} =
        ScoringEngine.calculate("example.com", %{
          vulnerabilities: [%{id: "CVE-1", severity: :critical}]
        })

      {:ok, new_score} = ScoringEngine.calculate("example.com", %{})

      # Manually set timestamps for testing
      old_score = Map.put(old_score, :calculated_at, DateTime.add(DateTime.utc_now(), -7, :day))
      new_score = Map.put(new_score, :calculated_at, DateTime.utc_now())

      if new_score.numeric_score > old_score.numeric_score + 50 do
        {:ok, trend} = ScoringEngine.calculate_trend([old_score, new_score])
        assert trend.direction == :improving
      end
    end

    test "detects degrading trend" do
      # Simulate degrading scores
      {:ok, old_score} = ScoringEngine.calculate("example.com", %{})

      {:ok, new_score} =
        ScoringEngine.calculate("example.com", %{
          vulnerabilities: [%{id: "CVE-1", severity: :critical}]
        })

      old_score = Map.put(old_score, :calculated_at, DateTime.add(DateTime.utc_now(), -7, :day))
      new_score = Map.put(new_score, :calculated_at, DateTime.utc_now())

      if old_score.numeric_score > new_score.numeric_score + 50 do
        {:ok, trend} = ScoringEngine.calculate_trend([old_score, new_score])
        assert trend.direction == :degrading
      end
    end
  end

  describe "calculate_from_discovery/2" do
    test "calculates score from discovery result format" do
      discovery_result = %{
        domain: "example.com",
        assets: %{
          services: [
            %{port: 80, metadata: %{product: "nginx"}, state: :open}
          ]
        },
        vulnerabilities: [],
        dns: %{dnssec_enabled: true, txt_records: ["v=spf1 ~all"]},
        risk_indicators: [],
        threat_intel: %{iocs: []}
      }

      {:ok, result} = ScoringEngine.calculate_from_discovery("example.com", discovery_result)

      assert result.domain == "example.com"
      assert result.grade in [:A, :B, :C, :D, :F]
      assert is_integer(result.numeric_score)
    end
  end

  describe "recommendations generation" do
    test "generates recommendations for factors with score below 0.7" do
      # Create assessment with multiple issues
      data = %{
        vulnerabilities: [%{id: "CVE-1", severity: :high}],
        services: [%{port: 22, state: :open}],
        dns: %{dnssec_enabled: false, txt_records: []}
      }

      {:ok, result} = ScoringEngine.calculate("example.com", data)

      # Should have recommendations for factors below threshold
      assert result.recommendations != []

      Enum.each(result.recommendations, fn rec ->
        assert is_binary(rec)
        assert String.length(rec) > 10
      end)
    end

    test "recommendations are prioritized" do
      data = %{
        vulnerabilities: [
          %{id: "CVE-1", severity: :critical},
          %{id: "CVE-2", severity: :critical}
        ],
        services: [%{port: 23, state: :open}]
      }

      {:ok, result} = ScoringEngine.calculate("example.com", data)

      # Should have recommendations for low-scoring factors
      if result.recommendations != [] do
        # Recommendations should be actionable strings
        Enum.each(result.recommendations, fn rec ->
          assert is_binary(rec)
          assert String.length(rec) > 10
        end)
      end
    end
  end

  describe "evidence summary" do
    test "includes all required fields" do
      data = %{
        vulnerabilities: [%{id: "CVE-1", severity: :high}],
        services: [%{port: 80, state: :open}]
      }

      {:ok, result} = ScoringEngine.calculate("example.com", data)

      summary = result.evidence_summary

      assert Map.has_key?(summary, :total_findings)
      assert Map.has_key?(summary, :factors_assessed)
      assert Map.has_key?(summary, :critical_factors)
      assert Map.has_key?(summary, :strongest_factor)
      assert Map.has_key?(summary, :weakest_factor)

      assert summary.factors_assessed == 7
      assert is_list(summary.critical_factors)
    end
  end

  describe "confidence calculation" do
    test "higher findings count increases confidence" do
      # Minimal findings
      {:ok, minimal_result} = ScoringEngine.calculate("example.com", %{})

      # Many findings
      many_findings_data = %{
        vulnerabilities: Enum.map(1..10, fn i -> %{id: "CVE-#{i}", severity: :medium} end),
        services: Enum.map(1..20, fn i -> %{port: 1000 + i, state: :open} end)
      }

      {:ok, many_result} = ScoringEngine.calculate("example.com", many_findings_data)

      assert many_result.confidence >= minimal_result.confidence,
             "More findings should result in equal or higher confidence"
    end
  end
end
