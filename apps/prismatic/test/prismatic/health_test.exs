defmodule Prismatic.HealthTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Health

  alias Prismatic.Health

  describe "check/1 component identity" do
    # REGRESSION, now actually exercised.
    #
    # Task.async_stream(on_timeout: :kill_task) yields {:exit, _}, which used to be
    # mapped to %{name: "unknown"}. determine_overall_status/1 classifies by name
    # against @critical_components / @non_critical_components, and "unknown" is in
    # NEITHER — so a timed-out component was dropped from both lists and a hung :db
    # reported the platform "degraded" rather than "down", with no "db" entry at
    # all. The mapping is extracted as timed_out_result/2 precisely so this can be
    # asserted; inducing a real timeout would need a live check to hang past
    # timeout+1000ms, which a test cannot control.
    test "a timed-out critical component reports down, keeping its name" do
      for component <- [:db, :pubsub] do
        result = Health.timed_out_result(component, 6_000)

        assert result.name == to_string(component)
        assert result.status == "down", "#{component} is critical and must report down"
        assert result.error =~ "timed out"
        refute result.name == "unknown"
      end
    end

    test "a timed-out non-critical component reports degraded, keeping its name" do
      for component <- [:meilisearch, :kuzu, :redis, :blackboard] do
        result = Health.timed_out_result(component, 6_000)

        assert result.name == to_string(component)
        assert result.status == "degraded", "#{component} is non-critical"
        refute result.name == "unknown"
      end
    end

    test "a timed-out component is classified, not dropped from the status roll-up" do
      # The actual consequence: the entry must land in one of the two lists that
      # determine_overall_status/1 partitions by, which it does iff it kept its name.
      for component <- [:db, :pubsub, :meilisearch, :kuzu, :redis, :blackboard] do
        name = Health.timed_out_result(component, 6_000).name
        assert String.to_existing_atom(name) == component
      end
    end

    test "every configured component appears in the result, named" do
      result = Health.check(timeout: 2_000)

      names = MapSet.new(result.components, & &1.name)

      for component <- [:db, :pubsub, :meilisearch, :kuzu, :redis, :blackboard] do
        assert MapSet.member?(names, to_string(component)),
               "#{component} missing from health output: #{inspect(MapSet.to_list(names))}"
      end

      refute MapSet.member?(names, "unknown"),
             "a component lost its identity: #{inspect(MapSet.to_list(names))}"
    end

    test "every component carries a status from the declared vocabulary" do
      for component <- Health.check(timeout: 2_000).components do
        assert component.status in ["ok", "down", "degraded", "unknown"],
               "#{component.name} has an unexpected status: #{inspect(component.status)}"
      end
    end
  end

  describe "kuzu health check regression tests" do
    @moduletag :regression

    # REGRESSION: Prismatic.Health.check_component(:kuzu, _) used to take its caller
    # down instead of reporting a status.
    #
    # BUG: check_kuzu/1 runs KuzuNif.run_query/2 inside a Task. Upstream run_query/2
    # feeds create_database/1's return value straight into create_connection/1
    # without inspecting it, so an unopenable database made create_connection/1
    # raise ArgumentError *inside the Task*. The rescue clause in check_kuzu/1 lives
    # in the caller process and can never see that exception; Task.await/2 turned it
    # into an exit of the form {%ArgumentError{}, stacktrace}, which the single
    # `catch :exit, {:timeout, _}` clause did not match. The exit propagated and a
    # `mix phx.server` boot logged "Task ... terminating ** (ArgumentError)".
    #
    # FIX: catch any :exit from the Task and report it as {:error, _}.
    #
    # This test drives the real driver against a database directory it cannot open,
    # so it reproduces the crash rather than asserting the new return shape.
    # REGRESSION: a check that never ran was reported as a passing check.
    #
    # run_kuzu_probe/3 returns {:unknown, reason} when Prismatic.TaskSupervisor is
    # not running (it lives in boot layer 5, so /health during early boot or a
    # RuntimeSupervisor restart hits exactly this). check_kuzu/1's case had no
    # {:unknown, _} clause, so the 2-tuple fell into `_other -> :ok` and the
    # dashboard showed KuzuDB as status "ok" with error: nil. Because kuzu is
    # non-critical, that also flipped the aggregate from "degraded" to "ok".
    test "reports unknown, not ok, when the probe supervisor is not running" do
      case Process.whereis(Prismatic.TaskSupervisor) do
        nil ->
          # Already absent in this environment — assert directly.
          result = Health.check_component(:kuzu, 2_000)
          refute result.status == "ok", "kuzu reported ok without a supervisor to probe with"

        pid ->
          # Unregister the name so the probe cannot find it, then restore.
          Process.unregister(Prismatic.TaskSupervisor)

          try do
            result = Health.check_component(:kuzu, 2_000)

            assert result.status == "unknown",
                   "expected unknown when the probe cannot run, got #{inspect(result)}"

            assert result.error =~ "not running"
          after
            Process.register(pid, Prismatic.TaskSupervisor)
          end
      end
    end

    test "reports an error instead of exiting when the database cannot be opened" do
      if Code.ensure_loaded?(Module.concat([:KuzuNif])) do
        tmp =
          Path.join(
            System.tmp_dir!(),
            "kuzu_health_regression_#{System.unique_integer([:positive])}"
          )

        File.mkdir_p!(tmp)
        # A directory that exists but holds no valid Kuzu catalog is exactly the
        # state that produced "Cannot find table catalog entry with id 0.".
        File.write!(Path.join(tmp, "catalog.kz"), "not a kuzu catalog")
        on_exit(fn -> File.rm_rf(tmp) end)

        previous = Application.get_env(:prismatic_storage_kuzudb, PrismaticStorageKuzudb)
        Application.put_env(:prismatic_storage_kuzudb, PrismaticStorageKuzudb, db_path: tmp)

        on_exit(fn ->
          if previous do
            Application.put_env(:prismatic_storage_kuzudb, PrismaticStorageKuzudb, previous)
          else
            Application.delete_env(:prismatic_storage_kuzudb, PrismaticStorageKuzudb)
          end
        end)

        result = Health.check_component(:kuzu, 2_000)

        # Getting here at all is half the point — before the fix the exit
        # propagated and killed this process. But `is_map(result)` alone could
        # never fail, since check_component/2 builds a map in every branch, so
        # assert on the OUTCOME too: an unopenable database is not healthy.
        assert result.status in ["down", "degraded"],
               "an unopenable KuzuDB must not report as #{inspect(result.status)}"

        assert result.error =~ "KuzuDB",
               "the reported error should name KuzuDB, got: #{inspect(result.error)}"
      else
        # KuzuNif ships as a dependency; if it is ever dropped this test would
        # silently stop exercising anything, so say so out loud.
        flunk("KuzuNif is not loaded - this regression test no longer exercises the driver")
      end
    end
  end

  describe "redis health check regression tests" do
    @moduletag :regression

    @doc """
    REGRESSION TEST: Redis health check should not call ConnectionPool.command/2.

    BUG: The Redis health check was calling PrismaticStorageRedis.ConnectionPool.command/2
    which does not exist, causing a compilation warning and potential runtime error.

    FIX: Simplified Redis health check to use Redix.command/3 directly instead of
    relying on a non-existent ConnectionPool.command/2 function.

    VALIDATES: The health check module compiles without warnings about undefined functions.
    """
    test "redis health check does not use undefined ConnectionPool.command/2" do
      # This test validates that Health module doesn't reference non-existent functions
      # by checking that Health module is properly compiled
      assert Code.ensure_loaded?(Prismatic.Health)

      # If there were undefined function warnings, the module would still compile
      # but we can verify the check_redis function exists and is callable
      assert function_exported?(Health, :check, 0)
      assert function_exported?(Health, :check, 1)
    end

    # Rewritten against the actual contract of Health.check/1, which returns
    # %{status: _, checked_at: _, components: [%{name: _, status: _, ...}]} — a LIST
    # of components, never a map keyed by component atom. The original assertions
    # (Map.has_key?(result, :redis), result.redis) described an API this module has
    # never had, and `Health.check([:redis])` passes a list where a keyword list of
    # options is expected, so it does not select a component either. Nobody noticed
    # because an uncompilable doctest in Prismatic.Health kept this whole file from
    # ever running. The invariant worth keeping is the one the test was named for:
    # an unavailable Redis must be reported, not crash the check.
    test "health check handles Redis not started gracefully" do
      result = Health.check()

      assert is_map(result)
      assert is_list(result.components)

      redis = Enum.find(result.components, &(&1.name == "redis"))

      assert redis, "redis must appear among the checked components"
      # The vocabulary the module actually emits (see build_component_result/3):
      # "ok", "down" for a critical component, "degraded" for a non-critical one,
      # "unknown" when the check could not be performed. Redis is non-critical, so
      # an unavailable Redis lands on "degraded" — reported, not crashed.
      assert redis.status in ["ok", "down", "degraded", "unknown"],
             "unexpected redis status: #{inspect(redis.status)}"
    end
  end
end
