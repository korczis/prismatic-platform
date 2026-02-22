defmodule PrismaticWeb.Contexts.PromptLibraryContextTest do
  @moduledoc """
  Tests for PromptLibraryContext - read-only API for prompt library operations.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.PromptLibraryContext

  describe "list_prompts/1" do
    test "returns a list (possibly empty if Meilisearch not running)" do
      result = PromptLibraryContext.list_prompts()
      assert is_list(result)
    end

    test "accepts filter options without crashing" do
      result = PromptLibraryContext.list_prompts(category: "system", limit: 5)
      assert is_list(result)
    end
  end

  describe "get_prompt!/1" do
    test "raises for non-existent prompt" do
      assert_raise RuntimeError, ~r/Prompt not found/, fn ->
        PromptLibraryContext.get_prompt!("definitely-nonexistent-slug-xyz")
      end
    end
  end

  describe "get_prompt_by_slug/1" do
    test "returns error for non-existent slug" do
      result = PromptLibraryContext.get_prompt_by_slug("definitely-nonexistent-slug-xyz")
      assert result == {:error, :not_found}
    end
  end

  describe "search_prompts/1" do
    test "returns list for valid search text" do
      result = PromptLibraryContext.search_prompts("test query")
      assert is_list(result)
    end

    test "returns empty list for empty search" do
      assert PromptLibraryContext.search_prompts("") == []
      assert PromptLibraryContext.search_prompts(nil) == []
    end
  end

  describe "get_prompts_by_category/1" do
    test "returns list for category filter" do
      result = PromptLibraryContext.get_prompts_by_category("system")
      assert is_list(result)
    end
  end

  describe "get_related_prompts/1" do
    test "returns list for non-existent slug" do
      result = PromptLibraryContext.get_related_prompts("nonexistent-slug")
      assert is_list(result)
      assert result == []
    end
  end

  describe "prompt_count/0" do
    test "returns a non-negative integer" do
      count = PromptLibraryContext.prompt_count()
      assert is_integer(count)
      assert count >= 0
    end
  end

  describe "seed_prompts/0" do
    test "returns :ok" do
      # This may take a moment if Meilisearch is running
      assert PromptLibraryContext.seed_prompts() == :ok
    end
  end
end
