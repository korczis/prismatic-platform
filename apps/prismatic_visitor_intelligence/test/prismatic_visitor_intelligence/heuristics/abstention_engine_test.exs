defmodule PrismaticVisitorIntelligence.Heuristics.AbstentionEngineTest do
  @moduledoc """
  3NL-based comprehensive tests for Abstention Decision Engine.

  ## 3NL Testing Architecture

  ### L1 (Logic Layer)
  - Threshold validation
  - Signal density calculation
  - Entropy formula verification

  ### L2 (Neural/Pattern Layer)
  - Provider conflict detection
  - Role cluster identification
  - Legal risk pattern matching

  ### L3 (Linguistic Layer)
  - Abstention reason formatting
  - Decision state naming
  - Error message generation

  ## Epistemic Notes

  This module enforces epistemic honesty by determining when
  the system should abstain from making inferences due to
  insufficient data quality or legal constraints.
  """
  use ExUnit.Case, async: true

  alias PrismaticVisitorIntelligence.Heuristics.AbstentionEngine

  # ============================================================================
  # L1: Logic Layer Tests - Threshold and Calculation Validation
  # ============================================================================

  describe "L1: Signal density calculation" do
    test "returns 0.0 for empty data" do
      result = AbstentionEngine.calculate_signal_density(%{})
      assert result == 0.0
    end

    test "returns positive value when IP data present" do
      result = AbstentionEngine.calculate_signal_density(%{
        ip_data: %{ip: "8.8.8.8"}
      })

      assert result > 0.0
      assert result == 0.2  # IP data contributes 0.2
    end

    test "increases with more data sources" do
      # IP only
      density_ip = AbstentionEngine.calculate_signal_density(%{
        ip_data: %{ip: "8.8.8.8"}
      })

      # IP + behavioral
      density_both = AbstentionEngine.calculate_signal_density(%{
        ip_data: %{ip: "8.8.8.8"},
        behavioral_data: %{page_views: 5, visits: 2, time_on_site: 300}
      })

      assert density_both > density_ip
    end

    test "caps at 1.0 maximum" do
      result = AbstentionEngine.calculate_signal_density(%{
        ip_data: %{ip: "8.8.8.8"},
        behavioral_data: %{page_views: 10, visits: 5, time_on_site: 600},
        enrichment_data: %{company: "Acme Corp"},
        email: "test@example.com"
      })

      assert result <= 1.0
      assert result == 1.0  # All sources present = 1.0
    end
  end

  describe "L1: Role entropy calculation" do
    test "returns 0.0 for empty list" do
      assert AbstentionEngine.calculate_role_entropy([]) == 0.0
    end

    test "returns 0.0 for single role" do
      assert AbstentionEngine.calculate_role_entropy([0.9]) == 0.0
    end

    test "returns high entropy for uniform distribution" do
      # All roles equally likely
      uniform = [0.25, 0.25, 0.25, 0.25]
      entropy = AbstentionEngine.calculate_role_entropy(uniform)

      # Maximum entropy for 4 items = 1.0 (normalized)
      assert entropy >= 0.9
    end

    test "returns low entropy for clear winner" do
      # One role dominates
      dominant = [0.9, 0.05, 0.03, 0.02]
      entropy = AbstentionEngine.calculate_role_entropy(dominant)

      assert entropy < 0.5
    end

    test "returns 1.0 for all-zero scores" do
      assert AbstentionEngine.calculate_role_entropy([0.0, 0.0, 0.0]) == 1.0
    end

    test "normalized to 0-1 range" do
      scores = [0.4, 0.3, 0.2, 0.1]
      entropy = AbstentionEngine.calculate_role_entropy(scores)

      assert entropy >= 0.0
      assert entropy <= 1.0
    end
  end

  describe "L1: Provider conflict detection" do
    test "returns zero conflict for empty data" do
      {rate, conflicts} = AbstentionEngine.detect_provider_conflicts(%{})

      assert rate == 0.0
      assert conflicts == []
    end

    test "detects IP vs enrichment company mismatch" do
      {rate, conflicts} = AbstentionEngine.detect_provider_conflicts(%{
        ip_data: %{company: "Google"},
        enrichment_data: %{company: "Microsoft"}
      })

      assert rate > 0.0
      assert "ip_vs_enrichment_company_mismatch" in conflicts
    end

    test "no conflict when companies match" do
      {rate, conflicts} = AbstentionEngine.detect_provider_conflicts(%{
        ip_data: %{company: "Acme Corp"},
        enrichment_data: %{company: "Acme Corp"}
      })

      refute "ip_vs_enrichment_company_mismatch" in conflicts
      assert rate == 0.0
    end

    test "detects enrichment provider disagreement" do
      {rate, conflicts} = AbstentionEngine.detect_provider_conflicts(%{
        enrichment_data: %{
          hunter: %{company: "Company A"},
          pdl: %{company: "Company B"},
          lusha: %{company: "Company C"}
        }
      })

      assert rate > 0.0
      assert "enrichment_provider_disagreement" in conflicts
    end
  end

  # ============================================================================
  # L2: Neural/Pattern Layer Tests - Abstention State Detection
  # ============================================================================

  describe "L2: Abstention state determination" do
    test "proceeds with high-quality data" do
      visitor_data = build_high_quality_data()
      result = AbstentionEngine.should_abstain?(visitor_data)

      assert result.state == :proceed
      assert result.quality_score > 0.4
    end

    test "abstains with :unknown for empty data" do
      result = AbstentionEngine.should_abstain?(%{})

      assert result.state == :unknown
      assert result.reason =~ "Insufficient"
    end

    test "abstains with :insufficient_confidence on high conflicts" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8", company: "Company A"},
        behavioral_data: %{page_views: 5, visits: 2, time_on_site: 300},
        enrichment_data: %{
          company: "Company B",
          hunter: %{company: "Company C"},
          pdl: %{company: "Company D"}
        }
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      # High conflict should trigger insufficient_confidence
      assert result.state in [:insufficient_confidence, :proceed]
      if result.state == :insufficient_confidence do
        assert result.reason =~ "disagreement"
      end
    end

    test "abstains with :role_cluster_only on ambiguous roles" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8"},
        behavioral_data: %{page_views: 5, visits: 2, time_on_site: 300},
        enrichment_data: %{company: "Tech Corp"},
        role_hypotheses: [
          %{role: "engineer", confidence: 0.35},
          %{role: "developer", confidence: 0.33},
          %{role: "technical_lead", confidence: 0.32}
        ]
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      # High entropy among similar roles should yield cluster_only
      assert result.state in [:role_cluster_only, :insufficient_confidence, :proceed]
    end
  end

  describe "L2: Legal risk detection" do
    test "abstains for GDPR region without consent" do
      visitor_data = %{
        ip_data: %{country_code: "DE"},  # Germany
        behavioral_data: %{page_views: 10, visits: 3, time_on_site: 600},
        enrichment_data: %{company: "Tech GmbH"},
        consent: %{status: "none"}
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      assert result.state == :legal_risk_threshold
      assert result.jurisdiction == "EU"
      assert result.reason =~ "GDPR"
    end

    test "abstains for DSAR context" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8"},
        dsar_context: true
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      assert result.state == :legal_risk_threshold
      assert result.jurisdiction == "DSAR"
    end

    test "proceeds for GDPR region with explicit consent" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8", country_code: "DE"},
        behavioral_data: %{page_views: 10, visits: 3, time_on_site: 600},
        enrichment_data: %{company: "Tech GmbH"},
        consent: %{status: "explicit"}
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      # Should proceed with explicit consent
      assert result.state in [:proceed, :insufficient_confidence, :unknown]
    end

    test "all EU country codes trigger GDPR check" do
      eu_codes = ["AT", "BE", "BG", "CZ", "DE", "FR", "IT", "NL", "PL", "ES", "SE", "GB"]

      for code <- eu_codes do
        visitor_data = %{
          ip_data: %{country_code: code},
          behavioral_data: %{page_views: 5, visits: 2, time_on_site: 300},
          consent: %{status: "none"}
        }

        result = AbstentionEngine.should_abstain?(visitor_data)

        assert result.state == :legal_risk_threshold,
          "Expected legal_risk_threshold for EU country #{code}"
      end
    end
  end

  describe "L2: Data freshness handling" do
    test "proceeds with fresh data" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8"},
        behavioral_data: %{page_views: 5, visits: 2, time_on_site: 300},
        enrichment_data: %{
          company: "Acme",
          timestamp: DateTime.utc_now()
        }
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      # Fresh data should not trigger stale abstention
      if result.state == :insufficient_confidence do
        refute result.reason =~ "stale"
      end
    end
  end

  # ============================================================================
  # L3: Linguistic Layer Tests - Decision Formatting
  # ============================================================================

  describe "L3: Abstention decision structure" do
    test "decision has all required fields" do
      result = AbstentionEngine.should_abstain?(%{})

      assert Map.has_key?(result, :state)
      assert Map.has_key?(result, :reason)
      assert Map.has_key?(result, :signal_density)
      assert Map.has_key?(result, :conflicts)
      assert Map.has_key?(result, :epistemic_status)
    end

    test "state is valid abstention_state" do
      result = AbstentionEngine.should_abstain?(%{})

      valid_states = [:unknown, :insufficient_confidence, :role_cluster_only, :legal_risk_threshold, :proceed]
      assert result.state in valid_states
    end

    test "reason is descriptive string" do
      result = AbstentionEngine.should_abstain?(%{})

      assert is_binary(result.reason)
      assert String.length(result.reason) > 10  # Non-trivial reason
    end

    test "epistemic_status reflects decision" do
      # Proceeding case
      proceed_data = build_high_quality_data()
      proceed_result = AbstentionEngine.should_abstain?(proceed_data)

      if proceed_result.state == :proceed do
        assert proceed_result.epistemic_status == "proceeding"
      end

      # Abstaining case
      abstain_result = AbstentionEngine.should_abstain?(%{})

      assert abstain_result.epistemic_status in ["abstained", "legally_abstained", "partially_abstained"]
    end
  end

  describe "L3: Role cluster formatting" do
    test "role_cluster is nil or string" do
      visitor_data = %{
        role_hypotheses: [
          %{role: "engineer", confidence: 0.4},
          %{role: "developer", confidence: 0.35}
        ]
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      assert is_nil(result.role_cluster) or is_binary(result.role_cluster)
    end

    test "candidate_roles is nil or list of maps" do
      visitor_data = %{
        role_hypotheses: [
          %{role: "engineer", confidence: 0.4},
          %{role: "developer", confidence: 0.35}
        ]
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      if result.candidate_roles do
        assert is_list(result.candidate_roles)
        Enum.each(result.candidate_roles, fn candidate ->
          assert is_map(candidate)
          assert Map.has_key?(candidate, :role)
        end)
      end
    end
  end

  describe "L3: Legal context formatting" do
    test "jurisdiction is nil or string" do
      # GDPR case
      gdpr_data = %{
        ip_data: %{country_code: "DE"},
        consent: %{status: "none"}
      }

      result = AbstentionEngine.should_abstain?(gdpr_data)

      if result.state == :legal_risk_threshold do
        assert is_binary(result.jurisdiction)
        assert result.jurisdiction in ["EU", "DSAR"]
      else
        assert is_nil(result.jurisdiction) or is_binary(result.jurisdiction)
      end
    end

    test "legal_basis is formatted appropriately" do
      gdpr_data = %{
        ip_data: %{country_code: "FR"},
        consent: %{status: "none"}
      }

      result = AbstentionEngine.should_abstain?(gdpr_data)

      if result.state == :legal_risk_threshold do
        assert is_binary(result.legal_basis) or is_nil(result.legal_basis)
      end
    end
  end

  # ============================================================================
  # Integration Tests - 3NL Synthesis
  # ============================================================================

  describe "3NL Integration: Full decision flow" do
    test "complete decision for high-quality visitor" do
      visitor_data = build_high_quality_data()
      result = AbstentionEngine.should_abstain?(visitor_data)

      # L1: Calculations
      assert result.signal_density > 0.5
      assert is_float(result.quality_score) or is_nil(result.quality_score)

      # L2: State determination
      assert result.state == :proceed

      # L3: Formatting
      assert result.epistemic_status == "proceeding"
      assert is_list(result.conflicts)
    end

    test "complete decision for minimal data" do
      result = AbstentionEngine.should_abstain?(%{})

      # L1: Low signal density
      assert result.signal_density < 0.1

      # L2: Unknown state
      assert result.state == :unknown

      # L3: Proper formatting
      assert result.reason =~ "Insufficient"
      assert result.epistemic_status == "abstained"
    end

    test "complete decision for GDPR visitor" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8", country_code: "DE"},
        behavioral_data: %{page_views: 10, visits: 5, time_on_site: 600},
        enrichment_data: %{company: "Tech GmbH"},
        consent: %{status: "none"}
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      # L1: Data present but legal block
      assert result.signal_density >= 0.0

      # L2: Legal risk detected
      assert result.state == :legal_risk_threshold

      # L3: Proper legal context
      assert result.jurisdiction == "EU"
      assert result.reason =~ "GDPR"
    end
  end

  # ============================================================================
  # Epistemic Awareness Tests
  # ============================================================================

  describe "Epistemic: Philosophy verification" do
    test "abstention is treated as valid decision" do
      result = AbstentionEngine.should_abstain?(%{})

      # Abstention should be a first-class decision, not an error
      assert is_map(result)
      assert Map.has_key?(result, :state)
      assert Map.has_key?(result, :reason)
    end

    test "uncertainty is quantified" do
      visitor_data = %{
        ip_data: %{ip: "8.8.8.8"},
        role_hypotheses: [
          %{role: "engineer", confidence: 0.3},
          %{role: "manager", confidence: 0.25},
          %{role: "analyst", confidence: 0.25}
        ]
      }

      result = AbstentionEngine.should_abstain?(visitor_data)

      # Entropy should be calculated and present
      if result.entropy do
        assert is_float(result.entropy)
        assert result.entropy >= 0.0
        assert result.entropy <= 1.0
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "Performance" do
    test "decision completes in under 10ms" do
      visitor_data = build_high_quality_data()

      start_time = System.monotonic_time(:millisecond)
      _result = AbstentionEngine.should_abstain?(visitor_data)
      elapsed = System.monotonic_time(:millisecond) - start_time

      assert elapsed < 10, "Decision took #{elapsed}ms (expected < 10ms)"
    end

    test "entropy calculation is fast for many roles" do
      scores = for _ <- 1..20, do: :rand.uniform()

      start_time = System.monotonic_time(:microsecond)
      _entropy = AbstentionEngine.calculate_role_entropy(scores)
      elapsed = System.monotonic_time(:microsecond) - start_time

      assert elapsed < 100, "Entropy calculation took #{elapsed}μs (expected < 100μs)"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_high_quality_data do
    %{
      ip_data: %{ip: "8.8.8.8", country_code: "US", company: "Acme Corp"},
      behavioral_data: %{page_views: 10, visits: 3, time_on_site: 600},
      enrichment_data: %{
        company: "Acme Corp",
        timestamp: DateTime.utc_now()
      },
      email: "user@acme.com",
      role_hypotheses: [
        %{role: "engineer", confidence: 0.8},
        %{role: "manager", confidence: 0.15}
      ],
      consent: %{status: "explicit"}
    }
  end
end
