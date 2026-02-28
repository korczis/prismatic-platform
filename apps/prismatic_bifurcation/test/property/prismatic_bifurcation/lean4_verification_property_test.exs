defmodule PrismaticBifurcation.Lean4VerificationPropertyTest do
  @moduledoc """
  Property-based tests for Lean4 Verification Bridge.

  Ensures mathematical correctness of bifurcation verification
  through exhaustive property testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Lean4.VerificationBridge

  # ===========================================================================
  # Eigenvalue Generators
  # ===========================================================================

  defp eigenvalue_gen do
    gen all real <- float(min: -10.0, max: 10.0),
            imaginary <- float(min: -10.0, max: 10.0) do
      %{real: real, imaginary: imaginary}
    end
  end

  defp zero_eigenvalue_gen do
    gen all noise_real <- float(min: -1.0e-11, max: 1.0e-11),
            noise_imag <- float(min: -1.0e-11, max: 1.0e-11) do
      %{real: noise_real, imaginary: noise_imag}
    end
  end

  defp imaginary_eigenvalue_gen(omega) do
    gen all noise <- float(min: -1.0e-11, max: 1.0e-11) do
      %{real: noise, imaginary: omega}
    end
  end

  defp minus_one_eigenvalue_gen do
    gen all noise_real <- float(min: -1.0e-11, max: 1.0e-11),
            noise_imag <- float(min: -1.0e-11, max: 1.0e-11) do
      %{real: -1.0 + noise_real, imaginary: noise_imag}
    end
  end

  # ===========================================================================
  # Bifurcation Type Properties
  # ===========================================================================

  describe "bifurcation type verification properties" do
    property "saddle-node requires exactly one zero eigenvalue" do
      check all non_zero <- eigenvalue_gen(),
                zero <- zero_eigenvalue_gen() do
        # Ensure non_zero is not near zero
        non_zero = %{non_zero | real: max(abs(non_zero.real), 0.1) * sign(non_zero.real)}

        eigenvalues = [zero, non_zero]
        result = VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)

        assert {:ok, proof} = result
        assert proof.zero_count == 1
      end
    end

    property "hopf requires conjugate imaginary pair" do
      check all omega <- float(min: 0.1, max: 10.0) do
        e1 = %{real: 0.0, imaginary: omega}
        e2 = %{real: 0.0, imaginary: -omega}

        eigenvalues = [e1, e2]
        result = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)

        assert {:ok, proof} = result
        assert proof.verified == true
      end
    end

    property "period-doubling requires eigenvalue at -1" do
      check all other <- eigenvalue_gen(),
                minus_one <- minus_one_eigenvalue_gen() do
        eigenvalues = [minus_one, other]
        result = VerificationBridge.verify_bifurcation_type(:period_doubling, eigenvalues)

        assert {:ok, proof} = result
        assert proof.verified == true
      end
    end

    property "bogdanov-takens requires double zero eigenvalue" do
      check all z1 <- zero_eigenvalue_gen(),
                z2 <- zero_eigenvalue_gen() do
        eigenvalues = [z1, z2]
        result = VerificationBridge.verify_bifurcation_type(:bogdanov_takens, eigenvalues)

        assert {:ok, proof} = result
        assert proof.zero_count >= 2
      end
    end

    property "codimension is invariant for each type" do
      check all _ <- constant(nil) do
        codim1_types = [:saddle_node, :pitchfork, :hopf, :period_doubling, :boundary_crisis, :interior_crisis]
        codim2_types = [:bogdanov_takens, :cusp, :double_hopf]

        for type <- codim1_types do
          assert VerificationBridge.get_codimension(type) == 1
        end

        for type <- codim2_types do
          assert VerificationBridge.get_codimension(type) == 2
        end
      end
    end
  end

  # ===========================================================================
  # VETO Authority Properties
  # ===========================================================================

  describe "VETO authority verification properties" do
    property "low confidence always triggers veto" do
      check all confidence <- float(min: 0.0, max: 0.59) do
        context = %{confidence: confidence, signal_count: 10, trinity_gate: :passed}
        assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
        assert result.should_veto == true
      end
    end

    property "sufficient confidence with valid signals proceeds" do
      check all confidence <- float(min: 0.6, max: 1.0),
                signal_count <- integer(2..20) do
        context = %{confidence: confidence, signal_count: signal_count, trinity_gate: :passed, halted: false}
        assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
        assert result.should_veto == false
      end
    end

    property "signal plurality violation always triggers veto" do
      check all confidence <- float(min: 0.6, max: 1.0),
                signal_count <- integer(0..1) do
        context = %{confidence: confidence, signal_count: signal_count, trinity_gate: :passed}
        assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
        assert result.should_veto == true
      end
    end

    property "VETO decision is always valid (well-formed)" do
      check all confidence <- float(min: 0.0, max: 1.0),
                signal_count <- integer(0..100),
                trinity_passed <- boolean(),
                halted <- boolean() do
        context = %{
          confidence: confidence,
          signal_count: signal_count,
          trinity_gate: if(trinity_passed, do: :passed, else: :failed),
          halted: halted
        }
        assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
        assert result.valid == true
        assert is_boolean(result.should_veto)
      end
    end
  end

  # ===========================================================================
  # HALT Decision Properties
  # ===========================================================================

  describe "HALT decision verification properties" do
    property "high uncertainty triggers HALT recommendation" do
      check all uncertainty <- float(min: 0.71, max: 1.0) do
        state = %{uncertainty: uncertainty}
        assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
        assert result.optimal == true
      end
    end

    property "EV comparison determines optimality when uncertainty low" do
      check all uncertainty <- float(min: 0.0, max: 0.7),
                ev_halt <- float(min: -1.0, max: 0.0),
                ev_action <- float(min: -1.0, max: 1.0) do
        state = %{uncertainty: uncertainty, ev_halt: ev_halt, ev_action: ev_action}
        assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)

        if ev_halt > ev_action do
          assert result.optimal == true
        else
          assert result.optimal == false
        end
      end
    end

    property "HALT optimality result is always well-formed" do
      check all uncertainty <- float(min: 0.0, max: 1.0),
                ev_halt <- float(min: -10.0, max: 0.0),
                ev_action <- float(min: -10.0, max: 10.0) do
        state = %{uncertainty: uncertainty, ev_halt: ev_halt, ev_action: ev_action}
        assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
        assert is_boolean(result.optimal)
        assert is_atom(result.theorem)
      end
    end
  end

  # ===========================================================================
  # Trinity Gate Properties
  # ===========================================================================

  describe "Trinity Gate verification properties" do
    property "all layers must pass for gate to pass" do
      check all l1 <- boolean(),
                l2 <- boolean(),
                l3 <- boolean(),
                l4 <- boolean() do
        context = %{
          structural: if(l1, do: :passed, else: :failed),
          logical: if(l2, do: :passed, else: :failed),
          formal: if(l3, do: :passed, else: :failed),
          consciousness: if(l4, do: :passed, else: :failed)
        }
        assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)

        expected_pass = l1 and l2 and l3 and l4
        assert result.passed == expected_pass
      end
    end

    property "single layer failure is sufficient to block" do
      check all failed_layer <- member_of([:structural, :logical, :formal, :consciousness]) do
        context = %{
          structural: :passed,
          logical: :passed,
          formal: :passed,
          consciousness: :passed
        }
        |> Map.put(failed_layer, :failed)

        assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)
        assert result.passed == false
        assert failed_layer in result.failed_layers
      end
    end

    property "failed layers are correctly reported" do
      check all l1 <- boolean(),
                l2 <- boolean(),
                l3 <- boolean(),
                l4 <- boolean() do
        context = %{
          structural: if(l1, do: :passed, else: :failed),
          logical: if(l2, do: :passed, else: :failed),
          formal: if(l3, do: :passed, else: :failed),
          consciousness: if(l4, do: :passed, else: :failed)
        }
        assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)

        if result.passed do
          # When passed, failed_layers key is not present
          refute Map.has_key?(result, :failed_layers)
        else
          # Each failed layer should be reported
          if not l1, do: assert(:structural in result.failed_layers)
          if not l2, do: assert(:logical in result.failed_layers)
          if not l3, do: assert(:formal in result.failed_layers)
          if not l4, do: assert(:consciousness in result.failed_layers)
        end
      end
    end
  end

  # ===========================================================================
  # NABLA Axiom Properties
  # ===========================================================================

  describe "NABLA axiom verification properties" do
    property "signal plurality requires >= 2 signals" do
      check all signal_count <- integer(1..1) do
        # Test with exactly 1 signal (0 signals is an edge case)
        signals = for i <- 1..signal_count do
          %{timestamp: DateTime.utc_now(), source: "s#{i}"}
        end
        detection = %{signals: signals}

        assert {:ok, result} = VerificationBridge.verify_axioms(detection)
        # When signal_count is 1, signal_plurality should fail
        assert result.axioms.signal_plurality == false
      end
    end

    property "zero signals fails signal plurality" do
      check all _ <- constant(nil) do
        detection = %{signals: []}

        assert {:ok, result} = VerificationBridge.verify_axioms(detection)
        # 0 signals violates signal_plurality
        assert result.axioms.signal_plurality == false
      end
    end

    property "2+ signals with timestamps and provenance is compliant" do
      check all signal_count <- integer(2..10) do
        signals = for i <- 1..signal_count do
          %{timestamp: DateTime.utc_now(), source: "source_#{i}"}
        end
        detection = %{signals: signals, force_conclusion: false}

        assert {:ok, result} = VerificationBridge.verify_axioms(detection)
        assert result.compliant == true
        assert result.violations == []
      end
    end

    property "missing timestamps violates time_decay axiom" do
      check all signal_count <- integer(2..10) do
        signals = for i <- 1..signal_count do
          %{source: "source_#{i}"}  # No timestamp
        end
        detection = %{signals: signals}

        assert {:ok, result} = VerificationBridge.verify_axioms(detection)
        assert :time_decay in result.violations
      end
    end

    property "missing provenance violates provenance_mandatory axiom" do
      check all signal_count <- integer(2..10) do
        signals = for _ <- 1..signal_count do
          %{timestamp: DateTime.utc_now()}  # No source
        end
        detection = %{signals: signals}

        assert {:ok, result} = VerificationBridge.verify_axioms(detection)
        assert :provenance_mandatory in result.violations
      end
    end

    property "force_conclusion violates unknown_valid axiom" do
      check all _ <- constant(nil) do
        detection = %{
          signals: [
            %{timestamp: DateTime.utc_now(), source: "s1"},
            %{timestamp: DateTime.utc_now(), source: "s2"}
          ],
          force_conclusion: true
        }

        assert {:ok, result} = VerificationBridge.verify_axioms(detection)
        assert :unknown_valid in result.violations
      end
    end
  end

  # ===========================================================================
  # Composite Safety Properties
  # ===========================================================================

  describe "composite safety verification properties" do
    property "all conditions true implies safe" do
      check all _ <- constant(nil) do
        status = %{
          type_detection_correct: true,
          veto_authority_active: true,
          halt_decision_optimal: true,
          trinity_gate_passed: true,
          axioms_satisfied: true
        }

        assert {:ok, result} = VerificationBridge.verify_safety_status(status)
        assert result.safe == true
      end
    end

    property "any condition false implies unsafe" do
      check all failed_key <- member_of([
              :type_detection_correct,
              :veto_authority_active,
              :halt_decision_optimal,
              :trinity_gate_passed,
              :axioms_satisfied
            ]) do
        status = %{
          type_detection_correct: true,
          veto_authority_active: true,
          halt_decision_optimal: true,
          trinity_gate_passed: true,
          axioms_satisfied: true
        }
        |> Map.put(failed_key, false)

        assert {:ok, result} = VerificationBridge.verify_safety_status(status)
        assert result.safe == false
        assert failed_key in result.failed_conditions
      end
    end

    property "safety is conjunction of all conditions" do
      check all t1 <- boolean(),
                t2 <- boolean(),
                t3 <- boolean(),
                t4 <- boolean(),
                t5 <- boolean() do
        status = %{
          type_detection_correct: t1,
          veto_authority_active: t2,
          halt_decision_optimal: t3,
          trinity_gate_passed: t4,
          axioms_satisfied: t5
        }

        assert {:ok, result} = VerificationBridge.verify_safety_status(status)
        expected_safe = t1 and t2 and t3 and t4 and t5
        assert result.safe == expected_safe
      end
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp sign(x) when x >= 0, do: 1
  defp sign(_x), do: -1
end
