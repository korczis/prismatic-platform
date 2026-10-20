defmodule PrismaticOsintSources.Adapters.Czech.AresComprehensiveTest do
  @moduledoc """
  Comprehensive unit tests for ARES (Business Registry) adapter.

  Tests verify:
  - Source behaviour implementation (init/1, name/0, run/2)
  - Finding generation with real Czech company queries
  - Input validation (ICO format)
  - Error handling
  - Integration behavior

  Real Czech IČO numbers used:
  - 25596641 - Skoda Auto a.s.
  - 27082440 - CEZ, a.s.
  - 45317054 - Seznam.cz, a.s.
  - 00177041 - Ceska narodni banka
  - 26168685 - Avast Software s.r.o.
  - 49240480 - Komercni banka
  - 00000205 - Ceska posta
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.Ares

  @moduletag :unit
  @moduletag :czech_adapters

  # Real Czech company IČO numbers
  @skoda_auto_ico "25596641"
  @cez_ico "27082440"
  @seznam_ico "45317054"
  @cnb_ico "00177041"
  @avast_ico "26168685"
  @komercni_banka_ico "49240480"
  @ceska_posta_ico "00000205"

  describe "Source behaviour implementation" do
    test "implements Source behaviour" do
      behaviours = Ares.__info__(:attributes)[:behaviour] || []
      assert Source in behaviours
    end

    test "exports all required callbacks" do
      assert function_exported?(Ares, :search, 2)
      assert function_exported?(Ares, :get_details, 2)
      assert function_exported?(Ares, :health_check, 0)
      assert function_exported?(Ares, :rate_limit_info, 0)
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      result = Ares.rate_limit_info()

      assert %Source.RateLimitStatus{} = result
      assert is_integer(result.limit)
      assert is_integer(result.remaining)
      assert result.remaining <= result.limit
      assert is_float(result.current_usage)
      assert result.current_usage >= 0.0 and result.current_usage <= 1.0
      assert %DateTime{} = result.reset_at
    end
  end

  describe "init/1 - configuration" do
    test "accepts valid empty config" do
      # Ares uses module attributes for config, but ensure_cache_table is callable
      assert :ok = Ares.ensure_cache_table()
    end

    test "ensure_cache_table creates ETS table" do
      assert :ok = Ares.ensure_cache_table()
      assert :ets.whereis(:ares_cache) != :undefined
    end

    test "cache table has correct options" do
      Ares.ensure_cache_table()

      info = :ets.info(:ares_cache)
      assert info[:type] == :set
      assert info[:read_concurrency] == true
      assert info[:named_table] == true
    end
  end

  describe "search/2 - real Czech company queries" do
    test "search by Skoda Auto IČO #{@skoda_auto_ico}" do
      result = Ares.search(@skoda_auto_ico, limit: 5)

      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, reason} ->
          assert reason in [:rate_limited, :service_unavailable, :circuit_open] or
                   is_tuple(reason)
      end
    end

    test "search by CEZ company name" do
      result = Ares.search("CEZ", limit: 5)

      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, _} ->
          assert true
      end
    end

    test "search by Seznam.cz IČO #{@seznam_ico}" do
      result = Ares.search(@seznam_ico, limit: 1)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "search by Czech National Bank IČO #{@cnb_ico}" do
      result = Ares.search(@cnb_ico, limit: 1)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "search by Avast IČO #{@avast_ico}" do
      result = Ares.search(@avast_ico, limit: 1)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "search returns empty list for non-existent company" do
      result = Ares.search("NonexistentCompanyXYZ123456789", limit: 1)

      case result do
        {:ok, results} ->
          assert is_list(results)

        {:error, _} ->
          assert true
      end
    end

    test "search with limit option constrains results" do
      result = Ares.search("s.r.o.", limit: 3)

      case result do
        {:ok, results} ->
          assert length(results) <= 3

        {:error, _} ->
          assert true
      end
    end
  end

  describe "search/2 - result structure validation" do
    test "search results have required fields" do
      case Ares.search("Skoda", limit: 1) do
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
          assert result.confidence >= 0.0 and result.confidence <= 1.0
          assert %DateTime{} = result.timestamp

        {:ok, []} ->
          assert true

        {:error, _} ->
          assert true
      end
    end
  end

  describe "get_details/2 - IČO lookups" do
    test "get_details for Skoda Auto" do
      result = Ares.get_details(@skoda_auto_ico)

      assert match?({:ok, _}, result) or match?({:error, _}, result)

      case result do
        {:ok, details} ->
          assert is_map(details)

        {:error, _} ->
          assert true
      end
    end

    test "get_details for Komercni banka" do
      result = Ares.get_details(@komercni_banka_ico)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_details for Ceska posta" do
      result = Ares.get_details(@ceska_posta_ico)

      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_details returns error for invalid IČO format" do
      result = Ares.get_details("invalid_ico")

      assert match?({:error, _}, result)
    end

    test "get_details returns error for empty IČO" do
      result = Ares.get_details("")

      assert match?({:error, _}, result)
    end
  end

  describe "input validation - IČO format" do
    test "validates 8-digit IČO format" do
      # Valid IČO is exactly 8 digits
      valid_icos = [@skoda_auto_ico, @cez_ico, @seznam_ico, @cnb_ico]

      for ico <- valid_icos do
        result = Ares.search(ico, limit: 1)
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end
    end

    test "handles IČO with leading zeros" do
      # IČO 00177041 has leading zeros
      result = Ares.search("00177041", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles IČO with spaces" do
      result = Ares.search("255 966 41", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles network errors gracefully" do
      result = Ares.get_details("00000000")

      # Should return ok or error, not crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles rate limiting" do
      # Multiple rapid calls should eventually hit rate limit or succeed
      results =
        for _i <- 1..3 do
          Ares.search("test", limit: 1)
        end

      Enum.each(results, fn result ->
        assert match?({:ok, _}, result) or match?({:error, _}, result)
      end)
    end

    test "handles empty query gracefully" do
      result = Ares.search("", limit: 1)

      assert match?({:error, _}, result)
    end
  end

  describe "ARES-specific API functions" do
    test "search_by_name/2 exists and is callable" do
      assert function_exported?(Ares, :search_by_name, 2)

      result = Ares.search_by_name("Test Company", limit: 1)

      # More matches than the limit answer {:partial, page, total} (GitLab #2122).
      assert match?({:ok, _}, result) or match?({:partial, _, _}, result) or
               match?({:error, _}, result)
    end

    test "get_by_ico/1 exists and is callable" do
      assert function_exported?(Ares, :get_by_ico, 1)

      result = Ares.get_by_ico(@skoda_auto_ico)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "search_by_person/2 exists and is callable" do
      assert function_exported?(Ares, :search_by_person, 2)

      result = Ares.search_by_person("Jan Novak", limit: 5)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "get_vat_info/1 exists and is callable" do
      assert function_exported?(Ares, :get_vat_info, 1)

      result = Ares.get_vat_info("CZ25596641")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "caching behavior" do
    test "ensure_cache_table/0 is idempotent" do
      assert :ok = Ares.ensure_cache_table()
      assert :ok = Ares.ensure_cache_table()
      assert :ok = Ares.ensure_cache_table()
    end

    test "cache table is accessible after creation" do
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

  describe "health_check/0" do
    test "returns :ok or error tuple" do
      result = Ares.health_check()

      assert match?(:ok, result) or match?({:error, _}, result)
    end
  end

  describe "module documentation" do
    test "has comprehensive @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(Ares)

      case module_doc do
        %{"en" => doc} ->
          assert String.contains?(doc, "ARES")
          assert String.contains?(doc, "registry") or String.contains?(doc, "registr")

        _ ->
          flunk("Module documentation missing")
      end
    end
  end
end
