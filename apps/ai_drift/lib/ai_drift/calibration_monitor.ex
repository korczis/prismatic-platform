defmodule AiDrift.CalibrationMonitor do
  @moduledoc """
  Layer 5: Self-monitoring of calibration distribution drift.

  Monitors the pipeline's own output distribution for calibration drift
  using rolling PSI. If the distribution of P(drift) outputs shifts
  significantly from the training distribution, recalibration is needed.

  Delegates to `PrismaticAlgorithms.Drift.rolling_psi/4`.
  """

  alias PrismaticAlgorithms.Drift

  @psi_recalibration_threshold 0.1

  @doc """
  Check if the pipeline's calibration has drifted.

  ## Parameters

  - `reference_probs` — P(drift) distribution from calibration training set
  - `recent_probs` — Recent P(drift) outputs from production
  - `opts` — Options:
    - `:n_bins` — Number of histogram bins (default: 10)
    - `:threshold` — PSI threshold for recalibration (default: 0.1)

  ## Returns

  `{:ok, monitor_result}` with PSI value and recalibration flag.
  """
  @spec check([float()], [float()], keyword()) ::
          {:ok, AiDrift.Types.monitor_result()} | {:error, String.t()}
  def check(reference_probs, recent_probs, opts \\ [])
      when is_list(reference_probs) and is_list(recent_probs) do
    n_bins = Keyword.get(opts, :n_bins, 10)
    threshold = Keyword.get(opts, :threshold, @psi_recalibration_threshold)

    if length(reference_probs) < 2 or length(recent_probs) < 2 do
      {:error, "need at least 2 probabilities in both reference and recent sets"}
    else
      ref_hist = histogram(reference_probs, n_bins)
      recent_hist = histogram(recent_probs, n_bins)

      ref_tensor = Nx.tensor(ref_hist, type: :f64)
      recent_tensor = Nx.tensor(recent_hist, type: :f64)

      case Drift.psi(ref_tensor, recent_tensor) do
        {:ok, %{psi: psi_value}} ->

          {:ok,
           %{
             calibration_psi: psi_value,
             recalibration_needed: psi_value >= threshold
           }}

        {:error, reason} ->
          {:error, "Calibration monitoring failed: #{reason}"}
      end
    end
  end

  @spec histogram([number(), ...], pos_integer()) :: [float()]
  defp histogram([_ | _] = data, n_bins) do
    min_val = Enum.min(data)
    max_val = Enum.max(data)
    range = max_val - min_val

    if range == 0.0 or range == 0 do
      counts = List.duplicate(0.0, n_bins)
      mid = div(n_bins, 2)
      List.replace_at(counts, mid, 1.0)
    else
      bin_width = range / n_bins
      n = length(data)

      counts =
        Enum.reduce(data, List.duplicate(0, n_bins), fn val, acc ->
          bin = trunc((val - min_val) / bin_width)
          bin = min(bin, n_bins - 1)
          List.update_at(acc, bin, &(&1 + 1))
        end)

      Enum.map(counts, fn c -> c / n end)
    end
  end
end
