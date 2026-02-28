defmodule PrismaticPerimeterWeb.HealthControllerDetailedTest do
  @moduledoc """
  Detailed unit tests for HealthController.

  Tests cover:
  - Response structure validation
  - JSON content type enforcement
  - Health check status field values
  - Timestamp format
  """

  use PrismaticPerimeterWeb.ConnCase, async: true

  describe "GET /health" do
    @tag :unit
    test "returns JSON response", %{conn: conn} do
      conn = get(conn, "/health")

      assert get_resp_header(conn, "content-type") |> List.first() =~ "application/json"
    end

    @tag :unit
    test "returns 200 or 503 status code only", %{conn: conn} do
      conn = get(conn, "/health")

      assert conn.status in [200, 503]
    end

    @tag :unit
    test "response contains required fields", %{conn: conn} do
      conn = get(conn, "/health")
      response = json_response(conn, conn.status)

      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "service")
      assert Map.has_key?(response, "database")
      assert Map.has_key?(response, "timestamp")
    end

    @tag :unit
    test "service field is prismatic_perimeter", %{conn: conn} do
      conn = get(conn, "/health")
      response = json_response(conn, conn.status)

      assert response["service"] == "prismatic_perimeter"
    end

    @tag :unit
    test "status field is healthy or degraded", %{conn: conn} do
      conn = get(conn, "/health")
      response = json_response(conn, conn.status)

      assert response["status"] in ["healthy", "degraded"]
    end

    @tag :unit
    test "database field is connected or unavailable", %{conn: conn} do
      conn = get(conn, "/health")
      response = json_response(conn, conn.status)

      assert response["database"] in ["connected", "unavailable"]
    end

    @tag :unit
    test "timestamp is valid ISO 8601 format", %{conn: conn} do
      conn = get(conn, "/health")
      response = json_response(conn, conn.status)

      timestamp = response["timestamp"]
      assert is_binary(timestamp)
      # Should parse as valid datetime
      assert {:ok, _, _} = DateTime.from_iso8601(timestamp)
    end

    @tag :unit
    test "200 response means database connected", %{conn: conn} do
      conn = get(conn, "/health")

      if conn.status == 200 do
        response = json_response(conn, 200)
        assert response["status"] == "healthy"
        assert response["database"] == "connected"
      end
    end

    @tag :unit
    test "503 response means database unavailable", %{conn: conn} do
      conn = get(conn, "/health")

      if conn.status == 503 do
        response = json_response(conn, 503)
        assert response["status"] == "degraded"
        assert response["database"] == "unavailable"
      end
    end
  end
end
