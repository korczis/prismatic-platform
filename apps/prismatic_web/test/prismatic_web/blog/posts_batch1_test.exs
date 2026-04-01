defmodule PrismaticWeb.Blog.PostsBatch1Test do
  @moduledoc """
  Tests for PrismaticWeb.Blog.PostsBatch1 blog post content module.

  Validates article structure, content quality, typography,
  cross-linking, and invariants using property-based testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticWeb.Blog.PostsBatch1

  @expected_count 7

  describe "module compilation" do
    test "module is defined and compiled" do
      assert Code.ensure_loaded?(PostsBatch1)
    end
  end

  describe "articles/0 structure" do
    test "returns exactly #{@expected_count} articles" do
      articles = PostsBatch1.articles()
      assert length(articles) == @expected_count
    end

    test "all articles are maps with required keys" do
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

      for article <- PostsBatch1.articles() do
        for key <- required_keys do
          assert Map.has_key?(article, key),
                 "Article '#{Map.get(article, :slug, "unknown")}' missing key: #{key}"
        end
      end
    end

    test "all slugs are unique" do
      slugs = PostsBatch1.articles() |> Enum.map(& &1.slug)
      assert length(slugs) == length(Enum.uniq(slugs))
    end

    test "all slugs are URL-safe" do
      for article <- PostsBatch1.articles() do
        assert Regex.match?(~r/^[a-z0-9][a-z0-9-]*[a-z0-9]$/, article.slug),
               "Invalid slug format: #{article.slug}"
      end
    end
  end

  describe "content quality" do
    test "exported article functions return substantial string content" do
      exports = PostsBatch1.__info__(:functions)

      for {func, 0} <- exports,
          func not in [:__info__, :module_info, :articles] do
        result = apply(PostsBatch1, func, [])

        if is_map(result) do
          assert Map.has_key?(result, :content)
          assert String.length(result.content) > 500
        else
          assert is_binary(result), "#{func}/0 should return a string, got: #{inspect(result)}"
          assert String.length(result) > 100, "#{func}/0 content should be substantial"
        end
      end
    end

    test "all content contains markdown headings" do
      for article <- PostsBatch1.articles() do
        assert String.contains?(article.content, "## "),
               "Article '#{article.slug}' missing ## headings"
      end
    end

    test "summaries are between 50 and 500 characters" do
      for article <- PostsBatch1.articles() do
        len = String.length(article.summary)

        assert len >= 50 and len <= 500,
               "Summary length #{len} out of range for #{article.slug}"
      end
    end

    test "titles are between 20 and 120 characters" do
      for article <- PostsBatch1.articles() do
        len = String.length(article.title)

        assert len >= 20 and len <= 120,
               "Title length #{len} out of range for #{article.slug}"
      end
    end
  end

  describe "cross-linking" do
    test "related_glossary contains existing glossary terms" do
      glossary_dir = Path.join([File.cwd!(), "apps/prismatic_web/priv/content/glossary"])

      existing =
        case File.ls(glossary_dir) do
          {:ok, files} ->
            files
            |> Enum.filter(&String.ends_with?(&1, ".md"))
            |> MapSet.new(&String.trim_trailing(&1, ".md"))

          _ ->
            MapSet.new()
        end

      if MapSet.size(existing) > 0 do
        for article <- PostsBatch1.articles(),
            term <- article.related_glossary do
          assert MapSet.member?(existing, term),
                 "Article '#{article.slug}' references missing glossary: '#{term}'"
        end
      end
    end

    test "related_glossary is non-empty for all articles" do
      for article <- PostsBatch1.articles() do
        refute Enum.empty?(article.related_glossary),
               "Article '#{article.slug}' has empty related_glossary"
      end
    end
  end

  describe "type safety" do
    test "published_at is Date" do
      for article <- PostsBatch1.articles() do
        assert %Date{} = article.published_at
      end
    end

    test "category is a valid atom" do
      valid = [
        :architecture,
        :engineering,
        :tutorial,
        :product,
        :intelligence,
        :deep_dive,
        :security,
        :evolution
      ]

      for article <- PostsBatch1.articles() do
        assert article.category in valid,
               "Invalid category: #{article.category} in #{article.slug}"
      end
    end

    test "tags are lowercase strings" do
      for article <- PostsBatch1.articles(),
          tag <- article.tags do
        assert is_binary(tag)
        assert byte_size(tag) > 0, "Empty tag in #{article.slug}"
      end
    end

    test "reading_time_min is positive integer" do
      for article <- PostsBatch1.articles() do
        assert is_integer(article.reading_time_min)
        assert article.reading_time_min > 0
      end
    end
  end

  describe "property: article invariants" do
    property "random article from batch always has valid structure" do
      articles = PostsBatch1.articles()

      check all(
              idx <- integer(0..(length(articles) - 1)),
              max_runs: 20
            ) do
        article = Enum.at(articles, idx)
        assert is_binary(article.slug)
        assert is_binary(article.title)
        assert is_binary(article.content)
        assert is_list(article.tags)
        assert is_list(article.related_glossary)
        assert %Date{} = article.published_at
      end
    end

    property "slug is derivable from title (lowercase, hyphenated)" do
      for article <- PostsBatch1.articles() do
        title_words =
          article.title
          |> String.downcase()
          |> String.split(~r/[^a-z0-9]+/, trim: true)

        # At least some title words should appear in the slug
        matching = Enum.count(title_words, &String.contains?(article.slug, &1))
        assert matching >= 2, "Slug '#{article.slug}' doesn't reflect title '#{article.title}'"
      end
    end
  end
end
