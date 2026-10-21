defmodule PrismaticApi.Security.RateLimiterTest do
  # Not async: the stray-message test talks to the named singleton server.
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticApi.Security.RateLimiter

  @guardrail_event [:prismatic, :guardrail, :unexpected_message]

  @doc false
  def forward_guardrail_event(event, measurements, metadata, test_pid) do
    send(test_pid, {:guardrail_event, event, measurements, metadata})
  end

  test "module loaded" do
    assert Code.ensure_loaded?(RateLimiter)
  end

  # Regression for GitLab #1934: the server had no catch-all handle_info/2, so
  # any message other than :cleanup raised FunctionClauseError, crashed it and
  # destroyed the ETS counters it owns.
  describe "stray message resilience" do
    setup do
      pid =
        case GenServer.whereis(RateLimiter) do
          nil -> start_supervised!(RateLimiter)
          existing -> existing
        end

      handler_id = "api-rate-limiter-stray-#{System.unique_integer([:positive])}"

      :ok =
        :telemetry.attach(
          handler_id,
          @guardrail_event,
          &__MODULE__.forward_guardrail_event/4,
          self()
        )

      on_exit(fn -> :telemetry.detach(handler_id) end)

      %{pid: pid}
    end

    test "ignores a stray message, logs it and emits the guardrail event", %{pid: pid} do
      # Spend a client's whole bucket before the stray message. If the server
      # crashed, the ETS table would be recreated empty and the next request
      # would be :allowed again.
      client = "stray-message-client-#{System.unique_integer([:positive])}"
      config = %{strategy: :token_bucket, backend: :ets, limit: 2, window_size: 3_600_000}
      assert :allowed = RateLimiter.check_rate_limit(client, config)
      assert :allowed = RateLimiter.check_rate_limit(client, config)
      table_before = :ets.whereis(:rate_limit_ets)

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
      assert log =~ "[API RateLimiter] Unexpected message ignored"
      assert_received {:guardrail_event, @guardrail_event, %{count: 1}, %{module: RateLimiter}}

      # The ETS table the server owns survived with it, counters included.
      assert table_before != :undefined
      assert :ets.whereis(:rate_limit_ets) == table_before
      assert {:blocked, %{retry_after: _}} = RateLimiter.check_rate_limit(client, config)

      Process.demonitor(monitor_ref, [:flush])
    end
  end
end
