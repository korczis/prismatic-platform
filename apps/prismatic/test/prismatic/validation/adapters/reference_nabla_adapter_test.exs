defmodule Prismatic.Validation.Adapters.ReferenceNablaAdapterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Validation.Adapters.ReferenceNablaAdapter

  describe "init/1" do
    test "initializes with empty claims and evidence" do
      {:ok, state} = ReferenceNablaAdapter.init([])

      assert state.claims == []
      assert state.evidence == []
      assert is_map(state.config)
    end

    test "initializes with custom config" do
      {:ok, state} = ReferenceNablaAdapter.init(min_evidence: 2)

      assert state.config == %{min_evidence: 2}
    end
  end

  describe "validate/2 - knowledge claims" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "validates valid knowledge claim", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["evidence1", "evidence2", "evidence3"],
        "belief_strength" => 0.95,
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.epistemic_valid == true
      assert result.details.belief_justified == true
      assert result.details.evidence_quality == :high
      assert result.details.modality == :knows
    end

    test "rejects knowledge claim with insufficient evidence", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => [],
        "belief_strength" => 0.95,
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :failed
      assert result.details.epistemic_valid == false
      assert Enum.any?(result.details.errors, &String.contains?(&1, "requires high evidence"))
    end

    test "rejects knowledge claim with low belief strength", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["evidence1", "evidence2"],
        "belief_strength" => 0.5,
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :failed
      assert Enum.any?(result.details.errors, &String.contains?(&1, "belief strength >= 0.8"))
    end

    test "rejects knowledge claim without justification", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["evidence1", "evidence2"],
        "belief_strength" => 0.95,
        "justification" => "none"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :failed
      assert result.details.belief_justified == false

      assert Enum.any?(
               result.details.errors,
               &String.contains?(&1, "requires proper justification")
             )
    end
  end

  describe "validate/2 - belief claims" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "validates valid belief claim", %{state: state} do
      input = %{
        "claim" => "Bob believes that the sky is blue",
        "evidence" => ["observation"],
        "belief_strength" => 0.7,
        "justification" => "moderate"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.epistemic_valid == true
      assert result.details.modality == :believes
    end

    test "rejects belief claim with insufficient strength", %{state: state} do
      input = %{
        "claim" => "Bob believes that Q",
        "evidence" => ["weak_evidence"],
        "belief_strength" => 0.3
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :failed
      assert Enum.any?(result.details.errors, &String.contains?(&1, "belief strength >= 0.5"))
    end

    test "validates belief with medium evidence quality", %{state: state} do
      input = %{
        "claim" => "Bob believes that R",
        "evidence" => ["evidence1", "evidence2"],
        "belief_strength" => 0.6
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.evidence_quality == :medium
    end
  end

  describe "validate/2 - doubt claims" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "validates valid doubt claim", %{state: state} do
      input = %{
        "claim" => "Carol doubts that S",
        "evidence" => ["contradictory_evidence"],
        "belief_strength" => 0.3
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :validated
      assert result.details.epistemic_valid == true
      assert result.details.modality == :doubts
    end

    test "rejects doubt claim with high belief strength", %{state: state} do
      input = %{
        "claim" => "Carol doubts that T",
        "evidence" => ["evidence"],
        "belief_strength" => 0.8
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.status == :failed
      assert Enum.any?(result.details.errors, &String.contains?(&1, "belief strength <= 0.5"))
    end
  end

  describe "validate/2 - default values" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "uses default belief strength of 1.0", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["e1", "e2", "e3"],
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.artifacts.belief_strength == 1.0
    end

    test "uses default justification of 'none'", %{state: state} do
      input = %{
        "claim" => "Bob believes that Q",
        "evidence" => ["e1"],
        "belief_strength" => 0.6
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.artifacts.justification == "none"
    end

    test "uses empty evidence list by default", %{state: state} do
      input = %{
        "claim" => "Carol doubts that R",
        "belief_strength" => 0.4
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.artifacts.evidence == []
      assert result.details.evidence_quality == :none
    end
  end

  describe "validate/2 - confidence calculation" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "high confidence for strong evidence and justification", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["e1", "e2", "e3"],
        "belief_strength" => 0.95,
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.confidence >= 0.9
    end

    test "reduced confidence for medium evidence quality", %{state: state} do
      input = %{
        "claim" => "Bob believes that Q",
        "evidence" => ["e1", "e2"],
        "belief_strength" => 0.8,
        "justification" => "moderate"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.confidence < result.artifacts.belief_strength
    end

    test "reduced confidence for no justification", %{state: state} do
      input = %{
        "claim" => "Carol believes that R",
        "evidence" => ["e1", "e2", "e3"],
        "belief_strength" => 0.9,
        "justification" => "none"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.confidence < result.artifacts.belief_strength
    end
  end

  describe "validate/2 - execution metrics" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "includes execution time", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["e1", "e2"],
        "belief_strength" => 0.9,
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert is_integer(result.execution_time_ms)
      assert result.execution_time_ms >= 0
      assert result.execution_time_ms < 1000
    end
  end

  describe "validate/2 - artifacts" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "includes formatted claim", %{state: state} do
      input = %{
        "claim" => "Alice knows that P",
        "evidence" => ["e1"],
        "belief_strength" => 0.9,
        "justification" => "strong"
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.artifacts.claim == "Alice knows that P"
    end

    test "includes evidence list", %{state: state} do
      input = %{
        "claim" => "Bob believes that Q",
        "evidence" => ["e1", "e2"],
        "belief_strength" => 0.7
      }

      {:ok, result, _state} = ReferenceNablaAdapter.validate(input, state)

      assert result.artifacts.evidence == ["e1", "e2"]
    end
  end

  describe "health/0" do
    test "returns healthy status" do
      {:ok, health} = ReferenceNablaAdapter.health()

      assert health.status == :healthy
      assert is_integer(health.latency_ms)
      assert health.latency_ms > 0
      assert %DateTime{} = health.last_check
    end
  end

  describe "capabilities/0" do
    test "returns adapter capabilities" do
      {:ok, capabilities} = ReferenceNablaAdapter.capabilities()

      assert capabilities.type == :epistemic_validation
      assert :belief_assessment in capabilities.features
      assert :evidence_evaluation in capabilities.features
      assert :knowledge_validation in capabilities.features
      assert :modality_checking in capabilities.features
      assert capabilities.max_complexity == :medium
      assert "claim" in capabilities.supported_inputs
      assert "evidence" in capabilities.supported_inputs
      assert "belief_strength" in capabilities.supported_inputs
      assert "justification" in capabilities.supported_inputs
    end
  end

  describe "error handling" do
    setup do
      {:ok, state} = ReferenceNablaAdapter.init([])
      %{state: state}
    end

    test "handles invalid claim syntax", %{state: state} do
      input = %{
        "claim" => "invalid syntax!!!",
        "evidence" => ["e1"]
      }

      assert {:error, {:validation_error, _message}} =
               ReferenceNablaAdapter.validate(input, state)
    end

    test "handles missing claim", %{state: state} do
      input = %{
        "evidence" => ["e1"]
      }

      assert {:error, {:validation_error, message}} =
               ReferenceNablaAdapter.validate(input, state)

      assert message =~ "claim is required"
    end
  end
end
