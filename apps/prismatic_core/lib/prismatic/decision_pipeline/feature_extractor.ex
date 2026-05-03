defmodule Prismatic.DecisionPipeline.FeatureExtractor do
  @moduledoc """
  Stage 2 — feature extraction.

  Reads the normalized input and derives a flat map of numeric and
  categorical features that downstream reasoning will consume.

  The default extractor produces:

    * `:signal_count` — number of items in `:signals`
    * `:evidence_count` — number of items in `:evidence`
    * `:hypothesis_count` — number of items in `:hypotheses`
    * `:has_priors?` — whether the input carried prior beliefs
    * `:signal_strength_mean` — mean of `:strength` across signals
      (defaults to 0.0 when no signals carry strength)
    * `:signal_polarity_balance` — sum of `+1`/`-1` directional flags
      across signals (positive = supportive, negative = contradictory)
    * `:domain` — passed through from normalized input

  Domain-specific extractors override this stage by passing
  `:feature_extractor` in the pipeline opts.
  """

  @behaviour Prismatic.DecisionPipeline.Stage

  alias Prismatic.Decision

  @impl true
  def name, do: :feature_extractor

  @impl true
  def run(%Decision{normalized: normalized} = decision, _opts) do
    features = extract(normalized)
    {:ok, %{decision | features: features}}
  end

  @doc """
  Pure extractor exposed for direct use and testing.
  """
  @spec extract(map()) :: map()
  def extract(normalized) when is_map(normalized) do
    signals = Map.get(normalized, :signals, [])
    evidence = Map.get(normalized, :evidence, [])
    hypotheses = Map.get(normalized, :hypotheses, [])
    priors = Map.get(normalized, :priors, %{})

    %{
      domain: Map.get(normalized, :domain, :generic),
      signal_count: length(signals),
      evidence_count: length(evidence),
      hypothesis_count: length(hypotheses),
      has_priors?: map_size(priors) > 0,
      signal_strength_mean: signal_strength_mean(signals),
      signal_polarity_balance: signal_polarity_balance(signals)
    }
  end

  defp signal_strength_mean([]), do: 0.0

  defp signal_strength_mean(signals) do
    {sum, count} =
      Enum.reduce(signals, {0.0, 0}, fn signal, {sum, count} ->
        case Map.get(signal, :strength) do
          n when is_number(n) -> {sum + n, count + 1}
          _ -> {sum, count}
        end
      end)

    if count == 0, do: 0.0, else: sum / count
  end

  defp signal_polarity_balance(signals) do
    Enum.reduce(signals, 0, fn signal, acc ->
      case Map.get(signal, :direction) do
        :supports -> acc + 1
        :refutes -> acc - 1
        _ -> acc
      end
    end)
  end
end
