defmodule AiDrift.Ensemble.PsiAdapter do
  @moduledoc """
  Adapter wrapping `PrismaticAlgorithms.Drift.psi/3` for Population Stability Index.

  Computes PSI between reference and observed distributions via Nx tensors,
  then converts the result to the standard `raw_score` format.

  PSI interpretation:
  - < 0.1  — no significant drift
  - 0.1–0.2 — moderate drift
  - > 0.2  — significant drift
  """

  @behaviour AiDrift.Ensemble.TestAdapter

  alias PrismaticAlgorithms.Drift

  @psi_significant_threshold 0.1

  @impl true
  @spec test_id() :: :psi
  def test_id, do: :psi

  @impl true
  @spec run([number()], [number()], keyword()) ::
          {:ok, AiDrift.Types.raw_score()} | {:error, String.t()}
  def run(reference, observed, opts \\ []) when is_list(reference) and is_list(observed) do
    n_bins = Keyword.get(opts, :n_bins, 10)

    ref_hist = histogram(reference, n_bins)
    obs_hist = histogram(observed, n_bins)

    ref_tensor = Nx.tensor(ref_hist, type: :f64)
    obs_tensor = Nx.tensor(obs_hist, type: :f64)

    case Drift.psi(ref_tensor, obs_tensor) do
      {:ok, %{psi: psi_value}} ->
        detected = psi_value >= @psi_significant_threshold
        confidence = min(psi_value / 0.2, 1.0)

        {:ok,
         %{
           test: :psi,
           detected: detected,
           magnitude: psi_value,
           confidence: confidence
         }}

      {:error, reason} ->
        {:error, "PSI computation failed: #{reason}"}
    end
  end

  @spec histogram([number(), ...], pos_integer()) :: [float()]
  defp histogram([_ | _] = data, n_bins) do
    min_val = Enum.min(data)
    max_val = Enum.max(data)
    range = max_val - min_val

    if range == 0 do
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
