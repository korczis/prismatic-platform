defmodule PrismaticWeb.Blog.PostsBatch2Test do
  @moduledoc """
  Tests for PrismaticWeb.Blog.PostsBatch2 blog post content module.
  Verifies article structure and content generation.
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Blog.PostsBatch2

  describe "articles/0" do
    test "returns a list of article maps" do
      articles = PostsBatch2.articles()

      assert is_list(articles)
      refute Enum.empty?(articles)

      for article <- articles do
        assert is_map(article)
        assert Map.has_key?(article, :slug)
        assert Map.has_key?(article, :title)
        assert is_binary(article.slug)
        assert is_binary(article.title)
        assert String.length(article.title) > 10
      end
    end

    test "all slugs are unique" do
      slugs = PostsBatch2.articles() |> Enum.map(& &1.slug)
      assert length(slugs) == length(Enum.uniq(slugs))
    end
  end
end
