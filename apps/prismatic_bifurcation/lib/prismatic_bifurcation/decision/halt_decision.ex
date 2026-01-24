defmodule PrismaticBifurcation.Decision.HaltDecision do
  @moduledoc """
  HALT as a First-Class Decision in Bifurcation Analysis.

  HALT is not a failure mode - it is a valid, often optimal decision when
  epistemic conditions are not met for confident action.

  ## Philosophy

  > "The End of Comfortable Hesitation: No Doubts is turning off internal noise
  > when you already have the data. Hesitation is just fear dressed as deliberation."
  >
  > But HALT is different from hesitation. HALT is the **disciplined recognition**
  > that the data does not support action. It is epistemically principled inaction.

  ## HALT Types

  | Type | Description | Duration | Resumption Trigger |
  |------|-------------|----------|-------------------|
  | `:halt_gather_data` | Pause to collect more signals | Short (hours) | New signals arrive |
  | `:halt_resolve_contradiction` | Pause to resolve conflicts | Medium (days) | Contradiction resolved |
  | `:halt_await_clarity` | Wait for system to stabilize | Variable | Volatility decreases |
  | `:halt_escalate` | Transfer to higher authority | Until reviewed | Human decision |
  | `:halt_indefinite` | No action is the correct action | Indefinite | Context change |

  ## Expected Value Analysis

  HALT is optimal when:

      EV(HALT) > EV(ACTION)

  Where:
  - EV(HALT) = -opportunity_cost
  - EV(ACTION) = benefit - cost - (uncertainty * potential_downside)

  ## Usage

      # Evaluate HALT optimality
      iex> state = %{confidence: 0.4, uncertainty: 0.7}
      iex> decision_state = %{potential_actions: [:proceed, :defer]}
      iex> HaltDecision.evaluate_halt_optimality(state, decision_state)
      %{
        type: :halt_await_clarity,
        halt_is_optimal: true,
        expected_value_of_halt: -0.1,
        expected_value_of_action: -0.3,
        ...
      }

  ## Cross-References

  - `PrismaticBifurcation.Epistemic.VetoAuthority` - VETO integration
  - `PrismaticBifurcation.Decision.NonAction` - Non-action modeling
  - `PrismaticBifurcation.Decision.NMNDIntegration` - NM/ND protocol
  """

  require Logger

  alias PrismaticBifurcation.State

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Types of HALT decisions with different durations and resumption conditions.
  """
  @type halt_type ::
          :halt_gather_data
          | :halt_resolve_contradiction
          | :halt_await_clarity
          | :halt_escalate
          | :halt_indefinite

  @typedoc """
  Complete HALT decision analysis.
  """
  @type halt_decision :: %{
          type: halt_type(),
          confidence: float(),
          duration_estimate: pos_integer() | :indefinite,
          resumption_conditions: [String.t()],
          alternative_actions: [atom()],
          expected_value_of_halt: float(),
          expected_value_of_action: float(),
          halt_is_optimal: boolean(),
          reasoning: String.t(),
          timestamp: DateTime.t()
        }

  @typedoc """
  Decision state containing available actions and context.
  """
  @type decision_state :: %{
          optional(:potential_actions) => [atom()],
          optional(:action_costs) => %{atom() => float()},
          optional(:action_benefits) => %{atom() => float()},
          optional(:time_pressure) => float(),
          optional(:reversibility) => float()
        }

  # ---------------------------------------------------------------------------
  # Constants
  # ---------------------------------------------------------------------------

  @default_opportunity_cost 0.1
  @high_uncertainty_threshold 0.7
  @low_confidence_threshold 0.4

  # Duration estimates in hours
  @duration_estimates %{
    halt_gather_data: 24,
    halt_resolve_contradiction: 72,
    halt_await_clarity: 168,
    halt_escalate: :indefinite,
    halt_indefinite: :indefinite
  }

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Evaluate whether HALT is the optimal decision.

  Uses expected value analysis comparing action vs inaction. HALT is recommended
  when its expected value exceeds that of all available actions.

  ## Parameters

  - `state` - Current bifurcation state with:
    - `:confidence` - Current confidence level (0.0-1.0)
    - `:uncertainty` - Current uncertainty level (0.0-1.0)
    - `:volatility` - System volatility (0.0-1.0)

  - `decision_state` - Decision context with:
    - `:potential_actions` - List of available action atoms
    - `:action_costs` - Map of action -> cost
    - `:action_benefits` - Map of action -> benefit
    - `:time_pressure` - Urgency level (0.0-1.0)
    - `:reversibility` - How reversible is action (0.0-1.0)

  ## Returns

  Complete halt_decision struct with optimality analysis.
  """
  @spec evaluate_halt_optimality(State.t() | map(), decision_state()) :: halt_decision()
  def evaluate_halt_optimality(state, decision_state) do
    # Extract state parameters
    confidence = extract_confidence(state)
    uncertainty = extract_uncertainty(state)
    volatility = Map.get(state, :volatility, 0.3)

    # Calculate expected values
    {ev_halt, ev_action} = expected_value_comparison(state, decision_state)

    # Determine optimal halt type if HALT is chosen
    halt_type = classify_halt_type(state, decision_state)

    # Generate resumption conditions
    resumption_conditions = generate_resumption_conditions(halt_type, state)

    # Build complete decision analysis
    %{
      type: halt_type,
      confidence: confidence,
      duration_estimate: Map.get(@duration_estimates, halt_type, :indefinite),
      resumption_conditions: resumption_conditions,
      alternative_actions: Map.get(decision_state, :potential_actions, []),
      expected_value_of_halt: ev_halt,
      expected_value_of_action: ev_action,
      halt_is_optimal: ev_halt > ev_action,
      reasoning: build_reasoning(confidence, uncertainty, volatility, ev_halt, ev_action),
      timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Calculate expected value of halting vs proceeding.

  ## Returns

  Tuple of {EV_halt, EV_best_action}
  """
  @spec expected_value_comparison(State.t() | map(), decision_state() | atom()) ::
          {float(), float()}
  def expected_value_comparison(state, decision_state) when is_map(decision_state) do
    # Extract parameters
    uncertainty = extract_uncertainty(state)
    opportunity_cost = Map.get(decision_state, :opportunity_cost, @default_opportunity_cost)

    # EV of HALT = negative opportunity cost
    ev_halt = -opportunity_cost

    # Calculate best action EV
    potential_actions = Map.get(decision_state, :potential_actions, [:default_action])
    action_costs = Map.get(decision_state, :action_costs, %{})
    action_benefits = Map.get(decision_state, :action_benefits, %{})
    reversibility = Map.get(decision_state, :reversibility, 0.5)

    # For each action, calculate EV
    action_evs =
      Enum.map(potential_actions, fn action ->
        benefit = Map.get(action_benefits, action, 0.5)
        cost = Map.get(action_costs, action, 0.3)

        # Potential downside scales with irreversibility and benefit
        potential_downside = benefit * (1 - reversibility) * 2

        # EV = benefit - cost - (uncertainty * potential_downside)
        ev = benefit - cost - uncertainty * potential_downside
        {action, ev}
      end)

    # Find best action
    {_best_action, ev_action} =
      action_evs
      |> Enum.max_by(fn {_action, ev} -> ev end, fn -> {:none, 0.0} end)

    {ev_halt, ev_action}
  end

  def expected_value_comparison(state, proposed_action) when is_atom(proposed_action) do
    # Simple case: single action comparison
    decision_state = %{
      potential_actions: [proposed_action],
      action_costs: %{proposed_action => 0.3},
      action_benefits: %{proposed_action => 0.5},
      opportunity_cost: @default_opportunity_cost
    }

    expected_value_comparison(state, decision_state)
  end

  @doc """
  Determine the appropriate type of HALT if halt is chosen.

  Classification is based on:
  - Uncertainty level (high -> await_clarity)
  - Contradiction presence (yes -> resolve_contradiction)
  - Signal count (low -> gather_data)
  - Authority required (yes -> escalate)
  - Permanent state (yes -> indefinite)
  """
  @spec classify_halt_type(State.t() | map(), map()) :: halt_type()
  def classify_halt_type(state, context \\ %{}) do
    uncertainty = extract_uncertainty(state)
    confidence = extract_confidence(state)
    signals_count = extract_signals_count(state)
    has_contradictions = Map.get(state, :has_contradictions, false)
    requires_authority = Map.get(context, :requires_authority, false)
    is_permanent = Map.get(context, :is_permanent, false)

    cond do
      # Permanent conditions warrant indefinite halt
      is_permanent ->
        :halt_indefinite

      # Authority required means escalation
      requires_authority ->
        :halt_escalate

      # Contradictions need resolution
      has_contradictions ->
        :halt_resolve_contradiction

      # Very few signals - need data
      signals_count < 3 ->
        :halt_gather_data

      # High uncertainty - wait for clarity
      uncertainty > @high_uncertainty_threshold ->
        :halt_await_clarity

      # Low confidence - gather more data
      confidence < @low_confidence_threshold ->
        :halt_gather_data

      # Default to await clarity
      true ->
        :halt_await_clarity
    end
  end

  @doc """
  Generate resumption conditions for a HALT decision.

  These are the conditions that would trigger re-evaluation of the HALT.
  """
  @spec generate_resumption_conditions(halt_type(), State.t() | map()) :: [String.t()]
  def generate_resumption_conditions(halt_type, state) do
    base_conditions = base_conditions_for_type(halt_type)
    state_specific = state_specific_conditions(halt_type, state)

    base_conditions ++ state_specific
  end

  @doc """
  Check if resumption conditions are met.
  """
  @spec resumption_conditions_met?(halt_decision(), map()) :: boolean()
  def resumption_conditions_met?(halt_decision, current_context) do
    halt_type = halt_decision.type

    case halt_type do
      :halt_gather_data ->
        # Check if new signals have arrived
        new_signals = Map.get(current_context, :new_signals_count, 0)
        new_signals >= 2

      :halt_resolve_contradiction ->
        # Check if contradictions are resolved
        not Map.get(current_context, :has_contradictions, true)

      :halt_await_clarity ->
        # Check if volatility has decreased
        volatility = Map.get(current_context, :volatility, 1.0)
        volatility < 0.3

      :halt_escalate ->
        # Check if human has made decision
        Map.get(current_context, :human_decision_made, false)

      :halt_indefinite ->
        # Only manual override can resume
        Map.get(current_context, :manual_override, false)
    end
  end

  @doc """
  Get estimated duration for a halt type in hours.
  """
  @spec estimated_duration(halt_type()) :: pos_integer() | :indefinite
  def estimated_duration(halt_type) do
    Map.get(@duration_estimates, halt_type, :indefinite)
  end

  # ---------------------------------------------------------------------------
  # Private: Parameter Extraction
  # ---------------------------------------------------------------------------

  defp extract_confidence(%State{} = state) do
    Map.get(state, :confidence, 0.5)
  end

  defp extract_confidence(state) when is_map(state) do
    Map.get(state, :confidence, 0.5)
  end

  defp extract_confidence(_), do: 0.5

  defp extract_uncertainty(%State{} = state) do
    # Uncertainty = 1 - confidence if not explicitly set
    case Map.get(state, :uncertainty) do
      nil -> 1.0 - extract_confidence(state)
      val -> val
    end
  end

  defp extract_uncertainty(state) when is_map(state) do
    case Map.get(state, :uncertainty) do
      nil -> 1.0 - extract_confidence(state)
      val -> val
    end
  end

  defp extract_uncertainty(_), do: 0.5

  defp extract_signals_count(%State{} = state) do
    signals = Map.get(state, :signals, Map.get(state, :supporting_signals, []))
    length(signals)
  end

  defp extract_signals_count(state) when is_map(state) do
    signals = Map.get(state, :signals, Map.get(state, :supporting_signals, []))
    if is_list(signals), do: length(signals), else: 0
  end

  defp extract_signals_count(_), do: 0

  # ---------------------------------------------------------------------------
  # Private: Condition Generation
  # ---------------------------------------------------------------------------

  defp base_conditions_for_type(:halt_gather_data) do
    [
      "Minimum 2 additional signals acquired",
      "Signal quality meets threshold (>0.7)",
      "Signals from independent sources"
    ]
  end

  defp base_conditions_for_type(:halt_resolve_contradiction) do
    [
      "All contradictions resolved or explained",
      "Contradiction resolution confidence >0.8",
      "No new contradictions introduced"
    ]
  end

  defp base_conditions_for_type(:halt_await_clarity) do
    [
      "System volatility below 0.3",
      "Confidence increased to >0.6",
      "Stable readings for 24+ hours"
    ]
  end

  defp base_conditions_for_type(:halt_escalate) do
    [
      "Human authority has reviewed case",
      "Decision documented and authorized",
      "Override code provided if needed"
    ]
  end

  defp base_conditions_for_type(:halt_indefinite) do
    [
      "Context fundamentally changed",
      "New information invalidates original analysis",
      "Manual override with justification"
    ]
  end

  defp state_specific_conditions(:halt_gather_data, state) do
    signals_count = extract_signals_count(state)

    [
      "Current signals: #{signals_count}. Need at least #{max(3, signals_count + 2)}.",
      "Timestamp on all signals within last 24 hours"
    ]
  end

  defp state_specific_conditions(:halt_resolve_contradiction, state) do
    contradiction_count = Map.get(state, :contradiction_count, 0)

    [
      "#{contradiction_count} contradiction(s) need resolution",
      "Each resolution must pass Trinity Gate Layer 2"
    ]
  end

  defp state_specific_conditions(:halt_await_clarity, state) do
    volatility = Map.get(state, :volatility, 0.5)
    confidence = extract_confidence(state)

    [
      "Current volatility: #{Float.round(volatility, 2)}. Target: <0.3",
      "Current confidence: #{Float.round(confidence, 2)}. Target: >0.6"
    ]
  end

  defp state_specific_conditions(_halt_type, _state), do: []

  # ---------------------------------------------------------------------------
  # Private: Reasoning Generation
  # ---------------------------------------------------------------------------

  defp build_reasoning(confidence, uncertainty, volatility, ev_halt, ev_action) do
    parts = []

    parts =
      if confidence < @low_confidence_threshold do
        ["Low confidence (#{Float.round(confidence, 2)}) suggests insufficient evidence." | parts]
      else
        parts
      end

    parts =
      if uncertainty > @high_uncertainty_threshold do
        ["High uncertainty (#{Float.round(uncertainty, 2)}) increases action risk." | parts]
      else
        parts
      end

    parts =
      if volatility > 0.5 do
        ["Elevated volatility (#{Float.round(volatility, 2)}) suggests unstable conditions." | parts]
      else
        parts
      end

    parts =
      if ev_halt > ev_action do
        [
          "EV(HALT)=#{Float.round(ev_halt, 3)} > EV(ACTION)=#{Float.round(ev_action, 3)}. HALT is optimal."
          | parts
        ]
      else
        [
          "EV(ACTION)=#{Float.round(ev_action, 3)} > EV(HALT)=#{Float.round(ev_halt, 3)}. Action may proceed."
          | parts
        ]
      end

    Enum.reverse(parts) |> Enum.join(" ")
  end
end
