defmodule Prismatic.ErrorLedger.EventTest do
  @moduledoc """
  Comprehensive tests for Prismatic.ErrorLedger.Event.

  Tests cover:
  - Event creation from Logger data
  - JSONL serialization and deserialization
  - Metadata extraction and formatting
  - Edge cases and error handling
  """

  use ExUnit.Case, async: true

  alias Prismatic.ErrorLedger.Event

  describe "new/4" do
    test "creates event from basic Logger data" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}
      metadata = [module: MyApp.Worker, function: :process, line: 42]

      event = Event.new(:error, "Connection failed", timestamp, metadata)

      assert event.level == :error
      assert event.message == "Connection failed"
      assert event.component == "MyApp.Worker"
      assert event.line == 42
      assert event.ts.year == 2025
      assert event.ts.month == 11
      assert event.ts.day == 26
      assert String.starts_with?(event.id, "evt_")
    end

    test "normalizes :warn level to :warning" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}
      event = Event.new(:warn, "Warning message", timestamp, [])

      assert event.level == :warning
    end

    test "extracts session metadata" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      metadata = [
        session_id: "session_abc123",
        job_id: "job_456",
        artifact_id: "artifact_789"
      ]

      event = Event.new(:error, "Error", timestamp, metadata)

      assert event.session_id == "session_abc123"
      assert event.job_id == "job_456"
      assert event.artifact_id == "artifact_789"
    end

    test "extracts stacktrace from crash_reason" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}
      stacktrace = [{MyApp.Worker, :process, 2, [file: ~c"worker.ex", line: 42]}]

      metadata = [
        crash_reason: {%RuntimeError{message: "boom"}, stacktrace}
      ]

      event = Event.new(:error, "Process crashed", timestamp, metadata)

      assert event.stacktrace != nil
      assert String.contains?(event.stacktrace, "MyApp.Worker")
    end

    test "formats charlist messages" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}
      event = Event.new(:error, ~c"Charlist message", timestamp, [])

      assert event.message == "Charlist message"
    end

    test "handles missing metadata gracefully" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}
      event = Event.new(:error, "Error", timestamp, [])

      assert event.component == nil
      assert event.session_id == nil
      assert event.metadata == nil
    end

    test "includes node information" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}
      event = Event.new(:error, "Error", timestamp, [])

      assert event.node == node()
    end

    test "filters out system metadata from custom metadata" do
      timestamp = {{2025, 11, 26}, {10, 30, 0}}

      metadata = [
        module: MyApp.Worker,
        function: :process,
        line: 42,
        gl: self(),
        domain: [:otp],
        custom_field: "custom_value",
        request_id: "req_123"
      ]

      event = Event.new(:error, "Error", timestamp, metadata)

      # System fields should be filtered out from metadata
      assert event.metadata != nil
      assert event.metadata[:custom_field] == "custom_value"
      assert event.metadata[:request_id] == "req_123"
      refute Map.has_key?(event.metadata, :gl)
      refute Map.has_key?(event.metadata, :domain)
    end
  end

  describe "to_map/1" do
    test "converts event to map with ISO8601 timestamp" do
      event = %Event{
        id: "evt_test123",
        ts: ~U[2025-11-26 10:30:00Z],
        level: :error,
        node: :test@localhost,
        message: "Test error"
      }

      map = Event.to_map(event)

      assert map.id == "evt_test123"
      assert map.ts == "2025-11-26T10:30:00Z"
      assert map.level == "error"
      assert map.node == "test@localhost"
      assert map.message == "Test error"
    end

    test "excludes nil values from map" do
      event = %Event{
        id: "evt_test123",
        ts: ~U[2025-11-26 10:30:00Z],
        level: :error,
        node: :test@localhost,
        message: "Test error",
        session_id: nil,
        metadata: nil
      }

      map = Event.to_map(event)

      refute Map.has_key?(map, :session_id)
      refute Map.has_key?(map, :metadata)
    end

    test "includes all optional fields when present" do
      event = %Event{
        id: "evt_test123",
        ts: ~U[2025-11-26 10:30:00Z],
        level: :error,
        node: :test@localhost,
        component: "MyApp.Worker",
        message: "Test error",
        metadata: %{custom: "value"},
        stacktrace: "stacktrace here",
        session_id: "session_123",
        job_id: "job_456",
        artifact_id: "artifact_789",
        file: "worker.ex",
        line: 42,
        function: "process/2",
        pid: "#PID<0.123.0>"
      }

      map = Event.to_map(event)

      assert map.component == "MyApp.Worker"
      assert map.metadata == %{custom: "value"}
      assert map.stacktrace == "stacktrace here"
      assert map.session_id == "session_123"
      assert map.job_id == "job_456"
      assert map.artifact_id == "artifact_789"
      assert map.file == "worker.ex"
      assert map.line == 42
      assert map.function == "process/2"
      assert map.pid == "#PID<0.123.0>"
    end
  end

  describe "to_jsonl/1" do
    test "serializes event to JSON line with newline" do
      event = %Event{
        id: "evt_test123",
        ts: ~U[2025-11-26 10:30:00Z],
        level: :error,
        node: :test@localhost,
        message: "Test error"
      }

      assert {:ok, json_line} = Event.to_jsonl(event)
      assert String.ends_with?(json_line, "\n")
      assert String.contains?(json_line, "evt_test123")
      assert String.contains?(json_line, "2025-11-26T10:30:00Z")
    end

    test "produces valid JSON" do
      event = %Event{
        id: "evt_test123",
        ts: ~U[2025-11-26 10:30:00Z],
        level: :error,
        node: :test@localhost,
        message: "Test error",
        metadata: %{key: "value", nested: %{a: 1}}
      }

      {:ok, json_line} = Event.to_jsonl(event)
      {:ok, decoded} = Jason.decode(String.trim(json_line))

      assert decoded["id"] == "evt_test123"
      assert decoded["metadata"]["key"] == "value"
      assert decoded["metadata"]["nested"]["a"] == 1
    end
  end

  describe "from_jsonl/1" do
    test "parses valid JSON line back to event" do
      json_line =
        ~s({"id":"evt_test123","ts":"2025-11-26T10:30:00Z","level":"error","node":"test@localhost","message":"Test error"})

      assert {:ok, event} = Event.from_jsonl(json_line)
      assert event.id == "evt_test123"
      assert event.ts == ~U[2025-11-26 10:30:00Z]
      assert event.level == :error
      assert event.node == :test@localhost
      assert event.message == "Test error"
    end

    test "handles JSON with trailing newline" do
      json_line =
        ~s({"id":"evt_test123","ts":"2025-11-26T10:30:00Z","level":"error","node":"test@localhost","message":"Test error"}\n)

      assert {:ok, event} = Event.from_jsonl(json_line)
      assert event.id == "evt_test123"
    end

    test "returns error for invalid JSON" do
      json_line = "not valid json"

      assert {:error, {:json_decode_failed, _}} = Event.from_jsonl(json_line)
    end

    test "returns error for missing required fields" do
      json_line = ~s({"id":"evt_test123","message":"Test"})

      assert {:error, _} = Event.from_jsonl(json_line)
    end
  end

  describe "roundtrip serialization" do
    test "event survives JSONL roundtrip" do
      original = %Event{
        id: "evt_roundtrip",
        ts: ~U[2025-11-26 10:30:00Z],
        level: :error,
        node: :test@localhost,
        component: "MyApp.Worker",
        message: "Roundtrip test",
        metadata: %{key: "value"},
        session_id: "session_123"
      }

      {:ok, json_line} = Event.to_jsonl(original)
      {:ok, restored} = Event.from_jsonl(json_line)

      assert restored.id == original.id
      assert restored.ts == original.ts
      assert restored.level == original.level
      assert restored.message == original.message
      assert restored.component == original.component
      assert restored.session_id == original.session_id
    end

    test "multiple events can be stored and restored from JSONL format" do
      events =
        for i <- 1..10 do
          %Event{
            id: "evt_#{i}",
            ts: ~U[2025-11-26 10:30:00Z],
            level: :error,
            node: :test@localhost,
            message: "Event #{i}"
          }
        end

      # Serialize all events
      {:ok, jsonl_content} =
        events
        |> Enum.map(&Event.to_jsonl/1)
        |> Enum.reduce_while({:ok, ""}, fn
          {:ok, line}, {:ok, acc} -> {:cont, {:ok, acc <> line}}
          error, _ -> {:halt, error}
        end)

      # Deserialize all events
      restored =
        jsonl_content
        |> String.split("\n", trim: true)
        |> Enum.map(&Event.from_jsonl/1)
        |> Enum.map(fn {:ok, event} -> event end)

      assert length(restored) == 10

      Enum.each(Enum.zip(events, restored), fn {original, restored} ->
        assert restored.id == original.id
        assert restored.message == original.message
      end)
    end
  end
end
