defmodule AiDrift.Calibrator.PlattAdapter do
  @moduledoc """
  Adapter wrapping `PrismaticAlgorithms.Calibration.platt_scaling/3`.

  Trains Platt scaling parameters (a, b) from score-label pairs, then
  applies them to convert raw confidence scores to calibrated probabilities.
  """

  alias AiDrift.Calibrator.Params
  alias PrismaticAlgorithms.Calibration

  @doc """
  Train Platt scaling parameters from labeled data.

  ## Parameters

  - `scores` — Raw model scores as list of floats
  - `labels` — Binary labels (0 or 1) as list of integers
  - `opts` — Options passed to `Calibration.platt_scaling/3`

  ## Returns

  `{:ok, Params.t()}` or `{:error, reason}`
  """
  @spec train([number()], [number()], keyword()) ::
          {:ok, Params.t()} | {:error, String.t()}
  def train(scores, labels, opts \\ [])
      when is_list(scores) and is_list(labels) do
    scores_tensor = Nx.tensor(scores, type: :f64)
    labels_tensor = Nx.tensor(labels, type: :s32)

    case Calibration.platt_scaling(scores_tensor, labels_tensor, opts) do
      {:ok, %{a: a, b: b}} ->
        a_val = to_number(a)
        b_val = to_number(b)

        {:ok,
         Params.platt(a_val, b_val,
           n_samples: length(scores),
           trained_at: DateTime.utc_now()
         )}

      {:error, reason} ->
        {:error, "Platt training failed: #{reason}"}
    end
  end

  @doc """
  Apply trained Platt parameters to calibrate a single score.

  ## Parameters

  - `score` — Raw confidence score in [0, 1]
  - `params` — Trained `Params.t()` with `:platt` method

  ## Returns

  `{:ok, probability}` in [0, 1]
  """
  @spec calibrate(float(), Params.t()) :: {:ok, float()} | {:error, String.t()}
  def calibrate(score, %Params{method: :platt, a: a, b: b})
      when is_number(score) and is_number(a) and is_number(b) do
    # p = 1 / (1 + exp(a * score + b))  [Platt sigmoid]
    logit = a * score + b
    logit_clamped = max(-500.0, min(500.0, logit))
    prob = 1.0 / (1.0 + :math.exp(logit_clamped))
    {:ok, clamp(prob, 0.0, 1.0)}
  end

  @spec clamp(float(), float(), float()) :: float()
  defp clamp(val, lo, hi), do: max(lo, min(hi, val))

  @spec to_number(term()) :: float()
  defp to_number(val) when is_number(val), do: val / 1.0
  defp to_number(tensor), do: Nx.to_number(tensor) / 1.0
end
