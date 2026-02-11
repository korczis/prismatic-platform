defmodule AppAiEvoMonitor.BifurcationDetector do
  @moduledoc """
  Bifurcation point detection in AI system evolution time series.

  Detects critical transition points where AI system behavior changes
  qualitatively, including Hopf, saddle-node, pitchfork, and transcritical
  bifurcations. Each detector analyzes different aspects of the time series
  to identify specific types of behavioral transitions.

  ## Bifurcation Types

  - **Hopf**: Onset of oscillations - detected via rapid variance increase
  - **Saddle-node**: Sudden appearance/disappearance - detected via abrupt mean shift
  - **Pitchfork**: Symmetry breaking - detected via bimodal distribution emergence
  - **Transcritical**: Stability exchange - detected via trend reversal

  ## Usage

      series = [0.1, 0.12, 0.11, 0.13, 0.5, 0.8, 0.85, 0.9]
      result = AppAiEvoMonitor.BifurcationDetector.detect(series, :hopf)
      # => %{detected: true, type: :hopf, confidence: 0.87, point: 4, details: %{...}}

  """

  @type time_series :: [number()]
  @type detector_type :: :hopf | :saddle_node | :pitchfork | :transcritical
  @type bifurcation_result :: %{
          detected: boolean(),
          type: detector_type() | :none,
          confidence: float(),
          point: non_neg_integer() | nil,
          details: map()
        }

  @default_variance_threshold 2.0
  @default_mean_shift_threshold 0.3
  @default_bimodality_threshold 0.55
  @default_slope_threshold 0.05
  @min_series_length 4

  @doc """
  Detects bifurcation in a time series using the specified detector type.

  Returns a bifurcation result map with detection status, type, confidence,
  the index of the bifurcation point if detected, and supporting details.

  ## Parameters

  - `series` - List of numeric values representing the time series
  - `detector` - Type of bifurcation to detect (`:hopf`, `:saddle_node`, `:pitchfork`, `:transcritical`)

  ## Examples

      series = [0.1, 0.12, 0.11, 0.5, 0.8, 0.9]
      AppAiEvoMonitor.BifurcationDetector.detect(series, :hopf)
      #=> %{detected: true, type: :hopf, ...}

  """
  @spec detect(time_series(), detector_type()) :: bifurcation_result()
  def detect(series, detector) when is_list(series) and length(series) >= @min_series_length do
    case detector do
      :hopf -> hopf(series)
      :saddle_node -> saddle_node(series)
      :pitchfork -> pitchfork(series)
      :transcritical -> transcritical(series)
    end
  end

  def detect(series, _detector) when is_list(series) do
    %{
      detected: false,
      type: :none,
      confidence: 0.0,
      point: nil,
      details: %{reason: :insufficient_data}
    }
  end

  def detect(_series, _detector) do
    %{
      detected: false,
      type: :none,
      confidence: 0.0,
      point: nil,
      details: %{reason: :invalid_input}
    }
  end

  @doc """
  Hopf bifurcation detection - identifies onset of oscillations.

  Splits the series in half and compares the variance of the first half
  to the second half. A significant increase in variance indicates the
  onset of oscillatory behavior (Hopf bifurcation).

  ## Algorithm

  1. Split series into first and second halves
  2. Compute variance of each half
  3. Calculate variance ratio (second / first)
  4. If ratio exceeds threshold, bifurcation detected
  5. Point identified via rolling variance exceeding threshold

  ## Examples

      # Stable then oscillating
      AppAiEvoMonitor.BifurcationDetector.hopf([0.1, 0.1, 0.1, 0.5, 0.8, 0.2, 0.9, 0.1])
      #=> %{detected: true, type: :hopf, ...}

  """
  @spec hopf(time_series()) :: bifurcation_result()
  def hopf(series) when is_list(series) and length(series) >= @min_series_length do
    mid = div(length(series), 2)
    {first_half, second_half} = Enum.split(series, mid)

    var_first = compute_variance(first_half)
    var_second = compute_variance(second_half)

    # Avoid division by zero
    variance_ratio =
      if var_first > 1.0e-10 do
        var_second / var_first
      else
        if var_second > 1.0e-10, do: 100.0, else: 1.0
      end

    detected = variance_ratio > @default_variance_threshold

    point =
      if detected do
        find_variance_change_point(series, @default_variance_threshold)
      else
        nil
      end

    confidence =
      if detected do
        min(variance_ratio / (@default_variance_threshold * 2.0), 1.0) |> Float.round(4)
      else
        max(1.0 - 1.0 / max(variance_ratio, 0.01), 0.0) |> Float.round(4)
      end

    %{
      detected: detected,
      type: if(detected, do: :hopf, else: :none),
      confidence: confidence,
      point: point,
      details: %{
        variance_first_half: Float.round(var_first, 6),
        variance_second_half: Float.round(var_second, 6),
        variance_ratio: Float.round(variance_ratio, 4),
        threshold: @default_variance_threshold
      }
    }
  end

  def hopf(_series) do
    %{
      detected: false,
      type: :none,
      confidence: 0.0,
      point: nil,
      details: %{reason: :insufficient_data}
    }
  end

  @doc """
  Saddle-node bifurcation detection - identifies sudden appearance/disappearance.

  Detects abrupt shifts in the mean of the time series using a rolling
  window approach. A large change between consecutive window means
  indicates a saddle-node bifurcation.

  ## Algorithm

  1. Compute rolling means with overlapping windows
  2. Calculate absolute differences between consecutive means
  3. If max difference exceeds threshold, bifurcation detected
  4. Point is the index of the maximum change

  ## Examples

      # Sudden jump in values
      AppAiEvoMonitor.BifurcationDetector.saddle_node([0.1, 0.1, 0.1, 0.1, 0.9, 0.9, 0.9, 0.9])
      #=> %{detected: true, type: :saddle_node, ...}

  """
  @spec saddle_node(time_series()) :: bifurcation_result()
  def saddle_node(series) when is_list(series) and length(series) >= @min_series_length do
    window_size = max(div(length(series), 4), 2)
    rolling_means = compute_rolling_means(series, window_size)

    if length(rolling_means) < 2 do
      %{
        detected: false,
        type: :none,
        confidence: 0.0,
        point: nil,
        details: %{reason: :window_too_large}
      }
    else
      changes =
        rolling_means
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> abs(b - a) end)

      max_change = Enum.max(changes, fn -> 0.0 end)
      detected = max_change > @default_mean_shift_threshold

      point =
        if detected do
          change_index = Enum.find_index(changes, fn c -> c == max_change end)
          if change_index, do: change_index + window_size, else: nil
        else
          nil
        end

      confidence =
        if detected do
          min(max_change / (@default_mean_shift_threshold * 2.0), 1.0) |> Float.round(4)
        else
          max(max_change / @default_mean_shift_threshold, 0.0) |> Float.round(4)
        end

      %{
        detected: detected,
        type: if(detected, do: :saddle_node, else: :none),
        confidence: confidence,
        point: point,
        details: %{
          max_mean_change: Float.round(max_change, 6),
          threshold: @default_mean_shift_threshold,
          window_size: window_size
        }
      }
    end
  end

  def saddle_node(_series) do
    %{
      detected: false,
      type: :none,
      confidence: 0.0,
      point: nil,
      details: %{reason: :insufficient_data}
    }
  end

  @doc """
  Pitchfork bifurcation detection - identifies symmetry breaking.

  Detects when a distribution becomes bimodal, indicating that the system
  has split into two distinct behavioral modes (symmetry breaking).

  ## Algorithm

  1. Compute the coefficient of bimodality using skewness and kurtosis
  2. Check if values cluster into two distinct groups above/below median
  3. If bimodality coefficient exceeds threshold, bifurcation detected
  4. Point is estimated at the transition between unimodal and bimodal regions

  ## Examples

      # Values split into two groups
      AppAiEvoMonitor.BifurcationDetector.pitchfork([0.5, 0.5, 0.5, 0.1, 0.9, 0.1, 0.9, 0.1])
      #=> %{detected: true, type: :pitchfork, ...}

  """
  @spec pitchfork(time_series()) :: bifurcation_result()
  def pitchfork(series) when is_list(series) and length(series) >= @min_series_length do
    n = length(series)
    mean = Enum.sum(series) / n
    median = compute_median(series)

    # Compute skewness and kurtosis
    diffs = Enum.map(series, fn x -> x - mean end)
    variance = Enum.sum(Enum.map(diffs, fn d -> d * d end)) / n
    std_dev = :math.sqrt(max(variance, 1.0e-10))

    normalized = Enum.map(diffs, fn d -> d / std_dev end)
    skewness = Enum.sum(Enum.map(normalized, fn x -> x * x * x end)) / n
    kurtosis = Enum.sum(Enum.map(normalized, fn x -> x * x * x * x end)) / n

    # Coefficient of bimodality: (skewness^2 + 1) / kurtosis
    # Values > 5/9 suggest bimodality
    bimodality_coeff =
      if kurtosis > 1.0e-10 do
        (skewness * skewness + 1.0) / kurtosis
      else
        0.0
      end

    # Check for clustering around two modes
    above_median = Enum.filter(series, fn x -> x > median end)
    below_median = Enum.filter(series, fn x -> x <= median end)

    gap =
      if length(above_median) > 0 and length(below_median) > 0 do
        mean_above = Enum.sum(above_median) / length(above_median)
        mean_below = Enum.sum(below_median) / length(below_median)
        abs(mean_above - mean_below)
      else
        0.0
      end

    detected = bimodality_coeff > @default_bimodality_threshold or gap > 0.3

    point =
      if detected do
        find_bimodality_onset(series)
      else
        nil
      end

    confidence =
      if detected do
        raw = max(bimodality_coeff / 1.0, gap / 0.5)
        min(raw, 1.0) |> Float.round(4)
      else
        max(bimodality_coeff, 0.0) |> Float.round(4)
      end

    %{
      detected: detected,
      type: if(detected, do: :pitchfork, else: :none),
      confidence: confidence,
      point: point,
      details: %{
        bimodality_coefficient: Float.round(bimodality_coeff, 6),
        gap: Float.round(gap, 6),
        skewness: Float.round(skewness, 6),
        kurtosis: Float.round(kurtosis, 6),
        threshold: @default_bimodality_threshold
      }
    }
  end

  def pitchfork(_series) do
    %{
      detected: false,
      type: :none,
      confidence: 0.0,
      point: nil,
      details: %{reason: :insufficient_data}
    }
  end

  @doc """
  Transcritical bifurcation detection - identifies stability exchange.

  Detects trend reversals in the time series, indicating that a previously
  stable state has become unstable and vice versa.

  ## Algorithm

  1. Compute rolling slopes using linear regression on windows
  2. Detect sign changes in the slope (positive to negative or vice versa)
  3. If the magnitude of the sign change exceeds threshold, bifurcation detected
  4. Point is the index where the most significant reversal occurs

  ## Examples

      # Increasing then decreasing
      AppAiEvoMonitor.BifurcationDetector.transcritical([0.1, 0.2, 0.3, 0.4, 0.3, 0.2, 0.1, 0.0])
      #=> %{detected: true, type: :transcritical, ...}

  """
  @spec transcritical(time_series()) :: bifurcation_result()
  def transcritical(series) when is_list(series) and length(series) >= @min_series_length do
    window_size = max(div(length(series), 4), 2)
    slopes = compute_rolling_slopes(series, window_size)

    if length(slopes) < 2 do
      %{
        detected: false,
        type: :none,
        confidence: 0.0,
        point: nil,
        details: %{reason: :window_too_large}
      }
    else
      # Find sign changes: look for transitions where slope changes sign significantly
      # Check pairs with gap of 1 to detect gradual transitions through zero
      sign_changes =
        for gap <- [1, 2, 3],
            gap < length(slopes),
            {a, idx_a} <- Enum.with_index(slopes),
            idx_b = idx_a + gap,
            idx_b < length(slopes),
            b = Enum.at(slopes, idx_b),
            (a > @default_slope_threshold and b < -@default_slope_threshold) or
              (a < -@default_slope_threshold and b > @default_slope_threshold) do
          {[a, b], idx_a}
        end

      # Deduplicate by keeping the strongest reversal per region
      unique_changes =
        sign_changes
        |> Enum.uniq_by(fn {_pair, idx} -> div(idx, max(window_size, 1)) end)

      detected = length(unique_changes) > 0

      {point, max_reversal} =
        if detected do
          {[a, b], idx} =
            Enum.max_by(unique_changes, fn {[a, b], _idx} -> abs(b - a) end)

          {idx + window_size, abs(b - a)}
        else
          {nil, 0.0}
        end

      confidence =
        if detected do
          min(max_reversal / (@default_slope_threshold * 4.0), 1.0) |> Float.round(4)
        else
          max_slope_change =
            slopes
            |> Enum.chunk_every(2, 1, :discard)
            |> Enum.map(fn [a, b] -> abs(b - a) end)
            |> Enum.max(fn -> 0.0 end)

          max(max_slope_change / (@default_slope_threshold * 4.0), 0.0) |> Float.round(4)
        end

      %{
        detected: detected,
        type: if(detected, do: :transcritical, else: :none),
        confidence: confidence,
        point: point,
        details: %{
          sign_changes_count: length(unique_changes),
          slopes: Enum.map(slopes, &Float.round(&1, 6)),
          threshold: @default_slope_threshold,
          window_size: window_size
        }
      }
    end
  end

  def transcritical(_series) do
    %{
      detected: false,
      type: :none,
      confidence: 0.0,
      point: nil,
      details: %{reason: :insufficient_data}
    }
  end

  @doc """
  Analyzes variance trends in a time series.

  Computes rolling variance to identify periods of increasing or
  decreasing volatility.

  ## Examples

      AppAiEvoMonitor.BifurcationDetector.analyze_variance([0.1, 0.1, 0.5, 0.8, 0.2])
      #=> %{trend: :increasing, values: [...], mean_variance: 0.05}

  """
  @spec analyze_variance(time_series()) :: map()
  def analyze_variance(series) when is_list(series) and length(series) >= @min_series_length do
    window_size = max(div(length(series), 3), 2)
    variances = compute_rolling_variances(series, window_size)

    mean_var =
      if length(variances) > 0 do
        Enum.sum(variances) / length(variances)
      else
        0.0
      end

    trend =
      cond do
        length(variances) < 2 -> :stable
        List.last(variances) > hd(variances) * 1.5 -> :increasing
        List.last(variances) < hd(variances) * 0.5 -> :decreasing
        true -> :stable
      end

    %{
      trend: trend,
      values: Enum.map(variances, &Float.round(&1, 6)),
      mean_variance: Float.round(mean_var, 6),
      window_size: window_size
    }
  end

  def analyze_variance(_series) do
    %{trend: :unknown, values: [], mean_variance: 0.0, window_size: 0}
  end

  @doc """
  Analyzes mean shifts in a time series.

  Computes rolling means and identifies significant shifts between
  consecutive windows.

  ## Examples

      AppAiEvoMonitor.BifurcationDetector.analyze_mean_shift([0.1, 0.1, 0.1, 0.9, 0.9, 0.9])
      #=> %{shifts: [%{index: 3, magnitude: 0.8}], max_shift: 0.8}

  """
  @spec analyze_mean_shift(time_series()) :: map()
  def analyze_mean_shift(series) when is_list(series) and length(series) >= @min_series_length do
    window_size = max(div(length(series), 4), 2)
    rolling_means = compute_rolling_means(series, window_size)

    shifts =
      rolling_means
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.with_index()
      |> Enum.filter(fn {[a, b], _idx} -> abs(b - a) > 0.05 end)
      |> Enum.map(fn {[a, b], idx} ->
        %{
          index: idx + window_size,
          magnitude: Float.round(abs(b - a), 6),
          from: Float.round(a, 6),
          to: Float.round(b, 6)
        }
      end)

    max_shift =
      if length(shifts) > 0 do
        Enum.max_by(shifts, & &1.magnitude).magnitude
      else
        0.0
      end

    %{
      shifts: shifts,
      max_shift: Float.round(max_shift, 6),
      window_size: window_size,
      rolling_means: Enum.map(rolling_means, &Float.round(&1, 6))
    }
  end

  def analyze_mean_shift(_series) do
    %{shifts: [], max_shift: 0.0, window_size: 0, rolling_means: []}
  end

  # Private helpers

  @spec compute_variance([number()]) :: float()
  defp compute_variance(values) when length(values) > 0 do
    n = length(values)
    mean = Enum.sum(values) / n
    Enum.sum(Enum.map(values, fn x -> (x - mean) * (x - mean) end)) / n
  end

  defp compute_variance(_), do: 0.0

  @spec compute_median([number()]) :: float()
  defp compute_median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
    else
      Enum.at(sorted, mid) / 1.0
    end
  end

  @spec compute_rolling_means([number()], pos_integer()) :: [float()]
  defp compute_rolling_means(series, window_size) do
    series
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(fn window -> Enum.sum(window) / length(window) end)
  end

  @spec compute_rolling_variances([number()], pos_integer()) :: [float()]
  defp compute_rolling_variances(series, window_size) do
    series
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(&compute_variance/1)
  end

  @spec compute_rolling_slopes([number()], pos_integer()) :: [float()]
  defp compute_rolling_slopes(series, window_size) do
    series
    |> Enum.chunk_every(window_size, 1, :discard)
    |> Enum.map(&compute_slope/1)
  end

  @spec compute_slope([number()]) :: float()
  defp compute_slope(window) do
    n = length(window)
    xs = Enum.to_list(0..(n - 1))
    mean_x = Enum.sum(xs) / n
    mean_y = Enum.sum(window) / n

    numerator =
      Enum.zip(xs, window)
      |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
      |> Enum.sum()

    denominator = Enum.sum(Enum.map(xs, fn x -> (x - mean_x) * (x - mean_x) end))

    if denominator > 1.0e-10 do
      numerator / denominator
    else
      0.0
    end
  end

  @spec find_variance_change_point([number()], float()) :: non_neg_integer() | nil
  defp find_variance_change_point(series, threshold) do
    window_size = max(div(length(series), 4), 2)
    variances = compute_rolling_variances(series, window_size)

    if length(variances) < 2 do
      nil
    else
      baseline_var = hd(variances)

      idx =
        Enum.find_index(variances, fn v ->
          baseline_var > 1.0e-10 and v / baseline_var > threshold
        end)

      if idx, do: idx + window_size - 1, else: div(length(series), 2)
    end
  end

  @spec find_bimodality_onset([number()]) :: non_neg_integer() | nil
  defp find_bimodality_onset(series) do
    # Find the point where the series transitions from unimodal to bimodal
    n = length(series)
    window_size = max(div(n, 3), 3)

    result =
      series
      |> Enum.chunk_every(window_size, 1, :discard)
      |> Enum.with_index()
      |> Enum.find(fn {window, _idx} ->
        median = compute_median(window)
        above = Enum.filter(window, fn x -> x > median + 0.1 end)
        below = Enum.filter(window, fn x -> x < median - 0.1 end)
        length(above) > 0 and length(below) > 0
      end)

    case result do
      {_window, idx} -> idx
      nil -> div(n, 2)
    end
  end
end
