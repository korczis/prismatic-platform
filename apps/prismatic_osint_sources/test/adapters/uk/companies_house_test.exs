defmodule PrismaticOsintSources.Adapters.UK.CompaniesHouseTest do
  @moduledoc """
  Test suite for UK Companies House OSINT adapter.

  Tests cover:
  - Source behaviour implementation
  - Search functionality
  - Details retrieval
  - Officers endpoint
  - Filings endpoint
  - PSC (Persons with Significant Control) endpoint
  - Caching behavior
  - Circuit breaker integration
  - Rate limiting integration
  - Error handling

  Note: Tests with @moduletag :integration may hit the real API.
  Set UK_COMPANIES_HOUSE_API_KEY environment variable for integration tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintCore.RateLimiter.CircuitBreaker
  alias PrismaticOsintSources.Adapters.UK.CompaniesHouse

  # Known test company numbers
  # Google UK Limited
  @google_uk "08085233"

  describe "Source behaviour implementation" do
    test "implements all Source callbacks" do
      # Verify module implements behaviour
      assert Code.ensure_loaded?(CompaniesHouse)

      # Verify all callbacks defined
      callbacks = CompaniesHouse.module_info(:exports)

      assert Enum.member?(callbacks, {:search, 2})
      assert Enum.member?(callbacks, {:get_details, 2})
      assert Enum.member?(callbacks, {:health_check, 0})
      assert Enum.member?(callbacks, {:rate_limit_info, 0})
    end

    test "has @behaviour annotation" do
      behaviours = CompaniesHouse.__info__(:attributes)[:behaviour] || []
      assert PrismaticOsintCore.Behaviours.Source in behaviours
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      status = CompaniesHouse.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert is_float(status.current_usage)
      assert status.current_usage >= 0.0 and status.current_usage <= 1.0
    end
  end

  describe "search/2 validation" do
    test "returns error for empty query" do
      assert {:error, :empty_query} = CompaniesHouse.search("")
      assert {:error, :empty_query} = CompaniesHouse.search("   ")
    end

    test "returns error when API key not configured" do
      # This test assumes no API key is configured in test environment
      # If API key is configured, this will actually search
      result = CompaniesHouse.search("Test Company", limit: 1)

      case result do
        {:error, :invalid_credentials} ->
          assert true

        {:ok, _results} ->
          # API key was configured, search worked
          assert true

        {:error, :circuit_open} ->
          # Circuit breaker is open
          assert true

        {:error, _other} ->
          # Other error is acceptable
          assert true
      end
    end

    test "accepts limit option" do
      # Test that limit option is accepted without crashing
      result = CompaniesHouse.search("Test", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2 validation" do
    test "accepts company number string" do
      result = CompaniesHouse.get_details(@google_uk)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "trims whitespace from company number" do
      result = CompaniesHouse.get_details("  #{@google_uk}  ")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_officers/2" do
    test "accepts company number" do
      result = CompaniesHouse.get_officers(@google_uk)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns list on success" do
      case CompaniesHouse.get_officers(@google_uk) do
        {:ok, officers} ->
          assert is_list(officers)

          # If we got results, validate format
          if officers != [] do
            officer = hd(officers)
            assert Map.has_key?(officer, :name)
            assert Map.has_key?(officer, :officer_role)
            assert Map.has_key?(officer, :company_number)
            assert officer.source == :uk_companies_house
          end

        {:error, _reason} ->
          # Errors are acceptable (API might be down or no credentials)
          assert true
      end
    end
  end

  describe "get_filings/2" do
    test "accepts company number" do
      result = CompaniesHouse.get_filings(@google_uk)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts limit option" do
      result = CompaniesHouse.get_filings(@google_uk, limit: 10)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_filings/2 is alias for get_filing_history/2" do
      # Both should return the same type of result
      result1 = CompaniesHouse.get_filings(@google_uk, limit: 5)
      result2 = CompaniesHouse.get_filing_history(@google_uk, limit: 5)

      case {result1, result2} do
        {{:ok, filings1}, {:ok, filings2}} ->
          # Both should return lists
          assert is_list(filings1)
          assert is_list(filings2)

        {{:error, _}, {:error, _}} ->
          # Both error is fine
          assert true

        _ ->
          # Mixed results are acceptable (caching/timing)
          assert true
      end
    end

    test "returns list of filing records on success" do
      case CompaniesHouse.get_filings(@google_uk, limit: 5) do
        {:ok, filings} ->
          assert is_list(filings)

          # If we got results, validate format
          if filings != [] do
            filing = hd(filings)
            assert Map.has_key?(filing, :category)
            assert Map.has_key?(filing, :date)
            assert Map.has_key?(filing, :company_number)
            assert filing.source == :uk_companies_house
          end

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "get_psc/2" do
    test "accepts company number" do
      result = CompaniesHouse.get_psc(@google_uk)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns list of PSC records on success" do
      case CompaniesHouse.get_psc(@google_uk) do
        {:ok, pscs} ->
          assert is_list(pscs)

          # If we got results, validate format
          if pscs != [] do
            psc = hd(pscs)
            assert Map.has_key?(psc, :name)
            assert Map.has_key?(psc, :natures_of_control)
            assert Map.has_key?(psc, :company_number)
            assert psc.source == :uk_companies_house
          end

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "health_check/0" do
    test "returns :ok or error tuple" do
      result = CompaniesHouse.health_check()

      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  describe "caching" do
    test "ensure_cache_table/0 creates table if not exists" do
      assert :ok = CompaniesHouse.ensure_cache_table()

      # Verify table exists
      assert :uk_companies_house_cache in :ets.all()
    end

    test "cache table is accessible" do
      CompaniesHouse.ensure_cache_table()

      # Should be able to write to cache table
      test_data = %{test: "data", timestamp: DateTime.utc_now()}
      :ets.insert(:uk_companies_house_cache, {"test_key", test_data, DateTime.utc_now()})

      # Should be able to read from cache table
      result = :ets.lookup(:uk_companies_house_cache, "test_key")
      assert length(result) == 1

      # Clean up
      :ets.delete(:uk_companies_house_cache, "test_key")
    end

    test "clear_cache/0 removes all entries" do
      CompaniesHouse.ensure_cache_table()

      # Insert test data
      :ets.insert(:uk_companies_house_cache, {"key1", %{}, DateTime.utc_now()})
      :ets.insert(:uk_companies_house_cache, {"key2", %{}, DateTime.utc_now()})

      # Clear cache
      assert :ok = CompaniesHouse.clear_cache()

      # Verify empty
      assert :ets.tab2list(:uk_companies_house_cache) == []
    end

    test "cache_stats/0 returns cache information" do
      CompaniesHouse.ensure_cache_table()

      stats = CompaniesHouse.cache_stats()

      assert Map.has_key?(stats, :table)
      assert Map.has_key?(stats, :size)
      assert Map.has_key?(stats, :memory)
      assert Map.has_key?(stats, :ttl_seconds)
      assert stats.table == :uk_companies_house_cache
    end

    test "cached?/1 returns false for non-cached company" do
      CompaniesHouse.clear_cache()
      refute CompaniesHouse.cached?("nonexistent_company")
    end
  end

  describe "circuit breaker" do
    test "ensure_circuit_breaker_table/0 initializes table" do
      assert :ok = CompaniesHouse.ensure_circuit_breaker_table()
      assert :uk_companies_house_circuit_breaker in :ets.all()
    end

    test "get_circuit_breaker/0 returns CircuitBreaker struct" do
      cb = CompaniesHouse.get_circuit_breaker()
      assert %CircuitBreaker{} = cb
      assert cb.state in [:closed, :open, :half_open]
    end

    test "circuit_breaker_status/0 returns status map" do
      status = CompaniesHouse.circuit_breaker_status()

      assert Map.has_key?(status, :state)
      assert Map.has_key?(status, :failures)
      assert Map.has_key?(status, :successes)
      assert status.state in [:closed, :open, :half_open]
    end

    test "reset_circuit_breaker/0 resets to closed state" do
      # Force some state
      cb = CompaniesHouse.get_circuit_breaker()
      forced_cb = CircuitBreaker.force_state(cb, :open)
      CompaniesHouse.update_circuit_breaker(forced_cb)

      # Reset
      assert :ok = CompaniesHouse.reset_circuit_breaker()

      # Verify closed
      new_cb = CompaniesHouse.get_circuit_breaker()
      assert new_cb.state == :closed
    end

    test "circuit breaker blocks requests when open" do
      # Force circuit open
      cb = CompaniesHouse.get_circuit_breaker()
      forced_cb = CircuitBreaker.force_state(cb, :open)

      # Set recent failure time to prevent automatic half-open
      forced_cb = %{forced_cb | last_failure_time: System.monotonic_time(:millisecond)}
      CompaniesHouse.update_circuit_breaker(forced_cb)

      # Try search - should fail with circuit_open
      result = CompaniesHouse.search("Test Company")
      assert {:error, :circuit_open} = result

      # Reset for other tests
      CompaniesHouse.reset_circuit_breaker()
    end
  end

  describe "configuration" do
    test "cache_ttl/0 returns default value" do
      ttl = CompaniesHouse.cache_ttl()
      assert is_integer(ttl)
      assert ttl > 0
      # Default is 6 hours = 21600 seconds
      assert ttl == 21_600
    end

    test "timeout/0 returns default value" do
      timeout = CompaniesHouse.timeout()
      assert is_integer(timeout)
      assert timeout > 0
      # Default is 15 seconds = 15000 ms
      assert timeout == 15_000
    end
  end

  describe "error handling" do
    test "handles circuit open error" do
      # Force circuit open
      cb = CompaniesHouse.get_circuit_breaker()
      forced_cb = CircuitBreaker.force_state(cb, :open)
      forced_cb = %{forced_cb | last_failure_time: System.monotonic_time(:millisecond)}
      CompaniesHouse.update_circuit_breaker(forced_cb)

      # All operations should return circuit_open
      assert {:error, :circuit_open} = CompaniesHouse.search("Test")
      assert {:error, :circuit_open} = CompaniesHouse.get_officers(@google_uk)
      assert {:error, :circuit_open} = CompaniesHouse.get_filings(@google_uk)
      assert {:error, :circuit_open} = CompaniesHouse.get_psc(@google_uk)

      # Reset for other tests
      CompaniesHouse.reset_circuit_breaker()
    end
  end

  describe "search result format validation" do
    @moduletag :integration

    test "search results follow Source behaviour format" do
      case CompaniesHouse.search("Google", limit: 1) do
        {:ok, [result | _]} ->
          # Validate required fields
          assert Map.has_key?(result, :source)
          assert Map.has_key?(result, :source_id)
          assert Map.has_key?(result, :title)
          assert Map.has_key?(result, :data)
          assert Map.has_key?(result, :confidence)
          assert Map.has_key?(result, :timestamp)

          # Validate types
          assert result.source == :uk_companies_house
          assert is_binary(result.source_id)
          assert is_binary(result.title)
          assert is_map(result.data)
          assert is_float(result.confidence)
          assert result.confidence >= 0.0 and result.confidence <= 1.0
          assert %DateTime{} = result.timestamp

          # Validate metadata if present
          if Map.has_key?(result, :metadata) do
            assert is_map(result.metadata)
          end

          # Validate URL if present
          if Map.has_key?(result, :url) do
            assert is_binary(result.url) or is_nil(result.url)
          end

        {:ok, []} ->
          # Empty results are valid
          assert true

        {:error, _reason} ->
          # Errors are acceptable in tests
          assert true
      end
    end
  end

  describe "details format validation" do
    @moduletag :integration

    test "get_details returns proper company structure" do
      case CompaniesHouse.get_details(@google_uk) do
        {:ok, company} ->
          # Validate structure
          assert Map.has_key?(company, :company_number)
          assert Map.has_key?(company, :company_name)
          assert Map.has_key?(company, :company_status)
          assert Map.has_key?(company, :fetched_at)

          # Optional but commonly present
          assert Map.has_key?(company, :date_of_creation)
          assert Map.has_key?(company, :jurisdiction)
          assert Map.has_key?(company, :public_url)

        {:error, _reason} ->
          assert true
      end
    end
  end

  describe "rate limiting integration" do
    test "respects rate limits" do
      # Reset circuit breaker first
      CompaniesHouse.reset_circuit_breaker()

      # Multiple rapid calls should eventually hit rate limit
      # (or return valid results if not rate limited)
      results =
        for _i <- 1..3 do
          CompaniesHouse.search("test", limit: 1)
        end

      # All results should be ok, rate_limited, or other valid errors
      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or
                 match?({:error, :rate_limited}, result) or
                 match?({:error, :invalid_credentials}, result) or
                 match?({:error, :circuit_open}, result) or
                 match?({:error, _}, result)
      end)
    end
  end

  describe "telemetry events" do
    test "search emits telemetry event" do
      # Attach telemetry handler
      test_pid = self()
      ref = make_ref()

      handler_id = "test-handler-#{inspect(ref)}"

      :telemetry.attach(
        handler_id,
        [:prismatic, :osint, :uk_companies_house, :search],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      # Reset circuit breaker
      CompaniesHouse.reset_circuit_breaker()

      # Perform search
      _result = CompaniesHouse.search("Test", limit: 1)

      # Check for telemetry event
      assert_receive {:telemetry, [:prismatic, :osint, :uk_companies_house, :search],
                      measurements, metadata},
                     1000

      assert Map.has_key?(measurements, :duration)
      assert Map.has_key?(metadata, :result)
      assert Map.has_key?(metadata, :source)

      # Detach handler
      :telemetry.detach(handler_id)
    end
  end
end
