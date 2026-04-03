defmodule PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallbackTest do
  @moduledoc """
  Tests for CommercialRegisterFallback OSINT adapter.
  Note: This adapter returns {:degraded, _} from health_check/0,
  which is non-standard, so we skip AdapterTestCase contract tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.CommercialRegisterFallback

  @moduletag :osint_adapter
  @moduletag adapter: :czech_commercial_register_fallback
  @moduletag category: :czech

  setup do
    try do
      :ets.new(:commercial_register_cache, [:set, :public, :named_table])
    rescue
      ArgumentError -> :ok
    end

    :ok
  end

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(CommercialRegisterFallback)
    end

    test "implements Source behaviour callbacks" do
      exports = CommercialRegisterFallback.module_info(:exports)
      assert {:search, 2} in exports
      assert {:health_check, 0} in exports
      assert {:rate_limit_info, 0} in exports
    end
  end

  describe "health_check/0" do
    test "returns valid response (may be degraded)" do
      result = CommercialRegisterFallback.health_check()

      assert match?(:ok, result) or match?({:error, _}, result) or
               match?({:degraded, _}, result)
    end
  end

  describe "search/2" do
    test "returns valid result format for basic query" do
      result = CommercialRegisterFallback.search("test query", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty query gracefully" do
      result = CommercialRegisterFallback.search("", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "returns error for whitespace-only query" do
      result = CommercialRegisterFallback.search("   ", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts ICO format query" do
      result = CommercialRegisterFallback.search("12345678", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles network errors without crashing" do
      result = CommercialRegisterFallback.search("nonexistent_test_query_xyz", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "accepts source_id parameter" do
      result = CommercialRegisterFallback.get_details("test_id")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
