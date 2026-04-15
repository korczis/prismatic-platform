# SEAL:INSECURE_RANDOM_OK — this module MUST use :rand (not :crypto)
# because it is a *deterministic* seed generator. The whole point is
# `generate_outcomes/1` with the same `:seed` integer producing the same
# output so tests can assert on it and the dashboard renders a stable
# baseline between reloads. Cryptographic randomness would defeat the
# purpose. No output of this module ever touches a security context.
defmodule PrismaticDd.Decision.CalibrationSeed do
  @moduledoc """
  Realistic calibration state generator used by the Calibration Dashboard
  when the live database has no outcomes yet.

  Pure functional module. No GenServer, no DB, no IO. Takes an optional
  seed integer so the same input always produces the same output — this
  makes LiveView mounts deterministic under test and lets us assert on
  specific Brier / ECE / drift values.

  ## What it generates

  A list of `OutcomeProcessor`-compatible outcome maps (keys used by
  `brier_score/1`, `calibration_stats/1`, `verdict_metrics/1`) plus a
  companion list of "recent cases" maps shaped like the reduced
  DecisionCase rows rendered by the dashboard.

  The distribution is intentionally **overconfident**: predictions
  skew toward `0.85..0.98` confidence, but only ~70% of high-confidence
  predictions are actually correct. This surfaces every failure mode
  the "CONFIDENCE IS NOT TRUTH" doctrine was designed to catch —
  overconfidence, drift, and widening ECE.

  ## Example

      iex> PrismaticDd.Decision.CalibrationSeed.generate_outcomes(count: 5, seed: 42)
      ...> |> length()
      5

      iex> outcomes = PrismaticDd.Decision.CalibrationSeed.generate_outcomes(count: 30, seed: 1)
      iex> Enum.all?(outcomes, fn o -> o.recommended_confidence >= 0.0 and o.recommended_confidence <= 1.0 end)
      true
  """

  @verdicts ~w(proceed proceed_with_conditions caution halt)

  @typedoc "Shape compatible with OutcomeProcessor.brier_score/1 and calibration_stats/1."
  @type outcome :: %{
          case_id: String.t(),
          recommended_confidence: float(),
          recommended_verdict: String.t(),
          correctness: String.t(),
          actual_outcome: String.t(),
          recorded_at: DateTime.t()
        }

  @typedoc "Trimmed recent-case row rendered by the dashboard."
  @type recent_case :: %{
          id: String.t(),
          title: String.t(),
          subject_name: String.t(),
          verdict: String.t(),
          confidence: float(),
          correctness: String.t(),
          decided_at: DateTime.t()
        }

  @typedoc "Brier history point for the time-series chart."
  @type brier_point :: %{timestamp: DateTime.t(), brier_score: float(), sample_size: non_neg_integer()}

  @default_count 48
  @default_seed 42

  @doc """
  Generate a deterministic list of outcome maps.

  ## Options

    * `:count` — number of outcomes to generate (default: #{@default_count})
    * `:seed` — integer used to seed `:rand` (default: #{@default_seed})
    * `:now` — base `DateTime` for generated timestamps (default:
      `DateTime.utc_now/0`). Pin this in tests to make output fully
      deterministic.
  """
  @spec generate_outcomes(keyword()) :: [outcome()]
  def generate_outcomes(opts \\ []) do
    count = Keyword.get(opts, :count, @default_count)
    seed = Keyword.get(opts, :seed, @default_seed)
    now = Keyword.get(opts, :now, DateTime.utc_now())

    :rand.seed(:exsplus, {seed, seed + 1, seed + 2})

    for i <- 1..count do
      build_outcome(i, now)
    end
  end

  @doc """
  Generate a deterministic list of recent-case rows that mirror the
  outcomes list (same case ids + timestamps).

  Used by the dashboard "Recent Decided Cases" table.
  """
  @spec generate_recent_cases([outcome()]) :: [recent_case()]
  def generate_recent_cases(outcomes) when is_list(outcomes) do
    outcomes
    |> Enum.take(10)
    |> Enum.map(fn o ->
      %{
        id: o.case_id,
        title: "Acme Holdings #{String.slice(o.case_id, -4, 4) |> String.upcase()}",
        subject_name: "Acme Holdings s.r.o.",
        verdict: o.recommended_verdict,
        confidence: o.recommended_confidence,
        correctness: o.correctness,
        decided_at: o.recorded_at
      }
    end)
  end

  @doc """
  Build a Brier-score time series from the outcomes list by walking the
  list left-to-right, recomputing the running Brier score every window
  entries.

  Returns a list of `%{timestamp, brier_score, sample_size}` maps
  ordered oldest-first, suitable for a Chart.js line chart.

  ## Options

    * `:window` — rolling window size (default: 5)
  """
  @spec brier_history([outcome()], keyword()) :: [brier_point()]
  def brier_history(outcomes, opts \\ []) when is_list(outcomes) do
    window = Keyword.get(opts, :window, 5)

    outcomes
    |> Enum.sort_by(&Map.fetch!(&1, :recorded_at), {:asc, DateTime})
    |> build_rolling_points(window)
  end

  @doc """
  Build a reliability diagram from the outcomes list.

  Returns a list of `%{bucket, predicted, observed, count, delta}` maps
  ordered by ascending bucket midpoint. Matches the shape produced by
  `PrismaticDd.Decision.OutcomeProcessor.calibration_stats/1` but
  flattened into a sortable list for Chart.js.
  """
  @spec reliability_points([outcome()]) :: [
          %{
            bucket: String.t(),
            predicted: float(),
            observed: float(),
            count: non_neg_integer(),
            delta: float()
          }
        ]
  def reliability_points(outcomes) when is_list(outcomes) do
    outcomes
    |> PrismaticDd.Decision.OutcomeProcessor.calibration_stats()
    |> Map.fetch!(:buckets)
    |> Enum.map(fn {bucket, stats} ->
      Map.put(stats, :bucket, bucket)
    end)
    |> Enum.sort_by(& &1.bucket)
  end

  @doc """
  Produce an opinionated "overall" map consumed by the dashboard to
  render the gauge + probe tiles.

  Returns:
    * `:brier_score` — float in `[0.0, 1.0]`
    * `:overall_accuracy` — float in `[0.0, 1.0]`
    * `:ece` — Expected Calibration Error float in `[0.0, 1.0]`
    * `:overconfidence` — boolean
    * `:drift_magnitude` — float (0..1 scale)
    * `:total_outcomes` — integer
  """
  @spec summary([outcome()]) :: %{
          brier_score: float(),
          overall_accuracy: float(),
          ece: float(),
          overconfidence: boolean(),
          drift_magnitude: float(),
          total_outcomes: non_neg_integer()
        }
  def summary(outcomes) when is_list(outcomes) do
    brier = PrismaticDd.Decision.OutcomeProcessor.brier_score(outcomes)
    stats = PrismaticDd.Decision.OutcomeProcessor.calibration_stats(outcomes)

    %{
      brier_score: brier,
      overall_accuracy: stats.overall_accuracy,
      ece: expected_calibration_error(stats.buckets),
      overconfidence: overconfident?(outcomes),
      drift_magnitude: drift_magnitude(outcomes),
      total_outcomes: stats.total_outcomes
    }
  end

  # ---------------------------------------------------------------------------
  # private
  # ---------------------------------------------------------------------------

  @spec build_outcome(integer(), DateTime.t()) :: outcome()
  defp build_outcome(i, now) do
    confidence = pick_confidence()
    verdict = pick_verdict(confidence)
    correctness = pick_correctness(confidence)

    %{
      case_id: "seed-#{String.pad_leading(Integer.to_string(i), 4, "0")}",
      recommended_confidence: confidence,
      recommended_verdict: verdict,
      correctness: correctness,
      actual_outcome: actual_outcome_for(correctness),
      recorded_at: DateTime.add(now, -i * 3600, :second)
    }
  end

  @spec pick_confidence() :: float()
  defp pick_confidence do
    # Bias toward high confidence to surface the overconfidence failure.
    case :rand.uniform() do
      r when r < 0.55 -> round3(0.85 + :rand.uniform() * 0.13)
      r when r < 0.85 -> round3(0.70 + :rand.uniform() * 0.15)
      _ -> round3(0.40 + :rand.uniform() * 0.30)
    end
  end

  @spec pick_verdict(float()) :: String.t()
  defp pick_verdict(confidence) when confidence >= 0.85, do: "proceed"
  defp pick_verdict(confidence) when confidence >= 0.70, do: "proceed_with_conditions"
  defp pick_verdict(confidence) when confidence >= 0.50, do: "caution"
  defp pick_verdict(_), do: Enum.random(@verdicts)

  @spec pick_correctness(float()) :: String.t()
  defp pick_correctness(confidence) do
    # Roll against an accuracy curve that deliberately undershoots
    # predicted confidence — this is what triggers the Brier/ECE warnings.
    target_accuracy = confidence - 0.20 + :rand.uniform() * 0.10

    cond do
      :rand.uniform() < target_accuracy -> "correct"
      :rand.uniform() < 0.15 -> "partially_correct"
      true -> "incorrect"
    end
  end

  @spec actual_outcome_for(String.t()) :: String.t()
  defp actual_outcome_for("correct"), do: "positive"
  defp actual_outcome_for("partially_correct"), do: "mixed"
  defp actual_outcome_for(_), do: "negative"

  @spec round3(float()) :: float()
  defp round3(value), do: Float.round(value, 3)

  @spec build_rolling_points([outcome()], pos_integer()) :: [brier_point()]
  defp build_rolling_points([], _window), do: []

  defp build_rolling_points(sorted, window) do
    sorted
    |> Enum.with_index(1)
    |> Enum.map(fn {_o, i} ->
      slice =
        sorted
        |> Enum.take(i)
        |> Enum.take(-window)

      latest = List.last(slice)

      %{
        timestamp: Map.fetch!(latest, :recorded_at),
        brier_score: PrismaticDd.Decision.OutcomeProcessor.brier_score(slice),
        sample_size: length(slice)
      }
    end)
  end

  @spec expected_calibration_error(map()) :: float()
  defp expected_calibration_error(buckets) when is_map(buckets) do
    total =
      buckets
      |> Map.values()
      |> Enum.map(& &1.count)
      |> Enum.sum()

    if total == 0 do
      0.0
    else
      weighted =
        buckets
        |> Map.values()
        |> Enum.reduce(0.0, fn stats, acc ->
          acc + stats.count / total * abs(stats.predicted - stats.observed)
        end)

      Float.round(weighted, 4)
    end
  end

  @spec overconfident?([outcome()]) :: boolean()
  defp overconfident?([]), do: false

  defp overconfident?(outcomes) do
    mean_conf = mean_of(outcomes, &Map.fetch!(&1, :recommended_confidence))

    observed =
      outcomes
      |> Enum.count(&(Map.get(&1, :correctness) == "correct"))
      |> Kernel./(length(outcomes))

    mean_conf - observed > 0.15
  end

  @spec drift_magnitude([outcome()]) :: float()
  defp drift_magnitude(outcomes) when length(outcomes) < 10, do: 0.0

  defp drift_magnitude(outcomes) do
    sorted = Enum.sort_by(outcomes, &Map.fetch!(&1, :recorded_at), {:asc, DateTime})
    half = div(length(sorted), 2)
    {earlier, recent} = Enum.split(sorted, half)

    brier_earlier = PrismaticDd.Decision.OutcomeProcessor.brier_score(earlier)
    brier_recent = PrismaticDd.Decision.OutcomeProcessor.brier_score(recent)

    Float.round(abs(brier_recent - brier_earlier), 4)
  end

  @spec mean_of([outcome()], (outcome() -> number())) :: float()
  defp mean_of([], _fun), do: 0.0

  defp mean_of(list, fun) do
    sum = list |> Enum.map(fun) |> Enum.sum()
    sum / length(list)
  end
end
