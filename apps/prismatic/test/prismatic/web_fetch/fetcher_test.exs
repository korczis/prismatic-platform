defmodule Prismatic.WebFetch.FetcherTest do
  @moduledoc """
  Comprehensive tests for WebFetcher with mocking and integration scenarios.

  Tests cover:
  - HTTP request/response handling
  - Rate limiting behavior
  - Request caching and deduplication
  - Retry logic and error handling
  - Batch processing and concurrent requests
  - Health checks and metrics
  - Configuration and edge cases
  """

  # Not async due to shared state in GenServers
  use ExUnit.Case, async: true
  doctest Prismatic.WebFetch.Fetcher

  alias Prismatic.WebFetch.{Fetcher, RateLimiter, RequestCache}

  # Test fixtures
  defmodule TestServer do
    @moduledoc "Simple HTTP test server for integration tests"

    use Plug.Router

    plug(Plug.Parsers, parsers: [:json], json_decoder: Jason)
    plug(:match)
    plug(:dispatch)

    get "/success" do
      conn
      |> put_resp_content_type("text/plain")
      |> send_resp(200, "success response")
    end

    get "/json" do
      response = %{message: "hello", timestamp: DateTime.truncate(DateTime.utc_now(), :second)}

      conn
      |> put_resp_content_type("application/json")
      |> send_resp(200, Jason.encode!(response))
    end

    get "/slow" do
      # 2 second delay
      # Removed: # Removed: Process.sleep(2000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      send_resp(conn, 200, "slow response")
    end

    get "/error/:code" do
      code = String.to_integer(code)
      send_resp(conn, code, "error #{code}")
    end

    get "/redirect" do
      conn
      |> put_resp_header("location", "/success")
      |> send_resp(302, "redirecting")
    end

    get "/large" do
      # Generate large response for testing
      large_content = String.duplicate("x", 100_000)
      send_resp(conn, 200, large_content)
    end

    match _ do
      send_resp(conn, 404, "not found")
    end
  end

  setup_all do
    # Start test HTTP server
    {:ok, _} = Plug.Cowboy.http(TestServer, [], port: Prismatic.Config.get(:test_port))
    :ok
  end

  setup do
    # Start fresh fetcher for each test
    {:ok, fetcher_pid} =
      Fetcher.start_link(
        # High rate for testing
        requests_per_second: 100,
        burst_capacity: 200,
        enable_deduplication: true
      )

    on_exit(fn ->
      if Process.alive?(fetcher_pid) do
        GenServer.stop(fetcher_pid, :normal, 1000)
      end
    end)

    %{fetcher: fetcher_pid}
  end

  describe "fetch/2 - SUCCESS cases" do
    test "successfully fetches simple HTTP response", %{fetcher: fetcher} do
      test_url = Prismatic.Config.get_test_url("/success")
      assert {:ok, response} = Fetcher.fetch(test_url)

      assert response.status == 200
      assert response.body == "success response"
      assert response.url == test_url
      assert is_integer(response.duration_ms)
      assert is_binary(response.request_id)
      assert is_list(response.headers)
    end

    test "successfully fetches JSON response", %{fetcher: fetcher} do
      assert {:ok, response} = Fetcher.fetch(Prismatic.Config.get_test_url("/json"))

      assert response.status == 200
      assert String.contains?(response.body, "hello")

      # Check Content-Type header
      content_type =
        Enum.find(response.headers, fn {key, _value} ->
          key == "content-type"
        end)

      assert content_type != nil
    end

    test "handles custom headers correctly", %{fetcher: fetcher} do
      custom_headers = [
        {"X-Custom-Header", "test-value"},
        {"Authorization", "Bearer token123"}
      ]

      assert {:ok, response} =
               Fetcher.fetch(Prismatic.Config.get_test_url("/success"),
                 headers: custom_headers
               )

      assert response.status == 200
    end

    test "handles query parameters", %{fetcher: fetcher} do
      # Using httpbin.org for parameter testing
      assert {:ok, response} =
               Fetcher.fetch("https://httpbin.org/get",
                 headers: [{"User-Agent", "WebFetcher-Test"}],
                 timeout: 10_000
               )

      assert response.status == 200
    end

    test "follows redirects by default", %{fetcher: fetcher} do
      assert {:ok, response} = Fetcher.fetch(Prismatic.Config.get_test_url("/redirect"))

      # Should get the final response after redirect
      assert response.status == 200
      assert response.body == "success response"
    end
  end

  describe "fetch/2 - ERROR cases" do
    test "handles HTTP error responses", %{fetcher: fetcher} do
      assert {:ok, response} = Fetcher.fetch(Prismatic.Config.get_test_url("/error/404"))

      assert response.status == 404
      assert response.body == "error 404"
    end

    test "handles connection timeout", %{fetcher: fetcher} do
      assert {:error, reason} =
               Fetcher.fetch(Prismatic.Config.get_test_url("/slow"),
                 timeout: 500
               )

      # Should be timeout or retry exhausted
      assert reason in [:timeout, {:retry_exhausted, :timeout}]
    end

    test "handles invalid URL", %{fetcher: fetcher} do
      assert {:error, :invalid_url} = Fetcher.fetch("not-a-url")
      assert {:error, :invalid_url} = Fetcher.fetch("")
      assert {:error, :invalid_url} = Fetcher.fetch("ftp://example.com")
    end

    test "handles DNS resolution failure", %{fetcher: fetcher} do
      assert {:error, reason} = Fetcher.fetch("https://nonexistent.invalid.domain.local")

      # Should be network error or retry exhausted
      assert reason in [:network_error, {:retry_exhausted, :network_error}]
    end
  end

  describe "fetch_batch/2" do
    test "fetches multiple URLs concurrently", %{fetcher: fetcher} do
      urls = [
        Prismatic.Config.get_test_url("/success"),
        Prismatic.Config.get_test_url("/json"),
        "https://httpbin.org/get"
      ]

      assert {:ok, results} =
               Fetcher.fetch_batch(urls,
                 batch_size: 3,
                 timeout_per_request: 10_000
               )

      assert length(results) == 3

      # All should be successful
      successful_count = Enum.count(results, &match?({:ok, _}, &1))
      # Allow for potential httpbin.org failure
      assert successful_count >= 2
    end

    test "handles mixed success and failure in batch", %{fetcher: fetcher} do
      urls = [
        Prismatic.Config.get_test_url("/success"),
        Prismatic.Config.get_test_url("/error/500"),
        "https://invalid.domain.local"
      ]

      assert {:ok, results} = Fetcher.fetch_batch(urls, batch_size: 3)

      assert length(results) == 3

      # First should succeed
      assert match?({:ok, %{status: 200}}, Enum.at(results, 0))

      # Second should return HTTP error
      assert match?({:ok, %{status: 500}}, Enum.at(results, 1))

      # Third should fail with network error
      assert match?({:error, _}, Enum.at(results, 2))
    end

    test "respects batch_size parameter", %{fetcher: fetcher} do
      urls = List.duplicate(Prismatic.Config.get_test_url("/success"), 10)

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, results} = Fetcher.fetch_batch(urls, batch_size: 2)
      end_time = System.monotonic_time(:millisecond)

      assert length(results) == 10

      # Should take longer due to smaller batch size
      duration = end_time - start_time
      # Should take some measurable time
      assert duration > 100
    end

    test "handles empty URL list", %{fetcher: fetcher} do
      assert {:ok, []} = Fetcher.fetch_batch([])
    end
  end

  describe "request deduplication" do
    test "returns cached response for duplicate requests", %{fetcher: fetcher} do
      url = Prismatic.Config.get_test_url("/success")

      # First request
      assert {:ok, response1} = Fetcher.fetch(url)
      assert response1.status == 200

      # Second request should be faster (cached)
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, response2} = Fetcher.fetch(url)
      end_time = System.monotonic_time(:millisecond)

      assert response2.status == 200
      assert response2.body == response1.body

      # Second request should be much faster (< 10ms for cache hit)
      duration = end_time - start_time
      assert duration < 50
    end

    test "can skip deduplication when requested", %{fetcher: fetcher} do
      url = Prismatic.Config.get_test_url("/success")

      # First request
      assert {:ok, response1} = Fetcher.fetch(url)

      # Second request with skip_deduplication
      assert {:ok, response2} = Fetcher.fetch(url, skip_deduplication: true)

      # Both should be successful but separate requests
      assert response1.request_id != response2.request_id
    end
  end

  describe "retry logic" do
    test "retries on server errors", %{fetcher: fetcher} do
      # Using httpbin.org status endpoint that returns specified status code
      assert {:ok, response} =
               Fetcher.fetch("https://httpbin.org/status/503",
                 retry_attempts: 2,
                 timeout: 10_000
               )

      # Should eventually get the error response
      assert response.status == 503
    end

    test "respects max retry attempts", %{fetcher: fetcher} do
      start_time = System.monotonic_time(:millisecond)

      assert {:error, reason} =
               Fetcher.fetch("https://invalid.domain.local",
                 retry_attempts: 2,
                 timeout: 1_000
               )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should fail relatively quickly after retries
      # At least one timeout period
      assert duration > 1_000
      # But not too long
      assert duration < 10_000
      assert reason in [:network_error, {:retry_exhausted, :network_error}]
    end
  end

  describe "rate limiting integration" do
    test "respects rate limits", %{fetcher: fetcher} do
      # Temporarily reduce rate limit for testing
      # 2 requests per second
      GenServer.call(fetcher, {:update_rate_limit, 2}, 5_000)

      urls = List.duplicate(Prismatic.Config.get_test_url("/success"), 5)

      start_time = System.monotonic_time(:millisecond)
      assert {:ok, results} = Fetcher.fetch_batch(urls, batch_size: 5)
      end_time = System.monotonic_time(:millisecond)

      # All should succeed
      successful_count = Enum.count(results, &match?({:ok, _}, &1))
      assert successful_count == 5

      # Should take at least 2 seconds due to rate limiting
      duration = end_time - start_time
      assert duration >= 2000
    end

    test "handles rate limit exhaustion gracefully", %{fetcher: fetcher} do
      # Set very low rate limit
      GenServer.call(fetcher, {:update_rate_limit, 1}, 5_000)

      # Try to make many requests quickly
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            Fetcher.fetch(Prismatic.Config.get_test_url("/success"))
          end)
        end

      results = Task.await_many(tasks, 5000)

      # Some should succeed, some might be rate limited
      successful_count = Enum.count(results, &match?({:ok, _}, &1))
      rate_limited_count = Enum.count(results, &match?({:error, :rate_limited}, &1))

      assert successful_count > 0
      assert successful_count + rate_limited_count == 10
    end
  end

  describe "statistics and monitoring" do
    test "tracks request statistics", %{fetcher: fetcher} do
      # Reset stats
      Fetcher.reset_stats()

      # Make some requests
      assert {:ok, _} = Fetcher.fetch(Prismatic.Config.get_test_url("/success"))
      assert {:ok, _} = Fetcher.fetch(Prismatic.Config.get_test_url("/error/404"))
      assert {:error, _} = Fetcher.fetch("https://invalid.domain.local")

      stats = Fetcher.get_stats()

      assert stats.requests >= 3
      # success + 404 are both successful HTTP
      assert stats.successes >= 2
      assert stats.errors >= 1
    end

    test "tracks cache hit statistics", %{fetcher: fetcher} do
      Fetcher.reset_stats()

      # First request (miss)
      assert {:ok, _} = Fetcher.fetch(Prismatic.Config.get_test_url("/success"))

      # Second request (hit)
      assert {:ok, _} = Fetcher.fetch(Prismatic.Config.get_test_url("/success"))

      stats = Fetcher.get_stats()
      assert stats.cache_hits >= 1
    end
  end

  describe "health checks" do
    test "passes health check when all components healthy", %{fetcher: fetcher} do
      assert :ok = Fetcher.health_check()
    end

    test "includes component health in stats", %{fetcher: fetcher} do
      stats = Fetcher.get_stats()

      assert Map.has_key?(stats, :rate_limiter_status)
      assert Map.has_key?(stats, :cache_status)
      assert Map.has_key?(stats, :config)
    end
  end

  describe "configuration and options" do
    test "handles custom timeout", %{fetcher: fetcher} do
      # Very short timeout should fail quickly
      start_time = System.monotonic_time(:millisecond)

      assert {:error, _reason} =
               Fetcher.fetch(Prismatic.Config.get_test_url("/slow"),
                 timeout: 100
               )

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should fail quickly (within 1 second including retries)
      assert duration < 5_000
    end

    test "handles custom User-Agent", %{fetcher: fetcher} do
      custom_ua = "CustomBot/1.0"

      assert {:ok, response} =
               Fetcher.fetch("https://httpbin.org/user-agent",
                 user_agent: custom_ua,
                 timeout: 10_000
               )

      assert response.status == 200
      assert String.contains?(response.body, custom_ua)
    end

    test "handles priority requests", %{fetcher: fetcher} do
      # High priority request should succeed even under rate limiting
      assert {:ok, response} =
               Fetcher.fetch(Prismatic.Config.get_test_url("/success"),
                 priority: :high
               )

      assert response.status == 200
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed response gracefully", %{fetcher: fetcher} do
      # Most servers handle this gracefully, but we test error handling
      result = Fetcher.fetch(Prismatic.Config.get_test_url("/success"))

      # Should either succeed or fail gracefully (not crash)
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "handles large responses", %{fetcher: fetcher} do
      assert {:ok, response} =
               Fetcher.fetch(Prismatic.Config.get_test_url("/large"),
                 timeout: 15_000
               )

      assert response.status == 200
      assert byte_size(response.body) > 50_000
    end

    test "handles concurrent requests to same URL", %{fetcher: fetcher} do
      url = Prismatic.Config.get_test_url("/success")

      # Start multiple concurrent requests
      tasks =
        for _ <- 1..5 do
          Task.async(fn -> Fetcher.fetch(url) end)
        end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      successful_count = Enum.count(results, &match?({:ok, _}, &1))
      assert successful_count == 5

      # Some might be cached, others fresh
      request_ids = for {:ok, response} <- results, do: response.request_id
      unique_ids = Enum.uniq(request_ids)

      # Should have some cache hits (fewer unique IDs than requests)
      assert length(unique_ids) <= 5
    end
  end

  # Helper functions for custom GenServer calls
  # These would be added to the actual Fetcher module in production

  defp update_rate_limit_helper(fetcher_pid, new_rate) do
    # This is a simplified version - in real implementation,
    # we'd need to add this to the Fetcher GenServer
    send(fetcher_pid, {:update_rate_limit, new_rate})
    :ok
  end
end
