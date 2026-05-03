defmodule Prismatic.DecisionPipeline.ExplanationEngine do
  @moduledoc """
  Stage 6 — explanation generation.

  Produces a deterministic, machine-readable explanation map. UI layers
  may render this map however they wish — the explanation engine itself
  emits no markup.

  Schema:

      %{
        verdict: atom(),
        confidence: float(),
        confidence_band: atom(),
        top_drivers: [String.t()],
        counter_evidence: [String.t()],
        what_would_change: [String.t()],
        method: atom(),
        contradiction_index: float()
      }

  `:top_drivers` and `:counter_evidence` are derived from supporting and
  refuting signal counts on the top hypothesis. `:what_would_change`
  surfaces the smallest concrete deltas that would push the verdict into
  the next confidence band — useful for "what evidence would change my
  mind" UX.
  """

  @behaviour Prismatic.DecisionPipeline.Stage

  alias Prismatic.Decision

  @impl true
  def name, do: :explanation_engine

  @impl true
  def run(%Decision{} = decision, _opts) do
    {:ok, %{decision | explanation: build(decision)}}
  end

  @doc """
  Pure builder exposed for direct use and testing.
  """
  @spec build(Decision.t()) :: map()
  def build(%Decision{} = decision) do
    %{
      verdict: decision.decision,
      confidence: decision.confidence,
      confidence_band: get_in(decision.uncertainty, [:band]),
      top_drivers: top_drivers(decision),
      counter_evidence: counter_evidence(decision),
      what_would_change: what_would_change(decision),
      method: get_in(decision.reasoning, [:method]),
      contradiction_index: get_in(decision.reasoning, [:contradiction_index]) || 0.0
    }
  end

  defp top_drivers(%Decision{reasoning: %{top_hypothesis: nil}}), do: []

  defp top_drivers(%Decision{reasoning: reasoning, normalized: normalized}) do
    case reasoning.top_hypothesis do
      %{supporting: n, label: label} when is_integer(n) and n > 0 ->
        ["#{n} supporting signals for #{label}" | jurisdiction_signals(normalized)]

      _ ->
        []
    end
  end

  defp counter_evidence(%Decision{reasoning: %{top_hypothesis: nil}}), do: []

  defp counter_evidence(%Decision{reasoning: reasoning}) do
    case reasoning.top_hypothesis do
      %{refuting: n, label: label} when is_integer(n) and n > 0 ->
        ["#{n} refuting signals against #{label}"]

      _ ->
        []
    end
  end

  defp what_would_change(%Decision{confidence: c, uncertainty: uncertainty}) do
    band = Map.get(uncertainty, :band, :unknown)
    contradiction = Map.get(uncertainty, :contradiction_penalty, 0.0)
    coverage = Map.get(uncertainty, :coverage_penalty, 0.0)

    []
    |> maybe_add(contradiction > 0.05, "Resolve contradictions across hypotheses")
    |> maybe_add(coverage > 0.05, "Gather more evidence to close coverage gap")
    |> maybe_add(c < 0.25 and band != :very_low, "Add high-strength supporting signals")
    |> maybe_add(c < 0.5, "Refine hypothesis priors with subject-matter input")
    |> Enum.reverse()
  end

  defp jurisdiction_signals(%{context: %{jurisdiction: j}}) when is_binary(j) and j != "" do
    ["Jurisdiction context: #{j}"]
  end

  defp jurisdiction_signals(_), do: []

  defp maybe_add(list, true, item), do: [item | list]
  defp maybe_add(list, false, _), do: list
end
