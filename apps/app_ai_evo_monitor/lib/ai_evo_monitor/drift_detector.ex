defmodule AppAiEvoMonitor.DriftDetector do
  @moduledoc """
  Concept drift detection for AI system evolution monitoring.

  Implements multiple drift detection algorithms to identify when an AI
  system's behavior changes over time. Supports sudden, gradual,
  incremental, and recurring drift patterns.

  ## Algorithms

  - **Page-Hinkley**: Cumulative sum test for change detection
  - **ADWIN**: Adaptive windowing with Hoeffding bound
  - **KSWIN**: Kolmogorov-Smirnov windowed test

  ## Drift Types

  - `:sudden` - Abrupt change in behavior
  - `:gradual` - Slow transition between concepts
  - `:incremental` - Small continuous changes
  - `:recurring` - Periodic returns to previous patterns

  ## Usage

      observations = [0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9]
      result = AppAiEvoMonitor.DriftDetector.detect(observations, method: :page_hinkley)
      # => %{detected: true, type: :sudden, magnitude: 0.8, ...}

  """

  @type observations :: [number()]
  @type drift_method :: :page_hinkley | :adwin | :kswin
  @type drift_type :: :sudden | :gradual | :incremental | :recurring | :none
  @type drift_result :: %{
          detected: boolean(),
          type: drift_type(),
          magnitude: float(),
          confidence: float(),
          window: {non_neg_integer(), non_neg_integer()} | nil
        }

  @default_ph_threshold 0.5
  @default_ph_delta 0.005
  @default_adwin_confidence 0.95
  @default_ks_window_size 10
  @min_observations 4

  @doc """
  Detects concept drift in a sequence of observations.

  Applies the specified drift detection method and returns a result
  indicating whether drift was detected, the type and magnitude of
  drift, and the detection window.

  ## Options

  - `:method` - Detection method (`:page_hinkley`, `:adwin`, `:kswin`). Default: `:page_hinkley`
  - `:threshold` - Detection threshold. Default depends on method.

  ## Examples

      observations = [0.1, 0.1, 0.1, 0.9, 0.9, 0.9]
      AppAiEvoMonitor.DriftDetector.detect(observations, method: :page_hinkley)
      #=> %{detected: true, type: :sudden, magnitude: 0.8, ...}

  """
  @spec detect(observations(), keyword()) :: drift_result()
  def detect(observations, opts \\ []) when is_list(observations) do
    if length(observations) < @min_observations do
      %{detected: false, type: :none, magnitude: 0.0, confidence: 0.0, window: nil}
    else
      method = Keyword.get(opts, :method, :page_hinkley)

      raw_result =
        case method do
          :page_hinkley -> page_hinkley(observations)
          :adwin -> adwin(observations)
          :kswin -> kswin(observations)
          _ -> page_hinkley(observations)
        end

      if raw_result.detected do
        drift_type = classify(observations)
        %{raw_result | type: drift_type}
      else
        raw_result
      end
    end
  end

  @doc """
  Page-Hinkley test for change detection.

  Monitors the cumulative sum of differences from the running mean.
  When the cumulative sum deviates beyond a threshold, drift is detected.

  ## Algorithm

  1. Compute running mean incrementally
  2. Accumulate differences: sum += (x_i - mean - delta)
  3. Track minimum cumulative sum
  4. If (cumsum - min_cumsum) > threshold, drift detected

  ## Examples

      AppAiEvoMonitor.DriftDetector.page_hinkley([0.1, 0.1, 0.1, 0.9, 0.9, 0.9])
      #=> %{detected: true, magnitude: 0.8, ...}

  """
  @spec page_hinkley(observations()) :: drift_result()
  def page_hinkley(observations)
      when is_list(observations) and length(observations) >= @min_observations do
    n = length(observations)

    {_mean, _cumsum, _min_cumsum, detected_at, max_deviation} =
      observations
      |> Enum.with_index(1)
      |> Enum.reduce({0.0, 0.0, 0.0, nil, 0.0}, fn {x, i},
                                                   {mean, cumsum, min_cumsum, detected_at,
                                                    max_dev} ->
        new_mean = mean + (x - mean) / i
        new_cumsum = cumsum + (x - new_mean - @default_ph_delta)
        new_min = min(min_cumsum, new_cumsum)
        deviation = new_cumsum - new_min

        new_detected_at =
          if detected_at == nil and deviation > @default_ph_threshold do
            i - 1
          else
            detected_at
          end

        {new_mean, new_cumsum, new_min, new_detected_at, max(max_dev, deviation)}
      end)

    detected = detected_at != nil

    magnitude_val =
      if detected do
        overall_mean = Enum.sum(observations) / n
        first_half = Enum.take(observations, div(n, 2))
        second_half = Enum.drop(observations, div(n, 2))

        mean_first =
          if length(first_half) > 0,
            do: Enum.sum(first_half) / length(first_half),
            else: overall_mean

        mean_second =
          if length(second_half) > 0,
            do: Enum.sum(second_half) / length(second_half),
            else: overall_mean

        abs(mean_second - mean_first)
      else
        0.0
      end

    confidence_val =
      if detected do
        min(max_deviation / (@default_ph_threshold * 2.0), 1.0)
      else
        max(max_deviation / @default_ph_threshold, 0.0)
      end

    window_val = if detected_at, do: {detected_at, n - 1}, else: nil

    %{
      detected: detected,
      type: :none,
      magnitude: Float.round(magnitude_val, 6),
      confidence: Float.round(confidence_val, 4),
      window: window_val
    }
  end

  def page_hinkley(_observations) do
    %{detected: false, type: :none, magnitude: 0.0, confidence: 0.0, window: nil}
  end

  @doc """
  ADWIN (Adaptive Windowing) drift detection.

  Maintains a variable-length window of recent observations and compares
  sub-windows using the Hoeffding bound. When the difference between
  sub-window means exceeds the statistical bound, drift is detected.

  ## Algorithm

  1. Maintain sliding window of observations
  2. For each possible cut point, split window into two sub-windows
  3. Compute means and Hoeffding bound for the cut
  4. If |mean1 - mean2| > epsilon (Hoeffding bound), drift detected

  ## Examples

      AppAiEvoMonitor.DriftDetector.adwin([0.1, 0.1, 0.1, 0.1, 0.8, 0.8, 0.8, 0.8])
      #=> %{detected: true, magnitude: 0.7, ...}

  """
  @spec adwin(observations()) :: drift_result()
  def adwin(observations)
      when is_list(observations) and length(observations) >= @min_observations do
    n = length(observations)

    # Try all possible cut points
    min_window = max(div(n, 5), 2)

    results =
      for cut <- min_window..(n - min_window) do
        window1 = Enum.take(observations, cut)
        window2 = Enum.drop(observations, cut)

        n1 = length(window1)
        n2 = length(window2)

        if n1 > 0 and n2 > 0 do
          mean1 = Enum.sum(window1) / n1
          mean2 = Enum.sum(window2) / n2
          diff = abs(mean1 - mean2)

          # Hoeffding bound: epsilon = sqrt(1/(2m) * ln(2/delta))
          # Using simplified version with delta derived from confidence
          delta = 1.0 - @default_adwin_confidence
          harmonic_mean = 2.0 * n1 * n2 / (n1 + n2)
          epsilon = :math.sqrt(:math.log(2.0 / delta) / (2.0 * harmonic_mean))

          {cut, diff, epsilon, diff > epsilon}
        else
          {cut, 0.0, 1.0, false}
        end
      end

    best_cut =
      results
      |> Enum.filter(fn {_cut, _diff, _eps, detected} -> detected end)
      |> Enum.max_by(fn {_cut, diff, eps, _detected} -> diff - eps end, fn -> nil end)

    case best_cut do
      {cut, diff, _eps, true} ->
        %{
          detected: true,
          type: :none,
          magnitude: Float.round(diff, 6),
          confidence: Float.round(min(diff * 2.0, 1.0), 4),
          window: {cut, n - 1}
        }

      _ ->
        max_diff =
          results
          |> Enum.map(fn {_cut, diff, _eps, _det} -> diff end)
          |> Enum.max(fn -> 0.0 end)

        %{
          detected: false,
          type: :none,
          magnitude: Float.round(max_diff, 6),
          confidence: Float.round(max(max_diff, 0.0) |> min(1.0), 4),
          window: nil
        }
    end
  end

  def adwin(_observations) do
    %{detected: false, type: :none, magnitude: 0.0, confidence: 0.0, window: nil}
  end

  @doc """
  KSWIN (Kolmogorov-Smirnov Windowed) drift detection.

  Compares the empirical distributions of a reference window and a
  recent window using the Kolmogorov-Smirnov test statistic.

  ## Algorithm

  1. Split observations into reference window and recent window
  2. Sort both windows
  3. Compute the KS statistic (maximum difference between ECDFs)
  4. If KS statistic exceeds critical value, drift detected

  ## Examples

      AppAiEvoMonitor.DriftDetector.kswin([0.1, 0.2, 0.15, 0.12, 0.8, 0.85, 0.9, 0.88])
      #=> %{detected: true, magnitude: 0.7, ...}

  """
  @spec kswin(observations()) :: drift_result()
  def kswin(observations)
      when is_list(observations) and length(observations) >= @min_observations do
    n = length(observations)
    window_size = min(@default_ks_window_size, div(n, 2))

    reference = Enum.take(observations, window_size)
    recent = Enum.take(Enum.drop(observations, n - window_size), window_size)

    ks_stat = compute_ks_statistic(reference, recent)

    # Critical value approximation: c(alpha) * sqrt((n1 + n2) / (n1 * n2))
    # For alpha = 0.05, c(alpha) ~= 1.36
    n1 = length(reference)
    n2 = length(recent)
    critical_value = 1.36 * :math.sqrt((n1 + n2) / max(n1 * n2, 1))

    detected = ks_stat > critical_value

    magnitude_val =
      if n1 > 0 and n2 > 0 do
        abs(Enum.sum(recent) / n2 - Enum.sum(reference) / n1)
      else
        0.0
      end

    confidence_val =
      if detected do
        min(ks_stat / max(critical_value, 0.001), 2.0) / 2.0
      else
        max(ks_stat / max(critical_value, 0.001), 0.0) |> min(1.0)
      end

    window_val = if detected, do: {n - window_size, n - 1}, else: nil

    %{
      detected: detected,
      type: :none,
      magnitude: Float.round(magnitude_val, 6),
      confidence: Float.round(confidence_val, 4),
      window: window_val
    }
  end

  def kswin(_observations) do
    %{detected: false, type: :none, magnitude: 0.0, confidence: 0.0, window: nil}
  end

  @doc """
  Computes the magnitude of drift between two halves of observations.

  ## Examples

      AppAiEvoMonitor.DriftDetector.magnitude([0.1, 0.1, 0.9, 0.9])
      #=> 0.8

  """
  @spec magnitude(observations()) :: float()
  def magnitude(observations) when is_list(observations) and length(observations) >= 2 do
    n = length(observations)
    first_half = Enum.take(observations, div(n, 2))
    second_half = Enum.drop(observations, div(n, 2))

    mean_first =
      if length(first_half) > 0, do: Enum.sum(first_half) / length(first_half), else: 0.0

    mean_second =
      if length(second_half) > 0, do: Enum.sum(second_half) / length(second_half), else: 0.0

    Float.round(abs(mean_second - mean_first), 6)
  end

  def magnitude(_), do: 0.0

  @doc """
  Classifies the type of drift detected in observations.

  Analyzes the pattern of change to determine whether drift is sudden,
  gradual, incremental, or recurring.

  ## Classification Rules

  - `:sudden` - Sharp change between consecutive windows (magnitude ratio > 3)
  - `:gradual` - Monotonic trend across windows
  - `:incremental` - Small consistent changes
  - `:recurring` - Oscillating pattern
  - `:none` - No significant drift detected

  ## Examples

      AppAiEvoMonitor.DriftDetector.classify([0.1, 0.1, 0.1, 0.9, 0.9, 0.9])
      #=> :sudden

  """
  @spec classify(observations()) :: drift_type()
  def classify(observations)
      when is_list(observations) and length(observations) >= @min_observations do
    n = length(observations)
    window_size = max(div(n, 4), 2)

    window_means =
      observations
      |> Enum.chunk_every(window_size, window_size, :discard)
      |> Enum.map(fn w -> Enum.sum(w) / length(w) end)

    if length(window_means) < 2 do
      :none
    else
      changes =
        window_means
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> b - a end)

      max_abs_change = Enum.max_by(changes, &abs/1, fn -> 0.0 end) |> abs()
      mean_abs_change = Enum.sum(Enum.map(changes, &abs/1)) / max(length(changes), 1)

      sign_changes =
        changes
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.count(fn [a, b] -> a * b < 0 end)

      cond do
        mean_abs_change < 0.02 ->
          :none

        sign_changes >= div(length(changes), 2) and length(changes) > 1 ->
          :recurring

        max_abs_change > mean_abs_change * 3.0 and max_abs_change > 0.1 ->
          :sudden

        Enum.all?(changes, fn c -> c > 0 end) or Enum.all?(changes, fn c -> c < 0 end) ->
          :gradual

        true ->
          :incremental
      end
    end
  end

  def classify(_), do: :none

  # Private helpers

  @spec compute_ks_statistic([number()], [number()]) :: float()
  defp compute_ks_statistic(sample1, sample2) do
    sorted1 = Enum.sort(sample1)
    sorted2 = Enum.sort(sample2)
    n1 = length(sorted1)
    n2 = length(sorted2)

    if n1 == 0 or n2 == 0 do
      0.0
    else
      # Merge and compute maximum ECDF difference
      all_values = Enum.uniq(Enum.sort(sorted1 ++ sorted2))

      Enum.reduce(all_values, 0.0, fn val, max_diff ->
        ecdf1 = Enum.count(sorted1, fn x -> x <= val end) / n1
        ecdf2 = Enum.count(sorted2, fn x -> x <= val end) / n2
        max(max_diff, abs(ecdf1 - ecdf2))
      end)
    end
  end
end
