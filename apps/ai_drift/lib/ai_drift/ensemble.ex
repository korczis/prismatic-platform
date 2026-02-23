defmodule AiDrift.Ensemble do
  @moduledoc """
  Layer 1: Ensemble drift detection orchestrator.

  Runs multiple statistical drift tests in parallel and aggregates their
  raw scores into a unified ensemble result. Each test is executed via
  its adapter implementing `AiDrift.Ensemble.TestAdapter`.

  ## Aggregation Strategy

  The aggregate confidence is the weighted mean of individual test confidences,
  where weights are determined by each test's detection status (detected tests
  contribute full weight, undetected tests contribute reduced weight).
  """

  alias AiDrift.Ensemble.{KsAdapter, PsiAdapter}

  @adapter_map %{
    ks: KsAdapter,
    psi: PsiAdapter
  }

  @doc """
  Run the ensemble of statistical tests.

  ## Parameters

  - `reference` — Baseline distribution
  - `observed` — Current distribution
  - `test_ids` — List of test identifiers to run (e.g., `[:ks, :psi]`)
  - `opts` — Options passed through to adapters

  ## Returns

  `{:ok, ensemble_result}` with aggregated scores, or `{:error, reason}`.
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

        {:ok,
         %{
           scores: scores,
           aggregate_confidence: aggregate,
           any_detected: Enum.any?(scores, & &1.detected)
         }}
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
    {weighted_sum, weight_total} =
      Enum.reduce(scores, {0.0, 0.0}, fn score, {sum, total} ->
        weight = if score.detected, do: 1.0, else: 0.5
        {sum + score.confidence * weight, total + weight}
      end)

    if weight_total > 0, do: weighted_sum / weight_total, else: 0.0
  end
end
