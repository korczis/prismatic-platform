defmodule NMNDOSINTInvestigationsRegressionTest do
  @moduledoc """
  NMND Protocol Regression Tests for OSINT Investigations Database Fix.

  PURPOSE: Prevent regression of the critical database error:
  "column i0.deleted_at does not exist" on OSINT investigations page.

  COVERAGE:
  - Database schema validation
  - Soft delete query patterns
  - OSINT LiveView integration points
  - Investigation context functions
  - Performance index validation

  DOCTRINE: NO MERCY, NO DOUBTS - Zero tolerance for database errors.
  """

  use ExUnit.Case
  import ExUnit.CaptureLog

  @moduletag timeout: 120_000

  describe "NMND Database Schema Validation" do
    test "investigations table has all required soft delete columns and indexes" do
      # Test 1: deleted_at column exists with correct type
      column_query = """
        SELECT column_name, data_type, is_nullable
        FROM information_schema.columns
        WHERE table_name = 'investigations' AND column_name = 'deleted_at'
      """

      {:ok, result} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, column_query)

      assert length(result.rows) == 1, "deleted_at column must exist"

      [column_name, data_type, is_nullable] = hd(result.rows)
      assert column_name == "deleted_at"
      assert data_type in ["timestamp without time zone", "timestamp(0) without time zone"]
      assert is_nullable == "YES"

      # Test 2: deleted_at index exists for performance
      index_query = """
        SELECT indexname, indexdef
        FROM pg_indexes
        WHERE tablename = 'investigations' AND indexdef LIKE '%deleted_at%'
      """

      {:ok, index_result} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, index_query)
      assert not Enum.empty?(index_result.rows), "deleted_at index must exist for performance"

      # Test 3: Composite indexes include deleted_at for filtered queries
      composite_index_query = """
        SELECT indexname
        FROM pg_indexes
        WHERE tablename = 'investigations'
        AND (indexdef LIKE '%status%deleted_at%' OR indexdef LIKE '%type%deleted_at%')
      """

      {:ok, composite_result} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, composite_index_query)
      assert not Enum.empty?(composite_result.rows), "Composite indexes with deleted_at should exist"
    end

    test "all soft delete query patterns work correctly" do
      # Pattern 1: Basic soft delete filter (the original failing query)
      basic_query = "SELECT count(i0.\"id\") FROM \"investigations\" AS i0 WHERE (i0.\"deleted_at\" IS NULL)"
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, basic_query)

      # Pattern 2: Filtered soft delete query
      filtered_query = """
        SELECT count(*) FROM investigations
        WHERE status = 'active' AND deleted_at IS NULL
      """
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, filtered_query)

      # Pattern 3: Join with soft delete
      join_query = """
        SELECT i.id FROM investigations i
        LEFT JOIN investigation_templates t ON i.template_id = t.id
        WHERE i.deleted_at IS NULL
        LIMIT 1
      """
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, join_query)

      # Pattern 4: Aggregate with soft delete
      agg_query = """
        SELECT status, COUNT(*) as count
        FROM investigations
        WHERE deleted_at IS NULL
        GROUP BY status
      """
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, agg_query)
    end
  end

  describe "NMND OSINT Context Functions" do
    test "PrismaticWeb.Contexts.Investigations functions work without database errors" do
      # The original error occurred in this context when loading investigations

      # Test list_investigations with soft delete filter
      assert_no_database_error(fn ->
        PrismaticWeb.Contexts.Investigations.list_investigations(limit: 5)
      end)

      # Test count with various filters
      assert_no_database_error(fn ->
        PrismaticWeb.Contexts.Investigations.list_investigations(status: "active")
      end)

      assert_no_database_error(fn ->
        PrismaticWeb.Contexts.Investigations.list_investigations(type: "email")
      end)

      # Test with include_deleted option
      assert_no_database_error(fn ->
        PrismaticWeb.Contexts.Investigations.list_investigations(include_deleted: true)
      end)
    end

    test "OSINT investigation orchestrator functions work correctly" do
      # Test the specific function called by OSINT investigation page
      assert_no_database_error(fn ->
        PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 10)
      end)

      assert_no_database_error(fn ->
        PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 5)
      end)

      # Test empty database case
      assert_no_database_error(fn ->
        PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 100)
      end)
    end
  end

  describe "NMND LiveView Integration Points" do
    test "OSINT investigation LiveView load_history function works" do
      # This simulates the exact function call that was failing
      load_history_func = fn ->
        case PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 10) do
          {:ok, cases} -> cases
          _ -> []
        end
      end

      assert_no_database_error(load_history_func)

      # Ensure it returns a list
      result = load_history_func.()
      assert is_list(result)
    end

    test "investigation-related mount and event handlers work correctly" do
      # Test various scenarios that trigger database queries in LiveView

      # Mount scenario - loading recent investigations
      mount_simulation = fn ->
        recent = PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 10)
        case recent do
          {:ok, investigations} -> {:ok, investigations}
          error -> error
        end
      end

      assert_no_database_error(mount_simulation)

      # Event handler scenario - viewing specific investigation
      view_simulation = fn ->
        # This would normally use a real ID, but we're testing the query pattern
        recent_result = PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 1)

        case recent_result do
          {:ok, []} -> {:ok, nil}
          {:ok, [investigation | _]} ->
            PrismaticOsintCore.InvestigationOrchestrator.get_investigation(investigation.id)
          error -> error
        end
      end

      assert_no_database_error(view_simulation)
    end
  end

  describe "NMND Performance and Edge Cases" do
    test "soft delete queries perform efficiently with indexes" do
      # Test that queries use indexes (should be fast even with large datasets)
      start_time = System.monotonic_time(:millisecond)

      # Run the original failing query multiple times
      for _ <- 1..10 do
        query = "SELECT count(i0.\"id\") FROM \"investigations\" AS i0 WHERE (i0.\"deleted_at\" IS NULL)"
        {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, query)
      end

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete quickly with proper indexing (< 1 second for 10 queries)
      assert duration < 1000, "Soft delete queries should be fast with proper indexing"
    end

    test "handles edge cases in investigation queries" do
      # Test NULL handling
      null_test_query = """
        SELECT COUNT(*)
        FROM investigations
        WHERE deleted_at IS NULL AND status IS NOT NULL
      """
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, null_test_query)

      # Test empty result sets
      empty_test_query = """
        SELECT * FROM investigations
        WHERE deleted_at IS NULL AND id = '00000000-0000-0000-0000-000000000000'
      """
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, empty_test_query)

      # Test date comparisons
      date_test_query = """
        SELECT COUNT(*)
        FROM investigations
        WHERE deleted_at IS NULL AND inserted_at > NOW() - INTERVAL '1 day'
      """
      assert {:ok, _} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, date_test_query)
    end
  end

  describe "NMND Migration Validation" do
    test "migration was applied correctly and is recorded" do
      # Check that our migration was applied
      migration_check_query = """
        SELECT version
        FROM schema_migrations
        WHERE version = '20260311200000' OR version = '20260311193119'
      """

      {:ok, result} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, migration_check_query)
      assert not Enum.empty?(result.rows), "Migration should be recorded in schema_migrations"
    end

    test "database schema is consistent and complete" do
      # Verify investigations table has all expected columns for soft delete
      expected_columns = ["id", "deleted_at", "archived_at", "status", "inserted_at", "updated_at"]

      columns_query = """
        SELECT column_name
        FROM information_schema.columns
        WHERE table_name = 'investigations'
        AND column_name = ANY($1)
        ORDER BY column_name
      """

      {:ok, result} = Ecto.Adapters.SQL.query(PrismaticWeb.Repo, columns_query, [expected_columns])
      found_columns = Enum.map(result.rows, fn [col] -> col end)

      for expected_col <- expected_columns do
        assert expected_col in found_columns, "Column #{expected_col} should exist in investigations table"
      end
    end
  end

  # Helper Functions

  defp assert_no_database_error(func) when is_function(func, 0) do
    try do
      result = func.()
      # If we get here without exception, the function succeeded
      assert true, "Function executed without database errors"
      result
    rescue
      error ->
        error_message = Exception.message(error)

        # Check for the specific deleted_at column error
        if String.contains?(error_message, "deleted_at") and
           String.contains?(error_message, "does not exist") do
          flunk("Critical database error detected: #{error_message}")
        end

        # Check for other database schema errors
        if String.contains?(error_message, "column") and
           String.contains?(error_message, "does not exist") do
          flunk("Database schema error detected: #{error_message}")
        end

        # If it's some other error, re-raise it for investigation
        reraise error, __STACKTRACE__
    end
  end
end
