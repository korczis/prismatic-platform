defmodule PrismaticNabla.TrinityGate do
  @moduledoc """
  # Level 2: Trinity Gate Orchestrator

  Three independent resistance layers. Failure at ANY layer blocks escalation.

  ## The Three Layers

  1. **Layer 1: Structural Consistency (GRAPH)** - Can this exist in a coherent graph?
  2. **Layer 2: Logical Consistency (RULES)** - Does this contradict existing rules?
  3. **Layer 3: Formal Necessity (MODEL)** - Is this NECESSARY or merely POSSIBLE?

  ## CRITICAL UNDERSTANDING

  ```
  Passing Trinity does NOT increase confidence.
  It only removes invalid conclusions.

  Trinity is a BRAKE, not an engine.
  ```
  """

  alias PrismaticNabla.Hypothesis

  @type gate_result ::
          {:passed, map()}
          | {:blocked, atom(), atom(), map()}

  @doc """
  Evaluates a hypothesis through all three Trinity Gate layers.
  """
  @spec evaluate(Hypothesis.t(), keyword()) :: gate_result()
  def evaluate(hypothesis, context \\ []) do
    with {:layer1, {:pass, l1_analysis}} <- {:layer1, layer1_validate(hypothesis)},
         {:layer2, {:pass, l2_analysis}} <- {:layer2, layer2_validate(hypothesis, context)},
         {:layer3, {:pass, l3_analysis}} <- {:layer3, layer3_validate(hypothesis, context)} do
      {:passed, consolidate_analysis(l1_analysis, l2_analysis, l3_analysis)}
    else
      {:layer1, {outcome, failure}} -> {:blocked, :layer1, outcome, failure}
      {:layer2, {outcome, failure}} -> {:blocked, :layer2, outcome, failure}
      {:layer3, {outcome, failure}} -> {:blocked, :layer3, outcome, failure}
    end
  end

  @doc """
  Returns confidence impact. Passing Trinity does NOT increase confidence!
  """
  @spec confidence_impact(gate_result()) :: float()
  def confidence_impact({:passed, _}), do: 0.0
  def confidence_impact({:blocked, _, :hold, _}), do: -0.1
  def confidence_impact({:blocked, _, :drop, _}), do: -1.0

  # Layer 1: Structural Consistency (Graph)
  defp layer1_validate(hypothesis) do
    cond do
      orphan_entities?(hypothesis) ->
        {:hold, %{failure_mode: :orphan_entity, details: "Entity lacks connections"}}

      role_ambiguity?(hypothesis) ->
        {:hold, %{failure_mode: :role_ambiguity, details: "Entity roles unclear"}}

      semantic_cycle?(hypothesis) ->
        {:drop, %{failure_mode: :semantic_cycle, details: "Meaningless circular reference"}}

      true ->
        {:pass, %{layer: :structural, status: :consistent}}
    end
  end

  # Layer 2: Logical Consistency (Rules)
  defp layer2_validate(hypothesis, context) do
    cond do
      implicit_assumptions?(hypothesis) ->
        {:hold, %{failure_mode: :implicit_assumption, details: "Hidden premises detected"}}

      contradicts_prior?(hypothesis, context) ->
        {:hold, %{failure_mode: :prior_contradiction, details: "Conflicts with prior hypotheses"}}

      invalid_transitive?(hypothesis, context) ->
        {:drop, %{failure_mode: :invalid_transitive, details: "Invalid transitive inference"}}

      true ->
        {:pass, %{layer: :logical, status: :consistent}}
    end
  end

  # Layer 3: Formal Necessity (Model)
  defp layer3_validate(hypothesis, _context) do
    modality = determine_modality(hypothesis)

    case modality do
      :necessary ->
        {:pass, %{layer: :formal, modality: :necessary, status: :valid}}

      :possible ->
        {:hold, %{failure_mode: :possible_not_necessary, details: "Possible but not necessary"}}

      :contingent ->
        {:hold, %{failure_mode: :contingent, details: "Depends on unverified factors"}}

      :impossible ->
        {:drop, %{failure_mode: :logical_impossibility, details: "Logically impossible"}}
    end
  end

  # Structural checks
  defp orphan_entities?(%{supporting_signals: signals}) when length(signals) < 2, do: true
  defp orphan_entities?(_), do: false

  defp role_ambiguity?(%{subject: nil}), do: true
  defp role_ambiguity?(%{subject: ""}), do: true
  defp role_ambiguity?(_), do: false

  defp semantic_cycle?(%{metadata: %{has_cycle: true}}), do: true
  defp semantic_cycle?(_), do: false

  # Logical checks
  defp implicit_assumptions?(%{assumptions: []}), do: true
  defp implicit_assumptions?(_), do: false

  defp contradicts_prior?(%{metadata: %{contradicts_prior: true}}, _context), do: true

  defp contradicts_prior?(_hypothesis, _context), do: false

  defp invalid_transitive?(%{metadata: %{invalid_transitive: true}}, _context), do: true
  defp invalid_transitive?(_hypothesis, _context), do: false

  # Modality determination
  defp determine_modality(hypothesis) do
    signals = hypothesis.supporting_signals
    modalities = signals |> Enum.map(&Map.get(&1, :modality, :unknown)) |> Enum.uniq()

    cond do
      length(modalities) >= 3 and length(signals) >= 5 -> :necessary
      length(modalities) >= 2 -> :possible
      length(signals) >= 2 -> :contingent
      true -> :impossible
    end
  end

  defp consolidate_analysis(l1, l2, l3) do
    %{
      layer1: l1,
      layer2: l2,
      layer3: l3,
      trinity_passed: true,
      confidence_impact: 0.0
    }
  end
end
