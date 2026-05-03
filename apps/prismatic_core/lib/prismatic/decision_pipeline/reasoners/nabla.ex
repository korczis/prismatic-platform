defmodule Prismatic.DecisionPipeline.Reasoners.Nabla do
  @moduledoc """
  Alternative reasoning method backed by Nabla Infinity (∇∞) epistemic
  evaluation output.

  ## When to use

  Domain teams that already run `PrismaticNabla.evaluate/2` (or any
  Nabla-shaped epistemic reasoner) can plumb its output through the
  canonical `Prismatic.DecisionPipeline` by:

    1. Putting the Nabla output map onto the pipeline input under
       `:nabla_output`.
    2. Calling `Prismatic.DecisionPipeline.run(input, reasoning_method: :nabla)`.

  The `ReasoningEngine` will dispatch `reason(decision, :nabla)` to this
  module, which converts the Nabla output into the canonical reasoning
  shape the rest of the pipeline (`UncertaintyEngine`,
  `DecisionSynthesizer`, `ExplanationEngine`) expects.

  ## Design constraint

  This module does NOT call `PrismaticNabla.*` — that would create a
  reverse dependency from foundational `prismatic_core` to a downstream
  app. Callers run Nabla evaluation themselves and hand the result map
  to this reasoner.

  ## Input shape

  The `:nabla_output` map mirrors `PrismaticNabla.Output`:

      %{
        entity_estimate: %{
          classification: atom(),
          subject: term(),
          confidence_range: {0.0..1.0, 0.0..1.0},
          confidence_level: :low | :medium | :high,
          alternatives: list()
        } | nil,
        signal_clusters: [%{
          modality: atom(),
          signals: list(),
          count: non_neg_integer()
        }] | nil,
        contradictions: [%{
          severity: 0.0..1.0,
          type: atom()
        }] | nil,
        recommendation: :engage | :observe | :ignore | :escalate | :defer | nil
      }

  ## Output shape

  Standard pipeline reasoning map:

      %{
        hypotheses: [%{id, label, score, supporting, refuting}],
        top_hypothesis: %{...} | nil,
        contradiction_index: 0.0..1.0,
        method: :nabla
      }

  ## Single-hypothesis convention

  Nabla emits ONE entity estimate per evaluation. The reasoner therefore
  produces ONE synthetic hypothesis (with `:supporting` = sum of signals
  across modalities, `:refuting` = contradiction count). Callers wanting
  multi-hypothesis Nabla reasoning must run multiple evaluations and
  merge their outputs upstream of the pipeline.
  """

  alias Prismatic.Decision
  alias Prismatic.DecisionPipeline.Utilities

  @doc """
  Build a canonical reasoning map from a `Decision` whose normalized
  input carries a `:nabla_output` map.

  Returns the standard reasoning shape — never raises.

  When `:nabla_output` is missing, returns an empty-hypotheses reasoning
  map; the synthesizer will downstream return `:insufficient_input`.
  """
  @spec reason(Decision.t()) :: map()
  def reason(%Decision{normalized: normalized}) do
    nabla_output = Map.get(normalized, :nabla_output)
    from_nabla_output(nabla_output)
  end

  @doc """
  Pure transformer from a Nabla-shaped output map to the canonical
  reasoning map.

  Exposed publicly so callers can convert Nabla output without going
  through the pipeline (e.g., for batch backfill or diff harnesses).
  """
  @spec from_nabla_output(map() | nil) :: map()
  def from_nabla_output(nil) do
    %{
      hypotheses: [],
      top_hypothesis: nil,
      contradiction_index: 0.0,
      method: :nabla
    }
  end

  def from_nabla_output(%{} = nabla_output) do
    hypothesis = build_hypothesis(nabla_output)
    contradictions = Map.get(nabla_output, :contradictions, []) || []
    contradiction = contradiction_index_from(contradictions)

    hypotheses = if is_nil(hypothesis), do: [], else: [hypothesis]

    %{
      hypotheses: hypotheses,
      top_hypothesis: hypothesis,
      contradiction_index: contradiction,
      method: :nabla
    }
  end

  defp build_hypothesis(%{entity_estimate: nil} = _nabla), do: nil
  defp build_hypothesis(%{entity_estimate: estimate} = nabla) when is_map(estimate) do
    score = score_from_estimate(estimate)
    {id, label} = id_and_label(estimate)

    %{
      id: id,
      label: label,
      score: score,
      supporting: signal_count(nabla),
      refuting: contradiction_count(nabla)
    }
  end

  defp build_hypothesis(_), do: nil

  defp score_from_estimate(%{confidence_range: {lo, hi}}) when is_number(lo) and is_number(hi) do
    Utilities.clamp01((lo + hi) / 2.0)
  end

  defp score_from_estimate(%{confidence_level: :high}), do: 0.85
  defp score_from_estimate(%{confidence_level: :medium}), do: 0.55
  defp score_from_estimate(%{confidence_level: :low}), do: 0.25
  defp score_from_estimate(%{confidence: c}) when is_number(c), do: Utilities.clamp01(c)
  defp score_from_estimate(%{score: s}) when is_number(s), do: Utilities.clamp01(s)
  defp score_from_estimate(_), do: 0.5

  defp id_and_label(estimate) do
    classification = Map.get(estimate, :classification)
    subject = Map.get(estimate, :subject)

    id = id_for(subject, classification)
    label = label_for(classification, subject)
    {id, label}
  end

  defp id_for(nil, classification) when is_atom(classification) and not is_nil(classification),
    do: classification

  defp id_for(nil, _), do: :nabla_estimate
  defp id_for(subject, _) when is_atom(subject) or is_binary(subject), do: subject
  defp id_for(subject, _), do: inspect(subject)

  defp label_for(classification, _) when is_atom(classification) and not is_nil(classification),
    do: Atom.to_string(classification)

  defp label_for(_, subject) when is_binary(subject), do: subject
  defp label_for(_, _), do: "nabla_estimate"

  defp signal_count(%{signal_clusters: clusters}) when is_list(clusters) do
    Enum.reduce(clusters, 0, fn cluster, acc ->
      acc + Map.get(cluster, :count, length(Map.get(cluster, :signals, [])))
    end)
  end

  defp signal_count(_), do: 0

  defp contradiction_count(%{contradictions: list}) when is_list(list), do: length(list)
  defp contradiction_count(_), do: 0

  defp contradiction_index_from([]), do: 0.0

  defp contradiction_index_from(contradictions) when is_list(contradictions) do
    {sum, count} =
      Enum.reduce(contradictions, {0.0, 0}, fn item, {sum, count} ->
        case Map.get(item, :severity) do
          n when is_number(n) -> {sum + Utilities.clamp01(n), count + 1}
          _ -> {sum, count}
        end
      end)

    if count == 0, do: 0.5, else: Utilities.clamp01(sum / count)
  end
end
