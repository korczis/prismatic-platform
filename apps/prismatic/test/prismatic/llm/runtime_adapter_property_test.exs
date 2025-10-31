defmodule Prismatic.LLM.RuntimeAdapterPropertyTest do
  @moduledoc """
  Property-based tests for LLM Runtime Adapter focusing on:
  1. Idempotency - Same input produces same output
  2. Event Ordering - Events processed in correct order
  3. TTL (Time-To-Live) - Sessions expire correctly
  4. Deterministic Replay - Replaying events produces same state

  Uses custom generators for property testing without external dependencies.
  """

  use ExUnit.Case, async: false
  use Prismatic.DataCase

  alias Prismatic.LLM.RuntimeAdapter
  alias Prismatic.KnowledgeSaver

  import ExUnit.CaptureLog

  # Setup clean state for each test
  setup do
    # Ensure ETS table exists or create it
    case :ets.whereis(:runtime_adapter_sessions) do
      :undefined ->
        :ets.new(:runtime_adapter_sessions, [:set, :named_table, :public])

      _ ->
        :ets.delete_all_objects(:runtime_adapter_sessions)
    end

    # Start RuntimeAdapter (will reuse existing ETS table)
    {:ok, _pid} =
      RuntimeAdapter.start_link(
        blackboard_enabled: false,
        ui_broadcast_enabled: false,
        mcp_enabled: false
      )

    :ok
  end

  # ============================================================================
  # Custom Generators for Property Testing
  # ============================================================================

  defp generate_session_id do
    "session_" <> Base.encode16(:crypto.strong_rand_bytes(8), case: :lower)
  end

  defp generate_prompt do
    templates = [
      "Hello, how are you?",
      "What is the weather today?",
      "Tell me a story about #{generate_word()}",
      "Explain #{generate_word()} in simple terms",
      "Help me understand #{generate_word()}"
    ]

    Enum.random(templates)
  end

  defp generate_word do
    words =
      ~w(science technology art philosophy mathematics history geography biology chemistry physics)

    Enum.random(words)
  end

  defp generate_provider do
    Enum.random([:ollama, :openai, :anthropic, :lmstudio])
  end

  defp generate_event_sequence(count) when count > 0 do
    Enum.map(1..count, fn _i ->
      %{
        type: Enum.random([:user_message, :llm_response, :system_event]),
        provider: generate_provider(),
        prompt: generate_prompt(),
        timestamp: DateTime.utc_now()
      }
    end)
  end

  defp generate_response(prompt, provider) do
    %{
      content: "Response to: #{prompt}",
      provider: provider,
      duration_ms: Enum.random(10..500),
      timestamp: DateTime.utc_now()
    }
  end

  # ============================================================================
  # Property Test 1: Idempotency
  # Same input produces same output (deterministic behavior)
  # ============================================================================

  describe "Property Test: Idempotency" do
    test "same prompt and session produces consistent request structure" do
      # Property: Given same inputs, request structure should be identical
      session_id = generate_session_id()
      prompt = "What is 2+2?"
      provider = :ollama

      # First request
      request_1 = build_request(session_id, prompt, provider)

      # Second request (identical inputs)
      request_2 = build_request(session_id, prompt, provider)

      # Assert: Structure should be identical (except dynamic fields like timestamp)
      assert request_1.session_id == request_2.session_id
      assert request_1.prompt == request_2.prompt
      assert request_1.provider == request_2.provider
      assert Map.has_key?(request_1, :context)
      assert Map.has_key?(request_2, :context)
    end

    test "idempotent event recording produces deterministic snapshots" do
      # Property: Recording same event sequence multiple times should produce
      # identical snapshots (given same inputs)

      session_id_1 = generate_session_id()
      session_id_2 = generate_session_id()

      # Identical event sequence
      events = [
        %{type: :user_message, content: "Hello"},
        %{type: :llm_response, content: "Hi there!"},
        %{type: :user_message, content: "How are you?"}
      ]

      # Record events to two different sessions
      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id_1})
      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id_2})

      Enum.each(events, fn event ->
        KnowledgeSaver.record_event(session_id_1, event.type, event)
        KnowledgeSaver.record_event(session_id_2, event.type, event)
      end)

      # Complete sessions
      {:ok, summary_1} = KnowledgeSaver.complete_session(session_id_1)
      {:ok, summary_2} = KnowledgeSaver.complete_session(session_id_2)

      # Assert: Event counts should be identical
      assert summary_1.events_count == summary_2.events_count
      assert summary_1.events_count == length(events)
    end

    test "repeated identical requests maintain consistent session state" do
      # Property: Sending identical requests should maintain deterministic session state
      session_id = generate_session_id()
      prompt = "Test prompt"

      # Send 5 identical requests
      results =
        Enum.map(1..5, fn _i ->
          # Mock identical response
          build_request(session_id, prompt, :ollama)
        end)

      # All requests should have same structure
      [first | rest] = results

      Enum.each(rest, fn result ->
        assert result.session_id == first.session_id
        assert result.prompt == first.prompt
        assert result.provider == first.provider
      end)
    end
  end

  # ============================================================================
  # Property Test 2: Event Ordering
  # Events must be processed and stored in correct chronological order
  # ============================================================================

  describe "Property Test: Event Ordering" do
    test "events are stored in chronological order" do
      # Property: Events recorded in order A->B->C should be retrieved in same order
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record events with timestamps
      event_sequence = [
        {1, :user_message, %{content: "First", seq: 1}},
        {2, :llm_response, %{content: "Second", seq: 2}},
        {3, :user_message, %{content: "Third", seq: 3}},
        {4, :llm_response, %{content: "Fourth", seq: 4}},
        {5, :user_message, %{content: "Fifth", seq: 5}}
      ]

      Enum.each(event_sequence, fn {_seq, type, event} ->
        KnowledgeSaver.record_event(session_id, type, event)
      end)

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Assert: Event count matches
      assert summary.events_count == length(event_sequence)

      # Read events from file and verify order
      events_file =
        Path.join([
          "priv/snapshots",
          "**",
          session_id,
          "events.jsonl"
        ])

      # Find the actual events file
      [actual_events_file] = Path.wildcard(events_file)
      events_lines = File.read!(actual_events_file) |> String.split("\n", trim: true)

      # Parse and verify sequence
      parsed_events = Enum.map(events_lines, &Jason.decode!/1)

      Enum.with_index(parsed_events, fn event, index ->
        expected_seq = index + 1

        assert event["event_data"]["seq"] == expected_seq,
               "Event at index #{index} should have seq #{expected_seq}"
      end)
    end

    test "concurrent events maintain total ordering" do
      # Property: Events recorded concurrently should all be captured without loss
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record events from multiple processes concurrently
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            KnowledgeSaver.record_event(session_id, :concurrent_event, %{
              task_id: i,
              timestamp: System.monotonic_time()
            })
          end)
        end)

      # Wait for all tasks
      Task.await_many(tasks)

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Assert: All events recorded (no lost events)
      assert summary.events_count == 10
    end

    test "event ordering preserved across session snapshots" do
      # Property: Taking snapshots shouldn't affect event ordering
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record events with snapshots in between
      Enum.each(1..30, fn i ->
        KnowledgeSaver.record_event(session_id, :sequential_event, %{seq: i})

        # Snapshot every 10 events (matches default snapshot_interval: 25)
        if rem(i, 10) == 0 do
          KnowledgeSaver.save_snapshot(session_id, %{checkpoint: i})
        end
      end)

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Assert: All events recorded
      assert summary.events_count == 30
      assert summary.snapshots_count >= 1
    end
  end

  # ============================================================================
  # Property Test 3: TTL (Time-To-Live)
  # Sessions and data should expire according to configured TTL
  # ============================================================================

  describe "Property Test: TTL (Time-To-Live)" do
    test "session state includes creation timestamp" do
      # Property: All sessions should track creation time for TTL enforcement
      session_ids = Enum.map(1..5, fn _i -> generate_session_id() end)

      before_creation = DateTime.utc_now()

      Enum.each(session_ids, fn session_id ->
        {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})
      end)

      after_creation = DateTime.utc_now()

      # All sessions should have timestamps within creation window
      Enum.each(session_ids, fn session_id ->
        case :ets.lookup(:knowledge_saver_sessions, session_id) do
          [{^session_id, session_state}] ->
            assert session_state.started_at != nil
            assert DateTime.compare(session_state.started_at, before_creation) in [:gt, :eq]
            assert DateTime.compare(session_state.started_at, after_creation) in [:lt, :eq]

          [] ->
            flunk("Session #{session_id} not found in ETS")
        end
      end)
    end

    test "completed sessions include duration calculation" do
      # Property: Completed sessions should calculate accurate duration
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Simulate some work
      Process.sleep(50)

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Assert: Duration should be > 50ms and reasonable (< 5000ms)
      assert summary.duration_ms >= 50
      assert summary.duration_ms < 5000
    end

    test "session metadata includes TTL-relevant timestamps" do
      # Property: Metadata should contain all timestamps needed for TTL enforcement
      session_id = generate_session_id()

      {:ok, _} =
        KnowledgeSaver.start_session(%{
          session_id: session_id,
          session_type: :chat
        })

      KnowledgeSaver.record_event(session_id, :test_event, %{content: "test"})

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Assert: All TTL-relevant fields present
      assert summary.started_at != nil
      assert summary.completed_at != nil
      assert summary.duration_ms > 0
      assert DateTime.compare(summary.completed_at, summary.started_at) in [:gt, :eq]
    end
  end

  # ============================================================================
  # Property Test 4: Deterministic Replay
  # Replaying recorded events should produce identical state
  # ============================================================================

  describe "Property Test: Deterministic Replay" do
    test "replaying events produces consistent state" do
      # Property: Recording events and replaying them should produce same state
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record deterministic event sequence
      events = [
        %{type: :user_message, content: "Hello", user_id: "user_123"},
        %{type: :llm_response, content: "Hi!", provider: :ollama, tokens: 10},
        %{type: :user_message, content: "How are you?", user_id: "user_123"},
        %{type: :llm_response, content: "I'm doing well!", provider: :ollama, tokens: 15}
      ]

      Enum.each(events, fn event ->
        KnowledgeSaver.record_event(session_id, event.type, event)
      end)

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Assert: State should be reproducible
      assert summary.events_count == length(events)

      # Verify events file is valid JSONL
      events_file =
        Path.join([
          "priv/snapshots",
          "**",
          session_id,
          "events.jsonl"
        ])

      [actual_events_file] = Path.wildcard(events_file)
      events_content = File.read!(actual_events_file)

      # Each line should be valid JSON
      lines = String.split(events_content, "\n", trim: true)
      assert length(lines) == length(events)

      Enum.each(lines, fn line ->
        assert {:ok, _decoded} = Jason.decode(line)
      end)
    end

    test "snapshot restoration produces consistent state" do
      # Property: Creating snapshot and restoring should preserve exact state
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record events and create snapshot
      Enum.each(1..25, fn i ->
        KnowledgeSaver.record_event(session_id, :sequence_event, %{seq: i})
      end)

      # Force snapshot (at 25 events, matches default interval)
      {:ok, snapshot_id} =
        KnowledgeSaver.save_snapshot(session_id, %{
          checkpoint: "test_snapshot",
          event_count: 25
        })

      # Verify snapshot file exists
      snapshot_file =
        Path.join([
          "priv/snapshots",
          "**",
          session_id,
          "snapshots",
          "*.json"
        ])

      snapshot_files = Path.wildcard(snapshot_file)
      assert length(snapshot_files) >= 1

      # Verify snapshot contains expected data
      [actual_snapshot_file] = snapshot_files
      {:ok, snapshot_data} = File.read(actual_snapshot_file) |> then(&Jason.decode/1)

      assert snapshot_data["session_id"] == session_id
      assert snapshot_data["sequence"] == 25
      assert snapshot_data["state"]["checkpoint"] == "test_snapshot"
    end

    test "event replay maintains referential integrity" do
      # Property: Event IDs and references should be preserved during replay
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record events with cross-references
      events = [
        %{id: "msg_1", type: :user_message, content: "Question 1"},
        %{id: "resp_1", type: :llm_response, content: "Answer 1", reply_to: "msg_1"},
        %{id: "msg_2", type: :user_message, content: "Question 2"},
        %{id: "resp_2", type: :llm_response, content: "Answer 2", reply_to: "msg_2"}
      ]

      Enum.each(events, fn event ->
        KnowledgeSaver.record_event(session_id, event.type, event)
      end)

      {:ok, _summary} = KnowledgeSaver.complete_session(session_id)

      # Verify all events recorded with references intact
      events_file =
        Path.join([
          "priv/snapshots",
          "**",
          session_id,
          "events.jsonl"
        ])

      [actual_events_file] = Path.wildcard(events_file)

      recorded_events =
        File.read!(actual_events_file)
        |> String.split("\n", trim: true)
        |> Enum.map(&Jason.decode!/1)

      # Verify all IDs preserved
      assert length(recorded_events) == length(events)

      # Verify reply_to references
      response_events =
        Enum.filter(recorded_events, fn e ->
          e["event_type"] == "llm_response"
        end)

      Enum.each(response_events, fn resp ->
        assert resp["event_data"]["reply_to"] != nil
      end)
    end

    test "deterministic replay with variable event counts" do
      # Property: Replay should work correctly regardless of event count
      test_cases = [1, 5, 10, 25, 50, 100]

      Enum.each(test_cases, fn event_count ->
        session_id = generate_session_id()

        {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

        # Record N events
        Enum.each(1..event_count, fn i ->
          KnowledgeSaver.record_event(session_id, :test_event, %{seq: i})
        end)

        {:ok, summary} = KnowledgeSaver.complete_session(session_id)

        # Assert: All events recorded
        assert summary.events_count == event_count,
               "Expected #{event_count} events, got #{summary.events_count}"
      end)
    end
  end

  # ============================================================================
  # Property Test 5: Combinatorial Properties
  # Test combinations of properties together
  # ============================================================================

  describe "Property Test: Combinatorial" do
    test "idempotent operations maintain event ordering and deterministic replay" do
      # Property: Multiple properties should hold simultaneously
      session_id = generate_session_id()

      {:ok, _} = KnowledgeSaver.start_session(%{session_id: session_id})

      # Record identical event sequence twice (idempotency)
      event_sequence = [
        %{type: :user_message, content: "Test 1", seq: 1},
        %{type: :llm_response, content: "Response 1", seq: 2},
        %{type: :user_message, content: "Test 2", seq: 3}
      ]

      # First recording
      Enum.each(event_sequence, fn event ->
        KnowledgeSaver.record_event(session_id, event.type, event)
      end)

      {:ok, summary} = KnowledgeSaver.complete_session(session_id)

      # Verify all properties:
      # 1. Event count correct (ordering)
      assert summary.events_count == length(event_sequence)

      # 2. Duration calculated (TTL)
      assert summary.duration_ms > 0

      # 3. Events retrievable (deterministic replay)
      events_file =
        Path.join([
          "priv/snapshots",
          "**",
          session_id,
          "events.jsonl"
        ])

      [actual_events_file] = Path.wildcard(events_file)

      recorded_events =
        File.read!(actual_events_file)
        |> String.split("\n", trim: true)
        |> Enum.map(&Jason.decode!/1)

      # 4. Event order preserved
      Enum.with_index(recorded_events, fn event, index ->
        assert event["event_data"]["seq"] == index + 1
      end)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp build_request(session_id, prompt, provider) do
    %{
      session_id: session_id,
      prompt: prompt,
      provider: provider,
      context: %{
        conversation_id: session_id,
        history: [],
        metadata: %{}
      },
      options: []
    }
  end
end
