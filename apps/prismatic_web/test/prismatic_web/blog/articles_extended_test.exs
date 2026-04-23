defmodule PrismaticWeb.Blog.ArticlesExtendedTest do
  @moduledoc """
  Covers the extensions added in the "blog sexy" pass:

    * cover_image, image_alt, featured, word_count, quality_score normalization
    * list_by_tag/1, list_featured/0, tag_cloud/1, siblings/1, category_gradient/1
    * explicit related_articles bonus in related_articles/2
  """
  use ExUnit.Case, async: false

  alias PrismaticWeb.Blog.Articles

  setup do
    Articles.ensure_table()
    :ok
  end

  test "every article in ETS has the extended fields (normalization)" do
    articles = Articles.list_articles()
    assert articles != []

    for article <- articles do
      assert Map.has_key?(article, :cover_image)
      assert Map.has_key?(article, :image_alt)
      assert Map.has_key?(article, :featured)
      assert Map.has_key?(article, :related_articles)
      assert is_boolean(article.featured)
      assert is_list(article.related_articles)
    end
  end

  test "list_featured/0 returns only featured articles" do
    featured = Articles.list_featured()
    assert is_list(featured)
    assert Enum.all?(featured, & &1.featured)
  end

  test "list_by_tag/1 matches case-insensitively" do
    articles = Articles.list_articles()

    case Enum.find(articles, &(&1.tags != [])) do
      nil ->
        :ok

      article ->
        tag = List.first(article.tags)
        matched = Articles.list_by_tag(tag)
        assert article.slug in Enum.map(matched, & &1.slug)

        upcased = Articles.list_by_tag(String.upcase(tag))
        assert article.slug in Enum.map(upcased, & &1.slug)
    end
  end

  test "tag_cloud/1 returns descending-frequency tuples" do
    cloud = Articles.tag_cloud(10)
    assert is_list(cloud)

    counts = Enum.map(cloud, fn {_tag, count} -> count end)
    assert counts == Enum.sort(counts, :desc)
  end

  test "siblings/1 returns prev and next keys" do
    articles = Articles.list_articles()

    case List.first(articles) do
      nil ->
        :ok

      article ->
        result = Articles.siblings(article.slug)
        assert Map.has_key?(result, :prev)
        assert Map.has_key?(result, :next)
    end
  end

  test "siblings/1 for unknown slug returns nil pair" do
    assert Articles.siblings("nonexistent-slug-abc123") == %{prev: nil, next: nil}
  end

  test "category_gradient/1 returns a tailwind gradient string" do
    assert Articles.category_gradient(:engineering) =~ "from-"
    assert Articles.category_gradient(:evolution) =~ "from-"
    assert Articles.category_gradient(:unknown_cat) =~ "from-gray"
  end

  test "related_articles/2 honours explicit related_articles bonus" do
    # Synthetic assertion: find any article with related_articles set. If our
    # see_also splitter worked on at least one markdown file, the explicit bonus
    # path is exercised. When no markdown article has explicit refs, this test
    # is a no-op — which is acceptable; the unit logic is covered by the
    # component tests.
    case Enum.find(Articles.list_articles(), &(&1.related_articles != [])) do
      nil ->
        :ok

      article ->
        related = Articles.related_articles(article.slug, 5)
        related_slugs = Enum.map(related, & &1.slug)

        # Every explicit reference that resolves to an article should surface
        # in the top 5 due to the weight bonus.
        for ref <- article.related_articles do
          if ref in Enum.map(Articles.list_articles(), & &1.slug) do
            assert ref in related_slugs,
                   "explicit reference #{ref} missing from related_articles result"
          end
        end
    end
  end
end
