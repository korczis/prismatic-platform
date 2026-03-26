defmodule PrismaticWeb.LLM.Search.MeilisearchBridgeTest do
  @moduledoc """
  Tests for PrismaticWeb.LLM.Search.MeilisearchBridge.

  Validates the runtime-adaptive behavior: Meilisearch-first with
  Ecto database fallback. Since Meilisearch is typically unavailable
  in test, these tests exercise the fallback paths.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Search.MeilisearchBridge

  describe "module exports" do
    test "index_turn!/1 is exported" do
      assert function_exported?(MeilisearchBridge, :index_turn!, 1)
    end

    test "index_prompt!/1 is exported" do
      assert function_exported?(MeilisearchBridge, :index_prompt!, 1)
    end

    test "search/1 is exported" do
      assert function_exported?(MeilisearchBridge, :search, 1)
    end

    test "delete_document/2 is exported" do
      assert function_exported?(MeilisearchBridge, :delete_document, 2)
    end

    test "get_stats/0 is exported" do
      assert function_exported?(MeilisearchBridge, :get_stats, 0)
    end
  end

  describe "search/1 fallback" do
    test "returns {:ok, list} even when Meilisearch is unavailable" do
      opts = %{index: "llm_turns", query: "test", limit: 5, offset: 0}
      result = MeilisearchBridge.search(opts)

      assert {:ok, results} = result
      assert is_list(results)
    end

    test "returns {:ok, list} for llm_prompts index" do
      opts = %{index: "llm_prompts", query: "test", limit: 5, offset: 0}
      result = MeilisearchBridge.search(opts)

      assert {:ok, results} = result
      assert is_list(results)
    end

    test "returns {:ok, []} for unknown index" do
      opts = %{index: "unknown_index", query: "test", limit: 5, offset: 0}
      result = MeilisearchBridge.search(opts)

      assert {:ok, []} = result
    end

    test "search results have required keys when data exists" do
      opts = %{index: "llm_turns", query: "", limit: 3, offset: 0}
      {:ok, results} = MeilisearchBridge.search(opts)

      for result <- results do
        assert Map.has_key?(result, :id)
        assert Map.has_key?(result, :content)
        assert Map.has_key?(result, :score)
        assert Map.has_key?(result, :highlights)
        assert Map.has_key?(result, :metadata)
        assert is_float(result.score)
      end
    end

    test "never returns fake demo data" do
      opts = %{index: "llm_turns", query: "anything", limit: 10, offset: 0}
      {:ok, results} = MeilisearchBridge.search(opts)

      for result <- results do
        refute String.starts_with?(result.id, "demo-result-")
        refute String.contains?(result.content, "Demo search result")
        refute String.contains?(result.content, "demo-model")
      end
    end
  end

  describe "delete_document/2" do
    test "returns :ok even when Meilisearch is unavailable" do
      assert :ok = MeilisearchBridge.delete_document("llm_turns", "nonexistent-id")
    end
  end

  describe "get_stats/0 fallback" do
    test "returns {:ok, map} with real counts" do
      assert {:ok, stats} = MeilisearchBridge.get_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :llm_turns)
      assert Map.has_key?(stats, :llm_prompts)
      assert is_integer(stats.llm_turns.document_count)
      assert is_integer(stats.llm_prompts.document_count)
    end

    test "stats never contain random/fake values" do
      {:ok, stats1} = MeilisearchBridge.get_stats()
      {:ok, stats2} = MeilisearchBridge.get_stats()

      # Database counts are deterministic, not random
      assert stats1.llm_turns.document_count == stats2.llm_turns.document_count
      assert stats1.llm_prompts.document_count == stats2.llm_prompts.document_count
    end
  end

  describe "no compile-time feature flag" do
    test "module does not use Application.compile_env" do
      {:ok, source} =
        File.read(
          "lib/prismatic_web/llm/search/meilisearch_bridge.ex"
        )

      refute String.contains?(source, "Application.compile_env")
      refute String.contains?(source, "@feature_flag")
    end

    test "module does not contain demo_search or generate_demo_content" do
      {:ok, source} =
        File.read(
          "lib/prismatic_web/llm/search/meilisearch_bridge.ex"
        )

      refute String.contains?(source, "demo_search")
      refute String.contains?(source, "generate_demo_content")
      refute String.contains?(source, "demo_get_stats")
      refute String.contains?(source, "demo_index_turn")
      refute String.contains?(source, "demo_index_prompt")
      refute String.contains?(source, "demo_delete_document")
    end
  end
end
