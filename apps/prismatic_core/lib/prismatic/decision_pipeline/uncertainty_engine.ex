defmodule Prismatic.DecisionPipeline.UncertaintyEngine do
  @moduledoc """
  Stage 4 — uncertainty modeling.

  Synthesizes a single `:confidence` value (set on the decision) and a
  `:uncertainty` map containing the components that produced it:

    * `:base` — confidence from the top hypothesis score
    * `:contradiction_penalty` — how much was deducted for hypothesis
      disagreement (`reasoning.contradiction_index`)
    * `:coverage_penalty` — how much was deducted for missing evidence
    * `:final` — clamped confidence after penalties (mirrors
      `decision.confidence`)
    * `:band` — categorical label (`:high | :medium | :low | :very_low`)

  Penalty weights are configurable via opts:

    * `:contradiction_weight` (default `0.4`)
    * `:coverage_weight` (default `0.3`)
    * `:expected_evidence` (default `0` — coverage penalty disabled)
  """

  @behaviour Prismatic.DecisionPipeline.Stage

  alias Prismatic.Decision

  @impl true
  def name, do: :uncertainty_engine

  @impl true
  def run(%Decision{} = decision, opts) do
    {confidence, uncertainty} = synthesize(decision, opts)

    decision = %{decision | uncertainty: uncertainty}
    {:ok, Decision.put_confidence(decision, confidence)}
  end

  @doc """
  Pure synthesis exposed for direct use and testing.
  """
  @spec synthesize(Decision.t(), keyword()) :: {float(), map()}
  def synthesize(%Decision{reasoning: reasoning, features: features}, opts) do
    contradiction_weight = Keyword.get(opts, :contradiction_weight, 0.4)
    coverage_weight = Keyword.get(opts, :coverage_weight, 0.3)
    expected = Keyword.get(opts, :expected_evidence, 0)

    base = base_confidence(reasoning)
    contradiction_penalty = contradiction_weight * Map.get(reasoning, :contradiction_index, 0.0)
    coverage_penalty = coverage_weight * coverage_gap(features, expected)

    final = clamp(base - contradiction_penalty - coverage_penalty)

    {final,
     %{
       base: base,
       contradiction_penalty: contradiction_penalty,
       coverage_penalty: coverage_penalty,
       final: final,
       band: confidence_band(final)
     }}
  end

  defp base_confidence(reasoning) do
    case Map.get(reasoning, :top_hypothesis) do
      nil -> 0.0
      %{score: score} when is_number(score) -> score * 1.0
      _ -> 0.0
    end
  end

  defp coverage_gap(_features, 0), do: 0.0

  defp coverage_gap(features, expected) when expected > 0 do
    actual = Map.get(features, :evidence_count, 0)
    gap = max(0, expected - actual)
    gap / expected
  end

  defp confidence_band(c) when c >= 0.75, do: :high
  defp confidence_band(c) when c >= 0.5, do: :medium
  defp confidence_band(c) when c >= 0.25, do: :low
  defp confidence_band(_), do: :very_low

  defp clamp(value) when value < 0.0, do: 0.0
  defp clamp(value) when value > 1.0, do: 1.0
  defp clamp(value), do: value * 1.0
end
