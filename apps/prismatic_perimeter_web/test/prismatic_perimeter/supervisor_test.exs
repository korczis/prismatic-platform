defmodule PrismaticPerimeterWeb.Supervisor.LibTest do
  @moduledoc """
  Coverage/regression tests for `PrismaticPerimeterWeb.Supervisor`
  (`apps/prismatic_perimeter_web/lib/prismatic_perimeter/supervisor.ex`).

  Named separately from the pre-existing `PrismaticPerimeterWeb.SupervisorTest`
  (`apps/prismatic_perimeter_web/test/unit/supervisor_test.exs`) to avoid a
  module-name collision, while still living at the exact path the TACH
  testing doctrine expects for this lib file.

  Note on topology: `PrismaticPerimeterWeb.Application.start_supervised/0`
  starts its *own* ad-hoc `Supervisor.start_link/2` under the name
  `PrismaticPerimeterWeb.Supervisor` (with children such as `Telemetry`,
  `MemoryStore`, `Security.Authentication`, `Endpoint`, etc.) — it does
  **not** invoke this module's `start_link/1`/`init/1`. So while the name
  `PrismaticPerimeterWeb.Supervisor` is genuinely registered and alive in
  the running application, the domain supervisors this module's `init/1`
  would define (`PrismaticPerimeterWeb.Core.Supervisor` and friends) are
  not children of it and are not started elsewhere either. Consequently:

  - Starting a second instance under the same name conflicts
    (`{:error, {:already_started, pid}}`), so we exercise the public API
    against the live process rather than bootstrapping an isolated one.
  - `health/0` and `domain_status/1` only call `Process.whereis/1` on the
    domain supervisor names (no `GenServer.call`), so they resolve those
    domains to `:down` without crashing.
  - `restart_domain/1` does issue a `GenServer.call` against the live
    `PrismaticPerimeterWeb.Supervisor` process, but since the target domain
    supervisor is not one of its real children, `Supervisor.terminate_child/2`
    returns a structured `{:error, _}` rather than crashing.

  These tests also indirectly exercise the `Process.info/2`-guarded private
  helpers (`get_process_memory/1`, `get_message_queue_length/1`): for the
  live local pid, `Process.info/2` returns a normal result, so the
  `rescue _ in [ArgumentError] -> 0` branch (reserved for a non-local pid)
  is not hit here — that requires a disconnected remote-node pid, which is
  not simulable without real distributed Erlang.
  """

  use ExUnit.Case, async: true

  alias PrismaticPerimeterWeb.Supervisor, as: MainSupervisor

  describe "start_link/1" do
    test "conflicts with the already-running named supervisor" do
      assert is_pid(Process.whereis(PrismaticPerimeterWeb.Supervisor))

      assert {:error, {:already_started, pid}} = MainSupervisor.start_link([])
      assert is_pid(pid)
    end
  end

  describe "health/0" do
    test "returns comprehensive health status without crashing" do
      assert {:ok, health} = MainSupervisor.health()

      assert is_map(health)
      assert health.status in [:healthy, :degraded, :unhealthy]
      assert is_map(health.supervisors)
      assert Map.has_key?(health.supervisors, :core)
      assert Map.has_key?(health.supervisors, :intelligence)
      assert Map.has_key?(health.supervisors, :risk)
      assert Map.has_key?(health.supervisors, :operations)

      for {_domain, domain_health} <- health.supervisors do
        assert domain_health.status in [:healthy, :degraded, :down]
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
    test "restarting the operations domain does not crash the live supervisor" do
      result = MainSupervisor.restart_domain(:operations)
      assert result == :ok or match?({:error, _}, result)

      Process.sleep(50)

      # The named supervisor is still alive and queryable afterwards.
      assert is_pid(Process.whereis(PrismaticPerimeterWeb.Supervisor))
      assert {:ok, _health} = MainSupervisor.health()
    end

    test "returns an error tuple for an invalid domain" do
      assert {:error, {:invalid_domain, :bogus}} = MainSupervisor.restart_domain(:bogus)
    end
  end

  describe "list_monitors/0" do
    test "returns a list without crashing" do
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
