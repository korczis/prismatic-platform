defmodule PrismaticOsintCore.RateLimiterTest do
  @moduledoc """
  Tests for the RateLimiter module.
  Covers public API: get_status, check_rate_limit, execute_for_source.
  """
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.RateLimiter

  describe "get_status/1 with string source" do
    test "returns error when rate limiter not found" do
      assert {:error, :rate_limiter_not_found} = RateLimiter.get_status("nonexistent-source-xyz")
    end

    test "does not crash with arbitrary string" do
      result = RateLimiter.get_status("czech-ares")
      assert {:error, :rate_limiter_not_found} = result
    end

    test "does not crash with empty string" do
      result = RateLimiter.get_status("")
      assert {:error, :rate_limiter_not_found} = result
    end
  end

  describe "execute_for_source/2" do
    test "returns error when source not found" do
      result = RateLimiter.execute_for_source("nonexistent-source", fn -> :ok end)
      assert {:error, :rate_limiter_not_found} = result
    end
  end

  describe "module" do
    test "exports get_status/1" do
      assert {:get_status, 1} in RateLimiter.__info__(:functions)
    end

    test "exports check_rate_limit/1" do
      assert {:check_rate_limit, 1} in RateLimiter.__info__(:functions)
    end

    test "exports execute/2" do
      assert {:execute, 2} in RateLimiter.__info__(:functions)
    end

    test "exports execute_for_source/2" do
      assert {:execute_for_source, 2} in RateLimiter.__info__(:functions)
    end

    test "exports start_link/1" do
      functions = RateLimiter.__info__(:functions)
      assert {:start_link, 0} in functions or {:start_link, 1} in functions
    end
  end
end
