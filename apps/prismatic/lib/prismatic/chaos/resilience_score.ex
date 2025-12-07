defmodule Prismatic.Chaos.ResilienceScore do
  @moduledoc """
  Unified ResilienceScore calculation across all Epistemic Chaos Monkey layers.

  Provides consistent scoring metrics for system resilience under chaos conditions,
  combining MTTD (Mean Time To Detect), MTTR (Mean Time To Recover), error rates,
  and recovery success rates into a single 0-100 score.

  ## Scoring Formula

  ```
  ResilienceScore = (
    detection_score * 0.25 +
    recovery_score * 0.35 +
    stability_score * 0.25 +
    quality_score * 0.15
  )
  ```

  Where:
  - **Detection Score**: Speed of detecting failures (MTTD)
  - **Recovery Score**: Speed and success of recovery (MTTR)
  - **Stability Score**: System stability under chaos (error rate)
  - **Quality Score**: Data quality and correctness after recovery

  ## Interpretation

  - **90-100**: Excellent resilience
  - **75-89**: Good resilience
  - **60-74**: Acceptable resilience
  - **40-59**: Poor resilience
  - **0-39**: Critical resilience issues

  ## Examples

  ```elixir
  # Calculate score from chaos injection result
  result = %{
    mttd_ms: 250,
    mttr_ms: 1500,
    error_count: 2,
    total_requests: 100,
    recovery_success: true,
    data_corruption: 0.05
  }

  {:ok, score} = ResilienceScore.calculate(result)
  # => {:ok, %{score: 87.5, grade: :good, ...}}

  # Aggregate scores from multiple injections
  scores = [85.0, 92.0, 78.0, 88.0]
  aggregate = ResilienceScore.aggregate(scores)
  # => %{mean: 85.75, median: 86.5, percentile_95: 91.6}
  ```
  """

  @type score :: float()
  @type grade :: :excellent | :good | :acceptable | :poor | :critical

  @type score_result :: %{
          score: score(),
          grade: grade(),
          detection_score: score(),
          recovery_score: score(),
          stability_score: score(),
          quality_score: score(),
          factors: map()
        }

  # Scoring thresholds (milliseconds)
  @excellent_mttd 100
  @good_mttd 500
  @acceptable_mttd 2000

  @excellent_mttr 500
  @good_mttr 2000
  @acceptable_mttr 5000

  # Error rate thresholds
  # 0.1%
  @excellent_error_rate 0.001
  # 1%
  @good_error_rate 0.01
  # 5%
  @acceptable_error_rate 0.05

  # Data corruption thresholds
  # 1%
  @excellent_corruption 0.01
  # 5%
  @good_corruption 0.05
  # 15%
  @acceptable_corruption 0.15

  @doc """
  Calculates ResilienceScore from chaos injection results.

  ## Required Fields

  - `:mttd_ms` - Mean Time To Detect (milliseconds)
  - `:mttr_ms` - Mean Time To Recover (milliseconds)
  - `:error_count` - Number of errors during chaos
  - `:total_requests` - Total requests processed
  - `:recovery_success` - Boolean indicating recovery success

  ## Optional Fields

  - `:data_corruption` - Percentage of data corrupted (0.0-1.0)
  - `:cascaded_failures` - Number of cascaded failures
  - `:manual_intervention` - Boolean if manual intervention required
  """
  @spec calculate(map()) :: {:ok, score_result()} | {:error, term()}
  def calculate(result) when is_map(result) do
    with :ok <- validate_result(result),
         detection_score <- calculate_detection_score(result),
         recovery_score <- calculate_recovery_score(result),
         stability_score <- calculate_stability_score(result),
         quality_score <- calculate_quality_score(result) do
      # Weighted average
      total_score =
        detection_score * 0.25 +
          recovery_score * 0.35 +
          stability_score * 0.25 +
          quality_score * 0.15

      score_result = %{
        score: Float.round(total_score, 2),
        grade: score_to_grade(total_score),
        detection_score: Float.round(detection_score, 2),
        recovery_score: Float.round(recovery_score, 2),
        stability_score: Float.round(stability_score, 2),
        quality_score: Float.round(quality_score, 2),
        factors: extract_factors(result),
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, score_result}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Aggregates multiple ResilienceScores into summary statistics.

  Returns mean, median, standard deviation, and percentiles.
  """
  @spec aggregate([score()]) :: map()
  def aggregate(scores) when is_list(scores) and length(scores) > 0 do
    sorted = Enum.sort(scores)
    count = length(scores)

    %{
      mean: calculate_mean(scores),
      median: calculate_median(sorted),
      std_dev: calculate_std_dev(scores),
      min: hd(sorted),
      max: List.last(sorted),
      percentile_50: percentile(sorted, 50),
      percentile_75: percentile(sorted, 75),
      percentile_95: percentile(sorted, 95),
      percentile_99: percentile(sorted, 99),
      count: count,
      grade_distribution: grade_distribution(scores)
    }
  end

  def aggregate([]), do: %{error: :no_scores}

  @doc """
  Calculates trend over time from a series of scores.

  Returns :improving, :stable, or :degrading based on linear regression.
  """
  @spec trend([{DateTime.t(), score()}]) :: :improving | :stable | :degrading
  def trend(timestamped_scores) when length(timestamped_scores) >= 3 do
    # Convert timestamps to numeric indices
    indexed_scores =
      Enum.with_index(timestamped_scores)
      |> Enum.map(fn {{_timestamp, score}, index} -> {index, score} end)

    # Simple linear regression
    slope = calculate_slope(indexed_scores)

    cond do
      slope > 1.0 -> :improving
      slope < -1.0 -> :degrading
      true -> :stable
    end
  end

  def trend(_), do: :insufficient_data

  @doc """
  Compares two ResilienceScores and returns delta analysis.
  """
  @spec compare(score_result(), score_result()) :: map()
  def compare(%{score: score1} = result1, %{score: score2} = result2) do
    %{
      score_delta: Float.round(score2 - score1, 2),
      score_delta_percent: Float.round((score2 - score1) / score1 * 100, 2),
      grade_change: {result1.grade, result2.grade},
      improved: score2 > score1,
      component_deltas: %{
        detection: result2.detection_score - result1.detection_score,
        recovery: result2.recovery_score - result1.recovery_score,
        stability: result2.stability_score - result1.stability_score,
        quality: result2.quality_score - result1.quality_score
      }
    }
  end

  # Private Functions

  defp validate_result(result) do
    required = [:mttd_ms, :mttr_ms, :error_count, :total_requests, :recovery_success]

    missing = Enum.filter(required, &(not Map.has_key?(result, &1)))

    if missing == [] do
      :ok
    else
      {:error, {:missing_fields, missing}}
    end
  end

  defp calculate_detection_score(%{mttd_ms: mttd}) do
    cond do
      mttd <= @excellent_mttd ->
        100.0

      mttd <= @good_mttd ->
        100.0 - (mttd - @excellent_mttd) / (@good_mttd - @excellent_mttd) * 15

      mttd <= @acceptable_mttd ->
        85.0 - (mttd - @good_mttd) / (@acceptable_mttd - @good_mttd) * 25

      true ->
        max(0.0, 60.0 - (mttd - @acceptable_mttd) / 5000 * 60)
    end
  end

  defp calculate_recovery_score(%{mttr_ms: mttr, recovery_success: true} = result) do
    base_score =
      cond do
        mttr <= @excellent_mttr ->
          100.0

        mttr <= @good_mttr ->
          100.0 - (mttr - @excellent_mttr) / (@good_mttr - @excellent_mttr) * 15

        mttr <= @acceptable_mttr ->
          85.0 - (mttr - @good_mttr) / (@acceptable_mttr - @good_mttr) * 25

        true ->
          max(0.0, 60.0 - (mttr - @acceptable_mttr) / 10000 * 60)
      end

    # Penalize manual intervention
    if Map.get(result, :manual_intervention, false) do
      base_score * 0.7
    else
      base_score
    end
  end

  defp calculate_recovery_score(%{recovery_success: false}) do
    0.0
  end

  defp calculate_stability_score(%{error_count: errors, total_requests: total}) do
    error_rate = errors / max(total, 1)

    cond do
      error_rate <= @excellent_error_rate ->
        100.0

      error_rate <= @good_error_rate ->
        100.0 -
          (error_rate - @excellent_error_rate) / (@good_error_rate - @excellent_error_rate) * 15

      error_rate <= @acceptable_error_rate ->
        85.0 - (error_rate - @good_error_rate) / (@acceptable_error_rate - @good_error_rate) * 25

      true ->
        max(0.0, 60.0 - (error_rate - @acceptable_error_rate) * 300)
    end
  end

  defp calculate_quality_score(result) do
    corruption = Map.get(result, :data_corruption, 0.0)
    cascaded = Map.get(result, :cascaded_failures, 0)

    corruption_score =
      cond do
        corruption <= @excellent_corruption ->
          100.0

        corruption <= @good_corruption ->
          100.0 -
            (corruption - @excellent_corruption) / (@good_corruption - @excellent_corruption) * 15

        corruption <= @acceptable_corruption ->
          85.0 -
            (corruption - @good_corruption) / (@acceptable_corruption - @good_corruption) * 25

        true ->
          max(0.0, 60.0 - (corruption - @acceptable_corruption) * 200)
      end

    # Penalize cascaded failures
    cascade_penalty = min(cascaded * 5, 30)
    max(0.0, corruption_score - cascade_penalty)
  end

  defp score_to_grade(score) when score >= 90, do: :excellent
  defp score_to_grade(score) when score >= 75, do: :good
  defp score_to_grade(score) when score >= 60, do: :acceptable
  defp score_to_grade(score) when score >= 40, do: :poor
  defp score_to_grade(_score), do: :critical

  defp extract_factors(result) do
    %{
      mttd_ms: result.mttd_ms,
      mttr_ms: result.mttr_ms,
      error_rate: result.error_count / max(result.total_requests, 1),
      recovery_success: result.recovery_success,
      data_corruption: Map.get(result, :data_corruption, 0.0),
      cascaded_failures: Map.get(result, :cascaded_failures, 0),
      manual_intervention: Map.get(result, :manual_intervention, false)
    }
  end

  defp calculate_mean(scores) do
    sum = Enum.sum(scores)
    count = length(scores)
    Float.round(sum / count, 2)
  end

  defp calculate_median(sorted_scores) do
    count = length(sorted_scores)
    mid = div(count, 2)

    if rem(count, 2) == 0 do
      Float.round((Enum.at(sorted_scores, mid - 1) + Enum.at(sorted_scores, mid)) / 2, 2)
    else
      Enum.at(sorted_scores, mid)
    end
  end

  defp calculate_std_dev(scores) do
    mean = calculate_mean(scores)

    variance =
      Enum.map(scores, fn score -> :math.pow(score - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(scores))

    Float.round(:math.sqrt(variance), 2)
  end

  defp percentile(sorted_scores, p) do
    count = length(sorted_scores)
    index = round(count * p / 100) - 1
    index = max(0, min(index, count - 1))
    Enum.at(sorted_scores, index)
  end

  defp grade_distribution(scores) do
    Enum.reduce(scores, %{excellent: 0, good: 0, acceptable: 0, poor: 0, critical: 0}, fn score,
                                                                                          acc ->
      grade = score_to_grade(score)
      Map.update!(acc, grade, &(&1 + 1))
    end)
  end

  defp calculate_slope(points) do
    n = length(points)
    sum_x = Enum.sum(Enum.map(points, fn {x, _y} -> x end))
    sum_y = Enum.sum(Enum.map(points, fn {_x, y} -> y end))
    sum_xy = Enum.sum(Enum.map(points, fn {x, y} -> x * y end))
    sum_x2 = Enum.sum(Enum.map(points, fn {x, _y} -> x * x end))

    (n * sum_xy - sum_x * sum_y) / (n * sum_x2 - sum_x * sum_x)
  end
end
