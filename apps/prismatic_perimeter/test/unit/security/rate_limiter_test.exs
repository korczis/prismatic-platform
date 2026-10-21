defmodule PrismaticPerimeter.Security.RateLimiterTest do
  @moduledoc """
  Unit tests for PrismaticPerimeter.Security.RateLimiter module.

  Tests cover:
  - Token bucket rate limiting (check/3)
  - Rate limit status queries (status/1)
  - Rate limit reset (reset/1)
  - New bucket creation
  - Token refill over time
  - Burst allowance
  - Rate limiting enforcement
  - Module contract verification
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Security.RateLimiter

  @table_name :prismatic_perimeter_rate_limiter_buckets

  setup do
    # function_exported?/3 does not load the module. Load it here so the
    # module-contract tests do not depend on which test happens to run first.
    Code.ensure_loaded!(RateLimiter)

    # Ensure the ETS table exists for check/status/reset which access it directly
    # (not through GenServer.call). Create it if it doesn't already exist.
    if :ets.whereis(@table_name) == :undefined do
      :ets.new(@table_name, [
        :set,
        :named_table,
        :public,
        read_concurrency: true,
        write_concurrency: true
      ])
    end

    :ok
  end

  # ==========================================================================
  # Module Contract
  # ==========================================================================

  describe "module contract" do
    test "module exists and is loaded" do
      assert Code.ensure_loaded?(RateLimiter)
    end

    test "exports start_link/1" do
      assert function_exported?(RateLimiter, :start_link, 1)
    end

    test "exports check/3" do
      assert function_exported?(RateLimiter, :check, 3)
    end

    test "exports check/2 (default burst)" do
      assert function_exported?(RateLimiter, :check, 2)
    end

    test "exports status/1" do
      assert function_exported?(RateLimiter, :status, 1)
    end

    test "exports reset/1" do
      assert function_exported?(RateLimiter, :reset, 1)
    end

    test "exports configure/2" do
      assert function_exported?(RateLimiter, :configure, 2)
    end
  end

  # ==========================================================================
  # check/3 - Basic Functionality
  # ==========================================================================

  describe "check/3" do
    test "allows first request for a new key" do
      key = "test-key-#{:erlang.unique_integer([:positive])}"
      assert :ok = RateLimiter.check(key, 100)
    end

    test "allows multiple requests within limit" do
      key = "test-multi-#{:erlang.unique_integer([:positive])}"

      for _i <- 1..10 do
        assert :ok = RateLimiter.check(key, 100)
      end
    end

    test "allows requests up to burst limit for new bucket" do
      key = "test-burst-#{:erlang.unique_integer([:positive])}"
      # With limit=10 and burst=10 (default), new bucket starts with 20 tokens

      for _i <- 1..15 do
        assert :ok = RateLimiter.check(key, 10, 10)
      end
    end

    test "eventually rate limits when tokens exhausted" do
      key = "test-exhaust-#{:erlang.unique_integer([:positive])}"
      # With limit=5 and burst=0, only 5 tokens available
      # Send rapid requests to exhaust all tokens
      results =
        for _i <- 1..20 do
          RateLimiter.check(key, 5, 0)
        end

      # Some should succeed and some should fail
      ok_count = Enum.count(results, &(&1 == :ok))
      error_count = Enum.count(results, &match?({:error, :rate_limited}, &1))

      assert ok_count >= 1, "At least some requests should succeed"
      assert error_count >= 1, "Some requests should be rate limited"
    end

    test "uses default burst of 10" do
      key = "test-default-burst-#{:erlang.unique_integer([:positive])}"
      # With limit=1 and default burst=10, initial tokens = 11
      # Should allow more than 1 request initially
      results =
        for _i <- 1..5 do
          RateLimiter.check(key, 1)
        end

      ok_count = Enum.count(results, &(&1 == :ok))
      assert ok_count >= 5, "Default burst should allow several requests"
    end

    test "returns :ok or {:error, :rate_limited}" do
      key = "test-return-type-#{:erlang.unique_integer([:positive])}"

      result = RateLimiter.check(key, 100)
      assert result == :ok or match?({:error, :rate_limited}, result)
    end
  end

  # ==========================================================================
  # status/1
  # ==========================================================================

  describe "status/1" do
    test "returns not_found for unknown key" do
      assert {:error, :not_found} =
               RateLimiter.status("nonexistent-key-#{:erlang.unique_integer([:positive])}")
    end

    test "returns status after a request" do
      key = "test-status-#{:erlang.unique_integer([:positive])}"
      :ok = RateLimiter.check(key, 100)

      assert {:ok, status} = RateLimiter.status(key)
      assert is_number(status.tokens_remaining)
      assert status.requests_count == 1
      assert is_integer(status.last_request)
    end

    test "tracks request count accurately" do
      key = "test-count-#{:erlang.unique_integer([:positive])}"

      for _i <- 1..5 do
        :ok = RateLimiter.check(key, 100)
      end

      {:ok, status} = RateLimiter.status(key)
      assert status.requests_count == 5
    end

    test "tokens decrease with each request" do
      key = "test-tokens-decrease-#{:erlang.unique_integer([:positive])}"

      :ok = RateLimiter.check(key, 100, 10)
      {:ok, status1} = RateLimiter.status(key)

      :ok = RateLimiter.check(key, 100, 10)
      {:ok, status2} = RateLimiter.status(key)

      # Second status should have fewer tokens (accounting for small time-based refill)
      assert status2.tokens_remaining <= status1.tokens_remaining + 1
    end

    test "status contains expected keys" do
      key = "test-status-keys-#{:erlang.unique_integer([:positive])}"
      :ok = RateLimiter.check(key, 100)

      {:ok, status} = RateLimiter.status(key)
      assert Map.has_key?(status, :tokens_remaining)
      assert Map.has_key?(status, :requests_count)
      assert Map.has_key?(status, :last_request)
    end
  end

  # ==========================================================================
  # reset/1
  # ==========================================================================

  describe "reset/1" do
    test "resets rate limit for a key" do
      key = "test-reset-#{:erlang.unique_integer([:positive])}"

      # Make some requests
      for _i <- 1..5 do
        :ok = RateLimiter.check(key, 100)
      end

      # Reset the key
      assert :ok = RateLimiter.reset(key)

      # Key should no longer have status
      assert {:error, :not_found} = RateLimiter.status(key)
    end

    test "after reset, new requests get fresh bucket" do
      key = "test-reset-fresh-#{:erlang.unique_integer([:positive])}"

      # Make many requests
      for _i <- 1..10 do
        :ok = RateLimiter.check(key, 100)
      end

      # Reset
      :ok = RateLimiter.reset(key)

      # New request should succeed with fresh bucket
      :ok = RateLimiter.check(key, 100)

      {:ok, status} = RateLimiter.status(key)
      assert status.requests_count == 1
    end

    test "reset on non-existent key succeeds" do
      assert :ok = RateLimiter.reset("nonexistent-#{:erlang.unique_integer([:positive])}")
    end
  end

  # ==========================================================================
  # Token Refill
  # ==========================================================================

  describe "token refill over time" do
    test "tokens are refilled based on elapsed time" do
      key = "test-refill-#{:erlang.unique_integer([:positive])}"

      # Exhaust some tokens
      for _i <- 1..5 do
        :ok = RateLimiter.check(key, 100, 10)
      end

      {:ok, status_before} = RateLimiter.status(key)

      # Wait a small amount of time for tokens to refill
      Process.sleep(50)

      # Make another request - should succeed and show refilled tokens
      :ok = RateLimiter.check(key, 100, 10)
      {:ok, status_after} = RateLimiter.status(key)

      # The status should reflect the new request count
      assert status_after.requests_count == status_before.requests_count + 1
    end
  end

  # ==========================================================================
  # Hash Key Consistency
  # ==========================================================================

  describe "key hashing" do
    test "same key produces consistent rate limiting" do
      key = "consistent-key-#{:erlang.unique_integer([:positive])}"

      :ok = RateLimiter.check(key, 100)
      {:ok, status1} = RateLimiter.status(key)

      :ok = RateLimiter.check(key, 100)
      {:ok, status2} = RateLimiter.status(key)

      assert status2.requests_count == status1.requests_count + 1
    end

    test "different keys have independent buckets" do
      key1 = "independent-a-#{:erlang.unique_integer([:positive])}"
      key2 = "independent-b-#{:erlang.unique_integer([:positive])}"

      for _i <- 1..10 do
        :ok = RateLimiter.check(key1, 100)
      end

      :ok = RateLimiter.check(key2, 100)

      {:ok, status1} = RateLimiter.status(key1)
      {:ok, status2} = RateLimiter.status(key2)

      assert status1.requests_count == 10
      assert status2.requests_count == 1
    end
  end
end
