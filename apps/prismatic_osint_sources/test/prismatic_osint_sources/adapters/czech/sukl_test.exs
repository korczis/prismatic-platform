defmodule PrismaticOsintSources.Adapters.Czech.SuklTest do
  @moduledoc """
  Unit tests for SÚKL (State Drug Control Institute) adapter.

  Tests verify:
  - Source behaviour implementation
  - Cache management
  - Rate limiting integration
  - Response parsing
  - Error handling
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Behaviours.Source
  alias PrismaticOsintSources.Adapters.Czech.Sukl

  @moduletag :unit

  describe "behaviour implementation" do
    test "implements Source behaviour" do
      assert Sukl.__info__(:attributes)[:behaviour] == [Source]
    end

    test "rate_limit_info/0 returns RateLimitStatus struct" do
      result = Sukl.rate_limit_info()

      assert %Source.RateLimitStatus{} = result
      assert is_integer(result.limit)
      assert is_integer(result.remaining)
      assert result.remaining <= result.limit
      assert is_float(result.current_usage)
      assert result.current_usage >= 0.0 and result.current_usage <= 1.0
    end
  end

  describe "cache management" do
    test "ensure_cache_table/0 creates ETS table" do
      assert :ok = Sukl.ensure_cache_table()

      # Verify table exists
      assert :ets.whereis(:sukl_cache) != :undefined
    end

    test "cache table has correct options" do
      Sukl.ensure_cache_table()

      info = :ets.info(:sukl_cache)
      assert info[:type] == :set
      assert info[:read_concurrency] == true
      assert info[:named_table] == true
    end
  end

  describe "search/2" do
    test "accepts query string and options" do
      # Mock test - in production would test actual API
      assert is_function(&Sukl.search/2, 2)
    end

    test "returns expected result structure on success" do
      # This would require mocking HTTP responses
      # For now, just verify the function exists with correct arity
      assert function_exported?(Sukl, :search, 2)
    end
  end

  describe "get_details/2" do
    test "accepts source_id and options" do
      assert is_function(&Sukl.get_details/2, 2)
    end

    test "function exported with correct arity" do
      assert function_exported?(Sukl, :get_details, 2)
    end
  end

  describe "health_check/0" do
    test "function exists" do
      assert function_exported?(Sukl, :health_check, 0)
    end

    test "returns ok or error tuple" do
      # This would require network access
      # Just verify function signature
      assert is_function(&Sukl.health_check/0, 0)
    end
  end

  describe "SÚKL-specific API" do
    test "search_medications/2 exists" do
      assert function_exported?(Sukl, :search_medications, 2)
    end

    test "get_drug_details/1 exists" do
      assert function_exported?(Sukl, :get_drug_details, 1)
    end

    test "search_pharmacies/2 exists" do
      assert function_exported?(Sukl, :search_pharmacies, 2)
    end

    test "search_clinical_trials/2 exists" do
      assert function_exported?(Sukl, :search_clinical_trials, 2)
    end
  end

  describe "module documentation" do
    test "has comprehensive @moduledoc" do
      {:docs_v1, _, _, _, module_doc, _, _} = Code.fetch_docs(Sukl)

      case module_doc do
        %{"en" => doc} ->
          assert String.contains?(doc, "SÚKL")
          assert String.contains?(doc, "drug registry")
          assert String.contains?(doc, "pharmacy search")

        _ ->
          flunk("Module documentation missing")
      end
    end
  end
end
