defmodule Prismatic.DecisionPipeline.DecisionSynthesizer do
  @moduledoc """
  Stage 5 — decision synthesis.

  Combines reasoning and uncertainty to produce the terminal `:decision`
  value plus an `:escalation?` flag in metadata when the confidence sits
  below the configured threshold.

  Default verdict mapping (deterministic):

    * `confidence >= 0.75` → `:proceed`
    * `confidence >= 0.5`  → `:proceed_with_conditions`
    * `confidence >= 0.25` → `:caution`
    * otherwise           → `:halt`

  When the top hypothesis is `nil` (no hypotheses provided) the verdict
  is forced to `:insufficient_input`. When `decision.errors` is non-empty
  the synthesizer emits `:halt_due_to_error`.

  Override the mapping via the `:verdict_fn` option:

      Prismatic.DecisionPipeline.run(input, verdict_fn: fn d ->
        if d.confidence > 0.9, do: :ship, else: :review
      end)
  """

  @behaviour Prismatic.DecisionPipeline.Stage

  alias Prismatic.Decision

  @low_confidence_threshold 0.4

  @impl true
  def name, do: :decision_synthesizer

  @impl true
  def run(%Decision{} = decision, opts) do
    threshold = Keyword.get(opts, :confidence_threshold, @low_confidence_threshold)
    verdict_fn = Keyword.get(opts, :verdict_fn, &default_verdict/1)

    verdict = synthesize(decision, verdict_fn)
    metadata = annotate_escalation(decision, threshold)

    {:ok, %{decision | decision: verdict, metadata: metadata}}
  end

  @doc """
  Apply the verdict function with the standard pre-checks (errors, empty
  hypotheses) so callers don't have to re-implement the guards.
  """
  @spec synthesize(Decision.t(), (Decision.t() -> term())) :: term()
  def synthesize(%Decision{errors: errors}, _fn) when errors != [] do
    :halt_due_to_error
  end

  def synthesize(%Decision{reasoning: %{top_hypothesis: nil}}, _fn) do
    :insufficient_input
  end

  def synthesize(%Decision{reasoning: reasoning} = decision, verdict_fn)
      when is_function(verdict_fn, 1) do
    case Map.get(reasoning, :top_hypothesis) do
      nil -> :insufficient_input
      _ -> verdict_fn.(decision)
    end
  end

  @doc """
  Default verdict mapping by confidence band.
  """
  @spec default_verdict(Decision.t()) :: atom()
  def default_verdict(%Decision{confidence: c}) when c >= 0.75, do: :proceed
  def default_verdict(%Decision{confidence: c}) when c >= 0.5, do: :proceed_with_conditions
  def default_verdict(%Decision{confidence: c}) when c >= 0.25, do: :caution
  def default_verdict(%Decision{}), do: :halt

  defp annotate_escalation(%Decision{confidence: c, metadata: metadata}, threshold)
       when c < threshold do
    metadata
    |> Map.put(:escalation?, true)
    |> Map.put(:escalation_reason, :low_confidence)
    |> Map.put(:confidence_threshold, threshold)
  end

  defp annotate_escalation(%Decision{metadata: metadata}, threshold) do
    metadata
    |> Map.put(:escalation?, false)
    |> Map.put(:confidence_threshold, threshold)
  end
end
