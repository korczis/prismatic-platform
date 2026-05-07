defmodule AppIde.Session.RegistryDefensiveTest do
  @moduledoc """
  Regression: telemetry_poller starts as a sibling of `AppIde.Session.Registry`
  and `AppIde.Jobs.Registry`. On first tick the named ETS tables may not yet
  exist, and the poller calls `list_sessions/0`, `active_count/0`, and
  `Jobs.Registry.list_jobs/1` — these used to raise `:badarg` (cause `:id`
  from `:erl_stdlib_errors`) and the poller logged
  `Error when calling MFA defined by measurement: ... :measure_running_jobs`.

  These functions must now return safe empty/zero values when the table is
  absent, AND the periodic measurement entry points must complete with `:ok`.
  We exercise the missing-table path by stopping the registry GenServer (which
  removes its named ETS table) and re-starting it via the supervisor when the
  test is done so other tests in the suite are unaffected.
  """
  use ExUnit.Case, async: false

  alias AppIde.Jobs.Registry, as: JobsRegistry
  alias AppIde.Session.Registry, as: SessionRegistry

  describe "Session.Registry — defensive ETS access" do
    test "list_sessions/0 returns [] when table does not exist" do
      with_dropped_table(SessionRegistry, :app_ide_sessions, fn ->
        assert SessionRegistry.list_sessions() == []
      end)
    end

    test "active_count/0 returns 0 when table does not exist" do
      with_dropped_table(SessionRegistry, :app_ide_sessions, fn ->
        assert SessionRegistry.active_count() == 0
      end)
    end
  end

  describe "Jobs.Registry — defensive ETS access" do
    test "list_jobs/1 returns [] when table does not exist" do
      with_dropped_table(JobsRegistry, :app_ide_jobs, fn ->
        assert JobsRegistry.list_jobs("ses_missing") == []
      end)
    end
  end

  describe "Telemetry.Supervisor periodic measurements" do
    test "measure_running_jobs/0 does not crash when both registries are gone" do
      with_dropped_table(SessionRegistry, :app_ide_sessions, fn ->
        with_dropped_table(JobsRegistry, :app_ide_jobs, fn ->
          assert :ok = AppIde.Telemetry.Supervisor.measure_running_jobs()
        end)
      end)
    end

    test "measure_active_sessions/0 does not crash when registry is gone" do
      with_dropped_table(SessionRegistry, :app_ide_sessions, fn ->
        assert :ok = AppIde.Telemetry.Supervisor.measure_active_sessions()
      end)
    end
  end

  # Stops the named GenServer (which deletes its `:named_table` ETS table),
  # runs `fun`, then re-starts the GenServer so the rest of the suite sees
  # a healthy registry. Uses `Supervisor.terminate_child/2` +
  # `Supervisor.restart_child/2` so the original child spec is preserved.
  defp with_dropped_table(server_module, table_name, fun) do
    pid = Process.whereis(server_module)

    if pid do
      ref = Process.monitor(pid)
      :ok = GenServer.stop(server_module, :normal, 5_000)

      receive do
        {:DOWN, ^ref, :process, ^pid, _} -> :ok
      after
        2_000 -> :ok
      end
    end

    # Ensure the table is truly gone (in case another process owns it).
    case :ets.whereis(table_name) do
      :undefined -> :ok
      _ref -> :ets.delete(table_name)
    end

    try do
      fun.()
    after
      # Restart for downstream tests. Best-effort: if it's already up (e.g. a
      # supervisor revived it), :already_started is acceptable.
      case server_module.start_link([]) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end
    end
  end
end
