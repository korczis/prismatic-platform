defmodule PrismaticBifurcation.Epistemic.VetoAuthorityTest do
  @moduledoc """
  Tests for Epistemic VETO Authority.

  Validates that the VETO system correctly:
  - Blocks decisions with low confidence
  - Enforces Trinity Gate passage
  - Respects ignorance assessments
  - Detects knowledge boundary violations
  - Enforces NABLA axioms
  - Recommends HALT when appropriate
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Epistemic.VetoAuthority

  # ---------------------------------------------------------------------------
  # Test Fixtures
  # ---------------------------------------------------------------------------

  defp valid_decision_context do
    %{
      confidence: 0.8,
      signals: [
        %{id: 1, value: 0.5, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, value: 0.6, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      trinity_gate: :passed,
      ignorance_assessment: %{should_be_ignorant: false},
      knowledge_boundaries: [],
      axiom_context: %{
        signals: [
          %{timestamp: DateTime.utc_now(), source: "detector_a"},
          %{timestamp: DateTime.utc_now(), source: "detector_b"}
        ]
      }
    }
  end

  defp low_confidence_context do
    %{
      confidence: 0.3,
      signals: [
        %{id: 1, value: 0.5, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, value: 0.6, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      trinity_gate: :passed
    }
  end

  defp trinity_blocked_context do
    %{
      confidence: 0.8,
      signals: [
        %{id: 1, value: 0.5, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, value: 0.6, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      trinity_gate: {:blocked, :layer2, :hold, %{failure_mode: :prior_contradiction}}
    }
  end

  defp ignorance_required_context do
    %{
      confidence: 0.7,
      signals: [
        %{id: 1, value: 0.5, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, value: 0.6, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      trinity_gate: :passed,
      ignorance_assessment: %{
        should_be_ignorant: true,
        ignorance_type: :insufficient_evidence,
        confidence_in_ignorance: 0.9,
        reason: "Fewer than 2 evidence sources available"
      }
    }
  end

  defp boundary_violation_context do
    %{
      confidence: 0.7,
      signals: [
        %{id: 1, value: 0.5, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, value: 0.6, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      trinity_gate: :passed,
      knowledge_boundaries: [
        %{type: :predictive_horizon, crossed: true, margin: -0.1},
        %{type: :model_validity, crossed: false, margin: 0.3}
      ]
    }
  end

  defp axiom_violation_context do
    # Signal plurality violation - only 1 signal when minimum is 2
    %{
      confidence: 0.8,
      signals: [%{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"}],
      trinity_gate: :passed,
      axiom_context: %{
        signals: [%{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"}]
      }
    }
  end

  # ---------------------------------------------------------------------------
  # evaluate_veto/2 Tests
  # ---------------------------------------------------------------------------

  describe "evaluate_veto/2" do
    test "proceeds when all conditions satisfied" do
      context = valid_decision_context()

      assert {:proceed, analysis} = VetoAuthority.evaluate_veto(context)
      assert analysis.confidence == 0.8
      assert analysis.trinity_gate == :passed
    end

    test "vetoes when confidence below threshold" do
      context = low_confidence_context()

      assert {:veto, :low_confidence, details} = VetoAuthority.evaluate_veto(context)
      assert details.threshold == 0.6
      assert details.actual == 0.3
      assert details.deficit == 0.3
    end

    test "vetoes when confidence below custom threshold" do
      context = %{confidence: 0.75, signals: [], trinity_gate: :passed}

      assert {:veto, :low_confidence, details} =
               VetoAuthority.evaluate_veto(context, confidence_threshold: 0.8)

      assert details.threshold == 0.8
      assert details.actual == 0.75
    end

    test "vetoes when Trinity Gate blocked" do
      context = trinity_blocked_context()

      assert {:veto, :trinity_gate_failure, details} = VetoAuthority.evaluate_veto(context)
      assert details.layer == :layer2
      assert details.outcome == :hold
    end

    test "vetoes when ignorance required" do
      context = ignorance_required_context()

      assert {:veto, :ignorance_required, details} = VetoAuthority.evaluate_veto(context)
      assert details.ignorance_type == :insufficient_evidence
      assert details.confidence_in_ignorance == 0.9
    end

    test "vetoes when knowledge boundary crossed" do
      context = boundary_violation_context()

      assert {:veto, :knowledge_boundary_violation, details} = VetoAuthority.evaluate_veto(context)
      assert :predictive_horizon in details.boundaries_crossed
      assert details.count == 1
    end

    test "vetoes when axiom violated (signal plurality)" do
      context = axiom_violation_context()

      assert {:veto, :axiom_violation, details} = VetoAuthority.evaluate_veto(context)
      assert details.axiom == :signal_plurality
      assert String.contains?(details.reason, "Minimum 2 signals required")
    end

    test "vetoes when axiom violated (time decay - missing timestamps)" do
      context = %{
        confidence: 0.8,
        signals: [],
        trinity_gate: :passed,
        axiom_context: %{
          signals: [
            %{id: 1, source: "a"},
            %{id: 2, source: "b"}
          ]
        }
      }

      assert {:veto, :axiom_violation, details} = VetoAuthority.evaluate_veto(context)
      assert details.axiom == :time_decay
    end
  end

  # ---------------------------------------------------------------------------
  # halt_recommended?/1 Tests
  # ---------------------------------------------------------------------------

  describe "halt_recommended?/1" do
    test "recommends halt when uncertainty high" do
      state = %{
        uncertainty_level: 0.8,
        action_benefit: 0.5,
        action_cost: 0.3,
        halt_cost: 0.1
      }

      assert {true, reason} = VetoAuthority.halt_recommended?(state)
      assert String.contains?(reason, "High uncertainty")
    end

    test "recommends halt when EV(halt) > EV(action)" do
      state = %{
        uncertainty_level: 0.6,
        action_benefit: 0.3,
        action_cost: 0.4,
        halt_cost: 0.05,
        potential_downside: 0.8
      }

      assert {true, reason} = VetoAuthority.halt_recommended?(state)
      assert String.contains?(reason, "Expected value of HALT")
    end

    test "recommends action when EV(action) > EV(halt)" do
      state = %{
        uncertainty_level: 0.2,
        action_benefit: 0.8,
        action_cost: 0.2,
        halt_cost: 0.1,
        potential_downside: 0.3
      }

      assert {false, reason} = VetoAuthority.halt_recommended?(state)
      assert String.contains?(reason, "Action justified")
    end
  end

  # ---------------------------------------------------------------------------
  # non_action_valid?/2 Tests
  # ---------------------------------------------------------------------------

  describe "non_action_valid?/2" do
    test "returns true for low confidence + high irreversibility" do
      state = %{confidence: 0.3}
      action = %{irreversibility: 0.9, confidence: 0.5}

      assert VetoAuthority.non_action_valid?(state, action)
    end

    test "returns true when action confidence too low" do
      state = %{confidence: 0.7}
      action = %{confidence: 0.4}

      assert VetoAuthority.non_action_valid?(state, action)
    end

    test "returns true when no supporting signals" do
      state = %{confidence: 0.7}
      action = %{confidence: 0.7, supporting_signals: []}

      assert VetoAuthority.non_action_valid?(state, action)
    end

    test "returns false when action is permitted" do
      state = %{confidence: 0.8}

      action = %{
        confidence: 0.8,
        irreversibility: 0.3,
        supporting_signals: [%{id: 1}, %{id: 2}]
      }

      refute VetoAuthority.non_action_valid?(state, action)
    end
  end

  # ---------------------------------------------------------------------------
  # nmnd_transition_check/1 Tests
  # ---------------------------------------------------------------------------

  describe "nmnd_transition_check/1" do
    test "returns :execution when all criteria met" do
      context = %{
        confidence: 0.96,
        trinity_gate: :passed,
        axioms_satisfied: true,
        hard_stops_clear: true
      }

      assert :execution = VetoAuthority.nmnd_transition_check(context)
    end

    test "returns :exploration when confidence below threshold" do
      context = %{
        confidence: 0.90,
        trinity_gate: :passed,
        axioms_satisfied: true,
        hard_stops_clear: true
      }

      assert :exploration = VetoAuthority.nmnd_transition_check(context)
    end

    test "returns :exploration when trinity gate not passed" do
      context = %{
        confidence: 0.96,
        trinity_gate: :blocked,
        axioms_satisfied: true,
        hard_stops_clear: true
      }

      assert :exploration = VetoAuthority.nmnd_transition_check(context)
    end

    test "returns :exploration when axioms not satisfied" do
      context = %{
        confidence: 0.96,
        trinity_gate: :passed,
        axioms_satisfied: false,
        hard_stops_clear: true
      }

      assert :exploration = VetoAuthority.nmnd_transition_check(context)
    end

    test "returns :exploration when hard stops active" do
      context = %{
        confidence: 0.96,
        trinity_gate: :passed,
        axioms_satisfied: true,
        hard_stops_clear: false
      }

      assert :exploration = VetoAuthority.nmnd_transition_check(context)
    end
  end

  # ---------------------------------------------------------------------------
  # Threshold Getters Tests
  # ---------------------------------------------------------------------------

  describe "threshold getters" do
    test "confidence_threshold returns default" do
      assert VetoAuthority.confidence_threshold() == 0.6
    end

    test "nmnd_threshold returns transition threshold" do
      assert VetoAuthority.nmnd_threshold() == 0.95
    end
  end
end
