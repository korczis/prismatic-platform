defmodule AiDrift.Calibrator.PlattAdapter do
  @moduledoc """
  Adapter wrapping `PrismaticAlgorithms.Calibration.platt_scaling/3`.

  Trains Platt scaling parameters (a, b) from score-label pairs, then
  applies them to convert raw magnitude scores to calibrated probabilities.

  Scores are z-score standardized before fitting to prevent Newton-Raphson
  divergence for scores outside [0, 1] range. The normalization parameters
  (mean, std) are stored alongside a, b for use during calibration.
  """

  alias AiDrift.Calibrator.Params
  alias PrismaticAlgorithms.Calibration

  @doc """
  Train Platt scaling parameters from labeled data.

  Standardizes scores to z-scores before fitting to ensure numerical
  stability of the Newton-Raphson optimizer for arbitrary score ranges.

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
    # Z-score standardize scores before fitting.
    # This prevents Newton-Raphson divergence for wide score ranges.
    {standardized, mean, std} = standardize(scores)

    scores_tensor = Nx.tensor(standardized, type: :f64)
    int_labels = Enum.map(labels, fn l -> if is_float(l), do: round(l), else: l end)
    labels_tensor = Nx.tensor(int_labels, type: :s32)

    case Calibration.platt_scaling(scores_tensor, labels_tensor, opts) do
      {:ok, %{a: a, b: b}} ->
        a_val = to_number(a)
        b_val = to_number(b)

        {:ok,
         Params.platt(a_val, b_val,
           n_samples: length(scores),
           trained_at: DateTime.utc_now(),
           score_mean: mean,
           score_std: std
         )}

      {:error, reason} ->
        {:error, "Platt training failed: #{reason}"}
    end
  end

  @doc """
  Apply trained Platt parameters to calibrate a single score.

  The score is standardized using the same mean/std from training
  before applying the sigmoid transform.

  ## Parameters

  - `score` — Raw magnitude score (any range)
  - `params` — Trained `Params.t()` with `:platt` method

  ## Returns

  `{:ok, probability}` in [0, 1]
  """
  @spec calibrate(float(), Params.t()) :: {:ok, float()} | {:error, String.t()}
  def calibrate(score, %Params{method: :platt, a: a, b: b, score_mean: mean, score_std: std,
                               logit_clamp_min: clamp_min, logit_clamp_max: clamp_max})
      when is_number(score) and is_number(a) and is_number(b) do
    z = standardize_single(score, mean, std)
    logit = a * z + b
    logit_clamped = max(clamp_min, min(clamp_max, logit))
    prob = 1.0 / (1.0 + :math.exp(logit_clamped))
    {:ok, clamp(prob, 0.0, 1.0)}
  end

  # Fallback for legacy params without normalization
  def calibrate(score, %Params{method: :platt, a: a, b: b, score_mean: nil,
                               logit_clamp_min: clamp_min, logit_clamp_max: clamp_max})
      when is_number(score) and is_number(a) and is_number(b) do
    logit = a * score + b
    logit_clamped = max(clamp_min, min(clamp_max, logit))
    prob = 1.0 / (1.0 + :math.exp(logit_clamped))
    {:ok, clamp(prob, 0.0, 1.0)}
  end

  # Z-score standardization: (x - mean) / std
  @spec standardize([number()]) :: {[float()], float(), float()}
  defp standardize(scores) do
    n = length(scores)
    mean = Enum.sum(scores) / n

    variance =
      scores
      |> Enum.map(fn s -> (s - mean) * (s - mean) end)
      |> Enum.sum()
      |> Kernel./(n)

    std = if variance > 1.0e-12, do: :math.sqrt(variance), else: 1.0

    standardized = Enum.map(scores, fn s -> (s - mean) / std end)
    {standardized, mean / 1.0, std / 1.0}
  end

  @spec standardize_single(number(), float() | nil, float() | nil) :: float()
  defp standardize_single(score, nil, _std), do: score / 1.0
  defp standardize_single(score, _mean, nil), do: score / 1.0
  defp standardize_single(score, mean, std) when std > 1.0e-12, do: (score - mean) / std
  defp standardize_single(score, mean, _std), do: score - mean

  @spec clamp(float(), float(), float()) :: float()
  defp clamp(val, lo, hi), do: max(lo, min(hi, val))

  @spec to_number(term()) :: float()
  defp to_number(val) when is_number(val), do: val / 1.0
  defp to_number(tensor), do: Nx.to_number(tensor) / 1.0
end
