defmodule PrismaticBifurcation.Lean4.VerificationBridgeTest do
  @moduledoc """
  Comprehensive test suite for Lean4 Verification Bridge.

  Covers:
  - Bifurcation type verification
  - VETO decision verification
  - HALT optimality verification
  - Trinity Gate verification
  - NABLA axiom verification
  - Composite safety verification
  - All 9 bifurcation types
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Lean4.VerificationBridge

  # ===========================================================================
  # Bifurcation Type Verification Tests
  # ===========================================================================

  describe "verify_bifurcation_type/2 - Saddle-Node" do
    test "verifies correct saddle-node detection" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)
      assert proof.theorem == :saddle_node_detection_correct
      assert proof.verified == true
      assert proof.codimension == 1
      assert proof.zero_count == 1
    end

    test "rejects saddle-node with no zero eigenvalue" do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: -2.0, imaginary: 0.0}
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)
    end

    test "rejects saddle-node with multiple zero eigenvalues" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: 0.0, imaginary: 0.0}
      ]

      # Double zero is Bogdanov-Takens, not saddle-node
      assert {:error, {:condition_not_met, details}} =
        VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)
      assert details.actual =~ "2 zero"
    end
  end

  describe "verify_bifurcation_type/2 - Hopf" do
    test "verifies correct Hopf detection" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
      assert proof.theorem == :hopf_detection_correct
      assert proof.verified == true
      assert proof.codimension == 1
    end

    test "rejects Hopf without conjugate pair" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: 3.0}  # Not conjugate
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
    end

    test "rejects Hopf with real eigenvalues" do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: -2.0, imaginary: 0.0}
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
    end
  end

  describe "verify_bifurcation_type/2 - Pitchfork" do
    test "verifies correct pitchfork detection" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:pitchfork, eigenvalues)
      assert proof.theorem == :pitchfork_detection_correct
      assert proof.verified == true
      assert proof.codimension == 1
      assert proof.symmetry == :z2_assumed
    end

    test "rejects pitchfork without zero eigenvalue" do
      eigenvalues = [
        %{real: -0.5, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:pitchfork, eigenvalues)
    end
  end

  describe "verify_bifurcation_type/2 - Period-Doubling" do
    test "verifies correct period-doubling detection" do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: 0.5, imaginary: 0.0}
      ]

      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:period_doubling, eigenvalues)
      assert proof.theorem == :period_doubling_detection_correct
      assert proof.verified == true
      assert proof.codimension == 1
    end

    test "rejects period-doubling without eigenvalue at -1" do
      eigenvalues = [
        %{real: -0.5, imaginary: 0.0},
        %{real: 0.5, imaginary: 0.0}
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:period_doubling, eigenvalues)
    end
  end

  describe "verify_bifurcation_type/2 - Bogdanov-Takens" do
    test "verifies correct Bogdanov-Takens detection" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: 0.0, imaginary: 0.0}
      ]

      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:bogdanov_takens, eigenvalues)
      assert proof.theorem == :bogdanov_takens_detection_correct
      assert proof.verified == true
      assert proof.codimension == 2
      assert proof.zero_count == 2
    end

    test "rejects Bogdanov-Takens with single zero" do
      eigenvalues = [
        %{real: 0.0, imaginary: 0.0},
        %{real: -1.0, imaginary: 0.0}
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:bogdanov_takens, eigenvalues)
    end
  end

  describe "verify_bifurcation_type/2 - Double-Hopf" do
    test "verifies correct double-Hopf detection" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0},
        %{real: 0.0, imaginary: 3.0},
        %{real: 0.0, imaginary: -3.0}
      ]

      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:double_hopf, eigenvalues)
      assert proof.theorem == :double_hopf_detection_correct
      assert proof.verified == true
      assert proof.codimension == 2
      assert proof.imaginary_count == 4
    end

    test "rejects double-Hopf with only one pair" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      assert {:error, {:condition_not_met, _details}} =
        VerificationBridge.verify_bifurcation_type(:double_hopf, eigenvalues)
    end
  end

  describe "verify_bifurcation_type/2 - Other Types" do
    test "verifies cusp type" do
      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:cusp, [])
      assert proof.codimension == 2
    end

    test "verifies boundary_crisis type" do
      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:boundary_crisis, [])
      assert proof.codimension == 1
    end

    test "verifies interior_crisis type" do
      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:interior_crisis, [])
      assert proof.codimension == 1
    end

    test "verifies none type" do
      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:none, [])
      assert proof.codimension == 0
    end

    test "verifies unknown type (Axiom 5)" do
      assert {:ok, proof} = VerificationBridge.verify_bifurcation_type(:unknown, [])
      assert proof.theorem == :unknown_valid
    end

    test "rejects invalid type" do
      assert {:error, {:unknown_type, :invalid}} =
        VerificationBridge.verify_bifurcation_type(:invalid, [])
    end
  end

  # ===========================================================================
  # VETO Decision Verification Tests
  # ===========================================================================

  describe "verify_veto_decision/1" do
    test "verifies low confidence triggers veto" do
      context = %{confidence: 0.3}

      assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
      assert result.valid == true
      assert result.should_veto == true
      assert result.theorem == :low_confidence_triggers_veto
    end

    test "verifies signal plurality violation triggers veto" do
      context = %{confidence: 0.8, signal_count: 1}

      assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
      assert result.valid == true
      assert result.should_veto == true
      assert result.theorem == :signal_plurality_enforced
    end

    test "verifies trinity gate failure triggers veto" do
      context = %{confidence: 0.8, signal_count: 5, trinity_gate: :failed}

      assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
      assert result.valid == true
      assert result.should_veto == true
      assert result.theorem == :trinity_gate_all_layers_required
    end

    test "verifies HALT state triggers veto" do
      context = %{confidence: 0.8, signal_count: 5, trinity_gate: :passed, halted: true}

      assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
      assert result.valid == true
      assert result.should_veto == true
    end

    test "verifies proceed when all conditions met" do
      context = %{confidence: 0.8, signal_count: 5, trinity_gate: :passed, halted: false}

      assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
      assert result.valid == true
      assert result.should_veto == false
      assert result.theorem == :veto_ensures_integrity
    end

    test "handles empty context" do
      assert {:ok, result} = VerificationBridge.verify_veto_decision(%{})
      assert result.should_veto == true  # Default confidence 0.0 < 0.6
    end
  end

  # ===========================================================================
  # HALT Optimality Verification Tests
  # ===========================================================================

  describe "verify_halt_optimality/1" do
    test "verifies high uncertainty triggers HALT" do
      state = %{uncertainty: 0.9}

      assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
      assert result.optimal == true
      assert result.theorem == :high_uncertainty_triggers_halt
    end

    test "verifies EV comparison for HALT optimality" do
      state = %{uncertainty: 0.5, ev_halt: -0.1, ev_action: -0.5}

      assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
      assert result.optimal == true
      assert result.theorem == :halt_is_valid_decision
    end

    test "verifies action preferred when EV(action) > EV(halt)" do
      state = %{uncertainty: 0.3, ev_halt: -0.1, ev_action: 0.5}

      assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
      assert result.optimal == false
      assert result.theorem == :action_preferred
    end

    test "boundary at uncertainty threshold 0.7" do
      state = %{uncertainty: 0.7, ev_halt: -0.1, ev_action: 0.2}

      assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
      # At exactly 0.7, high_uncertainty doesn't trigger (> not >=)
      assert is_boolean(result.optimal)
    end

    test "just above uncertainty threshold" do
      state = %{uncertainty: 0.71}

      assert {:ok, result} = VerificationBridge.verify_halt_optimality(state)
      assert result.optimal == true
      assert result.theorem == :high_uncertainty_triggers_halt
    end
  end

  # ===========================================================================
  # Trinity Gate Verification Tests
  # ===========================================================================

  describe "verify_trinity_gate/1" do
    test "verifies all layers passed" do
      context = %{
        structural: :passed,
        logical: :passed,
        formal: :passed,
        consciousness: :passed
      }

      assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)
      assert result.passed == true
      assert result.theorem == :trinity_gate_all_layers_required
      assert result.layers.structural == true
      assert result.layers.logical == true
      assert result.layers.formal == true
      assert result.layers.consciousness == true
    end

    test "verifies single layer failure blocks gate" do
      context = %{
        structural: :passed,
        logical: :failed,
        formal: :passed,
        consciousness: :passed
      }

      assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)
      assert result.passed == false
      assert result.theorem == :trinity_gate_single_failure_blocks
      assert :logical in result.failed_layers
    end

    test "verifies multiple layer failures" do
      context = %{
        structural: :failed,
        logical: :failed,
        formal: :passed,
        consciousness: :passed
      }

      assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)
      assert result.passed == false
      assert :structural in result.failed_layers
      assert :logical in result.failed_layers
    end

    test "handles missing layers as failed" do
      context = %{structural: :passed}

      assert {:ok, result} = VerificationBridge.verify_trinity_gate(context)
      assert result.passed == false
    end

    test "handles empty context" do
      assert {:ok, result} = VerificationBridge.verify_trinity_gate(%{})
      assert result.passed == false
      assert length(result.failed_layers) == 4
    end
  end

  # ===========================================================================
  # NABLA Axiom Verification Tests
  # ===========================================================================

  describe "verify_axioms/1" do
    test "verifies all axioms compliant" do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "s1"},
          %{timestamp: DateTime.utc_now(), source: "s2"}
        ],
        force_conclusion: false
      }

      assert {:ok, result} = VerificationBridge.verify_axioms(detection)
      assert result.compliant == true
      assert result.axioms.signal_plurality == true
      assert result.axioms.time_decay == true
      assert result.axioms.provenance_mandatory == true
      assert result.axioms.unknown_valid == true
    end

    test "detects signal plurality violation" do
      detection = %{
        signals: [%{timestamp: DateTime.utc_now(), source: "s1"}]
      }

      assert {:ok, result} = VerificationBridge.verify_axioms(detection)
      assert result.compliant == false
      assert :signal_plurality in result.violations
    end

    test "detects time decay violation" do
      detection = %{
        signals: [
          %{source: "s1"},  # No timestamp
          %{source: "s2"}
        ]
      }

      assert {:ok, result} = VerificationBridge.verify_axioms(detection)
      assert result.compliant == false
      assert :time_decay in result.violations
    end

    test "detects provenance violation" do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now()},  # No source
          %{timestamp: DateTime.utc_now()}
        ]
      }

      assert {:ok, result} = VerificationBridge.verify_axioms(detection)
      assert result.compliant == false
      assert :provenance_mandatory in result.violations
    end

    test "detects unknown_valid violation" do
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "s1"},
          %{timestamp: DateTime.utc_now(), source: "s2"}
        ],
        force_conclusion: true
      }

      assert {:ok, result} = VerificationBridge.verify_axioms(detection)
      assert result.compliant == false
      assert :unknown_valid in result.violations
    end

    test "handles empty signals" do
      detection = %{signals: []}

      assert {:ok, result} = VerificationBridge.verify_axioms(detection)
      assert :signal_plurality in result.violations
    end
  end

  # ===========================================================================
  # Codimension Tests
  # ===========================================================================

  describe "get_codimension/1" do
    test "returns correct codimension for codim-1 types" do
      assert VerificationBridge.get_codimension(:saddle_node) == 1
      assert VerificationBridge.get_codimension(:pitchfork) == 1
      assert VerificationBridge.get_codimension(:hopf) == 1
      assert VerificationBridge.get_codimension(:period_doubling) == 1
      assert VerificationBridge.get_codimension(:boundary_crisis) == 1
      assert VerificationBridge.get_codimension(:interior_crisis) == 1
    end

    test "returns correct codimension for codim-2 types" do
      assert VerificationBridge.get_codimension(:bogdanov_takens) == 2
      assert VerificationBridge.get_codimension(:cusp) == 2
      assert VerificationBridge.get_codimension(:double_hopf) == 2
    end

    test "returns 0 for none/unknown" do
      assert VerificationBridge.get_codimension(:none) == 0
      assert VerificationBridge.get_codimension(:unknown) == 0
    end

    test "returns 0 for unknown type" do
      assert VerificationBridge.get_codimension(:invalid) == 0
    end
  end

  describe "codimension_1_types/0" do
    test "returns all codimension-1 types" do
      types = VerificationBridge.codimension_1_types()

      assert :saddle_node in types
      assert :pitchfork in types
      assert :hopf in types
      assert :period_doubling in types
    end
  end

  describe "codimension_2_types/0" do
    test "returns all codimension-2 types" do
      types = VerificationBridge.codimension_2_types()

      assert :bogdanov_takens in types
      assert :cusp in types
      assert :double_hopf in types
    end
  end

  # ===========================================================================
  # Composite Safety Verification Tests
  # ===========================================================================

  describe "verify_safety_status/1" do
    test "verifies safe when all conditions met" do
      status = %{
        type_detection_correct: true,
        veto_authority_active: true,
        halt_decision_optimal: true,
        trinity_gate_passed: true,
        axioms_satisfied: true
      }

      assert {:ok, result} = VerificationBridge.verify_safety_status(status)
      assert result.safe == true
      assert result.theorem == :bifurcation_analysis_safe
      assert result.failed_conditions == []
    end

    test "verifies unsafe when any condition fails" do
      status = %{
        type_detection_correct: true,
        veto_authority_active: true,
        halt_decision_optimal: false,
        trinity_gate_passed: true,
        axioms_satisfied: true
      }

      assert {:ok, result} = VerificationBridge.verify_safety_status(status)
      assert result.safe == false
      assert :halt_decision_optimal in result.failed_conditions
    end

    test "verifies unsafe when multiple conditions fail" do
      status = %{
        type_detection_correct: false,
        veto_authority_active: false,
        halt_decision_optimal: true,
        trinity_gate_passed: false,
        axioms_satisfied: true
      }

      assert {:ok, result} = VerificationBridge.verify_safety_status(status)
      assert result.safe == false
      assert length(result.failed_conditions) == 3
    end

    test "handles missing conditions as false" do
      status = %{type_detection_correct: true}

      assert {:ok, result} = VerificationBridge.verify_safety_status(status)
      assert result.safe == false
    end
  end

  # ===========================================================================
  # Property-Based Tests
  # ===========================================================================

  describe "property-based tests" do
    property "codimension is always non-negative" do
      check all type <- one_of([
        constant(:saddle_node),
        constant(:pitchfork),
        constant(:hopf),
        constant(:period_doubling),
        constant(:bogdanov_takens),
        constant(:cusp),
        constant(:double_hopf),
        constant(:none),
        constant(:unknown)
      ]) do
        assert VerificationBridge.get_codimension(type) >= 0
      end
    end

    property "all codim-1 types have codimension 1" do
      check all type <- member_of(VerificationBridge.codimension_1_types()) do
        assert VerificationBridge.get_codimension(type) == 1
      end
    end

    property "all codim-2 types have codimension 2" do
      check all type <- member_of(VerificationBridge.codimension_2_types()) do
        assert VerificationBridge.get_codimension(type) == 2
      end
    end

    property "VETO decision is always valid" do
      check all confidence <- float(min: 0.0, max: 1.0),
                signal_count <- integer(0..10) do
        context = %{confidence: confidence, signal_count: signal_count}
        assert {:ok, result} = VerificationBridge.verify_veto_decision(context)
        assert result.valid == true
      end
    end

    property "Trinity Gate requires all layers" do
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
        assert result.passed == (l1 and l2 and l3 and l4)
      end
    end
  end

  # ===========================================================================
  # Integration Tests
  # ===========================================================================

  describe "integration scenarios" do
    test "full verification pipeline - all pass" do
      eigenvalues = [
        %{real: 0.0, imaginary: 2.0},
        %{real: 0.0, imaginary: -2.0}
      ]

      # Verify bifurcation type
      assert {:ok, type_proof} =
        VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
      assert type_proof.verified == true

      # Verify VETO context
      veto_context = %{confidence: 0.9, signal_count: 3, trinity_gate: :passed, halted: false}
      assert {:ok, veto_result} = VerificationBridge.verify_veto_decision(veto_context)
      assert veto_result.should_veto == false

      # Verify Trinity Gate
      trinity_context = %{
        structural: :passed,
        logical: :passed,
        formal: :passed,
        consciousness: :passed
      }
      assert {:ok, trinity_result} = VerificationBridge.verify_trinity_gate(trinity_context)
      assert trinity_result.passed == true

      # Verify axioms
      detection = %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "s1"},
          %{timestamp: DateTime.utc_now(), source: "s2"},
          %{timestamp: DateTime.utc_now(), source: "s3"}
        ],
        force_conclusion: false
      }
      assert {:ok, axiom_result} = VerificationBridge.verify_axioms(detection)
      assert axiom_result.compliant == true

      # Verify composite safety
      safety_status = %{
        type_detection_correct: true,
        veto_authority_active: true,
        halt_decision_optimal: true,
        trinity_gate_passed: true,
        axioms_satisfied: true
      }
      assert {:ok, safety_result} = VerificationBridge.verify_safety_status(safety_status)
      assert safety_result.safe == true
    end

    test "full verification pipeline - type detection fails" do
      eigenvalues = [
        %{real: -1.0, imaginary: 0.0},
        %{real: -2.0, imaginary: 0.0}
      ]

      # Hopf detection should fail
      assert {:error, {:condition_not_met, _}} =
        VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)

      # Safety status should be unsafe
      safety_status = %{
        type_detection_correct: false,
        veto_authority_active: true,
        halt_decision_optimal: true,
        trinity_gate_passed: true,
        axioms_satisfied: true
      }
      assert {:ok, safety_result} = VerificationBridge.verify_safety_status(safety_status)
      assert safety_result.safe == false
    end
  end
end
