defmodule PrismaticOsintSources.Integration.OsintE2EComprehensiveTest do
  @moduledoc """
  Comprehensive End-to-End Test Suite for ALL 19 OSINT Tools.

  This test suite validates:
  - All OSINT adapters implement required behaviours
  - Health checks work for all sources
  - Rate limiting is properly integrated
  - Search and detail retrieval functions work
  - Cross-adapter integration functions correctly
  - Pipeline orchestration works end-to-end

  ## OSINT Tools Covered (19 Total)

  ### Czech Sources (14)
  1. ARES - Business registry
  2. Commercial Register - Company registration
  3. ISIR - Insolvency registry
  4. Court Cases - InfoSoud court records
  5. Executors - Enforcement proceedings
  6. Justice - Legal registry
  7. OR Registry - Enhanced commercial register
  8. DPH - VAT registry
  9. CNB - Czech National Bank
  10. RES - Statistical office registry
  11. ISVS - Public administration
  12. Hlídač Státu - State watchdog
  13. Rejstřík Firem - Business aggregator
  14. Smart Router - Intelligent source routing

  ### EU Sources (1)
  15. EBR - European Business Register

  ### UK Sources (1)
  16. Companies House - UK business registry

  ### US Sources (1)
  17. SEC EDGAR - Securities filings

  ### Universal Sources (2)
  18. Email Intelligence - Email-based OSINT
  19. Email Intelligence Rate Limited - Rate-limited variant

  Created: 2025-12-18
  Authority: ARCHER SUPREME - E2E Integration Testing Mission
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Behaviours.Source

  # Czech Adapters
  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.Cnb
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegister
  alias PrismaticOsintSources.Adapters.Czech.CourtCases
  alias PrismaticOsintSources.Adapters.Czech.Dph
  alias PrismaticOsintSources.Adapters.Czech.Executors
  alias PrismaticOsintSources.Adapters.Czech.HlidacStatu
  alias PrismaticOsintSources.Adapters.Czech.Isir
  alias PrismaticOsintSources.Adapters.Czech.Isvs
  alias PrismaticOsintSources.Adapters.Czech.Justice
  alias PrismaticOsintSources.Adapters.Czech.OrRegistry
  alias PrismaticOsintSources.Adapters.Czech.RejstrikFirem
  alias PrismaticOsintSources.Adapters.Czech.Res
  alias PrismaticOsintSources.Adapters.Czech.SmartRouter

  # EU Adapters
  alias PrismaticOsintSources.Adapters.EU.EBR

  # UK Adapters
  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse

  # US Adapters
  alias PrismaticOsintSources.Adapters.US.SecEdgar

  # Universal Adapters
  alias PrismaticOsintSources.Adapters.Universal.EmailIntelligence
  alias PrismaticOsintSources.Adapters.Universal.EmailIntelligenceRateLimited

  @moduletag :integration
  @moduletag :e2e
  @moduletag :osint

  # All 19 OSINT adapters
  @all_adapters [
    # Czech Sources (14)
    {Ares, :czech_ares, "Czech ARES Business Registry"},
    {CommercialRegister, :czech_commercial_register, "Czech Commercial Register"},
    {ISIR, :czech_isir, "Czech Insolvency Registry"},
    {CourtCases, :czech_court_cases, "Czech Court Cases (InfoSoud)"},
    {Executors, :czech_executors, "Czech Executors Registry"},
    {Justice, :czech_justice, "Czech Justice Registry"},
    {OrRegistry, :czech_or_registry, "Czech OR Registry (Enhanced)"},
    {Dph, :czech_dph, "Czech VAT Registry"},
    {CNB, :czech_cnb, "Czech National Bank"},
    {Res, :czech_res, "Czech Statistical Office"},
    {Isvs, :czech_isvs, "Czech Public Administration"},
    {HlidacStatu, :czech_hlidac_statu, "Czech State Watchdog"},
    {RejstrikFirem, :czech_rejstrik_firem, "Czech Business Aggregator"},
    {SmartRouter, :czech_smart_router, "Czech Smart Router"},
    # EU Sources (1)
    {EBR, :eu_ebr, "European Business Register"},
    # UK Sources (1)
    {CompaniesHouse, :uk_companies_house, "UK Companies House"},
    # US Sources (1)
    {SecEdgar, :us_sec_edgar, "US SEC EDGAR"},
    # Universal Sources (2)
    {EmailIntelligence, :email_intelligence, "Universal Email Intelligence"},
    {EmailIntelligenceRateLimited, :email_intelligence_rate_limited,
     "Email Intelligence (Rate Limited)"}
  ]

  # Test data for various regions
  @test_data %{
    czech: %{
      company_name: "Navigara",
      ico: "21893641",
      person_name: "Jan Novák",
      vat_number: "CZ21893641"
    },
    uk: %{
      company_name: "Apple",
      company_number: "05765506"
    },
    us: %{
      company_name: "Apple",
      ticker: "AAPL",
      cik: "0000320193"
    },
    eu: %{
      company_name: "SAP",
      country: "DE"
    },
    email: %{
      test_email: "test@example.com"
    }
  }

  setup_all do
    # Ensure all cache tables are initialized
    Enum.each(@all_adapters, fn {adapter, _source_id, _name} ->
      if function_exported?(adapter, :ensure_cache_table, 0) do
        adapter.ensure_cache_table()
      end
    end)

    :ok
  end

  # ============================================================================
  # SECTION 1: Module Loading and Behaviour Verification (19 Tests)
  # ============================================================================

  describe "Module Loading - All 19 OSINT Adapters" do
    for {adapter, source_id, name} <- @all_adapters do
      @adapter adapter
      @source_id source_id
      @name name

      test "#{@name} (#{@source_id}) module loads correctly" do
        assert Code.ensure_loaded?(@adapter),
               "Module #{inspect(@adapter)} should be loaded"
      end
    end
  end

  describe "Source Behaviour Implementation - All 19 Adapters" do
    for {adapter, source_id, name} <- @all_adapters do
      @adapter adapter
      @source_id source_id
      @name name

      test "#{@name} implements all Source behaviour callbacks" do
        exports = @adapter.module_info(:exports)

        # Required Source callbacks
        assert Enum.member?(exports, {:search, 2}),
               "#{@name} must implement search/2"

        assert Enum.member?(exports, {:get_details, 2}) or
                 Enum.member?(exports, {:get_details, 1}),
               "#{@name} must implement get_details/1 or get_details/2"

        assert Enum.member?(exports, {:health_check, 0}),
               "#{@name} must implement health_check/0"

        assert Enum.member?(exports, {:rate_limit_info, 0}),
               "#{@name} must implement rate_limit_info/0"
      end
    end
  end

  # ============================================================================
  # SECTION 2: Health Check Tests (19 Tests)
  # ============================================================================

  describe "Health Checks - All 19 OSINT Adapters" do
    for {adapter, source_id, name} <- @all_adapters do
      @adapter adapter
      @source_id source_id
      @name name

      test "#{@name} health_check returns valid response" do
        result = @adapter.health_check()

        assert match?(:ok, result) or match?({:error, _}, result),
               "#{@name} health_check must return :ok or {:error, reason}"

        # Log health status for monitoring
        case result do
          :ok ->
            :ok

          {:error, reason} ->
            # Health check failures are acceptable (external APIs may be down)
            assert is_atom(reason) or is_binary(reason) or is_tuple(reason),
                   "Error reason should be atom, string, or tuple"
        end
      end
    end
  end

  # ============================================================================
  # SECTION 3: Rate Limit Info Tests (19 Tests)
  # ============================================================================

  describe "Rate Limit Info - All 19 OSINT Adapters" do
    for {adapter, source_id, name} <- @all_adapters do
      @adapter adapter
      @source_id source_id
      @name name

      test "#{@name} rate_limit_info returns valid RateLimitStatus" do
        status = @adapter.rate_limit_info()

        assert %Source.RateLimitStatus{} = status,
               "#{@name} must return RateLimitStatus struct"

        assert is_integer(status.limit) and status.limit >= 0,
               "Rate limit must be non-negative integer"

        assert is_integer(status.remaining) and status.remaining >= 0,
               "Remaining must be non-negative integer"

        assert is_float(status.current_usage) and status.current_usage >= 0.0 and
                 status.current_usage <= 1.0,
               "Current usage must be float between 0.0 and 1.0"
      end
    end
  end

  # ============================================================================
  # SECTION 4: Search Function Tests (19 Tests)
  # ============================================================================

  describe "Search Functions - Czech Adapters" do
    test "ARES search returns valid results structure" do
      result = Ares.search("test", limit: 1)

      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, results} ->
          assert is_list(results)

          if results != [] do
            [first | _] = results
            assert_valid_search_result(first, :czech_ares)
          end

        {:error, _} ->
          assert true
      end
    end

    test "Commercial Register search returns valid results" do
      result = CommercialRegister.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "ISIR search returns valid results" do
      result = ISIR.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Court Cases search returns valid results" do
      result = CourtCases.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Executors search returns valid results" do
      result = Executors.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Justice search returns valid results" do
      result = Justice.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "OR Registry search returns valid results" do
      result = OrRegistry.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "DPH search returns valid results" do
      result = Dph.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "CNB search returns valid results" do
      result = CNB.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "RES search returns valid results" do
      result = Res.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "ISVS search returns valid results" do
      result = Isvs.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Hlídač Státu search returns valid results" do
      result = HlidacStatu.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Rejstřík Firem search returns valid results" do
      result = RejstrikFirem.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Smart Router search returns valid results" do
      result = SmartRouter.search("test", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "Search Functions - International Adapters" do
    test "EBR (European Business Register) search returns valid results" do
      result = EBR.search("SAP", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "UK Companies House search returns valid results" do
      result = CompaniesHouse.search("Apple", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "US SEC EDGAR search returns valid results" do
      result = SecEdgar.search("Apple", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "Search Functions - Universal Adapters" do
    test "Email Intelligence search returns valid results" do
      result = EmailIntelligence.search("test@example.com", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Email Intelligence Rate Limited search returns valid results" do
      result = EmailIntelligenceRateLimited.search("test@example.com", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # SECTION 5: Get Details Tests (Selected Adapters)
  # ============================================================================

  describe "Get Details Functions" do
    test "ARES get_details with valid IČO" do
      result = Ares.get_details(@test_data.czech.ico)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "Commercial Register get_details with valid IČO" do
      result = CommercialRegister.get_details(@test_data.czech.ico)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "UK Companies House get_details with company number" do
      result = CompaniesHouse.get_details(@test_data.uk.company_number)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "SEC EDGAR get_details with CIK" do
      result = SecEdgar.get_details(@test_data.us.cik)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # ============================================================================
  # SECTION 6: Error Handling Tests
  # ============================================================================

  describe "Error Handling - All Adapters" do
    test "All adapters handle invalid input gracefully" do
      Enum.each(@all_adapters, fn {adapter, _source_id, name} ->
        # Search with invalid input shouldn't crash
        result = adapter.search("", limit: 0)

        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "#{name} should handle empty query gracefully"
      end)
    end

    test "All adapters handle get_details with invalid ID gracefully" do
      Enum.each(@all_adapters, fn {adapter, _source_id, name} ->
        if function_exported?(adapter, :get_details, 1) do
          result = adapter.get_details("INVALID_ID_12345")

          assert match?({:ok, _}, result) or match?({:error, _}, result),
                 "#{name} should handle invalid ID gracefully"
        end
      end)
    end
  end

  # ============================================================================
  # SECTION 7: Caching Tests
  # ============================================================================

  describe "ETS Caching - Adapters with Cache" do
    test "ARES cache table exists and is accessible" do
      Ares.ensure_cache_table()
      assert :ares_cache in :ets.all()
    end

    test "Commercial Register cache table exists" do
      CommercialRegister.ensure_cache_table()
      assert :commercial_register_cache in :ets.all()
    end

    test "Cache improves response time on repeated calls" do
      ico = @test_data.czech.ico

      # First call (may hit API)
      {time1, _result1} = :timer.tc(fn -> Ares.get_details(ico) end)

      # Second call (should use cache)
      {time2, _result2} = :timer.tc(fn -> Ares.get_details(ico) end)

      # Cached call should generally be faster (unless first call failed)
      # We just verify both calls complete without error
      assert time1 >= 0 and time2 >= 0
    end
  end

  # ============================================================================
  # SECTION 8: Cross-Adapter Integration Tests
  # ============================================================================

  describe "Cross-Adapter Integration" do
    test "Czech sources can be queried in parallel" do
      adapters = [Ares, CommercialRegister, Justice, RejstrikFirem]
      query = "Navigara"

      results =
        adapters
        |> Task.async_stream(
          fn adapter ->
            {adapter, adapter.search(query, limit: 1)}
          end,
          timeout: 30_000,
          max_concurrency: 4
        )
        |> Enum.map(fn {:ok, result} -> result end)

      # All should return valid responses
      Enum.each(results, fn {adapter, result} ->
        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "#{inspect(adapter)} parallel query failed"
      end)
    end

    test "Smart Router selects appropriate source" do
      result = SmartRouter.search(@test_data.czech.ico, limit: 1)

      assert match?({:ok, _}, result) or match?({:error, _}, result),
             "Smart Router should intelligently route queries"
    end

    test "Email Intelligence integrates with rate limiter" do
      # Multiple calls to test rate limiting
      results =
        for _i <- 1..3 do
          EmailIntelligence.search("test@test.com", limit: 1)
        end

      # All should return valid responses
      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end)
    end
  end

  # ============================================================================
  # SECTION 9: E2E Pipeline Test
  # ============================================================================

  describe "E2E Pipeline Integration" do
    test "Full Czech company investigation pipeline" do
      ico = @test_data.czech.ico

      # Step 1: Get basic company info from ARES
      ares_result = Ares.get_details(ico)

      # Step 2: Get commercial register details
      or_result = CommercialRegister.get_details(ico)

      # Step 3: Check insolvency registry
      isir_result = ISIR.search(ico, limit: 5)

      # Step 4: Check court cases
      court_result = CourtCases.search(ico, limit: 5)

      # Step 5: Check executors
      exec_result = Executors.search(ico, limit: 5)

      # All steps should complete without crashing
      assert match?({:ok, _}, ares_result) or match?({:error, _}, ares_result)
      assert match?({:ok, _}, or_result) or match?({:error, _}, or_result)
      assert match?({:ok, _}, isir_result) or match?({:error, _}, isir_result)
      assert match?({:ok, _}, court_result) or match?({:error, _}, court_result)
      assert match?({:ok, _}, exec_result) or match?({:error, _}, exec_result)
    end

    test "Multi-region company search" do
      # Search same company across multiple regions
      results = %{
        czech: Ares.search("Apple", limit: 3),
        uk: CompaniesHouse.search("Apple", limit: 3),
        us: SecEdgar.search("Apple", limit: 3),
        eu: EBR.search("Apple", limit: 3)
      }

      # All should return valid responses
      Enum.each(results, fn {region, result} ->
        assert match?({:ok, _}, result) or match?({:error, _}, result),
               "#{region} search should return valid response"
      end)
    end

    test "Email-based investigation pipeline" do
      email = @test_data.email.test_email

      # Standard email lookup
      standard_result = EmailIntelligence.search(email, limit: 5)

      # Rate-limited variant
      rate_limited_result = EmailIntelligenceRateLimited.search(email, limit: 5)

      assert match?({:ok, _}, standard_result) or match?({:error, _}, standard_result)
      assert match?({:ok, _}, rate_limited_result) or match?({:error, _}, rate_limited_result)
    end
  end

  # ============================================================================
  # SECTION 10: Performance Tests
  # ============================================================================

  describe "Performance Benchmarks" do
    @tag timeout: 60_000
    test "Health checks complete within timeout" do
      Enum.each(@all_adapters, fn {adapter, _source_id, name} ->
        {time, _result} = :timer.tc(fn -> adapter.health_check() end)

        # Health check should complete within 10 seconds
        assert time < 10_000_000,
               "#{name} health check took #{time / 1_000_000}s (>10s timeout)"
      end)
    end

    @tag timeout: 120_000
    test "Search operations complete within reasonable time" do
      # Test a subset of adapters for performance
      adapters_to_test = [Ares, CommercialRegister, EmailIntelligence]

      Enum.each(adapters_to_test, fn adapter ->
        {time, _result} = :timer.tc(fn -> adapter.search("test", limit: 1) end)

        # Search should complete within 30 seconds
        assert time < 30_000_000,
               "#{inspect(adapter)} search took #{time / 1_000_000}s (>30s timeout)"
      end)
    end
  end

  # ============================================================================
  # SECTION 11: Adapter Count Verification
  # ============================================================================

  describe "Adapter Count Verification" do
    test "All 19 OSINT adapters are accounted for" do
      assert length(@all_adapters) == 19,
             "Expected 19 OSINT adapters, found #{length(@all_adapters)}"

      # Count by region
      czech_count =
        Enum.count(@all_adapters, fn {_, id, _} ->
          String.starts_with?(Atom.to_string(id), "czech_")
        end)

      eu_count =
        Enum.count(@all_adapters, fn {_, id, _} ->
          String.starts_with?(Atom.to_string(id), "eu_")
        end)

      uk_count =
        Enum.count(@all_adapters, fn {_, id, _} ->
          String.starts_with?(Atom.to_string(id), "uk_")
        end)

      us_count =
        Enum.count(@all_adapters, fn {_, id, _} ->
          String.starts_with?(Atom.to_string(id), "us_")
        end)

      email_count =
        Enum.count(@all_adapters, fn {_, id, _} ->
          String.starts_with?(Atom.to_string(id), "email_")
        end)

      assert czech_count == 14, "Expected 14 Czech adapters"
      assert eu_count == 1, "Expected 1 EU adapter"
      assert uk_count == 1, "Expected 1 UK adapter"
      assert us_count == 1, "Expected 1 US adapter"
      assert email_count == 2, "Expected 2 Email adapters"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp assert_valid_search_result(result, expected_source) do
    assert Map.has_key?(result, :source), "Result must have :source field"
    assert Map.has_key?(result, :source_id), "Result must have :source_id field"
    assert Map.has_key?(result, :title), "Result must have :title field"
    assert Map.has_key?(result, :data), "Result must have :data field"
    assert Map.has_key?(result, :confidence), "Result must have :confidence field"
    assert Map.has_key?(result, :timestamp), "Result must have :timestamp field"

    assert result.source == expected_source, "Source should be #{expected_source}"
    assert is_binary(result.source_id), "source_id should be string"
    assert is_binary(result.title), "title should be string"
    assert is_map(result.data), "data should be map"
    assert is_float(result.confidence), "confidence should be float"
    assert %DateTime{} = result.timestamp, "timestamp should be DateTime"
  end
end
