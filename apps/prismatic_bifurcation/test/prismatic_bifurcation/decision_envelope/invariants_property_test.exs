defmodule PrismaticBifurcation.DecisionEnvelope.InvariantsPropertyTest do
  @moduledoc """
  Property-based tests for DecisionEnvelope Invariants (I1-I14).

  Uses StreamData to generate random envelopes and verify invariant properties
  hold across the entire domain.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.Invariants

  # Generators

  defp confidence_gen do
    StreamData.float(min: 0.0, max: 1.0)
  end

  defp uncertainty_gen do
    StreamData.float(min: 0.0, max: 1.0)
  end

  defp valid_confidence_uncertainty_pair do
    gen all confidence <- confidence_gen(),
            max_uncertainty = 1.0 - confidence,
            uncertainty <- StreamData.float(min: 0.0, max: max_uncertainty) do
      {confidence, uncertainty}
    end
  end

  defp decision_type_gen do
    StreamData.member_of([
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
    ])
  end

  defp source_gen do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 100)
  end

  defp payload_gen(decision_type) do
    case decision_type do
      :bifurcation_detected ->
        gen all type <- StreamData.member_of([:hopf, :saddle_node, :pitchfork]) do
          %{type: type}
        end

      :epistemic_shift ->
        gen all confidence_drop <- StreamData.float(min: 0.0, max: 1.0) do
          %{confidence_drop: confidence_drop}
        end

      :trajectory_analysis ->
        gen all coherence <- StreamData.float(min: 0.0, max: 1.0) do
          %{trajectory_coherence: coherence}
        end

      :state_change ->
        gen all stability <- StreamData.float(min: 0.0, max: 1.0) do
          %{stability: stability}
        end

      _ ->
        StreamData.constant(nil)
    end
  end

  defp valid_envelope_gen do
    gen all decision_type <- decision_type_gen(),
            {confidence, uncertainty} <- valid_confidence_uncertainty_pair(),
            source <- source_gen(),
            payload <- payload_gen(decision_type) do
      DecisionEnvelope.new(
        decision_type: decision_type,
        confidence: confidence,
        uncertainty: uncertainty,
        source: source,
        payload: payload
      )
    end
  end

  # Property Tests for I1: Confidence Bounds

  property "I1: valid confidence always passes" do
    check all confidence <- confidence_gen() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: confidence,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert :ok = Invariants.check_invariant(:i1, envelope)
    end
  end

  property "I1: confidence > 1 always fails" do
    check all over <- StreamData.float(min: 1.0001, max: 10.0) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: over,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert {:violation, _} = Invariants.check_invariant(:i1, envelope)
    end
  end

  property "I1: confidence < 0 always fails" do
    check all under <- StreamData.float(min: -10.0, max: -0.0001) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: under,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert {:violation, _} = Invariants.check_invariant(:i1, envelope)
    end
  end

  # Property Tests for I2: Uncertainty Bounds

  property "I2: valid uncertainty always passes" do
    check all uncertainty <- uncertainty_gen() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: uncertainty,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert :ok = Invariants.check_invariant(:i2, envelope)
    end
  end

  property "I2: uncertainty > 1 always fails" do
    check all over <- StreamData.float(min: 1.0001, max: 10.0) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: over,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert {:violation, _} = Invariants.check_invariant(:i2, envelope)
    end
  end

  # Property Tests for I3: Epistemic Cap

  property "I3: valid confidence+uncertainty pairs always pass" do
    check all {confidence, uncertainty} <- valid_confidence_uncertainty_pair() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: confidence,
        uncertainty: uncertainty,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert :ok = Invariants.check_invariant(:i3, envelope)
    end
  end

  property "I3: sum > 1.0 always fails" do
    check all confidence <- StreamData.float(min: 0.6, max: 1.0),
              uncertainty <- StreamData.float(min: 0.5, max: 1.0),
              confidence + uncertainty > 1.0 do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: confidence,
        uncertainty: uncertainty,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert {:violation, _} = Invariants.check_invariant(:i3, envelope)
    end
  end

  # Property Tests for I4: Temporal Ordering

  property "I4: correctly ordered timestamps always pass" do
    check all base <- StreamData.positive_integer(),
              offset1 <- StreamData.integer(1..3600),
              offset2 <- StreamData.integer(1..3600) do
      created = DateTime.from_unix!(base)
      validated = DateTime.add(created, offset1, :second)
      published = DateTime.add(validated, offset2, :second)

      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: created,
        validated_at: validated,
        published_at: published
      }

      assert :ok = Invariants.check_invariant(:i4, envelope)
    end
  end

  # Property Tests for I5: Source Provenance

  property "I5: non-empty source always passes" do
    check all source <- source_gen() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: source,
        created_at: DateTime.utc_now()
      }

      assert :ok = Invariants.check_invariant(:i5, envelope)
    end
  end

  # Property Tests for I6: Decision Type Valid

  property "I6: valid decision types always pass" do
    check all decision_type <- decision_type_gen() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: decision_type,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now()
      }

      assert :ok = Invariants.check_invariant(:i6, envelope)
    end
  end

  # Property Tests for I7: Payload Presence

  property "I7: payload-requiring types with payload always pass" do
    check all decision_type <-
                StreamData.member_of([:bifurcation_detected, :epistemic_shift, :trajectory_analysis, :state_change]),
              payload <- payload_gen(decision_type) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: decision_type,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        payload: payload
      }

      assert :ok = Invariants.check_invariant(:i7, envelope)
    end
  end

  property "I7: no_decision without payload always passes" do
    check all _ <- StreamData.constant(true) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :no_decision,
        confidence: 0.0,
        uncertainty: 1.0,
        source: "Test",
        created_at: DateTime.utc_now(),
        payload: nil
      }

      assert :ok = Invariants.check_invariant(:i7, envelope)
    end
  end

  # Property Tests for I8: Lineage Chain

  property "I8: valid parent_ids list always passes" do
    check all parent_count <- StreamData.integer(0..10),
              parent_ids <- StreamData.list_of(StreamData.string(:alphanumeric, min_length: 10), length: parent_count) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        parent_ids: parent_ids,
        lineage_depth: parent_count
      }

      assert :ok = Invariants.check_invariant(:i8, envelope)
    end
  end

  # Property Tests for I10: Evidence Support

  property "I10: high confidence with evidence always passes" do
    check all confidence <- StreamData.float(min: 0.81, max: 1.0),
              evidence_key <- StreamData.atom(:alphanumeric),
              evidence_value <- StreamData.term() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: confidence,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        evidence: %{evidence_key => evidence_value}
      }

      assert :ok = Invariants.check_invariant(:i10, envelope)
    end
  end

  property "I10: low confidence without evidence always passes" do
    check all confidence <- StreamData.float(min: 0.0, max: 0.8) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: confidence,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        evidence: %{}
      }

      assert :ok = Invariants.check_invariant(:i10, envelope)
    end
  end

  # Property Tests for I11: Uncertainty Sourced

  property "I11: high uncertainty with sources always passes" do
    check all uncertainty <- StreamData.float(min: 0.21, max: 1.0),
              source <- source_gen() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: uncertainty,
        source: "Test",
        created_at: DateTime.utc_now(),
        uncertainty_sources: [source]
      }

      assert :ok = Invariants.check_invariant(:i11, envelope)
    end
  end

  property "I11: low uncertainty without sources always passes" do
    check all uncertainty <- StreamData.float(min: 0.0, max: 0.2) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.5,
        uncertainty: uncertainty,
        source: "Test",
        created_at: DateTime.utc_now(),
        uncertainty_sources: []
      }

      assert :ok = Invariants.check_invariant(:i11, envelope)
    end
  end

  # Property Tests for I12: Version Monotonicity

  property "I12: positive version always passes" do
    check all version <- StreamData.positive_integer() do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        version: version
      }

      assert :ok = Invariants.check_invariant(:i12, envelope)
    end
  end

  property "I12: zero or negative version always fails" do
    check all version <- StreamData.integer(-100..0) do
      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        version: version
      }

      assert {:violation, _} = Invariants.check_invariant(:i12, envelope)
    end
  end

  # Property Tests for I13: Signature Valid

  property "I13: 32-byte signature always passes when sealed" do
    check all _ <- StreamData.constant(true) do
      signature = :crypto.strong_rand_bytes(32)

      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        sealed: true,
        signature: signature,
        published_at: DateTime.utc_now()
      }

      assert :ok = Invariants.check_invariant(:i13, envelope)
    end
  end

  property "I13: wrong size signature always fails when sealed" do
    check all size <- StreamData.integer(1..31) do
      signature = :crypto.strong_rand_bytes(size)

      envelope = %DecisionEnvelope{
        id: "test",
        decision_type: :bifurcation_detected,
        confidence: 0.8,
        uncertainty: 0.1,
        source: "Test",
        created_at: DateTime.utc_now(),
        sealed: true,
        signature: signature,
        published_at: DateTime.utc_now()
      }

      assert {:violation, _} = Invariants.check_invariant(:i13, envelope)
    end
  end

  # Integration Property Tests

  property "check_all returns empty list for valid envelopes" do
    check all envelope <- valid_envelope_gen() do
      violations = Invariants.check_all(envelope)
      assert violations == []
    end
  end

  property "check_all catches multiple violations" do
    check all base_envelope <- valid_envelope_gen() do
      # Create intentionally invalid envelope
      invalid = %{
        base_envelope
        | confidence: 1.5,
          # I1 violation
          uncertainty: -0.1,
          # I2 violation
          source: ""
          # I5 violation
      }

      violations = Invariants.check_all(invalid)
      invariant_ids = Enum.map(violations, & &1.invariant)

      assert :i1 in invariant_ids
      assert :i2 in invariant_ids
      assert :i5 in invariant_ids
      assert length(violations) >= 3
    end
  end

  property "all definitions exist and are well-formed" do
    check all invariant_id <- StreamData.member_of(Invariants.all_ids()) do
      definition = Invariants.definition(invariant_id)

      assert is_map(definition)
      assert is_binary(definition.name)
      assert is_binary(definition.description)
      assert definition.severity in [:error, :warning]
    end
  end

  property "validation levels are cumulative" do
    check all _ <- StreamData.constant(true) do
      l1 = Invariants.invariants_for_level(:l1)
      l2 = Invariants.invariants_for_level(:l2)
      l3 = Invariants.invariants_for_level(:l3)
      l4 = Invariants.invariants_for_level(:l4)

      # L1 subset of L2
      assert Enum.all?(l1, fn id -> id in l2 end)
      # L2 subset of L3
      assert Enum.all?(l2, fn id -> id in l3 end)
      # L3 subset of L4
      assert Enum.all?(l3, fn id -> id in l4 end)
      # L4 is complete
      assert length(l4) == 14
    end
  end
end
