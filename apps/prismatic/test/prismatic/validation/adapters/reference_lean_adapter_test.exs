defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

  describe "init/1" do
    test "initializes with empty theorems and axioms" do
      {:ok, state} = ReferenceLeanAdapter.init([])

      assert state.theorems == []
      assert state.axioms == []
      assert is_map(state.config)
    end

    test "initializes with custom config" do
      {:ok, state} = ReferenceLeanAdapter.init(max_proof_steps: 100)

      assert state.config == %{max_proof_steps: 100}
    end
  end

  describe "validate/2 - reflexivity proofs" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "validates reflexivity proof", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.confidence == 1.0
      assert result.details.proof_valid == true
      assert result.details.type_correct == true
      assert result.details.axioms_used == []
      assert result.details.proof_steps == 1
    end

    test "rejects non-reflexive equality", %{state: state} do
      input = %{
        "theorem" => "theorem bad (x y : Nat) : x = y",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :failed
      assert result.details.proof_valid == false
      assert !Enum.empty?(result.details.proof_errors)
    end
  end

  describe "validate/2 - axiom-based proofs" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "validates proof using available axiom", %{state: state} do
      input = %{
        "theorem" => "theorem add_comm (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm]",
        "axioms" => ["Nat.add_comm"]
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.confidence == 1.0
      assert result.details.proof_valid == true
      assert result.details.axioms_used == ["Nat.add_comm"]
    end

    test "rejects proof with missing axiom", %{state: state} do
      input = %{
        "theorem" => "theorem add_comm (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm]",
        "axioms" => []
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :failed
      assert result.details.proof_valid == false
      assert Enum.any?(result.details.proof_errors, &String.contains?(&1, "Missing axioms"))
    end

    test "validates proof with multiple axioms", %{state: state} do
      input = %{
        "theorem" => "theorem complex (a b : Nat) : a + b = b + a",
        "proof" => "by simp [Nat.add_comm, Nat.add_assoc]",
        "axioms" => ["Nat.add_comm", "Nat.add_assoc", "Nat.zero_add"]
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.axioms_used == ["Nat.add_comm", "Nat.add_assoc"]
    end
  end

  describe "validate/2 - type checking" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "accepts well-typed theorem", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.details.type_correct == true
      assert result.details.type_errors == []
    end

    test "detects unbound variable", %{state: state} do
      input = %{
        "theorem" => "theorem bad (x : Nat) : x = y",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.details.type_correct == false
      assert Enum.any?(result.details.type_errors, &String.contains?(&1, "Unbound variable"))
    end

    test "validates multi-argument theorem", %{state: state} do
      input = %{
        "theorem" => "theorem test (a b : Nat) : a + b = a + b",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.details.type_correct == true
      assert result.status == :validated
    end
  end

  describe "validate/2 - intro tactic" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "validates intro tactic", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by intro"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.proof_valid == true
    end
  end

  describe "validate/2 - apply tactic" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "validates apply tactic", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by apply [rfl]"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.axioms_used == ["rfl"]
    end
  end

  describe "validate/2 - execution metrics" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "includes execution time", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0
      assert result.execution_time_ms < 1000
    end

    test "includes proof steps count", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.details.proof_steps == 1
    end
  end

  describe "validate/2 - artifacts" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "includes formatted theorem", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.artifacts.theorem == "theorem test (x : Nat) : x = x"
    end

    test "includes formatted proof", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.artifacts.proof == "by refl"
    end
  end

  describe "health/0" do
    test "returns healthy status" do
      {:ok, health} = ReferenceLeanAdapter.health()

      assert health.status == :healthy
      assert is_integer(health.latency_ms)
      assert health.latency_ms > 0
      assert %DateTime{} = health.last_check
    end
  end

  describe "capabilities/0" do
    test "returns adapter capabilities" do
      {:ok, capabilities} = ReferenceLeanAdapter.capabilities()

      assert capabilities.type == :formal_proof
      assert :type_checking in capabilities.features
      assert :proof_validation in capabilities.features
      assert :axiom_verification in capabilities.features
      assert :tactic_evaluation in capabilities.features
      assert capabilities.max_complexity == :medium
      assert "theorem" in capabilities.supported_inputs
      assert "proof" in capabilities.supported_inputs
      assert "axioms" in capabilities.supported_inputs
    end
  end

  describe "error handling" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "handles invalid theorem syntax", %{state: state} do
      input = %{
        "theorem" => "invalid syntax!!!",
        "proof" => "by refl"
      }

      assert {:error, {:validation_error, _message}} =
               ReferenceLeanAdapter.validate(input, state)
    end

    test "handles invalid proof syntax", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "invalid proof"
      }

      assert {:error, {:validation_error, _message}} =
               ReferenceLeanAdapter.validate(input, state)
    end

    test "handles missing theorem", %{state: state} do
      input = %{
        "proof" => "by refl"
      }

      assert {:error, {:validation_error, message}} =
               ReferenceLeanAdapter.validate(input, state)

      assert message =~ "theorem is required"
    end

    test "handles missing proof", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x"
      }

      assert {:error, {:validation_error, message}} =
               ReferenceLeanAdapter.validate(input, state)

      assert message =~ "proof is required"
    end
  end

  describe "confidence calculation" do
    setup do
      {:ok, state} = ReferenceLeanAdapter.init([])
      %{state: state}
    end

    test "returns full confidence for valid proof", %{state: state} do
      input = %{
        "theorem" => "theorem test (x : Nat) : x = x",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.confidence == 1.0
    end

    test "reduces confidence for type errors", %{state: state} do
      input = %{
        "theorem" => "theorem bad (x : Nat) : x = y",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.confidence < 1.0
    end

    test "reduces confidence for proof errors", %{state: state} do
      input = %{
        "theorem" => "theorem test (x y : Nat) : x = y",
        "proof" => "by refl"
      }

      {:ok, result, _state} = ReferenceLeanAdapter.validate(input, state)

      assert result.confidence < 1.0
    end
  end
end
