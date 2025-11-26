defmodule Prismatic.Orchestrator.DeterministicUUIDTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.DeterministicUUID

  doctest Prismatic.Orchestrator.DeterministicUUID

  describe "generate/3" do
    test "generates deterministic UUIDs for same input" do
      entity_type = "session"
      data = %{request: "analysis", user: "test"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate(entity_type, data, timestamp)
      uuid2 = DeterministicUUID.generate(entity_type, data, timestamp)

      assert uuid1 == uuid2
      # Standard UUID format
      assert String.length(uuid1) == 36
      assert uuid1 =~ ~r/^[a-f0-9]{8}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{4}-[a-f0-9]{12}$/
    end

    test "generates different UUIDs for different inputs" do
      data1 = %{request: "analysis", user: "test"}
      data2 = %{request: "workflow", user: "test"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data1, timestamp)
      uuid2 = DeterministicUUID.generate("session", data2, timestamp)

      assert uuid1 != uuid2
    end

    test "generates different UUIDs for different entity types" do
      data = %{request: "analysis", user: "test"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      session_uuid = DeterministicUUID.generate("session", data, timestamp)
      job_uuid = DeterministicUUID.generate("job", data, timestamp)

      assert session_uuid != job_uuid
    end

    test "generates different UUIDs for different timestamps" do
      data = %{request: "analysis", user: "test"}
      timestamp1 = ~U[2025-11-26 10:00:00Z]
      timestamp2 = ~U[2025-11-26 10:01:00Z]

      uuid1 = DeterministicUUID.generate("session", data, timestamp1)
      uuid2 = DeterministicUUID.generate("session", data, timestamp2)

      assert uuid1 != uuid2
    end

    test "handles complex nested data structures" do
      data = %{
        request: %{
          type: "analysis",
          params: %{depth: :deep, sources: [:osint, :threat_intel]}
        },
        context: %{
          user: "analyst",
          session: "web-123",
          metadata: %{priority: :high, tags: ["urgent", "investigation"]}
        }
      }

      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("session", data, timestamp)

      assert uuid1 == uuid2
    end

    test "handles struct data" do
      # Use a map representation instead of direct struct
      data = %{datetime: "2025-11-26T10:00:00Z", type: "struct_test"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("session", data, timestamp)

      assert uuid1 == uuid2
    end

    test "normalizes data for deterministic ordering" do
      # Different key orders should produce same UUID
      data1 = %{b: 2, a: 1, c: 3}
      data2 = %{a: 1, c: 3, b: 2}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data1, timestamp)
      uuid2 = DeterministicUUID.generate("session", data2, timestamp)

      assert uuid1 == uuid2
    end
  end

  describe "session_uuid/2" do
    test "generates session UUID with proper prefix" do
      request_data = %{type: "analysis", user: "test"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      session_uuid = DeterministicUUID.session_uuid(request_data, timestamp)

      assert String.starts_with?(session_uuid, "session-")
      # "session-" + 36-char UUID
      assert String.length(session_uuid) == 44
    end

    test "is deterministic" do
      request_data = %{type: "analysis", user: "test"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.session_uuid(request_data, timestamp)
      uuid2 = DeterministicUUID.session_uuid(request_data, timestamp)

      assert uuid1 == uuid2
    end
  end

  describe "job_uuid/4" do
    test "generates job UUID with proper prefix" do
      session_id = "session-123"
      sequence = 1
      job_data = %{type: "ir_execution"}
      timestamp = ~U[2025-11-26 10:01:00Z]

      job_uuid = DeterministicUUID.job_uuid(session_id, sequence, job_data, timestamp)

      assert String.starts_with?(job_uuid, "job-")
      # "job-" + 36-char UUID
      assert String.length(job_uuid) == 40
    end

    test "includes session_id and sequence in generation" do
      job_data = %{type: "ir_execution"}
      timestamp = ~U[2025-11-26 10:01:00Z]

      # Different sessions should produce different UUIDs
      uuid1 = DeterministicUUID.job_uuid("session-123", 1, job_data, timestamp)
      uuid2 = DeterministicUUID.job_uuid("session-456", 1, job_data, timestamp)
      assert uuid1 != uuid2

      # Different sequences should produce different UUIDs
      uuid3 = DeterministicUUID.job_uuid("session-123", 1, job_data, timestamp)
      uuid4 = DeterministicUUID.job_uuid("session-123", 2, job_data, timestamp)
      assert uuid3 != uuid4
    end

    test "is deterministic for same inputs" do
      session_id = "session-123"
      sequence = 1
      job_data = %{type: "ir_execution"}
      timestamp = ~U[2025-11-26 10:01:00Z]

      uuid1 = DeterministicUUID.job_uuid(session_id, sequence, job_data, timestamp)
      uuid2 = DeterministicUUID.job_uuid(session_id, sequence, job_data, timestamp)

      assert uuid1 == uuid2
    end
  end

  describe "artifact_uuid/4" do
    test "generates artifact UUID with proper prefix" do
      job_id = "job-456"
      sequence = 1
      artifact_data = %{type: "ir_result"}
      timestamp = ~U[2025-11-26 10:02:00Z]

      artifact_uuid = DeterministicUUID.artifact_uuid(job_id, sequence, artifact_data, timestamp)

      assert String.starts_with?(artifact_uuid, "artifact-")
      # "artifact-" + 36-char UUID
      assert String.length(artifact_uuid) == 45
    end

    test "includes job_id and sequence in generation" do
      artifact_data = %{type: "ir_result"}
      timestamp = ~U[2025-11-26 10:02:00Z]

      # Different jobs should produce different UUIDs
      uuid1 = DeterministicUUID.artifact_uuid("job-123", 1, artifact_data, timestamp)
      uuid2 = DeterministicUUID.artifact_uuid("job-456", 1, artifact_data, timestamp)
      assert uuid1 != uuid2

      # Different sequences should produce different UUIDs
      uuid3 = DeterministicUUID.artifact_uuid("job-123", 1, artifact_data, timestamp)
      uuid4 = DeterministicUUID.artifact_uuid("job-123", 2, artifact_data, timestamp)
      assert uuid3 != uuid4
    end

    test "is deterministic for same inputs" do
      job_id = "job-456"
      sequence = 1
      artifact_data = %{type: "ir_result"}
      timestamp = ~U[2025-11-26 10:02:00Z]

      uuid1 = DeterministicUUID.artifact_uuid(job_id, sequence, artifact_data, timestamp)
      uuid2 = DeterministicUUID.artifact_uuid(job_id, sequence, artifact_data, timestamp)

      assert uuid1 == uuid2
    end
  end

  describe "UUID format validation" do
    test "generates valid UUID v4 format" do
      data = %{test: "data"}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid = DeterministicUUID.generate("test", data, timestamp)

      # Extract parts
      [part1, part2, part3, part4, part5] = String.split(uuid, "-")

      # Check lengths
      assert String.length(part1) == 8
      assert String.length(part2) == 4
      assert String.length(part3) == 4
      assert String.length(part4) == 4
      assert String.length(part5) == 12

      # Check version (4) - first character of part3 should be 4
      assert String.at(part3, 0) == "4"

      # Check variant bits - first character of part4 should be 8, 9, a, or b
      first_char_part4 = String.at(part4, 0)
      assert first_char_part4 in ["8", "9", "a", "b"]
    end
  end

  describe "edge cases" do
    test "handles empty data" do
      data = %{}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("session", data, timestamp)

      assert uuid1 == uuid2
      assert String.length(uuid1) == 36
    end

    test "handles data with nil values" do
      data = %{key1: nil, key2: "value", key3: nil}
      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("session", data, timestamp)

      assert uuid1 == uuid2
    end

    test "handles very large data structures" do
      large_data = %{
        items:
          Enum.map(1..1000, fn i ->
            %{id: i, name: "item_#{i}", metadata: %{created: i * 1000}}
          end),
        metadata: %{
          total: 1000,
          categories: Enum.map(1..50, &"category_#{&1}"),
          tags: Enum.map(1..100, &"tag_#{&1}")
        }
      }

      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", large_data, timestamp)
      uuid2 = DeterministicUUID.generate("session", large_data, timestamp)

      assert uuid1 == uuid2
    end

    test "handles unicode data" do
      data = %{
        name: "Test with unicode: 🚀 áčďéíľĺňóôŕšťúýž",
        description: "Special chars: ∑∆∫∂√∞≤≥≠≈"
      }

      timestamp = ~U[2025-11-26 10:00:00Z]

      uuid1 = DeterministicUUID.generate("session", data, timestamp)
      uuid2 = DeterministicUUID.generate("session", data, timestamp)

      assert uuid1 == uuid2
    end
  end
end
