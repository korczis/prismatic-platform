defmodule PrismaticPerimeterWeb.Security.RateLimiterTest do
  @moduledoc """
  Regression tests for PrismaticPerimeterWeb.Security.RateLimiter, the limiter
  that PrismaticPerimeterWeb.Application starts.

  Covers the token bucket API (check/3, status/1, reset/1, configure/2) and
  stray-message resilience (GitLab #1934): a message the server does not
  expect must be logged and ignored, not crash the process that owns the
  bucket table.
  """

  # async: false: the test reads or starts the globally named singleton.
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticPerimeterWeb.Security.RateLimiter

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

    %{pid: pid, key: "perimeter-web-key-#{System.unique_integer([:positive])}"}
  end

  describe "token bucket" do
    test "check/3 admits limit + burst requests, then rejects", %{key: key} do
      for _ <- 1..3, do: assert(:ok = RateLimiter.check(key, 2, 1))

      assert {:error, :rate_limited} = RateLimiter.check(key, 2, 1)
      assert {:ok, %{requests_count: 3}} = RateLimiter.status(key)
    end

    test "status/1 reports an unknown key as not found", %{key: key} do
      assert {:error, :not_found} = RateLimiter.status(key)
    end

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
    test "ignores a stray message, logs it and emits the guardrail event", %{pid: pid} do
      handler_id = "perimeter-web-rate-limiter-stray-#{System.unique_integer([:positive])}"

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
      assert log =~ "[PerimeterWeb RateLimiter] Unexpected message ignored"
      assert_received {:guardrail_event, @guardrail_event, %{count: 1}, %{module: RateLimiter}}

      key = "post-stray-message-#{System.unique_integer([:positive])}"
      assert :ok = RateLimiter.check(key, 100)
      assert {:ok, %{requests_count: 1}} = RateLimiter.status(key)

      Process.demonitor(monitor_ref, [:flush])
    end
  end
end
