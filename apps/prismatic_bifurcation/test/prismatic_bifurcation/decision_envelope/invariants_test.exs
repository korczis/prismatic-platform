defmodule PrismaticBifurcation.DecisionEnvelope.InvariantsTest do
  @moduledoc """
  Unit tests for DecisionEnvelope Invariants (I1-I14).
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.Invariants

  # Helper to create a valid base envelope
  defp valid_envelope do
    DecisionEnvelope.new(
      decision_type: :bifurcation_detected,
      confidence: 0.85,
      uncertainty: 0.10,
      source: "Test.Module",
      payload: %{type: :hopf}
    )
  end

  describe "I1: Confidence Bounds" do
    test "passes for valid confidence in [0, 1]" do
      for conf <- [0.0, 0.5, 1.0] do
        envelope = %{valid_envelope() | confidence: conf}
        assert :ok = Invariants.check_invariant(:i1, envelope)
      end
    end

    test "fails for confidence < 0" do
      envelope = %{valid_envelope() | confidence: -0.1}
      assert {:violation, v} = Invariants.check_invariant(:i1, envelope)
      assert v.invariant == :i1
      assert v.severity == :error
    end

    test "fails for confidence > 1" do
      envelope = %{valid_envelope() | confidence: 1.5}
      assert {:violation, v} = Invariants.check_invariant(:i1, envelope)
      assert v.invariant == :i1
    end
  end

  describe "I2: Uncertainty Bounds" do
    test "passes for valid uncertainty in [0, 1]" do
      for unc <- [0.0, 0.5, 1.0] do
        envelope = %{valid_envelope() | uncertainty: unc}
        assert :ok = Invariants.check_invariant(:i2, envelope)
      end
    end

    test "fails for uncertainty < 0" do
      envelope = %{valid_envelope() | uncertainty: -0.1}
      assert {:violation, v} = Invariants.check_invariant(:i2, envelope)
      assert v.invariant == :i2
    end

    test "fails for uncertainty > 1" do
      envelope = %{valid_envelope() | uncertainty: 1.5}
      assert {:violation, v} = Invariants.check_invariant(:i2, envelope)
      assert v.invariant == :i2
    end
  end

  describe "I3: Epistemic Cap (Confidence + Uncertainty)" do
    test "passes when sum <= 1.0" do
      envelope = %{valid_envelope() | confidence: 0.6, uncertainty: 0.4}
      assert :ok = Invariants.check_invariant(:i3, envelope)
    end

    test "passes when sum == 1.0" do
      envelope = %{valid_envelope() | confidence: 0.7, uncertainty: 0.3}
      assert :ok = Invariants.check_invariant(:i3, envelope)
    end

    test "fails when sum > 1.0" do
      envelope = %{valid_envelope() | confidence: 0.7, uncertainty: 0.5}
      assert {:violation, v} = Invariants.check_invariant(:i3, envelope)
      assert v.invariant == :i3
      assert v.context.sum == 1.2
    end
  end

  describe "I4: Temporal Ordering" do
    test "passes with nil timestamps" do
      envelope = valid_envelope()
      assert :ok = Invariants.check_invariant(:i4, envelope)
    end

    test "passes with correct ordering" do
      now = DateTime.utc_now()
      later = DateTime.add(now, 60, :second)
      even_later = DateTime.add(now, 120, :second)

      envelope = %{
        valid_envelope()
        | created_at: now,
          validated_at: later,
          published_at: even_later
      }

      assert :ok = Invariants.check_invariant(:i4, envelope)
    end

    test "fails when validated_at before created_at" do
      now = DateTime.utc_now()
      earlier = DateTime.add(now, -60, :second)

      envelope = %{
        valid_envelope()
        | created_at: now,
          validated_at: earlier
      }

      assert {:violation, v} = Invariants.check_invariant(:i4, envelope)
      assert v.invariant == :i4
    end
  end

  describe "I5: Source Provenance" do
    test "passes with non-empty source" do
      envelope = valid_envelope()
      assert :ok = Invariants.check_invariant(:i5, envelope)
    end

    test "fails with empty source" do
      envelope = %{valid_envelope() | source: ""}
      assert {:violation, v} = Invariants.check_invariant(:i5, envelope)
      assert v.invariant == :i5
    end

    test "fails with nil source" do
      envelope = %{valid_envelope() | source: nil}
      assert {:violation, v} = Invariants.check_invariant(:i5, envelope)
      assert v.invariant == :i5
    end
  end

  describe "I6: Decision Type Valid" do
    test "passes for all valid decision types" do
      valid_types = [
        :bifurcation_detected,
        :epistemic_shift,
        :trajectory_analysis,
        :state_change,
        :weak_signal,
        :stability_assessment,
        :uncertainty_propagation,
        :no_decision,
        :veto,
        :halt
      ]

      for type <- valid_types do
        envelope = %{valid_envelope() | decision_type: type}
        assert :ok = Invariants.check_invariant(:i6, envelope)
      end
    end

    test "fails for invalid decision type" do
      envelope = %{valid_envelope() | decision_type: :invalid_type}
      assert {:violation, v} = Invariants.check_invariant(:i6, envelope)
      assert v.invariant == :i6
    end
  end

  describe "I7: Payload Presence" do
    test "passes for no_decision without payload" do
      envelope = %{valid_envelope() | decision_type: :no_decision, payload: nil}
      assert :ok = Invariants.check_invariant(:i7, envelope)
    end

    test "passes for bifurcation_detected with payload" do
      envelope = valid_envelope()  # Has payload by default
      assert :ok = Invariants.check_invariant(:i7, envelope)
    end

    test "fails for bifurcation_detected without payload" do
      envelope = %{valid_envelope() | payload: nil}
      assert {:violation, v} = Invariants.check_invariant(:i7, envelope)
      assert v.invariant == :i7
    end
  end

  describe "I8: Lineage Chain" do
    test "passes with empty parent_ids" do
      envelope = valid_envelope()
      assert :ok = Invariants.check_invariant(:i8, envelope)
    end

    test "passes with valid parent_ids" do
      envelope = %{valid_envelope() | parent_ids: ["id1", "id2"], lineage_depth: 2}
      assert :ok = Invariants.check_invariant(:i8, envelope)
    end

    test "fails with non-string parent_ids" do
      envelope = %{valid_envelope() | parent_ids: [:atom_id]}
      assert {:violation, v} = Invariants.check_invariant(:i8, envelope)
      assert v.invariant == :i8
    end

    test "fails with negative lineage_depth" do
      envelope = %{valid_envelope() | lineage_depth: -1}
      assert {:violation, v} = Invariants.check_invariant(:i8, envelope)
      assert v.invariant == :i8
    end
  end

  describe "I9: Semantic Consistency" do
    test "passes when payload matches decision type" do
      envelope = %{
        valid_envelope()
        | decision_type: :bifurcation_detected,
          payload: %{type: :hopf}
      }

      assert :ok = Invariants.check_invariant(:i9, envelope)
    end

    test "warns when payload missing expected keys" do
      envelope = %{
        valid_envelope()
        | decision_type: :bifurcation_detected,
          payload: %{unrelated: true}  # Missing :type or :bifurcation_type
      }

      assert {:violation, v} = Invariants.check_invariant(:i9, envelope)
      assert v.invariant == :i9
      assert v.severity == :warning
    end
  end

  describe "I10: Evidence Support" do
    test "passes for high confidence with evidence" do
      envelope = %{valid_envelope() | confidence: 0.9, evidence: %{proof: true}}
      assert :ok = Invariants.check_invariant(:i10, envelope)
    end

    test "passes for low confidence without evidence" do
      envelope = %{valid_envelope() | confidence: 0.5, evidence: %{}}
      assert :ok = Invariants.check_invariant(:i10, envelope)
    end

    test "warns for high confidence without evidence" do
      envelope = %{valid_envelope() | confidence: 0.9, evidence: %{}}
      assert {:violation, v} = Invariants.check_invariant(:i10, envelope)
      assert v.invariant == :i10
      assert v.severity == :warning
    end
  end

  describe "I11: Uncertainty Sourced" do
    test "passes for high uncertainty with sources" do
      envelope = %{
        valid_envelope()
        | uncertainty: 0.4,
          uncertainty_sources: ["measurement_noise"]
      }

      assert :ok = Invariants.check_invariant(:i11, envelope)
    end

    test "passes for low uncertainty without sources" do
      envelope = %{valid_envelope() | uncertainty: 0.1, uncertainty_sources: []}
      assert :ok = Invariants.check_invariant(:i11, envelope)
    end

    test "warns for high uncertainty without sources" do
      envelope = %{valid_envelope() | uncertainty: 0.4, uncertainty_sources: []}
      assert {:violation, v} = Invariants.check_invariant(:i11, envelope)
      assert v.invariant == :i11
      assert v.severity == :warning
    end
  end

  describe "I12: Version Monotonicity" do
    test "passes for positive version" do
      envelope = valid_envelope()
      assert :ok = Invariants.check_invariant(:i12, envelope)
    end

    test "fails for version 0" do
      envelope = %{valid_envelope() | version: 0}
      assert {:violation, v} = Invariants.check_invariant(:i12, envelope)
      assert v.invariant == :i12
    end

    test "fails for negative version" do
      envelope = %{valid_envelope() | version: -1}
      assert {:violation, v} = Invariants.check_invariant(:i12, envelope)
      assert v.invariant == :i12
    end
  end

  describe "I13: Signature Valid" do
    test "passes for unsealed envelope" do
      envelope = valid_envelope()
      assert :ok = Invariants.check_invariant(:i13, envelope)
    end

    test "passes for sealed without signature" do
      {:ok, sealed} = DecisionEnvelope.seal(valid_envelope())
      assert :ok = Invariants.check_invariant(:i13, sealed)
    end

    test "passes for sealed with valid signature" do
      {:ok, sealed} = DecisionEnvelope.seal(valid_envelope(), sign: true)
      assert :ok = Invariants.check_invariant(:i13, sealed)
    end

    test "fails for sealed with invalid signature size" do
      {:ok, sealed} = DecisionEnvelope.seal(valid_envelope())
      envelope = %{sealed | signature: <<1, 2, 3>>}  # Wrong size
      assert {:violation, v} = Invariants.check_invariant(:i13, envelope)
      assert v.invariant == :i13
    end
  end

  describe "I14: Immutability Post-Seal" do
    test "passes for unsealed envelope" do
      envelope = valid_envelope()
      assert :ok = Invariants.check_invariant(:i14, envelope)
    end

    test "passes for sealed envelope with published_at" do
      {:ok, sealed} = DecisionEnvelope.seal(valid_envelope())
      assert :ok = Invariants.check_invariant(:i14, sealed)
    end

    test "fails for sealed envelope without published_at" do
      envelope = %{valid_envelope() | sealed: true, published_at: nil}
      assert {:violation, v} = Invariants.check_invariant(:i14, envelope)
      assert v.invariant == :i14
    end
  end

  describe "check_all/2" do
    test "returns empty list for valid envelope" do
      envelope = valid_envelope()
      assert Invariants.check_all(envelope) == []
    end

    test "returns all violations for invalid envelope" do
      envelope = %{
        valid_envelope()
        | confidence: 1.5,  # I1 violation
          uncertainty: -0.1,  # I2 violation
          source: ""  # I5 violation
      }

      violations = Invariants.check_all(envelope)
      invariant_ids = Enum.map(violations, & &1.invariant)

      assert :i1 in invariant_ids
      assert :i2 in invariant_ids
      assert :i5 in invariant_ids
    end
  end

  describe "invariants_for_level/1" do
    test "L1 includes basic invariants" do
      l1 = Invariants.invariants_for_level(:l1)
      assert :i1 in l1
      assert :i2 in l1
      assert :i5 in l1
      assert :i6 in l1
      refute :i9 in l1  # Semantic is L3
    end

    test "L2 includes L1 plus structural" do
      l2 = Invariants.invariants_for_level(:l2)
      assert :i1 in l2  # From L1
      assert :i3 in l2  # L2 addition
      assert :i4 in l2  # L2 addition
      refute :i9 in l2  # Semantic is L3
    end

    test "L3 includes L2 plus semantic" do
      l3 = Invariants.invariants_for_level(:l3)
      assert :i3 in l3  # From L2
      assert :i9 in l3  # L3 addition
      assert :i10 in l3  # L3 addition
    end

    test "L4 includes all invariants" do
      l4 = Invariants.invariants_for_level(:l4)
      assert length(l4) == 14
      assert :i14 in l4
    end
  end

  describe "definition/1" do
    test "returns definition for all invariants" do
      for id <- Invariants.all_ids() do
        def = Invariants.definition(id)
        assert is_map(def)
        assert Map.has_key?(def, :name)
        assert Map.has_key?(def, :description)
        assert Map.has_key?(def, :severity)
      end
    end
  end
end
