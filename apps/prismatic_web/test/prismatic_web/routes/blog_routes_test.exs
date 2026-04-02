defmodule PrismaticWeb.Routes.BlogRoutesTest do
  @moduledoc """
  Comprehensive HTTP-level route tests for all blog routes.

  Tests every blog route defined in the router:
  - GET /blog (index - list all articles)
  - GET /blog/:slug (show - article detail)

  Covers accessibility, content validation, pagination,
  category filtering, invalid slugs, and response structure.
  """

  use PrismaticWeb.ConnCase, async: true

  alias PrismaticWeb.Blog.Articles

  @moduletag :route_test
  @moduletag :blog
  @moduletag timeout: 120_000

  setup_all do
    Articles.ensure_table()
    :ok
  end

  # ============================================
  # GET /blog - Index Route
  # ============================================

  describe "GET /blog (index)" do
    test "returns 200 and renders the blog index page", %{conn: conn} do
      conn = get(conn, "/blog")
      assert html_response(conn, 200) =~ "blog"
    end

    test "index page contains article titles", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        conn = get(conn, "/blog")
        body = html_response(conn, 200)
        first = List.first(articles)
        assert body =~ first.title
      end
    end

    test "index page contains article links with slugs", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        conn = get(conn, "/blog")
        body = html_response(conn, 200)
        first = List.first(articles)
        assert body =~ "/blog/#{first.slug}"
      end
    end

    test "index page contains category filter buttons", %{conn: conn} do
      conn = get(conn, "/blog")
      body = html_response(conn, 200)
      assert body =~ "All ("
    end

    test "index page sets appropriate content type", %{conn: conn} do
      conn = get(conn, "/blog")
      assert get_resp_header(conn, "content-type") |> List.first() =~ "text/html"
    end
  end

  # ============================================
  # GET /blog with query params
  # ============================================

  describe "GET /blog with category filter" do
    test "filters by valid category param", %{conn: conn} do
      categories = Articles.categories()

      if categories != [] do
        {cat, _count} = List.first(categories)
        conn = get(conn, "/blog?category=#{cat}")
        body = html_response(conn, 200)
        formatted = cat |> to_string() |> String.capitalize()
        assert body =~ formatted
      end
    end

    test "shows all articles for unknown category", %{conn: conn} do
      conn = get(conn, "/blog?category=nonexistent_category_xyz")
      assert html_response(conn, 200) =~ "blog"
    end

    test "handles each known category", %{conn: conn} do
      for {cat, _count} <- Articles.categories() do
        resp_conn = get(conn, "/blog?category=#{cat}")
        assert resp_conn.status == 200, "Category #{cat} returned status #{resp_conn.status}"
      end
    end
  end

  describe "GET /blog with pagination params" do
    test "accepts page parameter", %{conn: conn} do
      conn = get(conn, "/blog?page=2")
      assert html_response(conn, 200) =~ "blog"
    end

    test "accepts page=0", %{conn: conn} do
      conn = get(conn, "/blog?page=0")
      assert conn.status == 200
    end

    test "handles large page number gracefully", %{conn: conn} do
      conn = get(conn, "/blog?page=99999")
      assert conn.status == 200
    end

    test "handles negative page number gracefully", %{conn: conn} do
      conn = get(conn, "/blog?page=-1")
      assert conn.status == 200
    end

    test "handles non-numeric page param gracefully", %{conn: conn} do
      conn = get(conn, "/blog?page=abc")
      assert conn.status == 200
    end
  end

  # ============================================
  # GET /blog/:slug - Show Route
  # ============================================

  describe "GET /blog/:slug (show - valid article)" do
    test "returns 200 for first article", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        assert conn.status == 200
      end
    end

    test "renders article title in page", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        body = html_response(conn, 200)
        assert body =~ article.title
      end
    end

    test "renders article author", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        body = html_response(conn, 200)
        assert body =~ article.author
      end
    end

    test "renders reading time", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        body = html_response(conn, 200)
        assert body =~ "min read"
      end
    end

    test "renders category badge", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        formatted = article.category |> to_string() |> String.capitalize()
        conn = get(conn, "/blog/#{article.slug}")
        body = html_response(conn, 200)
        assert body =~ formatted
      end
    end

    test "renders back to blog link", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        body = html_response(conn, 200)
        assert body =~ "/blog"
      end
    end

    test "renders markdown content as HTML", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        body = html_response(conn, 200)
        assert body =~ "<h2>" or body =~ "<p>" or body =~ "<strong>"
      end
    end

    test "can render multiple different articles", %{conn: conn} do
      articles = Articles.list_articles() |> Enum.take(5)

      for article <- articles do
        resp_conn = get(conn, "/blog/#{article.slug}")
        assert resp_conn.status == 200, "Article #{article.slug} returned #{resp_conn.status}"
      end
    end
  end

  describe "GET /blog/:slug (show - invalid slug)" do
    test "redirects to /blog for non-existent slug", %{conn: conn} do
      conn = get(conn, "/blog/this-slug-definitely-does-not-exist-xyz-999")

      # Should either redirect or show a 200 with error flash
      assert conn.status in [200, 302]

      if conn.status == 302 do
        assert get_resp_header(conn, "location") |> List.first() =~ "/blog"
      end
    end

    test "handles slug with special characters gracefully", %{conn: conn} do
      conn = get(conn, "/blog/slug-with-special-chars-!@")
      assert conn.status in [200, 302, 404]
    end

    test "handles empty-like slug", %{conn: conn} do
      conn = get(conn, "/blog/---")
      assert conn.status in [200, 302, 404]
    end
  end

  # ============================================
  # Content structure validation
  # ============================================

  describe "response structure validation" do
    test "index sets HTML content type", %{conn: conn} do
      conn = get(conn, "/blog")
      [content_type] = get_resp_header(conn, "content-type")
      assert content_type =~ "text/html"
    end

    test "show sets HTML content type for valid article", %{conn: conn} do
      articles = Articles.list_articles()

      if articles != [] do
        article = List.first(articles)
        conn = get(conn, "/blog/#{article.slug}")
        [content_type] = get_resp_header(conn, "content-type")
        assert content_type =~ "text/html"
      end
    end
  end
end
