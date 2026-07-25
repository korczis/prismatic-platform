defmodule PrismaticPerimeterCore.CoreServicesSupervisorTest do
  @moduledoc """
  Coverage/regression tests for `PrismaticPerimeterCore.CoreServicesSupervisor`.

  `PrismaticPerimeterCore.CoreServicesSupervisor` is started for real as a
  child of `PrismaticPerimeterCore.Supervisor` by
  `PrismaticPerimeterCore.Application`, registered under its own module
  name. Starting a second instance under that same name would conflict
  (`{:error, {:already_started, pid}}`), so these tests exercise the public
  API against the already-running process instead of bootstrapping an
  isolated instance.

  These tests also indirectly exercise the `Process.info/2`-guarded private
  helpers (`get_process_memory_usage/1`, `get_message_queue_length/1`, and
  the `get_supervisor_uptime/0` `ArgumentError`-rescue path) through
  `get_services_status/0` and `get_metrics/0`: for live local pids,
  `Process.info/2` returns a normal result, so the
  `rescue _ in [ArgumentError] -> 0` branches (reserved for a non-local pid
  or a `nil` pid argument) are not directly hit here — that requires either
  a disconnected remote-node pid (not simulable without real distributed
  Erlang) or the supervisor being unregistered (not true for the live
  process under test).

  Note: `restart_service/1` is guarded `when is_atom(service_id)` with no
  fallback clause for other input types (a pre-existing implementation/test
  mismatch versus its property test, which generates strings and hits
  `FunctionClauseError`). We intentionally only exercise `restart_service/1`
  with a real atom here to avoid reproducing that mismatch.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterCore.CoreServicesSupervisor

  describe "start_link/1" do
    test "conflicts with the already-running named supervisor" do
      assert is_pid(Process.whereis(PrismaticPerimeterCore.CoreServicesSupervisor))

      assert {:error, {:already_started, pid}} = CoreServicesSupervisor.start_link([])
      assert is_pid(pid)
    end
  end

  describe "get_services_status/0" do
    test "returns status for every managed service" do
      assert {:ok, status} = CoreServicesSupervisor.get_services_status()

      assert status.supervisor == PrismaticPerimeterCore.CoreServicesSupervisor
      assert status.strategy == :one_for_one
      assert is_map(status.services)
      assert is_integer(status.total_services)
      assert is_integer(status.running_services)
      assert status.running_services <= status.total_services
      assert %DateTime{} = status.timestamp

      for {_id, service_info} <- status.services do
        assert is_boolean(service_info.alive)
        # Exercises the Process.info-backed memory/message-queue-length
        # helpers on real, alive, local child pids.
        assert is_integer(service_info.memory_usage)
        assert service_info.memory_usage >= 0
        assert is_integer(service_info.message_queue_len)
        assert service_info.message_queue_len >= 0
      end
    end
  end

  describe "health_check/0" do
    test "returns :ok or a structured error list" do
      result = CoreServicesSupervisor.health_check()

      assert result == :ok or match?({:error, _errors}, result)
    end
  end

  describe "get_metrics/0" do
    test "returns supervisor and per-service metrics" do
      assert {:ok, metrics} = CoreServicesSupervisor.get_metrics()

      assert is_map(metrics.services)
      assert Map.has_key?(metrics.services, :audit_trail)
      assert Map.has_key?(metrics.services, :workspace_manager)
      assert Map.has_key?(metrics.services, :evidence_manager)
      assert Map.has_key?(metrics.services, :trust_boundary)

      assert is_map(metrics.supervisor)
      assert is_integer(metrics.supervisor.uptime_ms)
      assert metrics.supervisor.uptime_ms >= 0
      assert is_integer(metrics.supervisor.restart_count)
      assert is_integer(metrics.supervisor.total_memory_usage)
      assert metrics.supervisor.total_memory_usage >= 0

      assert %DateTime{} = metrics.timestamp
    end
  end

  describe "restart_service/1" do
    test "restarting a real service by atom id returns :ok or a structured error" do
      result = CoreServicesSupervisor.restart_service(PrismaticPerimeterCore.WorkspaceManager)
      assert result == :ok or match?({:error, _reason}, result)

      Process.sleep(50)

      # Supervisor remains queryable after the restart attempt.
      assert {:ok, _status} = CoreServicesSupervisor.get_services_status()
    end
  end
end
