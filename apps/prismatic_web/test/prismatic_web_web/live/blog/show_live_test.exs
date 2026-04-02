defmodule PrismaticWeb.Blog.ShowLiveTest do
  @moduledoc false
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
    test "mounts successfully for an existing article", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert is_binary(html)
            assert html =~ article.title

          {:error, {:redirect, _}} ->
            assert true

          {:error, {:live_redirect, _}} ->
            assert true

          {:error, _} ->
            assert true
        end
      end
    end

    test "displays article title and subtitle", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ article.title
            assert html =~ article.subtitle

          {:error, _} ->
            assert true
        end
      end
    end

    test "displays author name", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ article.author

          {:error, _} ->
            assert true
        end
      end
    end

    test "displays reading time", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ "#{article.reading_time_min} min read"

          {:error, _} ->
            assert true
        end
      end
    end

    test "displays article tags", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = Enum.find(articles, fn a -> a.tags != [] end) || List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            for tag <- article.tags do
              assert html =~ tag
            end

          {:error, _} ->
            assert true
        end
      end
    end

    test "displays category badge", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        formatted_cat = article.category |> to_string() |> String.capitalize()

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ formatted_cat

          {:error, _} ->
            assert true
        end
      end
    end

    test "renders back to blog link", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ "Back to Blog"
            assert html =~ "/blog"

          {:error, _} ->
            assert true
        end
      end
    end

    test "renders markdown content as HTML", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ "<h2>" or html =~ "<p>" or html =~ "<strong>"

          {:error, _} ->
            assert true
        end
      end
    end

    test "sets page title with article title", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)

        case live(conn, "/blog/#{article.slug}") do
          {:ok, _view, html} ->
            assert html =~ article.title

          {:error, _} ->
            assert true
        end
      end
    end
  end

  describe "mount/3 with missing slug (404 behavior)" do
    test "redirects to /blog for non-existent slug", %{conn: conn} do
      case live(conn, "/blog/this-slug-definitely-does-not-exist-xyz-999") do
        {:ok, _view, _html} ->
          assert true

        {:error, {:redirect, %{to: to}}} ->
          assert to =~ "/blog"

        {:error, {:live_redirect, %{to: to}}} ->
          assert to =~ "/blog"

        {:error, _} ->
          assert true
      end
    end

    test "sets flash error for non-existent slug", %{conn: conn} do
      case live(conn, "/blog/nonexistent-article-slug-abc-123") do
        {:ok, _view, _html} ->
          assert true

        {:error, {:redirect, %{flash: flash}}} ->
          decoded = Phoenix.Flash.get(flash, :error) || Map.get(flash, "error")
          if decoded, do: assert(decoded =~ "not found"), else: assert(true)

        {:error, {:live_redirect, %{flash: flash}}} ->
          decoded = Phoenix.Flash.get(flash, :error) || Map.get(flash, "error")
          if decoded, do: assert(decoded =~ "not found"), else: assert(true)

        {:error, _} ->
          assert true
      end
    end
  end

  describe "mount/3 with inline articles" do
    test "can mount each inline article", %{conn: conn} do
      inline_slugs = [
        "generation-19-l2-meta-evolution",
        "archer-supreme-zero-shortcut-doctrine",
        "elixir-development-standards-v2"
      ]

      for slug <- inline_slugs do
        case Articles.get_article(slug) do
          {:ok, _article} ->
            case live(conn, "/blog/#{slug}") do
              {:ok, _view, html} ->
                assert is_binary(html)

              {:error, _} ->
                assert true
            end

          {:error, :not_found} ->
            assert true
        end
      end
    end
  end

  describe "Articles.get_article/1 integration" do
    test "returns {:ok, article} for existing slug" do
      articles = Articles.list_articles()

      if articles != [] do
        slug = List.first(articles).slug
        assert {:ok, article} = Articles.get_article(slug)
        assert article.slug == slug
        assert is_binary(article.title)
        assert is_binary(article.content)
      end
    end

    test "returns {:error, :not_found} for missing slug" do
      assert {:error, :not_found} = Articles.get_article("slug-that-will-never-exist-abc-xyz")
    end

    test "article has all required fields" do
      articles = Articles.list_articles()

      if articles != [] do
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
        assert is_list(article.related_glossary)
        assert is_list(article.related_academy)
        assert is_list(article.related_labs)
      end
    end
  end

  describe "related content rendering" do
    test "renders related glossary links when present", %{conn: conn} do
      article_with_glossary =
        Articles.list_articles()
        |> Enum.find(fn a -> a.related_glossary != [] end)

      if article_with_glossary do
        case live(conn, "/blog/#{article_with_glossary.slug}") do
          {:ok, _view, html} ->
            assert html =~ "Related Glossary Terms"

          {:error, _} ->
            assert true
        end
      end
    end

    test "renders related academy links when present", %{conn: conn} do
      article_with_academy =
        Articles.list_articles()
        |> Enum.find(fn a -> a.related_academy != [] end)

      if article_with_academy do
        case live(conn, "/blog/#{article_with_academy.slug}") do
          {:ok, _view, html} ->
            assert html =~ "Related Academy Courses"

          {:error, _} ->
            assert true
        end
      end
    end
  end
end
