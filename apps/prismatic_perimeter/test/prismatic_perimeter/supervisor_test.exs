defmodule PrismaticPerimeter.SupervisorTest do
  @moduledoc """
  Coverage/regression tests for `PrismaticPerimeter.Supervisor`.

  `PrismaticPerimeter.Supervisor` is started for real by
  `PrismaticPerimeter.Application` as part of this umbrella's supervision
  tree, registered under its own module name. Starting a second instance
  under that same name would conflict (`{:error, {:already_started, pid}}`),
  so these tests exercise the public API against the already-running
  process instead of bootstrapping an isolated instance.

  These tests also indirectly exercise the `Process.info/2`-guarded private
  helpers (`get_process_memory/1`, `get_message_queue_length/1`) through
  `health/0` and `domain_status/1`: for a live local pid, `Process.info/2`
  returns `{:memory, _}` / `{:message_queue_len, _}` normally, so the
  `rescue _ in [ArgumentError] -> 0` branch (reserved for non-local pids)
  is not hit here — that branch only triggers when the target pid belongs
  to a disconnected remote node, which cannot be simulated without real
  distributed Erlang.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeter.Supervisor, as: MainSupervisor

  describe "start_link/1" do
    test "conflicts with the already-running named supervisor" do
      assert is_pid(Process.whereis(PrismaticPerimeter.Supervisor))

      assert {:error, {:already_started, pid}} = MainSupervisor.start_link([])
      assert is_pid(pid)
    end
  end

  describe "health/0" do
    test "returns comprehensive health status for the live supervision tree" do
      assert {:ok, health} = MainSupervisor.health()

      assert is_map(health)
      assert health.status in [:healthy, :degraded, :unhealthy]
      assert is_map(health.supervisors)
      assert Map.has_key?(health.supervisors, :core)
      assert Map.has_key?(health.supervisors, :intelligence)
      assert Map.has_key?(health.supervisors, :risk)
      assert Map.has_key?(health.supervisors, :operations)

      core_health = health.supervisors.core
      assert core_health.status in [:healthy, :degraded, :down]

      if core_health.status != :down do
        # Exercises the Process.info-backed memory/message-queue-length
        # helpers on a real, alive, local pid.
        assert is_integer(core_health.memory)
        assert core_health.memory >= 0
        assert is_integer(core_health.message_queue_len)
        assert core_health.message_queue_len >= 0
        assert is_list(core_health.children)
      end

      assert is_map(health.metrics)
      assert is_integer(health.metrics.total_processes)
      assert is_integer(health.metrics.memory_usage_bytes)
      assert is_integer(health.metrics.uptime_seconds)
      assert %DateTime{} = health.timestamp
    end
  end

  describe "domain_status/1" do
    test "returns status for each valid domain" do
      for domain <- [:core, :intelligence, :risk, :operations] do
        assert {:ok, status} = MainSupervisor.domain_status(domain)
        assert is_map(status)
        assert status.status in [:healthy, :degraded, :down]
      end
    end

    test "returns an error tuple for an invalid domain" do
      assert {:error, {:invalid_domain, :bogus}} = MainSupervisor.domain_status(:bogus)
    end
  end

  describe "restart_domain/1" do
    test "restarting the operations domain returns :ok or a structured error" do
      result = MainSupervisor.restart_domain(:operations)
      assert result == :ok or match?({:error, _}, result)

      Process.sleep(50)

      # Supervision tree remains queryable after the restart attempt.
      assert {:ok, _health} = MainSupervisor.health()
    end

    test "returns an error tuple for an invalid domain" do
      assert {:error, {:invalid_domain, :bogus}} = MainSupervisor.restart_domain(:bogus)
    end
  end

  describe "list_monitors/0" do
    test "returns the list of active monitor processes from the tenant registry" do
      monitors = MainSupervisor.list_monitors()

      assert is_list(monitors)
      assert Enum.all?(monitors, fn {_id, pid} -> is_pid(pid) end)
    end
  end

  describe "process_counts/0" do
    test "returns a map of monitor and registry process counts" do
      counts = MainSupervisor.process_counts()

      assert is_map(counts)
      assert Map.has_key?(counts, :monitors)
      assert Map.has_key?(counts, :total_registry)
      assert is_integer(counts.monitors)
      assert is_integer(counts.total_registry)
    end
  end
end
