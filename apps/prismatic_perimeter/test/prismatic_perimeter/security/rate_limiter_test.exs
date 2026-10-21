defmodule PrismaticPerimeter.Security.RateLimiterResilienceTest do
  @moduledoc """
  Server-level tests for PrismaticPerimeter.Security.RateLimiter: buckets kept
  by the running server, reset/1, configure/2, and stray-message resilience
  (GitLab #1934).

  The token-bucket arithmetic is covered by
  test/unit/security/rate_limiter_test.exs, which creates the bucket table in
  the test process. These tests instead use the server and the table it owns.
  """

  # async: false: the tests read or start the globally named singleton, as
  # test/e2e/production_validation_test.exs (async: true) also does. Running
  # this module after the async ones keeps the two from racing on
  # start_supervised! or on the pid.
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticPerimeter.Security.RateLimiter

  @guardrail_event [:prismatic, :guardrail, :unexpected_message]

  @doc false
  def forward_guardrail_event(event, measurements, metadata, test_pid) do
    send(test_pid, {:guardrail_event, event, measurements, metadata})
  end

  setup do
    pid =
      case GenServer.whereis(RateLimiter) do
        nil -> start_supervised!(RateLimiter)
        existing -> existing
      end

    %{pid: pid, key: "perimeter-key-#{System.unique_integer([:positive])}"}
  end

  describe "server-owned buckets" do
    test "reset/1 drops the bucket so the key starts full again", %{key: key} do
      assert :ok = RateLimiter.check(key, 1, 0)
      assert {:error, :rate_limited} = RateLimiter.check(key, 1, 0)

      assert :ok = RateLimiter.reset(key)
      assert {:error, :not_found} = RateLimiter.status(key)
      assert :ok = RateLimiter.check(key, 1, 0)
    end

    test "configure/2 stores a per-key limit in the server state", %{pid: pid, key: key} do
      assert :ok = RateLimiter.configure(key, limit: 5, burst: 2)
      assert %{custom_limits: %{^key => [limit: 5, burst: 2]}} = :sys.get_state(pid)
    end
  end

  describe "stray message resilience" do
    test "ignores a stray message and keeps every bucket", %{pid: pid, key: key} do
      # Spend the key's whole bucket first. If the stray message crashed the
      # server, the table it owns would die with it and the key would be
      # admitted again.
      assert :ok = RateLimiter.check(key, 1, 0)
      assert {:error, :rate_limited} = RateLimiter.check(key, 1, 0)

      handler_id = "perimeter-rate-limiter-stray-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          @guardrail_event,
          &__MODULE__.forward_guardrail_event/4,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      monitor_ref = Process.monitor(pid)

      log =
        capture_log(fn ->
          send(pid, {:stray_message, make_ref()})
          # Answered only after the stray message was handled; exits if the
          # stray message crashed the server.
          _state = :sys.get_state(pid)
        end)

      refute_received {:DOWN, ^monitor_ref, :process, ^pid, _reason}
      assert Process.alive?(pid)
      assert GenServer.whereis(RateLimiter) == pid
      assert log =~ "[Perimeter RateLimiter] Unexpected message ignored"
      assert_received {:guardrail_event, @guardrail_event, %{count: 1}, %{module: RateLimiter}}

      assert {:error, :rate_limited} = RateLimiter.check(key, 1, 0)
      assert {:ok, %{requests_count: 1}} = RateLimiter.status(key)

      Process.demonitor(monitor_ref, [:flush])
    end
  end
end
