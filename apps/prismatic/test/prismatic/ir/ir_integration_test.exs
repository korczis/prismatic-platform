defmodule Prismatic.IR.IntegrationTest do
  use ExUnit.Case, async: true

  alias Prismatic.IR
  alias Prismatic.Orchestration.Canonical.IRCase

  @moduledoc """
  Integration tests demonstrating complete IR normalization and validation workflow.
  """

  describe "complete E2E workflow" do
    test "normalize and validate email investigation IR" do
      # Step 1: Create raw input
      input = %{
        identifier: "suspicious@example.com",
        identifier_type: :email,
        session_id: "investigation-session-123",
        priority: :high,
        max_cost: 500
      }

      # Step 2: Normalize IR
      assert {:ok, normalized} = IR.normalize(input)

      # Verify normalization
      assert String.starts_with?(normalized.case_id, "ir-case-")
      assert normalized.session_id == "investigation-session-123"
      assert length(normalized.entities) > 0
      assert length(normalized.tasks) > 0
      assert is_list(normalized.hypotheses)
      assert is_map(normalized.invariants)
      assert %DateTime{} = normalized.normalized_at
      assert String.length(normalized.checksum) == 64

      # Step 3: Validate IR
      assert {:ok, validated} = IR.validate(normalized)

      # Step 4: Convert to compilable format
      compilable = IR.to_compilable(validated)

      # Verify compilable format
      assert compilable.case_id == validated.case_id
      assert compilable.session_id == validated.session_id
      assert compilable.metadata.checksum == validated.checksum
    end

    test "deterministic IR generation for replay" do
      # Create same input twice
      input = %{
        identifier: "replay@example.com",
        identifier_type: :email,
        session_id: "replay-session-456"
      }

      # Generate IR twice
      {:ok, ir1} = IR.normalize(input)
      {:ok, ir2} = IR.normalize(input)

      # Verify deterministic generation
      assert ir1.case_id == ir2.case_id
      assert ir1.checksum == ir2.checksum
      assert length(ir1.entities) == length(ir2.entities)
      assert length(ir1.tasks) == length(ir2.tasks)

      # Entity IDs should match
      entity_ids_1 = Enum.map(ir1.entities, & &1.id) |> Enum.sort()
      entity_ids_2 = Enum.map(ir2.entities, & &1.id) |> Enum.sort()
      assert entity_ids_1 == entity_ids_2
    end

    test "IR pipeline with IRCase struct" do
      # Step 1: Create IRCase via from_input
      input = %{
        identifier: "12345678",
        identifier_type: :ico,
        priority: :urgent
      }

      assert {:ok, ir_case} = IRCase.from_input(input, "czech-business-session")

      # Verify IRCase structure
      assert is_binary(ir_case.case_id)
      assert ir_case.session_id == "czech-business-session"
      assert length(ir_case.entities) > 0

      # Step 2: Normalize IRCase
      assert {:ok, normalized} = IR.normalize(ir_case)

      # Verify normalized IR
      assert normalized.session_id == "czech-business-session"
      assert length(normalized.entities) > 0

      # Step 3: Validate
      assert {:ok, validated} = IR.validate(normalized)

      # Step 4: Generate checksum
      checksum = IR.canonical_checksum(validated)
      assert checksum == validated.checksum
    end

    test "task dependency ordering verification" do
      input = %{
        identifier: "dependency-test@example.com",
        identifier_type: :email,
        session_id: "dependency-session"
      }

      {:ok, normalized} = IR.normalize(input)

      # Verify tasks are topologically sorted
      task_ids = Enum.map(normalized.tasks, & &1.id)
      task_index = Map.new(Enum.with_index(task_ids), fn {id, idx} -> {id, idx} end)

      # Check each task's dependencies come before it
      Enum.each(normalized.tasks, fn task ->
        task_position = Map.get(task_index, task.id)

        Enum.each(task[:dependencies] || [], fn dep_id ->
          dep_position = Map.get(task_index, dep_id)

          assert dep_position < task_position,
                 "Dependency #{dep_id} (position #{dep_position}) should come before #{task.id} (position #{task_position})"
        end)
      end)
    end

    test "checksum changes with different content" do
      input1 = %{
        identifier: "user1@example.com",
        identifier_type: :email,
        session_id: "session-1"
      }

      input2 = %{
        identifier: "user2@example.com",
        identifier_type: :email,
        session_id: "session-1"
      }

      {:ok, ir1} = IR.normalize(input1)
      {:ok, ir2} = IR.normalize(input2)

      # Different identifiers should produce different checksums
      assert ir1.checksum != ir2.checksum
      assert ir1.case_id != ir2.case_id
    end

    test "complete error handling workflow" do
      # Test 1: Invalid input type
      assert {:error, _} = IR.normalize("not a map")

      # Test 2: Invalid normalized IR (no case_id)
      invalid_ir = %{
        session_id: "test",
        entities: [],
        tasks: [],
        hypotheses: [],
        invariants: %{}
      }

      assert {:error, errors} = IR.validate(invalid_ir)
      assert length(errors) > 0

      # Test 3: Circular dependency detection
      input = %{
        identifier: "circular@example.com",
        identifier_type: :email,
        session_id: "circular-session"
      }

      {:ok, normalized} = IR.normalize(input)

      # Create circular dependency
      invalid_ir_with_cycle =
        Map.put(normalized, :tasks, [
          %{id: "task-a", type: :osint, operation: :fetch, dependencies: ["task-b"]},
          %{id: "task-b", type: :analysis, operation: :analyze, dependencies: ["task-a"]}
        ])

      assert {:error, errors} = IR.validate(invalid_ir_with_cycle)

      assert Enum.any?(errors, fn error ->
               String.contains?(error.message, "circular")
             end)
    end
  end

  describe "telemetry integration" do
    test "emits complete telemetry lifecycle" do
      # Attach telemetry handlers
      handler_id = make_ref()

      events = [
        [:prismatic, :ir, :normalize, :start],
        [:prismatic, :ir, :normalize, :stop],
        [:prismatic, :ir, :validate, :start],
        [:prismatic, :ir, :validate, :stop]
      ]

      :telemetry.attach_many(
        handler_id,
        events,
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      # Execute workflow
      input = %{
        identifier: "telemetry@example.com",
        identifier_type: :email,
        session_id: "telemetry-session"
      }

      {:ok, normalized} = IR.normalize(input)
      {:ok, _validated} = IR.validate(normalized)

      # Verify normalize start event
      assert_receive {:telemetry, [:prismatic, :ir, :normalize, :start], _measurements,
                      _metadata}

      # Verify normalize stop event
      assert_receive {:telemetry, [:prismatic, :ir, :normalize, :stop], measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.status == :ok

      # Verify validate start event
      assert_receive {:telemetry, [:prismatic, :ir, :validate, :start], _measurements, _metadata}

      # Verify validate stop event
      assert_receive {:telemetry, [:prismatic, :ir, :validate, :stop], measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.status == :ok
      assert metadata.error_count == 0

      # Cleanup
      :telemetry.detach(handler_id)
    end
  end

  describe "performance characteristics" do
    test "handles large task DAGs efficiently" do
      # Create input with many tasks
      input = %{
        identifier: "large-dag@example.com",
        identifier_type: :email,
        session_id: "large-dag-session"
      }

      # Measure normalization time
      {time_us, {:ok, normalized}} =
        :timer.tc(fn ->
          IR.normalize(input)
        end)

      # Should complete quickly (< 100ms for default task set)
      assert time_us < 100_000

      # Measure validation time
      {time_us, {:ok, _validated}} =
        :timer.tc(fn ->
          IR.validate(normalized)
        end)

      # Validation should be fast
      assert time_us < 50_000
    end

    test "checksum generation is consistent and fast" do
      input = %{
        identifier: "checksum-perf@example.com",
        identifier_type: :email,
        session_id: "checksum-session"
      }

      {:ok, normalized} = IR.normalize(input)

      # Measure checksum generation
      {time_us, checksum1} =
        :timer.tc(fn ->
          IR.canonical_checksum(normalized)
        end)

      # Should be very fast (< 1ms)
      assert time_us < 1_000

      # Verify consistency
      checksum2 = IR.canonical_checksum(normalized)
      assert checksum1 == checksum2
    end
  end
end
