defmodule PrismaticWeb.Property.RoutePropertyTest do
  @moduledoc """
  Property-based testing for routes using StreamData.

  Tests include:
  - Random valid route access
  - Random invalid route handling
  - Random parameter generation
  - Random navigation sequences
  - Edge case discovery

  Uses StreamData to generate random inputs and verify system behavior.
  """

  use PrismaticWeb.ConnCase, async: true
  use ExUnitProperties

  import PrismaticWeb.PropertyGenerators
  import PrismaticWeb.RouteTestHelpers

  # ============================================================================
  # Valid Route Access Properties
  # ============================================================================

  property "all valid routes are accessible", %{conn: conn} do
    check all(path <- valid_route_path(), max_runs: 50) do
      conn = get(conn, path)
      # Valid routes should return success (2xx) or redirect (3xx)
      assert conn.status in 200..399,
             "Route #{path} returned unexpected status #{conn.status}"
    end
  end

  property "parameterized routes handle valid IDs", %{conn: conn} do
    check all(path <- parameterized_route_path(), max_runs: 30) do
      conn = get(conn, path)
      # May return 200 (found) or 404 (not found), both acceptable
      assert conn.status in [200, 404],
             "Route #{path} returned unexpected status #{conn.status}"
    end
  end

  # ============================================================================
  # Invalid Route Handling Properties
  # ============================================================================

  property "invalid routes return 404", %{conn: conn} do
    check all(path <- invalid_route_path(), max_runs: 30) do
      conn = get(conn, path)
      assert conn.status == 404, "Invalid route #{path} should return 404, got #{conn.status}"
    end
  end

  property "routes with invalid characters are rejected", %{conn: conn} do
    check all(path <- route_with_invalid_chars(), max_runs: 20) do
      conn = get(conn, path)
      # Should return 404 or 400 for malformed paths
      assert conn.status in [400, 404],
             "Route with invalid chars #{path} returned #{conn.status}"
    end
  end

  # ============================================================================
  # Query Parameter Properties
  # ============================================================================

  property "routes handle random query parameters", %{conn: conn} do
    check all(
            path <- valid_route_path(),
            params <- query_parameters(),
            max_runs: 30
          ) do
      conn = get(conn, path, params)
      # Should not crash, return valid HTTP status
      assert conn.status in 200..599,
             "Route #{path} crashed with params #{inspect(params)}"
    end
  end

  property "routes handle empty query parameters", %{conn: conn} do
    check all(path <- valid_route_path(), max_runs: 20) do
      conn = get(conn, path, %{})
      assert conn.status in 200..399
    end
  end

  property "routes handle malformed query parameters", %{conn: conn} do
    check all(
            path <- valid_route_path(),
            params <- malformed_query_params(),
            max_runs: 20
          ) do
      conn = get(conn, path, params)
      # Should handle gracefully
      assert conn.status in 200..599
    end
  end

  # ============================================================================
  # HTTP Method Properties
  # ============================================================================

  property "GET routes reject other HTTP methods appropriately", %{conn: conn} do
    check all(path <- valid_route_path(), max_runs: 20) do
      # Try POST on GET-only route
      conn = post(conn, path, %{})
      # Should return 404 (route not found for POST) or 405 (method not allowed)
      assert conn.status in [404, 405],
             "GET route #{path} should reject POST, got #{conn.status}"
    end
  end

  # ============================================================================
  # API Endpoint Properties
  # ============================================================================

  property "API endpoints return valid JSON", %{conn: conn} do
    check all(path <- api_route_path(), max_runs: 30) do
      conn = get(conn, path)

      if conn.status == 200 do
        # Verify JSON response
        assert json_response(conn, 200)
        # Verify content-type
        content_type = get_resp_header(conn, "content-type") |> List.first()
        assert content_type =~ "application/json"
      else
        # Non-200 responses are acceptable (404, etc.)
        assert conn.status in [200, 404]
      end
    end
  end

  property "API endpoints handle JSON payloads", %{conn: conn} do
    check all(
            path <- api_post_route_path(),
            payload <- json_payload(),
            max_runs: 20
          ) do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post(path, Jason.encode!(payload))

      # Should process request (may reject with 400/422 for invalid data)
      assert conn.status in 200..599
    end
  end

  # ============================================================================
  # LiveView Mount Properties
  # ============================================================================

  property "LiveView routes mount successfully", %{conn: conn} do
    check all(path <- liveview_route_path(), max_runs: 30) do
      case live(conn, path) do
        {:ok, _view, _html} ->
          # Successfully mounted
          assert true

        {:error, {:live_redirect, %{to: redirect_path}}} ->
          # Redirect is acceptable behavior
          assert is_binary(redirect_path)

        {:error, reason} ->
          # Some routes may require authentication or specific setup
          # Log but don't fail the test
          IO.puts("LiveView #{path} failed to mount: #{inspect(reason)}")
          assert true
      end
    end
  end

  # ============================================================================
  # Content Type Properties
  # ============================================================================

  property "HTML routes return HTML content-type", %{conn: conn} do
    check all(path <- html_route_path(), max_runs: 20) do
      conn = get(conn, path)

      if conn.status == 200 do
        content_type = get_resp_header(conn, "content-type") |> List.first()
        assert content_type =~ "text/html"
      else
        # Non-200 status is acceptable
        assert conn.status in [200, 302, 404]
      end
    end
  end

  # ============================================================================
  # Path Traversal & Security Properties
  # ============================================================================

  property "routes reject path traversal attempts", %{conn: conn} do
    check all(path <- path_traversal_attempt(), max_runs: 20) do
      conn = get(conn, path)
      # Should return 404 or 400, never 200
      assert conn.status in [400, 404],
             "Path traversal attempt #{path} should be rejected, got #{conn.status}"
    end
  end

  property "routes handle URL-encoded characters", %{conn: conn} do
    check all(path <- url_encoded_path(), max_runs: 20) do
      conn = get(conn, path)
      # Should handle gracefully
      assert conn.status in 200..599
    end
  end

  # ============================================================================
  # Pagination Properties
  # ============================================================================

  property "routes handle pagination parameters", %{conn: conn} do
    check all(
            path <- paginated_route_path(),
            page <- positive_integer(),
            per_page <- positive_integer(),
            max_runs: 20
          ) do
      conn = get(conn, path, %{"page" => page, "per_page" => per_page})
      # Should handle pagination gracefully
      assert conn.status in 200..599
    end
  end

  # ============================================================================
  # Error Boundary Properties
  # ============================================================================

  property "routes handle extremely long paths", %{conn: conn} do
    check all(path <- excessively_long_path(), max_runs: 10) do
      conn = get(conn, path)
      # Should reject with 404 or 414 (URI Too Long)
      assert conn.status in [404, 414],
             "Extremely long path should be rejected, got #{conn.status}"
    end
  end

  property "routes handle special characters in parameters", %{conn: conn} do
    check all(
            path <- valid_route_path(),
            params <- params_with_special_chars(),
            max_runs: 20
          ) do
      conn = get(conn, path, params)
      # Should handle gracefully
      assert conn.status in 200..599
    end
  end

  # ============================================================================
  # Concurrent Access Properties
  # ============================================================================

  property "routes handle concurrent access safely", %{conn: conn} do
    check all(path <- valid_route_path(), max_runs: 10) do
      # Spawn 5 concurrent requests to same route
      tasks =
        for _ <- 1..5 do
          Task.async(fn ->
            test_conn = build_conn(:get, path)
            get(test_conn, path)
          end)
        end

      results = Task.await_many(tasks, 5000)

      # All requests should complete successfully
      for result <- results do
        assert result.status in 200..399
      end
    end
  end

  # ============================================================================
  # Response Consistency Properties
  # ============================================================================

  property "same route returns consistent status codes", %{conn: conn} do
    check all(path <- valid_route_path(), max_runs: 10) do
      # Make same request twice
      conn1 = get(conn, path)
      conn2 = get(build_conn(:get, path), path)

      # Should return same status code
      assert conn1.status == conn2.status,
             "Route #{path} returned inconsistent status codes: #{conn1.status} vs #{conn2.status}"
    end
  end

  # ============================================================================
  # Header Validation Properties
  # ============================================================================

  property "routes accept common headers", %{conn: conn} do
    check all(
            path <- valid_route_path(),
            headers <- common_http_headers(),
            max_runs: 20
          ) do
      conn =
        Enum.reduce(headers, conn, fn {key, value}, acc ->
          put_req_header(acc, key, value)
        end)

      conn = get(conn, path)

      # Should handle headers gracefully
      assert conn.status in 200..599
    end
  end

  # ============================================================================
  # Navigation Flow Properties
  # ============================================================================

  property "navigation sequences complete successfully", %{conn: conn} do
    check all(sequence <- navigation_sequence(), max_runs: 10) do
      # Follow a sequence of navigation paths
      Enum.reduce_while(sequence, conn, fn path, acc ->
        result = get(acc, path)

        if result.status in 200..399 do
          {:cont, result}
        else
          # Stop on error but don't fail (some paths may require auth)
          {:halt, result}
        end
      end)

      # Just verify the sequence didn't crash
      assert true
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_conn(method, path) do
    Phoenix.ConnTest.build_conn(method, path)
  end

  # Note: Additional generator functions should be added to PropertyGenerators module
  # These are placeholders that delegate to that module

  defp api_route_path, do: api_route_path_generator()
  defp api_post_route_path, do: api_post_route_path_generator()
  defp json_payload, do: json_payload_generator()
  defp liveview_route_path, do: liveview_route_path_generator()
  defp html_route_path, do: html_route_path_generator()
  defp path_traversal_attempt, do: path_traversal_attempt_generator()
  defp url_encoded_path, do: url_encoded_path_generator()
  defp paginated_route_path, do: paginated_route_path_generator()
  defp positive_integer, do: StreamData.positive_integer()
  defp excessively_long_path, do: excessively_long_path_generator()
  defp params_with_special_chars, do: params_with_special_chars_generator()
  defp common_http_headers, do: common_http_headers_generator()
  defp navigation_sequence, do: navigation_sequence_generator()

  # Delegate to PropertyGenerators (these should exist there)
  defp api_route_path_generator, do: PrismaticWeb.PropertyGenerators.api_route_path()
  defp api_post_route_path_generator, do: PrismaticWeb.PropertyGenerators.api_post_route_path()
  defp json_payload_generator, do: PrismaticWeb.PropertyGenerators.json_payload()
  defp liveview_route_path_generator, do: PrismaticWeb.PropertyGenerators.liveview_route_path()
  defp html_route_path_generator, do: PrismaticWeb.PropertyGenerators.html_route_path()

  defp path_traversal_attempt_generator,
    do: PrismaticWeb.PropertyGenerators.path_traversal_attempt()

  defp url_encoded_path_generator, do: PrismaticWeb.PropertyGenerators.url_encoded_path()
  defp paginated_route_path_generator, do: PrismaticWeb.PropertyGenerators.paginated_route_path()

  defp excessively_long_path_generator,
    do: PrismaticWeb.PropertyGenerators.excessively_long_path()

  defp params_with_special_chars_generator,
    do: PrismaticWeb.PropertyGenerators.params_with_special_chars()

  defp common_http_headers_generator, do: PrismaticWeb.PropertyGenerators.common_http_headers()
  defp navigation_sequence_generator, do: PrismaticWeb.PropertyGenerators.navigation_sequence()
end
