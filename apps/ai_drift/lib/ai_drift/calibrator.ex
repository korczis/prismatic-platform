defmodule AiDrift.Calibrator do
  @moduledoc """
  Layer 2: Calibration orchestrator.

  Converts raw ensemble confidence scores into calibrated probabilities
  P(drift) in [0, 1] using either Platt scaling or isotonic regression.

  Delegates all computation to `PrismaticAlgorithms.Calibration` via
  the Platt and Isotonic adapters.
  """

  alias AiDrift.Calibrator.{IsotonicAdapter, Params, PlattAdapter}

  @doc """
  Train calibration parameters from labeled validation data.

  ## Parameters

  - `scores` — Raw confidence scores from the ensemble
  - `labels` — Ground truth binary labels (1 = drift, 0 = no drift)
  - `method` — `:platt` or `:isotonic`
  - `opts` — Additional options

  ## Returns

  `{:ok, Params.t()}` or `{:error, reason}`
  """
  @spec train([number()], [number()], AiDrift.Types.calibration_method(), keyword()) ::
          {:ok, Params.t()} | {:error, String.t()}
  def train(scores, labels, method, opts \\ []) do
    case method do
      :platt -> PlattAdapter.train(scores, labels, opts)
      :isotonic -> IsotonicAdapter.train(scores, labels, opts)
    end
  end

  @doc """
  Calibrate a single raw confidence score using trained parameters.

  ## Parameters

  - `score` — Raw confidence score in [0, 1]
  - `params` — Previously trained `Params.t()`

  ## Returns

  `{:ok, calibrated_result}` or `{:error, reason}`
  """
  @spec calibrate(float(), Params.t()) ::
          {:ok, AiDrift.Types.calibrated_result()} | {:error, String.t()}
  def calibrate(score, %Params{} = params) when is_number(score) do
    adapter =
      case params.method do
        :platt -> PlattAdapter
        :isotonic -> IsotonicAdapter
      end

    case adapter.calibrate(score, params) do
      {:ok, probability} ->
        {:ok,
         %{
           probability: probability,
           method: params.method,
           raw_confidence: score / 1.0
         }}

      {:error, _} = error ->
        error
    end
  end
end
