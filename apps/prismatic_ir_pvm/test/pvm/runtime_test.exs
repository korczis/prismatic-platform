defmodule PVM.RuntimeTest do
  use ExUnit.Case, async: true

  alias PVM.{Instruction, Program, Runtime}

  describe "new/1" do
    test "initializes runtime with empty registers" do
      program = create_test_program()

      runtime = Runtime.new(program)

      assert runtime.program == program
      assert runtime.instruction_pointer == 0
      assert runtime.audit_trail == []
      assert runtime.errors == []
      assert runtime.metadata == %{}
      assert runtime.started_at == nil
      assert runtime.completed_at == nil
      assert runtime.status == :initialized
      assert is_map(runtime.registers)
    end

    test "initializes all registers from program" do
      program = Program.new(
        source_ir_id: "test",
        instructions: [],
        registers: %{
          "data1" => "r1",
          "data2" => "r2",
          "data3" => "r3"
        }
      )

      runtime = Runtime.new(program)

      # All registers should be initialized to nil
      assert runtime.registers["r1"] == nil
      assert runtime.registers["r2"] == nil
      assert runtime.registers["r3"] == nil
      assert map_size(runtime.registers) == 3
    end
  end

  describe "status transitions" do
    test "start/1 marks runtime as running" do
      program = create_test_program()
      runtime = Runtime.new(program)

      started_runtime = Runtime.start(runtime)

      assert started_runtime.status == :running
      assert is_struct(started_runtime.started_at, DateTime)
    end

    test "complete/1 marks runtime as completed" do
      program = create_test_program()
      runtime = Runtime.new(program) |> Runtime.start()

      completed_runtime = Runtime.complete(runtime)

      assert completed_runtime.status == :completed
      assert is_struct(completed_runtime.completed_at, DateTime)
      assert DateTime.compare(completed_runtime.completed_at, completed_runtime.started_at) in [
               :gt,
               :eq
             ]
    end

    test "fail/2 marks runtime as failed with error" do
      program = create_test_program()
      runtime = Runtime.new(program) |> Runtime.start()

      error_message = "Test error: Something went wrong"
      failed_runtime = Runtime.fail(runtime, error_message)

      assert failed_runtime.status == :failed
      assert is_struct(failed_runtime.completed_at, DateTime)
      assert error_message in failed_runtime.errors
      assert length(failed_runtime.errors) == 1
    end

    test "fail/2 accumulates multiple errors" do
      program = create_test_program()
      runtime = Runtime.new(program) |> Runtime.start()

      runtime1 = Runtime.fail(runtime, "Error 1")
      runtime2 = Runtime.fail(runtime1, "Error 2")
      runtime3 = Runtime.fail(runtime2, "Error 3")

      assert length(runtime3.errors) == 3
      assert "Error 3" in runtime3.errors
      assert "Error 2" in runtime3.errors
      assert "Error 1" in runtime3.errors
      assert runtime3.status == :failed
    end
  end

  describe "register management" do
    test "get_register/2 returns value from register" do
      program = create_test_program()
      runtime = Runtime.new(program) |> Runtime.set_register("r1", "test_value")

      assert {:ok, "test_value"} = Runtime.get_register(runtime, "r1")
    end

    test "get_register/2 returns error for nonexistent register" do
      program = create_test_program()
      runtime = Runtime.new(program)

      assert {:error, error_msg} = Runtime.get_register(runtime, "nonexistent")
      assert error_msg =~ "Register nonexistent not found"
    end

    test "set_register/3 sets value in register" do
      program = create_test_program()
      runtime = Runtime.new(program)

      updated_runtime = Runtime.set_register(runtime, "r1", "new_value")

      assert updated_runtime.registers["r1"] == "new_value"
      # Original runtime unchanged (immutable)
      assert runtime.registers["r1"] != "new_value"
    end

    test "set_register/3 can update existing values" do
      program = create_test_program()

      runtime =
        Runtime.new(program)
        |> Runtime.set_register("r1", "value1")
        |> Runtime.set_register("r1", "value2")

      assert {:ok, "value2"} = Runtime.get_register(runtime, "r1")
    end

    test "set_register/3 handles various data types" do
      program = create_test_program()
      runtime = Runtime.new(program)

      runtime1 = Runtime.set_register(runtime, "r1", "string")
      runtime2 = Runtime.set_register(runtime1, "r2", 42)
      runtime3 = Runtime.set_register(runtime2, "r3", %{key: "value"})
      runtime4 = Runtime.set_register(runtime3, "r4", ["list", "of", "items"])
      runtime5 = Runtime.set_register(runtime4, "r5", true)

      assert {:ok, "string"} = Runtime.get_register(runtime5, "r1")
      assert {:ok, 42} = Runtime.get_register(runtime5, "r2")
      assert {:ok, %{key: "value"}} = Runtime.get_register(runtime5, "r3")
      assert {:ok, ["list", "of", "items"]} = Runtime.get_register(runtime5, "r4")
      assert {:ok, true} = Runtime.get_register(runtime5, "r5")
    end
  end

  describe "instruction pointer" do
    test "advance_pointer/1 increments instruction pointer" do
      program = create_test_program()
      runtime = Runtime.new(program)

      assert runtime.instruction_pointer == 0

      runtime1 = Runtime.advance_pointer(runtime)
      assert runtime1.instruction_pointer == 1

      runtime2 = Runtime.advance_pointer(runtime1)
      assert runtime2.instruction_pointer == 2
    end

    test "current_instruction/1 returns instruction at pointer" do
      instruction1 = create_test_instruction("i1", "op1")
      instruction2 = create_test_instruction("i2", "op2")
      instruction3 = create_test_instruction("i3", "op3")

      program = Program.new(
        source_ir_id: "test",
        instructions: [instruction1, instruction2, instruction3],
        registers: %{}
      )

      runtime = Runtime.new(program)

      assert {:ok, ^instruction1} = Runtime.current_instruction(runtime)

      runtime1 = Runtime.advance_pointer(runtime)
      assert {:ok, ^instruction2} = Runtime.current_instruction(runtime1)

      runtime2 = Runtime.advance_pointer(runtime1)
      assert {:ok, ^instruction3} = Runtime.current_instruction(runtime2)
    end

    test "current_instruction/1 returns error at end of program" do
      program = create_test_program()
      runtime = Runtime.new(program)

      # Advance past end of program
      runtime1 =
        runtime
        |> Runtime.advance_pointer()
        |> Runtime.advance_pointer()
        |> Runtime.advance_pointer()

      assert {:error, :end_of_program} = Runtime.current_instruction(runtime1)
    end
  end

  describe "audit trail" do
    test "log_event/2 adds event to audit trail" do
      program = create_test_program()
      runtime = Runtime.new(program)

      event = %{
        instruction_id: "i1",
        timestamp: DateTime.utc_now(),
        status: :started,
        duration_ms: nil,
        error: nil,
        metadata: %{}
      }

      updated_runtime = Runtime.log_event(runtime, event)

      assert length(updated_runtime.audit_trail) == 1
      assert hd(updated_runtime.audit_trail) == event
    end

    test "log_event/2 maintains event order" do
      program = create_test_program()
      runtime = Runtime.new(program)

      event1 = %{
        instruction_id: "i1",
        timestamp: DateTime.utc_now(),
        status: :started,
        duration_ms: nil,
        error: nil,
        metadata: %{}
      }

      event2 = %{
        instruction_id: "i1",
        timestamp: DateTime.utc_now(),
        status: :completed,
        duration_ms: 100,
        error: nil,
        metadata: %{}
      }

      event3 = %{
        instruction_id: "i2",
        timestamp: DateTime.utc_now(),
        status: :started,
        duration_ms: nil,
        error: nil,
        metadata: %{}
      }

      runtime1 = Runtime.log_event(runtime, event1)
      runtime2 = Runtime.log_event(runtime1, event2)
      runtime3 = Runtime.log_event(runtime2, event3)

      # Events should be in reverse order (newest first)
      assert length(runtime3.audit_trail) == 3
      assert hd(runtime3.audit_trail) == event3
    end

    test "start_event/1 creates valid start event" do
      instruction = create_test_instruction("i1", "fetch")

      event = Runtime.start_event(instruction)

      assert event.instruction_id == "i1"
      assert event.status == :started
      assert event.duration_ms == nil
      assert event.error == nil
      assert is_struct(event.timestamp, DateTime)
      assert event.metadata.op == :transform
    end

    test "complete_event/2 creates valid completion event" do
      instruction = create_test_instruction("i2", "transform")
      duration = 150

      event = Runtime.complete_event(instruction, duration)

      assert event.instruction_id == "i2"
      assert event.status == :completed
      assert event.duration_ms == 150
      assert event.error == nil
      assert is_struct(event.timestamp, DateTime)
      assert event.metadata.op == :transform
    end

    test "fail_event/3 creates valid failure event" do
      instruction = create_test_instruction("i3", "save")
      error_msg = "Connection timeout"
      duration = 5000

      event = Runtime.fail_event(instruction, error_msg, duration)

      assert event.instruction_id == "i3"
      assert event.status == :failed
      assert event.duration_ms == 5000
      assert event.error == "Connection timeout"
      assert is_struct(event.timestamp, DateTime)
      assert event.metadata.op == :transform
    end
  end

  describe "stats/1" do
    test "returns execution statistics" do
      program = create_test_program()

      runtime =
        Runtime.new(program)
        |> Runtime.start()
        |> Runtime.complete()

      stats = Runtime.stats(runtime)

      assert stats.total_instructions == 2
      assert stats.completed_instructions == 0
      assert stats.failed_instructions == 0
      assert stats.total_duration_ms == 0
      assert stats.status == :completed
      assert is_struct(stats.started_at, DateTime)
      assert is_struct(stats.completed_at, DateTime)
    end

    test "counts completed and failed instructions correctly" do
      instruction1 = create_test_instruction("i1", "op1")
      instruction2 = create_test_instruction("i2", "op2")

      program = Program.new(
        source_ir_id: "test",
        instructions: [instruction1, instruction2],
        registers: %{}
      )

      runtime =
        Runtime.new(program)
        |> Runtime.start()
        |> Runtime.log_event(Runtime.start_event(instruction1))
        |> Runtime.log_event(Runtime.complete_event(instruction1, 100))
        |> Runtime.log_event(Runtime.start_event(instruction2))
        |> Runtime.log_event(Runtime.fail_event(instruction2, "Test error", 50))

      stats = Runtime.stats(runtime)

      assert stats.total_instructions == 2
      assert stats.completed_instructions == 1
      assert stats.failed_instructions == 1
      assert stats.total_duration_ms == 100
    end

    test "calculates total duration from completed events" do
      instruction1 = create_test_instruction("i1", "op1")
      instruction2 = create_test_instruction("i2", "op2")
      instruction3 = create_test_instruction("i3", "op3")

      program = Program.new(
        source_ir_id: "test",
        instructions: [instruction1, instruction2, instruction3],
        registers: %{}
      )

      runtime =
        Runtime.new(program)
        |> Runtime.start()
        |> Runtime.log_event(Runtime.start_event(instruction1))
        |> Runtime.log_event(Runtime.complete_event(instruction1, 100))
        |> Runtime.log_event(Runtime.start_event(instruction2))
        |> Runtime.log_event(Runtime.complete_event(instruction2, 200))
        |> Runtime.log_event(Runtime.start_event(instruction3))
        |> Runtime.log_event(Runtime.complete_event(instruction3, 300))

      stats = Runtime.stats(runtime)

      assert stats.total_duration_ms == 600
      assert stats.completed_instructions == 3
      assert stats.failed_instructions == 0
    end

    test "handles runtime with no events" do
      program = create_test_program()
      runtime = Runtime.new(program)

      stats = Runtime.stats(runtime)

      assert stats.total_instructions == 2
      assert stats.completed_instructions == 0
      assert stats.failed_instructions == 0
      assert stats.total_duration_ms == 0
      assert stats.status == :initialized
    end
  end

  describe "edge cases" do
    test "handles empty program" do
      program = Program.new(
        source_ir_id: "empty",
        instructions: [],
        registers: %{}
      )

      runtime = Runtime.new(program)

      assert runtime.instruction_pointer == 0
      assert {:error, :end_of_program} = Runtime.current_instruction(runtime)
    end

    test "handles runtime with paused status" do
      program = create_test_program()

      runtime = %Runtime{
        program: program,
        registers: %{},
        instruction_pointer: 0,
        audit_trail: [],
        errors: [],
        metadata: %{},
        started_at: DateTime.utc_now(),
        completed_at: nil,
        status: :paused
      }

      stats = Runtime.stats(runtime)
      assert stats.status == :paused
    end

    test "handles very large audit trail" do
      program = create_test_program()

      # Add many events
      runtime =
        Enum.reduce(1..1000, Runtime.new(program), fn i, acc ->
          event = %{
            instruction_id: "i1",
            timestamp: DateTime.utc_now(),
            status: if(rem(i, 2) == 0, do: :completed, else: :started),
            duration_ms: if(rem(i, 2) == 0, do: i, else: nil),
            error: nil,
            metadata: %{}
          }

          Runtime.log_event(acc, event)
        end)

      assert length(runtime.audit_trail) == 1000

      stats = Runtime.stats(runtime)
      assert stats.completed_instructions == 500
    end

    test "handles nil values in registers" do
      program = create_test_program()

      runtime =
        Runtime.new(program)
        |> Runtime.set_register("r1", nil)

      assert {:ok, nil} = Runtime.get_register(runtime, "r1")
    end
  end

  # Helper functions

  defp create_test_program do
    Program.new(
      source_ir_id: "test",
      instructions: [
        create_test_instruction("i1", "op1"),
        create_test_instruction("i2", "op2")
      ],
      registers: %{
        "data1" => "r1",
        "data2" => "r2"
      }
    )
  end

  defp create_test_instruction(id, _op_name) do
    %Instruction{
      id: id,
      op: :transform,  # Use a valid op from the allowed list
      node_id: "n#{id}",
      args: %{},
      inputs: [],
      outputs: ["r_#{id}"],
      metadata: %{}
    }
  end
end
