defmodule PrismaticOsintCore.Lifecycle.Engine do
  @moduledoc """
  Lifecycle engine for hypothesis state management.

  ## States

  - `:seeded` - Hypothesis created, no evidence yet
  - `:accumulating` - Evidence being gathered
  - `:conflicted` - Contradictory evidence exists
  - `:held` - Trinity Gate has put hypothesis on hold
  - `:escalated` - Requires human review
  - `:dropped` - Hypothesis falsified (SUCCESS!)
  - `:archived` - TTL expired or manually archived

  ## Philosophy

  - Contradictions are GOOD (they reveal uncertainty)
  - Death of a hypothesis is SUCCESS (falsification)
  - TTL decay is enforced
  - All state transitions are logged
  """

  alias PrismaticOsintCore.Hypothesis
  alias PrismaticOsintCore.Hypothesis.{Conflict, Evidence, Types}
  alias PrismaticOsintCore.Trinity.Gate

  require Logger

  @type state_transition :: %{
          from: Types.epistemic_state(),
          to: Types.epistemic_state(),
          reason: String.t(),
          timestamp: DateTime.t()
        }

  @type lifecycle_result :: %{
          hypothesis: Hypothesis.t(),
          transitions: [state_transition()],
          gate_result: map() | nil
        }

  @doc """
  Process new evidence for a hypothesis.

  This is the main entry point for evidence processing.
  Returns updated hypothesis with any state transitions.
  """
  @spec process_evidence(Hypothesis.t(), Evidence.t(), [Conflict.t()]) :: lifecycle_result()
  def process_evidence(hypothesis, evidence, existing_conflicts \\ []) do
    hypothesis = Hypothesis.add_evidence(hypothesis)

    # Check for new conflicts
    new_conflicts = detect_conflicts(hypothesis, evidence, existing_conflicts)

    # Determine state transition
    {new_hypothesis, transitions} =
      hypothesis
      |> maybe_transition_on_evidence(evidence, new_conflicts)

    %{
      hypothesis: new_hypothesis,
      transitions: transitions,
      gate_result: nil
    }
  end

  @doc """
  Run Trinity Gate evaluation on hypothesis.

  Returns updated hypothesis with gate results.
  """
  @spec evaluate_gate(Hypothesis.t(), [Evidence.t()], [Conflict.t()]) :: lifecycle_result()
  def evaluate_gate(hypothesis, evidence, conflicts) do
    gate_result =
      Gate.evaluate(%{
        hypothesis: hypothesis,
        evidence: evidence,
        conflicts: conflicts
      })

    # Apply gate decision to hypothesis state
    {new_hypothesis, transitions} =
      apply_gate_decision(hypothesis, gate_result.aggregate)

    %{
      hypothesis: new_hypothesis,
      transitions: transitions,
      gate_result: gate_result
    }
  end

  @doc """
  Check and apply TTL expiration.
  """
  @spec check_expiration(Hypothesis.t()) :: lifecycle_result()
  def check_expiration(hypothesis) do
    if Hypothesis.expired?(hypothesis) do
      case Hypothesis.transition(hypothesis, :archived) do
        {:ok, new_h} ->
          transition = make_transition(hypothesis.state, :archived, "TTL expired")
          %{hypothesis: new_h, transitions: [transition], gate_result: nil}

        {:error, :terminal_state} ->
          %{hypothesis: hypothesis, transitions: [], gate_result: nil}
      end
    else
      %{hypothesis: hypothesis, transitions: [], gate_result: nil}
    end
  end

  @doc """
  Manually drop a hypothesis (falsification).
  """
  @spec drop(Hypothesis.t(), String.t()) :: lifecycle_result()
  def drop(hypothesis, reason) do
    case Hypothesis.transition(hypothesis, :dropped) do
      {:ok, new_h} ->
        transition = make_transition(hypothesis.state, :dropped, reason)
        Logger.info("Hypothesis #{hypothesis.id} DROPPED: #{reason} (SUCCESS)")
        %{hypothesis: new_h, transitions: [transition], gate_result: nil}

      {:error, :terminal_state} ->
        %{hypothesis: hypothesis, transitions: [], gate_result: nil}
    end
  end

  @doc """
  Manually escalate a hypothesis for human review.
  """
  @spec escalate(Hypothesis.t(), String.t()) :: lifecycle_result()
  def escalate(hypothesis, reason) do
    case Hypothesis.transition(hypothesis, :escalated) do
      {:ok, new_h} ->
        transition = make_transition(hypothesis.state, :escalated, reason)
        Logger.warning("Hypothesis #{hypothesis.id} ESCALATED: #{reason}")
        %{hypothesis: new_h, transitions: [transition], gate_result: nil}

      {:error, _} ->
        %{hypothesis: hypothesis, transitions: [], gate_result: nil}
    end
  end

  @doc """
  Archive a hypothesis.
  """
  @spec archive(Hypothesis.t(), String.t()) :: lifecycle_result()
  def archive(hypothesis, reason) do
    case Hypothesis.transition(hypothesis, :archived) do
      {:ok, new_h} ->
        transition = make_transition(hypothesis.state, :archived, reason)
        %{hypothesis: new_h, transitions: [transition], gate_result: nil}

      {:error, _} ->
        %{hypothesis: hypothesis, transitions: [], gate_result: nil}
    end
  end

  # Private functions

  defp detect_conflicts(_hypothesis, _new_evidence, _existing_conflicts) do
    # MVP: Simple conflict detection
    # Real implementation would compare evidence predicates
    []
  end

  defp maybe_transition_on_evidence(hypothesis, evidence, new_conflicts) do
    current = hypothesis.state

    cond do
      # Terminal states don't transition
      Types.terminal?(current) ->
        {hypothesis, []}

      # Seeded -> Accumulating when first evidence arrives
      current == :seeded ->
        case Hypothesis.transition(hypothesis, :accumulating) do
          {:ok, new_h} ->
            transition = make_transition(:seeded, :accumulating, "First evidence received")
            {new_h, [transition]}

          {:error, _} ->
            {hypothesis, []}
        end

      # Accumulating -> Conflicted when conflicts detected
      current == :accumulating and not Enum.empty?(new_conflicts) ->
        case Hypothesis.transition(hypothesis, :conflicted) do
          {:ok, new_h} ->
            new_h = Hypothesis.add_conflict(new_h)

            transition =
              make_transition(:accumulating, :conflicted, "Contradictory evidence detected")

            {new_h, [transition]}

          {:error, _} ->
            {hypothesis, []}
        end

      # Evidence with explicit refutation
      evidence.supports == false and evidence.parse_status == :parsed ->
        # Mark as conflicted if not already
        if current != :conflicted do
          case Hypothesis.transition(hypothesis, :conflicted) do
            {:ok, new_h} ->
              transition = make_transition(current, :conflicted, "Refuting evidence received")
              {new_h, [transition]}

            {:error, _} ->
              {hypothesis, []}
          end
        else
          {hypothesis, []}
        end

      true ->
        {hypothesis, []}
    end
  end

  defp apply_gate_decision(hypothesis, decision) do
    current = hypothesis.state

    # Don't transition from terminal states
    if Types.terminal?(current) do
      {hypothesis, []}
    else
      target =
        case decision do
          :hold -> :held
          :drop -> :dropped
          :escalate -> :escalated
        end

      case Hypothesis.transition(hypothesis, target) do
        {:ok, new_h} ->
          transition = make_transition(current, target, "Trinity Gate decision: #{decision}")
          {new_h, [transition]}

        {:error, _} ->
          {hypothesis, []}
      end
    end
  end

  defp make_transition(from, to, reason) do
    %{
      from: from,
      to: to,
      reason: reason,
      timestamp: DateTime.utc_now()
    }
  end
end
