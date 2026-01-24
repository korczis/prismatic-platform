defmodule PrismaticBifurcation.Decision.HaltDecisionTest do
  @moduledoc """
  Tests for HALT as First-Class Decision.

  Validates that HALT decisions are:
  - Properly evaluated with expected value analysis
  - Correctly classified by type
  - Generate appropriate resumption conditions
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Decision.HaltDecision

  # ---------------------------------------------------------------------------
  # Test Fixtures
  # ---------------------------------------------------------------------------

  defp high_uncertainty_state do
    # High uncertainty makes EV of action very negative
    # EV(action) = benefit - cost - (uncertainty * potential_downside)
    # With uncertainty = 0.8 and default potential_downside = benefit * 2 = 1.2
    # EV(action) = 0.6 - 0.3 - (0.8 * 1.2) = 0.3 - 0.96 = -0.66
    # EV(halt) = -0.1 (opportunity cost)
    # So halt should be optimal
    %{
      confidence: 0.3,
      uncertainty: 0.8,
      volatility: 0.6,
      signals: [%{id: 1}, %{id: 2}]
    }
  end

  defp low_uncertainty_state do
    %{
      confidence: 0.85,
      uncertainty: 0.15,
      volatility: 0.2,
      signals: [%{id: 1}, %{id: 2}, %{id: 3}]
    }
  end

  defp contradiction_state do
    %{
      confidence: 0.5,
      uncertainty: 0.5,
      has_contradictions: true,
      contradiction_count: 2,
      signals: [%{id: 1}, %{id: 2}]
    }
  end

  defp low_signal_state do
    %{
      confidence: 0.4,
      uncertainty: 0.6,
      signals: [%{id: 1}]
    }
  end

  defp standard_decision_state do
    %{
      potential_actions: [:proceed, :defer, :escalate],
      action_costs: %{proceed: 0.3, defer: 0.1, escalate: 0.2},
      action_benefits: %{proceed: 0.6, defer: 0.3, escalate: 0.4},
      opportunity_cost: 0.1,
      reversibility: 0.7
    }
  end

  # ---------------------------------------------------------------------------
  # evaluate_halt_optimality/2 Tests
  # ---------------------------------------------------------------------------

  describe "evaluate_halt_optimality/2" do
    test "HALT is optimal when uncertainty high" do
      state = high_uncertainty_state()
      # Create decision state with high potential downside to make EV(action) < EV(halt)
      decision_state = %{
        potential_actions: [:proceed],
        action_costs: %{proceed: 0.3},
        action_benefits: %{proceed: 0.5},
        opportunity_cost: 0.05,
        # Low reversibility means high potential downside
        reversibility: 0.2
      }

      result = HaltDecision.evaluate_halt_optimality(state, decision_state)

      # With uncertainty 0.8 and low reversibility (0.2), potential_downside = 0.5 * 0.8 * 2 = 0.8
      # EV(action) = 0.5 - 0.3 - (0.8 * 0.8) = 0.2 - 0.64 = -0.44
      # EV(halt) = -0.05
      # So halt should be optimal
      assert result.halt_is_optimal
      assert result.type in [:halt_gather_data, :halt_await_clarity]
      assert result.expected_value_of_halt > result.expected_value_of_action
    end

    test "HALT is not optimal when uncertainty low and action beneficial" do
      state = low_uncertainty_state()
      decision_state = standard_decision_state()

      result = HaltDecision.evaluate_halt_optimality(state, decision_state)

      refute result.halt_is_optimal
      assert result.expected_value_of_action > result.expected_value_of_halt
    end

    test "generates resumption conditions" do
      state = high_uncertainty_state()
      decision_state = standard_decision_state()

      result = HaltDecision.evaluate_halt_optimality(state, decision_state)

      assert is_list(result.resumption_conditions)
      assert length(result.resumption_conditions) > 0
    end

    test "includes alternative actions" do
      state = high_uncertainty_state()
      decision_state = standard_decision_state()

      result = HaltDecision.evaluate_halt_optimality(state, decision_state)

      assert result.alternative_actions == [:proceed, :defer, :escalate]
    end

    test "includes reasoning explanation" do
      state = high_uncertainty_state()
      decision_state = standard_decision_state()

      result = HaltDecision.evaluate_halt_optimality(state, decision_state)

      assert is_binary(result.reasoning)
      assert String.length(result.reasoning) > 0
    end
  end

  # ---------------------------------------------------------------------------
  # expected_value_comparison/2 Tests
  # ---------------------------------------------------------------------------

  describe "expected_value_comparison/2" do
    test "calculates EV for halt and action" do
      state = %{uncertainty: 0.5}
      decision_state = standard_decision_state()

      {ev_halt, ev_action} = HaltDecision.expected_value_comparison(state, decision_state)

      assert is_float(ev_halt)
      assert is_float(ev_action)
      assert ev_halt < 0
    end

    test "EV of halt equals negative opportunity cost" do
      state = %{uncertainty: 0.3}
      decision_state = %{opportunity_cost: 0.15, potential_actions: [:x], action_costs: %{}, action_benefits: %{}}

      {ev_halt, _ev_action} = HaltDecision.expected_value_comparison(state, decision_state)

      assert ev_halt == -0.15
    end

    test "handles single action atom" do
      state = %{uncertainty: 0.4}

      {ev_halt, ev_action} = HaltDecision.expected_value_comparison(state, :proceed)

      assert is_float(ev_halt)
      assert is_float(ev_action)
    end
  end

  # ---------------------------------------------------------------------------
  # classify_halt_type/2 Tests
  # ---------------------------------------------------------------------------

  describe "classify_halt_type/2" do
    test "returns :halt_resolve_contradiction when contradictions present" do
      state = contradiction_state()

      assert :halt_resolve_contradiction = HaltDecision.classify_halt_type(state, %{})
    end

    test "returns :halt_gather_data when few signals" do
      state = low_signal_state()

      assert :halt_gather_data = HaltDecision.classify_halt_type(state, %{})
    end

    test "returns :halt_await_clarity when high uncertainty" do
      state = %{
        confidence: 0.6,
        uncertainty: 0.75,
        signals: [%{id: 1}, %{id: 2}, %{id: 3}]
      }

      assert :halt_await_clarity = HaltDecision.classify_halt_type(state, %{})
    end

    test "returns :halt_escalate when authority required" do
      state = %{confidence: 0.7, signals: [%{id: 1}, %{id: 2}, %{id: 3}]}
      context = %{requires_authority: true}

      assert :halt_escalate = HaltDecision.classify_halt_type(state, context)
    end

    test "returns :halt_indefinite when permanent" do
      state = %{confidence: 0.7, signals: [%{id: 1}, %{id: 2}, %{id: 3}]}
      context = %{is_permanent: true}

      assert :halt_indefinite = HaltDecision.classify_halt_type(state, context)
    end
  end

  # ---------------------------------------------------------------------------
  # generate_resumption_conditions/2 Tests
  # ---------------------------------------------------------------------------

  describe "generate_resumption_conditions/2" do
    test "generates conditions for :halt_gather_data" do
      state = low_signal_state()

      conditions = HaltDecision.generate_resumption_conditions(:halt_gather_data, state)

      assert is_list(conditions)
      assert length(conditions) >= 3
      assert Enum.any?(conditions, &String.contains?(&1, "signal"))
    end

    test "generates conditions for :halt_resolve_contradiction" do
      state = contradiction_state()

      conditions = HaltDecision.generate_resumption_conditions(:halt_resolve_contradiction, state)

      assert is_list(conditions)
      assert Enum.any?(conditions, &String.contains?(&1, "contradiction"))
    end

    test "generates conditions for :halt_await_clarity" do
      state = high_uncertainty_state()

      conditions = HaltDecision.generate_resumption_conditions(:halt_await_clarity, state)

      assert is_list(conditions)
      assert Enum.any?(conditions, &String.contains?(&1, "volatility"))
    end

    test "generates conditions for :halt_escalate" do
      state = %{}

      conditions = HaltDecision.generate_resumption_conditions(:halt_escalate, state)

      assert is_list(conditions)
      assert Enum.any?(conditions, &String.contains?(&1, "Human"))
    end

    test "generates conditions for :halt_indefinite" do
      state = %{}

      conditions = HaltDecision.generate_resumption_conditions(:halt_indefinite, state)

      assert is_list(conditions)
      assert Enum.any?(conditions, &String.contains?(&1, "override"))
    end
  end

  # ---------------------------------------------------------------------------
  # resumption_conditions_met?/2 Tests
  # ---------------------------------------------------------------------------

  describe "resumption_conditions_met?/2" do
    test "returns true for :halt_gather_data when new signals arrive" do
      halt_decision = %{type: :halt_gather_data}
      context = %{new_signals_count: 3}

      assert HaltDecision.resumption_conditions_met?(halt_decision, context)
    end

    test "returns false for :halt_gather_data when insufficient signals" do
      halt_decision = %{type: :halt_gather_data}
      context = %{new_signals_count: 1}

      refute HaltDecision.resumption_conditions_met?(halt_decision, context)
    end

    test "returns true for :halt_resolve_contradiction when resolved" do
      halt_decision = %{type: :halt_resolve_contradiction}
      context = %{has_contradictions: false}

      assert HaltDecision.resumption_conditions_met?(halt_decision, context)
    end

    test "returns true for :halt_await_clarity when volatility low" do
      halt_decision = %{type: :halt_await_clarity}
      context = %{volatility: 0.2}

      assert HaltDecision.resumption_conditions_met?(halt_decision, context)
    end

    test "returns true for :halt_escalate when human decided" do
      halt_decision = %{type: :halt_escalate}
      context = %{human_decision_made: true}

      assert HaltDecision.resumption_conditions_met?(halt_decision, context)
    end

    test "returns true for :halt_indefinite only with manual override" do
      halt_decision = %{type: :halt_indefinite}
      context = %{manual_override: true}

      assert HaltDecision.resumption_conditions_met?(halt_decision, context)
    end

    test "returns false for :halt_indefinite without override" do
      halt_decision = %{type: :halt_indefinite}
      context = %{manual_override: false}

      refute HaltDecision.resumption_conditions_met?(halt_decision, context)
    end
  end

  # ---------------------------------------------------------------------------
  # estimated_duration/1 Tests
  # ---------------------------------------------------------------------------

  describe "estimated_duration/1" do
    test "returns hours for :halt_gather_data" do
      assert 24 = HaltDecision.estimated_duration(:halt_gather_data)
    end

    test "returns hours for :halt_resolve_contradiction" do
      assert 72 = HaltDecision.estimated_duration(:halt_resolve_contradiction)
    end

    test "returns hours for :halt_await_clarity" do
      assert 168 = HaltDecision.estimated_duration(:halt_await_clarity)
    end

    test "returns :indefinite for :halt_escalate" do
      assert :indefinite = HaltDecision.estimated_duration(:halt_escalate)
    end

    test "returns :indefinite for :halt_indefinite" do
      assert :indefinite = HaltDecision.estimated_duration(:halt_indefinite)
    end
  end
end
