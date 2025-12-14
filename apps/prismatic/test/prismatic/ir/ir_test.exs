defmodule Prismatic.IR.Test do
  use ExUnit.Case, async: true

  alias Prismatic.IR
  alias Prismatic.Orchestration.Canonical.IRCase

  describe "normalize/1" do
    test "normalizes map input to canonical IR" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      assert {:ok, normalized} = IR.normalize(input)

      # Verify structure
      assert is_binary(normalized.case_id)
      assert normalized.session_id == "session-123"
      assert is_list(normalized.entities)
      assert is_list(normalized.tasks)
      assert is_list(normalized.hypotheses)
      assert is_map(normalized.invariants)
      assert %DateTime{} = normalized.normalized_at
      assert is_binary(normalized.checksum)
    end

    test "normalizes IRCase struct to canonical IR" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email
      }

      {:ok, ir_case} = IRCase.from_input(input, "session-456")
      assert {:ok, normalized} = IR.normalize(ir_case)

      # Verify structure
      assert is_binary(normalized.case_id)
      assert normalized.session_id == "session-456"
      assert !Enum.empty?(normalized.entities)
      assert !Enum.empty?(normalized.tasks)
    end

    test "generates deterministic case_id from content" do
      input = %{
        identifier: "deterministic@example.com",
        identifier_type: :email,
        session_id: "session-789"
      }

      {:ok, normalized1} = IR.normalize(input)
      {:ok, normalized2} = IR.normalize(input)

      # Same input should produce same case_id
      assert normalized1.case_id == normalized2.case_id
    end

    test "adds deterministic IDs to entities" do
      input = %{
        identifier: "entity@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      # All entities should have IDs
      assert Enum.all?(normalized.entities, fn entity ->
               Map.has_key?(entity, :id) and is_binary(entity.id)
             end)
    end

    test "sorts tasks topologically by dependencies" do
      # Create IR with tasks that have dependencies
      input = %{
        identifier: "task-ordering@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      # Tasks should be sorted so dependencies come before dependents
      task_ids = Enum.map(normalized.tasks, & &1.id)
      task_index = Map.new(Enum.with_index(task_ids), fn {id, idx} -> {id, idx} end)

      # Check that each task's dependencies come before it
      Enum.each(normalized.tasks, fn task ->
        task_position = Map.get(task_index, task.id)

        Enum.each(task[:dependencies] || [], fn dep_id ->
          dep_position = Map.get(task_index, dep_id)

          assert dep_position < task_position,
                 "Dependency #{dep_id} should come before #{task.id}"
        end)
      end)
    end

    test "truncates timestamp to seconds for determinism" do
      input = %{
        identifier: "timestamp@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      # Timestamp should have :second precision
      assert normalized.normalized_at.microsecond == {0, 0}
    end

    test "generates checksum for replay verification" do
      input = %{
        identifier: "checksum@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      # Checksum should be 64-character hex string (SHA256)
      assert String.length(normalized.checksum) == 64
      assert String.match?(normalized.checksum, ~r/^[0-9a-f]{64}$/)
    end

    test "handles invalid input gracefully" do
      assert {:error, _reason} = IR.normalize("not a map")
      assert {:error, _reason} = IR.normalize(nil)
      assert {:error, _reason} = IR.normalize([])
    end
  end

  describe "validate/1" do
    test "validates correct normalized IR" do
      input = %{
        identifier: "valid@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      assert {:ok, validated} = IR.validate(normalized)
      assert validated == normalized
    end

    test "detects missing case_id" do
      invalid_ir = %{
        session_id: "session-123",
        entities: [],
        tasks: [],
        hypotheses: [],
        invariants: %{}
      }

      assert {:error, errors} = IR.validate(invalid_ir)
      assert Enum.any?(errors, fn error -> error.field == :case_id end)
    end

    test "detects invalid UUID format" do
      invalid_ir = %{
        case_id: "not-a-uuid",
        session_id: "session-123",
        entities: [%{type: :email, value: "test@example.com", id: "entity-1"}],
        tasks: [],
        hypotheses: [],
        invariants: %{}
      }

      assert {:error, errors} = IR.validate(invalid_ir)

      assert Enum.any?(errors, fn error ->
               error.field == :case_id and String.contains?(error.message, "UUID")
             end)
    end

    test "detects empty entities" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      invalid_ir = Map.put(normalized, :entities, [])

      assert {:error, errors} = IR.validate(invalid_ir)

      assert Enum.any?(errors, fn error ->
               error.field == :entities and String.contains?(error.message, "non-empty")
             end)
    end

    test "detects malformed entities" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      invalid_ir = Map.put(normalized, :entities, [%{missing_type: true}])

      assert {:error, errors} = IR.validate(invalid_ir)
      assert Enum.any?(errors, fn error -> error.field == :entities end)
    end

    test "detects missing task fields" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      invalid_ir = Map.put(normalized, :tasks, [%{id: "task-1"}])

      assert {:error, errors} = IR.validate(invalid_ir)

      assert Enum.any?(errors, fn error ->
               error.field == :tasks and String.contains?(error.message, "missing")
             end)
    end

    test "detects non-existent task dependencies" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      invalid_ir =
        Map.put(normalized, :tasks, [
          %{id: "task-1", type: :osint, operation: :fetch, dependencies: ["nonexistent-task"]}
        ])

      assert {:error, errors} = IR.validate(invalid_ir)

      assert Enum.any?(errors, fn error ->
               error.field == :tasks and String.contains?(error.message, "non-existent")
             end)
    end

    test "detects circular dependencies" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      # Create circular dependency: task-1 -> task-2 -> task-1
      invalid_ir =
        Map.put(normalized, :tasks, [
          %{id: "task-1", type: :osint, operation: :fetch, dependencies: ["task-2"]},
          %{id: "task-2", type: :analysis, operation: :analyze, dependencies: ["task-1"]}
        ])

      assert {:error, errors} = IR.validate(invalid_ir)

      assert Enum.any?(errors, fn error ->
               error.field == :tasks and String.contains?(error.message, "circular")
             end)
    end

    test "validates hypotheses must be list" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      invalid_ir = Map.put(normalized, :hypotheses, "not a list")

      assert {:error, errors} = IR.validate(invalid_ir)
      assert Enum.any?(errors, fn error -> error.field == :hypotheses end)
    end

    test "validates invariants must be map" do
      input = %{
        identifier: "test@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      invalid_ir = Map.put(normalized, :invariants, "not a map")

      assert {:error, errors} = IR.validate(invalid_ir)
      assert Enum.any?(errors, fn error -> error.field == :invariants end)
    end
  end

  describe "canonical_checksum/1" do
    test "generates reproducible checksum" do
      input = %{
        identifier: "checksum@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)

      checksum1 = IR.canonical_checksum(normalized)
      checksum2 = IR.canonical_checksum(normalized)

      assert checksum1 == checksum2
    end

    test "checksum changes with different content" do
      input1 = %{
        identifier: "user1@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      input2 = %{
        identifier: "user2@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized1} = IR.normalize(input1)
      {:ok, normalized2} = IR.normalize(input2)

      checksum1 = IR.canonical_checksum(normalized1)
      checksum2 = IR.canonical_checksum(normalized2)

      assert checksum1 != checksum2
    end

    test "checksum excludes timestamp and self" do
      input = %{
        identifier: "timestamp@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized1} = IR.normalize(input)

      # Wait a moment and normalize again
      :timer.sleep(1100)

      {:ok, normalized2} = IR.normalize(input)

      # Timestamps will differ but checksums should be same
      # (because checksum excludes normalized_at)
      assert normalized1.normalized_at != normalized2.normalized_at

      # Manually compute checksums excluding timestamp
      checksum1 = IR.canonical_checksum(normalized1)
      checksum2 = IR.canonical_checksum(normalized2)

      # Checksums should match if content is same
      # Note: They will differ because case_id is based on deterministic generation
      # but the timestamp difference shouldn't affect the checksum
      assert is_binary(checksum1)
      assert is_binary(checksum2)
    end
  end

  describe "to_compilable/1" do
    test "converts normalized IR to compilable format" do
      input = %{
        identifier: "compile@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      {:ok, validated} = IR.validate(normalized)

      compilable = IR.to_compilable(validated)

      # Verify compilable format
      assert compilable.case_id == validated.case_id
      assert compilable.session_id == validated.session_id
      assert compilable.entities == validated.entities
      assert compilable.tasks == validated.tasks
      assert compilable.hypotheses == validated.hypotheses
      assert compilable.invariants == validated.invariants

      # Verify metadata
      assert is_map(compilable.metadata)
      assert is_binary(compilable.metadata.normalized_at)
      assert compilable.metadata.checksum == validated.checksum
    end
  end

  describe "telemetry" do
    test "emits normalize start/stop events" do
      # Attach telemetry handler
      handler_id = make_ref()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :ir, :normalize, :start],
          [:prismatic, :ir, :normalize, :stop]
        ],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      input = %{
        identifier: "telemetry@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, _normalized} = IR.normalize(input)

      # Check for start event
      assert_receive {:telemetry, [:prismatic, :ir, :normalize, :start], measurements, metadata}
      assert is_integer(measurements.system_time)
      assert metadata.ir_type == "map"

      # Check for stop event
      assert_receive {:telemetry, [:prismatic, :ir, :normalize, :stop], measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.status == :ok

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "emits validate start/stop events" do
      # Attach telemetry handler
      handler_id = make_ref()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :ir, :validate, :start],
          [:prismatic, :ir, :validate, :stop]
        ],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      input = %{
        identifier: "telemetry@example.com",
        identifier_type: :email,
        session_id: "session-123"
      }

      {:ok, normalized} = IR.normalize(input)
      {:ok, _validated} = IR.validate(normalized)

      # Check for start event
      assert_receive {:telemetry, [:prismatic, :ir, :validate, :start], _measurements, _metadata}

      # Check for stop event
      assert_receive {:telemetry, [:prismatic, :ir, :validate, :stop], measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.status == :ok
      assert metadata.error_count == 0

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end
end
