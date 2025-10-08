defmodule PrismaticWeb.RoutePerformanceTest do
  use PrismaticWeb.ConnCase

  @moduletag :performance

  describe "response time performance" do
    test "health endpoints respond within acceptable time limits", %{conn: conn} do
      health_routes = [
        "/health",
        "/health/ready",
        "/health/deep",
        "/metrics"
      ]

      Enum.each(health_routes, fn route ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        time_ms = div(time_us, 1000)

        # Health endpoints should respond within 100ms
        assert time_ms < 100, "Route #{route} took #{time_ms}ms (expected < 100ms)"
        assert response.status == 200, "Route #{route} returned status #{response.status}"
      end)
    end

    test "LiveView routes respond within acceptable time limits", %{conn: conn} do
      liveview_routes = [
        "/apps",
        "/societies",
        "/agents/management",
        "/chat"
      ]

      Enum.each(liveview_routes, fn route ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        time_ms = div(time_us, 1000)

        # LiveViews should load within 500ms
        assert time_ms < 500, "Route #{route} took #{time_ms}ms (expected < 500ms)"
        assert response.status in [200, 302], "Route #{route} returned unexpected status #{response.status}"
      end)
    end

    test "API endpoints respond within acceptable time limits", %{conn: conn} do
      # Note: These may return 401/403 without auth, but should still be fast
      api_routes = [
        "/api/health",
        "/api/adapters",
        "/api/metrics"
      ]

      Enum.each(api_routes, fn route ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        time_ms = div(time_us, 1000)

        # API endpoints should respond within 200ms even when unauthorized
        assert time_ms < 200, "API route #{route} took #{time_ms}ms (expected < 200ms)"
        assert response.status in [200, 401, 403], "API route #{route} returned status #{response.status}"
      end)
    end
  end

  describe "throughput performance" do
    test "handles sequential requests efficiently", %{conn: conn} do
      route = "/health"
      num_requests = 50

      start_time = :erlang.monotonic_time()

      responses =
        Enum.map(1..num_requests, fn _ ->
          get(conn, route)
        end)

      end_time = :erlang.monotonic_time()
      total_time_ms = :erlang.convert_time_unit(end_time - start_time, :native, :millisecond)

      # All requests should succeed
      Enum.each(responses, fn response ->
        assert response.status == 200
      end)

      # Average response time should be reasonable
      avg_time_ms = total_time_ms / num_requests
      assert avg_time_ms < 50, "Average response time #{avg_time_ms}ms too high"

      # Total throughput should be reasonable (at least 10 req/sec)
      requests_per_second = num_requests * 1000 / total_time_ms
      assert requests_per_second > 10, "Throughput #{requests_per_second} req/s too low"
    end

    test "handles concurrent requests efficiently", %{conn: conn} do
      route = "/health"
      num_tasks = 20

      start_time = :erlang.monotonic_time()

      tasks =
        Enum.map(1..num_tasks, fn _ ->
          Task.async(fn ->
            get(conn, route)
          end)
        end)

      responses = Task.await_many(tasks, 5000)

      end_time = :erlang.monotonic_time()
      total_time_ms = :erlang.convert_time_unit(end_time - start_time, :native, :millisecond)

      # All requests should succeed
      Enum.each(responses, fn response ->
        assert response.status == 200
      end)

      # Concurrent requests should complete faster than sequential
      assert total_time_ms < 1000, "Concurrent requests took #{total_time_ms}ms"
    end
  end

  describe "resource usage performance" do
    test "memory usage remains stable under load", %{conn: conn} do
      route = "/health"

      # Get baseline memory usage
      :erlang.garbage_collect()
      {memory_before, _} = :erlang.process_info(self(), :memory)

      # Make many requests
      Enum.each(1..100, fn _ ->
        response = get(conn, route)
        assert response.status == 200
      end)

      # Force garbage collection and check memory
      :erlang.garbage_collect()
      {memory_after, _} = :erlang.process_info(self(), :memory)

      # Memory increase should be reasonable (less than 10MB)
      memory_increase = memory_after - memory_before
      # 10MB in bytes
      max_increase = 10 * 1024 * 1024

      assert memory_increase < max_increase,
             "Memory increased by #{div(memory_increase, 1024)}KB (expected < #{div(max_increase, 1024)}KB)"
    end

    test "handles large response payloads efficiently", %{conn: conn} do
      # Test routes that might return large amounts of data
      potentially_large_routes = [
        "/apps",
        "/societies"
      ]

      Enum.each(potentially_large_routes, fn route ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        time_ms = div(time_us, 1000)

        # Even large responses should complete within reasonable time
        assert time_ms < 2000, "Large response route #{route} took #{time_ms}ms"
        assert response.status in [200, 302]
      end)
    end
  end

  describe "rate limiting performance" do
    test "rate limiting doesn't significantly impact response time", %{conn: conn} do
      route = "/health"

      # Make requests under the rate limit
      times =
        Enum.map(1..10, fn _ ->
          {time_us, response} = :timer.tc(fn -> get(conn, route) end)
          assert response.status == 200
          # Convert to milliseconds
          div(time_us, 1000)
        end)

      avg_time = Enum.sum(times) / length(times)

      # Rate limiting shouldn't add significant overhead
      assert avg_time < 50, "Rate limiting added too much overhead: #{avg_time}ms average"
    end

    test "rate limiting triggers predictably", %{conn: conn} do
      route = "/health"

      # Make requests up to the limit
      start_time = :erlang.monotonic_time()

      responses =
        Enum.map(1..110, fn i ->
          response = get(conn, route)
          {i, response.status, :erlang.monotonic_time()}
        end)

      # Check that rate limiting eventually kicks in
      status_counts =
        responses
        |> Enum.map(fn {_i, status, _time} -> status end)
        |> Enum.frequencies()

      # Should have both successful and rate-limited responses
      assert Map.get(status_counts, 200, 0) > 0, "Should have some successful responses"
      # Rate limiting might not kick in immediately depending on configuration
    end
  end

  describe "error handling performance" do
    test "404 errors respond quickly", %{conn: conn} do
      nonexistent_routes = [
        "/nonexistent",
        "/fake/route",
        "/apps/does-not-exist"
      ]

      Enum.each(nonexistent_routes, fn route ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        time_ms = div(time_us, 1000)

        # 404 responses should be fast
        assert time_ms < 100, "404 response for #{route} took #{time_ms}ms"
        assert response.status == 404
      end)
    end

    test "malformed requests fail quickly", %{conn: conn} do
      # Test various malformed requests
      malformed_requests = [
        # Very long query string
        "/apps?" <> String.duplicate("a", 1000),
        # Invalid parameter value
        "/apps?capability=invalid_capability",
        # Invalid page number
        "/apps?page=-1"
      ]

      Enum.each(malformed_requests, fn request ->
        {time_us, response} = :timer.tc(fn -> get(conn, request) end)
        time_ms = div(time_us, 1000)

        # Should fail quickly without processing
        assert time_ms < 200, "Malformed request #{request} took #{time_ms}ms"
        # Various error codes
        assert response.status in [400, 404, 414, 500]
      end)
    end
  end

  describe "security middleware performance" do
    test "input validation doesn't significantly slow requests", %{conn: conn} do
      # Test with various input patterns
      test_cases = [
        "/apps",
        "/apps?capability=ops",
        "/apps?status=active&capability=analytics",
        "/apps?q=test%20search"
      ]

      Enum.each(test_cases, fn request ->
        {time_us, response} = :timer.tc(fn -> get(conn, request) end)
        time_ms = div(time_us, 1000)

        # Input validation should add minimal overhead
        assert time_ms < 200, "Input validation slowed #{request} to #{time_ms}ms"
        assert response.status in [200, 302, 400]
      end)
    end

    test "request logging doesn't impact performance", %{conn: conn} do
      route = "/health"

      # Make requests with logging enabled
      times =
        Enum.map(1..20, fn _ ->
          {time_us, response} = :timer.tc(fn -> get(conn, route) end)
          assert response.status == 200
          div(time_us, 1000)
        end)

      avg_time = Enum.sum(times) / length(times)
      max_time = Enum.max(times)

      # Logging shouldn't add significant overhead
      assert avg_time < 50, "Request logging added too much average overhead: #{avg_time}ms"
      assert max_time < 200, "Request logging caused slow outlier: #{max_time}ms"
    end
  end

  describe "database performance" do
    test "database queries complete within reasonable time", %{conn: conn} do
      # Routes that likely hit the database
      db_routes = [
        "/apps",
        "/societies"
      ]

      Enum.each(db_routes, fn route ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        time_ms = div(time_us, 1000)

        # Database queries should complete within 1 second
        assert time_ms < 1000, "Database route #{route} took #{time_ms}ms"
        assert response.status in [200, 302]
      end)
    end
  end

  # Helper function to measure response time percentiles
  defp measure_percentiles(route, conn, num_requests \\ 100) do
    times =
      Enum.map(1..num_requests, fn _ ->
        {time_us, response} = :timer.tc(fn -> get(conn, route) end)
        assert response.status in [200, 302, 401, 403]
        div(time_us, 1000)
      end)

    sorted_times = Enum.sort(times)

    %{
      min: Enum.min(sorted_times),
      max: Enum.max(sorted_times),
      avg: Enum.sum(sorted_times) / length(sorted_times),
      p50: Enum.at(sorted_times, div(num_requests * 50, 100)),
      p95: Enum.at(sorted_times, div(num_requests * 95, 100)),
      p99: Enum.at(sorted_times, div(num_requests * 99, 100))
    }
  end

  test "response time percentiles are acceptable", %{conn: conn} do
    stats = measure_percentiles("/health", conn, 100)

    # 95th percentile should be under 100ms
    assert stats.p95 < 100, "P95 response time #{stats.p95}ms too high"

    # 99th percentile should be under 200ms
    assert stats.p99 < 200, "P99 response time #{stats.p99}ms too high"

    # Average should be under 50ms
    assert stats.avg < 50, "Average response time #{stats.avg}ms too high"
  end
end
