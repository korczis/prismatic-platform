defmodule PrismaticWeb.Regression.AcademyWebSocketTest do
  @moduledoc """
  Academy WebSocket Regression Test - Verifies WebSocket Fix

  Context: The Academy dashboard JavaScript was calling non-existent API endpoints,
  causing 404 errors that disrupted the WebSocket/LiveView connection.

  Fix: Added missing API endpoints with proper error handling and fallback data.
  """

  use PrismaticWeb.ConnCase, async: false

  describe "Academy WebSocket API Regression Tests" do
    test "get_interconnections endpoint exists and returns valid data", %{conn: conn} do
      # This endpoint was missing, causing 404 errors in academy_dashboard.js:38
      conn = get(conn, ~p"/api/v1/academy/get_interconnections")

      assert %{
               "total_count" => total_count,
               "recommendations" => recommendations,
               "_demo" => demo_flag
             } = json_response(conn, 200)

      assert is_integer(total_count)
      assert is_list(recommendations)
      assert is_boolean(demo_flag)
      assert total_count >= 0
    end

    test "get_recommendations endpoint exists and returns valid data", %{conn: conn} do
      # This endpoint was missing, causing 404 errors in academy_dashboard.js:68
      conn = get(conn, ~p"/api/v1/academy/get_recommendations?user_id=current")

      assert %{
               "recommendations" => recommendations,
               "user_id" => "current"
             } = json_response(conn, 200)

      assert is_list(recommendations)

      if recommendations != [] do
        recommendation = hd(recommendations)
        assert Map.has_key?(recommendation, "title")
        assert Map.has_key?(recommendation, "slug")
        assert Map.has_key?(recommendation, "type")
      end
    end

    test "topic connections endpoint returns 200 (existing functionality)", %{conn: conn} do
      conn = get(conn, ~p"/api/academy/topics/osint-signal-synthesis/connections")
      response = json_response(conn, 200)

      assert %{
               "connections" => connections,
               "total_connections" => total_count,
               "center_topic" => center_topic
             } = response

      assert is_list(connections)
      assert is_integer(total_count)
      assert is_map(center_topic)
    end

    test "all Academy API endpoints return 200 status (no 404 errors)", %{conn: conn} do
      # Regression test: ensure no 404 errors that could disrupt WebSocket
      endpoints = [
        ~p"/api/v1/academy/get_interconnections",
        ~p"/api/v1/academy/get_recommendations",
        ~p"/api/academy/topics/test-topic/connections"
      ]

      Enum.each(endpoints, fn path ->
        conn = get(conn, path)

        assert conn.status == 200,
               "Endpoint #{path} returned #{conn.status}, expected 200. " <>
                 "Non-200 responses cause WebSocket disruption."

        response = json_response(conn, 200)
        assert is_map(response)
      end)
    end

    test "frontend API contract compatibility", %{conn: conn} do
      # Interconnections: JavaScript reads data.total_count and data.recommendations
      conn = get(conn, ~p"/api/v1/academy/get_interconnections")
      interconnections_response = json_response(conn, 200)
      assert Map.has_key?(interconnections_response, "total_count")
      assert Map.has_key?(interconnections_response, "recommendations")

      # Recommendations: JavaScript reads data.recommendations?.slice(0, 5)
      conn = get(conn, ~p"/api/v1/academy/get_recommendations")
      recommendations_response = json_response(conn, 200)
      assert Map.has_key?(recommendations_response, "recommendations")
      assert is_list(recommendations_response["recommendations"])
    end
  end
end
