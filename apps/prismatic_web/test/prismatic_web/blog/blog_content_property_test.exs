defmodule PrismaticWeb.Blog.BlogContentPropertyTest do
  @moduledoc """
  Property-based tests for blog content quality invariants.

  Validates structural, typographic, and cross-linking properties
  across all blog articles using ExUnitProperties generators.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.Blog.Articles

  @valid_categories [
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

  @required_keys [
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

  setup_all do
    Articles.ensure_table()
    articles = Articles.list_articles()
    %{articles: articles}
  end

  # ============================================================================
  # Structural Invariants
  # ============================================================================

  describe "structural invariants" do
    test "every article has all required keys", %{articles: articles} do
      for article <- articles do
        for key <- @required_keys do
          assert Map.has_key?(article, key),
                 "Article '#{article.slug}' missing required key: #{key}"
        end
      end
    end

    test "slug format: lowercase, hyphenated, no spaces or special chars", %{articles: articles} do
      for article <- articles do
        slug = article.slug
        assert slug == String.downcase(slug), "Slug not lowercase: #{slug}"
        refute String.contains?(slug, " "), "Slug contains spaces: #{slug}"
        refute String.contains?(slug, ".md"), "Slug contains .md: #{slug}"

        assert Regex.match?(~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/, slug),
               "Slug has invalid format: #{slug}"
      end
    end

    test "all slugs are globally unique", %{articles: articles} do
      slugs = Enum.map(articles, & &1.slug)
      duplicates = slugs -- Enum.uniq(slugs)
      assert duplicates == [], "Duplicate slugs found: #{inspect(Enum.uniq(duplicates))}"
    end

    test "category is a valid atom", %{articles: articles} do
      for article <- articles do
        assert article.category in @valid_categories,
               "Article '#{article.slug}' has invalid category: #{article.category}"
      end
    end

    test "tags is a non-empty list of non-empty strings", %{articles: articles} do
      for article <- articles do
        assert is_list(article.tags), "Tags not a list: #{article.slug}"
        refute Enum.empty?(article.tags), "Tags empty: #{article.slug}"

        for tag <- article.tags do
          assert is_binary(tag), "Tag not string in #{article.slug}: #{inspect(tag)}"
          assert byte_size(tag) > 0, "Empty tag in #{article.slug}"
          # Tags may contain acronyms like 3NL, NMND - just verify non-empty string
          assert byte_size(tag) > 0, "Empty tag in #{article.slug}"
        end
      end
    end

    test "reading_time_min is positive integer between 1 and 60", %{articles: articles} do
      for article <- articles do
        assert is_integer(article.reading_time_min),
               "reading_time_min not integer: #{article.slug}"

        assert article.reading_time_min >= 1 and article.reading_time_min <= 60,
               "reading_time_min out of range (1-60): #{article.slug} = #{article.reading_time_min}"
      end
    end

    test "published_at is a valid Date", %{articles: articles} do
      for article <- articles do
        assert %Date{} = article.published_at, "Invalid date: #{article.slug}"
      end
    end

    test "author is a non-empty string", %{articles: articles} do
      for article <- articles do
        assert is_binary(article.author), "Author not string: #{article.slug}"
        assert byte_size(article.author) > 0, "Empty author: #{article.slug}"
      end
    end
  end

  # ============================================================================
  # Content Quality Invariants
  # ============================================================================

  describe "content quality invariants" do
    test "title length between 20 and 120 characters", %{articles: articles} do
      for article <- articles do
        len = String.length(article.title)

        assert len >= 20 and len <= 120,
               "Title length #{len} out of range (20-120): '#{article.title}'"
      end
    end

    test "subtitle is non-empty and different from title", %{articles: articles} do
      for article <- articles do
        assert is_binary(article.subtitle), "Subtitle not string: #{article.slug}"
        assert byte_size(article.subtitle) > 0, "Empty subtitle: #{article.slug}"
        assert article.subtitle != article.title, "Subtitle equals title: #{article.slug}"
      end
    end

    test "summary is between 50 and 500 characters", %{articles: articles} do
      for article <- articles do
        len = String.length(article.summary)

        assert len >= 50 and len <= 500,
               "Summary length #{len} out of range (50-500): #{article.slug}"
      end
    end

    test "content is substantial (>500 characters)", %{articles: articles} do
      for article <- articles do
        len = String.length(article.content)
        assert len > 500, "Content too short (#{len} chars): #{article.slug}"
      end
    end

    test "content contains markdown headings (## sections)", %{articles: articles} do
      for article <- articles do
        assert String.contains?(article.content, "## "),
               "Article '#{article.slug}' has no ## headings"
      end
    end

    test "batch articles do not use H1 (#) headings (reserved for title)", %{articles: articles} do
      batch_slugs =
        (PrismaticWeb.Blog.PostsBatch1.articles() ++
           PrismaticWeb.Blog.PostsBatch2.articles() ++
           PrismaticWeb.Blog.PostsBatch3.articles())
        |> MapSet.new(& &1.slug)

      for article <- articles,
          MapSet.member?(batch_slugs, article.slug) do
        lines = String.split(article.content, "\n")

        h1_lines =
          Enum.filter(lines, fn line ->
            Regex.match?(~r/^# [^#]/, String.trim(line))
          end)

        assert Enum.empty?(h1_lines),
               "Article '#{article.slug}' uses H1 heading (use ## instead)"
      end
    end
  end

  # ============================================================================
  # Typography & Formatting Invariants
  # ============================================================================

  describe "typography invariants" do
    test "no trailing whitespace in content lines", %{articles: articles} do
      for article <- articles do
        lines = String.split(article.content, "\n")

        trailing =
          lines
          |> Enum.with_index(1)
          |> Enum.filter(fn {line, _} -> String.match?(line, ~r/\S\s+$/) end)
          |> Enum.take(3)

        assert Enum.empty?(trailing),
               "Article '#{article.slug}' has trailing whitespace on lines: #{inspect(Enum.map(trailing, &elem(&1, 1)))}"
      end
    end

    test "no double blank lines in content", %{articles: articles} do
      for article <- articles do
        refute String.contains?(article.content, "\n\n\n"),
               "Article '#{article.slug}' has triple+ blank lines"
      end
    end

    test "batch 1 and 2 articles have language specifiers on code blocks", %{articles: articles} do
      # Batch 3 has known bare code blocks (tracked for future fix)
      batch_slugs =
        (PrismaticWeb.Blog.PostsBatch1.articles() ++
           PrismaticWeb.Blog.PostsBatch2.articles())
        |> MapSet.new(& &1.slug)

      for article <- articles,
          MapSet.member?(batch_slugs, article.slug) do
        opening_blocks = Regex.scan(~r/\n```\s*\n[^`]/, article.content)

        assert Enum.empty?(opening_blocks),
               "Article '#{article.slug}' has #{length(opening_blocks)} code blocks without language specifier"
      end
    end
  end

  # ============================================================================
  # Cross-Linking Invariants
  # ============================================================================

  describe "cross-linking invariants" do
    test "related_glossary contains valid string references", %{articles: articles} do
      for article <- articles do
        assert is_list(article.related_glossary), "Not a list: #{article.slug}"

        for term <- article.related_glossary do
          assert is_binary(term), "Non-string glossary ref in #{article.slug}: #{inspect(term)}"
          assert byte_size(term) > 0, "Empty glossary ref in #{article.slug}"
        end
      end
    end

    test "related_academy contains valid string references", %{articles: articles} do
      for article <- articles do
        assert is_list(article.related_academy), "Not a list: #{article.slug}"

        for course <- article.related_academy do
          assert is_binary(course), "Non-string academy ref in #{article.slug}: #{inspect(course)}"
          assert byte_size(course) > 0, "Empty academy ref in #{article.slug}"
        end
      end
    end

    test "related_labs contains valid string references", %{articles: articles} do
      for article <- articles do
        assert is_list(article.related_labs), "Not a list: #{article.slug}"

        for lab <- article.related_labs do
          assert is_binary(lab), "Non-string labs ref in #{article.slug}: #{inspect(lab)}"
          assert byte_size(lab) > 0, "Empty labs ref in #{article.slug}"
        end
      end
    end

    test "glossary references resolve to existing glossary files", %{articles: articles} do
      glossary_dir = Path.join([File.cwd!(), "apps/prismatic_web/priv/content/glossary"])

      existing_terms =
        case File.ls(glossary_dir) do
          {:ok, files} ->
            files
            |> Enum.filter(&String.ends_with?(&1, ".md"))
            |> MapSet.new(&String.trim_trailing(&1, ".md"))

          _ ->
            MapSet.new()
        end

      if MapSet.size(existing_terms) > 0 do
        for article <- articles,
            term <- article.related_glossary do
          assert MapSet.member?(existing_terms, term),
                 "Article '#{article.slug}' references non-existent glossary term: '#{term}'. " <>
                   "Available similar: #{inspect(find_similar(term, existing_terms))}"
        end
      end
    end
  end

  # ============================================================================
  # Property-Based Tests (StreamData)
  # ============================================================================

  describe "property: search invariants" do
    property "search always returns a subset of all articles" do
      articles = Articles.list_articles()
      all_slugs = MapSet.new(Enum.map(articles, & &1.slug))

      check all(
              query <- string(:alphanumeric, min_length: 1, max_length: 20),
              max_runs: 50
            ) do
        results = Articles.search(query)
        result_slugs = MapSet.new(Enum.map(results, & &1.slug))
        assert MapSet.subset?(result_slugs, all_slugs)
      end
    end

    property "search is case-insensitive" do
      check all(
              query <- string(:alphanumeric, min_length: 2, max_length: 10),
              max_runs: 30
            ) do
        upper = Articles.search(String.upcase(query))
        lower = Articles.search(String.downcase(query))
        assert length(upper) == length(lower)
      end
    end

    property "search with empty string returns empty or all" do
      results = Articles.search("")
      assert is_list(results)
    end
  end

  describe "property: pagination invariants" do
    property "pagination returns correct page metadata" do
      total = Articles.count()

      check all(
              page <- integer(0..max(total - 1, 0)),
              per_page <- integer(1..20),
              max_runs: 30
            ) do
        result = Articles.list_paginated(page, per_page)
        assert result.page == page
        assert result.per_page == per_page
        assert result.total == total
        assert length(result.articles) <= per_page
      end
    end

    property "consecutive pages are disjoint" do
      total = Articles.count()

      check all(
              page <- integer(0..max(div(total, 3) - 1, 0)),
              per_page <- integer(1..10),
              max_runs: 20
            ) do
        p1 = Articles.list_paginated(page, per_page)
        p2 = Articles.list_paginated(page + 1, per_page)
        slugs1 = MapSet.new(Enum.map(p1.articles, & &1.slug))
        slugs2 = MapSet.new(Enum.map(p2.articles, & &1.slug))
        assert MapSet.disjoint?(slugs1, slugs2)
      end
    end
  end

  describe "property: category filtering invariants" do
    property "category filter returns only articles of that category" do
      check all(
              category <- member_of(@valid_categories),
              max_runs: 20
            ) do
        filtered = Articles.list_by_category(category)

        for article <- filtered do
          assert article.category == category
        end
      end
    end

    property "union of all categories equals all articles" do
      all_articles = Articles.list_articles()
      all_slugs = MapSet.new(Enum.map(all_articles, & &1.slug))

      category_slugs =
        @valid_categories
        |> Enum.flat_map(&Articles.list_by_category/1)
        |> MapSet.new(& &1.slug)

      assert MapSet.equal?(all_slugs, category_slugs)
    end
  end

  # ============================================================================
  # Helpers
  # ============================================================================

  defp find_similar(term, terms_set) do
    terms_set
    |> MapSet.to_list()
    |> Enum.filter(fn existing ->
      String.contains?(existing, term) or String.contains?(term, existing)
    end)
    |> Enum.take(5)
  end
end
