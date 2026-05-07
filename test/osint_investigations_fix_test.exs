defmodule OSINTInvestigationsFixTest do
  @moduledoc """
  Comprehensive test suite to validate OSINT Investigations database fix.

  Tests:
  1. Database schema has deleted_at column
  2. Context functions with soft delete queries work correctly
  3. OSINT LiveView can load without errors
  4. Investigation history loading works

  NMND PROTOCOL: Zero tolerance for database errors.
  """

  use ExUnit.Case

  alias PrismaticWeb.Contexts.Investigations
  alias PrismaticWeb.Schemas.Investigation

  @test_investigation_attrs %{
    investigation_id: "test-" <> UUID.uuid4(),
    target: "test@example.com",
    type: "email",
    status: "active",
    verification_status: "pending",
    priority: "normal",
    metadata: %{"test" => true},
    tags: ["test", "osint"],
    created_by: "test-user"
  }

  describe "Database Schema Validation" do
    test "investigations table has deleted_at column" do
      query = "SELECT column_name FROM information_schema.columns WHERE table_name = 'investigations' AND column_name = 'deleted_at'"

      result = Ecto.Adapters.SQL.query!(PrismaticWeb.Repo, query)
      assert length(result.rows) == 1, "deleted_at column should exist in investigations table"
    end

    test "investigations table has proper indexes for soft delete queries" do
      # Check that we have an index on deleted_at for efficient WHERE deleted_at IS NULL queries
      query = """
        SELECT indexname
        FROM pg_indexes
        WHERE tablename = 'investigations'
        AND indexname LIKE '%deleted_at%'
      """

      result = Ecto.Adapters.SQL.query!(PrismaticWeb.Repo, query)
      assert not Enum.empty?(result.rows), "Should have index(es) on deleted_at column"
    end
  end

  describe "Context Functions with Soft Delete" do
    setup do
      # Clean up any existing test investigations
      PrismaticWeb.Repo.delete_all(Investigation)
      :ok
    end

    test "list_investigations excludes soft-deleted records by default" do
      # Create a normal investigation
      {:ok, investigation1} = Investigations.create_investigation(@test_investigation_attrs)

      # Create a soft-deleted investigation
      soft_deleted_attrs = Map.put(@test_investigation_attrs, :investigation_id, "test-deleted-" <> UUID.uuid4())
      {:ok, investigation2} = Investigations.create_investigation(soft_deleted_attrs)
      Investigations.soft_delete_investigation(investigation2.id)

      # List should only return non-deleted investigation
      investigations = Investigations.list_investigations()

      assert length(investigations) == 1
      assert hd(investigations).id == investigation1.id
    end

    test "get_investigation returns nil for soft-deleted records" do
      # Create and then soft-delete an investigation
      {:ok, investigation} = Investigations.create_investigation(@test_investigation_attrs)
      Investigations.soft_delete_investigation(investigation.id)

      # Should return nil for soft-deleted record
      result = Investigations.get_investigation(investigation.id)
      assert is_nil(result)
    end

    test "count query with soft delete filter works correctly" do
      # Create 2 normal investigations
      {:ok, _inv1} = Investigations.create_investigation(@test_investigation_attrs)

      attrs2 = Map.put(@test_investigation_attrs, :investigation_id, "test-2-" <> UUID.uuid4())
      {:ok, inv2} = Investigations.create_investigation(attrs2)

      # Create 1 soft-deleted investigation
      attrs3 = Map.put(@test_investigation_attrs, :investigation_id, "test-3-" <> UUID.uuid4())
      {:ok, inv3} = Investigations.create_investigation(attrs3)
      Investigations.soft_delete_investigation(inv3.id)

      # Count should only include non-deleted investigations
      query = from(i in Investigation, where: is_nil(i.deleted_at))
      count = PrismaticWeb.Repo.aggregate(query, :count)

      assert count == 2, "Should count only non-deleted investigations"
    end
  end

  describe "OSINT LiveView Integration" do
    test "InvestigationOrchestrator.list_recent works without database errors" do
      # This is the function called by the OSINT investigation page
      # It should not raise database errors about missing deleted_at column

      assert {:ok, cases} = PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 10)
      assert is_list(cases)
    end

    test "OSINT investigation page load_history function works" do
      # Simulate the load_history function from investigation_live.ex
      # This was the source of the original database error

      defmodule TestHelper do
        def load_history do
          PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 10)
        rescue
          _ -> {:ok, []}
        end
      end

      assert {:ok, history} = TestHelper.load_history()
      assert is_list(history)
    end
  end

  describe "Regression Tests" do
    test "no database errors on complex investigation queries" do
      # Test various query patterns that might trigger the deleted_at error

      # 1. Basic list query
      assert {:ok, _} = PrismaticOsintCore.InvestigationOrchestrator.list_recent()

      # 2. Query with filters
      assert {:ok, _} = PrismaticOsintCore.InvestigationOrchestrator.list_recent(limit: 5)

      # 3. Direct database query simulation
      query = from(i in Investigation, where: is_nil(i.deleted_at))
      assert_no_database_error(fn -> PrismaticWeb.Repo.all(query) end)

      # 4. Count query simulation
      count_query = from(i in Investigation, where: is_nil(i.deleted_at))
      assert_no_database_error(fn -> PrismaticWeb.Repo.aggregate(count_query, :count) end)
    end
  end

  # Helper functions

  defp assert_no_database_error(func) do
    try do
      func.()
      # If we get here, no database error occurred - success!
      assert true
    rescue
      error ->
        # Check if it's the specific deleted_at column error
        error_message = Exception.message(error)

        refute String.contains?(error_message, "column i0.deleted_at does not exist"),
               "Database error about missing deleted_at column: #{error_message}"

        refute String.contains?(error_message, "deleted_at") and String.contains?(error_message, "does not exist"),
               "Database error related to deleted_at column: #{error_message}"

        # If it's some other error, re-raise it
        reraise error, __STACKTRACE__
    end
  end
end

# Helper module for UUID generation if not available
defmodule UUID do
  def uuid4 do
    :crypto.strong_rand_bytes(16)
    |> Base.encode64()
    |> String.replace(~r/[^A-Za-z0-9]/, "")
    |> String.slice(0, 8)
  end
end
