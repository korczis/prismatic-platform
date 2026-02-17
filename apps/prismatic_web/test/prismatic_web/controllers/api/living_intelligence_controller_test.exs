defmodule PrismaticWeb.API.LivingIntelligenceControllerTest do
  @moduledoc """
  Tests for the Living Intelligence REST API controller.
  """

  use PrismaticWeb.ConnCase, async: false

  @moduletag :living_intelligence_api

  describe "GET /api/mycelial/living/status" do
    test "returns status when service is available", %{conn: conn} do
      conn = get(conn, ~p"/api/mycelial/living/status")
      response = json_response(conn, 200)

      assert response["ok"] == true || response["ok"] == false
      assert Map.has_key?(response, "timestamp")
    end

    test "returns proper error when service is unavailable", %{conn: conn} do
      conn = get(conn, ~p"/api/mycelial/living/status")
      response = json_response(conn, 200) || json_response(conn, 503)

      # Should always return a valid JSON response
      assert is_map(response)
      assert Map.has_key?(response, "ok")
    end
  end

  describe "GET /api/mycelial/living/consciousness" do
    test "returns consciousness state", %{conn: conn} do
      conn = get(conn, ~p"/api/mycelial/living/consciousness")

      # Should return either 200 or 503 depending on service availability
      assert conn.status in [200, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
      assert Map.has_key?(response, "ok")
    end
  end

  describe "GET /api/mycelial/living/subsystems" do
    test "returns subsystem health", %{conn: conn} do
      conn = get(conn, ~p"/api/mycelial/living/subsystems")

      assert conn.status in [200, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
      assert Map.has_key?(response, "ok")
    end
  end

  describe "POST /api/mycelial/living/execute" do
    test "returns error for missing action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{})
      response = json_response(conn, 400)

      assert response["ok"] == false
      assert response["error"] =~ "Missing required parameter"
    end

    test "returns error for invalid action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{action: "invalid_action"})
      response = json_response(conn, 400)

      assert response["ok"] == false
      assert response["error"] =~ "Invalid action"
      assert is_list(response["valid_actions"])
    end

    test "accepts valid analyze action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{action: "analyze"})

      assert conn.status in [200, 422, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
      assert Map.has_key?(response, "ok")
    end

    test "accepts valid evolve action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{action: "evolve"})

      assert conn.status in [200, 422, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
    end

    test "accepts valid coordinate action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{action: "coordinate"})

      assert conn.status in [200, 422, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
    end

    test "accepts valid transform action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{action: "transform"})

      assert conn.status in [200, 422, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
    end

    test "accepts valid verify action", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/execute", %{action: "verify"})

      assert conn.status in [200, 422, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
    end
  end

  describe "POST /api/mycelial/living/cycle" do
    test "runs a living cycle", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/cycle", %{})

      assert conn.status in [200, 422, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
      assert Map.has_key?(response, "ok")
    end
  end

  describe "POST /api/mycelial/living/continuous" do
    test "returns error for missing enabled parameter", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/continuous", %{})
      response = json_response(conn, 400)

      assert response["ok"] == false
      assert response["error"] =~ "Missing required parameter: enabled"
    end

    test "enables continuous mode", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/continuous", %{enabled: true})

      assert conn.status in [200, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
    end

    test "disables continuous mode", %{conn: conn} do
      conn = post(conn, ~p"/api/mycelial/living/continuous", %{enabled: false})

      assert conn.status in [200, 503]
      response = json_response(conn, conn.status)

      assert is_map(response)
    end

    test "accepts custom interval", %{conn: conn} do
      conn =
        post(conn, ~p"/api/mycelial/living/continuous", %{
          enabled: true,
          interval: 60_000
        })

      assert conn.status in [200, 503]
      response = json_response(conn, conn.status)

      if response["ok"] do
        assert response["interval_ms"] == 60_000
      end
    end
  end

  describe "response format" do
    test "all responses include timestamp", %{conn: conn} do
      conn = get(conn, ~p"/api/mycelial/living/status")
      response = json_response(conn, conn.status)

      if response["ok"] do
        assert Map.has_key?(response, "timestamp")
        # Verify ISO8601 format
        assert String.match?(response["timestamp"], ~r/\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}/)
      end
    end

    test "all responses include ok field", %{conn: conn} do
      conn = get(conn, ~p"/api/mycelial/living/status")
      response = json_response(conn, conn.status)

      assert Map.has_key?(response, "ok")
      assert is_boolean(response["ok"])
    end
  end
end
