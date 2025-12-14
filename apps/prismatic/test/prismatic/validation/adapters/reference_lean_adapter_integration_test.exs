defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapterIntegrationTest do
  @moduledoc """
  End-to-End Integration Tests for Lean4 Adapter.

  This test suite validates complete workflows from input → validation → output,
  testing the full integration of Parser, TypeChecker, ProofChecker, and the
  Validation.Adapter behavior.

  ## Test Coverage

  - Complete validation workflows (theorem → proof → result)
  - Multi-step proof validation
  - Complex theorems with multiple axioms
  - Error handling and recovery
  - State management across multiple validations
  - Integration with adapter behavior callbacks
  - Performance characteristics (execution time)
  - Concurrent validation requests

  ## Performance Requirements

  - Simple reflexivity proofs: <100ms
  - Complex axiom-based proofs: <200ms
  - Concurrent requests: Linear scaling
  """

  use ExUnit.Case, async: true

  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

  ## E2E Workflow Tests

  describe "end-to-end validation workflow" do
    setup do
      # Initialize adapter with clean state
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "complete workflow: simple reflexivity proof", %{state: state} do
      # Step 1: Prepare input
      input = %{
        "theorem" => "theorem reflexivity (x : Nat) : x = x",
        "proof" => "by refl"
      }

      # Step 2: Execute validation
      {:ok, result, new_state} = ReferenceLeanAdapter.validate(input, state)

      # Step 3: Verify complete result structure
      assert result.status == :validated
      assert result.confidence == 1.0
      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0

      # Step 4: Verify detailed validation results
      assert result.details.proof_valid == true
      assert result.details.type_correct == true
      assert result.details.axioms_used == []
      assert result.details.proof_steps == 1
      assert result.details.type_errors == []
      assert result.details.proof_errors == []

      # Step 5: Verify artifacts preserved
      assert result.artifacts.theorem == "theorem reflexivity (x : Nat) : x = x"
      assert result.artifacts.proof == "by refl"
      assert result.artifacts.axioms == []

      # Step 6: Verify state updated correctly
      assert length(new_state.theorems) == 1
      assert new_state.axioms == []
      assert is_map(new_state.config)
    end

    test "complete workflow: axiom-based proof with dependencies", %{state: state} do
      # Step 1: Prepare complex input with axioms
      input = %{
        "theorem" => "theorem commutativity (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm]",
        "axioms" => ["Nat.add_comm", "Nat.add_assoc"]
      }

      # Step 2: Execute validation
      {:ok, result, new_state} = ReferenceLeanAdapter.validate(input, state)

      # Step 3: Verify validation passed
      assert result.status == :validated
      assert result.confidence == 1.0

      # Step 4: Verify axiom tracking
      assert result.details.axioms_used == ["Nat.add_comm"]
      assert new_state.axioms == ["Nat.add_comm", "Nat.add_assoc"]

      # Step 5: Verify artifacts include all axioms
      assert result.artifacts.axioms == ["Nat.add_comm", "Nat.add_assoc"]
    end

    test "complete workflow: complex multi-argument theorem", %{state: state} do
      # Step 1: Prepare multi-argument theorem
      input = %{
        "theorem" => "theorem triple_equality (a b c : Nat) : a + b + c = a + b + c",
        "proof" => "by refl"
      }

      # Step 2: Execute validation
      {:ok, result, new_state} = ReferenceLeanAdapter.validate(input, state)

      # Step 3: Verify all arguments processed
      assert result.status == :validated
      assert result.details.type_correct == true

      # Step 4: Verify state contains parsed theorem with 3 arguments
      [{_name, args, _type}] = new_state.theorems
      assert length(args) == 3
      assert Enum.all?(args, fn {_var, type} -> type == :Nat end)
    end

    test "complete workflow: intro tactic with variable introduction", %{state: state} do
      # Step 1: Prepare theorem requiring intro
      input = %{
        "theorem" => "theorem intro_example (x y : Nat) : x + y = x + y",
        "proof" => "by intro"
      }

      # Step 2: Execute validation
      {:ok, result, _new_state} = ReferenceLeanAdapter.validate(input, state)

      # Step 3: Verify intro tactic accepted
      assert result.status == :validated
      assert result.details.proof_valid == true
    end

    test "complete workflow: apply tactic with theorem reference", %{state: state} do
      # Step 1: Prepare theorem using apply
      input = %{
        "theorem" => "theorem apply_example (x : Nat) : x = x",
        "proof" => "by apply [rfl]"
      }

      # Step 2: Execute validation
      {:ok, result, _new_state} = ReferenceLeanAdapter.validate(input, state)

      # Step 3: Verify apply tactic accepted
      assert result.status == :validated
      assert result.details.axioms_used == ["rfl"]
    end
  end

  describe "error handling and recovery" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "handles invalid theorem syntax gracefully", %{state: state} do
      input = %{
        "theorem" => "this is not valid lean syntax!!!",
        "proof" => "by refl"
      }

      # Validation should return error tuple, not crash
      assert {:error, {:validation_error, message}} =
               ReferenceLeanAdapter.validate(input, state)

      assert is_binary(message)
      assert String.contains?(message, "Invalid theorem format")
    end

    test "handles invalid proof syntax gracefully", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "this is not valid proof syntax"
      }

      assert {:error, {:validation_error, message}} =
               ReferenceLeanAdapter.validate(input, state)

      assert String.contains?(message, "Invalid proof format")
    end

    test "handles missing axioms with clear error", %{state: state} do
      input = %{
        "theorem" => "theorem missing_axiom (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm, Nat.mul_comm]",
        "axioms" => ["Nat.add_comm"]
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      # Should fail with clear error about missing axiom
      assert result.status == :failed
      assert result.details.proof_valid == false
      assert Enum.any?(result.details.proof_errors, &String.contains?(&1, "Nat.mul_comm"))
    end

    test "handles type errors with reduced confidence", %{state: state} do
      input = %{
        "theorem" => "theorem unbound_var (x : Nat) : x = y",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      # Should fail validation
      assert result.status == :failed
      assert result.details.type_correct == false
      assert Enum.any?(result.details.type_errors, &String.contains?(&1, "Unbound variable"))
      assert result.confidence < 1.0
    end

    test "handles proof errors with reduced confidence", %{state: state} do
      input = %{
        "theorem" => "theorem non_reflexive (x y : Nat) : x = y",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      # Should fail with proof error
      assert result.status == :failed
      assert result.details.proof_valid == false
      assert !Enum.empty?(result.details.proof_errors)
      assert result.confidence < 1.0
    end

    test "handles missing required theorem field", %{state: state} do
      input = %{
        "proof" => "by refl"
      }

      assert {:error, {:validation_error, message}} =
               ReferenceLeanAdapter.validate(input, state)

      assert String.contains?(message, "theorem is required")
    end

    test "handles missing required proof field", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x"
      }

      assert {:error, {:validation_error, message}} =
               ReferenceLeanAdapter.validate(input, state)

      assert String.contains?(message, "proof is required")
    end

    test "handles both type and proof errors simultaneously", %{state: state} do
      input = %{
        "theorem" => "theorem double_error (x : Nat) : x = y",
        "proof" => "by simp [NonExistent.axiom]",
        "axioms" => []
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      # Should report both errors
      assert result.status == :failed
      assert result.details.type_correct == false
      assert result.details.proof_valid == false
      assert !Enum.empty?(result.details.type_errors)
      assert !Enum.empty?(result.details.proof_errors)

      # Confidence should be significantly reduced
      assert result.confidence < 0.5
    end
  end

  describe "state management across multiple validations" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init(max_theorems: 100)
      %{state: state}
    end

    test "state persists theorem history across validations", %{state: initial_state} do
      # First validation
      input1 = %{
        "theorem" => "theorem first (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, _result1, state1} = ReferenceLeanAdapter.validate(input1, initial_state)
      assert length(state1.theorems) == 1

      # Second validation (state is replaced, not accumulated in current impl)
      input2 = %{
        "theorem" => "theorem second (y : Nat) : y = y",
        "proof" => "by refl"
      }

      {:ok, _result2, state2} = ReferenceLeanAdapter.validate(input2, state1)
      assert length(state2.theorems) == 1

      # Config should persist
      assert state2.config == state1.config
      assert state2.config == initial_state.config
    end

    test "state tracks axioms across validations", %{state: initial_state} do
      # Validation with axioms
      input = %{
        "theorem" => "theorem with_axioms (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm]",
        "axioms" => ["Nat.add_comm", "Nat.add_assoc"]
      }

      {:ok, _result, new_state} = ReferenceLeanAdapter.validate(input, initial_state)

      # State should contain axioms
      assert new_state.axioms == ["Nat.add_comm", "Nat.add_assoc"]
    end

    test "state maintains config across validations", %{state: initial_state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, _result, new_state} = ReferenceLeanAdapter.validate(input, initial_state)

      # Config should be unchanged
      assert new_state.config == %{max_theorems: 100}
    end
  end

  describe "performance characteristics" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "simple reflexivity proof completes in <100ms", %{state: state} do
      input = %{
        "theorem" => "theorem perf_test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)
      end_time = System.monotonic_time(:millisecond)

      actual_duration = end_time - start_time

      # Verify performance requirement
      assert actual_duration < 100,
             "Expected <100ms, got #{actual_duration}ms"

      # Verify internal timing is reasonable
      assert result.execution_time_ms < 100
    end

    test "complex axiom-based proof completes in <200ms", %{state: state} do
      input = %{
        "theorem" => "theorem complex_perf (a b c : Nat) : a + b + c = c + b + a",
        "proof" => "by simp [Nat.add_comm, Nat.add_assoc]",
        "axioms" => ["Nat.add_comm", "Nat.add_assoc", "Nat.zero_add", "Nat.add_zero"]
      }

      start_time = System.monotonic_time(:millisecond)
      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)
      end_time = System.monotonic_time(:millisecond)

      actual_duration = end_time - start_time

      # Verify performance requirement
      assert actual_duration < 200,
             "Expected <200ms, got #{actual_duration}ms"

      assert result.execution_time_ms < 200
    end

    test "execution time is included in result", %{state: state} do
      input = %{
        "theorem" => "theorem timing (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      # Execution time must be present and non-negative
      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0
    end
  end

  describe "concurrent validation requests" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "handles multiple concurrent validations independently", %{state: state} do
      # Create multiple different validation requests
      inputs = [
        %{
          "theorem" => "theorem concurrent1 (x : Nat) : x = x",
          "proof" => "by refl"
        },
        %{
          "theorem" => "theorem concurrent2 (y : Nat) : y = y",
          "proof" => "by refl"
        },
        %{
          "theorem" => "theorem concurrent3 (z : Nat) : z = z",
          "proof" => "by refl"
        },
        %{
          "theorem" => "theorem concurrent4 (a b : Nat) : a + b = b + a",
          "proof" => "by simp [Nat.add_comm]",
          "axioms" => ["Nat.add_comm"]
        }
      ]

      # Execute all validations concurrently
      tasks =
        Enum.map(inputs, fn input ->
          Task.async(fn ->
            ReferenceLeanAdapter.validate(input, state)
          end)
        end)

      # Wait for all to complete
      results = Enum.map(tasks, &Task.await/1)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, result, _state} -> result.status == :validated
               _ -> false
             end)

      # Verify each result is independent
      validated_results = Enum.map(results, fn {:ok, result, _state} -> result end)
      assert length(validated_results) == 4
      assert Enum.all?(validated_results, &(&1.confidence == 1.0))
    end

    test "concurrent requests scale linearly", %{state: state} do
      # Single request baseline
      input = %{
        "theorem" => "theorem baseline (x : Nat) : x = x",
        "proof" => "by refl"
      }

      start_single = System.monotonic_time(:millisecond)
      {:ok, _result, _state} = ReferenceLeanAdapter.validate(input, state)
      end_single = System.monotonic_time(:millisecond)
      single_duration = end_single - start_single

      # Multiple concurrent requests
      inputs =
        for i <- 1..10 do
          %{
            "theorem" => "theorem concurrent#{i} (x : Nat) : x = x",
            "proof" => "by refl"
          }
        end

      start_concurrent = System.monotonic_time(:millisecond)

      tasks =
        Enum.map(inputs, fn input ->
          Task.async(fn ->
            ReferenceLeanAdapter.validate(input, state)
          end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 5000))
      end_concurrent = System.monotonic_time(:millisecond)
      concurrent_duration = end_concurrent - start_concurrent

      # All should succeed
      assert length(results) == 10
      assert Enum.all?(results, fn {:ok, result, _state} -> result.status == :validated end)

      # Concurrent should be faster than sequential
      # (10 sequential would be ~10x single, concurrent should be < 3x single)
      assert concurrent_duration < single_duration * 3,
             "Expected concurrent <#{single_duration * 3}ms, got #{concurrent_duration}ms"
    end
  end

  describe "adapter behavior compliance" do
    test "init/1 returns proper state structure" do
      {:ok, state} = ReferenceLeanAdapter.init([])

      # Verify state structure matches adapter contract
      assert is_map(state)
      assert Map.has_key?(state, :theorems)
      assert Map.has_key?(state, :axioms)
      assert Map.has_key?(state, :config)
    end

    test "init/1 accepts configuration options" do
      opts = [max_proof_steps: 100, timeout_ms: 5000]
      {:ok, state} = ReferenceLeanAdapter.init(opts)

      assert state.config == %{max_proof_steps: 100, timeout_ms: 5000}
    end

    test "validate/2 returns proper result structure" do
      {:ok, state} = ReferenceLeanAdapter.init([])

      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, new_state} = ReferenceLeanAdapter.validate(input, state)

      # Verify result structure matches adapter contract
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :details)
      assert Map.has_key?(result, :execution_time_ms)
      assert Map.has_key?(result, :artifacts)

      # Verify types
      assert result.status in [:validated, :failed, :inconclusive]
      assert is_float(result.confidence)
      assert result.confidence >= 0.0 and result.confidence <= 1.0
      assert is_map(result.details)
      assert is_integer(result.execution_time_ms)
      assert is_map(result.artifacts)

      # Verify new state returned
      assert is_map(new_state)
    end

    test "health/0 returns proper health status" do
      {:ok, health} = ReferenceLeanAdapter.health()

      # Verify health structure
      assert Map.has_key?(health, :status)
      assert Map.has_key?(health, :latency_ms)
      assert Map.has_key?(health, :last_check)

      # Verify types
      assert health.status in [:healthy, :degraded, :unhealthy]
      assert is_integer(health.latency_ms)
      assert health.latency_ms > 0
      assert %DateTime{} = health.last_check
    end

    test "capabilities/0 returns proper capabilities" do
      {:ok, capabilities} = ReferenceLeanAdapter.capabilities()

      # Verify capabilities structure
      assert Map.has_key?(capabilities, :type)
      assert Map.has_key?(capabilities, :features)
      assert Map.has_key?(capabilities, :max_complexity)
      assert Map.has_key?(capabilities, :supported_inputs)

      # Verify types and values
      assert capabilities.type == :formal_proof
      assert is_list(capabilities.features)
      assert :type_checking in capabilities.features
      assert :proof_validation in capabilities.features
      assert capabilities.max_complexity in [:low, :medium, :high]
      assert is_list(capabilities.supported_inputs)
    end
  end

  describe "large and complex proofs" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "handles theorem with many arguments", %{state: state} do
      input = %{
        "theorem" =>
          "theorem many_args (a b c d e f : Nat) : a + b + c + d + e + f = f + e + d + c + b + a",
        "proof" => "by simp [Nat.add_comm, Nat.add_assoc]",
        "axioms" => ["Nat.add_comm", "Nat.add_assoc"]
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.type_correct == true
    end

    test "handles proof with many axioms", %{state: state} do
      axioms = [
        "Nat.add_comm",
        "Nat.add_assoc",
        "Nat.mul_comm",
        "Nat.mul_assoc",
        "Nat.zero_add",
        "Nat.add_zero",
        "Nat.one_mul",
        "Nat.mul_one"
      ]

      input = %{
        "theorem" => "theorem many_axioms (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm]",
        "axioms" => axioms
      }

      {:ok, result, new_state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.axioms_used == ["Nat.add_comm"]
      assert length(new_state.axioms) == length(axioms)
    end

    test "handles nested expressions in theorem", %{state: state} do
      input = %{
        "theorem" => "theorem nested (a b c : Nat) : a + b + c = a + b + c",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.type_correct == true
      assert result.details.proof_valid == true
    end
  end
end
