defmodule PrismaticKernel.Health.MonitorTest do
  use ExUnit.Case, async: true

  alias PrismaticKernel.Health.Monitor

  describe "Health Monitor" do
    test "can start and stop the monitor" do
      # The monitor should already be started by the application
      assert Process.whereis(Monitor) != nil
    end

    test "can get current status" do
      case Monitor.get_status() do
        {:ok, status} ->
          assert is_map(status)
          assert Map.has_key?(status, :status)
          assert Map.has_key?(status, :score)
          assert Map.has_key?(status, :timestamp)
          assert status.status in [:healthy, :warning, :critical, :error]
          assert is_number(status.score)
          assert status.score >= 0.0 and status.score <= 100.0

        {:error, :no_recent_check} ->
          # This is acceptable if no health check has been run yet
          assert true
      end
    end

    test "can run health check manually" do
      {:ok, result} = Monitor.run_health_check()

      assert is_map(result)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :score)
      assert Map.has_key?(result, :checks)
      assert Map.has_key?(result, :timestamp)
      assert Map.has_key?(result, :duration_ms)

      assert result.status in [:healthy, :warning, :critical, :error]
      assert is_number(result.score)
      assert result.score >= 0.0 and result.score <= 100.0
      assert is_list(result.checks)
      assert is_integer(result.duration_ms)
      assert result.duration_ms > 0
    end

    test "can get health check history" do
      # Run a health check first to ensure we have history
      {:ok, _result} = Monitor.run_health_check()

      history = Monitor.get_history(5)
      assert is_list(history)
      assert history != []

      # Check the structure of history items
      if history != [] do
        first_item = hd(history)
        assert is_map(first_item)
        assert Map.has_key?(first_item, :status)
        assert Map.has_key?(first_item, :score)
        assert Map.has_key?(first_item, :timestamp)
      end
    end

    test "can enable and disable auto checks" do
      # This should not raise an error
      assert :ok = Monitor.set_auto_check(false)
      assert :ok = Monitor.set_auto_check(true)
    end

    test "can update enabled checks" do
      # This should not raise an error
      assert :ok = Monitor.set_enabled_checks([:build, :test])
      assert :ok = Monitor.set_enabled_checks([:build, :test, :dependencies])
    end
  end

  # Regression for GitLab #1934: the monitor had no catch-all handle_info/2 or
  # handle_cast/2, so any unexpected message or cast raised FunctionClauseError
  # and crashed it.
  describe "stray message resilience" do
    setup do
      pid =
        case Process.whereis(Monitor) do
          nil ->
            # config/test.exs sets :health_monitor_enabled false, so the
            # application does not start the monitor. Start one with no checks
            # and no scheduled run, so it never spawns mix subprocesses.
            started = start_supervised!({Monitor, enabled_checks: []})
            :ok = Monitor.set_auto_check(false)
            started

          existing ->
            existing
        end

      %{pid: pid}
    end

    test "ignores and logs a stray message", %{pid: pid} do
      log = deliver_and_sync(pid, fn -> send(pid, {:stray_message, make_ref()}) end)

      assert log =~ "[Kernel.Health.Monitor] Unexpected message ignored"
    end

    test "ignores and logs a stray cast", %{pid: pid} do
      log = deliver_and_sync(pid, fn -> GenServer.cast(Monitor, {:stray_cast, :payload}) end)

      assert log =~ "[Kernel.Health.Monitor] Unexpected cast ignored"
    end
  end

  # Delivers a stray message, waits until the server has handled it and
  # returns the captured log. Fails if the server died while handling it or
  # if handling it changed the state (check history, settings, timer).
  defp deliver_and_sync(pid, deliver) do
    monitor_ref = Process.monitor(pid)
    state_before = :sys.get_state(pid)

    {state_after, log} =
      ExUnit.CaptureLog.with_log(fn ->
        deliver.()
        # Answered only after the stray message was handled; exits if the
        # stray message crashed the server.
        :sys.get_state(pid)
      end)

    refute_received {:DOWN, ^monitor_ref, :process, ^pid, _reason}
    assert Process.alive?(pid)
    assert state_after == state_before
    Process.demonitor(monitor_ref, [:flush])
    log
  end
end
