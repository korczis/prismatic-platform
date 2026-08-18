defmodule PrismaticWeb.Security.AuthRateLimiterTest do
  @moduledoc """
  Test suite for PrismaticWeb.Security.AuthRateLimiter.

  Note: This file was previously saved with a `.ex` extension (not `.exs`),
  which meant ExUnit never compiled or ran it as a test — including the
  "handles unknown messages gracefully" case below, which predates this fix
  but never actually executed. Restored to `.exs` so it runs for real.
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.Security.AuthRateLimiter

  describe "PrismaticWeb.Security.AuthRateLimiter" do
    test "check_rate_limit function exists and has proper arity" do
      assert function_exported?(AuthRateLimiter, :check_rate_limit, 1) or
               function_exported?(AuthRateLimiter, :check_rate_limit, 2) or
               function_exported?(AuthRateLimiter, :check_rate_limit, 3)
    end

    test "record_failed_attempt function exists and has proper arity" do
      assert function_exported?(AuthRateLimiter, :record_failed_attempt, 1) or
               function_exported?(AuthRateLimiter, :record_failed_attempt, 2) or
               function_exported?(AuthRateLimiter, :record_failed_attempt, 3)
    end

    test "clear_rate_limit function exists and has proper arity" do
      assert function_exported?(AuthRateLimiter, :clear_rate_limit, 1) or
               function_exported?(AuthRateLimiter, :clear_rate_limit, 2) or
               function_exported?(AuthRateLimiter, :clear_rate_limit, 3)
    end

    test "get_rate_limit_status function exists and has proper arity" do
      assert function_exported?(AuthRateLimiter, :get_rate_limit_status, 1) or
               function_exported?(AuthRateLimiter, :get_rate_limit_status, 2) or
               function_exported?(AuthRateLimiter, :get_rate_limit_status, 3)
    end

    test "init function exists and has proper arity" do
      assert function_exported?(AuthRateLimiter, :init, 1) or
               function_exported?(AuthRateLimiter, :init, 2) or
               function_exported?(AuthRateLimiter, :init, 3)
    end

    test "handle_info function exists and has proper arity" do
      assert function_exported?(AuthRateLimiter, :handle_info, 1) or
               function_exported?(AuthRateLimiter, :handle_info, 2) or
               function_exported?(AuthRateLimiter, :handle_info, 3)
    end
  end

  describe "stray message resilience (regression: missing catch-all handle_info)" do
    test "handles unknown messages gracefully instead of crashing" do
      # AuthRateLimiter is registered under __MODULE__ and is normally already
      # started by the application supervisor; fall back to start_supervised!
      # for isolated test runs where it is not.
      pid =
        case GenServer.whereis(AuthRateLimiter) do
          nil -> start_supervised!(AuthRateLimiter)
          existing -> existing
        end

      assert Process.alive?(pid)

      # Send unknown message - should not crash
      send(pid, :unknown_message)
      # Round-trip a sync call to ensure the mailbox drained the stray message.
      _ = :sys.get_state(pid)

      assert Process.alive?(pid)
    end
  end
end
