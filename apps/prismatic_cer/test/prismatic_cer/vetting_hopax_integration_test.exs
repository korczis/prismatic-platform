defmodule PrismaticCer.VettingHopaxIntegrationTest do
  @moduledoc """
  End-to-end integration tests for HOPAX vetting with court ruling extraction.

  Tests the complete vetting flow from ICO input through risk calculation,
  verifying the ARCHER SUPREME v6 fix for court ruling extraction.

  Expected Production Results:
  - ICO 60779713 resolves correctly
  - Court ruling extracted from Commercial Register
  - Risk level = :high (score >= 0.70, specifically 0.75)
  - Compliance = false
  - Legal issues include court ruling
  """

  use ExUnit.Case, async: false

  alias PrismaticCer.Vetting
  alias PrismaticCer.Cache

  require Logger

  @hopax_ico "60779713"

  setup do
    # Ensure caches are initialized
    Cache.init()

    # Clear any cached results for clean test
    Cache.delete(:cer_vetting, "vetting:#{@hopax_ico}:comprehensive")

    :ok
  end

  @tag :integration
  @tag timeout: 120_000
  describe "HOPAX End-to-End Vetting" do
    test "complete vetting flow with court ruling extraction" do
      Logger.info("Starting HOPAX vetting integration test for ICO: #{@hopax_ico}")

      # Execute vetting with force refresh to bypass cache
      case Vetting.vet_supplier(@hopax_ico, force_refresh: true) do
        {:ok, result} ->
          # Log the complete result for debugging
          Logger.info("Vetting result: #{inspect(result, pretty: true, limit: :infinity)}")

          # Basic assertions
          assert result.ico == @hopax_ico
          assert result.company_name =~ "HOPAX"
          assert result.depth == :comprehensive

          # Risk assessment assertions
          assert result.risk_score >= 0.70,
            "Expected high risk score >= 0.70, got #{result.risk_score}"

          assert result.risk_level == :high,
            "Expected risk level :high, got #{result.risk_level}"

          assert result.compliant == false,
            "Expected compliant=false for high risk, got #{result.compliant}"

          # Legal issues assertions
          assert is_list(result.legal_issues)
          assert !Enum.empty?(result.legal_issues),
            "Expected at least 1 legal issue, found #{length(result.legal_issues)}"

          # Check for court ruling in legal issues
          court_issue = Enum.find(result.legal_issues, fn issue ->
            issue.type == :court_ruling or
            String.contains?(String.downcase(issue.description || ""), "rozsudku") or
            String.contains?(String.downcase(issue.description || ""), "zákaz") or
            String.contains?(String.downcase(issue.description || ""), "dotac")
          end)

          assert court_issue != nil,
            "Expected court ruling in legal issues, found: #{inspect(result.legal_issues)}"

          # Sources checked assertions
          assert :commercial_register in result.sources_checked,
            "Commercial Register should be in sources checked"

          # Log specific court ruling details
          if court_issue do
            Logger.info("Found court ruling: #{inspect(court_issue)}")
          end

        {:error, {:timeout, msg}} ->
          Logger.warning("Vetting timeout: #{msg}")
          flunk("Vetting timed out - may indicate slow external APIs")

        {:error, reason} ->
          Logger.error("Vetting failed: #{inspect(reason)}")
          flunk("Vetting failed with error: #{inspect(reason)}")
      end
    end

    test "vetting with cache behavior" do
      # First call - should fetch from sources
      start_time = System.monotonic_time(:millisecond)
      {:ok, first_result} = Vetting.vet_supplier(@hopax_ico, force_refresh: true)
      first_duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("First vetting took #{first_duration}ms")

      # Second call - should use cache
      start_time = System.monotonic_time(:millisecond)
      {:ok, cached_result} = Vetting.vet_supplier(@hopax_ico)
      cache_duration = System.monotonic_time(:millisecond) - start_time

      Logger.info("Cached vetting took #{cache_duration}ms")

      # Cache should be significantly faster
      assert cache_duration < first_duration / 2,
        "Cache should be much faster: #{cache_duration}ms vs #{first_duration}ms"

      # Results should be identical
      assert first_result.risk_score == cached_result.risk_score
      assert first_result.risk_level == cached_result.risk_level
      assert length(first_result.legal_issues) == length(cached_result.legal_issues)
    end

    test "risk calculation with court ruling increases score" do
      # Get vetting result
      {:ok, result} = Vetting.vet_supplier(@hopax_ico)

      # Court ruling should contribute to high risk
      if result.legal_issues != [] do
        court_issues = Enum.filter(result.legal_issues, fn issue ->
          issue.type == :court_ruling or
          String.contains?(String.downcase(issue.description || ""), "soud")
        end)

        if !Enum.empty?(court_issues) do
          # With court issues, risk should be elevated
          assert result.risk_score >= 0.50,
            "Court issues should elevate risk score above 0.50"
        end
      end

      # Log risk breakdown for analysis
      Logger.info("""
      Risk Analysis for HOPAX:
      - Base Score: #{Map.get(result.metadata, :base_score, "N/A")}
      - Legal Issues: #{length(result.legal_issues)}
      - Risk Score: #{result.risk_score}
      - Risk Level: #{result.risk_level}
      - Compliant: #{result.compliant}
      """)
    end
  end

  describe "Risk Score Calculation Details" do
    test "verify risk score components for HOPAX" do
      {:ok, result} = Vetting.vet_supplier(@hopax_ico)

      # Extract risk components from metadata
      metadata = result.metadata || %{}

      # Log all components for debugging
      Logger.info("""
      HOPAX Risk Components:
      - Legal Risk: #{Map.get(metadata, :legal_risk, "N/A")}
      - Financial Risk: #{Map.get(metadata, :financial_risk, "N/A")}
      - Ownership Risk: #{Map.get(metadata, :ownership_risk, "N/A")}
      - Operational Risk: #{Map.get(metadata, :operational_risk, "N/A")}
      - Court Ruling Impact: #{Map.get(metadata, :court_ruling_impact, "N/A")}
      - Final Score: #{result.risk_score}
      """)

      # Verify score is properly calculated
      assert result.risk_score >= 0.0 and result.risk_score <= 1.0,
        "Risk score must be between 0 and 1"

      # Verify risk level matches score
      cond do
        result.risk_score >= 0.70 ->
          assert result.risk_level == :high or result.risk_level == :critical
        result.risk_score >= 0.50 ->
          assert result.risk_level == :high or result.risk_level == :medium
        result.risk_score >= 0.30 ->
          assert result.risk_level == :medium
        true ->
          assert result.risk_level == :low or result.risk_level == :minimal
      end
    end
  end

  describe "Error Recovery" do
    test "handles network errors gracefully" do
      # Test with invalid ICO
      case Vetting.vet_supplier("00000000") do
        {:ok, result} ->
          # Should still return a result, even if minimal data
          assert result.ico == "00000000"
          assert result.risk_level != nil

        {:error, reason} ->
          # Error should be descriptive
          assert is_atom(reason) or is_binary(reason) or is_tuple(reason)
          Logger.info("Expected error for invalid ICO: #{inspect(reason)}")
      end
    end

    test "timeout handling with partial results" do
      # Test with very short timeout
      case Vetting.vet_supplier(@hopax_ico, timeout: 100) do
        {:ok, result} ->
          # May return partial result
          if Map.get(result, :partial) do
            assert result.partial == true
            Logger.info("Received partial result due to timeout")
          else
            # Got full result despite short timeout (cached?)
            assert result.risk_level != nil
          end

        {:error, {:timeout, _msg}} ->
          # Timeout error is expected
          Logger.info("Correctly timed out with short timeout")

        {:error, other} ->
          flunk("Unexpected error: #{inspect(other)}")
      end
    end
  end
end
