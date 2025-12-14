defmodule Prismatic.PVM.EngineTest do
  @moduledoc """
  Comprehensive test suite for PVM Engine.

  Tests cover:
  - Engine initialization
  - Step-by-step execution
  - Halt and resume
  - Artifact generation
  - Error handling
  - Telemetry events
  """

  use ExUnit.Case, async: true

  alias Prismatic.PVM.Engine

  @moduletag timeout: 30_000

  # ============================================================================
  # Initialization Tests
  # ============================================================================

  describe "Engine.new/2" do
    test "creates engine with valid program" do
      program = create_simple_program()

      assert {:ok, engine} = Engine.new(program, "test-session")

      assert engine.status == :ready
      assert engine.pc == 0
      assert engine.step_count == 0
      assert engine.session_id == "test-session"
      assert engine.artifacts == []
      assert engine.execution_log == []
    end

    test "initializes registers from program" do
      program = create_program_with_registers()

      {:ok, engine} = Engine.new(program, "test-session")

      assert Map.has_key?(engine.registers, "r0")
      assert Map.has_key?(engine.registers, "r1")
    end

    test "rejects program without instructions" do
      invalid_program = %{}

      assert {:error, :missing_instructions} = Engine.new(invalid_program, "test-session")
    end

    test "rejects empty program" do
      empty_program = %{"instructions" => []}

      assert {:error, :empty_program} = Engine.new(empty_program, "test-session")
    end

    test "rejects invalid instructions format" do
      invalid_program = %{"instructions" => "not a list"}

      assert {:error, :invalid_instructions_format} = Engine.new(invalid_program, "test-session")
    end
  end

  # ============================================================================
  # Step Execution Tests
  # ============================================================================

  describe "Engine.step/1" do
    test "executes single instruction" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")

      assert {:ok, stepped_engine} = Engine.step(engine)

      assert stepped_engine.step_count == 1
      assert stepped_engine.pc == 1
      assert length(stepped_engine.artifacts) == 1
      assert length(stepped_engine.execution_log) == 1
    end

    test "executes LOAD_CONSTANT instruction" do
      program = %{
        "instructions" => [
          %{"opcode" => "LOAD_CONSTANT", "target_register" => "r0", "value" => 42},
          %{"opcode" => "RETURN", "source_register" => "r0"}
        ],
        "registers" => %{"r0" => nil}
      }

      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)

      assert stepped.registers["r0"] == 42
    end

    test "executes MOVE instruction" do
      program = %{
        "instructions" => [
          %{"opcode" => "LOAD_CONSTANT", "target_register" => "r0", "value" => 100},
          %{"opcode" => "MOVE", "source_register" => "r0", "target_register" => "r1"},
          %{"opcode" => "RETURN", "source_register" => "r1"}
        ],
        "registers" => %{"r0" => nil, "r1" => nil}
      }

      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, step1} = Engine.step(engine)
      {:ok, step2} = Engine.step(step1)

      assert step2.registers["r1"] == 100
    end

    test "executes CALL_OSINT instruction" do
      program = %{
        "instructions" => [
          %{
            "opcode" => "CALL_OSINT",
            "target_register" => "r0",
            "operation" => "email_lookup",
            "params" => %{}
          },
          %{"opcode" => "RETURN", "source_register" => "r0"}
        ],
        "registers" => %{"r0" => nil}
      }

      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)

      assert is_map(stepped.registers["r0"])
      assert stepped.registers["r0"].operation == "email_lookup"
    end

    test "returns error when engine already completed" do
      program = create_minimal_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, completed} = Engine.run(engine)

      assert {:error, :engine_already_completed, _engine} = Engine.step(completed)
    end

    test "returns error when engine halted" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)
      {:ok, halted} = Engine.halt(stepped)

      assert {:error, :engine_halted, _engine} = Engine.step(halted)
    end

    test "returns error when engine in error state" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")

      # Manually set error state for testing
      error_engine = %{engine | status: :error, error: "test error"}

      assert {:error, :engine_in_error_state, _engine} = Engine.step(error_engine)
    end
  end

  # ============================================================================
  # Halt/Resume Tests
  # ============================================================================

  describe "Engine.halt/1" do
    test "halts running engine" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)

      assert {:ok, halted} = Engine.halt(stepped)

      assert halted.status == :halted
      assert halted.halted_at != nil
    end

    test "preserves state when halted" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)
      {:ok, halted} = Engine.halt(stepped)

      assert halted.step_count == stepped.step_count
      assert halted.pc == stepped.pc
      assert halted.registers == stepped.registers
      assert halted.artifacts == stepped.artifacts
    end
  end

  describe "Engine.resume/1" do
    test "resumes halted engine" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)
      {:ok, halted} = Engine.halt(stepped)

      assert {:ok, resumed} = Engine.resume(halted)

      assert resumed.status == :running
      assert resumed.halted_at == nil
    end

    test "returns error when not halted" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)

      assert {:error, :not_halted, _engine} = Engine.resume(stepped)
    end
  end

  # ============================================================================
  # Run Tests
  # ============================================================================

  describe "Engine.run/1" do
    test "runs program to completion" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")

      assert {:ok, completed} = Engine.run(engine)

      assert completed.status == :completed
      assert completed.step_count > 0
      assert !Enum.empty?(completed.artifacts)
    end

    test "executes RETURN and completes" do
      program = create_minimal_program()
      {:ok, engine} = Engine.new(program, "test-session")

      {:ok, completed} = Engine.run(engine)

      assert completed.status == :completed
    end

    test "run from halted state resumes first" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)
      {:ok, halted} = Engine.halt(stepped)

      assert {:ok, completed} = Engine.run(halted)

      assert completed.status == :completed
    end

    test "run on completed engine returns it unchanged" do
      program = create_minimal_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, completed} = Engine.run(engine)

      assert {:ok, same} = Engine.run(completed)

      assert same == completed
    end
  end

  # ============================================================================
  # Artifact Generation Tests
  # ============================================================================

  describe "artifact generation" do
    test "generates artifact for each step" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, completed} = Engine.run(engine)

      assert !Enum.empty?(completed.artifacts)

      Enum.each(completed.artifacts, fn artifact ->
        assert Map.has_key?(artifact, :id)
        assert Map.has_key?(artifact, :step)
        assert Map.has_key?(artifact, :instruction)
        assert Map.has_key?(artifact, :result)
        assert Map.has_key?(artifact, :duration_ms)
        assert Map.has_key?(artifact, :timestamp)
      end)
    end

    test "generates deterministic artifact IDs" do
      program = create_simple_program()

      {:ok, engine1} = Engine.new(program, "test-session")
      {:ok, engine2} = Engine.new(program, "test-session")

      {:ok, run1} = Engine.run(engine1)
      {:ok, run2} = Engine.run(engine2)

      # Same session + same step = same artifact ID
      artifact1 = List.first(run1.artifacts)
      artifact2 = List.first(run2.artifacts)

      assert artifact1.id == artifact2.id
    end

    test "artifacts are ordered by step" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, completed} = Engine.run(engine)

      steps = Enum.map(completed.artifacts, & &1.step)
      assert steps == Enum.sort(steps)
    end

    test "execution log tracks all steps" do
      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, completed} = Engine.run(engine)

      assert length(completed.execution_log) == completed.step_count

      Enum.each(completed.execution_log, fn log_entry ->
        assert Map.has_key?(log_entry, :step)
        assert Map.has_key?(log_entry, :pc)
        assert Map.has_key?(log_entry, :instruction)
        assert Map.has_key?(log_entry, :status)
        assert Map.has_key?(log_entry, :duration_ms)
      end)
    end
  end

  # ============================================================================
  # Telemetry Tests
  # ============================================================================

  describe "telemetry" do
    test "emits step start/stop events" do
      handler_id = make_ref()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic, :pvm, :step, :start],
          [:prismatic, :pvm, :step, :stop]
        ],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, _stepped} = Engine.step(engine)

      assert_receive {:telemetry, [:prismatic, :pvm, :step, :start], _measurements, metadata}
      assert metadata.session_id == "test-session"

      assert_receive {:telemetry, [:prismatic, :pvm, :step, :stop], measurements, _metadata}
      assert is_integer(measurements.duration_ms)

      :telemetry.detach(handler_id)
    end

    test "emits halt event" do
      handler_id = make_ref()

      :telemetry.attach(
        handler_id,
        [:prismatic, :pvm, :halt],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)
      {:ok, _halted} = Engine.halt(stepped)

      assert_receive {:telemetry, [:prismatic, :pvm, :halt], measurements, metadata}
      assert is_integer(measurements.step)
      assert metadata.session_id == "test-session"

      :telemetry.detach(handler_id)
    end

    test "emits resume event" do
      handler_id = make_ref()

      :telemetry.attach(
        handler_id,
        [:prismatic, :pvm, :resume],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      program = create_simple_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, stepped} = Engine.step(engine)
      {:ok, halted} = Engine.halt(stepped)
      {:ok, _resumed} = Engine.resume(halted)

      assert_receive {:telemetry, [:prismatic, :pvm, :resume], _measurements, _metadata}

      :telemetry.detach(handler_id)
    end

    test "emits complete event" do
      handler_id = make_ref()

      :telemetry.attach(
        handler_id,
        [:prismatic, :pvm, :complete],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, event_name, measurements, metadata})
        end,
        nil
      )

      program = create_minimal_program()
      {:ok, engine} = Engine.new(program, "test-session")
      {:ok, _completed} = Engine.run(engine)

      assert_receive {:telemetry, [:prismatic, :pvm, :complete], measurements, metadata}
      assert is_integer(measurements.total_steps)
      assert metadata.session_id == "test-session"

      :telemetry.detach(handler_id)
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_simple_program do
    %{
      "instructions" => [
        %{"opcode" => "LOAD_CONSTANT", "target_register" => "r0", "value" => 42},
        %{
          "opcode" => "CALL_OSINT",
          "target_register" => "r1",
          "operation" => "test_op",
          "params" => %{}
        },
        %{"opcode" => "RETURN", "source_register" => "r1"}
      ],
      "registers" => %{"r0" => nil, "r1" => nil}
    }
  end

  defp create_minimal_program do
    %{
      "instructions" => [
        %{"opcode" => "LOAD_CONSTANT", "target_register" => "r0", "value" => 1},
        %{"opcode" => "RETURN", "source_register" => "r0"}
      ],
      "registers" => %{"r0" => nil}
    }
  end

  defp create_program_with_registers do
    %{
      "instructions" => [
        %{"opcode" => "LOAD_CONSTANT", "target_register" => "r0", "value" => 1},
        %{"opcode" => "LOAD_CONSTANT", "target_register" => "r1", "value" => 2},
        %{"opcode" => "RETURN", "source_register" => "r1"}
      ],
      "registers" => %{"r0" => nil, "r1" => nil}
    }
  end
end
