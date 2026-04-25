defmodule PrismaticStorageDuckdb.Test.RealBackends do
  @moduledoc """
  Test backend setup for DuckDB real backend integration testing.

  Provides setup and cleanup for real DuckDB instances used in integration tests.
  Uses unique temporary files to prevent conflicts between parallel test runs.
  """

  require Logger

  @doc """
  Setup a real DuckDB backend for testing.

  Returns the path to a temporary DuckDB database file that will be used
  for the test session. Each call creates a unique database file to prevent
  conflicts between parallel test runs.

  ## Returns

  - `{:ok, db_path}` - Path to the temporary database file
  - `{:error, reason}` - If setup fails
  """
  @spec setup_duckdb() :: {:ok, String.t()} | {:error, term()}
  def setup_duckdb do
    Logger.info("[RealBackends] Setting up DuckDB backend...")

    # Create unique temporary database file
    timestamp = System.system_time(:microsecond)
    pid_str = :erlang.pid_to_list(self()) |> to_string()
    db_filename = "test_duckdb_#{timestamp}_#{String.replace(pid_str, ["<", ">", "."], "_")}.db"

    # Use system temp directory
    temp_dir = System.tmp_dir!()
    db_path = Path.join(temp_dir, db_filename)

    # Ensure the file doesn't already exist
    File.rm(db_path)

    # Test that we can open the database
    case Duckdbex.open(db_path) do
      {:ok, db} ->
        case Duckdbex.connection(db) do
          {:ok, conn} ->
            # Test basic functionality
            case Duckdbex.query(conn, "SELECT 42 as test") do
              {:ok, _ref} ->
                # Clean up test connection
                Duckdbex.release(conn)
                Duckdbex.release(db)

                Logger.info("[RealBackends] DuckDB backend ready at: #{db_path}")
                {:ok, db_path}

              {:error, reason} ->
                Duckdbex.release(conn)
                Duckdbex.release(db)
                File.rm(db_path)
                Logger.error("[RealBackends] DuckDB query test failed: #{inspect(reason)}")
                {:error, {:query_test_failed, reason}}
            end

          {:error, reason} ->
            Duckdbex.release(db)
            File.rm(db_path)
            Logger.error("[RealBackends] DuckDB connection failed: #{inspect(reason)}")
            {:error, {:connection_failed, reason}}
        end

      {:error, reason} ->
        File.rm(db_path)
        Logger.error("[RealBackends] DuckDB open failed: #{inspect(reason)}")
        {:error, {:open_failed, reason}}
    end
  end

  @doc """
  Cleanup all test backends and temporary files.

  This function cleans up any temporary DuckDB files that may have been
  created during testing. It's safe to call multiple times.
  """
  @spec cleanup_all() :: :ok
  def cleanup_all do
    Logger.info("[RealBackends] Cleaning up DuckDB test backends...")

    temp_dir = System.tmp_dir!()

    # Find and remove all test DuckDB files
    case File.ls(temp_dir) do
      {:ok, files} ->
        test_db_files =
          files
          |> Enum.filter(&String.starts_with?(&1, "test_duckdb_"))
          |> Enum.filter(&String.ends_with?(&1, ".db"))

        Enum.each(test_db_files, fn file ->
          file_path = Path.join(temp_dir, file)
          case File.rm(file_path) do
            :ok ->
              Logger.debug("[RealBackends] Removed test DB file: #{file}")
            {:error, reason} ->
              Logger.warning("[RealBackends] Failed to remove #{file}: #{inspect(reason)}")
          end
        end)

        Logger.info("[RealBackends] Cleanup completed")
        :ok

      {:error, reason} ->
        Logger.warning("[RealBackends] Could not list temp directory: #{inspect(reason)}")
        :ok
    end
  end

  @doc """
  Setup a DuckDB backend for contract testing.

  This is a convenience function that wraps setup_duckdb/0 for use in
  contract test scenarios.
  """
  @spec setup_duckdb_for_contract_test() :: {:ok, String.t()} | {:error, term()}
  def setup_duckdb_for_contract_test do
    setup_duckdb()
  end

  @doc """
  Check if DuckDB is available in the test environment.

  ## Returns

  - `true` - If DuckDB is available and functional
  - `false` - If DuckDB is not available or not working
  """
  @spec duckdb_available?() :: boolean()
  def duckdb_available? do
    try do
      case setup_duckdb() do
        {:ok, db_path} ->
          File.rm(db_path)
          true
        {:error, _reason} ->
          false
      end
    rescue
      _ -> false
    end
  end
end
