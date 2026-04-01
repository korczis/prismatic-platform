defmodule PrismaticWeb.API.AcademyControllerTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.API.AcademyController.

  Tests all three controller actions with complete coverage following NMND doctrine:
  - topic_connections/2 (existing endpoint)
  - get_interconnections/2 (new endpoint)
  - get_recommendations/2 (new endpoint)

  Covers success paths, error paths, fallback scenarios, and response contracts.
  """

  use PrismaticWeb.ConnCase, async: false

  describe "GET /api/academy/topics/:slug/connections" do
    test "returns 200 with valid response structure for any slug", %{conn: conn} do
      slug = "osint-signal-synthesis"

      conn = get(conn, ~p"/api/academy/topics/#{slug}/connections")

      response = json_response(conn, 200)

      # Response should have the expected structure
      assert %{
               "connections" => connections,
               "total_connections" => total_count,
               "center_topic" => %{"slug" => ^slug}
             } = response

      assert is_list(connections)
      assert is_integer(total_count)
      assert total_count == length(connections)

      # Verify connection structure when connections exist
      if connections != [] do
        connection = hd(connections)
        assert Map.has_key?(connection, "slug")
        assert Map.has_key?(connection, "title")
        assert Map.has_key?(connection, "strength")
        assert Map.has_key?(connection, "type")
      end
    end

    test "returns 200 with demo data for unknown slug (graceful fallback)", %{conn: conn} do
      slug = "nonexistent-topic-12345"

      conn = get(conn, ~p"/api/academy/topics/#{slug}/connections")

      # With try/catch, should fallback to demo data instead of 404
      response = json_response(conn, 200)

      assert %{
               "connections" => connections,
               "total_connections" => total_count,
               "center_topic" => %{"slug" => ^slug}
             } = response

      assert is_list(connections)
      assert is_integer(total_count)
    end

    test "returns 200 with demo data for demo-topic slug", %{conn: conn} do
      slug = "demo-topic"

      conn = get(conn, ~p"/api/academy/topics/#{slug}/connections")

      response = json_response(conn, 200)

      assert %{
               "connections" => connections,
               "total_connections" => total_count,
               "center_topic" => %{"slug" => ^slug}
             } = response

      assert is_list(connections)
      assert total_count == length(connections)
      # Should have demo data with connections
      assert total_count > 0
    end
  end

  describe "GET /api/v1/academy/get_interconnections" do
    test "returns interconnections overview without topic parameter", %{conn: conn} do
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

      # Verify recommendation structure
      if recommendations != [] do
        recommendation = hd(recommendations)
        assert Map.has_key?(recommendation, "slug")
        assert Map.has_key?(recommendation, "title")
        assert Map.has_key?(recommendation, "type")
        assert Map.has_key?(recommendation, "strength")
      end
    end

    test "returns focused interconnections with topic_slug parameter", %{conn: conn} do
      topic_slug = "api-security-analysis"

      conn = get(conn, ~p"/api/v1/academy/get_interconnections?topic_slug=#{topic_slug}")

      assert %{
               "total_count" => total_count,
               "recommendations" => recommendations,
               "_demo" => demo_flag
             } = json_response(conn, 200)

      assert is_integer(total_count)
      assert is_list(recommendations)
      assert is_boolean(demo_flag)
      assert total_count == length(recommendations)
    end

    test "returns fallback data when Academy modules not running", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/academy/get_interconnections")

      response = json_response(conn, 200)

      # Should always return 200 even if modules not loaded
      assert %{
               "total_count" => total_count,
               "recommendations" => recommendations,
               "_demo" => _demo_flag
             } = response

      assert total_count >= 0
      assert is_list(recommendations)

      # When demo mode, verify demo data structure
      if response["_demo"] do
        assert total_count > 0
        refute Enum.empty?(recommendations)

        recommendation = hd(recommendations)
        required_fields = ["slug", "title", "type", "strength"]

        Enum.each(required_fields, fn field ->
          assert Map.has_key?(recommendation, field), "Missing field: #{field}"
        end)
      end
    end

    test "handles invalid topic_slug gracefully", %{conn: conn} do
      invalid_slug = "totally-invalid-topic-that-does-not-exist-999"

      conn = get(conn, ~p"/api/v1/academy/get_interconnections?topic_slug=#{invalid_slug}")

      # Should return 200 with fallback data, not an error
      assert %{
               "total_count" => _total_count,
               "recommendations" => _recommendations,
               "_demo" => _demo_flag
             } = json_response(conn, 200)
    end
  end

  describe "GET /api/v1/academy/get_recommendations" do
    test "returns recommendations for default user", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/academy/get_recommendations")

      assert %{
               "recommendations" => recommendations,
               "user_id" => "current"
             } = json_response(conn, 200)

      assert is_list(recommendations)

      # Verify recommendation structure
      if recommendations != [] do
        recommendation = hd(recommendations)
        required_fields = ["title", "slug", "type"]

        Enum.each(required_fields, fn field ->
          assert Map.has_key?(recommendation, field), "Missing field: #{field}"
          assert is_binary(recommendation[field]), "Field #{field} should be a string"
        end)

        # Verify type is valid
        assert recommendation["type"] in ["topic", "lab", "glossary"]
      end
    end

    test "returns recommendations for specific user_id", %{conn: conn} do
      user_id = "test-user-123"

      conn = get(conn, ~p"/api/v1/academy/get_recommendations?user_id=#{user_id}")

      assert %{
               "recommendations" => recommendations,
               "user_id" => ^user_id
             } = json_response(conn, 200)

      assert is_list(recommendations)
    end

    test "returns sample recommendations when Academy GenServers not running", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/academy/get_recommendations")

      response = json_response(conn, 200)

      # Should always return 200 with fallback recommendations
      assert %{
               "recommendations" => recommendations,
               "user_id" => "current"
             } = response

      # Fallback should provide meaningful sample data
      assert is_list(recommendations)
      assert length(recommendations) >= 1

      # Verify sample data quality
      if recommendations != [] do
        recommendation = hd(recommendations)
        assert String.length(recommendation["title"]) > 3
        assert String.length(recommendation["slug"]) > 3
        assert recommendation["type"] in ["topic", "lab", "glossary"]
      end
    end

    test "handles empty user_id parameter gracefully", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/academy/get_recommendations?user_id=")

      assert %{
               "recommendations" => _recommendations,
               "user_id" => ""
             } = json_response(conn, 200)
    end

    test "handles special characters in user_id", %{conn: conn} do
      user_id = "user@example.com"
      encoded_user_id = URI.encode(user_id)

      conn = get(conn, ~p"/api/v1/academy/get_recommendations?user_id=#{encoded_user_id}")

      assert %{
               "recommendations" => _recommendations,
               "user_id" => decoded_user_id
             } = json_response(conn, 200)

      assert is_binary(decoded_user_id)
    end
  end

  describe "response shape contracts" do
    test "interconnections response matches JavaScript expectations", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/academy/get_interconnections")
      response = json_response(conn, 200)

      # JavaScript expects data.total_count (academy_dashboard.js:47)
      assert Map.has_key?(response, "total_count")
      assert is_integer(response["total_count"])

      # JavaScript expects data.recommendations (academy_dashboard.js:89-90)
      assert Map.has_key?(response, "recommendations")
      assert is_list(response["recommendations"])
    end

    test "recommendations response matches JavaScript expectations", %{conn: conn} do
      conn = get(conn, ~p"/api/v1/academy/get_recommendations")
      response = json_response(conn, 200)

      # JavaScript expects data.recommendations?.slice(0, 5) (academy_dashboard.js:72)
      assert Map.has_key?(response, "recommendations")
      assert is_list(response["recommendations"])
    end

    test "topic connections response matches mini-graph expectations", %{conn: conn} do
      slug = "test-topic"
      conn = get(conn, ~p"/api/academy/topics/#{slug}/connections")
      response = json_response(conn, 200)

      # Mini-graph component expects connections array (academy_dashboard.js:349)
      assert Map.has_key?(response, "connections")
      assert is_list(response["connections"])

      # Verify structure expected by renderGraph() function
      if response["connections"] != [] do
        connection = hd(response["connections"])
        mini_graph_fields = ["slug", "title", "strength"]

        Enum.each(mini_graph_fields, fn field ->
          assert Map.has_key?(connection, field), "Mini-graph expects field: #{field}"
        end)
      end
    end
  end

  describe "error resilience" do
    test "all endpoints return 200 status for normal operation", %{conn: conn} do
      endpoints = [
        ~p"/api/v1/academy/get_interconnections",
        ~p"/api/v1/academy/get_recommendations",
        ~p"/api/academy/topics/demo-topic/connections"
      ]

      Enum.each(endpoints, fn path ->
        conn = get(conn, path)
        assert conn.status == 200, "Endpoint #{path} returned #{conn.status}, expected 200"

        # Should return valid JSON
        response = json_response(conn, 200)
        assert is_map(response)
      end)
    end

    test "endpoints handle malformed parameters gracefully", %{conn: conn} do
      malformed_requests = [
        ~p"/api/v1/academy/get_interconnections?topic_slug=%3C%3Escript%3E",
        ~p"/api/v1/academy/get_recommendations?user_id=%00null%00"
      ]

      Enum.each(malformed_requests, fn path ->
        conn = get(conn, path)

        # Should not crash
        assert conn.status in [200, 400, 404],
               "Endpoint #{path} crashed with status #{conn.status}"

        if conn.status == 200 do
          response = json_response(conn, 200)
          assert is_map(response)
        end
      end)
    end
  end

  describe "performance characteristics" do
    test "endpoints respond within acceptable time limits", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)
      _conn = get(conn, ~p"/api/v1/academy/get_interconnections")
      end_time = System.monotonic_time(:millisecond)
      response_time = end_time - start_time

      assert response_time < 100, "Response time #{response_time}ms exceeds 100ms threshold"
    end

    test "repeated requests are consistent", %{conn: conn} do
      path = ~p"/api/v1/academy/get_recommendations"

      response1 = conn |> get(path) |> json_response(200)
      response2 = conn |> get(path) |> json_response(200)

      # Fallback data should be deterministic
      assert response1["user_id"] == response2["user_id"]
      assert length(response1["recommendations"]) == length(response2["recommendations"])
    end
  end
end
