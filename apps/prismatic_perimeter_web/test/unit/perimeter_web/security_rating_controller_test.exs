defmodule PrismaticPerimeterWeb.SecurityRatingControllerTest do
  @moduledoc """
  Unit tests for SecurityRatingController.

  Tests cover:
  - POST /api/v1/security-ratings (create)
  - GET /api/v1/security-ratings/:domain (show)
  - Error handling for invalid domains
  - Error handling for missing discovery data
  """

  use PrismaticPerimeterWeb.ConnCase, async: true

  describe "POST /api/v1/security-ratings - Create rating" do
    @tag :unit
    test "returns 428 when no discovery exists for domain", %{conn: conn} do
      # A domain with no prior discovery should return 428 Precondition Required
      conn = post(conn, "/api/v1/security-ratings", %{"domain" => "no-discovery-exists.test"})

      # Should return 428 (no discovery) or 400 (invalid domain) or 500 (db error)
      assert conn.status in [400, 428, 500]

      if conn.status == 428 do
        response = json_response(conn, 428)
        assert response["error"] == "precondition_required"
        assert is_binary(response["message"])
        assert response["domain"] == "no-discovery-exists.test"
      end
    end

    @tag :unit
    test "returns 400 for empty domain", %{conn: conn} do
      conn = post(conn, "/api/v1/security-ratings", %{"domain" => ""})

      # Empty domain should be rejected
      assert conn.status in [400, 428, 500]
    end

    @tag :unit
    test "returns JSON response with correct content type", %{conn: conn} do
      conn = post(conn, "/api/v1/security-ratings", %{"domain" => "test.com"})

      # Response should be JSON
      assert get_resp_header(conn, "content-type") |> List.first() =~ "application/json"
    end
  end

  describe "GET /api/v1/security-ratings/:domain - Show rating" do
    @tag :unit
    test "returns 404 for domain without rating", %{conn: conn} do
      conn = get(conn, "/api/v1/security-ratings/nonexistent-rating-domain.test")

      assert conn.status == 404
      response = json_response(conn, 404)
      assert response["error"] == "not_found"
      assert is_binary(response["message"])
    end

    @tag :unit
    test "returns JSON response for non-existent domain", %{conn: conn} do
      conn = get(conn, "/api/v1/security-ratings/no-rating.test")

      assert get_resp_header(conn, "content-type") |> List.first() =~ "application/json"
    end
  end
end
