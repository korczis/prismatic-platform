defmodule AppIde.Security.RateLimiterTest do
  use ExUnit.Case, async: false

  alias AppIde.Security.RateLimiter

  setup do
    session_id = "test_session_#{System.unique_integer([:positive])}"
    on_exit(fn -> RateLimiter.reset(session_id) end)
    %{session_id: session_id}
  end

  describe "check/2" do
    test "allows requests under the limit", %{session_id: session_id} do
      assert :ok = RateLimiter.check(session_id, max_requests: 5)
      assert :ok = RateLimiter.check(session_id, max_requests: 5)
      assert :ok = RateLimiter.check(session_id, max_requests: 5)
    end

    test "blocks requests over the limit", %{session_id: session_id} do
      # Fill up the limit
      for _i <- 1..3 do
        assert :ok = RateLimiter.check(session_id, max_requests: 3, window_ms: 60_000)
      end

      # Next request should be blocked
      assert {:error, :rate_limited} =
               RateLimiter.check(session_id, max_requests: 3, window_ms: 60_000)
    end
  end

  describe "reset/1" do
    test "clears rate limit counter", %{session_id: session_id} do
      # Fill up the limit
      for _i <- 1..3 do
        RateLimiter.check(session_id, max_requests: 3, window_ms: 60_000)
      end

      # Reset
      assert :ok = RateLimiter.reset(session_id)

      # Should be allowed again
      assert :ok = RateLimiter.check(session_id, max_requests: 3, window_ms: 60_000)
    end
  end
end
