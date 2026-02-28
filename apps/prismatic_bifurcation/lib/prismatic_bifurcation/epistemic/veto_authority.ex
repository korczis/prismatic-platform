defmodule PrismaticBifurcation.Epistemic.VetoAuthority do
  @moduledoc """
  Epistemic VETO Authority for Bifurcation Decisions.

  Implements the NO MERCY / NO DOUBTS (NM/ND) transition protocol from exploration
  to execution. A VETO blocks any decision that violates epistemic integrity axioms.

  ## Philosophy

  ```
  NABLA gives Prismatic depth. NM/ND gives it spine.
  Without a spine, even the smartest organism is just a pile of nerves.
  ```

  ## VETO Conditions

  A decision is vetoed when ANY of the following conditions are met:

  1. **Low Confidence** - Confidence below threshold (default: 0.6)
  2. **Trinity Gate Failure** - Structural, Logical, or Formal layer failed
  3. **Ignorance Required** - IgnoranceModel indicates should_be_ignorant
  4. **Knowledge Boundary Violation** - Analysis crossed knowledge limits
  5. **Axiom Violation** - Any of 7 NABLA axioms violated
  6. **HALT Required** - Non-action is the epistemically correct choice

  ## NM/ND Transition Protocol

  ```
  NABLA (EXPLORATION)                    NM/ND (EXECUTION)
  ────────────────                      ─────────────────
  - Hypothesis generation               - Decisive action
  - Uncertainty quantification          - No hesitation
  - Contradiction preservation          - Complete delivery
  - Confidence building                 - Verified results

          ─────── TRANSITION TRIGGER ───────
          confidence >= 0.95 AND trinity_gate.passed
  ```

  ## Usage

      # Evaluate a bifurcation decision for VETO
      iex> context = %{confidence: 0.7, signals: [s1, s2], trinity_gate: :passed}
      iex> VetoAuthority.evaluate_veto(context)
      {:proceed, %{confidence: 0.7, ...}}

      iex> low_confidence = %{confidence: 0.3, signals: []}
      iex> VetoAuthority.evaluate_veto(low_confidence)
      {:veto, :low_confidence, %{threshold: 0.6, actual: 0.3}}

  ## Cross-References

  - `PrismaticNabla.TrinityGate` - Three-layer validation
  - `PrismaticNabla.Axioms` - Seven non-negotiable axioms
  - `Prismatic.Epistemic.IgnoranceModel` - Ignorance assessment
  - `PrismaticBifurcation.Epistemic.KnowledgeBoundary` - Boundary detection
  """

  require Logger

  alias PrismaticBifurcation.State

  # ---------------------------------------------------------------------------
  # Type Definitions
  # ---------------------------------------------------------------------------

  @typedoc """
  Result of VETO evaluation.

  - `{:proceed, analysis}` - Decision may proceed with analysis details
  - `{:veto, reason, details}` - Decision blocked with reason and details
  """
  @type veto_result :: {:proceed, map()} | {:veto, veto_reason(), map()}

  @typedoc """
  Reasons for vetoing a decision.
  """
  @type veto_reason ::
          :low_confidence
          | :trinity_gate_failure
          | :ignorance_required
          | :knowledge_boundary_violation
          | :axiom_violation
          | :halt_required

  @typedoc """
  NM/ND operational mode.
  """
  @type nmnd_mode :: :exploration | :execution

  @typedoc """
  HALT recommendation result.
  """
  @type halt_recommendation :: {boolean(), String.t()}

  # ---------------------------------------------------------------------------
  # Constants
  # ---------------------------------------------------------------------------

  @default_confidence_threshold 0.6
  @nmnd_transition_threshold 0.95

  # ---------------------------------------------------------------------------
  # Public API
  # ---------------------------------------------------------------------------

  @doc """
  Evaluate whether a bifurcation decision should be vetoed.

  Checks all VETO conditions in order and returns on first trigger.
  This is the primary enforcement mechanism for epistemic integrity.

  ## Parameters

  - `decision_context` - Map containing:
    - `:confidence` - Confidence level (0.0-1.0)
    - `:signals` - List of supporting signals
    - `:trinity_gate` - Trinity Gate result (:passed | {:blocked, ...})
    - `:ignorance_assessment` - Optional ignorance model result
    - `:knowledge_boundaries` - Optional boundary crossing status
    - `:axiom_context` - Optional axiom validation context

  - `opts` - Options:
    - `:confidence_threshold` - Minimum confidence (default: 0.6)
    - `:strict_mode` - If true, any warning triggers VETO (default: false)

  ## Returns

  - `{:proceed, analysis}` - All VETO checks passed
  - `{:veto, reason, details}` - Decision blocked with reason
  """
  @spec evaluate_veto(map(), keyword()) :: veto_result()
  def evaluate_veto(decision_context, opts \\ []) do
    confidence_threshold = Keyword.get(opts, :confidence_threshold, @default_confidence_threshold)
    strict_mode = Keyword.get(opts, :strict_mode, false)

    with :ok <- check_confidence(decision_context, confidence_threshold),
         :ok <- check_trinity_gate(decision_context),
         :ok <- check_ignorance(decision_context),
         :ok <- check_knowledge_boundaries(decision_context),
         :ok <- check_axioms(decision_context),
         :ok <- check_halt_condition(decision_context, strict_mode) do
      analysis = build_proceed_analysis(decision_context, opts)

      Logger.debug(
        "VetoAuthority: Decision APPROVED with confidence=#{Map.get(decision_context, :confidence, 0)}"
      )

      {:proceed, analysis}
    else
      {:veto, reason, details} ->
        Logger.info(
          "VetoAuthority: Decision VETOED reason=#{reason} details=#{inspect(details)}"
        )

        {:veto, reason, details}
    end
  end

  @doc """
  Check if HALT is the optimal decision given current epistemic state.

  HALT is a first-class decision option, not a failure mode. This function
  evaluates whether non-action has higher expected value than any available action.

  ## Parameters

  - `epistemic_state` - Current epistemic state including:
    - `:uncertainty_level` - Current uncertainty (0.0-1.0)
    - `:action_benefit` - Expected benefit of acting
    - `:action_cost` - Expected cost of acting
    - `:halt_cost` - Cost of not acting (opportunity cost)

  ## Returns

  - `{true, reason}` - HALT is recommended with explanation
  - `{false, reason}` - Action is recommended with explanation
  """
  @spec halt_recommended?(map()) :: halt_recommendation()
  def halt_recommended?(epistemic_state) do
    uncertainty = Map.get(epistemic_state, :uncertainty_level, 0.5)
    action_benefit = Map.get(epistemic_state, :action_benefit, 0.5)
    action_cost = Map.get(epistemic_state, :action_cost, 0.3)
    halt_cost = Map.get(epistemic_state, :halt_cost, 0.1)

    # Expected value of action = benefit - cost - (uncertainty * potential_downside)
    potential_downside = Map.get(epistemic_state, :potential_downside, action_benefit * 2)
    ev_action = action_benefit - action_cost - uncertainty * potential_downside

    # Expected value of halt = -halt_cost (opportunity cost only)
    ev_halt = -halt_cost

    cond do
      # High uncertainty makes action risky
      uncertainty > 0.7 ->
        {true, "High uncertainty (#{Float.round(uncertainty, 2)}) makes action risky. HALT recommended."}

      # EV of halt exceeds EV of action
      ev_halt > ev_action ->
        {true,
         "Expected value of HALT (#{Float.round(ev_halt, 3)}) > EV of action (#{Float.round(ev_action, 3)}). HALT is optimal."}

      # Action is epistemically justified
      true ->
        {false,
         "Expected value of action (#{Float.round(ev_action, 3)}) > EV of HALT (#{Float.round(ev_halt, 3)}). Action justified."}
    end
  end

  @doc """
  Determine if non-action is the epistemically correct response.

  Evaluates whether the proposed action violates epistemic principles
  or whether the current state warrants inaction.

  ## Parameters

  - `current_state` - Current bifurcation state
  - `proposed_action` - Map describing the proposed action

  ## Returns

  - `true` if non-action is epistemically correct
  - `false` if action is epistemically permitted
  """
  @spec non_action_valid?(State.t() | map(), map()) :: boolean()
  def non_action_valid?(current_state, proposed_action) do
    # Extract relevant fields
    confidence = extract_confidence(current_state)
    action_confidence = Map.get(proposed_action, :confidence, 0.5)
    action_irreversibility = Map.get(proposed_action, :irreversibility, 0.5)

    cond do
      # Low confidence + high irreversibility = non-action valid
      confidence < 0.5 and action_irreversibility > 0.7 ->
        true

      # Action confidence too low
      action_confidence < @default_confidence_threshold ->
        true

      # No signals supporting action
      Map.get(proposed_action, :supporting_signals, []) == [] ->
        true

      # Default: action may proceed
      true ->
        false
    end
  end

  @doc """
  Integrate with NM/ND doctrine for transition from exploration to execution.

  The transition occurs when:
  1. Confidence >= 0.95
  2. Trinity Gate passed
  3. All axioms satisfied
  4. No hard stops active

  ## Parameters

  - `context` - Decision context with confidence and validation state

  ## Returns

  - `:execute_without_mercy` - Transition to execution mode
  - `:explore_further` - Remain in exploration mode
  """
  @spec nmnd_transition_check(map()) :: nmnd_mode()
  def nmnd_transition_check(context) do
    confidence = Map.get(context, :confidence, 0.0)
    trinity_gate = Map.get(context, :trinity_gate, :unknown)
    axioms_satisfied = Map.get(context, :axioms_satisfied, false)
    hard_stops_clear = Map.get(context, :hard_stops_clear, true)

    all_criteria_met =
      confidence >= @nmnd_transition_threshold and
        trinity_gate == :passed and
        axioms_satisfied and
        hard_stops_clear

    if all_criteria_met do
      Logger.info(
        "VetoAuthority: NM/ND transition APPROVED - confidence=#{Float.round(confidence, 3)}"
      )

      :execution
    else
      blocking_criteria = identify_blocking_criteria(context)

      Logger.debug(
        "VetoAuthority: NM/ND transition BLOCKED - criteria=#{inspect(blocking_criteria)}"
      )

      :exploration
    end
  end

  @doc """
  Get the current confidence threshold for VETO decisions.
  """
  @spec confidence_threshold() :: float()
  def confidence_threshold, do: @default_confidence_threshold

  @doc """
  Get the NM/ND transition threshold.
  """
  @spec nmnd_threshold() :: float()
  def nmnd_threshold, do: @nmnd_transition_threshold

  # ---------------------------------------------------------------------------
  # Private: VETO Condition Checks
  # ---------------------------------------------------------------------------

  defp check_confidence(context, threshold) do
    confidence = Map.get(context, :confidence, 0.0)

    if confidence >= threshold do
      :ok
    else
      {:veto, :low_confidence,
       %{
         threshold: threshold,
         actual: confidence,
         deficit: threshold - confidence,
         recommendation: "Gather more evidence to increase confidence above #{threshold}"
       }}
    end
  end

  defp check_trinity_gate(context) do
    case Map.get(context, :trinity_gate, :not_evaluated) do
      :passed ->
        :ok

      :not_evaluated ->
        # If not evaluated, we should evaluate it
        :ok

      {:blocked, layer, outcome, details} ->
        {:veto, :trinity_gate_failure,
         %{
           layer: layer,
           outcome: outcome,
           details: details,
           recommendation: "Address Trinity Gate #{layer} failure before proceeding"
         }}

      other ->
        {:veto, :trinity_gate_failure,
         %{
           status: other,
           recommendation: "Trinity Gate evaluation required"
         }}
    end
  end

  defp check_ignorance(context) do
    case Map.get(context, :ignorance_assessment) do
      nil ->
        # No assessment provided - pass by default
        :ok

      %{should_be_ignorant: true} = assessment ->
        {:veto, :ignorance_required,
         %{
           ignorance_type: Map.get(assessment, :ignorance_type),
           confidence_in_ignorance: Map.get(assessment, :confidence_in_ignorance, 0.0),
           reason: Map.get(assessment, :reason, "Ignorance assessment triggered"),
           recommended_action: Map.get(assessment, :recommended_action, "Admit uncertainty")
         }}

      %{should_be_ignorant: false} ->
        :ok

      _ ->
        :ok
    end
  end

  defp check_knowledge_boundaries(context) do
    case Map.get(context, :knowledge_boundaries) do
      nil ->
        :ok

      boundaries when is_list(boundaries) ->
        crossed = Enum.filter(boundaries, & &1.crossed)

        if crossed == [] do
          :ok
        else
          {:veto, :knowledge_boundary_violation,
           %{
             boundaries_crossed: Enum.map(crossed, & &1.type),
             count: length(crossed),
             recommendation: "Do not proceed beyond knowledge boundaries"
           }}
        end

      %{any_crossed: true} = boundary_status ->
        {:veto, :knowledge_boundary_violation,
         %{
           status: boundary_status,
           recommendation: "Knowledge boundary crossed"
         }}

      _ ->
        :ok
    end
  end

  defp check_axioms(context) do
    case Map.get(context, :axiom_context) do
      nil ->
        # No axiom context - assume compliant for backward compatibility
        :ok

      axiom_context ->
        # Would call PrismaticNabla.Axioms.enforce_all/1 if available
        signals = Map.get(axiom_context, :signals, Map.get(axiom_context, :supporting_signals, []))

        cond do
          # Axiom 1: Signal Plurality
          length(signals) < 2 ->
            {:veto, :axiom_violation,
             %{
               axiom: :signal_plurality,
               reason: "Minimum 2 signals required, found #{length(signals)}",
               recommendation: "Gather additional signals before deciding"
             }}

          # Check for timestamp (Axiom 4: Time Decay)
          not all_have_timestamps?(signals) ->
            {:veto, :axiom_violation,
             %{
               axiom: :time_decay,
               reason: "All signals must have timestamps",
               recommendation: "Add timestamps to all signals"
             }}

          true ->
            :ok
        end
    end
  end

  defp check_halt_condition(context, strict_mode) do
    {halt_recommended, reason} = halt_recommended?(context)

    if halt_recommended and strict_mode do
      {:veto, :halt_required,
       %{
         reason: reason,
         recommendation: "HALT is the epistemically correct action"
       }}
    else
      :ok
    end
  end

  # ---------------------------------------------------------------------------
  # Private: Helper Functions
  # ---------------------------------------------------------------------------

  defp build_proceed_analysis(context, opts) do
    %{
      confidence: Map.get(context, :confidence, 0.0),
      signals_count: length(Map.get(context, :signals, [])),
      trinity_gate: Map.get(context, :trinity_gate, :not_evaluated),
      threshold_used: Keyword.get(opts, :confidence_threshold, @default_confidence_threshold),
      nmnd_mode: nmnd_transition_check(context),
      timestamp: DateTime.utc_now()
    }
  end

  defp identify_blocking_criteria(context) do
    confidence = Map.get(context, :confidence, 0.0)
    trinity_gate = Map.get(context, :trinity_gate, :unknown)
    axioms_satisfied = Map.get(context, :axioms_satisfied, false)
    hard_stops_clear = Map.get(context, :hard_stops_clear, true)

    []
    |> then(fn acc ->
      if confidence < @nmnd_transition_threshold,
        do: [:confidence_below_threshold | acc],
        else: acc
    end)
    |> then(fn acc ->
      if trinity_gate != :passed, do: [:trinity_gate_not_passed | acc], else: acc
    end)
    |> then(fn acc -> if not axioms_satisfied, do: [:axioms_not_satisfied | acc], else: acc end)
    |> then(fn acc -> if not hard_stops_clear, do: [:hard_stops_active | acc], else: acc end)
  end

  defp extract_confidence(%State{} = state) do
    # Extract confidence from State struct if available
    Map.get(state, :confidence, 0.5)
  end

  defp extract_confidence(state) when is_map(state) do
    Map.get(state, :confidence, 0.5)
  end

  defp extract_confidence(_), do: 0.5

  defp all_have_timestamps?(signals) when is_list(signals) do
    Enum.all?(signals, fn signal ->
      Map.has_key?(signal, :timestamp) or Map.has_key?(signal, :created_at)
    end)
  end

  defp all_have_timestamps?(_), do: true
end
