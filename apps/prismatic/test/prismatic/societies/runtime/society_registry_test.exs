defmodule Prismatic.Societies.Runtime.SocietyRegistryTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.Runtime.SocietyRegistry

  describe "registration" do
    test "register_society/1 registers a new society successfully" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register the society (this also starts monitoring)
      assert {:ok, pid} = SocietyRegistry.register_society(society_id)
      assert is_pid(pid)
      assert Process.alive?(pid)
    end

    test "register_society/1 prevents duplicate registration" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # First registration succeeds
      assert {:ok, pid1} = SocietyRegistry.register_society(society_id)

      # Second registration fails with already_registered error
      assert {:error, {:already_registered, pid2}} = SocietyRegistry.register_society(society_id)
      assert pid1 == pid2
    end

    test "unregister_society/1 unregisters a society successfully" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register first
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)
      assert {:ok, _} = SocietyRegistry.lookup_society(society_id)

      # Unregister
      assert :ok = SocietyRegistry.unregister_society(society_id)

      # Verify it's gone
      assert {:error, :not_found} = SocietyRegistry.lookup_society(society_id)
    end
  end

  describe "lookup" do
    test "lookup_society/1 finds a registered society" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register first
      assert {:ok, registered_pid} = SocietyRegistry.register_society(society_id)

      # Lookup should find it
      assert {:ok, looked_up_pid} = SocietyRegistry.lookup_society(society_id)
      assert registered_pid == looked_up_pid
    end

    test "lookup_society/1 returns error for non-existent society" do
      society_id = "non-existent-society-#{System.unique_integer([:positive])}"

      assert {:error, :not_found} = SocietyRegistry.lookup_society(society_id)
    end
  end

  describe "listing" do
    test "list_running_societies/0 returns all registered societies" do
      # Register two societies
      society_id_1 = "test-society-#{System.unique_integer([:positive])}"
      society_id_2 = "test-society-#{System.unique_integer([:positive])}"

      assert {:ok, _pid1} = SocietyRegistry.register_society(society_id_1)
      assert {:ok, _pid2} = SocietyRegistry.register_society(society_id_2)

      # List should include both our societies
      societies = SocietyRegistry.list_running_societies()

      # Verify structure of returned data
      society_ids = Enum.map(societies, & &1.society_id)
      assert society_id_1 in society_ids
      assert society_id_2 in society_ids

      # Verify at least 2 societies (our registrations)
      # Don't check exact count due to async tests sharing the Registry
      assert length(societies) >= 2
    end

    test "count_running_societies/0 returns correct count" do
      # Get initial count
      initial_count = SocietyRegistry.count_running_societies()

      # Register a society
      society_id = "test-society-#{System.unique_integer([:positive])}"
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)

      # Count should increase by 1
      assert SocietyRegistry.count_running_societies() == initial_count + 1

      # Unregister
      assert :ok = SocietyRegistry.unregister_society(society_id)

      # Count should return to initial
      assert SocietyRegistry.count_running_societies() == initial_count
    end
  end

  describe "status checks" do
    test "society_running?/1 returns true for registered society" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Society not running yet
      refute SocietyRegistry.society_running?(society_id)

      # Register society
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)

      # Now it should be running
      assert SocietyRegistry.society_running?(society_id)
    end

    test "society_running?/1 returns false after unregistration" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register first
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)
      assert SocietyRegistry.society_running?(society_id)

      # Unregister
      assert :ok = SocietyRegistry.unregister_society(society_id)

      # Should no longer be running
      refute SocietyRegistry.society_running?(society_id)
    end
  end

  describe "metadata management" do
    test "get_society_metadata/1 retrieves metadata successfully" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register society (automatically creates metadata with started_at and society_id)
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)

      # Get metadata
      assert {:ok, metadata} = SocietyRegistry.get_society_metadata(society_id)

      # Verify metadata structure
      assert is_map(metadata)
      assert metadata.society_id == society_id
      assert %DateTime{} = metadata.started_at

      assert DateTime.diff(DateTime.truncate(DateTime.utc_now(), :second), metadata.started_at) <
               2
    end

    test "get_society_metadata/1 returns error for non-existent society" do
      society_id = "non-existent-society-#{System.unique_integer([:positive])}"

      assert {:error, :not_found} = SocietyRegistry.get_society_metadata(society_id)
    end

    test "update_society_metadata/2 updates metadata successfully" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register society
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)

      # Update metadata with new fields
      new_metadata = %{
        status: :active,
        task_count: 5,
        last_task_completed_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      assert :ok = SocietyRegistry.update_society_metadata(society_id, new_metadata)

      # Verify metadata was updated
      assert {:ok, metadata} = SocietyRegistry.get_society_metadata(society_id)
      assert metadata.status == :active
      assert metadata.task_count == 5
      assert metadata.last_task_completed_at

      # Original metadata should still be present
      assert metadata.society_id == society_id
      assert metadata.started_at
    end

    test "update_society_metadata/2 merges with existing metadata" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register society
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)

      # First update
      assert :ok = SocietyRegistry.update_society_metadata(society_id, %{field1: "value1"})

      # Second update (should merge, not replace)
      assert :ok = SocietyRegistry.update_society_metadata(society_id, %{field2: "value2"})

      # Both fields should be present
      assert {:ok, metadata} = SocietyRegistry.get_society_metadata(society_id)
      assert metadata.field1 == "value1"
      assert metadata.field2 == "value2"
    end

    test "update_society_metadata/2 returns error for non-existent society" do
      society_id = "non-existent-society-#{System.unique_integer([:positive])}"

      assert {:error, :not_found} =
               SocietyRegistry.update_society_metadata(society_id, %{status: :active})
    end
  end

  describe "error handling" do
    test "handles nil society_id gracefully" do
      # lookup_society with nil
      assert {:error, :not_found} = SocietyRegistry.lookup_society(nil)

      # society_running? with nil
      refute SocietyRegistry.society_running?(nil)

      # get_society_metadata with nil
      assert {:error, :not_found} = SocietyRegistry.get_society_metadata(nil)
    end

    test "handles empty string society_id" do
      # Empty string is technically valid but unlikely to be registered
      assert {:error, :not_found} = SocietyRegistry.lookup_society("")
      refute SocietyRegistry.society_running?("")
      assert {:error, :not_found} = SocietyRegistry.get_society_metadata("")
    end

    test "unregister_society/1 is idempotent" do
      society_id = "test-society-#{System.unique_integer([:positive])}"

      # Register and unregister
      assert {:ok, _pid} = SocietyRegistry.register_society(society_id)
      assert :ok = SocietyRegistry.unregister_society(society_id)

      # Unregister again (should not crash)
      assert :ok = SocietyRegistry.unregister_society(society_id)

      # Should still not be found
      assert {:error, :not_found} = SocietyRegistry.lookup_society(society_id)
    end
  end
end
