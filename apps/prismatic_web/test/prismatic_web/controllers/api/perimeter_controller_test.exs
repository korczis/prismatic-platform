defmodule PrismaticWeb.API.PerimeterControllerTest do
  @moduledoc """
  Tests for Prismatic Perimeter API health and authentication endpoints.

  Tests verify:
  - Health endpoint functionality
  - Authentication flow (dev bypass mode)
  - API response format

  Note: Full endpoint testing requires the PrismaticPerimeter application
  to be running with all GenServers. These tests focus on the health
  endpoint and auth which don't require the full backend.
  """

  use PrismaticWeb.ConnCase, async: false

  setup do
    # Enable auth bypass for testing
    Application.put_env(:prismatic_web, :env, :test)
    Application.put_env(:prismatic_cer, :skip_api_auth, true)

    on_exit(fn ->
      Application.delete_env(:prismatic_web, :env)
      Application.delete_env(:prismatic_cer, :skip_api_auth)
    end)

    :ok
  end

  setup %{conn: conn} do
    conn =
      conn
      |> put_req_header("content-type", "application/json")
      |> put_req_header("accept", "application/json")

    {:ok, conn: conn}
  end

  describe "GET /api/perimeter/health" do
    test "returns health status", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")

      assert %{
               "status" => "ok",
               "service" => "prismatic-perimeter",
               "version" => "1.0.0"
             } = json_response(conn, 200)
    end

    test "health endpoint returns proper JSON structure", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")
      response = json_response(conn, 200)

      assert Map.has_key?(response, "status")
      assert Map.has_key?(response, "service")
      assert Map.has_key?(response, "version")
      assert Map.has_key?(response, "timestamp")
    end
  end

  describe "authentication bypass in test mode" do
    test "health requests pass through with dev auth bypass enabled", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")
      # Should NOT get 401 Unauthorized
      refute conn.status == 401
      assert conn.status == 200
    end
  end

  describe "API versioning" do
    test "health endpoint returns version 1.0.0", %{conn: conn} do
      conn = get(conn, ~p"/api/perimeter/health")
      response = json_response(conn, 200)

      assert response["version"] == "1.0.0"
    end
  end
end
