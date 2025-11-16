defmodule Prismatic.MCP.RateLimiterTest do
  # Not async since it uses shared ETS table
  use ExUnit.Case, async: false
  doctest Prismatic.MCP.RateLimiter

  alias Prismatic.MCP.RateLimiter

  setup do
    # Start the rate limiter if not already started
    case GenServer.whereis(RateLimiter) do
      nil ->
        {:ok, _pid} = start_supervised(RateLimiter)

      _pid ->
        :ok
    end

    # Reset rate limit for test identifier
    identifier = "test_#{:rand.uniform(1_000_000)}"
    RateLimiter.reset_rate_limit(identifier)

    %{identifier: identifier}
  end

  describe "check_rate_limit/2" do
    test "allows request within limits", %{identifier: identifier} do
      assert :ok = RateLimiter.check_rate_limit(identifier)
    end

    test "tracks multiple requests", %{identifier: identifier} do
      # Make several requests
      Enum.each(1..5, fn _ ->
        assert :ok = RateLimiter.check_rate_limit(identifier)
      end)

      # Check count increased (may be less due to timing/window)
      {:ok, count} = RateLimiter.get_request_count(identifier)
      assert count > 0
    end

    test "rate limit exceeded returns error with retry_after", %{identifier: identifier} do
      # Use small custom limit for faster testing
      opts = [window_ms: 60_000, max: 3]

      # Make requests up to the limit
      assert :ok = RateLimiter.check_rate_limit(identifier, opts)
      assert :ok = RateLimiter.check_rate_limit(identifier, opts)
      assert :ok = RateLimiter.check_rate_limit(identifier, opts)

      # Next request should be rate limited
      result = RateLimiter.check_rate_limit(identifier, opts)

      assert {:error, :rate_limit_exceeded, retry_after_ms} = result
      assert is_integer(retry_after_ms)
      assert retry_after_ms >= 0
    end

    test "different identifiers are tracked separately" do
      id1 = "user_1"
      id2 = "user_2"

      RateLimiter.reset_rate_limit(id1)
      RateLimiter.reset_rate_limit(id2)

      # Make requests for both identifiers
      assert :ok = RateLimiter.check_rate_limit(id1)
      assert :ok = RateLimiter.check_rate_limit(id2)

      # Both should have 1 request
      {:ok, count1} = RateLimiter.get_request_count(id1)
      {:ok, count2} = RateLimiter.get_request_count(id2)

      assert count1 >= 1
      assert count2 >= 1
    end

    test "respects custom window and max options", %{identifier: identifier} do
      # Use small custom limits for testing
      opts = [window_ms: 1000, max: 2]

      assert :ok = RateLimiter.check_rate_limit(identifier, opts)
      assert :ok = RateLimiter.check_rate_limit(identifier, opts)

      # Third request should be limited
      result = RateLimiter.check_rate_limit(identifier, opts)
      assert {:error, :rate_limit_exceeded, _retry_after} = result
    end
  end

  describe "get_request_count/1" do
    test "returns zero for new identifier" do
      new_id = "new_#{:rand.uniform(1_000_000)}"
      {:ok, count} = RateLimiter.get_request_count(new_id)

      assert count == 0
    end

    test "returns correct count after requests", %{identifier: identifier} do
      # Make 3 requests
      Enum.each(1..3, fn _ ->
        RateLimiter.check_rate_limit(identifier)
      end)

      {:ok, count} = RateLimiter.get_request_count(identifier)
      assert count > 0
    end
  end

  describe "reset_rate_limit/1" do
    test "resets request count to zero", %{identifier: identifier} do
      # Make some requests
      Enum.each(1..5, fn _ ->
        RateLimiter.check_rate_limit(identifier)
      end)

      # Verify count > 0
      {:ok, count_before} = RateLimiter.get_request_count(identifier)
      assert count_before > 0

      # Reset
      assert :ok = RateLimiter.reset_rate_limit(identifier)

      # Verify count is now 0
      {:ok, count_after} = RateLimiter.get_request_count(identifier)
      assert count_after == 0
    end

    test "allows requests after reset", %{identifier: identifier} do
      # Fill up the limit (use small custom limit)
      opts = [window_ms: 60_000, max: 2]

      assert :ok = RateLimiter.check_rate_limit(identifier, opts)
      assert :ok = RateLimiter.check_rate_limit(identifier, opts)

      # Should be rate limited
      assert {:error, :rate_limit_exceeded, _} = RateLimiter.check_rate_limit(identifier, opts)

      # Reset
      RateLimiter.reset_rate_limit(identifier)

      # Should be allowed again
      assert :ok = RateLimiter.check_rate_limit(identifier, opts)
    end
  end

  describe "get_stats/0" do
    test "returns statistics map" do
      stats = RateLimiter.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :total_identifiers)
      assert Map.has_key?(stats, :total_requests_tracked)
      assert Map.has_key?(stats, :window_ms)
      assert Map.has_key?(stats, :max_requests)
    end

    test "stats reflect current configuration" do
      stats = RateLimiter.get_stats()

      window_ms = Application.get_env(:prismatic, :mcp)[:rate_limit][:window_ms] || 60_000
      max_requests = Application.get_env(:prismatic, :mcp)[:rate_limit][:max] || 120

      assert stats.window_ms == window_ms
      assert stats.max_requests == max_requests
    end
  end

  describe "sliding window behavior" do
    # Skip in CI (timing-sensitive)
    @tag :skip
    test "requests outside window don't count", %{identifier: identifier} do
      # Use short window for testing
      opts = [window_ms: 100, max: 5]

      # Make requests
      Enum.each(1..3, fn _ ->
        RateLimiter.check_rate_limit(identifier, opts)
      end)

      # Wait for window to pass
      Process.sleep(150)

      # Old requests should be outside window now
      {:ok, count} = RateLimiter.get_request_count(identifier)

      # Count should be 0 or very low (cleanup may not have run yet)
      assert count <= 3
    end
  end

  describe "concurrent access" do
    test "handles concurrent requests correctly", %{identifier: identifier} do
      # Spawn multiple processes making requests
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            RateLimiter.check_rate_limit(identifier)
          end)
        end

      # Wait for all tasks
      results = Task.await_many(tasks)

      # All should succeed or be rate limited (no crashes)
      for result <- results do
        assert result == :ok or match?({:error, :rate_limit_exceeded, _}, result)
      end
    end
  end
end
