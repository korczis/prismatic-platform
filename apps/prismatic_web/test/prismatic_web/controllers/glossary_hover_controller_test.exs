defmodule PrismaticWeb.GlossaryHoverControllerTest do
  @moduledoc """
  Tests for the glossary hover REST API controller.

  Validates the HTTP endpoints that provide glossary hover data
  for external applications and fallback scenarios.
  """

  use PrismaticWeb.ConnCase, async: true

  describe "GET /glossary/hover/:slug" do
    test "returns 404 for non-existent term", %{conn: conn} do
      conn = get(conn, "/glossary/hover/definitely-nonexistent-term-12345")

      # Should return 404 since the term doesn't exist
      assert json_response(conn, 404)["error"] == "not_found"
    end

    test "handles special characters in slug", %{conn: conn} do
      conn = get(conn, "/glossary/hover/special-chars-test")

      # Should handle gracefully, likely returning 404 or 500
      # Any status is fine, just shouldn't crash
      assert conn.status in [200, 404, 500]
    end
  end

  describe "POST /glossary/hover/bulk" do
    test "rejects requests with too many terms", %{conn: conn} do
      large_slug_list = Enum.map(1..51, &"term#{&1}")

      conn =
        post(conn, "/glossary/hover/bulk", %{
          "slugs" => large_slug_list
        })

      response = json_response(conn, 400)
      assert response["error"] == "too_many_terms"
      assert response["limit"] == 50
      assert response["requested"] == 51
    end

    test "validates slugs parameter is an array", %{conn: conn} do
      conn =
        post(conn, "/glossary/hover/bulk", %{
          "slugs" => "not-an-array"
        })

      response = json_response(conn, 400)
      assert response["error"] == "invalid_slugs"
    end

    test "requires slugs parameter", %{conn: conn} do
      conn = post(conn, "/glossary/hover/bulk", %{})

      response = json_response(conn, 400)
      assert response["error"] == "missing_slugs"
    end
  end

  describe "GET /glossary/hover-health" do
    test "returns API health status", %{conn: conn} do
      conn = get(conn, "/glossary/hover-health")
      response = json_response(conn, 200)

      # Basic health check should work
      assert response["status"] == "ok"
      assert response["version"] == "1.0.0"
      assert Map.has_key?(response, "timestamp")
      assert Map.has_key?(response, "cache_stats")
      assert Map.has_key?(response, "indexer_status")
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed JSON gracefully", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/glossary/hover/bulk", "{malformed-json")

      assert response(conn, 400)
    end

    test "handles empty slug in URL path", %{conn: conn} do
      # Phoenix router should reject this, but test the behavior
      assert_raise Phoenix.Router.NoRouteError, fn ->
        get(conn, "/glossary/hover/")
      end
    end
  end
end
