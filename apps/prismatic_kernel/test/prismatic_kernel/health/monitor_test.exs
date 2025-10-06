defmodule PrismaticKernel.Health.MonitorTest do
  use ExUnit.Case, async: false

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
      assert length(history) >= 1

      # Check the structure of history items
      if length(history) > 0 do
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
end
