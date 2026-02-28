#!/usr/bin/env elixir
# scripts/test_hopax_production_v6.exs
#
# Production validation script for ARCHER SUPREME v6 HOPAX fix
# Tests ICO resolution, court ruling extraction, and risk calculation
#
# Usage: mix run scripts/test_hopax_production_v6.exs

defmodule HopaxProductionValidator do
  @moduledoc """
  Production validation for HOPAX (ICO: 60779713) ARCHER SUPREME v6 fix.

  Validates:
  1. ICO → subjektId resolution
  2. Court ruling extraction from "Ostatní skutečnosti"
  3. Risk calculation with court data
  4. End-to-end vetting flow
  """

  require Logger

  @hopax_ico "60779713"
  @expected_subjekt_id "9176"
  @expected_risk_level :high
  @expected_risk_score_min 0.70

  def run do
    IO.puts("\n" <> String.duplicate("=", 80))
    IO.puts("ARCHER SUPREME v6 - HOPAX Production Validation")
    IO.puts("ICO: #{@hopax_ico}")
    IO.puts("Expected: subjektId=#{@expected_subjekt_id}, risk=high, court ruling present")
    IO.puts(String.duplicate("=", 80) <> "\n")

    # Test 1: Commercial Register ICO Resolution
    test_commercial_register()

    # Test 2: Court Ruling Extraction
    test_court_ruling_extraction()

    # Test 3: End-to-End Vetting
    test_vetting_flow()

    # Test 4: Cache Behavior
    test_cache_behavior()

    # Summary
    print_summary()
  end

  defp test_commercial_register do
    IO.puts("TEST 1: Commercial Register ICO Resolution")
    IO.puts(String.duplicate("-", 40))

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    # Initialize if needed
    CommercialRegister.init()

    # Test search by ICO
    IO.write("  Searching by ICO #{@hopax_ico}... ")
    case CommercialRegister.search(@hopax_ico, search_type: :ico) do
      {:ok, results} when is_list(results) and length(results) > 0 ->
        first = List.first(results)
        IO.puts("✓")
        IO.puts("    Found: #{first.title}")
        IO.puts("    Source ID: #{first.source_id}")
        IO.puts("    ICO: #{first.data.ico}")

        if first.source_id != @hopax_ico do
          IO.puts("    ✓ ICO resolved to subjektId: #{first.source_id}")
        else
          IO.puts("    ⚠ Warning: source_id is still ICO, not subjektId")
        end

      {:ok, []} ->
        IO.puts("✗ No results found!")

      {:error, reason} ->
        IO.puts("✗ Error: #{inspect(reason)}")
    end

    # Test get_details with ICO
    IO.write("\n  Fetching details by ICO #{@hopax_ico}... ")
    case CommercialRegister.get_details(@hopax_ico) do
      {:ok, details} ->
        IO.puts("✓")
        IO.puts("    Company: #{details.company_name}")
        IO.puts("    ICO: #{details.ico}")
        IO.puts("    Legal form: #{details.legal_form}")

        # Check for court ruling
        other_facts = Map.get(details, :other_facts, "")
        if other_facts != "" do
          IO.puts("    ✓ Other facts found (#{String.length(other_facts)} chars)")

          # Check for court patterns
          court_keywords = ["rozsudku", "zákaz", "dotac", "soud"]
          found_keywords = Enum.filter(court_keywords, fn keyword ->
            String.contains?(String.downcase(other_facts), keyword)
          end)

          if length(found_keywords) > 0 do
            IO.puts("    ✓ Court ruling detected! Keywords: #{inspect(found_keywords)}")
            IO.puts("    Preview: #{String.slice(other_facts, 0, 200)}...")
          else
            IO.puts("    ⚠ No court keywords found in other_facts")
          end
        else
          IO.puts("    ⚠ No other_facts extracted")
        end

      {:error, reason} ->
        IO.puts("✗ Error: #{inspect(reason)}")
    end

    IO.puts("")
  end

  defp test_court_ruling_extraction do
    IO.puts("TEST 2: Court Ruling Extraction Details")
    IO.puts(String.duplicate("-", 40))

    alias PrismaticOsintSources.Adapters.Czech.CommercialRegister

    IO.write("  Testing beneficial owners extraction... ")
    case CommercialRegister.get_beneficial_owners(@hopax_ico) do
      {:ok, owners} when is_list(owners) ->
        IO.puts("✓")
        IO.puts("    Found #{length(owners)} owner(s)")

        Enum.each(owners, fn owner ->
          IO.puts("    - #{owner.name}: #{owner.ownership_pct || 0}% (#{owner.role || "unknown"})")
        end)

      {:error, reason} ->
        IO.puts("✗ Error: #{inspect(reason)}")
    end

    IO.puts("")
  end

  defp test_vetting_flow do
    IO.puts("TEST 3: End-to-End Vetting Flow")
    IO.puts(String.duplicate("-", 40))

    alias PrismaticCer.Vetting

    IO.write("  Vetting HOPAX (ICO: #{@hopax_ico})... ")
    start_time = System.monotonic_time(:millisecond)

    case Vetting.vet_supplier(@hopax_ico, force_refresh: true) do
      {:ok, result} ->
        duration = System.monotonic_time(:millisecond) - start_time
        IO.puts("✓ (#{duration}ms)")

        # Display results
        IO.puts("    Company: #{result.company_name}")
        IO.puts("    Risk Score: #{Float.round(result.risk_score, 3)}")
        IO.puts("    Risk Level: #{result.risk_level}")
        IO.puts("    Compliant: #{result.compliant}")
        IO.puts("    Legal Issues: #{length(result.legal_issues)}")

        # Check expectations
        if result.risk_score >= @expected_risk_score_min do
          IO.puts("    ✓ Risk score >= #{@expected_risk_score_min}")
        else
          IO.puts("    ✗ Risk score too low: #{result.risk_score}")
        end

        if result.risk_level == @expected_risk_level do
          IO.puts("    ✓ Risk level is :#{@expected_risk_level}")
        else
          IO.puts("    ✗ Unexpected risk level: #{result.risk_level}")
        end

        if result.compliant == false do
          IO.puts("    ✓ Correctly marked as non-compliant")
        else
          IO.puts("    ✗ Should be non-compliant for high risk")
        end

        # Check for court ruling in legal issues
        if length(result.legal_issues) > 0 do
          IO.puts("\n    Legal Issues Details:")
          Enum.each(result.legal_issues, fn issue ->
            IO.puts("      - Type: #{issue.type}")
            IO.puts("        Description: #{String.slice(issue.description || "N/A", 0, 100)}")

            if String.contains?(String.downcase(issue.description || ""), "rozsudku") or
               String.contains?(String.downcase(issue.description || ""), "zákaz") or
               String.contains?(String.downcase(issue.description || ""), "dotac") do
              IO.puts("        ✓ Court ruling detected!")
            end
          end)
        end

        # Check sources
        IO.puts("\n    Sources checked: #{inspect(result.sources_checked)}")
        if :commercial_register in result.sources_checked do
          IO.puts("    ✓ Commercial Register was checked")
        end

      {:error, {:timeout, msg}} ->
        IO.puts("✗ Timeout: #{msg}")

      {:error, reason} ->
        IO.puts("✗ Error: #{inspect(reason)}")
    end

    IO.puts("")
  end

  defp test_cache_behavior do
    IO.puts("TEST 4: Cache Behavior")
    IO.puts(String.duplicate("-", 40))

    alias PrismaticCer.Vetting

    # First call (already cached from previous test)
    IO.write("  Testing cached vetting... ")
    start_time = System.monotonic_time(:millisecond)

    case Vetting.vet_supplier(@hopax_ico) do
      {:ok, _result} ->
        duration = System.monotonic_time(:millisecond) - start_time
        IO.puts("✓ (#{duration}ms)")

        if duration < 100 do
          IO.puts("    ✓ Cache hit confirmed (< 100ms)")
        else
          IO.puts("    ⚠ Slower than expected for cache: #{duration}ms")
        end

      {:error, reason} ->
        IO.puts("✗ Error: #{inspect(reason)}")
    end

    # Force refresh
    IO.write("\n  Testing force refresh... ")
    start_time = System.monotonic_time(:millisecond)

    case Vetting.vet_supplier(@hopax_ico, force_refresh: true) do
      {:ok, _result} ->
        duration = System.monotonic_time(:millisecond) - start_time
        IO.puts("✓ (#{duration}ms)")

        if duration > 1000 do
          IO.puts("    ✓ Force refresh confirmed (> 1000ms)")
        else
          IO.puts("    ⚠ Faster than expected for fresh fetch: #{duration}ms")
        end

      {:error, reason} ->
        IO.puts("✗ Error: #{inspect(reason)}")
    end

    IO.puts("")
  end

  defp print_summary do
    IO.puts(String.duplicate("=", 80))
    IO.puts("VALIDATION SUMMARY")
    IO.puts(String.duplicate("=", 80))

    IO.puts("""

    ARCHER SUPREME v6 Fix Validation Complete!

    Key Points Tested:
    1. ICO Resolution: ICO #{@hopax_ico} → subjektId mapping
    2. Court Ruling: Extraction from "Ostatní skutečnosti"
    3. Risk Assessment: High risk level with score >= 0.70
    4. Compliance: Correctly marked as non-compliant
    5. Cache: Proper caching and force refresh behavior

    Expected Production Behavior:
    - HOPAX (ICO: 60779713) will be flagged as high risk
    - Court ruling will be detected and included in legal issues
    - System will correctly prevent compliance approval
    - Cache will speed up subsequent checks

    If all tests passed (✓), the ARCHER SUPREME v6 fix is working correctly.
    If any tests failed (✗), review the error messages and debug accordingly.
    """)

    IO.puts(String.duplicate("=", 80))
  end
end

# Run the validator
HopaxProductionValidator.run()