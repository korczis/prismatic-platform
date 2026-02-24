defmodule AiDrift.Ensemble.TestAdapter do
  @moduledoc """
  Behaviour for statistical drift test adapters.

  Each adapter wraps a single drift detection algorithm (KS, PSI, ADWIN, etc.)
  and returns a raw magnitude — no detection decision. Detection is deferred
  to the calibration and policy layers. Adapters are stateless.
  """

  @doc """
  Run the statistical test on the given observations.

  Returns `{:ok, %{test: atom, magnitude: float}}` — the raw test statistic.
  No threshold comparisons, no detected booleans. Just the measurement.
  """
  @callback run(reference :: [number()], observed :: [number()], opts :: keyword()) ::
              {:ok, AiDrift.Types.raw_score()} | {:error, String.t()}

  @doc """
  Return the test identifier for this adapter.
  """
  @callback test_id() :: AiDrift.Types.test_id()
end
