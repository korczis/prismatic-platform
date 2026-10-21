defmodule PrismaticStorage.DuckDB.ConnectionPoolTest do
  @moduledoc """
  Regression test for GitLab #1934: `PrismaticStorage.DuckDB.ConnectionPool`
  had no catch-all `handle_info/2`, so any message other than `:health_check`
  raised `FunctionClauseError`, crashed the pool and released its DuckDB
  connection (with the in-memory database, every row went with it).

  The test uses the pool the application started, or starts one when the
  application has not (config/test.exs sets `use_memory_db: true`, so that
  pool is in-memory too).
  """

  # Not async: the test talks to the named singleton pool.
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias PrismaticStorage.DuckDB.ConnectionPool

  describe "stray message resilience" do
    # The umbrella's default formatter is {Prismatic.Logger, :format}, which
    # lives in prismatic_core. This app does not depend on prismatic_core, so
    # in a standalone run the formatter raises :undef. With test_helper's
    # global capture_log: true, that crash report is itself captured and
    # formatted with the same formatter, and the pool blocks inside Logger
    # until :sys.get_state times out. The test therefore turns the global
    # capture off and captures with a plain format that needs no other app.
    @tag capture_log: false
    test "ignores a stray message and keeps the connection, its data and counters" do
      pid =
        case Process.whereis(ConnectionPool) do
          nil -> start_supervised!(ConnectionPool)
          existing -> existing
        end

      # A row in a temporary table lives only as long as the pool's DuckDB
      # connection. If the stray message crashed the pool, terminate/2 would
      # release the connection and the row would be gone.
      table = "stray_message_probe_#{System.unique_integer([:positive])}"
      assert {:ok, _} = ConnectionPool.query("CREATE TEMP TABLE #{table} (id INTEGER)")
      assert {:ok, _} = ConnectionPool.query("INSERT INTO #{table} VALUES (42)")
      %{query_count: queries_before} = ConnectionPool.stats()

      monitor_ref = Process.monitor(pid)

      log =
        capture_log([format: "$message"], fn ->
          send(pid, {:stray_message, make_ref()})
          # Answered only after the stray message was handled; exits if the
          # stray message crashed the pool.
          _state = :sys.get_state(pid)
        end)

      refute_received {:DOWN, ^monitor_ref, :process, ^pid, _reason}
      assert Process.alive?(pid)
      assert log =~ "[DuckDB.ConnectionPool] Unexpected message ignored"
      assert %{status: _status} = ConnectionPool.health_check()

      # Same connection, same counters: the row and the query count survived.
      assert %{query_count: ^queries_before} = ConnectionPool.stats()
      assert {:ok, %{rows: [[42]]}} = ConnectionPool.query("SELECT id FROM #{table}")
      assert {:ok, _} = ConnectionPool.query("DROP TABLE #{table}")

      Process.demonitor(monitor_ref, [:flush])
    end
  end
end
