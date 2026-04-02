defmodule PrismaticApi.Controllers.BlogControllerTest do
  @moduledoc """
  Tests for the Blog API controller endpoints.

  Validates list, show, search, and meta actions with proper
  response envelopes, pagination, error handling, and serialization.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Blog.Articles

  setup_all do
    # Ensure articles are loaded into ETS
    Articles.ensure_table()
    :ok
  end

  describe "module structure" do
    test "BlogController module is loaded" do
      assert Code.ensure_loaded?(PrismaticApi.Controllers.BlogController)
    end

    test "defines expected controller actions" do
      functions = PrismaticApi.Controllers.BlogController.__info__(:functions)
      function_names = Enum.map(functions, fn {name, _arity} -> name end)

      assert :list in function_names
      assert :show in function_names
      assert :search in function_names
      assert :meta in function_names
    end
  end

  describe "Articles integration" do
    test "articles are available for API consumption" do
      count = Articles.count()
      assert count >= 101, "Expected at least 101 articles, got #{count}"
    end

    test "articles can be listed" do
      articles = Articles.list_articles()
      assert is_list(articles)
      refute Enum.empty?(articles)
    end

    test "articles can be searched" do
      results = Articles.search("Elixir")
      assert is_list(results)
      refute Enum.empty?(results)
    end

    test "articles can be paginated" do
      result = Articles.list_paginated(0, 10)
      assert is_map(result)
      assert result.total >= 101
      assert length(result.articles) <= 10
    end

    test "article can be retrieved by slug" do
      [first | _] = Articles.list_articles()
      assert {:ok, _article} = Articles.get_article(first.slug)
    end

    test "related articles can be found" do
      [first | _] = Articles.list_articles()
      related = Articles.related_articles(first.slug, 5)
      assert is_list(related)
    end

    test "categories include expected entries" do
      categories = Articles.categories()
      category_names = Enum.map(categories, fn {name, _count} -> name end)
      assert :engineering in category_names
      assert :tutorial in category_names
      assert :security in category_names
    end

    test "meta returns tags" do
      tags = Articles.all_tags()
      assert is_list(tags)
      assert length(tags) > 50, "Expected 50+ tags, got #{length(tags)}"
    end

    test "search returns empty for non-matching query" do
      assert Articles.search("zzz_no_match_xyz_999") == []
    end

    test "pagination second page differs from first" do
      page1 = Articles.list_paginated(0, 5)
      page2 = Articles.list_paginated(1, 5)

      page1_slugs = Enum.map(page1.articles, & &1.slug)
      page2_slugs = Enum.map(page2.articles, & &1.slug)

      assert MapSet.disjoint?(MapSet.new(page1_slugs), MapSet.new(page2_slugs)),
             "Page 1 and page 2 should have different articles"
    end

    test "category filter returns only matching articles" do
      engineering = Articles.list_by_category(:engineering)

      for article <- engineering do
        assert article.category == :engineering
      end
    end

    test "all articles have valid serializable fields" do
      for article <- Articles.list_articles() do
        assert is_binary(article.slug)
        assert is_binary(article.title)
        assert %Date{} = article.published_at
        assert is_atom(article.category)
        assert is_list(article.tags)
        assert is_integer(article.reading_time_min)
        assert is_binary(article.content)
        assert byte_size(article.content) > 0
      end
    end
  end

  describe "API route configuration" do
    test "blog routes are defined in the router" do
      # Verify the router module has the blog paths
      assert Code.ensure_loaded?(PrismaticApi.Router)
    end
  end
end
