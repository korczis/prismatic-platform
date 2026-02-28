defmodule Prismatic.Autoevolve.InvariantEnforcer do
  @moduledoc """
  Formal Invariant Enforcement - ARCHER SUPREME 3NL++ Implementation

  Enforces the 8 Supreme Invariants from the formal specification:

  - INV_1: STOP IS DEFAULT
  - INV_2: CONTINUE REQUIRES SUPERIOR PROBLEM
  - INV_3: PLAN IS A CONTRACT
  - INV_4: EVERY CHANGE HAS A GATE
  - INV_5: FAIL FAST ON GATE FAILURE
  - INV_6: WRITEBACK IS MANDATORY
  - INV_7: SELF-CRITIQUE MUST PRODUCE DEBT OR CONFIDENCE CAP
  - INV_8: NO UNBOUNDED LOOP

  Each invariant is checked at specific state transitions.
  Violation of any invariant forces immediate FAIL state.
  """

  require Logger
  alias Prismatic.Autoevolve.RealityArtifacts

  @type decision :: :continue | :pause | :terminate | :fail
  @type cycle_state :: %{
          cycle_id: String.t(),
          current_state: atom(),
          decision: decision() | nil,
          evidence: RealityArtifacts.evidence_collection(),
          plan: map() | nil,
          commits: [String.t()],
          gate_results: [map()],
          cycle_count: non_neg_integer(),
          start_time: DateTime.t(),
          max_cycles: pos_integer(),
          timebox_ms: pos_integer(),
          epistemic_debt: [map()],
          confidence_cap: float() | nil
        }

  @type invariant_violation :: %{
          invariant: atom(),
          description: String.t(),
          cycle_id: String.t(),
          context: map()
        }

  @doc """
  Validates all invariants for current cycle state.
  Returns :ok or {:error, violations} with forced FAIL decision.
  """
  @spec validate_all_invariants(cycle_state()) ::
          :ok | {:error, [invariant_violation()]}
  def validate_all_invariants(state) do
    invariants = [
      :inv_1_stop_default,
      :inv_2_continue_requires_superior,
      :inv_3_plan_contract,
      :inv_4_every_change_has_gate,
      :inv_5_fail_fast_on_gate_failure,
      :inv_6_writeback_mandatory,
      :inv_7_critique_produces_debt_or_cap,
      :inv_8_no_unbounded_loop
    ]

    violations =
      Enum.flat_map(invariants, fn invariant ->
        case validate_invariant(invariant, state) do
          :ok -> []
          {:error, violation} -> [violation]
        end
      end)

    if violations == [] do
      :ok
    else
      Logger.error("Invariant violations detected",
        cycle_id: state.cycle_id,
        violations: length(violations)
      )

      {:error, violations}
    end
  end

  @doc """
  Validates specific invariant.
  """
  @spec validate_invariant(atom(), cycle_state()) ::
          :ok | {:error, invariant_violation()}
  def validate_invariant(:inv_1_stop_default, state) do
    # INV_1: Decision default = TERMINATE unless justified(problem, Evidence)
    case state.decision do
      nil ->
        # No decision made yet
        :ok

      :terminate ->
        # TERMINATE is always valid
        :ok

      decision when decision in [:continue, :pause] ->
        if RealityArtifacts.evidence_trustworthy?(state.evidence) do
          :ok
        else
          create_violation(
            :inv_1_stop_default,
            "Decision #{decision} requires trustworthy evidence",
            state,
            %{decision: decision, evidence_trust: state.evidence.trust_score}
          )
        end

      :fail ->
        # FAIL is a valid terminal state
        :ok
    end
  end

  def validate_invariant(:inv_2_continue_requires_superior, state) do
    # INV_2: Decision = CONTINUE ⇒ ∃ p2 : priority(p2) > priority(p1) ∧ justified(p2, Evidence)
    if state.decision == :continue do
      # Check if evidence contains justification for superior problem
      superior_problem_evidence =
        Enum.any?(state.evidence.artifacts, fn artifact ->
          case artifact.meta do
            %{superior_problem: true, priority_score: score} when score > 0.7 -> true
            _ -> false
          end
        end)

      if superior_problem_evidence do
        :ok
      else
        create_violation(
          :inv_2_continue_requires_superior,
          "CONTINUE decision requires evidence of superior problem",
          state,
          %{decision: :continue, artifacts_count: length(state.evidence.artifacts)}
        )
      end
    else
      :ok
    end
  end

  def validate_invariant(:inv_3_plan_contract, state) do
    # INV_3: ImplementationChanges ⊆ Plan.change_scope
    if state.plan && not Enum.empty?(state.commits) do
      plan_scope = Map.get(state.plan, :change_scope, %{})

      # Check if all commits are within planned scope
      # This is a simplified check - in practice would analyze commit diffs
      if Map.get(plan_scope, :allow_commits, true) do
        :ok
      else
        create_violation(
          :inv_3_plan_contract,
          "Implementation changes exceed plan scope",
          state,
          %{commits: length(state.commits), plan_scope: plan_scope}
        )
      end
    else
      # No plan or commits to validate
      :ok
    end
  end

  def validate_invariant(:inv_4_every_change_has_gate, state) do
    # INV_4: ∀ commit ∈ Commits : ∃ gate ∈ Gates : gate.hard_stop = true ∧ gate.executed = true ∧ gate.passed = true
    if not Enum.empty?(state.commits) do
      gate_passed =
        Enum.any?(state.gate_results, fn gate ->
          gate.status == :pass and Map.get(gate, :hard_stop, false)
        end)

      if gate_passed do
        :ok
      else
        create_violation(
          :inv_4_every_change_has_gate,
          "Changes made without passing hard-stop gate",
          state,
          %{commits: length(state.commits), gates_passed: count_passed_gates(state.gate_results)}
        )
      end
    else
      # No changes to validate
      :ok
    end
  end

  def validate_invariant(:inv_5_fail_fast_on_gate_failure, state) do
    # INV_5: ∃ gate failed ⇒ Decision = FAIL ∧ writeback(report) ∧ terminate
    failed_gates =
      Enum.filter(state.gate_results, fn gate ->
        gate.status in [:fail, :error, :timeout]
      end)

    if not Enum.empty?(failed_gates) and state.decision != :fail do
      create_violation(
        :inv_5_fail_fast_on_gate_failure,
        "Gate failure detected but decision is not FAIL",
        state,
        %{failed_gates: length(failed_gates), decision: state.decision}
      )
    else
      :ok
    end
  end

  def validate_invariant(:inv_6_writeback_mandatory, state) do
    # INV_6: cycle_end ⇒ gitlab_write exists in Evidence
    if state.current_state == :terminal and state.decision in [:terminate, :fail] do
      gitlab_write_exists =
        Enum.any?(state.evidence.artifacts, fn artifact ->
          artifact.type == :gitlab_write and artifact.status == :ok
        end)

      if gitlab_write_exists do
        :ok
      else
        create_violation(
          :inv_6_writeback_mandatory,
          "Cycle ended without mandatory GitLab writeback",
          state,
          %{decision: state.decision, artifacts_count: length(state.evidence.artifacts)}
        )
      end
    else
      # Not at cycle end
      :ok
    end
  end

  def validate_invariant(:inv_7_critique_produces_debt_or_cap, state) do
    # INV_7: self_critique.done = true ⇒ (epistemic_debt.logged = true) ∨ (confidence_cap.decreased = true)
    if state.current_state == :critique do
      has_epistemic_debt = not Enum.empty?(state.epistemic_debt)
      has_confidence_cap = not is_nil(state.confidence_cap)

      if has_epistemic_debt or has_confidence_cap do
        :ok
      else
        create_violation(
          :inv_7_critique_produces_debt_or_cap,
          "Self-critique completed without producing debt or confidence cap",
          state,
          %{debt_entries: length(state.epistemic_debt), confidence_cap: state.confidence_cap}
        )
      end
    else
      # Not in critique phase
      :ok
    end
  end

  def validate_invariant(:inv_8_no_unbounded_loop, state) do
    # INV_8: cycle.runtime ≤ timebox ∧ cycle.iterations ≤ max_cycles ∧ stop_condition exists
    current_runtime = DateTime.diff(DateTime.utc_now(), state.start_time, :millisecond)

    cond do
      current_runtime > state.timebox_ms ->
        create_violation(
          :inv_8_no_unbounded_loop,
          "Cycle exceeded timebox limit",
          state,
          %{runtime_ms: current_runtime, timebox_ms: state.timebox_ms}
        )

      state.cycle_count >= state.max_cycles ->
        create_violation(
          :inv_8_no_unbounded_loop,
          "Exceeded maximum cycle count",
          state,
          %{cycle_count: state.cycle_count, max_cycles: state.max_cycles}
        )

      true ->
        :ok
    end
  end

  @doc """
  Checks if state transition is legal according to formal state machine.
  """
  @spec validate_state_transition(atom(), atom(), cycle_state()) ::
          :ok | {:error, invariant_violation()}
  def validate_state_transition(from_state, to_state, state) do
    legal_transitions = %{
      :orient => [:select],
      # :writeback if none_selected
      :select => [:plan, :writeback],
      # :writeback if contract_invalid
      :plan => [:implement, :writeback],
      :implement => [:gate],
      # :writeback if gate_fail
      :gate => [:critique, :writeback],
      :critique => [:decide],
      :decide => [:writeback],
      :writeback => [:terminal],
      # No transitions from terminal
      :terminal => []
    }

    valid_transitions = Map.get(legal_transitions, from_state, [])

    if to_state in valid_transitions do
      :ok
    else
      create_violation(
        :illegal_state_transition,
        "Illegal state transition: #{from_state} → #{to_state}",
        state,
        %{from_state: from_state, to_state: to_state, valid_transitions: valid_transitions}
      )
    end
  end

  @doc """
  Enforces invariants and returns enforced decision.
  If invariants are violated, forces FAIL decision.
  """
  @spec enforce_invariants(cycle_state()) ::
          {:ok, decision()} | {:error, decision(), [invariant_violation()]}
  def enforce_invariants(state) do
    case validate_all_invariants(state) do
      :ok ->
        # No violations, return original decision or default to TERMINATE
        decision = state.decision || :terminate
        {:ok, decision}

      {:error, violations} ->
        # Invariant violations detected, force FAIL
        Logger.error("Forcing FAIL due to invariant violations",
          cycle_id: state.cycle_id,
          violations: Enum.map(violations, & &1.invariant)
        )

        {:error, :fail, violations}
    end
  end

  # Private functions

  defp create_violation(invariant, description, state, context) do
    {:error,
     %{
       invariant: invariant,
       description: description,
       cycle_id: state.cycle_id,
       context:
         Map.merge(context, %{
           timestamp: DateTime.utc_now(),
           current_state: state.current_state
         })
     }}
  end

  defp count_passed_gates(gate_results) do
    Enum.count(gate_results, fn gate -> gate.status == :pass end)
  end
end
