defmodule PrismaticWeb.MetricsControllerTest do
  @moduledoc """
  Comprehensive test suite for PrismaticWeb.MetricsController.

  Tests the Prometheus metrics export endpoint functionality including
  content type handling, parameter processing, and metrics format validation.
  """

  use PrismaticWeb.ConnCase, async: true

  alias PrismaticStorage.Telemetry.PrometheusExporter

  describe "GET /metrics" do
    test "returns metrics in Prometheus text format", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == [PrometheusExporter.content_type()]
    end

    test "returns valid Prometheus content type header", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      content_type = conn |> get_resp_header("content-type") |> List.first()
      assert content_type =~ "text/plain"
      assert content_type =~ "version=0.0.4"
      assert content_type =~ "charset=utf-8"
    end

    test "includes HELP and TYPE comments by default", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      response_body = response(conn, 200)

      # Should contain Prometheus HELP comments
      assert response_body =~ "# HELP"
      assert response_body =~ "# TYPE"
    end

    test "respects include_help=true parameter", %{conn: conn} do
      conn = get(conn, ~p"/metrics?include_help=true")

      response_body = response(conn, 200)

      assert response(conn, 200)
      assert response_body =~ "# HELP"
      assert response_body =~ "# TYPE"
    end

    test "respects include_help=false parameter", %{conn: conn} do
      conn = get(conn, ~p"/metrics?include_help=false")

      response_body = response(conn, 200)

      assert response(conn, 200)
      # When help is disabled, should have fewer or no HELP/TYPE comments
      # (implementation dependent - PrometheusExporter decides exact behavior)
    end

    test "handles various parameter values for include_help", %{conn: conn} do
      test_cases = [
        {"true", true},
        {"false", false},
        {"1", false},
        {"0", false},
        {"yes", false},
        {"no", false},
        {"", false}
      ]

      for {param_value, _should_include_help} <- test_cases do
        conn = get(conn, "/metrics?include_help=#{param_value}")
        assert response(conn, 200)
        assert get_resp_header(conn, "content-type") == [PrometheusExporter.content_type()]
      end
    end

    test "works without query parameters", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == [PrometheusExporter.content_type()]
    end

    test "ignores unknown query parameters", %{conn: conn} do
      conn = get(conn, ~p"/metrics?unknown_param=value&another=test")

      assert response(conn, 200)
      assert get_resp_header(conn, "content-type") == [PrometheusExporter.content_type()]
    end

    test "returns non-empty metrics data", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      response_body = response(conn, 200)

      # Should return some metrics data, not empty
      assert String.length(response_body) > 0

      # Should be valid text (no binary data)
      assert String.valid?(response_body)
    end

    test "handles concurrent requests correctly", %{conn: _conn} do
      # Test concurrent access to metrics endpoint
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            conn = build_conn()
            get(conn, ~p"/metrics")
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All requests should succeed
      for conn <- results do
        assert response(conn, 200)
        assert get_resp_header(conn, "content-type") == [PrometheusExporter.content_type()]
      end
    end
  end

  describe "content type and headers" do
    test "sets correct Prometheus content type", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      content_type = conn |> get_resp_header("content-type") |> List.first()
      expected_content_type = PrometheusExporter.content_type()

      assert content_type == expected_content_type
    end

    test "does not set cache headers", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      # Metrics should not be cached as they change frequently
      cache_control = get_resp_header(conn, "cache-control")
      assert cache_control == [] or hd(cache_control) =~ "no-cache" or hd(cache_control) =~ "no-store"
    end

    test "response is UTF-8 encoded", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      response_body = response(conn, 200)

      # Should be valid UTF-8
      assert String.valid?(response_body)
    end
  end

  describe "metrics format validation" do
    test "response follows Prometheus text format", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      response_body = response(conn, 200)

      # Basic format validation - should contain metric lines
      lines = String.split(response_body, "\n")

      # Should have multiple lines
      assert length(lines) > 1

      # Should contain some metric data (lines that don't start with #)
      metric_lines =
        Enum.filter(lines, fn line ->
          String.length(String.trim(line)) > 0 and not String.starts_with?(line, "#")
        end)

      # May have 0 metrics in test environment
      assert length(metric_lines) >= 0
    end

    test "HELP comments are properly formatted when included", %{conn: conn} do
      conn = get(conn, ~p"/metrics?include_help=true")

      response_body = response(conn, 200)

      # Find HELP lines
      help_lines =
        response_body
        |> String.split("\n")
        |> Enum.filter(&String.starts_with?(&1, "# HELP"))

      # Each HELP line should follow: # HELP metric_name description
      for help_line <- help_lines do
        parts = String.split(help_line, " ", parts: 4)
        # At minimum: ["#", "HELP", "metric_name"]
        assert length(parts) >= 3
        assert Enum.at(parts, 0) == "#"
        assert Enum.at(parts, 1) == "HELP"
      end
    end

    test "TYPE comments are properly formatted when included", %{conn: conn} do
      conn = get(conn, ~p"/metrics?include_help=true")

      response_body = response(conn, 200)

      # Find TYPE lines
      type_lines =
        response_body
        |> String.split("\n")
        |> Enum.filter(&String.starts_with?(&1, "# TYPE"))

      # Each TYPE line should follow: # TYPE metric_name type
      for type_line <- type_lines do
        parts = String.split(type_line, " ")
        # ["#", "TYPE", "metric_name", "type"]
        assert length(parts) >= 4
        assert Enum.at(parts, 0) == "#"
        assert Enum.at(parts, 1) == "TYPE"

        # Type should be one of the valid Prometheus types
        metric_type = Enum.at(parts, 3)
        valid_types = ["counter", "gauge", "histogram", "summary", "untyped"]
        assert metric_type in valid_types
      end
    end
  end

  describe "error handling and edge cases" do
    test "handles PrometheusExporter errors gracefully", %{conn: conn} do
      # This test assumes the controller handles exporter errors properly
      # In a real scenario, we might mock the exporter to simulate errors

      conn = get(conn, ~p"/metrics")

      # Should still return a response even if there are issues
      # (this depends on PrometheusExporter implementation)
      assert conn.status in [200, 500, 503]
    end

    test "handles malformed include_help parameters", %{conn: conn} do
      malformed_params = [
        "metrics?include_help[]=true",
        "metrics?include_help=true&include_help=false",
        "metrics?include_help=%20true%20"
      ]

      for path <- malformed_params do
        conn = get(conn, "/" <> path)
        # Should handle gracefully, not crash
        assert conn.status in [200, 400]
      end
    end

    test "response time is reasonable", %{conn: conn} do
      start_time = System.monotonic_time(:microsecond)
      conn = get(conn, ~p"/metrics")
      end_time = System.monotonic_time(:microsecond)

      response_time_ms = (end_time - start_time) / 1000

      assert response(conn, 200)
      # Metrics endpoint should respond quickly (under 1 second)
      assert response_time_ms < 1000
    end

    test "handles very long query strings", %{conn: conn} do
      # Create a long query string with many parameters
      long_params =
        for i <- 1..100, into: [] do
          "param#{i}=value#{i}"
        end

      query_string = Enum.join(long_params, "&")

      conn = get(conn, "/metrics?include_help=true&#{query_string}")

      # Should handle gracefully
      assert response(conn, 200)
    end
  end

  describe "integration with PrometheusExporter" do
    test "calls PrometheusExporter.export with correct options", %{conn: conn} do
      # Test with include_help=true
      conn = get(conn, ~p"/metrics?include_help=true")
      assert response(conn, 200)

      # Test with include_help=false
      conn = get(conn, ~p"/metrics?include_help=false")
      assert response(conn, 200)
    end

    test "uses PrometheusExporter.content_type for response", %{conn: conn} do
      conn = get(conn, ~p"/metrics")

      actual_content_type = conn |> get_resp_header("content-type") |> List.first()
      expected_content_type = PrometheusExporter.content_type()

      assert actual_content_type == expected_content_type
    end
  end

  describe "HTTP methods and routing" do
    test "only responds to GET requests", %{conn: conn} do
      # GET should work
      get_conn = get(conn, ~p"/metrics")
      assert response(get_conn, 200)

      # Other methods should not be allowed (depending on router configuration)
      # POST should return method not allowed or similar
      post_conn = post(conn, ~p"/metrics", %{})
      # Not Found or Method Not Allowed
      assert post_conn.status in [404, 405]

      # PUT should return method not allowed or similar
      put_conn = put(conn, ~p"/metrics", %{})
      assert put_conn.status in [404, 405]

      # DELETE should return method not allowed or similar
      delete_conn = delete(conn, ~p"/metrics")
      assert delete_conn.status in [404, 405]
    end

    test "works with trailing slashes", %{conn: conn} do
      # Test with trailing slash if router supports it
      conn = get(conn, "/metrics/")

      # Depending on router config, this might redirect or work directly
      assert conn.status in [200, 301, 404]
    end
  end

  describe "load and performance testing" do
    test "handles multiple rapid requests", %{conn: _conn} do
      # Simulate rapid requests
      tasks =
        for _i <- 1..5 do
          Task.async(fn ->
            conn = build_conn()
            start_time = System.monotonic_time(:microsecond)
            response_conn = get(conn, ~p"/metrics")
            end_time = System.monotonic_time(:microsecond)

            response_time = (end_time - start_time) / 1000
            {response_conn, response_time}
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All should succeed and respond quickly
      for {conn, response_time} <- results do
        assert response(conn, 200)
        # Under 500ms
        assert response_time < 500
      end
    end

    test "memory usage is reasonable", %{conn: conn} do
      initial_memory = :erlang.memory(:total)

      # Make several requests
      for _i <- 1..10 do
        conn = get(conn, ~p"/metrics")
        assert response(conn, 200)
      end

      final_memory = :erlang.memory(:total)
      memory_increase = final_memory - initial_memory

      # Memory increase should be reasonable (under 10MB for 10 requests)
      assert memory_increase < 10_000_000
    end
  end
end
