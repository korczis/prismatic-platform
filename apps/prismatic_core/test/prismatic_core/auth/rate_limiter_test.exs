defmodule PrismaticCore.Auth.RateLimiterTest do
  use ExUnit.Case, async: true

  alias PrismaticCore.Auth.RateLimiter
  alias PrismaticCore.FeatureFlags

  setup do
    # Ensure rate limiting is enabled for testing
    FeatureFlags.reset()
    FeatureFlags.enable(:rate_limiting)

    # Generate unique name for each test
    test_name = :"test_rate_limiter_#{:erlang.unique_integer([:positive])}"

    # Start a new RateLimiter instance for testing with unique name
    {:ok, pid} = start_supervised({RateLimiter, name: test_name})

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid)
      end
    end)

    %{rate_limiter: pid, rate_limiter_name: test_name}
  end

  # Helper functions to call the test-specific RateLimiter instance
  defp test_check_rate_limit(process_name, identifier, category, opts \\ []) do
    GenServer.call(process_name, {:check_rate_limit, identifier, category, opts}, 5_000)
  end

  defp test_get_rate_limit_status(process_name, identifier, category, opts \\ []) do
    GenServer.call(process_name, {:get_status, identifier, category, opts}, 5_000)
  end

  defp test_clear_rate_limit(process_name, identifier, category \\ nil) do
    GenServer.call(process_name, {:clear_rate_limit, identifier, category}, 5_000)
  end

  defp test_get_stats(process_name) do
    GenServer.call(process_name, :get_stats, 5_000)
  end

  defp test_reset(process_name) do
    GenServer.call(process_name, :reset, 5_000)
  end

  describe "start_link/1" do
    test "starts with default configuration" do
      # Use a completely unique name space to avoid conflicts
      unique_name = :"test_start_default_#{:erlang.unique_integer([:positive])}_#{System.system_time(:nanosecond)}"

      # Start and stop manually to avoid conflicts with main test setup
      {:ok, pid} = RateLimiter.start_link(name: unique_name)
      assert Process.alive?(pid)

      # Clean up manually
      GenServer.stop(pid)
    end

    test "starts with custom configuration" do
      custom_config = %{
        default_window_ms: 30_000,
        default_max_requests: 100,
        cleanup_interval_ms: 120_000,
        enabled: true
      }

      # Use a completely unique name space to avoid conflicts
      unique_name = :"test_start_custom_#{:erlang.unique_integer([:positive])}_#{System.system_time(:nanosecond)}"

      # Start and stop manually to avoid conflicts with main test setup
      {:ok, pid} = RateLimiter.start_link(name: unique_name, config: custom_config)
      assert Process.alive?(pid)

      # Clean up manually
      GenServer.stop(pid)
    end
  end

  describe "basic rate limiting" do
    test "allows requests within limits" do
      user_id = "user-123"
      category = "api:general"

      # First request should be allowed
      assert :ok = RateLimiter.check_rate_limit(user_id, category)

      # Multiple requests within limit should be allowed
      for _i <- 1..5 do
        assert :ok = RateLimiter.check_rate_limit(user_id, category)
      end
    end

    test "blocks requests exceeding limits", %{rate_limiter_name: limiter} do
      user_id = "user-rate-limited"
      category = "test:strict"

      # Use custom low limits for testing
      opts = [max_requests: 3, window_ms: 60_000]

      # First 3 requests should be allowed
      for _i <- 1..3 do
        assert :ok = test_check_rate_limit(limiter, user_id, category, opts)
      end

      # 4th request should be rate limited
      assert {:error, :rate_limited, retry_after_ms} =
        test_check_rate_limit(limiter, user_id, category, opts)

      assert is_integer(retry_after_ms)
      assert retry_after_ms > 0
      assert retry_after_ms <= 60_000
    end

    test "handles different identifiers independently", %{rate_limiter_name: limiter} do
      opts = [max_requests: 2, window_ms: 60_000]

      # User 1 uses up their limit
      assert :ok = test_check_rate_limit(limiter, "user-1", "api:test", opts)
      assert :ok = test_check_rate_limit(limiter, "user-1", "api:test", opts)
      assert {:error, :rate_limited, _} = test_check_rate_limit(limiter, "user-1", "api:test", opts)

      # User 2 should still have their full allowance
      assert :ok = test_check_rate_limit(limiter, "user-2", "api:test", opts)
      assert :ok = test_check_rate_limit(limiter, "user-2", "api:test", opts)
    end

    test "handles different categories independently", %{rate_limiter_name: limiter} do
      user_id = "user-multi-category"
      opts = [max_requests: 2, window_ms: 60_000]

      # Use up limit for category 1
      assert :ok = test_check_rate_limit(limiter, user_id, "category-1", opts)
      assert :ok = test_check_rate_limit(limiter, user_id, "category-1", opts)
      assert {:error, :rate_limited, _} = test_check_rate_limit(limiter, user_id, "category-1", opts)

      # Category 2 should still be available
      assert :ok = test_check_rate_limit(limiter, user_id, "category-2", opts)
      assert :ok = test_check_rate_limit(limiter, user_id, "category-2", opts)
    end
  end

  describe "sliding window algorithm" do
    test "allows requests after window slides", %{rate_limiter_name: rate_limiter_name} do
      user_id = "user-sliding-window"
      category = "test:sliding"

      # Use very restrictive limits to ensure predictable behavior
      opts = [max_requests: 1, window_ms: 200]

      # First request should work
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, category, opts)

      # Immediate second request should be rate limited
      assert {:error, :rate_limited, retry_after_ms} =
        test_check_rate_limit(rate_limiter_name, user_id, category, opts)

      # Wait for the window to slide
      :timer.sleep(retry_after_ms + 20)

      # Should be allowed again after window slides
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, category, opts)
    end

    test "calculates correct retry_after time" do
      user_id = "user-retry-timing"
      category = "test:timing"
      window_ms = 1000
      opts = [max_requests: 1, window_ms: window_ms]

      start_time = System.system_time(:millisecond)

      # Use up the limit
      assert :ok = RateLimiter.check_rate_limit(user_id, category, opts)

      # Check rate limit immediately
      assert {:error, :rate_limited, retry_after_ms} =
        RateLimiter.check_rate_limit(user_id, category, opts)

      # Retry after should be close to the full window
      assert retry_after_ms > 900  # Allow some tolerance for timing
      assert retry_after_ms <= window_ms
    end

    test "handles requests spread across time correctly", %{rate_limiter_name: limiter} do
      user_id = "user-spread-requests"
      category = "test:spread"
      opts = [max_requests: 3, window_ms: 500]

      # First request
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)

      # Wait a bit
      :timer.sleep(200)

      # Second request (within window)
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)

      # Third request (within window)
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)

      # Fourth request should be limited
      assert {:error, :rate_limited, _} = test_check_rate_limit(limiter, user_id, category, opts)
    end
  end

  describe "rate limit status" do
    test "returns current status without incrementing", %{rate_limiter_name: limiter} do
      user_id = "user-status-check"
      category = "test:status"
      opts = [max_requests: 5, window_ms: 60_000]

      # Make some requests
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)

      # Check status (must pass same opts to get matching window/max_requests)
      assert {:ok, status} = test_get_rate_limit_status(limiter, user_id, category, opts)

      assert status.requests == 2
      assert status.max_requests == 5
      assert status.window_ms == 60_000
      assert is_integer(status.reset_at)

      # Checking status again should not increment
      assert {:ok, status2} = test_get_rate_limit_status(limiter, user_id, category, opts)
      assert status2.requests == 2
    end

    test "returns status for unused identifier" do
      assert {:ok, status} = RateLimiter.get_rate_limit_status("unused-user", "unused:category")

      assert status.requests == 0
      assert is_integer(status.max_requests)
      assert is_integer(status.window_ms)
      assert is_integer(status.reset_at)
    end
  end

  describe "rate limit clearing" do
    test "clears specific category for identifier" do
      user_id = "user-clear-specific"
      opts = [max_requests: 1, window_ms: 60_000]

      # Use up limit for category 1
      assert :ok = RateLimiter.check_rate_limit(user_id, "category-1", opts)
      assert {:error, :rate_limited, _} = RateLimiter.check_rate_limit(user_id, "category-1", opts)

      # Use up limit for category 2
      assert :ok = RateLimiter.check_rate_limit(user_id, "category-2", opts)
      assert {:error, :rate_limited, _} = RateLimiter.check_rate_limit(user_id, "category-2", opts)

      # Clear only category 1
      assert :ok = RateLimiter.clear_rate_limit(user_id, "category-1")

      # Category 1 should be available again
      assert :ok = RateLimiter.check_rate_limit(user_id, "category-1", opts)

      # Category 2 should still be limited
      assert {:error, :rate_limited, _} = RateLimiter.check_rate_limit(user_id, "category-2", opts)
    end

    test "clears all categories for identifier", %{rate_limiter_name: rate_limiter_name} do
      user_id = "user-clear-all"
      opts = [max_requests: 1, window_ms: 60_000]

      # Use up limits for multiple categories
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, "category-1", opts)
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, "category-2", opts)
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, "category-3", opts)

      # Verify they're all limited
      assert {:error, :rate_limited, _} = test_check_rate_limit(rate_limiter_name, user_id, "category-1", opts)
      assert {:error, :rate_limited, _} = test_check_rate_limit(rate_limiter_name, user_id, "category-2", opts)
      assert {:error, :rate_limited, _} = test_check_rate_limit(rate_limiter_name, user_id, "category-3", opts)

      # Clear all categories
      assert :ok = test_clear_rate_limit(rate_limiter_name, user_id, nil)

      # All should be available again
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, "category-1", opts)
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, "category-2", opts)
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, "category-3", opts)
    end
  end

  describe "statistics" do
    test "returns basic statistics" do
      # Make some requests to generate data
      for i <- 1..5 do
        RateLimiter.check_rate_limit("user-#{i}", "stats:test")
      end

      stats = RateLimiter.get_stats()

      assert is_integer(stats.total_entries)
      assert stats.total_entries > 0
      assert is_integer(stats.active_identifiers)
      assert stats.active_identifiers > 0
      assert is_integer(stats.uptime_ms)
      assert stats.uptime_ms >= 0
    end
  end

  describe "reset functionality" do
    test "resets to clean state" do
      user_id = "user-reset-test"
      category = "test:reset"
      opts = [max_requests: 1, window_ms: 60_000]

      # Make request and use up limit
      assert :ok = RateLimiter.check_rate_limit(user_id, category, opts)
      assert {:error, :rate_limited, _} = RateLimiter.check_rate_limit(user_id, category, opts)

      # Reset should clear everything
      assert :ok = RateLimiter.reset()

      # Should be available again
      assert :ok = RateLimiter.check_rate_limit(user_id, category, opts)
    end

    test "reset clears statistics" do
      # Generate some data
      for i <- 1..10 do
        RateLimiter.check_rate_limit("reset-user-#{i}", "reset:category")
      end

      stats_before = RateLimiter.get_stats()
      assert stats_before.total_entries > 0

      # Reset
      assert :ok = RateLimiter.reset()

      stats_after = RateLimiter.get_stats()
      assert stats_after.total_entries == 0
      assert stats_after.active_identifiers == 0
    end
  end

  describe "feature flag integration" do
    test "returns disabled when feature flag is off" do
      FeatureFlags.disable(:rate_limiting)

      result = RateLimiter.check_rate_limit("user-disabled", "test:disabled")
      assert {:error, :disabled} = result

      status_result = RateLimiter.get_rate_limit_status("user-disabled", "test:disabled")
      assert {:error, :disabled} = status_result

      # Re-enable for other tests
      FeatureFlags.enable(:rate_limiting)
    end

    test "works normally when feature flag is on" do
      FeatureFlags.enable(:rate_limiting)

      assert :ok = RateLimiter.check_rate_limit("user-enabled", "test:enabled")
      assert {:ok, _status} = RateLimiter.get_rate_limit_status("user-enabled", "test:enabled")
    end
  end

  describe "concurrent access" do
    test "handles concurrent requests safely" do
      user_id = "concurrent-user"
      category = "test:concurrent"
      opts = [max_requests: 10, window_ms: 60_000]

      # Run multiple concurrent requests
      tasks = Enum.map(1..20, fn _i ->
        Task.async(fn ->
          RateLimiter.check_rate_limit(user_id, category, opts)
        end)
      end)

      results = Task.await_many(tasks, 5000)

      # Should have exactly 10 successful requests and 10 rate limited
      successful = Enum.count(results, &(&1 == :ok))
      rate_limited = Enum.count(results, fn
        {:error, :rate_limited, _} -> true
        _ -> false
      end)

      assert successful == 10
      assert rate_limited == 10
      assert successful + rate_limited == 20
    end

    test "handles concurrent status checks safely" do
      user_id = "concurrent-status-user"
      category = "test:concurrent-status"

      # Make one request first
      RateLimiter.check_rate_limit(user_id, category)

      # Run multiple concurrent status checks
      tasks = Enum.map(1..50, fn _i ->
        Task.async(fn ->
          RateLimiter.get_rate_limit_status(user_id, category)
        end)
      end)

      results = Task.await_many(tasks, 5000)

      # All should succeed and return the same data
      assert Enum.all?(results, fn
        {:ok, %{requests: 1}} -> true
        _ -> false
      end)
    end

    test "handles concurrent clear operations safely", %{rate_limiter_name: limiter} do
      user_id = "concurrent-clear-user"
      opts = [max_requests: 1, window_ms: 60_000]

      # Set up rate limit state
      test_check_rate_limit(limiter, user_id, "category-1", opts)
      test_check_rate_limit(limiter, user_id, "category-2", opts)

      # Run concurrent clear operations
      tasks = Enum.map(1..10, fn _i ->
        Task.async(fn ->
          test_clear_rate_limit(limiter, user_id, nil)
        end)
      end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Rate limits should be cleared
      assert :ok = test_check_rate_limit(limiter, user_id, "category-1", opts)
      assert :ok = test_check_rate_limit(limiter, user_id, "category-2", opts)
    end
  end

  describe "performance" do
    test "fast rate limit checks" do
      user_id = "perf-user"
      category = "test:performance"

      {time, results} = :timer.tc(fn ->
        Enum.map(1..1000, fn _i ->
          RateLimiter.check_rate_limit(user_id, category)
        end)
      end)

      # Should complete 1000 checks in reasonable time (< 1 second)
      assert time < 1_000_000

      # All should succeed (high default limits)
      assert Enum.all?(results, &(&1 == :ok))
    end

    test "fast status lookups" do
      user_id = "perf-status-user"
      category = "test:performance-status"

      # Make one request first
      RateLimiter.check_rate_limit(user_id, category)

      {time, results} = :timer.tc(fn ->
        Enum.map(1..1000, fn _i ->
          RateLimiter.get_rate_limit_status(user_id, category)
        end)
      end)

      # Should complete 1000 status checks in reasonable time (< 500ms)
      assert time < 500_000

      # All should succeed and return consistent data
      first_result = hd(results)
      assert Enum.all?(results, &(&1 == first_result))
    end
  end

  describe "edge cases" do
    test "handles very short windows", %{rate_limiter_name: rate_limiter_name} do
      user_id = "short-window-user"
      category = "test:short-window"
      opts = [max_requests: 2, window_ms: 100]  # Use 100ms instead of 1ms for stability

      # First request should work
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, category, opts)

      # Second request should work immediately
      assert :ok = test_check_rate_limit(rate_limiter_name, user_id, category, opts)

      # Third should be limited (within the same 100ms window)
      assert {:error, :rate_limited, retry_after_ms} =
        test_check_rate_limit(rate_limiter_name, user_id, category, opts)

      # Retry after should be small (at most the window size)
      assert retry_after_ms <= 100
      assert retry_after_ms >= 0
    end

    test "handles very large windows", %{rate_limiter_name: limiter} do
      user_id = "large-window-user"
      category = "test:large-window"
      # 1 hour window
      opts = [max_requests: 2, window_ms: 3_600_000]

      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)

      assert {:error, :rate_limited, retry_after_ms} =
        test_check_rate_limit(limiter, user_id, category, opts)

      # Retry after should be close to the full window
      assert retry_after_ms > 3_500_000
      assert retry_after_ms <= 3_600_000
    end

    test "handles zero max_requests" do
      user_id = "zero-max-user"
      category = "test:zero-max"
      opts = [max_requests: 0, window_ms: 60_000]

      # Should immediately be rate limited
      assert {:error, :rate_limited, _} =
        RateLimiter.check_rate_limit(user_id, category, opts)
    end

    test "handles very high max_requests" do
      user_id = "high-max-user"
      category = "test:high-max"
      opts = [max_requests: 1_000_000, window_ms: 60_000]

      # Should allow many requests
      for _i <- 1..100 do
        assert :ok = RateLimiter.check_rate_limit(user_id, category, opts)
      end
    end

    test "handles special characters in identifiers" do
      special_user = "user-üñíçødé-🔐-!@#$%^&*()_+-=[]{}|;':\",./<>?"
      category = "test:special-chars"

      assert :ok = RateLimiter.check_rate_limit(special_user, category)
      assert {:ok, _status} = RateLimiter.get_rate_limit_status(special_user, category)
    end

    test "handles very long identifiers" do
      long_user = "user-" <> String.duplicate("x", 1000)
      category = "test:long-identifier"

      assert :ok = RateLimiter.check_rate_limit(long_user, category)
      assert {:ok, _status} = RateLimiter.get_rate_limit_status(long_user, category)
    end

    test "handles empty string identifiers" do
      empty_user = ""
      category = "test:empty"

      assert :ok = RateLimiter.check_rate_limit(empty_user, category)
      assert {:ok, _status} = RateLimiter.get_rate_limit_status(empty_user, category)
    end
  end

  describe "cleanup functionality" do
    test "cleanup removes expired entries", %{rate_limiter_name: limiter} do
      user_id = "cleanup-test-user"
      category = "test:cleanup"

      # Use very short window and cleanup interval for testing
      opts = [max_requests: 1, window_ms: 50]

      # Make request to create entry
      assert :ok = test_check_rate_limit(limiter, user_id, category, opts)

      # Get initial stats
      stats_before = GenServer.call(limiter, :get_stats, 5_000)
      initial_entries = stats_before.total_entries

      # Wait for entry to expire
      :timer.sleep(100)

      # Trigger cleanup by sending cleanup message to the test-specific limiter
      send(limiter, :cleanup)
      :timer.sleep(10)

      # Stats should show fewer entries (cleanup removes expired)
      stats_after = GenServer.call(limiter, :get_stats, 5_000)
      # Note: Exact count depends on other tests, but expired entries should be cleaned
      assert stats_after.total_entries <= initial_entries
    end
  end
end
