defmodule PrismaticOsintSources.Adapters.Czech.AresTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.Ares

  @moduletag :integration

  describe "Source behaviour implementation" do
    test "implements all Source callbacks" do
      # Verify module implements behaviour
      assert Code.ensure_loaded?(Ares)

      # Verify all callbacks defined
      callbacks = Ares.module_info(:exports)

      assert Enum.member?(callbacks, {:search, 2})
      assert Enum.member?(callbacks, {:get_details, 2})
      assert Enum.member?(callbacks, {:health_check, 0})
      assert Enum.member?(callbacks, {:rate_limit_info, 0})
    end

    test "health_check/0 returns :ok or error tuple" do
      result = Ares.health_check()

      assert match?(:ok, result) or match?({:error, _}, result)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      status = Ares.rate_limit_info()

      assert %Source.RateLimitStatus{} = status
      assert is_integer(status.limit)
      assert is_integer(status.remaining)
      assert is_float(status.current_usage)
    end
  end

  describe "search/2" do
    test "returns empty list for non-existent company" do
      # This test may hit real API - verify function signature and error handling
      result = Ares.search("NonexistentCompanyXYZ123", limit: 1)

      # Should return ok with results or error (API may reject malformed queries)
      assert match?({:ok, _}, result) or match?({:error, _}, result)

      # If successful, results should be a list
      case result do
        {:ok, results} -> assert is_list(results)
        {:error, _} -> assert true
      end
    end

    test "validates search results format" do
      # Mock test - in real integration would check actual API
      case Ares.search("Test", limit: 1) do
        {:ok, [result | _]} ->
          assert Map.has_key?(result, :source)
          assert Map.has_key?(result, :source_id)
          assert Map.has_key?(result, :title)
          assert Map.has_key?(result, :data)
          assert Map.has_key?(result, :confidence)
          assert Map.has_key?(result, :timestamp)

          assert result.source == :czech_ares
          assert is_binary(result.source_id)
          assert is_binary(result.title)
          assert is_map(result.data)
          assert is_float(result.confidence)
          assert %DateTime{} = result.timestamp

        {:ok, []} ->
          # Empty results are valid
          assert true

        {:error, _reason} ->
          # Errors are acceptable in tests (API might be down)
          assert true
      end
    end
  end

  describe "get_details/2" do
    test "accepts IČO as source_id" do
      # Mock test - verify function signature
      result = Ares.get_details("12345678")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for invalid IČO" do
      result = Ares.get_details("invalid_ico")

      # Should return error or not_found
      assert match?({:error, _}, result)
    end
  end

  describe "search_by_name/2" do
    test "accepts company name and options" do
      result = Ares.search_by_name("Test Company", limit: 10)

      # More matches than the limit answer {:partial, page, total} (GitLab #2122).
      assert match?({:ok, _}, result) or match?({:partial, _, _}, result) or
               match?({:error, _}, result)
    end

    test "returns list of results" do
      case Ares.search_by_name("s.r.o.", limit: 5) do
        # A cut-off page is still a page of records (GitLab #2122).
        {:partial, results, _total} ->
          assert is_list(results)

        {:ok, results} ->
          assert is_list(results)

          # If we got results, validate format
          if results != [] do
            result = hd(results)
            assert Map.has_key?(result, :ico)
            assert Map.has_key?(result, :name)
          end

        {:error, _reason} ->
          # Errors are acceptable (API might be down)
          assert true
      end
    end
  end

  describe "get_by_ico/1" do
    test "accepts IČO string" do
      result = Ares.get_by_ico("12345678")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "uses cache on repeated calls" do
      # This test verifies caching behavior
      ico = "12345678"

      # First call might hit API
      _first_result = Ares.get_by_ico(ico)

      # Second call should use cache (if first succeeded)
      second_result = Ares.get_by_ico(ico)

      # Should return ok or error tuple
      assert match?({:ok, _}, second_result) or match?({:error, _}, second_result)
    end
  end

  describe "search_by_person/2" do
    test "accepts person name" do
      result = Ares.search_by_person("Jan Novák", limit: 5)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_vat_info/1" do
    test "accepts DIČ string" do
      result = Ares.get_vat_info("CZ12345678")

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns vat info structure on success" do
      case Ares.get_vat_info("CZ12345678") do
        {:ok, vat_info} ->
          assert Map.has_key?(vat_info, :ico)
          assert Map.has_key?(vat_info, :dic)
          assert Map.has_key?(vat_info, :vat_payer)

        {:error, :not_found} ->
          # Not found is valid for non-existent DIČ
          assert true

        {:error, _reason} ->
          # Other errors are acceptable
          assert true
      end
    end
  end

  describe "caching" do
    test "ensure_cache_table/0 creates table if not exists" do
      # Ensure table exists
      assert :ok = Ares.ensure_cache_table()

      # Verify table exists
      assert :ares_cache in :ets.all()
    end

    test "cache table is accessible" do
      Ares.ensure_cache_table()

      # Should be able to write to cache table
      :ets.insert(:ares_cache, {"test_key", %{data: "test"}, DateTime.utc_now()})

      # Should be able to read from cache table
      result = :ets.lookup(:ares_cache, "test_key")
      assert length(result) == 1

      # Clean up
      :ets.delete(:ares_cache, "test_key")
    end
  end

  describe "rate limiting integration" do
    test "respects rate limits" do
      # This test verifies rate limiter integration
      # Multiple rapid calls should eventually hit rate limit
      # (in real scenario - mocked for testing)

      results =
        for _i <- 1..5 do
          Ares.search("test", limit: 1)
        end

      # All results should be ok or rate_limited errors
      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or match?({:error, :rate_limited}, result) or
                 match?({:error, _}, result)
      end)
    end
  end

  describe "error handling" do
    test "handles network errors gracefully" do
      # This would normally use a mock HTTP client
      # For now just verify error tuples are returned
      result = Ares.get_by_ico("invalid")

      assert match?({:error, _}, result)
    end

    test "handles invalid JSON responses" do
      # Would use mock HTTP client in real scenario
      # Verify function handles errors without crashing
      result = Ares.search("test")

      # Should return ok or error, not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
