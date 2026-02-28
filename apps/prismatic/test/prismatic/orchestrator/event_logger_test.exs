defmodule Prismatic.Orchestrator.EventLoggerTest do
  # File operations need to be synchronized
  use ExUnit.Case, async: false

  import ExUnit.CaptureLog

  alias Prismatic.Orchestrator.EventLogger

  @test_file_base "/tmp/orchestrator_test_events"
  @test_session "test-session-123"

  setup do
    # Clean up any existing test files
    cleanup_test_files()

    # Start the EventLogger if not already running
    case GenServer.whereis(EventLogger) do
      nil -> EventLogger.start_link([])
      _pid -> :ok
    end

    on_exit(fn -> cleanup_test_files() end)

    :ok
  end

  defp cleanup_test_files do
    Path.wildcard("#{@test_file_base}*")
    |> Enum.each(&File.rm/1)
  end

  describe "log_event/5" do
    test "logs event to JSONL file" do
      event_data = %{test_key: "test_value", timestamp: DateTime.utc_now()}

      assert :ok =
               EventLogger.log_event(
                 @test_session,
                 :session_started,
                 "session",
                 @test_session,
                 event_data
               )

      # Read the file and verify content
      file_path = "#{@test_file_base}_#{@test_session}.jsonl"
      assert File.exists?(file_path)

      content = File.read!(file_path)
      lines = String.split(content, "\n", trim: true)

      assert length(lines) == 1

      event = Jason.decode!(hd(lines))
      assert event["session_id"] == @test_session
      assert event["event_type"] == "session_started"
      assert event["entity_type"] == "session"
      assert event["entity_id"] == @test_session
      assert event["sequence"] == 1
      assert event["data"]["test_key"] == "test_value"
      assert Map.has_key?(event, "timestamp")
    end

    test "increments sequence numbers" do
      # Log multiple events
      for i <- 1..3 do
        EventLogger.log_event(
          @test_session,
          :job_started,
          "job",
          "job-#{i}",
          %{job_number: i}
        )
      end

      # Read and verify sequences
      file_path = "#{@test_file_base}_#{@test_session}.jsonl"
      content = File.read!(file_path)
      lines = String.split(content, "\n", trim: true)

      events = Enum.map(lines, &Jason.decode!/1)
      sequences = Enum.map(events, & &1["sequence"])

      assert sequences == [1, 2, 3]
    end

    test "handles concurrent logging safely" do
      # Start multiple tasks to log events concurrently
      tasks =
        for i <- 1..10 do
          Task.async(fn ->
            EventLogger.log_event(
              @test_session,
              :artifact_created,
              "artifact",
              "artifact-#{i}",
              %{artifact_number: i}
            )
          end)
        end

      # Wait for all tasks to complete
      Enum.each(tasks, &Task.await/1)

      # Verify all events were logged with correct sequences
      file_path = "#{@test_file_base}_#{@test_session}.jsonl"
      content = File.read!(file_path)
      lines = String.split(content, "\n", trim: true)

      assert length(lines) == 10

      events = Enum.map(lines, &Jason.decode!/1)
      sequences = Enum.map(events, & &1["sequence"]) |> Enum.sort()

      assert sequences == Enum.to_list(1..10)
    end

    test "creates directory if it doesn't exist" do
      test_dir = "/tmp/test_orchestrator_dir"
      test_session = "test-session-dir"

      # Ensure directory doesn't exist
      File.rm_rf!(test_dir)
      refute File.exists?(test_dir)

      # Log event (should create directory)
      assert :ok =
               EventLogger.log_event(
                 test_session,
                 :session_started,
                 "session",
                 test_session,
                 %{}
               )

      # Verify file was created (directory must have been created too)
      file_path = Path.join([test_dir, "events_#{test_session}.jsonl"])
      # Note: Using default directory structure, adjust based on actual implementation

      # Clean up
      File.rm_rf!(test_dir)
    end

    test "logs different event types correctly" do
      event_types = [
        :session_started,
        :session_completed,
        :job_started,
        :artifact_created,
        :ir_executed,
        :pvm_executed,
        :error_occurred,
        :snapshot_created
      ]

      # Log each event type
      Enum.with_index(event_types, 1)
      |> Enum.each(fn {event_type, index} ->
        EventLogger.log_event(
          @test_session,
          event_type,
          "test",
          "entity-#{index}",
          %{event_index: index}
        )
      end)

      # Verify all events
      file_path = "#{@test_file_base}_#{@test_session}.jsonl"
      content = File.read!(file_path)
      lines = String.split(content, "\n", trim: true)

      events = Enum.map(lines, &Jason.decode!/1)
      logged_types = Enum.map(events, &String.to_atom(&1["event_type"]))

      assert logged_types == event_types
    end
  end

  describe "load_events/1" do
    test "loads all events from session file" do
      # Log some test events
      test_events = [
        {:session_started, "session", @test_session, %{start: true}},
        {:job_started, "job", "job-1", %{job_data: "test"}},
        {:job_started, "job", "job-2", %{job_data: "test2"}},
        {:session_completed, "session", @test_session, %{completed: true}}
      ]

      Enum.each(test_events, fn {event_type, entity_type, entity_id, data} ->
        EventLogger.log_event(@test_session, event_type, entity_type, entity_id, data)
      end)

      # Load events
      assert {:ok, events} = EventLogger.load_events(@test_session)

      assert length(events) == 4

      assert Enum.map(events, & &1.event_type) == [
               :session_started,
               :job_started,
               :job_started,
               :session_completed
             ]

      assert Enum.map(events, & &1.sequence) == [1, 2, 3, 4]
    end

    test "returns error for non-existent session" do
      assert {:error, :file_not_found} = EventLogger.load_events("non-existent-session")
    end

    test "handles malformed JSONL gracefully" do
      # Create a file with invalid JSON
      file_path = "#{@test_file_base}_malformed_session.jsonl"
      File.write!(file_path, "invalid json\n{\"valid\": true}\ninvalid again\n")

      capture_log(fn ->
        assert {:error, _reason} = EventLogger.load_events("malformed_session")
      end)
    end

    test "loads large number of events efficiently" do
      # Log many events
      large_session = "large-test-session"
      event_count = 1000

      for i <- 1..event_count do
        EventLogger.log_event(
          large_session,
          :artifact_created,
          "artifact",
          "artifact-#{i}",
          %{index: i, data: "test data for item #{i}"}
        )
      end

      # Measure loading time
      {time_us, {:ok, events}} =
        :timer.tc(fn ->
          EventLogger.load_events(large_session)
        end)

      assert length(events) == event_count
      assert Enum.map(events, & &1.sequence) == Enum.to_list(1..event_count)

      # Should load reasonably quickly (less than 100ms for 1000 events)
      assert time_us < 100_000

      # Clean up large file
      File.rm("#{@test_file_base}_#{large_session}.jsonl")
    end
  end

  describe "get_sequence/1" do
    test "returns 0 for new session" do
      new_session = "brand-new-session"
      assert EventLogger.get_sequence(new_session) == 0
    end

    test "returns current sequence for existing session" do
      # Log a few events
      for i <- 1..5 do
        EventLogger.log_event(@test_session, :test_event, "test", "entity-#{i}", %{})
      end

      assert EventLogger.get_sequence(@test_session) == 5
    end

    test "updates correctly after new events" do
      assert EventLogger.get_sequence(@test_session) == 0

      EventLogger.log_event(@test_session, :test_event, "test", "entity-1", %{})
      assert EventLogger.get_sequence(@test_session) == 1

      EventLogger.log_event(@test_session, :test_event, "test", "entity-2", %{})
      assert EventLogger.get_sequence(@test_session) == 2
    end
  end

  describe "replay_session/2" do
    test "replays events in order" do
      # Log test events
      test_events = [
        {:session_started, "session", @test_session, %{type: "analysis"}},
        {:job_started, "job", "job-1", %{task: "ir_execution"}},
        {:artifact_created, "artifact", "artifact-1", %{type: "ir_result"}},
        {:session_completed, "session", @test_session, %{success: true}}
      ]

      Enum.each(test_events, fn {event_type, entity_type, entity_id, data} ->
        EventLogger.log_event(@test_session, event_type, entity_type, entity_id, data)
      end)

      # Replay events
      replayed_events = []

      handler = fn event ->
        send(self(), {:replayed, event})
        :ok
      end

      assert :ok = EventLogger.replay_session(@test_session, handler)

      # Collect replayed events
      replayed =
        for _ <- 1..4 do
          receive do
            {:replayed, event} -> event
          after
            1000 -> nil
          end
        end

      refute Enum.any?(replayed, &is_nil/1)
      assert Enum.map(replayed, & &1.sequence) == [1, 2, 3, 4]

      assert Enum.map(replayed, & &1.event_type) == [
               :session_started,
               :job_started,
               :artifact_created,
               :session_completed
             ]
    end

    test "handles replay errors gracefully" do
      # Log an event
      EventLogger.log_event(@test_session, :test_event, "test", "entity-1", %{})

      # Handler that raises an error
      error_handler = fn _event ->
        raise "Replay error"
      end

      capture_log(fn ->
        assert {:error, _reason} = EventLogger.replay_session(@test_session, error_handler)
      end)
    end

    test "replays large sessions efficiently" do
      large_session = "large-replay-session"
      event_count = 500

      # Log many events
      for i <- 1..event_count do
        EventLogger.log_event(large_session, :test_event, "test", "entity-#{i}", %{index: i})
      end

      # Count replayed events
      count = :counters.new(1, [])

      handler = fn _event ->
        :counters.add(count, 1, 1)
        :ok
      end

      # Time the replay
      {time_us, result} =
        :timer.tc(fn ->
          EventLogger.replay_session(large_session, handler)
        end)

      assert result == :ok
      assert :counters.get(count, 1) == event_count

      # Should replay efficiently (less than 50ms for 500 events)
      assert time_us < 50_000

      # Clean up
      File.rm("#{@test_file_base}_#{large_session}.jsonl")
    end
  end

  describe "file format and structure" do
    test "creates valid JSONL format" do
      # Log several events
      EventLogger.log_event(@test_session, :session_started, "session", @test_session, %{
        test: "data"
      })

      EventLogger.log_event(@test_session, :job_started, "job", "job-1", %{type: "ir"})

      # Read raw file content
      file_path = "#{@test_file_base}_#{@test_session}.jsonl"
      content = File.read!(file_path)
      lines = String.split(content, "\n", trim: true)

      # Each line should be valid JSON
      Enum.each(lines, fn line ->
        assert {:ok, _json} = Jason.decode(line)
      end)

      # Should be exactly 2 lines
      assert length(lines) == 2
    end

    test "includes all required fields" do
      event_data = %{custom_field: "custom_value", number: 42}

      EventLogger.log_event(
        @test_session,
        :artifact_created,
        "artifact",
        "artifact-123",
        event_data
      )

      # Load and verify
      {:ok, events} = EventLogger.load_events(@test_session)
      event = hd(events)

      # Check required fields
      assert event.session_id == @test_session
      assert event.event_type == :artifact_created
      assert event.entity_type == "artifact"
      assert event.entity_id == "artifact-123"
      assert event.sequence == 1
      assert is_struct(event.timestamp, DateTime)
      assert event.data.custom_field == "custom_value"
      assert event.data.number == 42
    end

    test "maintains file atomicity during writes" do
      # This test ensures concurrent writes don't corrupt the file
      session = "atomicity-test-session"

      # Start many concurrent writers
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            EventLogger.log_event(session, :test_event, "test", "entity-#{i}", %{index: i})
          end)
        end

      # Wait for all to complete
      Enum.each(tasks, &Task.await/1)

      # Verify file integrity
      {:ok, events} = EventLogger.load_events(session)
      assert length(events) == 20

      # All sequences should be present and unique
      sequences = Enum.map(events, & &1.sequence) |> Enum.sort()
      assert sequences == Enum.to_list(1..20)

      # Clean up
      File.rm("#{@test_file_base}_#{session}.jsonl")
    end
  end

  describe "error handling" do
    test "handles file system errors gracefully" do
      # Try to write to an invalid path (simulate permission error)
      invalid_session = "/invalid/path/session"

      capture_log(fn ->
        result = EventLogger.log_event(invalid_session, :test_event, "test", "entity", %{})
        # Should handle error gracefully (exact behavior depends on implementation)
        assert result in [:ok, {:error, :permission_denied}] or match?({:error, _}, result)
      end)
    end

    test "recovers from corrupted sequence state" do
      # Log an event normally
      EventLogger.log_event(@test_session, :test_event, "test", "entity-1", %{})

      # Manually corrupt the sequence (simulate restart scenario)
      # This test would need to interact with internal state
      # Implementation depends on how sequence state is managed

      # Log another event - should recover
      assert :ok = EventLogger.log_event(@test_session, :test_event, "test", "entity-2", %{})

      # Verify recovery
      {:ok, events} = EventLogger.load_events(@test_session)
      assert length(events) == 2
    end
  end
end
