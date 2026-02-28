defmodule PrismaticBifurcation.Lean4.VerificationBridgePropertyTest do
  @moduledoc """
  Property-based tests for Lean4 Verification Bridge.

  SIERRA Squad - ARCHER SUPREME Phase 7
  Tests formal verification theorem prover integration with mathematical rigor.

  Coverage:
  - Formal proof generation properties
  - Theorem validation consistency
  - Trinity Gate logical properties
  - NABLA axiom enforcement
  - Cross-bifurcation type properties
  - Numerical tolerance properties
  - Codimension algebraic properties
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Lean4.VerificationBridge

  # ===========================================================================
  # Property Test Generators
  # ===========================================================================

  defp gen_eigenvalue do
    gen all real <- float(min: -10.0, max: 10.0),
            imaginary <- float(min: -10.0, max: 10.0) do
      %{real: real, imaginary: imaginary}
    end
  end

  defp gen_zero_eigenvalue do
    constant(%{real: 0.0, imaginary: 0.0})
  end

  defp gen_zero_eigenvalue_with_tolerance do
    gen all real <- float(min: -1.0e-11, max: 1.0e-11),
            imaginary <- float(min: -1.0e-11, max: 1.0e-11) do
      %{real: real, imaginary: imaginary}
    end
  end

  defp gen_imaginary_eigenvalue_pair do
    gen all omega <- float(min: 0.1, max: 10.0) do
      [
        %{real: 0.0, imaginary: omega},
        %{real: 0.0, imaginary: -omega}
      ]
    end
  end

  defp gen_conjugate_pair do
    gen all real <- float(min: -2.0, max: 2.0),
            imag <- float(min: 0.1, max: 5.0) do
      [
        %{real: real, imaginary: imag},
        %{real: real, imaginary: -imag}
      ]
    end
  end

  defp gen_single_zero_eigenvalue_list do
    gen all other <- gen_eigenvalue() do
      # Ensure other is NOT zero
      if abs(other.real) < 1.0e-11 and abs(other.imaginary) < 1.0e-11 do
        [%{real: 0.0, imaginary: 0.0}, %{real: -1.0, imaginary: 0.0}]
      else
        [%{real: 0.0, imaginary: 0.0}, other]
      end
    end
  end

  defp gen_double_zero_eigenvalue_list do
    gen all extra <- list_of(gen_eigenvalue(), min_length: 0, max_length: 2) do
      [%{real: 0.0, imaginary: 0.0}, %{real: 0.0, imaginary: 0.0}] ++ extra
    end
  end

  defp gen_bifurcation_type do
    member_of([
      :saddle_node,
      :hopf,
      :pitchfork,
      :period_doubling,
      :bogdanov_takens,
      :double_hopf,
      :cusp,
      :boundary_crisis,
      :interior_crisis,
      :none,
      :unknown
    ])
  end

  defp gen_veto_context do
    gen all confidence <- float(min: 0.0, max: 1.0),
            signal_count <- integer(0..10),
            trinity_gate <- member_of([:passed, :failed, :unknown]),
            halted <- boolean() do
      %{
        confidence: confidence,
        signal_count: signal_count,
        trinity_gate: trinity_gate,
        halted: halted
      }
    end
  end

  defp gen_halt_state do
    gen all uncertainty <- float(min: 0.0, max: 1.0),
            ev_halt <- float(min: -1.0, max: 1.0),
            ev_action <- float(min: -1.0, max: 1.0) do
      %{
        uncertainty: uncertainty,
        ev_halt: ev_halt,
        ev_action: ev_action
      }
    end
  end

  defp gen_trinity_context do
    gen all structural <- member_of([:passed, :failed]),
            logical <- member_of([:passed, :failed]),
            formal <- member_of([:passed, :failed]),
            consciousness <- member_of([:passed, :failed]) do
      %{
        structural: structural,
        logical: logical,
        formal: formal,
        consciousness: consciousness
      }
    end
  end

  defp gen_signal do
    gen all timestamp <- constant(DateTime.utc_now()),
            source <- member_of(["detector1", "detector2", "detector3", "system"]),
            value <- float() do
      %{
        timestamp: timestamp,
        source: source,
        value: value
      }
    end
  end

  defp gen_axiom_detection do
    gen all signals <- list_of(gen_signal(), min_length: 0, max_length: 5),
            force_conclusion <- boolean() do
      %{
        signals: signals,
        force_conclusion: force_conclusion
      }
    end
  end

  # ===========================================================================
  # Bifurcation Type Verification Properties
  # ===========================================================================

  describe "verify_bifurcation_type/2 - universal properties" do
    property "always returns {:ok, proof} or {:error, reason} tuple" do
      check all type <- gen_bifurcation_type(),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 0, max_length: 10),
                max_runs: 100 do
        result = VerificationBridge.verify_bifurcation_type(type, eigenvalues)

        case result do
          {:ok, _} -> assert true
          {:error, _} -> assert true
          _ -> flunk("Expected {:ok, _} or {:error, _}, got: #{inspect(result)}")
        end
      end
    end

    property "proof structure contains theorem field" do
      check all type <- gen_bifurcation_type(),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 4),
                max_runs: 50 do
        case VerificationBridge.verify_bifurcation_type(type, eigenvalues) do
          {:ok, proof} ->
            assert Map.has_key?(proof, :theorem)
            assert is_atom(proof.theorem)
            assert Map.has_key?(proof, :verified)
            assert is_boolean(proof.verified)
            assert Map.has_key?(proof, :codimension)
            assert is_integer(proof.codimension)

          {:error, _reason} ->
            assert true
        end
      end
    end

    property "codimension is always non-negative" do
      check all type <- gen_bifurcation_type(),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 4),
                max_runs: 50 do
        case VerificationBridge.verify_bifurcation_type(type, eigenvalues) do
          {:ok, proof} ->
            assert proof.codimension >= 0

          {:error, _} ->
            assert true
        end
      end
    end

    property "verified true implies codimension > 0 for real bifurcations" do
      check all type <- member_of([:saddle_node, :hopf, :pitchfork, :bogdanov_takens]),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 4),
                max_runs: 50 do
        case VerificationBridge.verify_bifurcation_type(type, eigenvalues) do
          {:ok, proof} ->
            if proof.verified do
              assert proof.codimension > 0
            end

          {:error, _} ->
            assert true
        end
      end
    end
  end

  describe "verify_bifurcation_type/2 - saddle-node properties" do
    property "accepts exactly one zero eigenvalue" do
      check all eigenvalues <- gen_single_zero_eigenvalue_list(),
                max_runs: 50 do
        result = VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)
        assert {:ok, proof} = result
        assert proof.verified == true
        assert proof.codimension == 1
        assert proof.zero_count == 1
      end
    end

    property "rejects multiple zero eigenvalues" do
      check all eigenvalues <- gen_double_zero_eigenvalue_list(),
                max_runs: 50 do
        result = VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)
        assert {:error, {:condition_not_met, _}} = result
      end
    end

    property "zero eigenvalue count is accurate" do
      check all eigenvalues <- gen_single_zero_eigenvalue_list(),
                max_runs: 30 do
        {:ok, proof} = VerificationBridge.verify_bifurcation_type(:saddle_node, eigenvalues)

        # Count zeros manually
        manual_count =
          Enum.count(eigenvalues, fn ev ->
            abs(ev.real) < 1.0e-10 and abs(ev.imaginary) < 1.0e-10
          end)

        assert proof.zero_count == manual_count
      end
    end
  end

  describe "verify_bifurcation_type/2 - Hopf properties" do
    property "accepts conjugate imaginary pairs" do
      check all eigenvalues <- gen_imaginary_eigenvalue_pair(),
                max_runs: 50 do
        result = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)
        assert {:ok, proof} = result
        assert proof.verified == true
        assert proof.codimension == 1
      end
    end

    property "conjugate pair validation is symmetric" do
      check all omega <- float(min: 0.1, max: 10.0),
                max_runs: 30 do
        # Forward order
        eigenvalues1 = [
          %{real: 0.0, imaginary: omega},
          %{real: 0.0, imaginary: -omega}
        ]

        # Reverse order
        eigenvalues2 = [
          %{real: 0.0, imaginary: -omega},
          %{real: 0.0, imaginary: omega}
        ]

        result1 = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues1)
        result2 = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues2)

        assert {:ok, _} = result1
        assert {:ok, _} = result2
      end
    end
  end

  describe "verify_bifurcation_type/2 - numerical tolerance properties" do
    property "treats near-zero as zero within epsilon" do
      check all eigenvalues <- list_of(gen_zero_eigenvalue_with_tolerance(), length: 1),
                other <- gen_eigenvalue(),
                max_runs: 50 do
        full_eigenvalues = eigenvalues ++ [other]
        result = VerificationBridge.verify_bifurcation_type(:saddle_node, full_eigenvalues)

        # Should accept near-zero as zero
        assert {:ok, proof} = result
        assert proof.zero_count == 1
      end
    end

    property "scale invariance for imaginary eigenvalues" do
      check all omega <- float(min: 0.1, max: 10.0),
                scale <- float(min: 0.1, max: 100.0),
                max_runs: 30 do
        eigenvalues1 = [
          %{real: 0.0, imaginary: omega},
          %{real: 0.0, imaginary: -omega}
        ]

        eigenvalues2 = [
          %{real: 0.0, imaginary: omega * scale},
          %{real: 0.0, imaginary: -omega * scale}
        ]

        result1 = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues1)
        result2 = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues2)

        # Both should succeed
        assert {:ok, _} = result1
        assert {:ok, _} = result2
      end
    end
  end

  # ===========================================================================
  # VETO Decision Properties
  # ===========================================================================

  describe "verify_veto_decision/1 properties" do
    property "always returns {:ok, result} with valid field" do
      check all context <- gen_veto_context(),
                max_runs: 100 do
        result = VerificationBridge.verify_veto_decision(context)
        assert {:ok, veto_result} = result
        assert Map.has_key?(veto_result, :valid)
        assert Map.has_key?(veto_result, :should_veto)
        assert Map.has_key?(veto_result, :theorem)
        assert is_boolean(veto_result.valid)
        assert is_boolean(veto_result.should_veto)
      end
    end

    property "low confidence always triggers veto" do
      check all confidence <- float(min: 0.0, max: 0.59),
                signal_count <- integer(0..10),
                max_runs: 50 do
        context = %{confidence: confidence, signal_count: signal_count}
        {:ok, result} = VerificationBridge.verify_veto_decision(context)

        assert result.should_veto == true
        assert result.theorem == :low_confidence_triggers_veto
      end
    end

    property "high confidence with sufficient signals allows proceed" do
      check all confidence <- float(min: 0.7, max: 1.0),
                signal_count <- integer(2..10),
                max_runs: 50 do
        context = %{
          confidence: confidence,
          signal_count: signal_count,
          trinity_gate: :passed,
          halted: false
        }

        {:ok, result} = VerificationBridge.verify_veto_decision(context)
        assert result.should_veto == false
        assert result.theorem == :veto_ensures_integrity
      end
    end

    property "signal plurality violation triggers veto" do
      check all signal_count <- integer(0..1),
                confidence <- float(min: 0.7, max: 1.0),
                max_runs: 50 do
        context = %{confidence: confidence, signal_count: signal_count}
        {:ok, result} = VerificationBridge.verify_veto_decision(context)

        assert result.should_veto == true
        assert result.theorem == :signal_plurality_enforced
      end
    end

    property "VETO decision is deterministic for same input" do
      check all context <- gen_veto_context(),
                max_runs: 50 do
        result1 = VerificationBridge.verify_veto_decision(context)
        result2 = VerificationBridge.verify_veto_decision(context)

        assert result1 == result2
      end
    end
  end

  # ===========================================================================
  # HALT Optimality Properties
  # ===========================================================================

  describe "verify_halt_optimality/1 properties" do
    property "always returns {:ok, result} with optimal field" do
      check all state <- gen_halt_state(),
                max_runs: 100 do
        result = VerificationBridge.verify_halt_optimality(state)
        assert {:ok, halt_result} = result
        assert Map.has_key?(halt_result, :optimal)
        assert Map.has_key?(halt_result, :theorem)
        assert is_boolean(halt_result.optimal)
      end
    end

    property "high uncertainty triggers HALT" do
      check all uncertainty <- float(min: 0.71, max: 1.0),
                max_runs: 50 do
        state = %{uncertainty: uncertainty}
        {:ok, result} = VerificationBridge.verify_halt_optimality(state)

        assert result.optimal == true
        assert result.theorem == :high_uncertainty_triggers_halt
      end
    end

    property "EV(halt) > EV(action) implies HALT optimal" do
      check all ev_halt <- float(min: -1.0, max: 1.0),
                ev_action <- float(min: -1.0, max: 1.0),
                max_runs: 50 do
        state = %{
          uncertainty: 0.5,
          ev_halt: ev_halt,
          ev_action: ev_action
        }

        {:ok, result} = VerificationBridge.verify_halt_optimality(state)

        if ev_halt > ev_action do
          assert result.optimal == true
          assert result.theorem == :halt_is_valid_decision
        end
      end
    end

    property "HALT decision respects expected value ordering" do
      check all ev_halt <- float(min: -1.0, max: 1.0),
                delta <- float(min: 0.1, max: 1.0),
                max_runs: 50 do
        state_halt_better = %{
          uncertainty: 0.5,
          ev_halt: ev_halt + delta,
          ev_action: ev_halt
        }

        state_action_better = %{
          uncertainty: 0.5,
          ev_halt: ev_halt,
          ev_action: ev_halt + delta
        }

        {:ok, result_halt} = VerificationBridge.verify_halt_optimality(state_halt_better)
        {:ok, result_action} = VerificationBridge.verify_halt_optimality(state_action_better)

        assert result_halt.optimal == true
        assert result_action.optimal == false
      end
    end
  end

  # ===========================================================================
  # Trinity Gate Properties
  # ===========================================================================

  describe "verify_trinity_gate/1 properties" do
    property "all layers passed implies gate passes" do
      check all _seed <- integer(),
                max_runs: 50 do
        context = %{
          structural: :passed,
          logical: :passed,
          formal: :passed,
          consciousness: :passed
        }

        {:ok, result} = VerificationBridge.verify_trinity_gate(context)
        assert result.passed == true
        assert result.theorem == :trinity_gate_all_layers_required
      end
    end

    property "any layer failed implies gate fails" do
      check all context <- gen_trinity_context(),
                max_runs: 100 do
        {:ok, result} = VerificationBridge.verify_trinity_gate(context)

        has_failure =
          context.structural == :failed or
            context.logical == :failed or
            context.formal == :failed or
            context.consciousness == :failed

        if has_failure do
          assert result.passed == false
          assert result.theorem == :trinity_gate_single_failure_blocks
        end
      end
    end

    property "failed layers list is accurate" do
      check all context <- gen_trinity_context(),
                max_runs: 50 do
        {:ok, result} = VerificationBridge.verify_trinity_gate(context)

        if result.passed == false do
          # Count expected failures
          expected_failures = []

          expected_failures =
            if context.structural == :failed,
              do: [:structural | expected_failures],
              else: expected_failures

          expected_failures =
            if context.logical == :failed,
              do: [:logical | expected_failures],
              else: expected_failures

          expected_failures =
            if context.formal == :failed,
              do: [:formal | expected_failures],
              else: expected_failures

          expected_failures =
            if context.consciousness == :failed,
              do: [:consciousness | expected_failures],
              else: expected_failures

          assert length(result.failed_layers) == length(expected_failures)
        end
      end
    end

    property "Trinity Gate validation is monotonic" do
      check all _seed <- integer(),
                max_runs: 30 do
        # All passed
        context_all = %{
          structural: :passed,
          logical: :passed,
          formal: :passed,
          consciousness: :passed
        }

        # One failed
        context_one = %{
          structural: :failed,
          logical: :passed,
          formal: :passed,
          consciousness: :passed
        }

        {:ok, result_all} = VerificationBridge.verify_trinity_gate(context_all)
        {:ok, result_one} = VerificationBridge.verify_trinity_gate(context_one)

        # Adding failures cannot make gate pass
        assert result_all.passed == true
        assert result_one.passed == false
      end
    end
  end

  # ===========================================================================
  # NABLA Axiom Properties
  # ===========================================================================

  describe "verify_axioms/1 properties" do
    property "always returns {:ok, result} with compliant field" do
      check all detection <- gen_axiom_detection(),
                max_runs: 100 do
        result = VerificationBridge.verify_axioms(detection)
        assert {:ok, axiom_result} = result
        assert Map.has_key?(axiom_result, :compliant)
        assert Map.has_key?(axiom_result, :axioms)
        assert Map.has_key?(axiom_result, :violations)
        assert is_boolean(axiom_result.compliant)
        assert is_map(axiom_result.axioms)
        assert is_list(axiom_result.violations)
      end
    end

    property "signal count >= 2 satisfies signal plurality" do
      check all signal_count <- integer(2..10),
                max_runs: 50 do
        signals =
          Enum.map(1..signal_count, fn i ->
            %{
              timestamp: DateTime.utc_now(),
              source: "source#{i}"
            }
          end)

        detection = %{signals: signals, force_conclusion: false}
        {:ok, result} = VerificationBridge.verify_axioms(detection)

        assert result.axioms.signal_plurality == true
        assert :signal_plurality not in result.violations
      end
    end

    property "signal count < 2 violates signal plurality" do
      check all signal_count <- member_of([0, 1]),
                max_runs: 50 do
        signals =
          case signal_count do
            0 ->
              []

            1 ->
              [%{timestamp: DateTime.utc_now(), source: "source1"}]
          end

        detection = %{signals: signals}
        {:ok, result} = VerificationBridge.verify_axioms(detection)

        assert result.axioms.signal_plurality == false
        assert :signal_plurality in result.violations
      end
    end

    property "all signals with timestamps satisfy time decay" do
      check all signal_count <- integer(2..10),
                max_runs: 50 do
        signals =
          Enum.map(1..signal_count, fn i ->
            %{
              timestamp: DateTime.utc_now(),
              source: "source#{i}"
            }
          end)

        detection = %{signals: signals}
        {:ok, result} = VerificationBridge.verify_axioms(detection)

        assert result.axioms.time_decay == true
        assert :time_decay not in result.violations
      end
    end

    property "compliant true implies no violations" do
      check all detection <- gen_axiom_detection(),
                max_runs: 50 do
        {:ok, result} = VerificationBridge.verify_axioms(detection)

        if result.compliant do
          assert result.violations == []
        end
      end
    end
  end

  # ===========================================================================
  # Codimension Properties
  # ===========================================================================

  describe "codimension properties" do
    property "codimension is consistent across calls" do
      check all type <- gen_bifurcation_type(),
                max_runs: 50 do
        codim1 = VerificationBridge.get_codimension(type)
        codim2 = VerificationBridge.get_codimension(type)

        assert codim1 == codim2
        assert is_integer(codim1)
        assert codim1 >= 0
      end
    end

    property "codimension-1 types have codimension 1" do
      check all type <- member_of(VerificationBridge.codimension_1_types()),
                max_runs: 50 do
        assert VerificationBridge.get_codimension(type) == 1
      end
    end

    property "codimension-2 types have codimension 2" do
      check all type <- member_of(VerificationBridge.codimension_2_types()),
                max_runs: 50 do
        assert VerificationBridge.get_codimension(type) == 2
      end
    end

    property "codimension lists are disjoint" do
      codim1 = MapSet.new(VerificationBridge.codimension_1_types())
      codim2 = MapSet.new(VerificationBridge.codimension_2_types())

      intersection = MapSet.intersection(codim1, codim2)
      assert MapSet.size(intersection) == 0
    end

    property "all bifurcation types have defined codimension" do
      types = [
        :saddle_node,
        :hopf,
        :pitchfork,
        :period_doubling,
        :bogdanov_takens,
        :cusp,
        :double_hopf,
        :boundary_crisis,
        :interior_crisis,
        :none,
        :unknown
      ]

      Enum.each(types, fn type ->
        codim = VerificationBridge.get_codimension(type)
        assert is_integer(codim)
        assert codim >= 0
      end)
    end
  end

  # ===========================================================================
  # Composite Safety Properties
  # ===========================================================================

  describe "verify_safety_status/1 properties" do
    property "all conditions true implies safe" do
      check all _seed <- integer(),
                max_runs: 50 do
        status = %{
          type_detection_correct: true,
          veto_authority_active: true,
          halt_decision_optimal: true,
          trinity_gate_passed: true,
          axioms_satisfied: true
        }

        {:ok, result} = VerificationBridge.verify_safety_status(status)
        assert result.safe == true
        assert result.failed_conditions == []
      end
    end

    property "any condition false implies unsafe" do
      conditions = [
        :type_detection_correct,
        :veto_authority_active,
        :halt_decision_optimal,
        :trinity_gate_passed,
        :axioms_satisfied
      ]

      for failed_condition <- conditions do
        status =
          Map.new(conditions, fn cond ->
            {cond, cond != failed_condition}
          end)

        {:ok, result} = VerificationBridge.verify_safety_status(status)
        assert result.safe == false
        assert failed_condition in result.failed_conditions
      end
    end

    property "failed conditions list is accurate" do
      check all type_correct <- boolean(),
                veto_active <- boolean(),
                halt_optimal <- boolean(),
                trinity_passed <- boolean(),
                axioms_satisfied <- boolean(),
                max_runs: 100 do
        status = %{
          type_detection_correct: type_correct,
          veto_authority_active: veto_active,
          halt_decision_optimal: halt_optimal,
          trinity_gate_passed: trinity_passed,
          axioms_satisfied: axioms_satisfied
        }

        {:ok, result} = VerificationBridge.verify_safety_status(status)

        # Count expected failures
        expected_failure_count =
          [type_correct, veto_active, halt_optimal, trinity_passed, axioms_satisfied]
          |> Enum.count(&(&1 == false))

        assert length(result.failed_conditions) == expected_failure_count
      end
    end
  end

  # ===========================================================================
  # Cross-Property Consistency Tests
  # ===========================================================================

  describe "cross-property consistency" do
    property "bifurcation verification codimension matches lookup" do
      check all type <- member_of([:saddle_node, :hopf, :pitchfork]),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 4),
                max_runs: 50 do
        expected_codim = VerificationBridge.get_codimension(type)

        case VerificationBridge.verify_bifurcation_type(type, eigenvalues) do
          {:ok, proof} ->
            assert proof.codimension == expected_codim

          {:error, _} ->
            assert true
        end
      end
    end

    property "unknown type allows any configuration (Axiom 5)" do
      check all eigenvalues <- list_of(gen_eigenvalue(), min_length: 0, max_length: 10),
                max_runs: 50 do
        {:ok, proof} = VerificationBridge.verify_bifurcation_type(:unknown, eigenvalues)
        assert proof.verified == true
        assert proof.theorem == :unknown_valid
      end
    end

    property "none type has zero codimension" do
      check all eigenvalues <- list_of(gen_eigenvalue(), min_length: 0, max_length: 10),
                max_runs: 50 do
        {:ok, proof} = VerificationBridge.verify_bifurcation_type(:none, eigenvalues)
        assert proof.codimension == 0
      end
    end
  end

  # ===========================================================================
  # Numerical Robustness Properties
  # ===========================================================================

  describe "numerical robustness properties" do
    property "handles extreme eigenvalue magnitudes" do
      check all magnitude <- float(min: 1.0e-100, max: 1.0e100),
                max_runs: 30 do
        eigenvalues = [
          %{real: 0.0, imaginary: magnitude},
          %{real: 0.0, imaginary: -magnitude}
        ]

        result = VerificationBridge.verify_bifurcation_type(:hopf, eigenvalues)

        case result do
          {:ok, _} -> assert true
          {:error, _} -> assert true
          _ -> flunk("Expected {:ok, _} or {:error, _}")
        end
      end
    end

    property "never crashes with malformed input" do
      check all type <- gen_bifurcation_type(),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 0, max_length: 20),
                max_runs: 100 do
        # Should always return result, never crash
        result = VerificationBridge.verify_bifurcation_type(type, eigenvalues)

        case result do
          {:ok, _} -> assert true
          {:error, _} -> assert true
          _ -> flunk("Expected {:ok, _} or {:error, _}")
        end
      end
    end

    property "empty context handling is consistent" do
      # VETO
      {:ok, veto_result} = VerificationBridge.verify_veto_decision(%{})
      assert is_boolean(veto_result.should_veto)

      # HALT
      {:ok, halt_result} = VerificationBridge.verify_halt_optimality(%{})
      assert is_boolean(halt_result.optimal)

      # Trinity Gate
      {:ok, trinity_result} = VerificationBridge.verify_trinity_gate(%{})
      assert is_boolean(trinity_result.passed)

      # Axioms
      {:ok, axiom_result} = VerificationBridge.verify_axioms(%{})
      assert is_boolean(axiom_result.compliant)
    end
  end

  # ===========================================================================
  # Theorem Consistency Properties
  # ===========================================================================

  describe "theorem consistency properties" do
    property "theorem field always present and valid" do
      check all type <- gen_bifurcation_type(),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 4),
                max_runs: 100 do
        case VerificationBridge.verify_bifurcation_type(type, eigenvalues) do
          {:ok, proof} ->
            assert is_atom(proof.theorem)
            assert to_string(proof.theorem) =~ ~r/[a-z_]+/

          {:error, _} ->
            assert true
        end
      end
    end

    property "lean4_proof field indicates formal verification reference" do
      check all type <- member_of([:saddle_node, :hopf, :pitchfork, :unknown]),
                eigenvalues <- list_of(gen_eigenvalue(), min_length: 2, max_length: 4),
                max_runs: 50 do
        case VerificationBridge.verify_bifurcation_type(type, eigenvalues) do
          {:ok, proof} ->
            if Map.has_key?(proof, :lean4_proof) do
              assert is_binary(proof.lean4_proof)
              assert String.length(proof.lean4_proof) > 0
            end

          {:error, _} ->
            assert true
        end
      end
    end
  end
end
