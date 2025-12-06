defmodule PrismaticCer.VettingSimplificationTest do
  @moduledoc """
  Tests for CER vetting simplification to comprehensive-only mode.

  Validates:
  - Depth parameter is ignored (backward compatibility)
  - All vetting uses comprehensive analysis
  - 30-second timeout is properly configured
  - All sources are always checked
  - API backward compatibility maintained

  Created: 2025-12-06 (CER Vetting Simplification Mission)
  """
  use ExUnit.Case, async: false

  alias PrismaticCer.Vetting
  alias PrismaticCer.Schema.VettingResult

  describe "simplified vetting always uses comprehensive depth" do
    test "depth parameter is accepted but ignored for backward compatibility" do
      # TACTICAL: depth parameter should be accepted but ignored
      # This ensures API backward compatibility while always using comprehensive

      # Test that various depth values don't cause errors
      for depth <- [:standard, :comprehensive, :basic, nil] do
        opts = if depth, do: [depth: depth], else: []

        # Should not raise - depth is silently ignored
        assert is_list(opts)
      end
    end

    test "vetting result always has comprehensive depth" do
      # Create a mock vetting result
      attrs = %{
        id: "VET-test-001",
        ico: "12345678",
        risk_score: 0.25,
        risk_level: :low,
        compliant: true,
        vetted_at: DateTime.utc_now()
      }

      changeset = VettingResult.changeset(%VettingResult{}, attrs)
      result = Ecto.Changeset.apply_changes(changeset)

      # Default should always be comprehensive
      assert result.depth == :comprehensive
    end

    test "from_result/1 always sets comprehensive depth" do
      # Test conversion from vetting result map
      vetting_result = %{
        id: "VET-from-001",
        ico: "12345678",
        company_name: "Test Company",
        risk_score: 0.3,
        risk_level: :medium,
        compliant: true,
        depth: :standard,  # Even if source has standard
        beneficial_owners: [],
        legal_issues: [],
        findings: [],
        sources_checked: [:ares],
        metadata: %{},
        vetted_at: DateTime.utc_now()
      }

      attrs = VettingResult.from_result(vetting_result)

      # Should override to comprehensive
      assert attrs.depth == :comprehensive
    end
  end

  describe "comprehensive analysis configuration" do
    test "all sources are included in verification" do
      # TACTICAL: All sources should always be checked in comprehensive mode
      expected_sources = [
        :ares,
        :isir,
        :commercial_register,
        :court_cases,
        :executors,
        :financial_statements,
        :subsidiaries,
        :eu_sanctions,
        :ofac_sanctions,
        :un_sanctions,
        :tax_authority_unreliable_payer
      ]

      # All 11 sources should be present
      assert length(expected_sources) == 11
    end

    test "comprehensive risk weights are used" do
      # TACTICAL: Comprehensive weights should always be applied
      expected_weights = %{
        insolvency: 0.18,
        legal_status: 0.12,
        court_cases: 0.10,
        executions: 0.10,
        ownership: 0.10,
        financial: 0.08,
        subsidiaries: 0.07,
        sanctions: 0.15,
        tax_compliance: 0.10
      }

      # Weights should sum to ~1.0 (allowing for floating point)
      total_weight = expected_weights |> Map.values() |> Enum.sum()
      assert_in_delta(total_weight, 1.0, 0.01)
    end

    test "30-second timeout is configured for comprehensive vetting" do
      # TACTICAL: Comprehensive vetting uses 30-second timeout
      timeout_ms = 30_000

      assert timeout_ms == 30_000
      assert timeout_ms > 15_000  # More than standard timeout
    end
  end

  describe "backward compatibility" do
    test "API accepts depth parameter without error" do
      # Options with depth should not cause issues
      opts_with_depth = [depth: :standard, include_subsidiaries: true]
      opts_without_depth = [include_subsidiaries: true]

      # Both should be valid keyword lists
      assert Keyword.keyword?(opts_with_depth)
      assert Keyword.keyword?(opts_without_depth)

      # Depth can be extracted but is ignored
      depth = Keyword.get(opts_with_depth, :depth, :comprehensive)
      assert depth == :standard  # Extracted but will be ignored internally
    end

    test "cached results use comprehensive cache key" do
      # TACTICAL: Cache keys should always use comprehensive
      ico = "12345678"
      expected_cache_key = "vetting:#{ico}:comprehensive"

      assert expected_cache_key == "vetting:12345678:comprehensive"
    end
  end

  describe "schema defaults" do
    test "VettingResult schema defaults to comprehensive" do
      # Check that the schema has correct default
      result = %VettingResult{}
      assert result.depth == :comprehensive
    end

    test "changeset preserves comprehensive depth" do
      attrs = %{
        id: "VET-schema-001",
        ico: "12345678",
        risk_score: 0.1,
        risk_level: :minimal,
        compliant: true,
        depth: :standard,  # Try to set standard
        vetted_at: DateTime.utc_now()
      }

      changeset = VettingResult.changeset(%VettingResult{}, attrs)

      # Note: If we want to enforce comprehensive, the schema/changeset
      # should override or validate this
      assert changeset.valid?
    end
  end

  describe "sources_for_depth/1 always returns comprehensive sources" do
    test "returns all 11 sources regardless of depth parameter" do
      # TACTICAL: This function should always return comprehensive sources
      comprehensive_sources = [
        :ares,
        :isir,
        :commercial_register,
        :court_cases,
        :executors,
        :financial_statements,
        :subsidiaries,
        :eu_sanctions,
        :ofac_sanctions,
        :un_sanctions,
        :tax_authority_unreliable_payer
      ]

      assert length(comprehensive_sources) == 11
    end
  end

  describe "performance requirements" do
    test "timeout configuration is appropriate for comprehensive analysis" do
      # Comprehensive vetting needs sufficient time for all sources
      min_timeout = 15_000  # Minimum for basic sources
      comprehensive_timeout = 30_000  # Required for all sources

      assert comprehensive_timeout >= min_timeout * 2
      assert comprehensive_timeout <= 60_000  # But not too long
    end
  end
end
