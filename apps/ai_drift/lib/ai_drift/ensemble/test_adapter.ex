defmodule AiDrift.Ensemble.TestAdapter do
  @moduledoc """
  Behaviour for statistical drift test adapters.

  Each adapter wraps a single drift detection algorithm (KS, PSI, ADWIN, etc.)
  and returns a standardized raw score. Adapters are stateless — all state
  is passed in via the observation data and options.
  """

  @doc """
  Run the statistical test on the given observations.

  ## Parameters

  - `reference` — Reference (baseline) distribution as a list of numbers
  - `observed` — Observed (current) distribution as a list of numbers
  - `opts` — Adapter-specific options

  ## Returns

  `{:ok, raw_score}` or `{:error, reason}`
  """
  @callback run(reference :: [number()], observed :: [number()], opts :: keyword()) ::
              {:ok, AiDrift.Types.raw_score()} | {:error, String.t()}

  @doc """
  Return the test identifier for this adapter.
  """
  @callback test_id() :: AiDrift.Types.test_id()
end
