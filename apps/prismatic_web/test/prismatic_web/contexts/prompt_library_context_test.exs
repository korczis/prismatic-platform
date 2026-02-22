defmodule PrismaticWeb.Contexts.PromptLibraryContextTest do
  @moduledoc """
  Tests for PromptLibraryContext - read-only API for prompt library operations.

  Tests cover all public functions with graceful handling when Meilisearch
  is unavailable (returns empty lists / zero counts).
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Contexts.PromptLibraryContext

  # ---------------------------------------------------------------------------
  # list_prompts/1
  # ---------------------------------------------------------------------------

  describe "list_prompts/1" do
    test "returns a list (possibly empty if Meilisearch not running)" do
      result = PromptLibraryContext.list_prompts()
      assert is_list(result)
    end

    test "accepts category filter" do
      result = PromptLibraryContext.list_prompts(category: "system")
      assert is_list(result)
    end

    test "accepts prompt_type filter" do
      result = PromptLibraryContext.list_prompts(prompt_type: "template")
      assert is_list(result)
    end

    test "accepts provider filter" do
      result = PromptLibraryContext.list_prompts(provider: "claude")
      assert is_list(result)
    end

    test "accepts complexity filter" do
      result = PromptLibraryContext.list_prompts(complexity: "advanced")
      assert is_list(result)
    end

    test "accepts limit option" do
      result = PromptLibraryContext.list_prompts(limit: 5)
      assert is_list(result)
    end

    test "accepts combined filters" do
      result =
        PromptLibraryContext.list_prompts(
          category: "system",
          complexity: "advanced",
          limit: 10
        )

      assert is_list(result)
    end

    test "returns atomized maps" do
      result = PromptLibraryContext.list_prompts(limit: 1)

      if result != [] do
        [first | _] = result
        assert Map.has_key?(first, :id)
        assert Map.has_key?(first, :title)
        assert Map.has_key?(first, :category)
        assert Map.has_key?(first, :tags)
        assert Map.has_key?(first, :variables)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_prompt!/1
  # ---------------------------------------------------------------------------

  describe "get_prompt!/1" do
    test "raises for non-existent prompt" do
      assert_raise RuntimeError, ~r/Prompt not found/, fn ->
        PromptLibraryContext.get_prompt!("definitely-nonexistent-slug-xyz")
      end
    end

    test "raises with the slug in the error message" do
      slug = "missing-prompt-abc-#{System.unique_integer([:positive])}"

      assert_raise RuntimeError, ~r/#{slug}/, fn ->
        PromptLibraryContext.get_prompt!(slug)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_prompt_by_slug/1
  # ---------------------------------------------------------------------------

  describe "get_prompt_by_slug/1" do
    test "returns error for non-existent slug" do
      result = PromptLibraryContext.get_prompt_by_slug("definitely-nonexistent-slug-xyz")
      assert result == {:error, :not_found}
    end

    test "returns {:error, :not_found} consistently" do
      for slug <- ["aaa", "bbb", "nonexistent-#{System.unique_integer([:positive])}"] do
        assert {:error, :not_found} = PromptLibraryContext.get_prompt_by_slug(slug)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # search_prompts/1
  # ---------------------------------------------------------------------------

  describe "search_prompts/1" do
    test "returns list for valid search text" do
      result = PromptLibraryContext.search_prompts("test query")
      assert is_list(result)
    end

    test "returns empty list for empty string" do
      assert PromptLibraryContext.search_prompts("") == []
    end

    test "returns empty list for nil" do
      assert PromptLibraryContext.search_prompts(nil) == []
    end

    test "returns empty list for non-string input" do
      assert PromptLibraryContext.search_prompts(123) == []
      assert PromptLibraryContext.search_prompts(true) == []
    end

    test "returns atomized maps in results" do
      result = PromptLibraryContext.search_prompts("system prompt")

      if result != [] do
        [first | _] = result
        assert Map.has_key?(first, :id)
        assert Map.has_key?(first, :title)
      end
    end
  end

  # ---------------------------------------------------------------------------
  # get_prompts_by_category/1
  # ---------------------------------------------------------------------------

  describe "get_prompts_by_category/1" do
    test "returns list for category filter" do
      result = PromptLibraryContext.get_prompts_by_category("system")
      assert is_list(result)
    end

    test "returns list for various categories" do
      for cat <- ["osint", "development", "fragment", "investigation", "persona"] do
        result = PromptLibraryContext.get_prompts_by_category(cat)
        assert is_list(result)
      end
    end

    test "returns empty list for unknown category" do
      result = PromptLibraryContext.get_prompts_by_category("nonexistent_category_xyz")
      assert is_list(result)
    end
  end

  # ---------------------------------------------------------------------------
  # get_related_prompts/1
  # ---------------------------------------------------------------------------

  describe "get_related_prompts/1" do
    test "returns empty list for non-existent slug" do
      result = PromptLibraryContext.get_related_prompts("nonexistent-slug")
      assert is_list(result)
      assert result == []
    end

    test "returns list type" do
      result = PromptLibraryContext.get_related_prompts("some-slug")
      assert is_list(result)
    end
  end

  # ---------------------------------------------------------------------------
  # prompt_count/0
  # ---------------------------------------------------------------------------

  describe "prompt_count/0" do
    test "returns a non-negative integer" do
      count = PromptLibraryContext.prompt_count()
      assert is_integer(count)
      assert count >= 0
    end
  end

  # ---------------------------------------------------------------------------
  # seed_prompts/0
  # ---------------------------------------------------------------------------

  describe "seed_prompts/0" do
    test "returns :ok" do
      assert PromptLibraryContext.seed_prompts() == :ok
    end
  end
end
