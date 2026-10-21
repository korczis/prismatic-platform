defmodule Prismatic.StrayMessageResilienceTest do
  @moduledoc """
  Regression tests for GitLab #1934: named singleton GenServers in the
  `prismatic` app had no catch-all `handle_info/2`, so any unexpected message
  (a stray monitor `:DOWN`, an `{:EXIT, ...}` for a process that traps exits,
  a message from a misconfigured caller) raised `FunctionClauseError` and
  crashed the server, taking its named ETS tables and state with it.

  Each test sends a stray message to the running server (or to one started
  here when the application has not started it), forces a synchronous round
  trip so the message is handled first, and asserts the same process is
  still alive. With the catch-all clause removed, the round trip exits and
  the test fails.
  """

  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias Prismatic.HealthMonitor
  alias Prismatic.MCP.ConnectionPool
  alias Prismatic.MCP.RateLimiter
  alias Prismatic.OSINT.CircuitBreaker

  @guardrail_event [:prismatic, :guardrail, :unexpected_message]

  @doc false
  def forward_guardrail_event(event, measurements, metadata, test_pid) do
    send(test_pid, {:guardrail_event, event, measurements, metadata})
  end

  defp running_or_started(module, child_spec) do
    case Process.whereis(module) do
      nil -> start_supervised!(child_spec)
      pid -> pid
    end
  end

  # Sends `message` with `deliver`, waits for the server to handle it, and
  # returns the captured log. Fails if the server died while handling it.
  defp deliver_and_sync(pid, deliver) do
    monitor_ref = Process.monitor(pid)

    log =
      capture_log(fn ->
        deliver.()
        # Messages from one sender arrive in order, so this system call is
        # answered only after the stray message was handled. If the stray
        # message crashed the server, this call exits and fails the test.
        _state = :sys.get_state(pid)
      end)

    refute_received {:DOWN, ^monitor_ref, :process, ^pid, _reason}
    assert Process.alive?(pid)
    Process.demonitor(monitor_ref, [:flush])
    log
  end

  defp attach_guardrail_handler do
    handler_id = "stray-message-resilience-#{System.unique_integer([:positive])}"

    :ok =
      :telemetry.attach(
        handler_id,
        @guardrail_event,
        &__MODULE__.forward_guardrail_event/4,
        self()
      )

    on_exit(fn -> :telemetry.detach(handler_id) end)
  end

  describe "Prismatic.HealthMonitor" do
    setup do
      pid = running_or_started(HealthMonitor, {HealthMonitor, check_interval: :timer.hours(1)})
      %{pid: pid}
    end

    test "ignores and logs a stray message", %{pid: pid} do
      log = deliver_and_sync(pid, fn -> send(pid, {:stray_message, make_ref()}) end)

      assert log =~ "[HealthMonitor] Unexpected message ignored"
      assert {:ok, %{total_checks: _}} = HealthMonitor.get_statistics()
    end

    test "ignores an {:EXIT, ...} for a process it is not linked to", %{pid: pid} do
      stranger = spawn(fn -> :ok end)

      log =
        deliver_and_sync(pid, fn -> send(pid, {:EXIT, stranger, :simulated_crash}) end)

      assert log =~ "[HealthMonitor] Unexpected message ignored"
    end

    test "ignores and logs a stray cast", %{pid: pid} do
      log =
        deliver_and_sync(pid, fn -> GenServer.cast(HealthMonitor, {:stray_cast, :payload}) end)

      assert log =~ "[HealthMonitor] Unexpected cast ignored"
    end
  end

  describe "Prismatic.MCP.ConnectionPool" do
    test "ignores and logs a stray message" do
      pid = running_or_started(ConnectionPool, ConnectionPool)

      # A two-tuple whose first element is not a reference must not be taken
      # for a task reply either.
      log = deliver_and_sync(pid, fn -> send(pid, {:stray_message, :payload}) end)

      assert log =~ "[MCP.ConnectionPool] Unexpected message ignored"
      assert is_map(ConnectionPool.get_pool_stats())
    end
  end

  describe "Prismatic.MCP.RateLimiter" do
    test "ignores a stray message, logs it and emits the guardrail event" do
      pid = running_or_started(RateLimiter, RateLimiter)
      attach_guardrail_handler()

      log = deliver_and_sync(pid, fn -> send(pid, {:stray_message, make_ref()}) end)

      assert log =~ "MCP Rate Limiter ignored an unexpected message"

      assert_received {:guardrail_event, @guardrail_event, %{count: 1}, %{module: RateLimiter}}

      identifier = "stray-message-#{System.unique_integer([:positive])}"
      assert :ok = RateLimiter.check_rate_limit(identifier)
    end
  end

  describe "Prismatic.OSINT.CircuitBreaker" do
    test "ignores a stray message, logs it and emits the guardrail event" do
      pid = running_or_started(CircuitBreaker, CircuitBreaker)
      attach_guardrail_handler()

      log = deliver_and_sync(pid, fn -> send(pid, {:stray_message, make_ref()}) end)

      assert log =~ "OSINT circuit breaker ignored an unexpected message"

      assert_received {:guardrail_event, @guardrail_event, %{count: 1}, %{module: CircuitBreaker}}

      # The named ETS table the server owns survived with it.
      assert :ets.whereis(:osint_circuit_breakers) != :undefined
    end
  end
end
