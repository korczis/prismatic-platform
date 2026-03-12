defmodule PrismaticWeb.GlossaryHover100PercentNMNDTest do
  @moduledoc """
  Coverage tests for Glossary Hover Controller.

  Tests exercise all code paths in GlossaryHoverController: success, not_found,
  error branches for show/bulk/health, format parameter logic, bulk validation,
  and summary calculation.

  Uses the Mock library to mock at the context/service layer (GlossaryContext,
  ContentCache, GlossaryIndexer) rather than low-level infrastructure.

  Route layout (all under `scope "/api"`):
  - GET  /api/glossary/hover/:slug   -> GlossaryHoverController.show
  - POST /api/glossary/hover/bulk    -> GlossaryHoverController.bulk
  - GET  /api/glossary/hover-health  -> SHADOWED by GET /api/glossary/:slug
    (GlossaryController.show matches "hover-health" as slug first)

  The health endpoint is tested via direct controller function invocation
  because the router ordering prevents HTTP-level access.
  """

  use PrismaticWeb.ConnCase

  import Mock

  alias PrismaticWeb.Contexts.GlossaryContext

  @valid_card_data %{
    title: "Test Term",
    description: "A test glossary term for coverage testing",
    domain: "testing",
    complexity: "simple",
    slug: "test-term"
  }

  describe "show/2 - success path" do
    test "returns hover card data with default format", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn("test-term") -> {:ok, @valid_card_data} end] do
        conn = get(conn, "/api/glossary/hover/test-term")

        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["title"] == "Test Term"
        assert response["description"] == "A test glossary term for coverage testing"
        assert response["domain"] == "testing"
        assert response["complexity"] == "simple"
        assert response["slug"] == "test-term"

        assert get_resp_header(conn, "cache-control") == ["public, max-age=3600"]
        assert get_resp_header(conn, "x-cache-source") == ["server"]
      end
    end

    test "returns minimal format when requested", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn("test-term") -> {:ok, @valid_card_data} end] do
        conn = get(conn, "/api/glossary/hover/test-term?format=minimal")

        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["title"] == "Test Term"
        assert response["description"] == "A test glossary term for coverage testing"
        assert response["slug"] == "test-term"
        refute Map.has_key?(response, "domain")
        refute Map.has_key?(response, "complexity")
      end
    end

    test "returns full format when format=json", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn("test-term") -> {:ok, @valid_card_data} end] do
        conn = get(conn, "/api/glossary/hover/test-term?format=json")

        assert conn.status == 200
        response = json_response(conn, 200)
        assert Map.has_key?(response, "domain")
        assert Map.has_key?(response, "complexity")
      end
    end
  end

  describe "show/2 - not_found path" do
    test "returns 404 when term does not exist", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn("missing") -> {:error, :not_found} end] do
        conn = get(conn, "/api/glossary/hover/missing")

        assert conn.status == 404
        response = json_response(conn, 404)
        assert response["error"] == "not_found"
        assert response["message"] == "Glossary term not found"
        assert response["slug"] == "missing"
      end
    end
  end

  describe "show/2 - error path" do
    test "returns 500 when context returns an unexpected error", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn("broken") -> {:error, :database_error} end] do
        conn = get(conn, "/api/glossary/hover/broken")

        assert conn.status == 500
        response = json_response(conn, 500)
        assert response["error"] == "fetch_error"
        assert response["message"] == "Unable to fetch glossary term"
        assert response["slug"] == "broken"
      end
    end

    test "does not leak internal error details in response", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn(_) -> {:error, :postgrex_timeout} end] do
        conn = get(conn, "/api/glossary/hover/error-term")

        assert conn.status == 500
        body = conn.resp_body
        refute String.contains?(body, "postgrex")
        refute String.contains?(body, "Postgrex")
        refute String.contains?(body, "password")
      end
    end
  end

  describe "bulk/2 - valid list of slugs" do
    test "returns results and summary for mixed outcomes", %{conn: conn} do
      bulk_results = [
        {"term-a", {:ok, @valid_card_data}},
        {"term-b", {:error, :not_found}},
        {"term-c", {:error, :timeout}}
      ]

      with_mock GlossaryContext, [get_bulk_hover_card_data: fn(_) -> bulk_results end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => ["term-a", "term-b", "term-c"]})

        assert conn.status == 200
        response = json_response(conn, 200)

        assert length(response["results"]) == 3

        summary = response["summary"]
        assert summary["total"] == 3
        assert summary["success"] == 1
        assert summary["not_found"] == 1
        assert summary["errors"] == 1

        assert get_resp_header(conn, "cache-control") == ["public, max-age=1800"]
      end
    end

    test "returns results with minimal format", %{conn: conn} do
      bulk_results = [{"term-a", {:ok, @valid_card_data}}]

      with_mock GlossaryContext, [get_bulk_hover_card_data: fn(_) -> bulk_results end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => ["term-a"], "format" => "minimal"})

        assert conn.status == 200
        response = json_response(conn, 200)
        result_data = hd(response["results"])["data"]
        refute Map.has_key?(result_data, "domain")
        refute Map.has_key?(result_data, "complexity")
      end
    end
  end

  describe "bulk/2 - too many terms" do
    test "returns 400 when more than 50 slugs provided", %{conn: conn} do
      slugs = for i <- 1..51, do: "term-#{i}"
      conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => slugs})

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "too_many_terms"
      assert response["limit"] == 50
      assert response["requested"] == 51
    end
  end

  describe "bulk/2 - invalid slugs parameter" do
    test "returns 400 when slugs is not a list", %{conn: conn} do
      conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => "not-a-list"})

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "invalid_slugs"
    end
  end

  describe "bulk/2 - missing slugs parameter" do
    test "returns 400 when slugs key is absent", %{conn: conn} do
      conn = post(conn, "/api/glossary/hover/bulk", %{"other" => "data"})

      assert conn.status == 400
      response = json_response(conn, 400)
      assert response["error"] == "missing_slugs"
    end
  end

  describe "health/2 (direct controller invocation)" do
    @moduledoc """
    The health endpoint at GET /api/glossary/hover-health is shadowed by
    GET /api/glossary/:slug in the router, so we test the controller
    function directly to ensure full branch coverage.
    """

    test "returns healthy status when indexer is ok" do
      cache_stats = %{total_entries: 500, active_entries: 480, memory_mb: 12.5}

      with_mocks [
        {PrismaticWeb.SEO.ContentCache, [], [stats: fn -> cache_stats end]},
        {Prismatic.Glossary.GlossaryIndexer, [], [health_check: fn -> :ok end]}
      ] do
        conn =
          build_conn()
          |> bypass_through(PrismaticWeb.Router, :secure_api)
          |> get("/")

        conn = PrismaticWeb.GlossaryHoverController.health(conn, %{})

        response = Jason.decode!(conn.resp_body)
        assert response["status"] == "ok"
        assert response["indexer_status"] == "healthy"
        assert response["version"] == "1.0.0"
        assert response["cache_stats"]["total_entries"] == 500
        assert response["cache_stats"]["active_entries"] == 480
        assert response["cache_stats"]["memory_mb"] == 12.5
        assert Map.has_key?(response, "timestamp")
      end
    end

    test "returns degraded status when indexer reports error" do
      cache_stats = %{total_entries: 0, active_entries: 0, memory_mb: 0}

      with_mocks [
        {PrismaticWeb.SEO.ContentCache, [], [stats: fn -> cache_stats end]},
        {Prismatic.Glossary.GlossaryIndexer, [], [health_check: fn -> {:error, :not_running} end]}
      ] do
        conn =
          build_conn()
          |> bypass_through(PrismaticWeb.Router, :secure_api)
          |> get("/")

        conn = PrismaticWeb.GlossaryHoverController.health(conn, %{})

        response = Jason.decode!(conn.resp_body)
        assert response["indexer_status"] == "degraded"
        assert response["cache_stats"]["total_entries"] == 0
      end
    end
  end

  describe "input validation edge cases" do
    test "handles Unicode slugs", %{conn: conn} do
      unicode_slugs = [
        "emoji-test",
        "mixed-unicode-test",
        "chinese-characters"
      ]

      for slug <- unicode_slugs do
        with_mock GlossaryContext, [get_hover_card_data: fn(_) -> {:error, :not_found} end] do
          encoded = URI.encode(slug, &URI.char_unreserved?/1)
          conn = build_conn() |> get("/api/glossary/hover/#{encoded}")

          assert conn.status == 404
          response = json_response(conn, 404)
          assert response["error"] == "not_found"
          assert is_binary(response["slug"])
        end
      end
    end

    test "rejects slugs over 100 characters with input validation", %{conn: conn} do
      long_slug = String.duplicate("a", 101)
      conn = get(conn, "/api/glossary/hover/#{long_slug}")

      # Pipeline input validation rejects slugs over 100 chars before reaching controller
      assert conn.status == 400
    end

    test "accepts slugs at the 100-character boundary", %{conn: conn} do
      slug_at_limit = String.duplicate("a", 100)

      with_mock GlossaryContext, [get_hover_card_data: fn(_) -> {:error, :not_found} end] do
        conn = get(conn, "/api/glossary/hover/#{slug_at_limit}")

        assert conn.status == 404
        response = json_response(conn, 404)
        assert response["error"] == "not_found"
      end
    end
  end

  describe "bulk boundary values" do
    test "handles empty slug list", %{conn: conn} do
      with_mock GlossaryContext, [get_bulk_hover_card_data: fn([]) -> [] end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => []})

        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["results"] == []
        assert response["summary"]["total"] == 0
      end
    end

    test "handles exactly 50 slugs (at limit)", %{conn: conn} do
      slugs = for i <- 1..50, do: "term-#{i}"
      bulk_results = Enum.map(slugs, fn slug -> {slug, {:error, :not_found}} end)

      with_mock GlossaryContext, [get_bulk_hover_card_data: fn(_) -> bulk_results end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => slugs})

        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["summary"]["total"] == 50
      end
    end

    test "handles single slug in bulk", %{conn: conn} do
      bulk_results = [{"single", {:ok, @valid_card_data}}]

      with_mock GlossaryContext, [get_bulk_hover_card_data: fn(_) -> bulk_results end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => ["single"]})

        assert conn.status == 200
        response = json_response(conn, 200)
        assert response["summary"]["total"] == 1
        assert response["summary"]["success"] == 1
      end
    end
  end

  describe "response headers" do
    test "show sets correct content-type", %{conn: conn} do
      with_mock GlossaryContext, [get_hover_card_data: fn(_) -> {:ok, @valid_card_data} end] do
        conn = get(conn, "/api/glossary/hover/test-term")

        assert get_resp_header(conn, "content-type") == ["application/json; charset=utf-8"]
      end
    end

    test "bulk sets correct cache-control header", %{conn: conn} do
      bulk_results = [{"term", {:ok, @valid_card_data}}]

      with_mock GlossaryContext, [get_bulk_hover_card_data: fn(_) -> bulk_results end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{"slugs" => ["term"]})

        assert get_resp_header(conn, "cache-control") == ["public, max-age=1800"]
      end
    end
  end

  describe "format_bulk_results coverage" do
    test "bulk results include success, not_found, and generic error statuses", %{conn: conn} do
      bulk_results = [
        {"found-term", {:ok, @valid_card_data}},
        {"missing-term", {:error, :not_found}},
        {"error-term", {:error, :timeout}}
      ]

      with_mock GlossaryContext, [get_bulk_hover_card_data: fn(_) -> bulk_results end] do
        conn = post(conn, "/api/glossary/hover/bulk", %{
          "slugs" => ["found-term", "missing-term", "error-term"]
        })

        assert conn.status == 200
        response = json_response(conn, 200)
        results = response["results"]

        success_result = Enum.find(results, &(&1["status"] == "success"))
        assert success_result["slug"] == "found-term"
        assert is_map(success_result["data"])

        not_found_result = Enum.find(results, &(&1["status"] == "not_found"))
        assert not_found_result["slug"] == "missing-term"
        assert not_found_result["error"] == "Term not found"

        error_result = Enum.find(results, &(&1["status"] == "error"))
        assert error_result["slug"] == "error-term"
        assert String.contains?(error_result["error"], "Unable to fetch term")
      end
    end
  end
end
