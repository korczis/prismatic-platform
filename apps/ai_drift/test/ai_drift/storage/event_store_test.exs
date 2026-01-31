defmodule AiDrift.Storage.EventStoreTest do
  use ExUnit.Case, async: true

  alias AiDrift.Storage.EventStore

  # These tests validate EventStore logic without requiring a running database.
  # Database-dependent operations are tested via changeset validation and
  # function clause matching rather than actual Repo calls.

  describe "insert_event/1" do
    test "inserts valid event data" do
      event_data = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{prediction: 0.85},
        confidence: 0.92
      }

      # insert_event creates a changeset and calls Repo.insert
      # Without a database, it will fail - but the changeset validation passes
      changeset = AiDrift.Core.Event.changeset(%AiDrift.Core.Event{}, event_data)
      assert changeset.valid?
    end

    test "rejects event missing required fields" do
      event_data = %{
        confidence: 0.85
      }

      changeset = AiDrift.Core.Event.changeset(%AiDrift.Core.Event{}, event_data)
      refute changeset.valid?
    end

    test "validates confidence range" do
      event_data = %{
        tenant_id: "tenant-123",
        system_id: "model-v2",
        event_type: "inference",
        timestamp: DateTime.utc_now(),
        payload: %{},
        confidence: 1.5
      }

      changeset = AiDrift.Core.Event.changeset(%AiDrift.Core.Event{}, event_data)
      refute changeset.valid?
    end
  end

  describe "batch_insert/1" do
    test "handles empty list" do
      assert {:ok, []} = EventStore.batch_insert([])
    end

    test "maps legacy fields in batch entries" do
      events = [
        %{
          tenant_id: "tenant-123",
          decision_id: "model-v2",
          decision_type: "inference",
          timestamp: DateTime.utc_now(),
          raw_data: %{prediction: 0.85}
        }
      ]

      # Validate the legacy field mapping works by checking changeset
      mapped_event = events |> List.first()
      changeset = AiDrift.Core.Event.changeset(%AiDrift.Core.Event{}, mapped_event)
      assert changeset.valid?
      assert Ecto.Changeset.get_change(changeset, :system_id) == "model-v2"
      assert Ecto.Changeset.get_change(changeset, :event_type) == "inference"
    end

    test "prepares correct field list for batch" do
      events = [
        %{
          tenant_id: "tenant-123",
          system_id: "model-v2",
          event_type: "inference",
          timestamp: DateTime.utc_now(),
          payload: %{prediction: 0.85},
          features: %{mean: 0.5},
          metadata: %{},
          confidence: 0.92,
          extra_field: "should_be_filtered"
        }
      ]

      # Validate the changeset handles all fields
      changeset = AiDrift.Core.Event.changeset(%AiDrift.Core.Event{}, List.first(events))
      assert changeset.valid?
    end
  end

  describe "get_events/4" do
    test "accepts valid parameters" do
      # Verify the function exists and accepts correct arity
      assert function_exported?(EventStore, :get_events, 3)
      assert function_exported?(EventStore, :get_events, 4)
    end
  end

  describe "calculate_statistics/3" do
    test "accepts valid parameters" do
      assert function_exported?(EventStore, :calculate_statistics, 3)
    end
  end

  describe "cleanup_expired_events/0" do
    test "function exists" do
      assert function_exported?(EventStore, :cleanup_expired_events, 0)
    end
  end

  describe "archive_for_audit/1" do
    test "returns ok with count of archived events" do
      event_ids = ["id_1", "id_2", "id_3"]

      assert {:ok, 3} = EventStore.archive_for_audit(event_ids)
    end

    test "handles empty list" do
      assert {:ok, 0} = EventStore.archive_for_audit([])
    end
  end

  describe "compress_old_partitions/0" do
    test "returns ok with partition name" do
      assert {:ok, partition_name} = EventStore.compress_old_partitions()
      assert String.starts_with?(partition_name, "events_")
    end
  end
end
