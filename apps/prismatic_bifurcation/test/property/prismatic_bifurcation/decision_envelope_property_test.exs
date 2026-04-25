defmodule PrismaticBifurcation.DecisionEnvelopePropertyTest do
  @moduledoc """
  Property-based tests for DecisionEnvelope with metamorphic relations.

  Implements metamorphic testing for the Decision Integrity Layer:
  - M1: Scaling - Linear confidence scaling
  - M2: Composition - Confidence degradation on composition
  - M3: Perturbation - Bounded output changes from small input changes
  - M4: Identity - No-op transformations preserve structure

  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.{Invariants, Validator}

  # Generators

  defp confidence_gen do
    float(min: 0.0, max: 1.0)
  end

  defp uncertainty_gen do
    float(min: 0.0, max: 1.0)
  end

  defp valid_confidence_uncertainty_pair do
    gen all(
          conf <- confidence_gen(),
          max_unc = max(0.0, 1.0 - conf),
          unc <- float(min: 0.0, max: max_unc)
        ) do
      {conf, unc}
    end
  end

  defp decision_type_gen do
    member_of([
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
    string(:alphanumeric, min_length: 1, max_length: 50)
    |> map(&("Module." <> &1))
  end

  defp payload_gen do
    map_of(atom(:alphanumeric), term())
  end

  defp valid_envelope_gen do
    gen all(
          {conf, unc} <- valid_confidence_uncertainty_pair(),
          type <- decision_type_gen(),
          source <- source_gen()
        ) do
      payload =
        case type do
          :bifurcation_detected -> %{type: :hopf}
          :epistemic_shift -> %{interpretation_change: :sudden}
          :trajectory_analysis -> %{trajectory_coherence: 0.8}
          :state_change -> %{variables: %{x: 1.0}}
          _ -> nil
        end

      DecisionEnvelope.new(
        decision_type: type,
        confidence: conf,
        uncertainty: unc,
        source: source,
        payload: payload
      )
    end
  end

  # Property Tests

  describe "Invariant Properties" do
    property "all generated envelopes pass L1 validation" do
      check all(envelope <- valid_envelope_gen()) do
        assert {:ok, _} = Validator.validate(envelope, level: :l1)
      end
    end

    property "all generated envelopes pass L2 validation" do
      check all(envelope <- valid_envelope_gen()) do
        assert {:ok, _} = Validator.validate(envelope, level: :l2)
      end
    end

    property "confidence + uncertainty <= 1.0 always holds" do
      check all(envelope <- valid_envelope_gen()) do
        assert envelope.confidence + envelope.uncertainty <= 1.0 + 1.0e-10
      end
    end

    property "all envelope IDs are unique" do
      check all(n <- integer(2..100)) do
        envelopes =
          for _ <- 1..n do
            DecisionEnvelope.new(
              decision_type: :bifurcation_detected,
              confidence: 0.5,
              uncertainty: 0.3,
              source: "Test.Module",
              payload: %{type: :hopf}
            )
          end

        ids = Enum.map(envelopes, & &1.id)
        assert length(Enum.uniq(ids)) == n
      end
    end

    property "version is always positive" do
      check all(envelope <- valid_envelope_gen()) do
        assert envelope.version >= 1
      end
    end
  end

  describe "M1: Scaling Metamorphic Relation" do
    @tag :metamorphic
    property "scaling confidence by k scales output confidence linearly" do
      check all(
              envelope <- valid_envelope_gen(),
              k <- float(min: 0.1, max: 1.0)
            ) do
        original_conf = envelope.confidence
        scaled_conf = original_conf * k

        # Create scaled envelope
        {:ok, scaled_envelope} =
          DecisionEnvelope.update_confidence(
            envelope,
            scaled_conf,
            envelope.uncertainty
          )

        # Verify linear relationship
        assert_in_delta(
          scaled_envelope.confidence,
          original_conf * k,
          1.0e-10
        )
      end
    end
  end

  describe "M2: Composition Metamorphic Relation" do
    @tag :metamorphic
    property "derived envelope confidence <= parent confidence" do
      check all(parent <- valid_envelope_gen()) do
        # Child derived from parent with lower confidence
        child_conf = parent.confidence * 0.9
        child_unc = min(parent.uncertainty * 1.1, 1.0 - child_conf)

        child =
          DecisionEnvelope.derive(parent,
            decision_type: parent.decision_type,
            confidence: child_conf,
            uncertainty: child_unc,
            source: "Derived.Module",
            payload: parent.payload
          )

        assert child.confidence <= parent.confidence
      end
    end

    @tag :metamorphic
    property "lineage depth increases on derivation" do
      check all(parent <- valid_envelope_gen()) do
        child =
          DecisionEnvelope.derive(parent,
            decision_type: :epistemic_shift,
            confidence: 0.5,
            uncertainty: 0.3,
            source: "Derived.Module"
          )

        assert child.lineage_depth == parent.lineage_depth + 1
      end
    end
  end

  describe "M3: Perturbation Metamorphic Relation" do
    @tag :metamorphic
    property "small confidence changes produce bounded output changes" do
      check all(
              envelope <- valid_envelope_gen(),
              delta <- float(min: -0.01, max: 0.01)
            ) do
        new_conf = max(0.0, min(1.0, envelope.confidence + delta))
        new_unc = min(envelope.uncertainty, 1.0 - new_conf)

        {:ok, perturbed} = DecisionEnvelope.update_confidence(envelope, new_conf, new_unc)

        # Output change should be bounded by input change
        output_change = abs(perturbed.confidence - envelope.confidence)
        input_change = abs(delta)

        assert output_change <= input_change + 1.0e-10
      end
    end
  end

  describe "M4: Identity Metamorphic Relation" do
    @tag :metamorphic
    property "serialization/deserialization preserves identity" do
      check all(envelope <- valid_envelope_gen()) do
        serialized = DecisionEnvelope.to_map(envelope)
        {:ok, deserialized} = DecisionEnvelope.from_map(serialized)

        assert deserialized.id == envelope.id
        assert deserialized.decision_type == envelope.decision_type
        assert_in_delta(deserialized.confidence, envelope.confidence, 1.0e-10)
        assert_in_delta(deserialized.uncertainty, envelope.uncertainty, 1.0e-10)
        assert deserialized.source == envelope.source
      end
    end

    @tag :metamorphic
    property "validation is idempotent" do
      check all(envelope <- valid_envelope_gen()) do
        {:ok, first_validation} = Validator.validate(envelope)
        {:ok, second_validation} = Validator.validate(first_validation)

        # Core properties preserved
        assert first_validation.id == second_validation.id
        assert first_validation.decision_type == second_validation.decision_type
        assert first_validation.confidence == second_validation.confidence
        assert first_validation.uncertainty == second_validation.uncertainty
      end
    end

    @tag :metamorphic
    property "sealing is idempotent (second seal fails)" do
      check all(envelope <- valid_envelope_gen()) do
        {:ok, first_seal} = DecisionEnvelope.seal(envelope)

        # Second seal should fail
        assert {:error, {:already_sealed, _}} = DecisionEnvelope.seal(first_seal)
      end
    end
  end

  describe "Audit Trail Properties" do
    property "audit events accumulate monotonically" do
      check all(envelope <- valid_envelope_gen()) do
        initial_count = length(envelope.audit_events)

        {:ok, updated} = DecisionEnvelope.add_evidence(envelope, :test, true)
        assert length(updated.audit_events) == initial_count + 1

        {:ok, sealed} = DecisionEnvelope.seal(updated)
        assert length(sealed.audit_events) == initial_count + 2
      end
    end

    property "all envelopes have creation event" do
      check all(envelope <- valid_envelope_gen()) do
        creation_events = Enum.filter(envelope.audit_events, &(&1.type == :created))
        assert creation_events != []
      end
    end
  end

  describe "Lineage Properties" do
    property "parent_ids are strings" do
      check all(envelope <- valid_envelope_gen()) do
        assert Enum.all?(envelope.parent_ids, &is_binary/1)
      end
    end

    property "lineage_depth matches parent count for new derivations" do
      check all(parent <- valid_envelope_gen()) do
        child =
          DecisionEnvelope.derive(parent,
            decision_type: :epistemic_shift,
            confidence: 0.5,
            uncertainty: 0.3,
            source: "Child.Module"
          )

        assert child.lineage_depth == length(child.parent_ids)
      end
    end
  end

  describe "Invariant Completeness" do
    property "all invariant levels are subsets of higher levels" do
      check all(level <- member_of([:l1, :l2, :l3])) do
        current = Invariants.invariants_for_level(level)

        next_level =
          case level do
            :l1 -> :l2
            :l2 -> :l3
            :l3 -> :l4
          end

        next = Invariants.invariants_for_level(next_level)

        # All invariants in current should be in next
        for inv <- current do
          assert inv in next
        end
      end
    end

    property "L4 contains all 14 invariants" do
      l4 = Invariants.invariants_for_level(:l4)
      all_ids = Invariants.all_ids()

      assert length(l4) == length(all_ids)

      for id <- all_ids do
        assert id in l4
      end
    end
  end

  describe "Edge Cases" do
    property "zero confidence is valid" do
      check all(
              unc <- float(min: 0.0, max: 1.0),
              source <- source_gen()
            ) do
        envelope =
          DecisionEnvelope.new(
            decision_type: :no_decision,
            confidence: 0.0,
            uncertainty: unc,
            source: source
          )

        assert {:ok, _} = Validator.validate(envelope, level: :l1)
      end
    end

    property "confidence 1.0 requires uncertainty 0.0" do
      check all(source <- source_gen()) do
        envelope =
          DecisionEnvelope.new(
            decision_type: :bifurcation_detected,
            confidence: 1.0,
            uncertainty: 0.0,
            source: source,
            payload: %{type: :hopf}
          )

        assert {:ok, _} = Validator.validate(envelope, level: :l2)
      end
    end
  end
end
