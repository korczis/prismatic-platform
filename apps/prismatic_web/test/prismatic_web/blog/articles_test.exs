defmodule PrismaticWeb.Blog.ArticlesTest do
  @moduledoc """
  Comprehensive tests for the Blog Articles registry.

  Tests ETS-backed article storage, retrieval, filtering, search,
  pagination, and markdown loading functionality.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Blog.Articles

  setup do
    # Reset ETS table for clean test state
    case :ets.info(:blog_articles) do
      :undefined -> :ok
      _ -> :ets.delete(:blog_articles)
    end

    # Force reload
    Articles.ensure_table()
    :ok
  end

  describe "ensure_table/0" do
    test "creates ETS table on first call" do
      assert :ets.info(:blog_articles) != :undefined
    end

    test "is idempotent - second call does not crash" do
      assert Articles.ensure_table() == :ok
      assert Articles.ensure_table() == :ok
    end

    test "table has correct options" do
      info = :ets.info(:blog_articles)
      assert Keyword.get(info, :type) == :set
      assert Keyword.get(info, :named_table) == true
      assert Keyword.get(info, :protection) == :public
      assert Keyword.get(info, :read_concurrency) == true
    end
  end

  describe "list_articles/0" do
    test "returns a list" do
      assert is_list(Articles.list_articles())
    end

    test "returns articles sorted by date descending" do
      articles = Articles.list_articles()

      if length(articles) > 1 do
        dates = Enum.map(articles, & &1.published_at)
        sorted = Enum.sort(dates, {:desc, Date})
        assert dates == sorted
      end
    end

    test "all articles have required fields" do
      required_keys = [
        :slug,
        :title,
        :subtitle,
        :author,
        :published_at,
        :category,
        :tags,
        :reading_time_min,
        :summary,
        :content,
        :related_glossary,
        :related_academy,
        :related_labs
      ]

      for article <- Articles.list_articles() do
        for key <- required_keys do
          assert Map.has_key?(article, key),
                 "Article #{article.slug} missing key: #{key}"
        end
      end
    end

    test "all slugs are unique" do
      slugs = Enum.map(Articles.list_articles(), & &1.slug)
      assert length(slugs) == length(Enum.uniq(slugs))
    end

    test "all articles have non-empty title and content" do
      for article <- Articles.list_articles() do
        assert byte_size(article.title) > 0,
               "Article #{article.slug} has empty title"

        assert byte_size(article.content) > 0,
               "Article #{article.slug} has empty content"
      end
    end

    test "all categories are valid atoms" do
      valid_categories = [
        :architecture,
        :engineering,
        :tutorial,
        :product,
        :intelligence,
        :deep_dive,
        :announcement,
        :security,
        :evolution
      ]

      for article <- Articles.list_articles() do
        assert article.category in valid_categories,
               "Article #{article.slug} has invalid category: #{article.category}"
      end
    end

    test "all tags are strings" do
      for article <- Articles.list_articles() do
        assert is_list(article.tags)

        for tag <- article.tags do
          assert is_binary(tag),
                 "Article #{article.slug} has non-string tag: #{inspect(tag)}"
        end
      end
    end

    test "reading_time_min is a positive integer" do
      for article <- Articles.list_articles() do
        assert is_integer(article.reading_time_min),
               "Article #{article.slug} reading_time_min is not integer"

        assert article.reading_time_min > 0,
               "Article #{article.slug} reading_time_min must be positive"
      end
    end

    test "published_at is a valid Date" do
      for article <- Articles.list_articles() do
        assert %Date{} = article.published_at,
               "Article #{article.slug} published_at is not a Date"
      end
    end
  end

  describe "get_article/1" do
    test "returns {:ok, article} for existing slug" do
      [first | _] = Articles.list_articles()
      assert {:ok, article} = Articles.get_article(first.slug)
      assert article.slug == first.slug
      assert article.title == first.title
    end

    test "returns {:error, :not_found} for non-existent slug" do
      assert {:error, :not_found} = Articles.get_article("non-existent-slug-xyz")
    end

    test "returns {:error, :not_found} for empty slug" do
      assert {:error, :not_found} = Articles.get_article("")
    end
  end

  describe "list_by_category/1" do
    test "returns only articles in the specified category" do
      for {category, _count} <- Articles.categories() do
        articles = Articles.list_by_category(category)

        for article <- articles do
          assert article.category == category,
                 "Expected category #{category}, got #{article.category} for #{article.slug}"
        end
      end
    end

    test "returns empty list for non-existent category" do
      assert Articles.list_by_category(:nonexistent_category_xyz) == []
    end
  end

  describe "categories/0" do
    test "returns a list of {atom, count} tuples" do
      categories = Articles.categories()
      assert is_list(categories)

      for {cat, count} <- categories do
        assert is_atom(cat)
        assert is_integer(count)
        assert count > 0
      end
    end

    test "category counts match actual article counts" do
      for {cat, count} <- Articles.categories() do
        actual = length(Articles.list_by_category(cat))

        assert actual == count,
               "Category #{cat}: expected #{count}, got #{actual}"
      end
    end

    test "categories are sorted by count descending" do
      counts = Enum.map(Articles.categories(), fn {_cat, count} -> count end)
      sorted = Enum.sort(counts, :desc)
      assert counts == sorted
    end
  end

  describe "all_tags/0" do
    test "returns a sorted list of unique strings" do
      tags = Articles.all_tags()
      assert is_list(tags)
      assert tags == Enum.sort(tags)
      assert tags == Enum.uniq(tags)

      for tag <- tags do
        assert is_binary(tag)
      end
    end
  end

  describe "count/0" do
    test "returns the total number of articles" do
      count = Articles.count()
      assert is_integer(count)
      assert count > 0
      assert count == length(Articles.list_articles())
    end
  end

  describe "search/1" do
    test "finds articles by title keyword" do
      articles = Articles.list_articles()

      if not Enum.empty?(articles) do
        first = hd(articles)
        # Use first word of the title
        word = first.title |> String.split() |> hd()
        results = Articles.search(word)
        refute Enum.empty?(results)
      end
    end

    test "search is case-insensitive" do
      articles = Articles.list_articles()

      if not Enum.empty?(articles) do
        first = hd(articles)
        word = first.title |> String.split() |> hd()
        upper_results = Articles.search(String.upcase(word))
        lower_results = Articles.search(String.downcase(word))
        assert length(upper_results) == length(lower_results)
      end
    end

    test "returns empty list for non-matching query" do
      assert Articles.search("zzzznonexistentqueryzzzz") == []
    end

    test "finds articles by tag" do
      articles = Articles.list_articles()

      if not Enum.empty?(articles) do
        first = hd(articles)

        if not Enum.empty?(first.tags) do
          tag = hd(first.tags)
          results = Articles.search(tag)
          refute Enum.empty?(results)
        end
      end
    end
  end

  describe "list_paginated/2" do
    test "returns paginated results with metadata" do
      result = Articles.list_paginated(0, 5)
      assert is_map(result)
      assert Map.has_key?(result, :articles)
      assert Map.has_key?(result, :total)
      assert Map.has_key?(result, :page)
      assert Map.has_key?(result, :per_page)
      assert result.page == 0
      assert result.per_page == 5
      assert length(result.articles) <= 5
    end

    test "second page returns different articles" do
      page1 = Articles.list_paginated(0, 3)
      page2 = Articles.list_paginated(1, 3)

      if page1.total > 3 do
        page1_slugs = Enum.map(page1.articles, & &1.slug)
        page2_slugs = Enum.map(page2.articles, & &1.slug)
        # No overlap between pages
        assert MapSet.disjoint?(MapSet.new(page1_slugs), MapSet.new(page2_slugs))
      end
    end

    test "total count is consistent" do
      result = Articles.list_paginated(0, 100)
      assert result.total == Articles.count()
    end
  end

  describe "related_articles/2" do
    test "returns articles related by tags" do
      articles = Articles.list_articles()

      if length(articles) > 1 do
        first = hd(articles)
        related = Articles.related_articles(first.slug, 5)
        assert is_list(related)

        # Related articles should not include the source article
        slugs = Enum.map(related, & &1.slug)
        refute first.slug in slugs
      end
    end

    test "returns empty list for non-existent slug" do
      assert Articles.related_articles("non-existent-slug-xyz") == []
    end

    test "respects limit parameter" do
      articles = Articles.list_articles()

      if length(articles) > 3 do
        first = hd(articles)
        related = Articles.related_articles(first.slug, 2)
        assert length(related) <= 2
      end
    end
  end

  describe "markdown article loading" do
    test "loads articles from priv/content/blog directory" do
      articles = Articles.list_articles()
      # We have inline articles + batch articles + markdown articles
      # At minimum, inline articles (3) + some markdown files should be loaded
      assert length(articles) > 3
    end

    test "markdown articles have proper slugs derived from filename" do
      articles = Articles.list_articles()

      for article <- articles do
        # Slugs should be URL-safe
        refute String.contains?(article.slug, " "),
               "Article slug contains space: #{article.slug}"

        refute String.contains?(article.slug, ".md"),
               "Article slug contains .md extension: #{article.slug}"
      end
    end
  end

  describe "data integrity" do
    test "no duplicate slugs across all sources" do
      articles = Articles.list_articles()
      slugs = Enum.map(articles, & &1.slug)
      duplicates = slugs -- Enum.uniq(slugs)

      assert duplicates == [],
             "Found duplicate slugs: #{inspect(duplicates)}"
    end

    test "related_glossary contains only strings" do
      for article <- Articles.list_articles() do
        assert is_list(article.related_glossary),
               "Article #{article.slug} related_glossary is not a list"

        for term <- article.related_glossary do
          assert is_binary(term),
                 "Article #{article.slug} has non-string glossary ref: #{inspect(term)}"
        end
      end
    end
  end
end
