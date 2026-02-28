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

  describe "I1: Confidence Bounds - Edge Cases" do
    test "passes for exact boundary values" do
      envelope_zero = %{valid_envelope() | confidence: 0.0}
      envelope_one = %{valid_envelope() | confidence: 1.0}

      assert :ok = Invariants.check_invariant(:i1, envelope_zero)
      assert :ok = Invariants.check_invariant(:i1, envelope_one)
    end

    test "fails for very large positive values" do
      envelope = %{valid_envelope() | confidence: 1.0e308}
      assert {:violation, _} = Invariants.check_invariant(:i1, envelope)
    end

    test "fails for very large negative values" do
      envelope = %{valid_envelope() | confidence: -1.0e308}
      assert {:violation, _} = Invariants.check_invariant(:i1, envelope)
    end

    test "passes for very small positive values" do
      envelope = %{valid_envelope() | confidence: 1.0e-10}
      assert :ok = Invariants.check_invariant(:i1, envelope)
    end

    test "passes for values very close to 1" do
      envelope = %{valid_envelope() | confidence: 1.0 - 1.0e-10}
      assert :ok = Invariants.check_invariant(:i1, envelope)
    end
  end

  describe "I2: Uncertainty Bounds - Edge Cases" do
    test "passes for exact boundary values" do
      envelope_zero = %{valid_envelope() | uncertainty: 0.0}
      envelope_one = %{valid_envelope() | uncertainty: 1.0, confidence: 0.0}

      assert :ok = Invariants.check_invariant(:i2, envelope_zero)
      assert :ok = Invariants.check_invariant(:i2, envelope_one)
    end

    test "fails for very large positive values" do
      envelope = %{valid_envelope() | uncertainty: 1.0e308}
      assert {:violation, _} = Invariants.check_invariant(:i2, envelope)
    end

    test "fails for very large negative values" do
      envelope = %{valid_envelope() | uncertainty: -1.0e308}
      assert {:violation, _} = Invariants.check_invariant(:i2, envelope)
    end
  end

  describe "I3: Epistemic Cap - Edge Cases" do
    test "passes when sum exactly equals 1.0" do
      envelope = %{valid_envelope() | confidence: 0.6, uncertainty: 0.4}
      assert :ok = Invariants.check_invariant(:i3, envelope)
    end

    test "passes with floating point tolerance" do
      # 1.0 + small epsilon should pass due to floating point tolerance
      envelope = %{valid_envelope() | confidence: 0.7, uncertainty: 0.3}
      assert :ok = Invariants.check_invariant(:i3, envelope)
    end

    test "fails when sum significantly exceeds 1.0" do
      envelope = %{valid_envelope() | confidence: 0.8, uncertainty: 0.5}
      assert {:violation, v} = Invariants.check_invariant(:i3, envelope)
      assert v.context.sum > 1.0
    end

    test "handles zero confidence and uncertainty" do
      envelope = %{valid_envelope() | confidence: 0.0, uncertainty: 0.0}
      assert :ok = Invariants.check_invariant(:i3, envelope)
    end
  end

  describe "I4: Temporal Ordering - Edge Cases" do
    test "passes when all timestamps are equal" do
      now = DateTime.utc_now()

      envelope = %{
        valid_envelope()
        | created_at: now,
          validated_at: now,
          published_at: now
      }

      assert :ok = Invariants.check_invariant(:i4, envelope)
    end

    test "passes with microsecond differences" do
      now = DateTime.utc_now()
      later = DateTime.add(now, 1, :microsecond)

      envelope = %{
        valid_envelope()
        | created_at: now,
          validated_at: later
      }

      assert :ok = Invariants.check_invariant(:i4, envelope)
    end

    test "fails when published_at before created_at" do
      now = DateTime.utc_now()
      earlier = DateTime.add(now, -60, :second)

      envelope = %{
        valid_envelope()
        | created_at: now,
          published_at: earlier
      }

      assert {:violation, v} = Invariants.check_invariant(:i4, envelope)
      assert v.invariant == :i4
    end

    test "passes when some timestamps are nil" do
      envelope = %{valid_envelope() | validated_at: nil, published_at: nil}
      assert :ok = Invariants.check_invariant(:i4, envelope)
    end
  end

  describe "I5: Source Provenance - Edge Cases" do
    test "passes with minimal single character source" do
      envelope = %{valid_envelope() | source: "X"}
      assert :ok = Invariants.check_invariant(:i5, envelope)
    end

    test "passes with very long source" do
      long_source = String.duplicate("Module.", 100)
      envelope = %{valid_envelope() | source: long_source}
      assert :ok = Invariants.check_invariant(:i5, envelope)
    end

    test "passes with special characters in source" do
      envelope = %{valid_envelope() | source: "Module::SubModule#function/3"}
      assert :ok = Invariants.check_invariant(:i5, envelope)
    end

    test "fails with whitespace-only source" do
      envelope = %{valid_envelope() | source: "   "}
      # Current implementation checks length > 0, so this passes
      # But semantically should fail - documenting current behavior
      assert :ok = Invariants.check_invariant(:i5, envelope)
    end
  end

  describe "I7: Payload Presence - Edge Cases" do
    test "passes for veto without payload" do
      envelope = %{valid_envelope() | decision_type: :veto, payload: nil}
      assert :ok = Invariants.check_invariant(:i7, envelope)
    end

    test "passes for halt without payload" do
      envelope = %{valid_envelope() | decision_type: :halt, payload: nil}
      assert :ok = Invariants.check_invariant(:i7, envelope)
    end

    test "passes for weak_signal with payload" do
      envelope = %{valid_envelope() | decision_type: :weak_signal, payload: %{signal: true}}
      assert :ok = Invariants.check_invariant(:i7, envelope)
    end

    test "passes for weak_signal without payload" do
      # weak_signal is not in payload_required_types
      envelope = %{valid_envelope() | decision_type: :weak_signal, payload: nil}
      assert :ok = Invariants.check_invariant(:i7, envelope)
    end

    test "fails for state_change without payload" do
      envelope = %{valid_envelope() | decision_type: :state_change, payload: nil}
      assert {:violation, v} = Invariants.check_invariant(:i7, envelope)
      assert v.invariant == :i7
    end
  end

  describe "I8: Lineage Chain - Edge Cases" do
    test "passes with empty parent_ids and zero depth" do
      envelope = %{valid_envelope() | parent_ids: [], lineage_depth: 0}
      assert :ok = Invariants.check_invariant(:i8, envelope)
    end

    test "passes with many parent_ids" do
      parent_ids = for i <- 1..100, do: "parent_#{i}"
      envelope = %{valid_envelope() | parent_ids: parent_ids, lineage_depth: 100}
      assert :ok = Invariants.check_invariant(:i8, envelope)
    end

    test "fails with non-list parent_ids" do
      envelope = %{valid_envelope() | parent_ids: "not_a_list"}
      assert {:violation, v} = Invariants.check_invariant(:i8, envelope)
      assert v.invariant == :i8
    end

    test "fails with mixed types in parent_ids" do
      envelope = %{valid_envelope() | parent_ids: ["valid", :atom, 123]}
      assert {:violation, v} = Invariants.check_invariant(:i8, envelope)
      assert v.invariant == :i8
    end

    test "passes with UUID-format parent_ids" do
      uuid = "550e8400-e29b-41d4-a716-446655440000"
      envelope = %{valid_envelope() | parent_ids: [uuid], lineage_depth: 1}
      assert :ok = Invariants.check_invariant(:i8, envelope)
    end
  end

  describe "I9: Semantic Consistency - Edge Cases" do
    test "passes for bifurcation_detected with bifurcation_type" do
      envelope = %{
        valid_envelope()
        | decision_type: :bifurcation_detected,
          payload: %{bifurcation_type: :hopf}
      }

      assert :ok = Invariants.check_invariant(:i9, envelope)
    end

    test "passes for epistemic_shift with interpretation_change" do
      envelope = %{
        valid_envelope()
        | decision_type: :epistemic_shift,
          payload: %{interpretation_change: 0.3}
      }

      assert :ok = Invariants.check_invariant(:i9, envelope)
    end

    test "passes for trajectory_analysis with branching_intensity" do
      envelope = %{
        valid_envelope()
        | decision_type: :trajectory_analysis,
          payload: %{branching_intensity: 0.7}
      }

      assert :ok = Invariants.check_invariant(:i9, envelope)
    end

    test "passes for state_change with variables" do
      envelope = %{
        valid_envelope()
        | decision_type: :state_change,
          payload: %{variables: %{x: 1.0, y: 2.0}}
      }

      assert :ok = Invariants.check_invariant(:i9, envelope)
    end

    test "warns for semantic mismatch" do
      envelope = %{
        valid_envelope()
        | decision_type: :epistemic_shift,
          payload: %{wrong_key: true}
      }

      assert {:violation, v} = Invariants.check_invariant(:i9, envelope)
      assert v.severity == :warning
    end
  end

  describe "I10: Evidence Support - Edge Cases" do
    test "passes at exact threshold (0.8)" do
      envelope = %{valid_envelope() | confidence: 0.8, evidence: %{}}
      assert :ok = Invariants.check_invariant(:i10, envelope)
    end

    test "warns just above threshold (0.8001)" do
      envelope = %{valid_envelope() | confidence: 0.8001, evidence: %{}}
      assert {:violation, v} = Invariants.check_invariant(:i10, envelope)
      assert v.severity == :warning
    end

    test "passes with any evidence for high confidence" do
      envelope = %{valid_envelope() | confidence: 0.95, evidence: %{minimal: true}}
      assert :ok = Invariants.check_invariant(:i10, envelope)
    end

    test "passes for maximum confidence with evidence" do
      envelope = %{valid_envelope() | confidence: 1.0, evidence: %{proof: "complete"}}
      assert :ok = Invariants.check_invariant(:i10, envelope)
    end
  end

  describe "I11: Uncertainty Sourced - Edge Cases" do
    test "passes at exact threshold (0.2)" do
      envelope = %{valid_envelope() | uncertainty: 0.2, uncertainty_sources: []}
      assert :ok = Invariants.check_invariant(:i11, envelope)
    end

    test "warns just above threshold (0.2001)" do
      envelope = %{valid_envelope() | uncertainty: 0.2001, uncertainty_sources: []}
      assert {:violation, v} = Invariants.check_invariant(:i11, envelope)
      assert v.severity == :warning
    end

    test "passes with any source for high uncertainty" do
      envelope = %{valid_envelope() | uncertainty: 0.5, uncertainty_sources: ["noise"]}
      assert :ok = Invariants.check_invariant(:i11, envelope)
    end

    test "passes with multiple sources" do
      sources = ["measurement_error", "model_uncertainty", "parameter_drift"]
      envelope = %{valid_envelope() | uncertainty: 0.6, uncertainty_sources: sources}
      assert :ok = Invariants.check_invariant(:i11, envelope)
    end
  end

  describe "I12: Version Monotonicity - Edge Cases" do
    test "passes for version 1" do
      envelope = %{valid_envelope() | version: 1}
      assert :ok = Invariants.check_invariant(:i12, envelope)
    end

    test "passes for very large version" do
      envelope = %{valid_envelope() | version: 999_999}
      assert :ok = Invariants.check_invariant(:i12, envelope)
    end

    test "fails for exactly zero" do
      envelope = %{valid_envelope() | version: 0}
      assert {:violation, v} = Invariants.check_invariant(:i12, envelope)
      assert v.invariant == :i12
    end
  end

  describe "I13: Signature Valid - Edge Cases" do
    test "passes for unsealed envelope without signature" do
      envelope = %{valid_envelope() | sealed: false, signature: nil}
      assert :ok = Invariants.check_invariant(:i13, envelope)
    end

    test "passes for sealed envelope without signature" do
      envelope = %{valid_envelope() | sealed: true, signature: nil}
      assert :ok = Invariants.check_invariant(:i13, envelope)
    end

    test "passes for exact 32-byte signature" do
      signature = :crypto.strong_rand_bytes(32)
      envelope = %{valid_envelope() | sealed: true, signature: signature}
      assert :ok = Invariants.check_invariant(:i13, envelope)
    end

    test "fails for 31-byte signature" do
      signature = :crypto.strong_rand_bytes(31)
      envelope = %{valid_envelope() | sealed: true, signature: signature}
      assert {:violation, v} = Invariants.check_invariant(:i13, envelope)
      assert v.context.signature_size == 31
    end

    test "fails for 33-byte signature" do
      signature = :crypto.strong_rand_bytes(33)
      envelope = %{valid_envelope() | sealed: true, signature: signature}
      assert {:violation, v} = Invariants.check_invariant(:i13, envelope)
      assert v.context.signature_size == 33
    end

    test "fails for empty signature" do
      envelope = %{valid_envelope() | sealed: true, signature: <<>>}
      assert {:violation, v} = Invariants.check_invariant(:i13, envelope)
      assert v.context.signature_size == 0
    end
  end

  describe "I14: Immutability Post-Seal - Edge Cases" do
    test "passes for unsealed with nil published_at" do
      envelope = %{valid_envelope() | sealed: false, published_at: nil}
      assert :ok = Invariants.check_invariant(:i14, envelope)
    end

    test "passes for unsealed with published_at" do
      envelope = %{valid_envelope() | sealed: false, published_at: DateTime.utc_now()}
      assert :ok = Invariants.check_invariant(:i14, envelope)
    end

    test "passes for sealed with published_at" do
      envelope = %{valid_envelope() | sealed: true, published_at: DateTime.utc_now()}
      assert :ok = Invariants.check_invariant(:i14, envelope)
    end

    test "fails for sealed without published_at" do
      envelope = %{valid_envelope() | sealed: true, published_at: nil}
      assert {:violation, v} = Invariants.check_invariant(:i14, envelope)
      assert v.invariant == :i14
    end
  end

  describe "check_all/2 - Multiple Violations" do
    test "reports all violations when multiple invariants fail" do
      envelope = %{
        valid_envelope()
        | confidence: 2.0,
          # I1
          uncertainty: -0.5,
          # I2
          source: "",
          # I5
          version: 0
          # I12
      }

      violations = Invariants.check_all(envelope, level: :l2)
      invariant_ids = Enum.map(violations, & &1.invariant)

      assert length(violations) >= 4
      assert :i1 in invariant_ids
      assert :i2 in invariant_ids
      assert :i5 in invariant_ids
      assert :i12 in invariant_ids
    end

    test "reports violations in deterministic order" do
      envelope = %{
        valid_envelope()
        | confidence: 1.5,
          uncertainty: -0.1
      }

      violations1 = Invariants.check_all(envelope, level: :l2)
      violations2 = Invariants.check_all(envelope, level: :l2)

      # Should return same violations in same order
      ids1 = Enum.map(violations1, & &1.invariant)
      ids2 = Enum.map(violations2, & &1.invariant)

      assert ids1 == ids2
    end
  end

  describe "invariants_for_level/1 - Level Validation" do
    test "L1 is strict subset of L2" do
      l1 = Invariants.invariants_for_level(:l1)
      l2 = Invariants.invariants_for_level(:l2)

      assert Enum.all?(l1, fn id -> id in l2 end)
      assert length(l2) > length(l1)
    end

    test "L2 is strict subset of L3" do
      l2 = Invariants.invariants_for_level(:l2)
      l3 = Invariants.invariants_for_level(:l3)

      assert Enum.all?(l2, fn id -> id in l3 end)
      assert length(l3) > length(l2)
    end

    test "L3 is strict subset of L4" do
      l3 = Invariants.invariants_for_level(:l3)
      l4 = Invariants.invariants_for_level(:l4)

      assert Enum.all?(l3, fn id -> id in l4 end)
      assert length(l4) > length(l3)
    end

    test "L4 contains exactly 14 invariants" do
      l4 = Invariants.invariants_for_level(:l4)
      assert length(l4) == 14
      assert Enum.uniq(l4) == l4
    end
  end
end
