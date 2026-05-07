defmodule PVM.FaultModelTest do
  use ExUnit.Case, async: true

  alias PVM.{FaultModel, Instruction, Program, Runtime}

  describe "classify_error/2" do
    test "classifies timeout errors as recoverable" do
      fault = FaultModel.classify_error("Connection timeout", %{})

      assert fault.category == :recoverable
      assert fault.strategy == :retry
      assert fault.recoverable? == true
      assert fault.max_retries == 3
    end

    test "classifies rate limit errors as recoverable with longer backoff" do
      fault = FaultModel.classify_error("Rate limit exceeded", %{})

      assert fault.category == :recoverable
      assert fault.strategy == :retry
      assert fault.backoff_ms == 5_000
    end

    test "classifies network errors as recoverable" do
      fault = FaultModel.classify_error("Connection refused", %{})

      assert fault.category == :recoverable
      assert fault.strategy == :retry
    end

    test "classifies auth errors as non-recoverable" do
      fault = FaultModel.classify_error("Authentication failed", %{})

      assert fault.category == :non_recoverable
      assert fault.strategy == :fail_fast
      assert fault.recoverable? == false
    end

    test "classifies not found errors as non-recoverable with degradation" do
      fault = FaultModel.classify_error("Resource not found", %{})

      assert fault.category == :non_recoverable
      assert fault.strategy == :degrade
    end

    test "classifies permission errors as non-recoverable" do
      fault = FaultModel.classify_error("Permission denied", %{})

      assert fault.category == :non_recoverable
      assert fault.strategy == :fail_fast
    end

    test "classifies register errors as structural" do
      fault = FaultModel.classify_error("Register r999 not found", %{})

      assert fault.category == :structural
      assert fault.strategy == :fail_fast
    end

    test "classifies instruction errors as structural" do
      fault = FaultModel.classify_error("Invalid opcode xyz", %{})

      assert fault.category == :structural
      assert fault.strategy == :fail_fast
    end

    test "classifies validation errors as structural" do
      fault = FaultModel.classify_error("Validation failed: required field missing", %{})

      assert fault.category == :structural
      assert fault.strategy == :fail_fast
    end

    test "classifies compilation errors as invalid_ir" do
      fault = FaultModel.classify_error("Compilation error: cannot generate bytecode", %{})

      assert fault.category == :invalid_ir
      assert fault.strategy == :fail_fast
    end

    test "classifies unknown errors as recoverable with limited retries" do
      fault = FaultModel.classify_error("Unknown error", %{})

      assert fault.category == :recoverable
      assert fault.strategy == :retry
      assert fault.max_retries == 1
    end

    test "includes context in fault metadata" do
      context = %{instruction_id: "i1", retry_count: 2}
      fault = FaultModel.classify_error("Test error", context)

      assert fault.context == context
      assert fault.metadata.instruction_id == "i1"
    end
  end

  describe "recovery_strategy/1" do
    test "returns retry strategy for recoverable faults" do
      fault = FaultModel.classify_error("Timeout", %{})
      assert FaultModel.recovery_strategy(fault) == :retry
    end

    test "returns fail_fast strategy for non-recoverable faults" do
      fault = FaultModel.classify_error("Authentication failed", %{})
      assert FaultModel.recovery_strategy(fault) == :fail_fast
    end

    test "returns degrade strategy for not found errors" do
      fault = FaultModel.classify_error("Not found", %{})
      assert FaultModel.recovery_strategy(fault) == :degrade
    end
  end

  describe "recover/3" do
    setup do
      program = create_test_program()
      runtime = Runtime.new(program)
      instruction = create_test_instruction("i1")

      {:ok, runtime: runtime, instruction: instruction}
    end

    test "retries recoverable faults within max retries", %{runtime: runtime, instruction: instruction} do
      fault = %{
        category: :recoverable,
        strategy: :retry,
        error: "Timeout",
        context: %{},
        retry_count: 0,
        max_retries: 3,
        backoff_ms: 100,
        recoverable?: true,
        metadata: %{}
      }

      assert {:retry, ^runtime} = FaultModel.recover(fault, runtime, instruction)
    end

    test "fails after max retries exceeded", %{runtime: runtime, instruction: instruction} do
      fault = %{
        category: :recoverable,
        strategy: :retry,
        error: "Timeout",
        context: %{},
        retry_count: 3,
        max_retries: 3,
        backoff_ms: 100,
        recoverable?: true,
        metadata: %{}
      }

      assert {:fail, error_details} = FaultModel.recover(fault, runtime, instruction)
      assert error_details.reason == :max_retries_exceeded
    end

    test "degrades on degrade strategy", %{runtime: runtime, instruction: instruction} do
      fault = %{
        category: :non_recoverable,
        strategy: :degrade,
        error: "Not found",
        context: %{},
        retry_count: 0,
        max_retries: 0,
        backoff_ms: 0,
        recoverable?: false,
        metadata: %{}
      }

      assert {:degrade, updated_runtime} = FaultModel.recover(fault, runtime, instruction)
      assert "i1" in Map.get(updated_runtime.metadata, :degraded_instructions, [])
    end

    test "fails fast on fail_fast strategy", %{runtime: runtime, instruction: instruction} do
      fault = %{
        category: :non_recoverable,
        strategy: :fail_fast,
        error: "Auth failed",
        context: %{},
        retry_count: 0,
        max_retries: 0,
        backoff_ms: 0,
        recoverable?: false,
        metadata: %{}
      }

      assert {:fail, error_details} = FaultModel.recover(fault, runtime, instruction)
      assert error_details.reason == :fail_fast
    end

    test "skips node on skip_node strategy", %{runtime: runtime, instruction: instruction} do
      fault = %{
        category: :non_recoverable,
        strategy: :skip_node,
        error: "Skip this",
        context: %{},
        retry_count: 0,
        max_retries: 0,
        backoff_ms: 0,
        recoverable?: false,
        metadata: %{}
      }

      assert {:degrade, updated_runtime} = FaultModel.recover(fault, runtime, instruction)
      assert "i1" in Map.get(updated_runtime.metadata, :skipped_instructions, [])
    end
  end

  describe "calculate_backoff/2" do
    test "calculates exponential backoff" do
      backoff0 = FaultModel.calculate_backoff(0, 1000)
      backoff1 = FaultModel.calculate_backoff(1, 1000)
      backoff2 = FaultModel.calculate_backoff(2, 1000)
      backoff3 = FaultModel.calculate_backoff(3, 1000)

      # First retry is base + jitter (10%)
      assert backoff0 >= 1000 and backoff0 <= 1100

      # Exponential growth with jitter
      assert backoff1 >= 2000 and backoff1 <= 2200
      assert backoff2 >= 4000 and backoff2 <= 4400
      assert backoff3 >= 8000 and backoff3 <= 8800
    end

    test "uses custom base backoff" do
      backoff = FaultModel.calculate_backoff(0, 500)
      assert backoff >= 500 and backoff <= 550
    end
  end

  describe "recoverable?/1" do
    test "returns true for recoverable faults" do
      fault = FaultModel.classify_error("Timeout", %{})
      assert FaultModel.recoverable?(fault) == true
    end

    test "returns false for non-recoverable faults" do
      fault = FaultModel.classify_error("Auth failed", %{})
      assert FaultModel.recoverable?(fault) == false
    end
  end

  describe "fault_stats/1" do
    test "calculates fault statistics from runtime" do
      program = create_test_program()
      instruction = create_test_instruction("i1")

      runtime =
        Runtime.new(program)
        |> Runtime.start()
        |> Runtime.log_event(Runtime.fail_event(instruction, "Timeout", 100))
        |> Runtime.log_event(Runtime.fail_event(instruction, "Auth failed", 50))
        |> Runtime.log_event(Runtime.fail_event(instruction, "Register not found", 10))

      stats = FaultModel.fault_stats(runtime)

      assert stats.total_faults == 3
      assert stats.recoverable == 1
      assert stats.non_recoverable == 1
      assert stats.structural == 1
    end

    test "handles runtime with no faults" do
      program = create_test_program()
      runtime = Runtime.new(program)

      stats = FaultModel.fault_stats(runtime)

      assert stats.total_faults == 0
      assert stats.by_category == %{}
    end
  end

  # Helper functions

  defp create_test_program do
    Program.new(
      source_ir_id: "test",
      instructions: [create_test_instruction("i1")],
      registers: %{"data1" => "r1"}
    )
  end

  defp create_test_instruction(id) do
    %Instruction{
      id: id,
      op: :transform,
      node_id: "n#{id}",
      args: %{operation: "test"},
      inputs: [],
      outputs: ["r1"],
      metadata: %{}
    }
  end
end
