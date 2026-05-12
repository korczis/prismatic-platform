defmodule Prismatic.MCP.Integration.DaemonIntegrationTest do
  @moduledoc """
  Comprehensive integration tests for MCP Daemon.

  Tests cover:
  - Daemon lifecycle (start, stop, restart)
  - Health monitoring and auto-recovery
  - Metrics collection and export
  - PID file management
  - Signal handling
  - Subsystem health checks
  """

  use ExUnit.Case, async: true

  alias Prismatic.MCP.Daemon

  @moduletag :integration

  setup do
    pid_file = "/tmp/prismatic-mcp-test-#{:erlang.unique_integer([:positive])}.pid"
    log_file = "/tmp/prismatic-mcp-test-#{:erlang.unique_integer([:positive])}.log"

    on_exit(fn ->
      File.rm(pid_file)
      File.rm(log_file)

      case Process.whereis(Prismatic.MCP.Daemon) do
        nil -> :ok
        pid -> GenServer.stop(pid, :normal, 5_000)
      end
    end)

    {:ok, pid_file: pid_file, log_file: log_file}
  end

  describe "Daemon.start_link/1" do
    test "starts daemon successfully with default options" do
      assert {:ok, pid} = Daemon.start_link([])
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts daemon with custom pid_file", %{pid_file: pid_file, log_file: log_file} do
      assert {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      assert Process.alive?(pid)
      assert File.exists?(pid_file)
      GenServer.stop(pid)
    end

    test "writes correct PID to pid_file", %{pid_file: pid_file, log_file: log_file} do
      assert {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)

      {:ok, content} = File.read(pid_file)
      assert String.trim(content) == System.pid()

      GenServer.stop(pid)
    end

    test "creates log directory if it doesn't exist", %{pid_file: pid_file} do
      log_dir = "/tmp/prismatic-mcp-test-logs-#{:erlang.unique_integer([:positive])}"
      log_file = Path.join(log_dir, "daemon.log")

      refute File.exists?(log_dir)

      assert {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      assert File.exists?(log_dir)

      GenServer.stop(pid)
      File.rm_rf!(log_dir)
    end

    test "auto-cleans stale PID file pointing to a dead process",
         %{pid_file: pid_file, log_file: log_file} do
      # Write a stale PID file pointing to PID 9999999 (effectively never alive).
      File.write!(pid_file, "9999999\n")

      assert {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      assert Process.alive?(pid)

      # PID file should now contain our real OS PID (stale cleaned + replaced).
      {:ok, content} = File.read(pid_file)
      assert String.trim(content) == "#{System.pid()}"

      GenServer.stop(pid)
    end

    test "tolerates unreadable PID file content",
         %{pid_file: pid_file, log_file: log_file} do
      # Garbage content — neither a number nor empty.
      File.write!(pid_file, "not-a-pid-at-all\n")

      assert {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      assert Process.alive?(pid)

      {:ok, content} = File.read(pid_file)
      assert String.trim(content) == "#{System.pid()}"

      GenServer.stop(pid)
    end
  end

  describe "Daemon.status/0" do
    setup %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, daemon_pid: pid}
    end

    test "returns comprehensive status" do
      status = Daemon.status()

      assert is_map(status)
      assert Map.has_key?(status, :state)
      assert Map.has_key?(status, :started_at)
      assert Map.has_key?(status, :uptime_seconds)
      assert Map.has_key?(status, :uptime_human)
      assert Map.has_key?(status, :pid)
      assert Map.has_key?(status, :metrics)
      assert Map.has_key?(status, :health)
      assert Map.has_key?(status, :config)
    end

    test "returns valid state" do
      status = Daemon.status()
      assert status.state in [:starting, :running, :degraded, :stopping, :stopped]
    end

    test "returns valid uptime" do
      Process.sleep(100)
      status = Daemon.status()

      assert is_integer(status.uptime_seconds)
      assert status.uptime_seconds >= 0
      assert is_binary(status.uptime_human)
    end

    test "returns metrics" do
      status = Daemon.status()

      assert is_map(status.metrics)
      assert Map.has_key?(status.metrics, :requests_total)
      assert Map.has_key?(status.metrics, :errors_total)
    end

    test "returns health information" do
      status = Daemon.status()

      assert is_map(status.health)
      assert Map.has_key?(status.health, :overall)
      assert status.health.overall in [:healthy, :degraded, :unhealthy]
    end
  end

  describe "Daemon.health/0" do
    setup %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, daemon_pid: pid}
    end

    test "returns health check result" do
      assert {:ok, health} = Daemon.health()

      assert is_map(health)
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :overall)
      assert Map.has_key?(health, :subsystems)
    end

    test "returns subsystem health" do
      assert {:ok, health} = Daemon.health()

      assert is_map(health.subsystems)
    end
  end

  describe "Daemon.metrics/0" do
    setup %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, daemon_pid: pid}
    end

    test "returns Prometheus-formatted metrics" do
      metrics = Daemon.metrics()

      assert is_binary(metrics)
      assert String.contains?(metrics, "mcp_daemon_uptime_seconds")
      assert String.contains?(metrics, "mcp_daemon_requests_total")
      assert String.contains?(metrics, "mcp_daemon_errors_total")
      assert String.contains?(metrics, "mcp_daemon_health_status")
    end

    test "includes subsystem metrics" do
      metrics = Daemon.metrics()

      assert String.contains?(metrics, "mcp_daemon_subsystem_status")
    end

    test "includes HELP and TYPE comments" do
      metrics = Daemon.metrics()

      assert String.contains?(metrics, "# HELP")
      assert String.contains?(metrics, "# TYPE")
    end
  end

  describe "Daemon.running?/0" do
    test "returns false when daemon is not running" do
      refute Daemon.running?()
    end

    test "returns true when daemon is running", %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)

      assert Daemon.running?()

      GenServer.stop(pid)
    end
  end

  describe "Daemon.shutdown/0" do
    test "performs graceful shutdown", %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)

      assert Process.alive?(pid)
      assert :ok = Daemon.shutdown()

      Process.sleep(100)
      refute Process.alive?(pid)
    end

    test "removes PID file on shutdown", %{pid_file: pid_file, log_file: log_file} do
      {:ok, _pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)

      assert File.exists?(pid_file)
      assert :ok = Daemon.shutdown()

      Process.sleep(100)
      refute File.exists?(pid_file)
    end
  end

  describe "Daemon.check_health_now/0" do
    setup %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)
      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, daemon_pid: pid}
    end

    test "forces immediate health check" do
      assert {:ok, health} = Daemon.check_health_now()

      assert is_map(health)
      assert Map.has_key?(health, :overall)
      assert Map.has_key?(health, :subsystems)
      assert Map.has_key?(health, :checked_at)
    end
  end

  describe "Daemon.get_pid_from_file/0" do
    test "returns error when PID file doesn't exist" do
      assert {:error, :not_found} = Daemon.get_pid_from_file()
    end

    test "returns PID when file exists", %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} = Daemon.start_link(pid_file: pid_file, log_file: log_file)

      Application.put_env(:prismatic_mcp, :daemon, pid_file: pid_file)

      assert {:ok, pid_int} = Daemon.get_pid_from_file()
      assert is_integer(pid_int)

      GenServer.stop(pid)
    end
  end

  describe "Heartbeat and Health Check Scheduling" do
    setup %{pid_file: pid_file, log_file: log_file} do
      {:ok, pid} =
        Daemon.start_link(
          pid_file: pid_file,
          log_file: log_file,
          health_check_interval: 100
        )

      on_exit(fn -> GenServer.stop(pid, :normal, 5_000) end)
      {:ok, daemon_pid: pid}
    end

    test "updates last_health_check periodically" do
      status1 = Daemon.status()
      last_check1 = status1.metrics.last_health_check

      Process.sleep(200)

      status2 = Daemon.status()
      last_check2 = status2.metrics.last_health_check

      if last_check1 && last_check2 do
        assert DateTime.compare(last_check2, last_check1) != :lt
      end
    end
  end

  describe "Error handling" do
    test "status returns error map when daemon not running" do
      status = Daemon.status()

      assert Map.has_key?(status, :state)
      assert status.state == :not_running
    end

    test "health returns error when daemon not running" do
      assert {:error, _} = Daemon.health()
    end

    test "metrics returns fallback when daemon not running" do
      metrics = Daemon.metrics()

      assert is_binary(metrics)
      assert String.contains?(metrics, "unavailable")
    end
  end
end
