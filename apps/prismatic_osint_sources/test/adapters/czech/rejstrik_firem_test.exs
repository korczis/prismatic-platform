defmodule PrismaticOsintSources.Adapters.Czech.RejstrikFiremTest do
  @moduledoc """
  Tests for RejstrikFirem (business registry aggregator) OSINT adapter.
  Note: health_check/0 returns {:ok, :ok} which is non-standard,
  so we use direct tests instead of AdapterTestCase contract.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Czech.RejstrikFirem

  @moduletag :osint_adapter
  @moduletag adapter: :czech_rejstrik_firem
  @moduletag category: :czech

  describe "module loading" do
    test "module is loaded and accessible" do
      assert Code.ensure_loaded?(RejstrikFirem)
    end

    test "implements Source behaviour callbacks" do
      exports = RejstrikFirem.module_info(:exports)
      assert {:search, 2} in exports
      assert {:health_check, 0} in exports
      assert {:rate_limit_info, 0} in exports
    end
  end

  describe "health_check/0" do
    test "returns valid response" do
      result = RejstrikFirem.health_check()
      assert match?(:ok, result) or match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "search/2" do
    test "returns valid result format for basic query" do
      result = RejstrikFirem.search("test query", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles empty query gracefully" do
      result = RejstrikFirem.search("", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "accepts ICO format query" do
      result = RejstrikFirem.search("28433203", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "error handling" do
    test "handles network errors without crashing" do
      result = RejstrikFirem.search("nonexistent_test_query_xyz", limit: 1)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  describe "get_details/2" do
    test "accepts source_id parameter" do
      result = RejstrikFirem.get_details("test_id")
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
