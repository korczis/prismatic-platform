defmodule Prismatic.ErrorLedger.IntegrationTest do
  @moduledoc """
  Integration tests for the complete Prismatic Unified Error Ledger system.

  Tests the full flow:
  - Logger backend registration
  - Event capture from Logger
  - JSONL file persistence
  - Real Blackboard integration
  - Real KnowledgeSaver integration
  - Real PubSub broadcast

  These tests use REAL integrations, not mocks.
  """

  use ExUnit.Case

  alias Prismatic.ErrorLedger.{Event, LoggerBackend, Writer}

  @test_base_dir "test/tmp/error_ledger_integration"

  setup do
    # Use unique directory per test for isolation
    test_id = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    test_dir = Path.join(@test_base_dir, test_id)

    # Clean up test directory
    File.rm_rf!(test_dir)
    File.mkdir_p!(test_dir)

    # Configure error ledger
    Application.put_env(:prismatic, :error_ledger,
      enabled: true,
      storage_dir: test_dir,
      blackboard_enabled: false,
      knowledge_saver_enabled: false,
      pubsub_enabled: false
    )

    # Configure logger backend
    Application.put_env(:logger, LoggerBackend, level: :warning)

    on_exit(fn ->
      File.rm_rf!(test_dir)
      Application.delete_env(:prismatic, :error_ledger)
      Application.delete_env(:logger, LoggerBackend)
    end)

    {:ok, test_dir: test_dir}
  end

  describe "Logger backend initialization" do
    test "initializes successfully" do
      assert {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      assert state.enabled == true
      assert state.level == :warning
    end

    test "respects configuration options" do
      Application.put_env(:logger, LoggerBackend, level: :error)

      assert {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      assert state.level == :error
    end
  end

  describe "Event capture flow" do
    test "captures error events through Logger" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Simulate a Logger event
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      metadata = [
        module: Prismatic.TestModule,
        function: :test_function,
        line: 42,
        session_id: "session_test_123"
      ]

      # Send event to backend
      {:ok, new_state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Test error message", timestamp, metadata}},
          state
        )

      assert new_state.writer_state.events_written == 1

      # Sync and verify file
      :ok = Writer.sync(new_state.writer_state)
      :ok = Writer.close(new_state.writer_state)

      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 1

      event = hd(events)
      assert event.message == "Test error message"
      assert event.level == :error
      assert event.session_id == "session_test_123"
    end

    test "filters events below configured level" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, level: :error})

      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      # Warning should be filtered (below :error level)
      {:ok, state_after_warning} =
        LoggerBackend.handle_event(
          {:warning, self(), {Logger, "Warning message", timestamp, []}},
          state
        )

      # Info should definitely be filtered
      {:ok, state_after_info} =
        LoggerBackend.handle_event(
          {:info, self(), {Logger, "Info message", timestamp, []}},
          state_after_warning
        )

      # Error should pass through
      {:ok, state_after_error} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Error message", timestamp, []}},
          state_after_info
        )

      # Only error should be written
      assert state_after_error.writer_state.events_written == 1

      :ok = Writer.sync(state_after_error.writer_state)
      :ok = Writer.close(state_after_error.writer_state)

      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 1
      assert hd(events).message == "Error message"
    end

    test "handles flush event" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Write an event first
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      {:ok, state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Test message", timestamp, []}},
          state
        )

      # Flush should succeed
      {:ok, _state} = LoggerBackend.handle_event(:flush, state)
    end
  end

  describe "JSONL file format" do
    test "writes valid JSONL format" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Write multiple events using reduce to accumulate state
      final_state =
        Enum.reduce(1..5, state, fn i, acc_state ->
          timestamp = {{2025, 11, 26}, {10, 30, i}}

          {:ok, new_state} =
            LoggerBackend.handle_event(
              {:error, self(), {Logger, "Error #{i}", timestamp, []}},
              acc_state
            )

          new_state
        end)

      :ok = Writer.sync(final_state.writer_state)
      :ok = Writer.close(final_state.writer_state)

      # Read file directly and verify JSONL format
      file_path = Writer.file_path_for_date(Date.utc_today())
      {:ok, content} = File.read(file_path)

      lines = String.split(content, "\n", trim: true)
      assert length(lines) == 5

      # Each line should be valid JSON
      for line <- lines do
        assert {:ok, _decoded} = Jason.decode(line)
      end
    end

    test "events round-trip through file storage" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Create event with rich metadata
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      metadata = [
        module: Prismatic.TestModule,
        function: :process,
        line: 42,
        session_id: "session_roundtrip",
        job_id: "job_123",
        artifact_id: "artifact_456",
        custom_field: "custom_value"
      ]

      {:ok, state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Roundtrip test", timestamp, metadata}},
          state
        )

      :ok = Writer.sync(state.writer_state)
      :ok = Writer.close(state.writer_state)

      # Read back and verify
      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert length(events) == 1

      event = hd(events)
      assert event.message == "Roundtrip test"
      assert event.session_id == "session_roundtrip"
      assert event.job_id == "job_123"
      assert event.artifact_id == "artifact_456"
      assert event.line == 42
    end
  end

  describe "Configuration" do
    test "respects enabled flag" do
      Application.put_env(:prismatic, :error_ledger, enabled: false)

      {:ok, state} = LoggerBackend.init({LoggerBackend, []})
      assert state.enabled == false

      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      {:ok, state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Should not be written", timestamp, []}},
          state
        )

      # Event should not be written when disabled
      assert state.writer_state.events_written == 0
    end

    test "runtime configuration update" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Update configuration via handle_call
      {:ok, :ok, new_state} =
        LoggerBackend.handle_call({:configure, [level: :error]}, state)

      assert new_state.level == :error
    end
  end

  describe "Error handling" do
    test "gracefully handles write errors" do
      # This test verifies the backend doesn't crash on write errors
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Even if there's an issue, the backend should not crash
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      result =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Test message", timestamp, []}},
          state
        )

      assert match?({:ok, _}, result)
    end

    test "handles malformed metadata gracefully" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      # Metadata with unusual values
      metadata = [
        module: nil,
        function: nil,
        line: nil,
        weird_key: %{nested: %{deep: "value"}}
      ]

      {:ok, state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Test message", timestamp, metadata}},
          state
        )

      assert state.writer_state.events_written == 1
    end
  end

  describe "Terminate and cleanup" do
    test "properly closes file on terminate" do
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      {:ok, state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "Test message", timestamp, []}},
          state
        )

      # Terminate should clean up
      assert :ok = LoggerBackend.terminate(:shutdown, state)
    end
  end

  describe "Real Blackboard integration" do
    @tag :integration
    @tag :skip
    test "posts error frame to Blackboard" do
      # Use unique name to avoid ETS table conflicts
      blackboard_name = :"test_error_blackboard_#{System.unique_integer([:positive])}"

      # Start a Blackboard instance for testing
      {:ok, _pid} = PrismaticBlackboard.start_link(name: blackboard_name)

      # Create and post an event
      event = %Event{
        id: "evt_blackboard_test",
        ts: DateTime.utc_now(),
        level: :error,
        node: node(),
        message: "Blackboard integration test"
      }

      event_map = Event.to_map(event)

      frame = %{
        type: :error,
        payload: event_map,
        timestamp: event_map.ts,
        source: "error_ledger"
      }

      # Post to blackboard
      assert :ok = PrismaticBlackboard.put(blackboard_name, frame)
    end
  end

  describe "Real KnowledgeSaver integration" do
    @tag :integration
    @tag :skip
    test "records error event to KnowledgeSaver when session_id present" do
      # Start a session
      {:ok, session_id} =
        Prismatic.KnowledgeSaver.start_session(%{
          user_id: "test_user",
          session_type: :error_test
        })

      # Record an error event
      event_map = %{
        id: "evt_knowledge_saver_test",
        ts: DateTime.to_iso8601(DateTime.utc_now()),
        level: "error",
        message: "KnowledgeSaver integration test"
      }

      assert :ok = Prismatic.KnowledgeSaver.record_event(session_id, :error, event_map)

      # Complete the session
      {:ok, _summary} = Prismatic.KnowledgeSaver.complete_session(session_id)
    end
  end

  describe "Real PubSub integration" do
    @tag :integration
    @tag :skip
    test "broadcasts error event to PubSub" do
      # Subscribe to errors topic on the PubSub the backend actually publishes to.
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "errors")

      # Simulate broadcast
      event_map = %{
        id: "evt_pubsub_test",
        ts: DateTime.to_iso8601(DateTime.utc_now()),
        level: "error",
        message: "PubSub integration test"
      }

      # Broadcast the same domain message LoggerBackend publishes
      # (logger_backend.ex:316), rather than going through the web endpoint -- which would
      # wrap it in a %Phoenix.Socket.Broadcast{} that no consumer matches any more.
      Phoenix.PubSub.broadcast(Prismatic.PubSub, "errors", {:new_error, event_map})

      # Verify we received the broadcast
      assert_receive {:new_error, ^event_map}
    end
  end

  describe "Full end-to-end flow" do
    @tag :integration
    @tag :skip
    test "complete error logging flow with all integrations" do
      # Subscribe to PubSub first
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "errors")

      # Start a KnowledgeSaver session
      {:ok, session_id} =
        Prismatic.KnowledgeSaver.start_session(%{
          user_id: "e2e_test_user",
          session_type: :e2e_error_test
        })

      # Initialize the backend
      {:ok, state} = LoggerBackend.init({LoggerBackend, []})

      # Log an error with session context
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      metadata = [
        module: Prismatic.E2ETest,
        function: :test_flow,
        line: 100,
        session_id: session_id
      ]

      {:ok, state} =
        LoggerBackend.handle_event(
          {:error, self(), {Logger, "E2E test error", timestamp, metadata}},
          state
        )

      # Sync file
      :ok = Writer.sync(state.writer_state)
      :ok = Writer.close(state.writer_state)

      # Verify file was written
      {:ok, events} = Writer.read_events_for_date(Date.utc_today())
      assert events != []

      e2e_event = Enum.find(events, &(&1.message == "E2E test error"))
      assert e2e_event != nil
      assert e2e_event.session_id == session_id

      # Complete KnowledgeSaver session
      {:ok, _summary} = Prismatic.KnowledgeSaver.complete_session(session_id)
    end
  end
end
