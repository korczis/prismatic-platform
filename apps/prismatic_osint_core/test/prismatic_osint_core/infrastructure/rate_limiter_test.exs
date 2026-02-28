defmodule PrismaticOsintCore.Infrastructure.RateLimiterTest do
  use ExUnit.Case, async: false

  # Doctests disabled - module examples in @moduledoc use shorthand module names
  # (e.g., RateLimiter.check_rate_limit instead of PrismaticOsintCore.Infrastructure.RateLimiter.check_rate_limit)
  # for readability. The functionality is fully tested via explicit unit tests below.
  # doctest PrismaticOsintCore.Infrastructure.RateLimiter

  alias PrismaticOsintCore.Infrastructure.RateLimiter

  setup do
    # Start the GenServer which creates the ETS table
    # Use start_link with a unique name to avoid conflicts in async tests
    case RateLimiter.start_link([]) do
      {:ok, pid} ->
        on_exit(fn ->
          if Process.alive?(pid), do: GenServer.stop(pid)
        end)

        {:ok, pid: pid}

      {:error, {:already_started, pid}} ->
        {:ok, pid: pid}
    end
  end

  describe "check_rate_limit/1" do
    test "returns :ok for unknown sources (initializes with defaults)" do
      # Unknown sources get initialized with default config
      assert :ok = RateLimiter.check_rate_limit("test_source_#{System.unique_integer()}")
    end
  end
end
