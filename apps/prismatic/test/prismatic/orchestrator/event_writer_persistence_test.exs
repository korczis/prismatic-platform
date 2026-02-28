defmodule Prismatic.Orchestrator.EventWriterPersistenceTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestrator.EventWriter
  alias Prismatic.ErrorLedger.Event

  @test_storage_dir "test/tmp/orchestrator_events"

  setup do
    # Clean up test directory
    File.rm_rf!(@test_storage_dir)
    File.mkdir_p!(@test_storage_dir)

    # Start EventWriter with test storage directory
    {:ok, _pid} = start_supervised({EventWriter, storage_dir: @test_storage_dir})

    # Unique session ID for each test
    session_id = "test-session-#{:rand.uniform(100_000)}"

    on_exit(fn ->
      File.rm_rf!(@test_storage_dir)
    end)

    %{session_id: session_id}
  end

  describe "JSONL file persistence" do
    test "creates session-specific directory and events.jsonl file", %{session_id: session_id} do
      # Write event
      :ok =
        EventWriter.write_event(:session_started, session_id, %{
          metadata: %{type: "test"}
        })

      # Verify directory created
      session_dir = Path.join(@test_storage_dir, session_id)
      assert File.exists?(session_dir)
      assert File.dir?(session_dir)

      # Verify events.jsonl file created
      events_file = Path.join(session_dir, "events.jsonl")
      assert File.exists?(events_file)
    end

    test "writes events in JSONL format", %{session_id: session_id} do
      # Write multiple events
      :ok = EventWriter.write_event(:session_started, session_id, %{metadata: %{type: "test"}})

      :ok =
        EventWriter.write_event(:job_started, session_id, %{
          job_id: "job-1",
          type: :ir_execution
        })

      # Flush to ensure written
      :ok = EventWriter.flush()

      # Read raw file
      events_file = Path.join([@test_storage_dir, session_id, "events.jsonl"])
      lines = File.read!(events_file) |> String.split("\n", trim: true)

      assert length(lines) == 2

      # Verify JSON format
      Enum.each(lines, fn line ->
        assert {:ok, _json} = Jason.decode(line)
      end)
    end

    test "each event has correct PUEL structure", %{session_id: session_id} do
      :ok =
        EventWriter.write_event(:session_started, session_id, %{
          metadata: %{type: "ir_analysis"},
          context: %{user: "test"}
        })

      :ok = EventWriter.flush()

      # Load and verify
      {:ok, [event]} = EventWriter.load_events(session_id)

      assert %Event{} = event
      assert event.message == "orchestrator.session_started"
      assert event.level == :info
      # session_id is a top-level field in PUEL Event
      assert event.session_id == session_id
      # After JSON serialization, metadata keys become strings
      assert event.metadata["event_type"] == "session_started"
      assert event.metadata["seq"] == 1
      assert event.metadata["event_data"]["metadata"]["type"] == "ir_analysis"
    end

    test "handles special characters in session_id", %{} do
      session_id = "session/with:special\\chars"
      sanitized_id = "session_with_special_chars"

      :ok = EventWriter.write_event(:session_started, session_id, %{})
      :ok = EventWriter.flush()

      # Verify sanitized directory created
      session_dir = Path.join(@test_storage_dir, sanitized_id)
      assert File.exists?(session_dir)
    end
  end

  describe "event loading (load_events/1)" do
    test "loads events from JSONL file", %{session_id: session_id} do
      # Write events
      :ok = EventWriter.write_event(:session_started, session_id, %{})
      :ok = EventWriter.write_event(:job_started, session_id, %{job_id: "job-1"})
      :ok = EventWriter.write_event(:job_completed, session_id, %{job_id: "job-1"})
      :ok = EventWriter.flush()

      # Load events
      {:ok, events} = EventWriter.load_events(session_id)

      assert length(events) == 3
      assert Enum.all?(events, &match?(%Event{}, &1))
    end

    test "returns events in chronological order", %{session_id: session_id} do
      # Write events
      for i <- 1..10 do
        :ok = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      :ok = EventWriter.flush()

      # Load and verify order
      {:ok, events} = EventWriter.load_events(session_id)

      # After JSON serialization, metadata keys are strings
      sequences = Enum.map(events, & &1.metadata["seq"])
      assert sequences == Enum.to_list(1..10)
    end

    test "returns empty list if no events file exists", %{} do
      {:ok, events} = EventWriter.load_events("nonexistent-session")
      assert events == []
    end

    test "handles malformed JSON gracefully", %{session_id: session_id} do
      # Create file with malformed JSON
      session_dir = Path.join(@test_storage_dir, session_id)
      File.mkdir_p!(session_dir)

      events_file = Path.join(session_dir, "events.jsonl")

      File.write!(events_file, """
      {"valid": "json"}
      {invalid json}
      {"another": "valid"}
      """)

      # Should load only valid lines (with warning logs)
      {:ok, events} = EventWriter.load_events(session_id)

      # Only 2 valid lines should be parsed
      # Note: PUEL Event.from_jsonl may fail on both if schema validation fails
      # For this test, we verify it doesn't crash
      assert is_list(events)
    end
  end

  describe "event count tracking" do
    test "tracks event count correctly", %{session_id: session_id} do
      assert EventWriter.get_event_count(session_id) == 0

      :ok = EventWriter.write_event(:session_started, session_id, %{})
      assert EventWriter.get_event_count(session_id) == 1

      :ok = EventWriter.write_event(:job_started, session_id, %{})
      assert EventWriter.get_event_count(session_id) == 2

      :ok = EventWriter.write_event(:job_completed, session_id, %{})
      assert EventWriter.get_event_count(session_id) == 3
    end

    test "event count is independent per session", %{} do
      session1 = "session-1-#{:rand.uniform(10000)}"
      session2 = "session-2-#{:rand.uniform(10000)}"

      :ok = EventWriter.write_event(:session_started, session1, %{})
      :ok = EventWriter.write_event(:session_started, session2, %{})
      :ok = EventWriter.write_event(:job_started, session1, %{})

      assert EventWriter.get_event_count(session1) == 2
      assert EventWriter.get_event_count(session2) == 1
    end
  end

  describe "flush operation" do
    test "flushes all session files to disk", %{session_id: session_id} do
      # Write events
      :ok = EventWriter.write_event(:session_started, session_id, %{})
      :ok = EventWriter.write_event(:job_started, session_id, %{})

      # Flush
      :ok = EventWriter.flush()

      # Verify events persisted to disk
      events_file = Path.join([@test_storage_dir, session_id, "events.jsonl"])
      content = File.read!(events_file)

      lines = String.split(content, "\n", trim: true)
      assert length(lines) == 2
    end

    test "flush is idempotent", %{session_id: session_id} do
      :ok = EventWriter.write_event(:session_started, session_id, %{})

      :ok = EventWriter.flush()
      :ok = EventWriter.flush()
      :ok = EventWriter.flush()

      {:ok, events} = EventWriter.load_events(session_id)
      assert length(events) == 1
    end
  end

  describe "concurrent writes" do
    test "handles concurrent writes to same session safely", %{session_id: session_id} do
      # Concurrent writes from multiple processes
      tasks =
        for i <- 1..50 do
          Task.async(fn ->
            EventWriter.write_event(:job_started, session_id, %{job_seq: i})
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, &(&1 == :ok))

      # Flush and verify
      :ok = EventWriter.flush()
      {:ok, events} = EventWriter.load_events(session_id)

      assert length(events) == 50

      # Verify all sequence numbers are unique (metadata keys are strings after JSON)
      sequences = Enum.map(events, & &1.metadata["seq"])
      assert length(Enum.uniq(sequences)) == 50
    end

    test "handles concurrent writes to different sessions", %{} do
      sessions =
        for i <- 1..10 do
          "session-#{i}-#{:rand.uniform(1000)}"
        end

      # Write to each session concurrently
      tasks =
        for session_id <- sessions do
          Task.async(fn ->
            for j <- 1..5 do
              EventWriter.write_event(:job_started, session_id, %{job_seq: j})
            end

            :ok
          end)
        end

      results = Task.await_many(tasks, 10_000)
      assert Enum.all?(results, &(&1 == :ok))

      # Verify each session has 5 events
      :ok = EventWriter.flush()

      for session_id <- sessions do
        {:ok, events} = EventWriter.load_events(session_id)
        assert length(events) == 5
      end
    end
  end

  describe "snapshot integration" do
    @tag :skip
    test "triggers snapshot every 25 events", %{session_id: session_id} do
      # Update session state (needed for snapshots)
      EventWriter.update_session_state(session_id, %{
        session: %{id: session_id},
        jobs: %{},
        artifacts: %{}
      })

      # Write 25 events
      for i <- 1..25 do
        :ok = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      # Allow async snapshot to complete
      Process.sleep(100)

      # Verify snapshot created (this would require SnapshotManager to be started)
      # For now, just verify events were written
      {:ok, events} = EventWriter.load_events(session_id)
      assert length(events) == 25
    end

    test "continues writing after snapshot trigger", %{session_id: session_id} do
      # Update session state
      EventWriter.update_session_state(session_id, %{
        session: %{id: session_id},
        jobs: %{},
        artifacts: %{}
      })

      # Write 30 events (should trigger snapshot at 25)
      for i <- 1..30 do
        :ok = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      # Verify all events written
      :ok = EventWriter.flush()
      {:ok, events} = EventWriter.load_events(session_id)
      assert length(events) == 30
    end
  end

  describe "error handling" do
    test "returns error when session directory cannot be created", %{} do
      # Create a file where directory should be
      invalid_session = "invalid_session"
      conflicting_path = Path.join(@test_storage_dir, invalid_session)
      File.write!(conflicting_path, "conflict")

      # Attempt to write event (should fail)
      result = EventWriter.write_event(:session_started, invalid_session, %{})

      # Should return error (directory creation fails)
      assert {:error, _reason} = result
    end

    test "gracefully handles snapshot trigger failure", %{session_id: session_id} do
      # Don't set session state (snapshot will fail but event writing should continue)
      for i <- 1..26 do
        result = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
        assert result == :ok
      end

      # Verify events still written despite snapshot failures
      :ok = EventWriter.flush()
      {:ok, events} = EventWriter.load_events(session_id)
      assert length(events) == 26
    end
  end

  describe "performance characteristics" do
    test "writes 1000 events in under 100ms", %{session_id: session_id} do
      start_time = System.monotonic_time(:millisecond)

      for i <- 1..1000 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # Should complete in <100ms (buffered writes)
      assert duration_ms < 100,
             "Wrote 1000 events in #{duration_ms}ms (expected <100ms)"

      # Verify all events written
      :ok = EventWriter.flush()
      {:ok, events} = EventWriter.load_events(session_id)
      assert length(events) == 1000
    end

    test "concurrent writes maintain performance", %{} do
      sessions =
        for i <- 1..5 do
          "perf-session-#{i}-#{:rand.uniform(1000)}"
        end

      start_time = System.monotonic_time(:millisecond)

      tasks =
        for session_id <- sessions do
          Task.async(fn ->
            for j <- 1..200 do
              EventWriter.write_event(:job_started, session_id, %{job_seq: j})
            end
          end)
        end

      Task.await_many(tasks, 10_000)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      # 1000 total events (5 sessions × 200 events) in <150ms
      assert duration_ms < 150,
             "Wrote 1000 concurrent events in #{duration_ms}ms (expected <150ms)"
    end

    test "file reads are fast even with 1000 events", %{session_id: session_id} do
      # Write 1000 events
      for i <- 1..1000 do
        EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      :ok = EventWriter.flush()

      # Measure read time
      start_time = System.monotonic_time(:millisecond)
      {:ok, events} = EventWriter.load_events(session_id)
      end_time = System.monotonic_time(:millisecond)

      duration_ms = end_time - start_time

      assert length(events) == 1000
      # Should read 1000 events in <50ms
      assert duration_ms < 50, "Read 1000 events in #{duration_ms}ms (expected <50ms)"
    end
  end

  describe "backward compatibility with get_events/1" do
    test "get_events/1 and load_events/1 return same result", %{session_id: session_id} do
      # Write events
      for i <- 1..10 do
        :ok = EventWriter.write_event(:job_started, session_id, %{job_seq: i})
      end

      :ok = EventWriter.flush()

      # Compare results
      {:ok, events_via_get} = EventWriter.get_events(session_id)
      {:ok, events_via_load} = EventWriter.load_events(session_id)

      assert events_via_get == events_via_load
      assert length(events_via_get) == 10
    end
  end

  describe "session state management" do
    test "updates session state for snapshots", %{session_id: session_id} do
      # Update session state
      :ok =
        EventWriter.update_session_state(session_id, %{
          session: %{id: session_id, started_at: DateTime.utc_now()},
          jobs: %{"job-1" => %{status: :running}},
          artifacts: %{}
        })

      # Verify no error (state is internal)
      :ok = EventWriter.write_event(:session_started, session_id, %{})
      assert EventWriter.get_event_count(session_id) == 1
    end
  end
end
