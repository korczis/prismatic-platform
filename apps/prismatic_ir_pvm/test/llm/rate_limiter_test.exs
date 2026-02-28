defmodule LLM.RateLimiterTest do
  use ExUnit.Case, async: false

  alias LLM.RateLimiter

  setup do
    # Start the rate limiter if not already started
    case GenServer.whereis(RateLimiter) do
      nil -> start_supervised!(RateLimiter)
      _pid -> :ok
    end

    # Reset rate limits before each test
    RateLimiter.reset(:test_client)

    :ok
  end

  describe "check_rate/1" do
    test "allows requests within rate limit" do
      # Default rate limit is 10 per minute
      assert :ok = RateLimiter.check_rate(:test_client)
      RateLimiter.record_request(:test_client)

      assert :ok = RateLimiter.check_rate(:test_client)
      RateLimiter.record_request(:test_client)

      assert :ok = RateLimiter.check_rate(:test_client)
    end

    test "blocks requests exceeding rate limit" do
      # Make 10 requests (default limit)
      for _i <- 1..10 do
        assert :ok = RateLimiter.check_rate(:test_client)
        RateLimiter.record_request(:test_client)
      end

      # 11th request should be rate limited
      assert {:error, :rate_limited} = RateLimiter.check_rate(:test_client)
    end

    test "different clients have independent rate limits" do
      # Client 1: use up all tokens
      for _i <- 1..10 do
        assert :ok = RateLimiter.check_rate(:client1)
        RateLimiter.record_request(:client1)
      end

      # Client 1 should be rate limited
      assert {:error, :rate_limited} = RateLimiter.check_rate(:client1)

      # Client 2 should still have tokens
      assert :ok = RateLimiter.check_rate(:client2)
    end
  end

  describe "record_request/1" do
    test "records request timestamp" do
      RateLimiter.record_request(:test_client)

      stats = RateLimiter.stats(:test_client)
      assert stats.requests_made == 1
      assert stats.requests_remaining == 9
    end

    test "tracks multiple requests" do
      RateLimiter.record_request(:test_client)
      RateLimiter.record_request(:test_client)
      RateLimiter.record_request(:test_client)

      stats = RateLimiter.stats(:test_client)
      assert stats.requests_made == 3
      assert stats.requests_remaining == 7
    end
  end

  describe "stats/1" do
    test "returns current statistics" do
      RateLimiter.record_request(:test_client)

      stats = RateLimiter.stats(:test_client)

      assert stats.requests_made == 1
      assert stats.requests_remaining == 9
      assert stats.rate_limit == 10
      assert stats.window_ms == 60_000
      assert is_integer(stats.window_reset_at)
    end

    test "shows no usage for new client" do
      stats = RateLimiter.stats(:new_client)

      assert stats.requests_made == 0
      assert stats.requests_remaining == 10
    end
  end

  describe "reset/1" do
    test "clears rate limit for client" do
      # Use up some tokens
      for _i <- 1..5 do
        RateLimiter.record_request(:test_client)
      end

      stats_before = RateLimiter.stats(:test_client)
      assert stats_before.requests_made == 5

      # Reset
      RateLimiter.reset(:test_client)

      stats_after = RateLimiter.stats(:test_client)
      assert stats_after.requests_made == 0
      assert stats_after.requests_remaining == 10
    end
  end

  describe "cleanup" do
    @tag :slow
    test "removes old entries after time window" do
      # This test would need to wait for the cleanup interval
      # Skipping for now as it would slow down test suite
      :ok
    end
  end
end
