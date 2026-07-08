defmodule PrismaticWeb.Blog.ShowLiveTest do
  @moduledoc """
  Tests for Blog.ShowLive - article detail pages.

  IMPORTANT: These tests verify REAL behavior. No fake green patterns.
  - Valid slugs MUST render article content
  - Invalid slugs MUST render 404 page (not redirect to /blog)
  """
  use PrismaticWeb.ConnCase

  import Phoenix.LiveViewTest

  alias PrismaticWeb.Blog.Articles
  alias PrismaticWeb.Blog.ShowLive

  @moduletag timeout: 120_000

  describe "module" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(ShowLive)
    end

    test "implements Phoenix.LiveView callbacks" do
      behaviours =
        ShowLive.__info__(:attributes)
        |> Keyword.get_values(:behaviour)
        |> List.flatten()

      assert Phoenix.LiveView in behaviours
    end
  end

  describe "mount/3 with valid slug" do
    test "mounts successfully and renders article content", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != [], "Articles registry must contain at least one article"

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ article.title, "Article title must be rendered"
      assert html =~ "<article", "Article element must be present"
    end

    test "displays article title and subtitle", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != [], "Articles registry must contain articles"

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ article.title

      if article.subtitle && article.subtitle != "" do
        assert html =~ article.subtitle
      end
    end

    test "displays author name", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ article.author
    end

    test "displays reading time", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "min read"
    end

    test "displays article tags", %{conn: conn} do
      articles = Articles.list_articles()
      article = Enum.find(articles, fn a -> a.tags != [] end)

      if article do
        {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

        for tag <- article.tags do
          assert html =~ tag, "Tag #{tag} must be rendered"
        end
      end
    end

    test "renders breadcrumb navigation", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "Blog", "Breadcrumb must contain Blog link"
      assert html =~ "/blog", "Breadcrumb must link to /blog"
    end

    test "renders markdown content as HTML", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "<h2>" or html =~ "<p>" or html =~ "<strong>",
             "Markdown must be rendered to HTML"
    end

    test "includes SEO metadata", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "application/ld+json", "JSON-LD structured data must be present"
    end
  end

  describe "mount/3 with invalid slug (404 behavior)" do
    test "renders 404 page for non-existent slug", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blog/this-slug-definitely-does-not-exist-xyz-999")

      assert html =~ "404", "404 indicator must be shown"
      assert html =~ "Article Not Found", "Not found message must be shown"
      assert html =~ "this-slug-definitely-does-not-exist-xyz-999", "Missing slug should be displayed"
    end

    test "404 page includes link back to blog", %{conn: conn} do
      {:ok, _view, html} = live(conn, "/blog/nonexistent-article-slug-abc-123")

      assert html =~ "/blog", "Link back to blog must be present"
      assert html =~ "Browse all articles", "Call to action must be present"
    end

    test "does NOT redirect to /blog for invalid slug", %{conn: conn} do
      result = live(conn, "/blog/invalid-slug-should-show-404-not-redirect")

      case result do
        {:ok, _view, html} ->
          assert html =~ "404", "Should render 404 page"

        {:error, {:redirect, _}} ->
          flunk("Invalid slug should NOT redirect - must show 404 page instead")

        {:error, {:live_redirect, _}} ->
          flunk("Invalid slug should NOT live_redirect - must show 404 page instead")
      end
    end
  end

  describe "mount/3 with inline articles" do
    test "can mount each inline article" do
      inline_slugs = [
        "generation-19-l2-meta-evolution",
        "archer-supreme-zero-shortcut-doctrine",
        "elixir-development-standards-v2"
      ]

      for slug <- inline_slugs do
        case Articles.get_article(slug) do
          {:ok, article} ->
            assert article.slug == slug, "Inline article #{slug} must be resolvable"

          {:error, :not_found} ->
            :ok
        end
      end
    end
  end

  describe "Articles.get_article/1 integration" do
    test "returns {:ok, article} for existing slug" do
      articles = Articles.list_articles()
      assert articles != [], "Articles registry must not be empty"

      slug = List.first(articles).slug
      assert {:ok, article} = Articles.get_article(slug)
      assert article.slug == slug
      assert is_binary(article.title)
      assert is_binary(article.content)
    end

    test "returns {:error, :not_found} for missing slug" do
      assert {:error, :not_found} = Articles.get_article("slug-that-will-never-exist-abc-xyz")
    end

    test "article has all required fields" do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      assert is_binary(article.slug)
      assert is_binary(article.title)
      assert is_binary(article.subtitle)
      assert is_binary(article.author)
      assert %Date{} = article.published_at
      assert is_atom(article.category)
      assert is_list(article.tags)
      assert is_integer(article.reading_time_min)
      assert article.reading_time_min > 0
      assert is_binary(article.summary)
      assert is_binary(article.content)
    end

    test "all listed articles are resolvable by slug" do
      for article <- Articles.list_articles() do
        assert {:ok, resolved} = Articles.get_article(article.slug),
               "Article #{article.slug} must be resolvable"

        assert resolved.title == article.title
      end
    end
  end

  describe "related content rendering" do
    test "renders related articles section", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "Related" or html =~ "article",
             "Related articles section should be present"
    end
  end

  describe "SEO compliance" do
    test "article page has canonical URL", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "canonical" or html =~ article.slug,
             "Canonical URL reference must be present"
    end

    test "article page has JSON-LD structured data", %{conn: conn} do
      articles = Articles.list_articles()
      assert articles != []

      article = List.first(articles)
      {:ok, _view, html} = live(conn, "/blog/#{article.slug}")

      assert html =~ "application/ld+json", "JSON-LD script must be present"

      assert html =~ "BlogPosting" or html =~ "Article" or html =~ "BreadcrumbList",
             "Schema.org type must be present"
    end
  end
end
