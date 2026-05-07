defmodule PrismaticOsintCore.Trinity.Gate do
  @moduledoc """
  Trinity Gate interface for hypothesis evaluation.

  ## Philosophy

  The Trinity Gate NEVER APPROVES. It only issues:
  - `:hold` - Hypothesis held for further investigation
  - `:drop` - Hypothesis should be dropped (falsification = SUCCESS)
  - `:escalate` - Requires human review

  ## Layers

  - **Kuzu** - Structural constraints (graph-based)
  - **Prolog** - Logical constraints (rule-based)
  - **Lean** - Formal necessity constraints (proof-based)

  ## MVP Implementation

  For MVP, all layers are stub implementations with deterministic rules.
  Real implementations will integrate with:
  - KuzuDB for graph constraints
  - SWI-Prolog for logical inference
  - Lean4 for formal proofs

  ## CRITICAL

  The gate NEVER outputs:
  - "approved"
  - "true"
  - "validated"
  - "confirmed"

  ONLY: hold | drop | escalate
  """

  alias PrismaticOsintCore.Hypothesis
  alias PrismaticOsintCore.Hypothesis.{Conflict, Evidence, GateResult}
  alias PrismaticOsintCore.Hypothesis.Types

  @behaviour PrismaticOsintCore.Trinity.LayerBehaviour

  require Logger

  @type evaluation_context :: %{
          hypothesis: Hypothesis.t(),
          evidence: [Evidence.t()],
          conflicts: [Conflict.t()]
        }

  @type evaluation_result :: %{
          kuzu: GateResult.t(),
          prolog: GateResult.t(),
          lean: GateResult.t(),
          aggregate: Types.gate_decision()
        }

  @doc """
  Evaluate a hypothesis through all three Trinity layers.

  Returns gate results from each layer and an aggregate decision.
  """
  @spec evaluate(evaluation_context()) :: evaluation_result()
  def evaluate(%{hypothesis: hypothesis, evidence: evidence, conflicts: conflicts}) do
    kuzu_result = evaluate_kuzu(hypothesis, evidence, conflicts)
    prolog_result = evaluate_prolog(hypothesis, evidence, conflicts)
    lean_result = evaluate_lean(hypothesis, evidence, conflicts)

    aggregate = aggregate_decisions([kuzu_result, prolog_result, lean_result])

    %{
      kuzu: kuzu_result,
      prolog: prolog_result,
      lean: lean_result,
      aggregate: aggregate
    }
  end

  @doc """
  Evaluate using Kuzu layer (structural constraints).

  MVP stub: checks for basic structural issues.
  """
  @spec evaluate_kuzu(Hypothesis.t(), [Evidence.t()], [Conflict.t()]) :: GateResult.t()
  def evaluate_kuzu(hypothesis, evidence, conflicts) do
    cond do
      # No evidence at all - hold for more data
      Enum.empty?(evidence) ->
        GateResult.hold(hypothesis.id, :kuzu, "No evidence collected yet")

      # All evidence indicates tool unavailability
      Enum.all?(evidence, &tool_unavailable?/1) ->
        GateResult.hold(hypothesis.id, :kuzu, "All tools unavailable - cannot evaluate")

      # Has unresolved conflicts
      Enum.any?(conflicts, &Conflict.active?/1) ->
        GateResult.hold(hypothesis.id, :kuzu, "Unresolved structural conflicts exist")

      # Evidence contradicts hypothesis type
      has_structural_contradiction?(hypothesis, evidence) ->
        GateResult.drop(hypothesis.id, :kuzu, "Structural evidence contradicts hypothesis")

      # Default: hold for further analysis
      true ->
        GateResult.hold(hypothesis.id, :kuzu, "Insufficient structural certainty")
    end
  end

  @doc """
  Evaluate using Prolog layer (logical constraints).

  MVP stub: checks for logical inconsistencies.
  """
  @spec evaluate_prolog(Hypothesis.t(), [Evidence.t()], [Conflict.t()]) :: GateResult.t()
  def evaluate_prolog(hypothesis, evidence, conflicts) do
    # Count supporting vs refuting evidence
    supporting = Enum.count(evidence, fn e -> e.supports == true end)
    refuting = Enum.count(evidence, fn e -> e.supports == false end)
    total_parsed = Enum.count(evidence, fn e -> e.parse_status == :parsed end)

    cond do
      # No parsed evidence - cannot evaluate logically
      total_parsed == 0 ->
        GateResult.hold(hypothesis.id, :prolog, "No parsed evidence for logical evaluation")

      # Clear refutation
      refuting > 0 and supporting == 0 ->
        GateResult.drop(hypothesis.id, :prolog, "All evidence refutes hypothesis")

      # Mixed evidence - escalate
      refuting > 0 and supporting > 0 ->
        GateResult.escalate(hypothesis.id, :prolog, "Contradictory evidence requires review")

      # Many conflicts
      length(conflicts) >= 3 ->
        GateResult.escalate(hypothesis.id, :prolog, "High conflict count requires review")

      # Hypothesis expired
      Hypothesis.expired?(hypothesis) ->
        GateResult.drop(hypothesis.id, :prolog, "Hypothesis TTL expired")

      # Default: hold
      true ->
        GateResult.hold(hypothesis.id, :prolog, "Logical evaluation inconclusive")
    end
  end

  @doc """
  Evaluate using Lean layer (formal constraints).

  MVP stub: minimal formal checks.
  """
  @spec evaluate_lean(Hypothesis.t(), [Evidence.t()], [Conflict.t()]) :: GateResult.t()
  def evaluate_lean(hypothesis, evidence, _conflicts) do
    # Lean layer is most conservative - almost always holds
    # Real implementation would use Lean4 proofs

    cond do
      # Check for formal impossibility (e.g., contradictory predicates)
      has_formal_contradiction?(evidence) ->
        GateResult.drop(hypothesis.id, :lean, "Formal contradiction detected")

      # Very high trust evidence (rare)
      has_high_trust_evidence?(evidence) ->
        GateResult.hold(
          hypothesis.id,
          :lean,
          "High-trust evidence present, requires verification"
        )

      # Default: hold (Lean is maximally conservative)
      true ->
        GateResult.hold(hypothesis.id, :lean, "No formal proof or refutation available")
    end
  end

  # Private helper functions

  defp tool_unavailable?(%Evidence{} = e) do
    Map.get(e.metadata, :signal_type) == :tool_unavailable
  end

  defp has_structural_contradiction?(%Hypothesis{type: :existence}, evidence) do
    # For existence hypothesis, check if all probes show non-existence
    Enum.all?(evidence, fn e ->
      e.parse_status == :parsed and e.supports == false
    end) and length(evidence) >= 2
  end

  defp has_structural_contradiction?(_, _), do: false

  defp has_formal_contradiction?(evidence) do
    # Check for predicates that formally contradict
    predicates =
      evidence
      |> Enum.filter(&(&1.predicate != nil))
      |> Enum.map(& &1.predicate)

    # Very simple check - would be real Lean4 in production
    Enum.any?(predicates, fn p -> String.contains?(p, "not_") end) and
      Enum.any?(predicates, fn p -> not String.contains?(p, "not_") end)
  end

  defp has_high_trust_evidence?(evidence) do
    Enum.any?(evidence, fn e -> e.trust > 0.8 end)
  end

  defp aggregate_decisions(results) do
    decisions = Enum.map(results, & &1.decision)

    cond do
      # Any escalate -> escalate
      :escalate in decisions -> :escalate
      # Any drop -> drop
      :drop in decisions -> :drop
      # All hold -> hold
      true -> :hold
    end
  end

  # Behaviour implementation (for future use)
  @impl PrismaticOsintCore.Trinity.LayerBehaviour
  def name, do: :trinity_gate

  @impl PrismaticOsintCore.Trinity.LayerBehaviour
  def evaluate_hypothesis(hypothesis, context) do
    evaluate(%{
      hypothesis: hypothesis,
      evidence: Map.get(context, :evidence, []),
      conflicts: Map.get(context, :conflicts, [])
    })
  end
end
