defmodule AiDrift.Ensemble do
  @moduledoc """
  Layer 1: Ensemble drift detection orchestrator.

  Runs multiple statistical drift tests and aggregates their raw magnitudes.
  No detection decision is made here — L1 only measures. The aggregate
  magnitude flows to L2 (calibration) which maps it to P(drift).

  ## Aggregation Strategy

  Simple mean of raw magnitudes. No biased weighting, no premature
  detection booleans. The calibration layer handles the mapping from
  raw statistics to calibrated probabilities.
  """

  alias AiDrift.Ensemble.{KsAdapter, PsiAdapter}

  @adapter_map %{
    ks: KsAdapter,
    psi: PsiAdapter
  }

  @doc """
  Run the ensemble of statistical tests.

  Returns raw magnitudes from each test and their mean. No detection decisions.
  """
  @spec run([number()], [number()], [AiDrift.Types.test_id()], keyword()) ::
          {:ok, AiDrift.Types.ensemble_result()} | {:error, String.t()}
  def run(reference, observed, test_ids, opts \\ [])

  def run(_reference, _observed, [], _opts), do: {:error, "at least one test must be specified"}

  def run(reference, observed, test_ids, opts)
      when is_list(reference) and is_list(observed) and is_list(test_ids) do
    results = Enum.map(test_ids, &run_adapter(&1, reference, observed, opts))

    case Enum.find(results, &match?({:error, _}, &1)) do
      {:error, _} = error ->
        error

      nil ->
        scores = Enum.map(results, fn {:ok, score} -> score end)
        aggregate = compute_aggregate(scores)

        {:ok, %{scores: scores, aggregate_magnitude: aggregate}}
    end
  end

  @spec run_adapter(AiDrift.Types.test_id(), [number()], [number()], keyword()) ::
          {:ok, AiDrift.Types.raw_score()} | {:error, String.t()}
  defp run_adapter(test_id, reference, observed, opts) do
    case Map.fetch(@adapter_map, test_id) do
      {:ok, adapter} -> adapter.run(reference, observed, opts)
      :error -> {:error, "unknown test adapter: #{test_id}"}
    end
  end

  @doc """
  List available test adapters.
  """
  @spec available_tests() :: [AiDrift.Types.test_id()]
  def available_tests, do: Map.keys(@adapter_map)

  @spec compute_aggregate([AiDrift.Types.raw_score()]) :: float()
  defp compute_aggregate([]), do: 0.0

  defp compute_aggregate(scores) do
    magnitudes = Enum.map(scores, & &1.magnitude)
    Enum.sum(magnitudes) / length(magnitudes)
  end
end
