defmodule AiDrift.GoldenDataset do
  @moduledoc """
  Golden test case management for pipeline validation.

  Provides labeled test cases with known outcomes for:
  - Regression testing (no "always-true" bug returns)
  - Calibration validation (ECE within bounds)
  - Threshold verification (decisions match expected outcomes)

  Golden data includes both DRIFT and NO_DRIFT cases to ensure
  the pipeline can produce both outcomes.
  """

  @type golden_case :: %{
          id: String.t(),
          reference: [number()],
          observed: [number()],
          expected_drift: boolean(),
          description: String.t()
        }

  @doc """
  Load the built-in golden dataset.

  Returns a list of labeled test cases covering:
  - Identical distributions (NO_DRIFT)
  - Shifted distributions (DRIFT)
  - Scaled distributions (DRIFT)
  - Mixed patterns

  Each case includes a reference distribution, observed distribution,
  and expected drift label.
  """
  @spec load() :: {:ok, [golden_case()]}
  def load do
    {:ok, generate_golden_cases()}
  end

  @doc """
  Validate that a set of Decisions matches the golden dataset.

  ## Parameters

  - `decisions` — List of `%AiDrift.Decision{}` in same order as golden cases
  - `golden_cases` — The golden dataset

  ## Returns

  `{:ok, %{accuracy: float, errors: [map]}}` or `{:error, reason}`
  """
  @spec validate([AiDrift.Decision.t()], [golden_case()]) ::
          {:ok, map()} | {:error, String.t()}
  def validate(decisions, golden_cases)
      when is_list(decisions) and is_list(golden_cases) do
    if length(decisions) != length(golden_cases) do
      {:error,
       "decision count (#{length(decisions)}) != golden case count (#{length(golden_cases)})"}
    else
      results =
        Enum.zip(decisions, golden_cases)
        |> Enum.map(fn {decision, golden} ->
          %{
            id: golden.id,
            expected: golden.expected_drift,
            actual: decision.detected,
            probability: decision.probability,
            correct: decision.detected == golden.expected_drift
          }
        end)

      correct_count = Enum.count(results, & &1.correct)
      accuracy = correct_count / length(results)
      errors = Enum.reject(results, & &1.correct)

      has_true_negatives = Enum.any?(results, fn r -> not r.expected and not r.actual end)

      # Calibration quality metrics
      brier_score = compute_brier_score(results)
      ece = compute_ece(results)

      {:ok,
       %{
         accuracy: accuracy,
         total: length(results),
         correct: correct_count,
         errors: errors,
         has_true_negatives: has_true_negatives,
         brier_score: brier_score,
         ece: ece
       }}
    end
  end

  @doc """
  Compute Brier score: mean squared error between predicted probability and binary outcome.

  Lower is better. Range [0, 1]. A perfect calibrated model on balanced data scores ~0.25.
  """
  @spec compute_brier_score([map()]) :: float()
  def compute_brier_score(results) when is_list(results) and length(results) > 0 do
    sum =
      Enum.reduce(results, 0.0, fn r, acc ->
        label = if r.expected, do: 1.0, else: 0.0
        prob = r.probability || 0.0
        acc + (prob - label) * (prob - label)
      end)

    sum / length(results)
  end

  @doc """
  Compute Expected Calibration Error (ECE) with equal-width binning.

  Measures how well predicted probabilities match actual frequencies.
  Lower is better. Range [0, 1]. Enterprise target: ECE < 0.10.
  """
  @spec compute_ece([map()], pos_integer()) :: float()
  def compute_ece(results, n_bins \\ 10)
      when is_list(results) and length(results) > 0 do
    n = length(results)

    # Bin results by predicted probability
    bins =
      Enum.group_by(results, fn r ->
        prob = r.probability || 0.0
        bin = trunc(prob * n_bins)
        min(bin, n_bins - 1)
      end)

    # ECE = sum over bins of (bin_size / n) * |avg_confidence - avg_accuracy|
    Enum.reduce(0..(n_bins - 1), 0.0, fn bin_idx, acc ->
      case Map.get(bins, bin_idx) do
        nil ->
          acc

        bin_results ->
          bin_size = length(bin_results)
          avg_confidence = Enum.sum(Enum.map(bin_results, &(&1.probability || 0.0))) / bin_size

          avg_accuracy =
            Enum.count(bin_results, & &1.correct) / bin_size

          acc + bin_size / n * abs(avg_confidence - avg_accuracy)
      end
    end)
  end

  @spec generate_golden_cases() :: [golden_case()]
  defp generate_golden_cases do
    no_drift_cases() ++ drift_cases()
  end

  @spec no_drift_cases() :: [golden_case()]
  defp no_drift_cases do
    base = for i <- 1..100, do: :math.sin(i / 10.0) + 5.0

    Enum.map(1..60, fn i ->
      noise = for j <- 1..100, do: :math.sin((j + i * 0.01) / 10.0) + 5.0 + :math.cos(j * i) * 0.01

      %{
        id: "no_drift_#{String.pad_leading(Integer.to_string(i), 3, "0")}",
        reference: base,
        observed: noise,
        expected_drift: false,
        description: "Identical distribution with minor noise variation #{i}"
      }
    end)
  end

  @spec drift_cases() :: [golden_case()]
  defp drift_cases do
    base = for i <- 1..100, do: :math.sin(i / 10.0) + 5.0

    shift_cases =
      Enum.map(1..20, fn i ->
        shift = i * 0.5
        shifted = Enum.map(base, &(&1 + shift))

        %{
          id: "drift_shift_#{String.pad_leading(Integer.to_string(i), 3, "0")}",
          reference: base,
          observed: shifted,
          expected_drift: true,
          description: "Mean-shifted distribution by #{shift}"
        }
      end)

    scale_cases =
      Enum.map(1..20, fn i ->
        scale = 1.0 + i * 0.3
        scaled = Enum.map(base, &(&1 * scale))

        %{
          id: "drift_scale_#{String.pad_leading(Integer.to_string(i), 3, "0")}",
          reference: base,
          observed: scaled,
          expected_drift: true,
          description: "Variance-scaled distribution by factor #{scale}"
        }
      end)

    shift_cases ++ scale_cases
  end
end
