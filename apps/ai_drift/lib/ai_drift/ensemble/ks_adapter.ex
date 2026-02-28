defmodule AiDrift.Ensemble.KsAdapter do
  @moduledoc """
  Adapter wrapping `AppAiEvoMonitor.DriftDetector.detect/2` with `:kswin` method.

  Returns the raw KS magnitude without any detection decision. The detection
  decision is deferred to the calibration (L2) and policy (L4) layers.
  """

  @behaviour AiDrift.Ensemble.TestAdapter

  alias AppAiEvoMonitor.DriftDetector

  @min_observations 10

  @impl true
  @spec test_id() :: :ks
  def test_id, do: :ks

  @impl true
  @spec run([number()], [number()], keyword()) ::
          {:ok, AiDrift.Types.raw_score()} | {:error, String.t()}
  def run(reference, observed, _opts \\ []) when is_list(reference) and is_list(observed) do
    combined = reference ++ observed

    if length(combined) < @min_observations do
      {:error, "KS test requires at least #{@min_observations} observations, got #{length(combined)}"}
    else
      result = DriftDetector.detect(combined, method: :kswin)

      {:ok, %{test: :ks, magnitude: result.magnitude / 1.0}}
    end
  end
end
