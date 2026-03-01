defmodule PrismaticResilience.RateLimiterTest do
  use ExUnit.Case, async: false

  alias PrismaticResilience.RateLimiter

  setup do
    name = :"rl_test_#{System.unique_integer([:positive])}"
    {:ok, name: name}
  end

  describe "token_bucket" do
    test "allows requests within limit", %{name: name} do
      {:ok, _} = RateLimiter.start_link(name: name, algorithm: :token_bucket, max_tokens: 5)

      for _ <- 1..5 do
        assert :ok = RateLimiter.check(name, "user:1")
      end
    end

    test "rejects requests beyond limit", %{name: name} do
      {:ok, _} = RateLimiter.start_link(name: name, algorithm: :token_bucket, max_tokens: 3)

      for _ <- 1..3 do
        assert :ok = RateLimiter.check(name, "user:1")
      end

      assert {:error, :rate_limited, retry_after} = RateLimiter.check(name, "user:1")
      assert is_integer(retry_after)
      assert retry_after > 0
    end

    test "tracks keys independently", %{name: name} do
      {:ok, _} = RateLimiter.start_link(name: name, algorithm: :token_bucket, max_tokens: 2)

      assert :ok = RateLimiter.check(name, "user:1")
      assert :ok = RateLimiter.check(name, "user:1")
      assert {:error, :rate_limited, _} = RateLimiter.check(name, "user:1")

      # Different key still has full quota
      assert :ok = RateLimiter.check(name, "user:2")
      assert :ok = RateLimiter.check(name, "user:2")
    end

    test "refills tokens over time", %{name: name} do
      {:ok, _} =
        RateLimiter.start_link(
          name: name,
          algorithm: :token_bucket,
          max_tokens: 2,
          refill_rate: 2,
          refill_interval: 50
        )

      # Exhaust tokens
      assert :ok = RateLimiter.check(name, "user:1")
      assert :ok = RateLimiter.check(name, "user:1")
      assert {:error, :rate_limited, _} = RateLimiter.check(name, "user:1")

      # Wait for refill
      Process.sleep(100)

      # Should have tokens again
      assert :ok = RateLimiter.check(name, "user:1")
    end

    test "get_info returns token state", %{name: name} do
      {:ok, _} = RateLimiter.start_link(name: name, algorithm: :token_bucket, max_tokens: 10)

      RateLimiter.check(name, "user:1")

      info = RateLimiter.get_info(name, "user:1")
      assert info.algorithm == :token_bucket
      assert info.remaining_tokens == 9
      assert info.max_tokens == 10
    end

    test "get_info for unknown key returns full capacity", %{name: name} do
      {:ok, _} = RateLimiter.start_link(name: name, algorithm: :token_bucket, max_tokens: 10)

      info = RateLimiter.get_info(name, "unknown")
      assert info.remaining_tokens == 10
    end
  end

  describe "sliding_window" do
    test "allows requests within window limit", %{name: name} do
      {:ok, _} =
        RateLimiter.start_link(
          name: name,
          algorithm: :sliding_window,
          max_tokens: 5,
          window_ms: 60_000
        )

      for _ <- 1..5 do
        assert :ok = RateLimiter.check(name, "user:1")
      end
    end

    test "rejects when window limit exceeded", %{name: name} do
      {:ok, _} =
        RateLimiter.start_link(
          name: name,
          algorithm: :sliding_window,
          max_tokens: 3,
          window_ms: 60_000
        )

      for _ <- 1..3 do
        assert :ok = RateLimiter.check(name, "user:1")
      end

      assert {:error, :rate_limited, retry_after} = RateLimiter.check(name, "user:1")
      assert is_integer(retry_after)
    end

    test "allows requests after window expires", %{name: name} do
      {:ok, _} =
        RateLimiter.start_link(
          name: name,
          algorithm: :sliding_window,
          max_tokens: 2,
          window_ms: 50
        )

      assert :ok = RateLimiter.check(name, "user:1")
      assert :ok = RateLimiter.check(name, "user:1")
      assert {:error, :rate_limited, _} = RateLimiter.check(name, "user:1")

      # Wait for window to expire
      Process.sleep(100)

      assert :ok = RateLimiter.check(name, "user:1")
    end

    test "get_info returns window state", %{name: name} do
      {:ok, _} =
        RateLimiter.start_link(
          name: name,
          algorithm: :sliding_window,
          max_tokens: 10,
          window_ms: 60_000
        )

      RateLimiter.check(name, "user:1")
      RateLimiter.check(name, "user:1")

      info = RateLimiter.get_info(name, "user:1")
      assert info.algorithm == :sliding_window
      assert info.current_count == 2
      assert info.max_requests == 10
    end
  end

  describe "reset_key/2" do
    test "resets rate limit for a key", %{name: name} do
      {:ok, _} = RateLimiter.start_link(name: name, algorithm: :token_bucket, max_tokens: 2)

      assert :ok = RateLimiter.check(name, "user:1")
      assert :ok = RateLimiter.check(name, "user:1")
      assert {:error, :rate_limited, _} = RateLimiter.check(name, "user:1")

      # Reset
      assert :ok = RateLimiter.reset_key(name, "user:1")

      # Full quota again
      assert :ok = RateLimiter.check(name, "user:1")
      assert :ok = RateLimiter.check(name, "user:1")
    end
  end
end
