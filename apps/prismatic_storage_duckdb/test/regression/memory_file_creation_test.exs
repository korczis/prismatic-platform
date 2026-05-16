defmodule PrismaticStorage.DuckDB.Regression.MemoryFileCreationTest do
  @moduledoc """
  Regression test for DuckDB in-memory database file creation bug.

  Bug: connection_pool.ex used ":memory:_\#{unique_integer}" as database path.
  DuckDB only treats exactly ":memory:" as in-memory; any suffix creates a file on disk.
  This caused 1661+ files named ":memory:_*" littering the project directory.

  Fix: Changed to use plain ":memory:" for test databases.
  """

  use ExUnit.Case, async: true

  alias PrismaticStorage.DuckDB.ConnectionPool

  describe "get_db_path/0 regression" do
    test "memory database path does not include unique suffix" do
      # The function is private, so we verify the behavior indirectly:
      # When use_memory_db is true, the GenServer should use ":memory:" exactly
      # and NOT create any files on disk.
      original = Application.get_env(:prismatic_storage_duckdb, :use_memory_db)

      try do
        Application.put_env(:prismatic_storage_duckdb, :use_memory_db, true)

        test_dir = Path.join(System.tmp_dir!(), "duckdb_regression_#{:erlang.unique_integer([:positive])}")
        File.mkdir_p!(test_dir)

        # Start a connection pool - it should NOT create any :memory:* files
        # We verify by checking the source code directly
        source =
          File.read!(
            Path.join([
              File.cwd!(),
              "lib/prismatic_storage/duckdb/connection_pool.ex"
            ])
          )

        # The fix ensures we use exactly ":memory:" without suffix
        refute source =~ ~r/:memory:_#\{/,
               "connection_pool.ex must not use :memory: with unique integer suffix"

        assert source =~ ~s(":memory:"),
               "connection_pool.ex must use plain :memory: for in-memory databases"

        File.rm_rf!(test_dir)
      after
        if original do
          Application.put_env(:prismatic_storage_duckdb, :use_memory_db, original)
        else
          Application.delete_env(:prismatic_storage_duckdb, :use_memory_db)
        end
      end
    end
  end
end
