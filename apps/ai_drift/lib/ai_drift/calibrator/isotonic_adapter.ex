defmodule AiDrift.Calibrator.IsotonicAdapter do
  @moduledoc """
  Adapter wrapping `PrismaticAlgorithms.Calibration.isotonic_regression/3`.

  Trains isotonic regression from score-label pairs and applies it to
  calibrate raw confidence scores to probabilities. Isotonic regression
  makes no parametric assumptions — it only requires monotonicity.
  """

  alias AiDrift.Calibrator.Params
  alias PrismaticAlgorithms.Calibration

  @doc """
  Train isotonic regression parameters from labeled data.

  ## Parameters

  - `scores` — Raw model scores as list of floats
  - `labels` — Binary labels (0 or 1) as list of integers
  - `opts` — Options passed to `Calibration.isotonic_regression/3`

  ## Returns

  `{:ok, Params.t()}` or `{:error, reason}`
  """
  @spec train([number()], [number()], keyword()) ::
          {:ok, Params.t()} | {:error, String.t()}
  def train(scores, labels, opts \\ [])
      when is_list(scores) and is_list(labels) do
    scores_tensor = Nx.tensor(scores, type: :f64)
    int_labels = Enum.map(labels, fn l -> if is_float(l), do: round(l), else: l end)
    labels_tensor = Nx.tensor(int_labels, type: :s32)

    case Calibration.isotonic_regression(scores_tensor, labels_tensor, opts) do
      {:ok, %{values: values_tensor}} ->
        calibrated = Nx.to_flat_list(values_tensor)
        points = Enum.zip(scores, calibrated)

        {:ok,
         Params.isotonic(points,
           n_samples: length(scores),
           trained_at: DateTime.utc_now()
         )}

      {:error, reason} ->
        {:error, "Isotonic training failed: #{reason}"}
    end
  end

  @doc """
  Apply trained isotonic parameters to calibrate a single score.

  Uses piecewise-constant interpolation from the trained points:
  finds the closest trained score and returns its calibrated value.

  ## Parameters

  - `score` — Raw confidence score
  - `params` — Trained `Params.t()` with `:isotonic` method

  ## Returns

  `{:ok, probability}` in [0, 1]
  """
  @spec calibrate(float(), Params.t()) :: {:ok, float()} | {:error, String.t()}
  def calibrate(score, %Params{method: :isotonic, isotonic_points: points})
      when is_number(score) and is_list(points) and points != [] do
    sorted = Enum.sort_by(points, &elem(&1, 0))
    prob = interpolate_isotonic(score, sorted)
    {:ok, clamp(prob, 0.0, 1.0)}
  end

  def calibrate(_score, %Params{method: :isotonic, isotonic_points: points})
      when points == [] or is_nil(points) do
    {:error, "isotonic params have no trained points"}
  end

  @spec interpolate_isotonic(number(), [{float(), float()}]) :: float()
  defp interpolate_isotonic(score, [{first_x, first_y} | _]) when score <= first_x, do: first_y

  defp interpolate_isotonic(score, sorted) do
    {_x, y} =
      Enum.reduce(sorted, hd(sorted), fn {x, _y} = point, best ->
        if x <= score, do: point, else: best
      end)

    y
  end

  @spec clamp(float(), float(), float()) :: float()
  defp clamp(val, lo, hi), do: max(lo, min(hi, val))
end
