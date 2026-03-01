defmodule PrismaticResilienceTest do
  use ExUnit.Case

  describe "facade functions" do
    test "through_breaker/3 delegates to CircuitBreaker" do
      name = :"facade_cb_#{System.unique_integer([:positive])}"
      {:ok, _} = PrismaticResilience.CircuitBreaker.start_link(name: name)

      assert {:ok, 42} = PrismaticResilience.through_breaker(name, fn -> {:ok, 42} end)
    end

    test "check_rate/3 delegates to RateLimiter" do
      name = :"facade_rl_#{System.unique_integer([:positive])}"
      {:ok, _} = PrismaticResilience.RateLimiter.start_link(name: name, max_tokens: 5)

      assert :ok = PrismaticResilience.check_rate(name, "key")
    end

    test "with_retry/2 delegates to Retry" do
      assert {:ok, :done} = PrismaticResilience.with_retry(fn -> {:ok, :done} end)
    end
  end
end
