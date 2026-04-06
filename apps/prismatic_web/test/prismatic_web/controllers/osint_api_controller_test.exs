defmodule PrismaticWeb.OsintApiControllerTest do
  @moduledoc """
  Tests for PrismaticWeb.OsintApiController - OSINT report REST API endpoints.
  """

  use PrismaticWeb.ConnCase, async: true

  describe "GET /api/osint/reports" do
    test "returns reports list with pagination", %{conn: conn} do
      conn = get(conn, ~p"/api/osint/reports")

      response = json_response(conn, 200)
      assert Map.has_key?(response, "reports")
      assert Map.has_key?(response, "pagination")

      pagination = response["pagination"]
      assert is_integer(pagination["page"])
      assert is_integer(pagination["per_page"])
      assert is_integer(pagination["total_count"])
    end

    test "accepts page and per_page params", %{conn: conn} do
      conn = get(conn, ~p"/api/osint/reports", %{"page" => "2", "per_page" => "5"})

      response = json_response(conn, 200)
      assert response["pagination"]["page"] == 2
      assert response["pagination"]["per_page"] == 5
    end
  end

  describe "GET /api/osint/reports/:id" do
    test "returns 404 for non-existent report", %{conn: conn} do
      conn = get(conn, ~p"/api/osint/reports/nonexistent-id-12345")

      assert %{"error" => "Report not found"} = json_response(conn, 404)
    end
  end
end
