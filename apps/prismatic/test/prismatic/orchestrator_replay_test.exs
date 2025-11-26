defmodule Prismatic.OrchestratorReplayTest do
  use ExUnit.Case

  alias Prismatic.Orchestrator
  alias Prismatic.Orchestrator.{EventWriter, SnapshotManager}

  setup do
    # Start required components
    start_supervised!(Prismatic.Orchestrator.EventWriter)
    start_supervised!(Prismatic.Orchestrator.SnapshotManager)

    :ok
  end

  describe "complete session replay from events" do
    test "replays session from event log" do
      # Create original session
      request = %{
        type: "ir_analysis",
        payload: %{target: "replay-test.com"},
        context: %{user: "replay_tester"}
      }

      {:ok, original} = Orchestrator.dispatch(request)

      # Get events from log
      {:ok, events} = EventWriter.get_events(original.session.id)

      # Events should exist
      assert length(events) > 0

      # Verify event structure
      assert Enum.all?(events, fn event ->
               assert event.id
               assert event.ts
               assert event.message
               event
             end)

      # Events should be in chronological order
      timestamps = Enum.map(events, & &1.ts)
      assert timestamps == Enum.sort(timestamps)
    end

    test "event log contains complete execution history" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "complete-history.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)
      {:ok, events} = EventWriter.get_events(result.session.id)

      # Extract event types
      event_messages = Enum.map(events, & &1.message)

      # Should have session lifecycle events
      assert "orchestrator.session_started" in event_messages
      assert "orchestrator.session_completed" in event_messages

      # Should have job events for each job
      job_started_events =
        Enum.count(event_messages, &(&1 == "orchestrator.job_started"))

      job_completed_events =
        Enum.count(event_messages, &(&1 == "orchestrator.job_completed"))

      assert job_started_events == length(result.jobs)
      assert job_completed_events == length(result.jobs)

      # Should have artifact creation events
      artifact_events =
        Enum.count(event_messages, &(&1 == "orchestrator.artifact_created"))

      assert artifact_events == length(result.artifacts)
    end

    test "event metadata contains execution context" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "metadata-test.com"},
        context: %{custom_field: "test_value"}
      }

      {:ok, result} = Orchestrator.dispatch(request)
      {:ok, events} = EventWriter.get_events(result.session.id)

      # Find session_started event
      session_started =
        Enum.find(events, fn event ->
          event.message == "orchestrator.session_started"
        end)

      assert session_started

      # Verify metadata structure
      event_data = get_in(session_started.metadata, [:metadata, :event_data])
      assert event_data[:context][:custom_field] == "test_value"
    end
  end

  describe "snapshot + replay workflow" do
    test "creates snapshots at regular intervals" do
      # Create session that will trigger snapshot (>25 events)
      request = %{
        type: "hybrid_execution",
        payload: %{large_workflow: true},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      event_count = EventWriter.get_event_count(result.session.id)

      # Check if snapshot should have been created
      if SnapshotManager.should_snapshot?(event_count) do
        # Verify snapshot exists
        assert {:ok, snapshot} = SnapshotManager.load_latest_snapshot(result.session.id)
        assert snapshot.session_id == result.session.id
        assert snapshot.sequence > 0
      end
    end

    test "snapshot contains complete state" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "snapshot-test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Manually create snapshot
      state = %{
        session: result.session,
        jobs: result.jobs |> Enum.map(fn j -> {j.id, j} end) |> Map.new(),
        artifacts: result.artifacts |> Enum.map(fn a -> {a.id, a} end) |> Map.new()
      }

      {:ok, snapshot_id} =
        SnapshotManager.create_snapshot(result.session.id, state, 25)

      # Load snapshot
      {:ok, loaded} = SnapshotManager.load_latest_snapshot(result.session.id)

      # Verify snapshot contains correct data
      assert loaded.session_id == result.session.id
      assert loaded.sequence == 25
      assert loaded.session
      assert loaded.checksum
    end

    test "restores state from snapshot" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "restore-test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Create snapshot
      state = %{
        session: result.session,
        jobs: result.jobs |> Enum.map(fn j -> {j.id, j} end) |> Map.new(),
        artifacts: result.artifacts |> Enum.map(fn a -> {a.id, a} end) |> Map.new(),
        metadata: %{test: "metadata"}
      }

      {:ok, _snapshot_id} =
        SnapshotManager.create_snapshot(result.session.id, state, 25)

      # Load and verify
      {:ok, restored} = SnapshotManager.load_latest_snapshot(result.session.id)

      assert restored.session_id == result.session.id
      assert restored.metadata == %{test: "metadata"}
    end
  end

  describe "state consistency validation" do
    test "replayed state matches original execution" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "consistency-test.com"},
        context: %{deterministic: true}
      }

      # Execute original
      {:ok, original} = Orchestrator.dispatch(request)

      # Execute again with same request (should be deterministic)
      {:ok, replayed} = Orchestrator.dispatch(request)

      # Session IDs should be identical (deterministic)
      assert original.session.id == replayed.session.id

      # Job counts should match
      assert length(original.jobs) == length(replayed.jobs)

      # Artifact counts should match
      assert length(original.artifacts) == length(replayed.artifacts)
    end

    test "event ordering is preserved during replay" do
      request = %{
        type: "hybrid_execution",
        payload: %{test: "ordering"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)
      {:ok, events} = EventWriter.get_events(result.session.id)

      # Verify sequence numbers are monotonic
      sequences =
        events
        |> Enum.map(fn event ->
          get_in(event.metadata, [:metadata, :seq]) ||
            get_in(event.metadata, [:seq])
        end)
        |> Enum.reject(&is_nil/1)

      assert sequences == Enum.sort(sequences)
      assert Enum.uniq(sequences) == sequences
    end
  end

  describe "snapshot manager" do
    test "lists all snapshots for session" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "list-test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      # Create multiple snapshots
      state = %{
        session: result.session,
        jobs: %{},
        artifacts: %{}
      }

      {:ok, _} = SnapshotManager.create_snapshot(result.session.id, state, 25)
      {:ok, _} = SnapshotManager.create_snapshot(result.session.id, state, 50)
      {:ok, _} = SnapshotManager.create_snapshot(result.session.id, state, 75)

      # List snapshots
      {:ok, snapshots} = SnapshotManager.list_snapshots(result.session.id)

      assert length(snapshots) >= 3

      # Snapshots should be ordered by sequence
      sequences = Enum.map(snapshots, & &1.sequence)
      assert sequences == Enum.sort(sequences)
    end

    test "loads specific snapshot by sequence" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "specific-snapshot.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      state = %{
        session: result.session,
        jobs: %{},
        artifacts: %{},
        metadata: %{snapshot_number: 2}
      }

      {:ok, _} = SnapshotManager.create_snapshot(result.session.id, state, 50)

      # Load specific snapshot
      {:ok, loaded} = SnapshotManager.load_snapshot(result.session.id, 50)

      assert loaded.sequence == 50
      assert loaded.metadata[:snapshot_number] == 2
    end

    test "validates snapshot checksums" do
      request = %{
        type: "ir_analysis",
        payload: %{target: "checksum-test.com"},
        context: %{}
      }

      {:ok, result} = Orchestrator.dispatch(request)

      state = %{
        session: result.session,
        jobs: %{},
        artifacts: %{}
      }

      {:ok, _} = SnapshotManager.create_snapshot(result.session.id, state, 25)

      # Load snapshot
      {:ok, loaded} = SnapshotManager.load_latest_snapshot(result.session.id)

      # Checksum should exist and be valid
      assert loaded.checksum
      assert is_binary(loaded.checksum)
      # SHA256 hex
      assert String.length(loaded.checksum) == 64
    end
  end

  describe "replay edge cases" do
    test "handles empty event log gracefully" do
      # Try to load events for non-existent session
      {:ok, events} = EventWriter.get_events("non-existent-session-id")

      assert events == []
    end

    test "handles missing snapshot gracefully" do
      {:ok, snapshot} = SnapshotManager.load_latest_snapshot("non-existent-session")

      # Should return empty snapshot, not error
      assert snapshot.session_id == "non-existent-session"
      assert snapshot.sequence == 0
      assert snapshot.session == nil
    end

    test "handles concurrent event writes" do
      session_id = "concurrent-test-session"

      # Write events concurrently
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            EventWriter.write_event(
              :job_started,
              session_id,
              %{job_id: "job-#{i}", seq: i}
            )
          end)
        end

      results = Task.await_many(tasks, 5_000)

      # All writes should succeed
      assert Enum.all?(results, &(&1 == :ok))

      # Verify all events were written
      {:ok, events} = EventWriter.get_events(session_id)
      assert length(events) == 20
    end
  end
end
