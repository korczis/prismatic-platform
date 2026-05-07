defmodule PrismaticBifurcation.DecisionEnvelope.InvariantsIntegrationTest do
  @moduledoc """
  Integration tests for DecisionEnvelope Invariants with Detection, Decision, and Epistemic modules.

  Validates that invariants are properly enforced throughout the decision pipeline:
  1. Detection.analyze/3 -> DecisionEnvelope with invariants
  2. Decision.make/3 -> Validates envelopes before processing
  3. Epistemic.assess/2 -> Preserves invariants during assessment
  4. State transitions maintain invariant compliance
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.{Decision, Detection, Epistemic, State}
  alias PrismaticBifurcation.DecisionEnvelope
  alias PrismaticBifurcation.DecisionEnvelope.Invariants

  describe "Detection.analyze/3 integration" do
    test "detection produces invariant-compliant envelopes" do
      # Sample data for bifurcation detection
      data = Nx.tensor([0.0, 0.5, 1.0, 0.5, 0.0, -0.5, -1.0])
      parameters = %{threshold: 0.5}

      result = Detection.analyze(data, parameters, [])

      # Extract envelope from result
      envelope =
        case result do
          {:ok, %{envelope: env}} -> env
          {:ok, env} when is_struct(env, DecisionEnvelope) -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
        end

      # Validate invariants
      violations = Invariants.check_all(envelope, level: :l2)
      assert violations == [], "Detection envelope has violations: #{inspect(violations)}"

      # Check specific invariants
      assert :ok = Invariants.check_invariant(:i1, envelope)
      assert :ok = Invariants.check_invariant(:i2, envelope)
      assert :ok = Invariants.check_invariant(:i3, envelope)
      assert :ok = Invariants.check_invariant(:i5, envelope)
      assert :ok = Invariants.check_invariant(:i6, envelope)
    end

    test "detection respects epistemic cap (I3)" do
      data = Nx.tensor([0.0, 0.5, 1.0])
      parameters = %{threshold: 0.3}

      result = Detection.analyze(data, parameters, [])

      envelope =
        case result do
          {:ok, %{envelope: env}} -> env
          {:ok, env} -> env
          %{envelope: env} -> env
          env -> env
        end

      # I3 must pass
      assert :ok = Invariants.check_invariant(:i3, envelope)
      assert envelope.confidence + envelope.uncertainty <= 1.0 + 1.0e-10
    end

    test "detection includes proper source provenance (I5)" do
      data = Nx.tensor([1.0, 2.0, 3.0])
      parameters = %{}

      result = Detection.analyze(data, parameters, [])

      envelope =
        case result do
          {:ok, %{envelope: env}} -> env
          {:ok, env} -> env
          %{envelope: env} -> env
          env -> env
        end

      # I5 must pass - source should be non-empty
      assert :ok = Invariants.check_invariant(:i5, envelope)
      assert is_binary(envelope.source)
      assert String.length(envelope.source) > 0
      assert String.contains?(envelope.source, "Detection") or String.contains?(envelope.source, "PrismaticBifurcation")
    end

    test "detection sets valid decision types (I6)" do
      data = Nx.tensor([0.1, 0.2, 0.3])
      parameters = %{}

      result = Detection.analyze(data, parameters, [])

      envelope =
        case result do
          {:ok, %{envelope: env}} -> env
          {:ok, env} -> env
          %{envelope: env} -> env
          env -> env
        end

      # I6 must pass
      assert :ok = Invariants.check_invariant(:i6, envelope)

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

      assert envelope.decision_type in valid_types
    end
  end

  describe "Decision.make/3 integration" do
    test "decision validates input envelopes" do
      # Create valid envelope
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test.Module",
          payload: %{type: :hopf}
        )

      state = State.new()

      # Decision should accept valid envelope
      result = Decision.make(envelope, state, [])

      assert match?({:ok, _}, result) or match?(%{decision: _}, result) or is_struct(result, DecisionEnvelope)
    end

    test "decision rejects envelopes with invariant violations" do
      # Create invalid envelope (violates I1)
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test",
          payload: %{type: :hopf}
        )

      invalid = %{envelope | confidence: 1.5}

      state = State.new()

      # Decision should reject or handle invalid envelope
      result = Decision.make(invalid, state, [])

      # Should either error or produce an envelope marking the validation failure
      case result do
        {:error, _reason} ->
          # Validation caught the violation
          assert true

        {:ok, result_envelope} ->
          # Check if it was marked as invalid
          assert result_envelope.decision_type == :veto or
                   result_envelope.decision_type == :halt or
                   result_envelope.confidence == 0.0

        %{decision: decision} ->
          # Check decision reflects validation failure
          assert decision == :veto or decision == :halt or decision == :no_decision
      end
    end

    test "decision maintains temporal ordering (I4)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test",
          payload: %{type: :hopf}
        )

      state = State.new()

      result = Decision.make(envelope, state, [])

      result_envelope =
        case result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> envelope
        end

      # I4 must pass
      assert :ok = Invariants.check_invariant(:i4, result_envelope)

      if result_envelope.validated_at do
        assert DateTime.compare(result_envelope.created_at, result_envelope.validated_at) in [:lt, :eq]
      end
    end

    test "decision preserves evidence support (I10)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.92,
          uncertainty: 0.05,
          source: "Test",
          payload: %{type: :hopf},
          evidence: %{lyapunov_exponent: 0.15, parameter_value: 0.5}
        )

      state = State.new()

      result = Decision.make(envelope, state, [])

      result_envelope =
        case result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> envelope
        end

      # I10 should pass - high confidence should have evidence
      assert :ok = Invariants.check_invariant(:i10, result_envelope)
    end
  end

  describe "Epistemic.assess/2 integration" do
    test "epistemic assessment produces invariant-compliant envelopes" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :epistemic_shift,
          confidence: 0.75,
          uncertainty: 0.20,
          source: "Epistemic.Test",
          payload: %{confidence_drop: 0.15}
        )

      state = State.new()

      result = Epistemic.assess(envelope, state)

      result_envelope =
        case result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> envelope
        end

      # Validate all L3 invariants (includes semantic)
      violations = Invariants.check_all(result_envelope, level: :l3)
      assert violations == [], "Epistemic envelope has violations: #{inspect(violations)}"
    end

    test "epistemic assessment maintains epistemic cap (I3)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :epistemic_shift,
          confidence: 0.60,
          uncertainty: 0.30,
          source: "Epistemic.Test",
          payload: %{confidence_drop: 0.10}
        )

      state = State.new()

      result = Epistemic.assess(envelope, state)

      result_envelope =
        case result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> envelope
        end

      # I3 must pass
      assert :ok = Invariants.check_invariant(:i3, result_envelope)
      assert result_envelope.confidence + result_envelope.uncertainty <= 1.0 + 1.0e-10
    end

    test "epistemic assessment tracks uncertainty sources (I11)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :epistemic_shift,
          confidence: 0.50,
          uncertainty: 0.35,
          source: "Epistemic.Test",
          payload: %{confidence_drop: 0.20},
          uncertainty_sources: ["measurement_noise", "model_error"]
        )

      state = State.new()

      result = Epistemic.assess(envelope, state)

      result_envelope =
        case result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> envelope
        end

      # I11 should pass - high uncertainty should have sources
      assert :ok = Invariants.check_invariant(:i11, result_envelope)
    end
  end

  describe "State transition integration" do
    test "state updates maintain invariants" do
      initial_state = State.new()

      envelope =
        DecisionEnvelope.new(
          decision_type: :state_change,
          confidence: 0.80,
          uncertainty: 0.15,
          source: "State.Test",
          payload: %{variables: %{x: 1.0}, stability: 0.9}
        )

      # Update state
      updated_state = State.update(initial_state, envelope)

      # Create derived envelope from updated state
      derived =
        DecisionEnvelope.derive(envelope,
          decision_type: :trajectory_analysis,
          confidence: 0.75,
          uncertainty: 0.18,
          source: "State.Derived",
          payload: %{trajectory_coherence: 0.85}
        )

      # Validate derived envelope
      violations = Invariants.check_all(derived, level: :l2)
      assert violations == [], "Derived envelope has violations: #{inspect(violations)}"

      # Check lineage (I8)
      assert :ok = Invariants.check_invariant(:i8, derived)
      assert envelope.id in derived.parent_ids
      assert derived.lineage_depth > 0
    end

    test "version incrementing maintains monotonicity (I12)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test",
          payload: %{type: :hopf}
        )

      # Increment version
      {:ok, v2} = DecisionEnvelope.increment_version(envelope)
      {:ok, v3} = DecisionEnvelope.increment_version(v2)
      {:ok, v4} = DecisionEnvelope.increment_version(v3)

      # All versions should pass I12
      assert :ok = Invariants.check_invariant(:i12, envelope)
      assert :ok = Invariants.check_invariant(:i12, v2)
      assert :ok = Invariants.check_invariant(:i12, v3)
      assert :ok = Invariants.check_invariant(:i12, v4)

      # Versions should be increasing
      assert v2.version > envelope.version
      assert v3.version > v2.version
      assert v4.version > v3.version
    end

    test "sealing enforces immutability (I14)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test",
          payload: %{type: :hopf}
        )

      # Seal envelope
      {:ok, sealed} = DecisionEnvelope.seal(envelope)

      # I14 must pass
      assert :ok = Invariants.check_invariant(:i14, sealed)
      assert sealed.sealed
      assert not is_nil(sealed.published_at)

      # Modifications should fail
      assert {:error, _} = DecisionEnvelope.update_payload(sealed, %{new: "data"})
      assert {:error, _} = DecisionEnvelope.update_confidence(sealed, 0.9, 0.05)
      assert {:error, _} = DecisionEnvelope.increment_version(sealed)
    end

    test "signature validation on sealed envelopes (I13)" do
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test",
          payload: %{type: :hopf}
        )

      # Seal with signature
      {:ok, sealed} = DecisionEnvelope.seal(envelope, sign: true)

      # I13 must pass
      assert :ok = Invariants.check_invariant(:i13, sealed)
      assert sealed.sealed
      assert is_binary(sealed.signature)
      assert byte_size(sealed.signature) == 32
    end
  end

  describe "Multi-module workflow" do
    test "complete pipeline maintains invariants" do
      # 1. Detection
      data = Nx.tensor([0.0, 0.5, 1.0, 0.5, 0.0])
      parameters = %{threshold: 0.5}

      detection_result = Detection.analyze(data, parameters, [])

      detection_envelope =
        case detection_result do
          {:ok, %{envelope: env}} -> env
          {:ok, env} -> env
          %{envelope: env} -> env
          env -> env
        end

      assert Invariants.check_all(detection_envelope, level: :l2) == []

      # 2. Decision
      state = State.new()
      decision_result = Decision.make(detection_envelope, state, [])

      decision_envelope =
        case decision_result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> detection_envelope
        end

      assert Invariants.check_all(decision_envelope, level: :l2) == []

      # 3. Epistemic Assessment
      epistemic_result = Epistemic.assess(decision_envelope, state)

      epistemic_envelope =
        case epistemic_result do
          {:ok, env} -> env
          %{envelope: env} -> env
          env when is_struct(env, DecisionEnvelope) -> env
          _ -> decision_envelope
        end

      assert Invariants.check_all(epistemic_envelope, level: :l3) == []

      # 4. Seal final envelope
      {:ok, sealed} = DecisionEnvelope.seal(epistemic_envelope, sign: true)

      # Full L4 validation
      assert Invariants.check_all(sealed, level: :l4) == []
    end
  end

  describe "Error propagation" do
    test "invariant violations are properly reported" do
      # Create envelope with multiple violations
      envelope =
        DecisionEnvelope.new(
          decision_type: :bifurcation_detected,
          confidence: 0.85,
          uncertainty: 0.10,
          source: "Test",
          payload: %{type: :hopf}
        )

      invalid = %{
        envelope
        | confidence: 1.5,
          # I1 violation
          uncertainty: -0.1,
          # I2 violation
          source: ""
          # I5 violation
      }

      violations = Invariants.check_all(invalid, level: :l2)

      # Should detect all violations
      assert length(violations) >= 3
      invariant_ids = Enum.map(violations, & &1.invariant)
      assert :i1 in invariant_ids
      assert :i2 in invariant_ids
      assert :i5 in invariant_ids

      # All violations should have proper structure
      for violation <- violations do
        assert is_atom(violation.invariant)
        assert is_binary(violation.name)
        assert is_binary(violation.message)
        assert violation.severity in [:error, :warning]
        assert is_map(violation.context)
      end
    end
  end
end
