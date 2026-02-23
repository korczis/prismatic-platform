defmodule AiDrift.Ensemble.KsAdapter do
  @moduledoc """
  Adapter wrapping `AppAiEvoMonitor.DriftDetector.detect/2` with `:kswin` method.

  Delegates to the KSWIN (Kolmogorov-Smirnov Windowed) test and normalizes
  the output to the standard `raw_score` format.
  """

  @behaviour AiDrift.Ensemble.TestAdapter

  alias AppAiEvoMonitor.DriftDetector

  @impl true
  @spec test_id() :: :ks
  def test_id, do: :ks

  @impl true
  @spec run([number()], [number()], keyword()) ::
          {:ok, AiDrift.Types.raw_score()} | {:error, String.t()}
  def run(reference, observed, _opts \\ []) when is_list(reference) and is_list(observed) do
    combined = reference ++ observed
    min_required = 10

    if length(combined) < min_required do
      {:error, "KS test requires at least #{min_required} observations, got #{length(combined)}"}
    else
      result = DriftDetector.detect(combined, method: :kswin)

      {:ok,
       %{
         test: :ks,
         detected: result.detected,
         magnitude: result.magnitude / 1.0,
         confidence: result.confidence / 1.0
       }}
    end
  end
end
