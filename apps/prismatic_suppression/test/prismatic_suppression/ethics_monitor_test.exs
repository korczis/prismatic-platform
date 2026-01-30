defmodule PrismaticSuppression.EthicsMonitorTest do
  use ExUnit.Case, async: false

  alias PrismaticSuppression.EthicsMonitor

  # EthicsMonitor is a named GenServer, so async: false to avoid conflicts.

  setup do
    case GenServer.whereis(EthicsMonitor) do
      nil ->
        # Also start AuditLogger since EthicsMonitor checks for it
        if GenServer.whereis(PrismaticSuppression.AuditLogger) == nil do
          {:ok, al_pid} = PrismaticSuppression.AuditLogger.start_link()
          on_exit(fn -> if Process.alive?(al_pid), do: GenServer.stop(al_pid) end)
        end

        {:ok, pid} = EthicsMonitor.start_link()
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)
        {:ok, pid: pid}

      pid ->
        {:ok, pid: pid}
    end
  end

  # ---------------------------------------------------------------------------
  # status/0
  # ---------------------------------------------------------------------------

  describe "status/0" do
    test "returns a map with expected keys" do
      status = EthicsMonitor.status()
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :last_check)
      assert Map.has_key?(status, :violation_count)
      assert Map.has_key?(status, :status)
      assert Map.has_key?(status, :uptime_seconds)
    end

    test "started_at is a DateTime" do
      status = EthicsMonitor.status()
      assert %DateTime{} = status.started_at
    end

    test "status is :monitoring" do
      status = EthicsMonitor.status()
      assert status.status == :monitoring
    end

    test "uptime_seconds is non-negative" do
      status = EthicsMonitor.status()
      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
    end

    test "violation_count starts at zero" do
      status = EthicsMonitor.status()
      assert status.violation_count == 0
    end
  end

  # ---------------------------------------------------------------------------
  # check_now/0
  # ---------------------------------------------------------------------------

  describe "check_now/0" do
    test "returns :ok when AuditLogger is running" do
      # AuditLogger should be running from setup
      assert :ok = EthicsMonitor.check_now()
    end

    test "updates last_check after successful check" do
      EthicsMonitor.check_now()
      status = EthicsMonitor.status()
      assert status.last_check != nil
      assert %DateTime{} = status.last_check
    end
  end

  # ---------------------------------------------------------------------------
  # Scheduled checks via handle_info
  # ---------------------------------------------------------------------------

  describe "scheduled checks" do
    test "processes :scheduled_check message without crashing" do
      pid = GenServer.whereis(EthicsMonitor)
      send(pid, :scheduled_check)
      # Should not crash; verify by calling status afterwards
      Process.sleep(50)
      status = EthicsMonitor.status()
      assert status.status == :monitoring
    end

    test "handles unknown messages gracefully" do
      pid = GenServer.whereis(EthicsMonitor)
      send(pid, :unknown_message)
      Process.sleep(20)
      # Should still be alive
      assert Process.alive?(pid)
    end
  end
end
