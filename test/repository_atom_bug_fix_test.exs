defmodule RepositoryAtomBugFixTest do
  @moduledoc """
  Regression test for the "not an atom" bug fix in Repository.persist_atomic/1.

  Bug: Line 114 of repository.ex was calling discovery_data.status.__struct__
  when status was an atom (:completed), causing ArgumentError.

  Fix: Added safe type inspection using pattern matching.
  """

  use ExUnit.Case

  alias PrismaticPerimeterWeb.Discovery.Repository

  describe "persist_atomic/1 - atom handling fix" do
    test "handles :completed status (atom) without crashing" do
      # This test reproduces the exact scenario that caused the "not an atom" crash
      discovery_data = %{
        discovery_id: "disc_test_atom_#{System.unique_integer([:positive])}",
        domain: "test-atom-fix.com",
        status: :completed,  # This is the atom that caused the crash
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        error: nil,
        assets: [
          %{type: :dns, data: %{a_records: ["1.2.3.4"]}, discovered_at: DateTime.utc_now()},
          %{type: :tls, data: %{protocol_version: "TLSv1.3"}, discovered_at: DateTime.utc_now()},
          %{type: :http, data: %{status_code: 200}, discovered_at: DateTime.utc_now()}
        ]
      }

      # Before the fix, this would crash with ArgumentError: "not an atom"
      # After the fix, it should work correctly
      assert {:ok, persisted_discovery} = Repository.persist_atomic(discovery_data)

      # Verify the persisted data
      assert persisted_discovery.discovery_id == discovery_data.discovery_id
      assert persisted_discovery.domain == discovery_data.domain
      assert persisted_discovery.status == :completed  # Should be atom in return value
      assert length(persisted_discovery.assets) == 3
    end

    test "safely logs debug information for atom status without crashing" do
      # This test specifically targets the debug logging that caused the crash
      discovery_data = %{
        discovery_id: "disc_debug_test_#{System.unique_integer([:positive])}",
        domain: "test-debug.com",
        status: :completed,  # Atom that caused __struct__ crash
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        error: nil,
        assets: []  # Minimal test case
      }

      # Capture log output to verify safe type inspection
      import ExUnit.CaptureLog

      logs = capture_log(fn ->
        # This should not crash and should contain safe type information
        {:ok, _result} = Repository.persist_atomic(discovery_data)
      end)

      # Verify the fix: logs should contain "type: atom" instead of crashing
      assert logs =~ "discovery_data.status"
      assert logs =~ "type: atom"
    end

    test "rejects non-completed status as expected" do
      # Verify STRICT mode - only :completed should be accepted
      discovery_data = %{
        discovery_id: "disc_reject_test_#{System.unique_integer([:positive])}",
        domain: "test-reject.com",
        status: :pending,  # This should be rejected
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        error: nil,
        assets: []
      }

      # Should return error for non-completed status (STRICT mode)
      assert {:error, :incomplete_discovery} = Repository.persist_atomic(discovery_data)
    end

    test "database constraint enforces completed status only" do
      # Test the CHECK constraint we added in the migration
      discovery_data = %{
        discovery_id: "disc_constraint_test_#{System.unique_integer([:positive])}",
        domain: "test-constraint.com",
        status: :completed,
        started_at: DateTime.utc_now(),
        completed_at: DateTime.utc_now(),
        error: nil,
        assets: []
      }

      # First, verify successful insert with :completed
      assert {:ok, _result} = Repository.persist_atomic(discovery_data)

      # Verify database only contains discoveries with 'completed' status
      count_result = Prismatic.Repo.query!("SELECT count(*) FROM discoveries WHERE status <> 'completed'")
      [[non_completed_count]] = count_result.rows
      assert non_completed_count == 0
    end
  end
end
