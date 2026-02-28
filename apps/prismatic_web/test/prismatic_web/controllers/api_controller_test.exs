defmodule PrismaticWeb.ApiControllerTest do
  use PrismaticWeb.ConnCase

  describe "health endpoint" do
    test "GET /api/health returns system health", %{conn: conn} do
      conn = get(conn, ~p"/api/health")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "timestamp")
      assert Map.has_key?(response, "adapters")
      assert Map.has_key?(response, "metrics")
      assert response["status"] == "healthy"
    end
  end

  describe "adapters endpoint" do
    test "GET /api/adapters returns adapter list", %{conn: conn} do
      conn = get(conn, ~p"/api/adapters")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Map.has_key?(response, "adapters")
      assert is_list(response["adapters"])
    end
  end

  describe "adapter health endpoint" do
    test "GET /api/adapters/:id/health returns adapter health for ets_cache", %{conn: conn} do
      conn = get(conn, ~p"/api/adapters/ets_cache/health")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Map.has_key?(response, "adapter_id")
      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "response_time")
      assert response["adapter_id"] == "ets_cache"
    end

    test "GET /api/adapters/:id/health returns 404 for unknown adapter", %{conn: conn} do
      conn = get(conn, ~p"/api/adapters/unknown_adapter/health")

      assert json_response(conn, 404)
      response = json_response(conn, 404)

      assert response["error"] == "Adapter not found"
    end
  end

  describe "metrics endpoint" do
    test "GET /api/metrics returns system metrics", %{conn: conn} do
      conn = get(conn, ~p"/api/metrics")

      assert json_response(conn, 200)
      response = json_response(conn, 200)

      assert Map.has_key?(response, "timestamp")
      assert Map.has_key?(response, "system")
      assert Map.has_key?(response, "adapters")
      assert Map.has_key?(response, "storage")
    end
  end
end
