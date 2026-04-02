defmodule PrismaticApi.Routes.BlogApiRoutesTest do
  @moduledoc """
  Comprehensive HTTP-level route tests for all blog API endpoints.

  Tests every blog route defined in the PrismaticApi router:
  - GET /api/v1/blog/articles (list with pagination and category filter)
  - GET /api/v1/blog/articles/search?q=... (full-text search)
  - GET /api/v1/blog/articles/meta (blog metadata)
  - GET /api/v1/blog/articles/:slug (single article by slug)

  Validates JSON response envelope structure, pagination, error handling,
  and serialization correctness.
  """

  use PrismaticApi.ConnCase, async: true

  alias PrismaticWeb.Blog.Articles

  @moduletag :route_test
  @moduletag :blog_api
  @moduletag timeout: 120_000

  setup_all do
    Articles.ensure_table()
    :ok
  end

  # ============================================
  # GET /api/v1/blog/articles - List Articles
  # ============================================

  describe "GET /api/v1/blog/articles" do
    test "returns 200 with JSON envelope", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert is_map(body["data"])
    end

    test "returns articles list in data", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles")
      body = json_response(conn, 200)
      assert is_list(body["data"]["articles"])
      assert body["data"]["total"] >= 1
    end

    test "returns default pagination params", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles")
      body = json_response(conn, 200)
      assert body["data"]["page"] == 0
      assert body["data"]["per_page"] == 12
    end

    test "articles have expected fields", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles")
      body = json_response(conn, 200)
      articles = body["data"]["articles"]

      if articles != [] do
        article = List.first(articles)
        assert is_binary(article["slug"])
        assert is_binary(article["title"])
        assert is_binary(article["author"])
        assert is_binary(article["published_at"])
        assert is_binary(article["category"])
        assert is_list(article["tags"])
        assert is_integer(article["reading_time_min"])
        assert is_binary(article["summary"])
      end
    end

    test "respects per_page parameter", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles?per_page=3")
      body = json_response(conn, 200)
      assert length(body["data"]["articles"]) <= 3
      assert body["data"]["per_page"] == 3
    end

    test "respects page parameter", %{conn: conn} do
      page0 = get(conn, "/api/v1/blog/articles?per_page=5&page=0") |> json_response(200)
      page1 = get(conn, "/api/v1/blog/articles?per_page=5&page=1") |> json_response(200)

      page0_slugs = Enum.map(page0["data"]["articles"], & &1["slug"])
      page1_slugs = Enum.map(page1["data"]["articles"], & &1["slug"])

      assert MapSet.disjoint?(MapSet.new(page0_slugs), MapSet.new(page1_slugs)),
             "Page 0 and page 1 should have different articles"
    end

    test "caps per_page at 100", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles?per_page=500")
      body = json_response(conn, 200)
      assert length(body["data"]["articles"]) <= 100
    end

    test "handles non-numeric page param gracefully", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles?page=abc")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert body["data"]["page"] == 0
    end

    test "handles negative page param gracefully", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles?page=-5")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert body["data"]["page"] == 0
    end
  end

  describe "GET /api/v1/blog/articles with category filter" do
    test "filters by valid category", %{conn: conn} do
      categories = Articles.categories()

      if categories != [] do
        {cat, _count} = List.first(categories)
        conn = get(conn, "/api/v1/blog/articles?category=#{cat}")
        body = json_response(conn, 200)
        assert body["ok"] == true

        for article <- body["data"]["articles"] do
          assert article["category"] == to_string(cat)
        end
      end
    end

    test "returns empty list for nonexistent category", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles?category=nonexistent_xyz_999")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert body["data"]["articles"] == []
      assert body["data"]["total"] == 0
    end

    test "each known category returns matching articles", %{conn: conn} do
      for {cat, expected_count} <- Articles.categories() do
        resp =
          get(conn, "/api/v1/blog/articles?category=#{cat}&per_page=100") |> json_response(200)

        assert resp["data"]["total"] == expected_count,
               "Category #{cat}: expected #{expected_count}, got #{resp["data"]["total"]}"
      end
    end
  end

  # ============================================
  # GET /api/v1/blog/articles/:slug - Show Article
  # ============================================

  describe "GET /api/v1/blog/articles/:slug" do
    test "returns 200 with full article for valid slug", %{conn: conn} do
      [first | _] = Articles.list_articles()
      conn = get(conn, "/api/v1/blog/articles/#{first.slug}")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert body["data"]["article"]["slug"] == first.slug
      assert body["data"]["article"]["title"] == first.title
    end

    test "includes content field in article", %{conn: conn} do
      [first | _] = Articles.list_articles()
      conn = get(conn, "/api/v1/blog/articles/#{first.slug}")
      body = json_response(conn, 200)
      assert is_binary(body["data"]["article"]["content"])
      assert byte_size(body["data"]["article"]["content"]) > 0
    end

    test "includes related articles", %{conn: conn} do
      [first | _] = Articles.list_articles()
      conn = get(conn, "/api/v1/blog/articles/#{first.slug}")
      body = json_response(conn, 200)
      assert is_list(body["data"]["related"])
    end

    test "related articles have summary fields", %{conn: conn} do
      [first | _] = Articles.list_articles()
      conn = get(conn, "/api/v1/blog/articles/#{first.slug}")
      body = json_response(conn, 200)
      related = body["data"]["related"]

      if related != [] do
        rel = List.first(related)
        assert is_binary(rel["slug"])
        assert is_binary(rel["title"])
        assert is_binary(rel["summary"])
      end
    end

    test "returns 404 for non-existent slug", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/this-slug-does-not-exist-xyz-999")
      body = json_response(conn, 404)
      assert body["ok"] == false
      assert body["error"] =~ "not found"
    end

    test "404 response includes the requested slug", %{conn: conn} do
      missing = "missing-article-abc-123"
      conn = get(conn, "/api/v1/blog/articles/#{missing}")
      body = json_response(conn, 404)
      assert body["slug"] == missing
    end

    test "can fetch multiple different articles", %{conn: conn} do
      articles = Articles.list_articles() |> Enum.take(5)

      for article <- articles do
        resp = get(conn, "/api/v1/blog/articles/#{article.slug}") |> json_response(200)
        assert resp["data"]["article"]["slug"] == article.slug
      end
    end

    test "article serialization includes all expected fields", %{conn: conn} do
      [first | _] = Articles.list_articles()
      conn = get(conn, "/api/v1/blog/articles/#{first.slug}")
      body = json_response(conn, 200)
      article = body["data"]["article"]

      assert Map.has_key?(article, "slug")
      assert Map.has_key?(article, "title")
      assert Map.has_key?(article, "subtitle")
      assert Map.has_key?(article, "author")
      assert Map.has_key?(article, "published_at")
      assert Map.has_key?(article, "category")
      assert Map.has_key?(article, "tags")
      assert Map.has_key?(article, "reading_time_min")
      assert Map.has_key?(article, "summary")
      assert Map.has_key?(article, "content")
      assert Map.has_key?(article, "related_glossary")
      assert Map.has_key?(article, "related_academy")
      assert Map.has_key?(article, "related_labs")
    end
  end

  # ============================================
  # GET /api/v1/blog/articles/search - Search
  # ============================================

  describe "GET /api/v1/blog/articles/search" do
    test "returns results for matching query", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/search?q=Elixir")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert is_list(body["data"]["articles"])
      assert body["data"]["count"] >= 1
      assert body["data"]["query"] == "Elixir"
    end

    test "returns empty results for non-matching query", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/search?q=zzz_no_match_xyz_999")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert body["data"]["articles"] == []
      assert body["data"]["count"] == 0
    end

    test "returns 400 when q param is missing", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/search")
      body = json_response(conn, 400)
      assert body["ok"] == false
      assert body["error"] =~ "Missing required parameter"
    end

    test "returns 400 for empty q param", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/search?q=")
      body = json_response(conn, 400)
      assert body["ok"] == false
    end

    test "search results have summary fields", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/search?q=Elixir")
      body = json_response(conn, 200)
      articles = body["data"]["articles"]

      if articles != [] do
        article = List.first(articles)
        assert is_binary(article["slug"])
        assert is_binary(article["title"])
        assert is_binary(article["summary"])
        assert is_binary(article["category"])
      end
    end

    test "search is case-insensitive", %{conn: conn} do
      upper = get(conn, "/api/v1/blog/articles/search?q=ELIXIR") |> json_response(200)
      lower = get(conn, "/api/v1/blog/articles/search?q=elixir") |> json_response(200)

      assert upper["data"]["count"] == lower["data"]["count"],
             "Search should be case-insensitive"
    end
  end

  # ============================================
  # GET /api/v1/blog/articles/meta - Metadata
  # ============================================

  describe "GET /api/v1/blog/articles/meta" do
    test "returns 200 with metadata envelope", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/meta")
      body = json_response(conn, 200)
      assert body["ok"] == true
      assert is_map(body["data"])
    end

    test "includes total article count", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/meta")
      body = json_response(conn, 200)
      assert is_integer(body["data"]["total"])
      assert body["data"]["total"] >= 1
    end

    test "includes categories with counts", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/meta")
      body = json_response(conn, 200)
      categories = body["data"]["categories"]
      assert is_list(categories)
      assert length(categories) >= 1

      for cat <- categories do
        assert is_binary(cat["name"])
        assert is_integer(cat["count"])
        assert cat["count"] > 0
      end
    end

    test "includes tags list", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/meta")
      body = json_response(conn, 200)
      tags = body["data"]["tags"]
      assert is_list(tags)
      assert length(tags) >= 1
    end

    test "category counts sum to total", %{conn: conn} do
      conn = get(conn, "/api/v1/blog/articles/meta")
      body = json_response(conn, 200)
      total = body["data"]["total"]
      cat_sum = Enum.reduce(body["data"]["categories"], 0, fn cat, acc -> acc + cat["count"] end)
      assert cat_sum == total, "Category counts (#{cat_sum}) should sum to total (#{total})"
    end

    test "categories match known set", %{conn: conn} do
      known =
        ~w(evolution engineering architecture intelligence security tutorial product deep_dive announcement)

      conn = get(conn, "/api/v1/blog/articles/meta")
      body = json_response(conn, 200)

      for cat <- body["data"]["categories"] do
        assert cat["name"] in known,
               "Unexpected category: #{cat["name"]}"
      end
    end
  end

  # ============================================
  # JSON response structure validation
  # ============================================

  describe "response structure" do
    test "all endpoints return application/json content type", %{conn: conn} do
      paths = [
        "/api/v1/blog/articles",
        "/api/v1/blog/articles/meta",
        "/api/v1/blog/articles/search?q=test"
      ]

      for path <- paths do
        resp_conn = get(conn, path)
        [content_type] = get_resp_header(resp_conn, "content-type")
        assert content_type =~ "application/json", "#{path} should return JSON"
      end
    end

    test "all successful responses have ok=true", %{conn: conn} do
      [first | _] = Articles.list_articles()

      paths = [
        "/api/v1/blog/articles",
        "/api/v1/blog/articles/#{first.slug}",
        "/api/v1/blog/articles/meta",
        "/api/v1/blog/articles/search?q=Elixir"
      ]

      for path <- paths do
        body = get(conn, path) |> json_response(200)
        assert body["ok"] == true, "#{path} should return ok=true"
      end
    end

    test "error responses have ok=false", %{conn: conn} do
      body = get(conn, "/api/v1/blog/articles/nonexistent-slug-xyz") |> json_response(404)
      assert body["ok"] == false
    end
  end
end
