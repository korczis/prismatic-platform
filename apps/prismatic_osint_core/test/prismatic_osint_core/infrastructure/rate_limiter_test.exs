defmodule PrismaticOsintCore.Infrastructure.RateLimiterTest do
  use ExUnit.Case, async: true

  # Doctests disabled - examples use shorthand module names that don't work in tests
  # TODO(PLAT-14004): Fix RateLimiter doctests [priority:low]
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
