defmodule PrismaticBifurcation.DecisionEnvelopeTest do
  @moduledoc """
  Unit tests for DecisionEnvelope core functionality.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.{Audit, Invariants, Validator}

  describe "new/1" do
    test "creates envelope with required fields" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      assert envelope.decision_type == :bifurcation_detected
      assert envelope.confidence == 0.85
      assert envelope.uncertainty == 0.10
      assert envelope.source == "Test.Module"
      assert envelope.version == 1
      assert envelope.sealed == false
      assert String.starts_with?(envelope.id, "dil_")
    end

    test "creates envelope with optional payload" do
      payload = %{type: :hopf, critical_parameter: 0.5}

      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          payload: payload
        )

      assert envelope.payload == payload
    end

    test "creates envelope with parent lineage" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          parent_ids: ["parent_1", "parent_2"]
        )

      assert envelope.parent_ids == ["parent_1", "parent_2"]
      assert envelope.lineage_depth == 2
    end

    test "records creation audit event" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      assert length(envelope.audit_events) == 1
      [event] = envelope.audit_events
      assert event.type == :created
    end
  end

  describe "validate/2" do
    test "validates correct envelope at L1" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      assert {:ok, validated} = DecisionEnvelope.validate(envelope, level: :l1)
      assert validated.validation_level == :l1
      assert validated.validated_at != nil
    end

    test "validates correct envelope at L2" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          payload: %{type: :hopf}
        )

      assert {:ok, validated} = DecisionEnvelope.validate(envelope, level: :l2)
      assert validated.validation_level == :l2
    end

    test "fails validation for out-of-bounds confidence" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        # Invalid
        confidence: 1.5,
        uncertainty: 0.10,
        source: "Test.Module",
        created_at: DateTime.utc_now()
      }

      assert {:error, violations} = DecisionEnvelope.validate(envelope)
      assert Enum.any?(violations, &(&1.invariant == :i1))
    end

    test "fails validation for epistemic cap violation" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        confidence: 0.7,
        # Sum > 1.0
        uncertainty: 0.5,
        source: "Test.Module",
        created_at: DateTime.utc_now()
      }

      assert {:error, violations} = DecisionEnvelope.validate(envelope)
      assert Enum.any?(violations, &(&1.invariant == :i3))
    end

    test "fails validation for invalid decision type" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :invalid_type,
        confidence: 0.5,
        uncertainty: 0.3,
        source: "Test.Module",
        created_at: DateTime.utc_now()
      }

      assert {:error, violations} = DecisionEnvelope.validate(envelope)
      assert Enum.any?(violations, &(&1.invariant == :i6))
    end
  end

  describe "seal/2" do
    test "seals envelope and sets published_at" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      assert {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert sealed.sealed == true
      assert sealed.published_at != nil
    end

    test "sealing generates signature when requested" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      assert {:ok, sealed} = DecisionEnvelope.seal(envelope, sign: true)
      assert sealed.signature != nil
      # SHA-256
      assert byte_size(sealed.signature) == 32
    end

    test "cannot seal already sealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert {:error, {:already_sealed, _}} = DecisionEnvelope.seal(sealed)
    end

    test "records seal audit event" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert Enum.any?(sealed.audit_events, &(&1.type == :sealed))
    end
  end

  describe "derive/2" do
    test "creates child envelope with parent lineage" do
      parent =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Parent.Module"
        )

      child =
        DecisionEnvelope.derive(parent,
          decision_type: :epistemic_shift,
          confidence: 0.7,
          uncertainty: 0.2,
          source: "Child.Module"
        )

      assert child.parent_ids == [parent.id]
      assert child.lineage_depth == 1
    end

    test "creates child from multiple parents" do
      parent1 =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Parent1.Module"
        )

      parent2 =
        DecisionEnvelope.new(
          decision_type: :state_change,
          confidence: 0.9,
          uncertainty: 0.05,
          source: "Parent2.Module"
        )

      child =
        DecisionEnvelope.derive([parent1, parent2],
          decision_type: :trajectory_analysis,
          confidence: 0.75,
          uncertainty: 0.15,
          source: "Child.Module"
        )

      assert length(child.parent_ids) == 2
      assert parent1.id in child.parent_ids
      assert parent2.id in child.parent_ids
    end
  end

  describe "increment_version/1" do
    test "increments version on unsealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      assert envelope.version == 1
      {:ok, updated} = DecisionEnvelope.increment_version(envelope)
      assert updated.version == 2
    end

    test "cannot increment version on sealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert {:error, :cannot_modify_sealed_envelope} = DecisionEnvelope.increment_version(sealed)
    end
  end

  describe "update_payload/2" do
    test "updates payload on unsealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          payload: %{initial: true}
        )

      new_payload = %{updated: true, type: :hopf}
      {:ok, updated} = DecisionEnvelope.update_payload(envelope, new_payload)
      assert updated.payload == new_payload
    end

    test "cannot update payload on sealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert {:error, :cannot_modify_sealed_envelope} = DecisionEnvelope.update_payload(sealed, %{})
    end
  end

  describe "update_confidence/3" do
    test "updates confidence and uncertainty on unsealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, updated} = DecisionEnvelope.update_confidence(envelope, 0.9, 0.05)
      assert updated.confidence == 0.9
      assert updated.uncertainty == 0.05
    end

    test "cannot update confidence on sealed envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, sealed} = DecisionEnvelope.seal(envelope)
      assert {:error, :cannot_modify_sealed_envelope} = DecisionEnvelope.update_confidence(sealed, 0.9, 0.05)
    end
  end

  describe "add_evidence/3" do
    test "adds evidence to envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, updated} = DecisionEnvelope.add_evidence(envelope, :eigenvalues, [0.0, 0.5])
      assert updated.evidence[:eigenvalues] == [0.0, 0.5]
    end
  end

  describe "add_uncertainty_source/2" do
    test "adds uncertainty source to envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module"
        )

      {:ok, updated} = DecisionEnvelope.add_uncertainty_source(envelope, "measurement_noise")
      assert "measurement_noise" in updated.uncertainty_sources
    end
  end

  describe "to_map/1 and from_map/1" do
    test "serializes and deserializes envelope" do
      original =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          payload: %{type: :hopf}
        )

      serialized = DecisionEnvelope.to_map(original)
      assert is_map(serialized)
      assert is_binary(serialized.created_at)

      {:ok, deserialized} = DecisionEnvelope.from_map(serialized)
      assert deserialized.id == original.id
      assert deserialized.decision_type == original.decision_type
      assert deserialized.confidence == original.confidence
    end
  end

  describe "valid?/2" do
    test "returns true for valid envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          # Required for bifurcation_detected
          payload: %{type: :hopf}
        )

      assert DecisionEnvelope.valid?(envelope)
    end

    test "returns false for invalid envelope" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        # Invalid
        confidence: 1.5,
        uncertainty: 0.10,
        source: "Test.Module",
        created_at: DateTime.utc_now()
      }

      refute DecisionEnvelope.valid?(envelope)
    end
  end

  describe "violations/2" do
    test "returns empty list for valid envelope" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          # Required for bifurcation_detected
          payload: %{type: :hopf}
        )

      assert DecisionEnvelope.violations(envelope) == []
    end

    test "returns violations for invalid envelope" do
      envelope = %DecisionEnvelope{
        id: "test_id",
        decision_type: :bifurcation_detected,
        confidence: 1.5,
        uncertainty: 0.10,
        source: "Test.Module",
        created_at: DateTime.utc_now()
      }

      violations = DecisionEnvelope.violations(envelope)
      assert violations != []
    end
  end
end
