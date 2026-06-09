defmodule PrismaticWeb.RateLimiterTest do
  @moduledoc """
  Tests for the ETS-backed `PrismaticWeb.RateLimiter`.

  The limiter self-bootstraps its named ETS table on first use, so these tests
  exercise the public API directly without starting the GenServer. Each test
  uses a unique token so the shared, named table does not leak state between
  tests (hence `async: false`).
  """
  use ExUnit.Case, async: false

  alias PrismaticWeb.RateLimiter

  defp unique_token do
    "test:" <> Integer.to_string(System.unique_integer([:positive]))
  end

  describe "check_limit/2" do
    test "allows requests up to the limit, then blocks" do
      token = unique_token()

      # First `limit` requests are within budget.
      for _ <- 1..3 do
        assert :ok = RateLimiter.check_limit(token, 3)
      end

      # The next request exceeds the limit.
      assert {:error, :rate_limit_exceeded} = RateLimiter.check_limit(token, 3)
    end

    test "keeps separate buckets per token" do
      token_a = unique_token()
      token_b = unique_token()

      assert {:error, :rate_limit_exceeded} =
               (fn ->
                  RateLimiter.check_limit(token_a, 1)
                  RateLimiter.check_limit(token_a, 1)
                end).()

      # token_b is untouched by token_a's exhaustion.
      assert :ok = RateLimiter.check_limit(token_b, 1)
    end
  end

  describe "get_count/1" do
    test "reflects the number of requests in the window" do
      token = unique_token()
      assert RateLimiter.get_count(token) == 0

      RateLimiter.check_limit(token, 10)
      RateLimiter.check_limit(token, 10)

      assert RateLimiter.get_count(token) == 2
    end
  end

  describe "reset/1" do
    test "clears the counter so the token is fresh again" do
      token = unique_token()
      RateLimiter.check_limit(token, 1)
      assert {:error, :rate_limit_exceeded} = RateLimiter.check_limit(token, 1)

      assert :ok = RateLimiter.reset(token)
      assert RateLimiter.get_count(token) == 0
      assert :ok = RateLimiter.check_limit(token, 1)
    end
  end
end
