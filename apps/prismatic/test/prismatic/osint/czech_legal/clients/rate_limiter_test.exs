defmodule Prismatic.OSINT.CzechLegal.Clients.RateLimiterTest do
  use ExUnit.Case, async: true
  doctest Prismatic.OSINT.CzechLegal.Clients.RateLimiter
  alias Prismatic.OSINT.CzechLegal.Clients.RateLimiter

  setup do
    # Only start if not already running (test isolation)
    unless Process.whereis(RateLimiter) do
      # ETS table might exist from previous test or application
      try do
        :ets.delete(:osint_czech_legal_rate_limits)
      catch
        :error, :badarg -> :ok
      end

      {:ok, _pid} = start_supervised(RateLimiter)
    end

    # Reset client for testing
    RateLimiter.reset(__MODULE__)

    :ok
  end

  describe "check_rate/2" do
    test "allows requests within rate limit" do
      # Configure a generous rate limit
      RateLimiter.configure(__MODULE__, rate: {10, :second}, bucket_size: 10)

      # First request should be allowed
      assert :ok = RateLimiter.check_rate(__MODULE__, {10, :second})

      # Second request should also be allowed (within budget)
      assert :ok = RateLimiter.check_rate(__MODULE__, {10, :second})
    end

    test "denies requests exceeding rate limit" do
      # Configure a tight rate limit
      RateLimiter.configure(__MODULE__, rate: {1, :second}, bucket_size: 2)

      # First two requests should be allowed
      assert :ok = RateLimiter.check_rate(__MODULE__, {1, :second})
      assert :ok = RateLimiter.check_rate(__MODULE__, {1, :second})

      # Third request should be denied (bucket empty)
      assert {:error, :rate_limited} = RateLimiter.check_rate(__MODULE__, {1, :second})
    end

    test "initializes client on first check" do
      # First check should auto-initialize
      assert :ok = RateLimiter.check_rate(__MODULE__, {5, :second})

      # Should have stats now
      assert {:ok, stats} = RateLimiter.get_stats(__MODULE__)
      assert is_integer(stats.tokens)
      assert stats.max_tokens > 0
    end
  end

  describe "get_stats/1" do
    test "returns stats for configured client" do
      RateLimiter.configure(__MODULE__, rate: {5, :second}, bucket_size: 20)

      assert {:ok, stats} = RateLimiter.get_stats(__MODULE__)
      assert stats.tokens == 20
      assert stats.max_tokens == 20
      assert stats.refill_rate == 5
      assert stats.refill_unit == :second
    end

    test "returns error for unconfigured client" do
      # Use a unique module name that hasn't been configured
      unconfigured_module = :"Elixir.Unconfigured#{:rand.uniform(99999)}"

      assert {:error, :not_found} = RateLimiter.get_stats(unconfigured_module)
    end
  end

  describe "configure/2" do
    test "configures rate limit for client" do
      assert :ok = RateLimiter.configure(__MODULE__, rate: {3, :second}, bucket_size: 15)

      {:ok, stats} = RateLimiter.get_stats(__MODULE__)
      assert stats.max_tokens == 15
      assert stats.refill_rate == 3
    end
  end

  describe "handle_rate_limit_hit/1" do
    test "reduces rate limit after 429 response" do
      RateLimiter.configure(__MODULE__, rate: {10, :second}, bucket_size: 20)

      {:ok, stats_before} = RateLimiter.get_stats(__MODULE__)
      initial_rate = stats_before.refill_rate
      initial_max = stats_before.max_tokens

      # Simulate 429 response
      RateLimiter.handle_rate_limit_hit(__MODULE__)

      # Give the async cast time to process (GenServer needs time)
      :timer.sleep(50)
      {:ok, stats_after} = RateLimiter.get_stats(__MODULE__)

      # Rate should be reduced by 20%
      assert stats_after.refill_rate < initial_rate
      assert stats_after.max_tokens < initial_max
    end
  end

  describe "reset/1" do
    test "resets bucket to maximum capacity" do
      RateLimiter.configure(__MODULE__, rate: {5, :second}, bucket_size: 10)

      # Consume some tokens
      RateLimiter.check_rate(__MODULE__, {5, :second})
      RateLimiter.check_rate(__MODULE__, {5, :second})

      {:ok, stats_depleted} = RateLimiter.get_stats(__MODULE__)
      assert stats_depleted.tokens < 10

      # Reset
      RateLimiter.reset(__MODULE__)

      {:ok, stats_reset} = RateLimiter.get_stats(__MODULE__)
      assert stats_reset.tokens == 10
    end
  end
end
