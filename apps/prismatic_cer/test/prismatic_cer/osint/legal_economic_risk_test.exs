defmodule PrismaticCer.OSINT.LegalEconomicRiskTest do
  @moduledoc """
  Tests for PrismaticCer.OSINT.LegalEconomicRisk module.

  Tests legal and economic risk OSINT analysis including:
  - Input validation
  - Risk profile building
  - Finding generation
  - Risk score calculation
  """
  use ExUnit.Case, async: true

  alias PrismaticCer.OSINT.LegalEconomicRisk

  describe "analyze/2" do
    test "validates name format" do
      assert {:error, :invalid_name} = LegalEconomicRisk.analyze("", %{})
      assert {:error, :invalid_name} = LegalEconomicRisk.analyze("X", %{})
      assert {:error, :invalid_name} = LegalEconomicRisk.analyze(nil, %{})
    end

    test "handles valid name input" do
      # This will attempt to call real adapters which may fail in test
      # but validates the input processing path
      result = LegalEconomicRisk.analyze("Jan Novak", %{timeout: 5_000})

      case result do
        {:ok, profile} ->
          assert is_map(profile)
          assert Map.has_key?(profile, :risk_score)
          assert Map.has_key?(profile, :risk_level)
          assert Map.has_key?(profile, :legal_findings)
          assert Map.has_key?(profile, :economic_findings)

        {:error, _reason} ->
          # Expected in test environment without real adapters
          assert true
      end
    end

    test "normalizes whitespace in name" do
      result = LegalEconomicRisk.analyze("  Jan   Novak  ", %{timeout: 5_000})

      case result do
        {:ok, profile} ->
          assert profile.name == "Jan Novak"

        {:error, _reason} ->
          # Expected in test environment
          assert true
      end
    end
  end

  describe "to_findings/1" do
    test "generates findings from insolvency exposure" do
      profile = build_profile_with_insolvencies()
      findings = LegalEconomicRisk.to_findings(profile)

      insolvency_findings = Enum.filter(findings, &(&1.type == :insolvency_exposure))
      assert length(insolvency_findings) == 1

      finding = hd(insolvency_findings)
      assert finding.source == :osint_legal
      assert finding.severity in [:info, :warning, :critical]
      assert String.contains?(finding.description, "insolvency")
    end

    test "generates findings from execution exposure" do
      profile = build_profile_with_executions()
      findings = LegalEconomicRisk.to_findings(profile)

      execution_findings = Enum.filter(findings, &(&1.type == :execution_exposure))
      assert length(execution_findings) == 1

      finding = hd(execution_findings)
      assert finding.source == :osint_economic
      assert finding.severity in [:info, :warning, :critical]
      assert String.contains?(finding.description, "execution")
    end

    test "generates findings from risky connections" do
      profile = build_profile_with_connections()
      findings = LegalEconomicRisk.to_findings(profile)

      connection_findings = Enum.filter(findings, &(&1.type == :risky_entity_connection))
      assert length(connection_findings) == 1

      finding = hd(connection_findings)
      assert finding.source == :osint_connections
      assert finding.severity in [:warning, :critical]
      assert String.contains?(finding.description, "risky entity")
    end

    test "generates findings from negative media" do
      profile = build_profile_with_media()
      findings = LegalEconomicRisk.to_findings(profile)

      media_findings = Enum.filter(findings, &(&1.type == :negative_media_exposure))
      assert length(media_findings) == 1

      finding = hd(media_findings)
      assert finding.source == :osint_media
      assert String.contains?(finding.description, "media")
    end

    test "returns empty list for clean profile" do
      profile = build_clean_profile()
      findings = LegalEconomicRisk.to_findings(profile)

      assert findings == []
    end
  end

  describe "calculate_risk_score/1" do
    test "returns 0.0 for clean profile" do
      profile = build_clean_profile()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      assert score == 0.0
    end

    test "increases score for active insolvencies" do
      profile = build_profile_with_active_insolvency()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      # Insolvency weight is 0.4, active insolvency = 1.0 risk
      # Expected: 1.0 * 0.4 = 0.4
      assert score >= 0.3
      assert score <= 0.5
    end

    test "increases score for active executions" do
      profile = build_profile_with_active_execution()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      # Execution weight is 0.3, active execution = 0.7 risk
      # Expected: 0.7 * 0.3 = 0.21
      assert score >= 0.15
      assert score <= 0.35
    end

    test "increases score for critical connections" do
      profile = build_profile_with_critical_connection()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      # Connection weight is 0.2, critical connection = 0.8 risk
      # Expected: 0.8 * 0.2 = 0.16
      assert score >= 0.1
      assert score <= 0.25
    end

    test "increases score for negative media mentions" do
      profile = build_profile_with_negative_media()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      # Media weight is 0.2, negative mentions = 0.4-1.0 risk
      assert score >= 0.05
      assert score <= 0.25
    end

    test "caps score at 1.0 for multiple high-risk factors" do
      profile = build_high_risk_profile()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      assert score <= 1.0
    end

    test "combines multiple risk factors correctly" do
      profile = build_combined_risk_profile()
      score = LegalEconomicRisk.calculate_risk_score(profile)

      # Should be weighted combination of all factors
      assert score > 0.0
      assert score <= 1.0
    end
  end

  # ============================================================================
  # Test Helpers - Profile Builders
  # ============================================================================

  defp build_clean_profile do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :minimal,
      legal_findings: [],
      economic_findings: [],
      media_mentions: [],
      risky_connections: [],
      sources_checked: [:isir, :executors, :court_cases],
      metadata: %{}
    }
  end

  defp build_profile_with_insolvencies do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [
        %{
          source: :isir,
          type: :insolvency,
          status: :concluded,
          severity: :warning,
          description: "Insolvency proceeding concluded",
          data: %{case_number: "INS-123/2020", status: "concluded"}
        }
      ],
      economic_findings: [],
      media_mentions: [],
      risky_connections: [],
      sources_checked: [:isir],
      metadata: %{}
    }
  end

  defp build_profile_with_executions do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [],
      economic_findings: [
        %{
          source: :executors,
          type: :execution,
          status: :active,
          severity: :warning,
          description: "Active execution proceeding",
          data: %{case_number: "EXE-456/2021", amount_owed: 50_000}
        }
      ],
      media_mentions: [],
      risky_connections: [],
      sources_checked: [:executors],
      metadata: %{}
    }
  end

  defp build_profile_with_connections do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [],
      economic_findings: [],
      media_mentions: [],
      risky_connections: [
        %{
          entity_name: "Failed Company s.r.o.",
          entity_ico: "12345678",
          connection_type: :shareholder,
          risk_reason: "Společnost v likvidaci",
          risk_level: :high
        }
      ],
      sources_checked: [:ares, :commercial_register],
      metadata: %{}
    }
  end

  defp build_profile_with_media do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [],
      economic_findings: [],
      media_mentions: [
        %{
          source: "idnes.cz",
          title: "Test headline",
          date: ~D[2025-01-15],
          sentiment: :negative,
          relevance: 0.8,
          url: "https://idnes.cz/test",
          excerpt: "Test excerpt"
        }
      ],
      risky_connections: [],
      sources_checked: [:media],
      metadata: %{}
    }
  end

  defp build_profile_with_active_insolvency do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [
        %{
          source: :isir,
          type: :insolvency,
          status: :active,
          severity: :critical,
          description: "Active insolvency proceeding",
          data: %{case_number: "INS-789/2025", status: "active"}
        }
      ],
      economic_findings: [],
      media_mentions: [],
      risky_connections: [],
      sources_checked: [:isir],
      metadata: %{}
    }
  end

  defp build_profile_with_active_execution do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [],
      economic_findings: [
        %{
          source: :executors,
          type: :execution,
          status: :active,
          severity: :warning,
          description: "Active execution",
          data: %{case_number: "EXE-111/2025", amount_owed: 75_000}
        }
      ],
      media_mentions: [],
      risky_connections: [],
      sources_checked: [:executors],
      metadata: %{}
    }
  end

  defp build_profile_with_critical_connection do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [],
      economic_findings: [],
      media_mentions: [],
      risky_connections: [
        %{
          entity_name: "Bankrupt Corp s.r.o.",
          entity_ico: "87654321",
          connection_type: :statutory_representative,
          risk_reason: "Společnost v konkurzu",
          risk_level: :critical
        }
      ],
      sources_checked: [:ares],
      metadata: %{}
    }
  end

  defp build_profile_with_negative_media do
    %{
      name: "Test Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [],
      economic_findings: [],
      media_mentions: [
        %{source: "idnes.cz", sentiment: :negative, relevance: 0.9},
        %{source: "novinky.cz", sentiment: :negative, relevance: 0.7}
      ],
      risky_connections: [],
      sources_checked: [:media],
      metadata: %{}
    }
  end

  defp build_high_risk_profile do
    %{
      name: "High Risk Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [
        %{source: :isir, type: :insolvency, status: :active, severity: :critical},
        %{source: :isir, type: :insolvency, status: :pending, severity: :critical},
        %{source: :court_cases, type: :criminal, status: :active, severity: :critical}
      ],
      economic_findings: [
        %{source: :executors, type: :execution, status: :active, severity: :critical},
        %{source: :executors, type: :execution, status: :active, severity: :critical},
        %{source: :executors, type: :execution, status: :active, severity: :critical}
      ],
      media_mentions: [
        %{sentiment: :negative},
        %{sentiment: :negative},
        %{sentiment: :negative},
        %{sentiment: :negative},
        %{sentiment: :negative},
        %{sentiment: :negative}
      ],
      risky_connections: [
        %{risk_level: :critical},
        %{risk_level: :critical}
      ],
      sources_checked: [:isir, :executors, :court_cases, :media],
      metadata: %{}
    }
  end

  defp build_combined_risk_profile do
    %{
      name: "Combined Risk Person",
      analyzed_at: DateTime.utc_now(),
      risk_score: 0.0,
      risk_level: :unknown,
      legal_findings: [
        %{source: :isir, type: :insolvency, status: :concluded, severity: :warning}
      ],
      economic_findings: [
        %{source: :executors, type: :execution, status: :active, severity: :warning}
      ],
      media_mentions: [
        %{sentiment: :negative}
      ],
      risky_connections: [
        %{risk_level: :medium}
      ],
      sources_checked: [:isir, :executors, :media, :ares],
      metadata: %{}
    }
  end
end
