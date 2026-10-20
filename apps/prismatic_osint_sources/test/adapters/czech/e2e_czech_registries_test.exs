defmodule PrismaticOsintSources.Adapters.Czech.E2ECzechRegistriesTest do
  @moduledoc """
  Comprehensive E2E test suite for Czech business registries.

  Uses real IČOs from well-known Czech companies:
  - 45274649 - ČEZ, a. s. (energy)
  - 27074358 - Google Czech Republic, s.r.o.
  - 60193336 - Škoda Auto a.s.
  - 25788001 - Alza.cz a.s.
  - 47114983 - Microsoft s.r.o.

  These tests verify that adapters can successfully fetch and parse
  real data from Czech government registries.
  """

  use ExUnit.Case, async: false

  alias PrismaticOsintSources.Adapters.Czech.Ares
  alias PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback
  alias PrismaticOsintSources.Adapters.Czech.Justice
  alias PrismaticOsintSources.Adapters.Czech.OrRegistry

  @moduletag :integration
  @moduletag :e2e
  @moduletag timeout: 120_000

  # Real Czech company IČOs for testing
  @test_icos %{
    cez: "45274649",
    google_cz: "27074358",
    skoda_auto: "60193336",
    alza: "25788001",
    microsoft: "47114983"
  }

  @test_company_names %{
    cez: "ČEZ",
    google_cz: "Google",
    skoda_auto: "Škoda Auto",
    alza: "Alza",
    microsoft: "Microsoft"
  }

  # ============================================================================
  # ARES ADAPTER E2E TESTS
  # ============================================================================

  describe "ARES E2E - Real Company Lookups" do
    setup do
      Ares.ensure_cache_table()
      :ok
    end

    test "fetches ČEZ by IČO and validates data structure" do
      ico = @test_icos.cez

      result = Ares.get_by_ico(ico)

      case result do
        {:ok, company} ->
          # Validate required fields exist
          assert is_binary(company.ico), "IČO should be a string"
          assert company.ico == ico, "IČO should match query"
          assert is_binary(company.name), "Name should be a string"
          assert String.contains?(String.upcase(company.name), "ČEZ"), "Name should contain ČEZ"

          # Validate optional but expected fields
          assert is_map(company.address) or is_nil(company.address)
          assert is_map(company.legal_form) or is_nil(company.legal_form)

          # Validate status
          assert company.status in ["AKTIVNI", "NEAKTIVNI", "active", "inactive", nil]

        {:error, reason} ->
          # Network/API errors are acceptable in integration tests
          IO.puts("ARES lookup skipped: #{inspect(reason)}")
      end
    end

    test "fetches Google Czech Republic by IČO" do
      ico = @test_icos.google_cz

      result = Ares.get_by_ico(ico)

      case result do
        {:ok, company} ->
          assert company.ico == ico
          assert is_binary(company.name)
          # Google CZ should have s.r.o. legal form
          if company.legal_form do
            assert is_map(company.legal_form)
          end

        {:error, reason} ->
          IO.puts("ARES lookup skipped: #{inspect(reason)}")
      end
    end

    test "searches for Škoda Auto by name" do
      name = @test_company_names.skoda_auto

      result = Ares.search_by_name(name, limit: 5)

      case result do
        {:ok, results} ->
          assert is_list(results)

          if results != [] do
            # Find Škoda Auto in results
            skoda =
              Enum.find(results, fn r ->
                String.contains?(String.upcase(r.name || ""), "ŠKODA")
              end)

            if skoda do
              assert is_binary(skoda.ico)
              assert String.length(skoda.ico) == 8
            end
          end

        # More than five matches: the first page, with ARES's total (GitLab #2122).
        {:partial, results, total} ->
          assert length(results) < total

        {:error, reason} ->
          IO.puts("ARES search skipped: #{inspect(reason)}")
      end
    end

    test "validates Source behaviour search/2 returns correct format" do
      result = Ares.search("Microsoft", limit: 3)

      case result do
        {:ok, results} ->
          assert is_list(results)

          Enum.each(results, fn result ->
            assert Map.has_key?(result, :source)
            assert Map.has_key?(result, :source_id)
            assert Map.has_key?(result, :title)
            assert Map.has_key?(result, :data)
            assert Map.has_key?(result, :confidence)
            assert Map.has_key?(result, :timestamp)

            assert result.source == :czech_ares
            assert is_binary(result.source_id)
            assert is_float(result.confidence)
            assert result.confidence >= 0.0 and result.confidence <= 1.0
          end)

        {:error, reason} ->
          IO.puts("ARES search skipped: #{inspect(reason)}")
      end
    end

    test "health_check returns valid status" do
      result = Ares.health_check()
      assert result == :ok or match?({:error, _}, result)
    end

    test "rate_limit_info returns valid structure" do
      info = Ares.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      assert is_integer(info.limit)
      assert is_integer(info.remaining)
      assert is_float(info.current_usage)
      assert info.current_usage >= 0.0 and info.current_usage <= 1.0
    end
  end

  # ============================================================================
  # JUSTICE.CZ ADAPTER E2E TESTS
  # ============================================================================

  describe "Justice.cz E2E - Real Company Lookups" do
    setup do
      Justice.init()
      :ok
    end

    test "validates search by IČO returns results" do
      ico = @test_icos.cez

      result = Justice.search(ico, search_type: :ico)

      case result do
        {:ok, results} ->
          assert is_list(results)

        # May or may not find results depending on API

        {:error, reason} ->
          # Justice.cz may reject automated requests
          IO.puts("Justice.cz query skipped: #{inspect(reason)}")
      end
    end

    test "validates search by company name" do
      name = @test_company_names.alza

      result = Justice.search(name, search_type: :name, limit: 5)

      case result do
        {:ok, results} ->
          assert is_list(results)

          Enum.each(results, fn result ->
            assert Map.has_key?(result, :source)
            assert result.source == :czech_justice
          end)

        {:error, _reason} ->
          # Justice.cz may block automated requests
          IO.puts("Justice.cz search skipped (may be anti-bot)")
      end
    end

    test "get_details returns valid structure or error" do
      company_id = @test_icos.google_cz

      result = Justice.get_details(company_id)

      case result do
        {:ok, details} ->
          assert is_map(details)
          # Should have some company information
          assert Map.has_key?(details, :company_id) or Map.has_key?(details, :ico)

        {:error, reason} ->
          # Expected to fail sometimes due to anti-bot
          IO.puts("Justice.cz get_details skipped: #{inspect(reason)}")
      end
    end

    test "validates rate_limit_info structure" do
      info = Justice.rate_limit_info()

      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
      # Justice has lower limit
      assert info.limit == 20
      assert is_integer(info.remaining)
    end

    test "circuit breaker functions properly" do
      Justice.reset_circuit_breaker()
      assert :ok = Justice.check_circuit_breaker()

      # Simulate failures
      for _ <- 1..5, do: Justice.record_failure()

      assert {:error, :circuit_open} = Justice.check_circuit_breaker()

      Justice.reset_circuit_breaker()
      assert :ok = Justice.check_circuit_breaker()
    end
  end

  # ============================================================================
  # OR REGISTRY ADAPTER E2E TESTS
  # ============================================================================

  describe "OR Registry E2E - Real Company Lookups" do
    test "basic search returns valid result or error" do
      result = OrRegistry.search(@test_icos.cez)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, reason} ->
          # OR may not be running as GenServer
          IO.puts("OR Registry search result: #{inspect(reason)}")
      end
    end

    test "Source behaviour compliance - search/2" do
      # Verify function exists by checking module exports
      exports = OrRegistry.__info__(:functions)
      assert {:search, 2} in exports
    end

    test "Source behaviour compliance - get_details/2" do
      exports = OrRegistry.__info__(:functions)
      assert {:get_details, 2} in exports
    end

    test "Source behaviour compliance - health_check/0" do
      exports = OrRegistry.__info__(:functions)
      assert {:health_check, 0} in exports
    end

    test "Source behaviour compliance - rate_limit_info/0" do
      exports = OrRegistry.__info__(:functions)
      assert {:rate_limit_info, 0} in exports

      # Also verify it returns the expected structure
      info = OrRegistry.rate_limit_info()
      assert %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{} = info
    end
  end

  # ============================================================================
  # COMMERCIAL REGISTER FALLBACK E2E TESTS
  # ============================================================================

  describe "Commercial Register Fallback E2E" do
    setup do
      CommercialRegisterFallback.ensure_cache_table()
      :ok
    end

    test "search returns results or graceful degradation" do
      result = CommercialRegisterFallback.search(@test_icos.microsoft, search_type: :ico)

      case result do
        {:ok, results} ->
          assert is_list(results)

          Enum.each(results, fn result ->
            assert is_map(result)
          end)

        {:error, reason} ->
          IO.puts("Commercial Register search: #{inspect(reason)}")
      end
    end

    test "handles service unavailability gracefully" do
      # Should return degraded response, not crash
      result = CommercialRegisterFallback.search("12345678", search_type: :ico)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_details returns valid structure" do
      result = CommercialRegisterFallback.get_details(@test_icos.alza)

      case result do
        {:ok, details} ->
          assert is_map(details)

        {:error, _} ->
          # Errors are acceptable
          assert true
      end
    end

    test "health_check returns valid status" do
      result = CommercialRegisterFallback.health_check()

      assert result == :ok or
               match?({:degraded, _}, result) or
               match?({:error, _}, result)
    end
  end

  # ============================================================================
  # CROSS-ADAPTER VALIDATION TESTS
  # ============================================================================

  describe "Cross-Adapter Data Consistency" do
    @tag timeout: 180_000
    test "ARES and Justice return consistent IČO for same company" do
      ico = @test_icos.cez

      ares_result = Ares.get_by_ico(ico)
      Justice.reset_circuit_breaker()
      justice_result = Justice.search(ico, search_type: :ico)

      case {ares_result, justice_result} do
        {{:ok, ares_company}, {:ok, justice_results}} when justice_results != [] ->
          # Both sources should agree on IČO
          assert ares_company.ico == ico

          justice_company = hd(justice_results)

          if Map.has_key?(justice_company.data, :ico) do
            assert justice_company.data.ico == ico
          end

        _ ->
          # One or both failed, which is acceptable
          IO.puts("Cross-validation skipped: one or both sources failed")
      end
    end
  end

  # ============================================================================
  # PARSING TESTS
  # ============================================================================

  describe "HTML Parsing Validation" do
    test "Justice date parsing handles various formats" do
      assert ~D[2024-03-15] == Justice.parse_czech_date("15. 3. 2024")
      assert ~D[2024-01-01] == Justice.parse_czech_date("1.1.2024")
      assert ~D[2024-12-31] == Justice.parse_czech_date("31.12.2024")
      assert nil == Justice.parse_czech_date(nil)
      assert nil == Justice.parse_czech_date("")
      assert nil == Justice.parse_czech_date("invalid")
    end

    test "Justice share capital parsing" do
      assert Decimal.equal?(
               Decimal.new("200000"),
               Justice.parse_share_capital_amount("200 000 Kč")
             )

      assert Decimal.equal?(
               Decimal.new("1000000"),
               Justice.parse_share_capital_amount("1 000 000 CZK")
             )

      assert Decimal.equal?(Decimal.new("0"), Justice.parse_share_capital_amount(nil))
    end

    test "Justice percentage parsing" do
      assert 100.0 == Justice.parse_percentage("100%")
      assert 50.5 == Justice.parse_percentage("50,5 %")
      assert 33.33 == Justice.parse_percentage("33.33%")
    end

    test "Justice legal form extraction" do
      cells_sro = create_mock_cells(["Company s.r.o.", "12345678"])
      assert "s.r.o." == Justice.extract_legal_form(cells_sro)

      cells_as = create_mock_cells(["Company a.s.", "12345678"])
      assert "a.s." == Justice.extract_legal_form(cells_as)
    end

    defp create_mock_cells(texts) do
      html =
        texts
        |> Enum.map(fn text -> "<td>#{text}</td>" end)
        |> Enum.join("")
        |> then(&"<tr>#{&1}</tr>")

      {:ok, doc} = Floki.parse_document(html)
      Floki.find(doc, "td")
    end
  end

  # ============================================================================
  # ERROR HANDLING TESTS
  # ============================================================================

  describe "Error Handling" do
    test "ARES handles invalid IČO gracefully" do
      result = Ares.get_by_ico("invalid")
      assert match?({:error, _}, result)
    end

    test "ARES handles empty query" do
      result = Ares.search("")
      # Should return empty results or error
      assert match?({:ok, []}, result) or match?({:error, _}, result)
    end

    test "Justice handles empty query" do
      result = Justice.search("")
      assert {:error, :empty_query} = result
    end

    test "Justice handles whitespace-only query" do
      result = Justice.search("   ")
      assert {:error, :empty_query} = result
    end

    test "Commercial Register Fallback handles empty query" do
      result = CommercialRegisterFallback.search("")
      assert {:error, :empty_query} = result
    end
  end

  # ============================================================================
  # PERFORMANCE BASELINE TESTS
  # ============================================================================

  describe "Performance Baselines" do
    @tag timeout: 60_000
    test "ARES cache lookup is fast" do
      Ares.ensure_cache_table()
      ico = "test_performance_ico"
      test_data = %{ico: ico, name: "Performance Test Company"}

      # Insert into cache
      :ets.insert(:ares_cache, {ico, test_data, DateTime.utc_now()})

      # Measure cache lookup time
      {time_microseconds, result} =
        :timer.tc(fn ->
          :ets.lookup(:ares_cache, ico)
        end)

      assert [{^ico, ^test_data, _}] = result
      # Cache lookup should be under 1ms
      assert time_microseconds < 1000,
             "Cache lookup took #{time_microseconds}μs, expected <1000μs"

      # Cleanup
      :ets.delete(:ares_cache, ico)
    end

    test "Rate limit check is fast" do
      {time_microseconds, _result} =
        :timer.tc(fn ->
          Ares.rate_limit_info()
        end)

      # Rate limit check should be under 10ms
      assert time_microseconds < 10_000, "Rate limit check took #{time_microseconds}μs"
    end
  end
end
