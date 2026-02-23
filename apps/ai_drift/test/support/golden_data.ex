defmodule AiDrift.Test.GoldenData do
  @moduledoc """
  Golden test data for pipeline validation.

  Provides pre-computed reference and observed distributions with known
  drift/no-drift labels for regression testing.
  """

  @doc """
  Return a stable reference distribution (100 points).
  """
  @spec reference() :: [float()]
  def reference do
    for i <- 1..100, do: :math.sin(i / 10.0) + 5.0
  end

  @doc """
  Return an observed distribution identical to reference (no drift).
  """
  @spec no_drift_observed() :: [float()]
  def no_drift_observed do
    reference()
  end

  @doc """
  Return an observed distribution with clear mean shift (drift).
  """
  @spec drift_observed() :: [float()]
  def drift_observed do
    Enum.map(reference(), &(&1 + 3.0))
  end

  @doc """
  Return an observed distribution with variance scaling (drift).
  """
  @spec scaled_drift_observed() :: [float()]
  def scaled_drift_observed do
    Enum.map(reference(), &(&1 * 2.5))
  end

  @doc """
  Return training scores and labels for calibration.

  Generates a labeled dataset where:
  - Scores near 0 are labeled 0 (no drift)
  - Scores near 1 are labeled 1 (drift)
  """
  @spec training_data() :: {[float()], [integer()]}
  def training_data do
    scores = for i <- 1..100, do: i / 100.0

    labels =
      Enum.map(scores, fn s ->
        if s > 0.5, do: 1, else: 0
      end)

    {scores, labels}
  end

  @doc """
  Return a default policy config map.
  """
  @spec default_policy_attrs() :: map()
  def default_policy_attrs do
    %{
      version: "test-1.0.0",
      cost_fp: 10.0,
      cost_fn: 100.0,
      profile: :balanced,
      tests: [:ks, :psi],
      calibration_method: :platt
    }
  end
end
