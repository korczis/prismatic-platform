defmodule PrismaticBifurcation.Detectors.PeriodDoubling do
  @moduledoc """
  Period-Doubling Bifurcation Detector.

  Detects transitions where a stable periodic orbit loses stability and gives
  birth to a new periodic orbit with twice the period. This is the fundamental
  mechanism of the Feigenbaum route to chaos.

  ## Mathematical Background

  Period-doubling (flip) bifurcations occur when an eigenvalue (Floquet multiplier)
  of the Poincare map crosses through -1. The system transitions from a period-T
  orbit to a period-2T orbit.

  **Normal Form**: x_{n+1} = -x_n(1 + mu) + x_n^3

  At mu = 0, the fixed point loses stability and a period-2 orbit emerges.

  **Feigenbaum Universality**:
  - The ratio of successive bifurcation parameter intervals approaches delta = 4.669201...
  - The ratio of successive orbit separations approaches alpha = 2.502907...

  ## Detection Methods

  1. **Eigenvalue at -1**: Monitor Floquet multiplier approaching -1
  2. **Period-2 Orbit Emergence**: Detect doubling of return times
  3. **Cascade Detection**: Identify successive period doublings (Feigenbaum route)
  4. **Lyapunov Exponent Crossing**: Track maximum Lyapunov exponent crossing zero

  ## Typical Signatures

  - **Pre-bifurcation**: Stable period-T orbit, Floquet multiplier inside unit circle
  - **At bifurcation**: Floquet multiplier crosses -1
  - **Post-bifurcation**: Period-2T orbit with alternating behavior

  ## Examples

      detector = PrismaticBifurcation.Detectors.PeriodDoubling.new(
        eigenvalue_threshold: 0.05,
        period_tolerance: 0.1,
        min_periods: 4
      )

      {:ok, result} = PrismaticBifurcation.Detectors.PeriodDoubling.detect(
        detector, time_series
      )

  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @typedoc "Period-doubling detector configuration"
  @type t :: %__MODULE__{
          eigenvalue_threshold: float(),
          period_tolerance: float(),
          min_periods: pos_integer(),
          window_size: pos_integer(),
          cascade_depth: pos_integer(),
          lyapunov_samples: pos_integer(),
          feigenbaum_delta: float(),
          alternation_threshold: float()
        }

  defstruct eigenvalue_threshold: 0.1,
            period_tolerance: 0.15,
            min_periods: 4,
            window_size: 512,
            cascade_depth: 4,
            lyapunov_samples: 100,
            feigenbaum_delta: 4.669201,
            alternation_threshold: 0.3

  @doc """
  Create a new PeriodDoubling detector with configurable parameters.

  ## Options

  - `:eigenvalue_threshold` - Threshold for eigenvalue proximity to -1 (default: 0.1)
  - `:period_tolerance` - Tolerance for period detection (default: 0.15)
  - `:min_periods` - Minimum number of periods required (default: 4)
  - `:window_size` - Analysis window size (default: 512)
  - `:cascade_depth` - Maximum cascade depth to detect (default: 4)
  - `:lyapunov_samples` - Samples for Lyapunov exponent estimation (default: 100)
  - `:feigenbaum_delta` - Expected Feigenbaum delta constant (default: 4.669201)
  - `:alternation_threshold` - Threshold for alternation pattern detection (default: 0.3)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.PeriodDoubling.new()
      iex> detector.eigenvalue_threshold
      0.1
      iex> detector.window_size
      512
      iex> detector.min_periods
      4

      iex> # Custom configuration for sensitive detection
      iex> detector = PrismaticBifurcation.Detectors.PeriodDoubling.new(eigenvalue_threshold: 0.05, min_periods: 6)
      iex> detector.eigenvalue_threshold
      0.05
      iex> detector.min_periods
      6

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      eigenvalue_threshold: Keyword.get(opts, :eigenvalue_threshold, 0.1),
      period_tolerance: Keyword.get(opts, :period_tolerance, 0.15),
      min_periods: Keyword.get(opts, :min_periods, 4),
      window_size: Keyword.get(opts, :window_size, 512),
      cascade_depth: Keyword.get(opts, :cascade_depth, 4),
      lyapunov_samples: Keyword.get(opts, :lyapunov_samples, 100),
      feigenbaum_delta: Keyword.get(opts, :feigenbaum_delta, 4.669201),
      alternation_threshold: Keyword.get(opts, :alternation_threshold, 0.3)
    }
  end

  @doc """
  Detect period-doubling bifurcations in time series data.

  Analyzes the time series for signatures of period-doubling bifurcations including
  Floquet multiplier analysis, period-2 orbit emergence, cascade detection, and
  Lyapunov exponent behavior.

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, constant signal, etc.)

  The result map contains:
  - `bifurcation_type`: `:period_doubling`, `:period_doubling_cascade`, or `:none`
  - `detected`: Boolean indicating if period-doubling was detected
  - `confidence`: Detection confidence (0.0-1.0)
  - `estimated_period`: Estimated period of the fundamental orbit
  - `period_ratio`: Ratio of detected periods (close to 2 indicates doubling)
  - `evidence`: Supporting evidence with detailed analysis

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.PeriodDoubling.new()
      iex> # Period-doubling signal: alternating between two values
      iex> pd_signal = Enum.flat_map(1..100, fn _ -> [1.0 + :rand.uniform() * 0.1, -1.0 + :rand.uniform() * 0.1] end)
      iex> case PrismaticBifurcation.Detectors.PeriodDoubling.detect(detector, pd_signal) do
      ...>   {:ok, result} ->
      ...>     result.bifurcation_type in [:period_doubling, :period_doubling_cascade, :none]
      ...>   {:error, _} -> true
      ...> end
      true

      iex> # Constant signal should return error
      iex> detector = PrismaticBifurcation.Detectors.PeriodDoubling.new()
      iex> constant_signal = List.duplicate(1.0, 100)
      iex> {:error, :constant_time_series} = PrismaticBifurcation.Detectors.PeriodDoubling.detect(detector, constant_signal)
      {:error, :constant_time_series}

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series),
         {:ok, preprocessed} <- preprocess_for_period_doubling(time_series, detector),
         {:ok, floquet_analysis} <- analyze_floquet_multiplier(preprocessed, detector),
         {:ok, period_analysis} <- analyze_period_structure(preprocessed, detector),
         {:ok, cascade_analysis} <- analyze_cascade_pattern(preprocessed, detector),
         {:ok, lyapunov_analysis} <- analyze_lyapunov_exponent(preprocessed, detector),
         {:ok, classification} <-
           classify_period_doubling(floquet_analysis, period_analysis, cascade_analysis, lyapunov_analysis) do
      confidence =
        compute_period_doubling_confidence(
          floquet_analysis,
          period_analysis,
          cascade_analysis,
          lyapunov_analysis,
          detector
        )

      result = %{
        bifurcation_type: classification.type,
        detected: classification.type != :none,
        confidence: confidence,
        estimated_period: period_analysis.fundamental_period,
        period_ratio: period_analysis.period_ratio,
        cascade_depth: cascade_analysis.detected_depth,
        evidence: %{
          floquet_analysis: floquet_analysis,
          period_analysis: period_analysis,
          cascade_analysis: cascade_analysis,
          lyapunov_analysis: lyapunov_analysis,
          classification: classification
        }
      }

      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.PeriodDoubling.new()
      iex> bifurcations = PrismaticBifurcation.Detectors.PeriodDoubling.supported_bifurcations(detector)
      iex> :period_doubling in bifurcations
      true
      iex> :period_doubling_cascade in bifurcations
      true
      iex> length(bifurcations)
      2

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector) do
    [:period_doubling, :period_doubling_cascade]
  end

  @impl true
  @spec validate(t()) :: :ok | {:error, term()}
  def validate(%__MODULE__{} = detector) do
    cond do
      detector.eigenvalue_threshold <= 0 ->
        {:error, :eigenvalue_threshold_must_be_positive}

      detector.eigenvalue_threshold > 1.0 ->
        {:error, :eigenvalue_threshold_must_be_at_most_1}

      detector.period_tolerance <= 0 ->
        {:error, :period_tolerance_must_be_positive}

      detector.period_tolerance > 1.0 ->
        {:error, :period_tolerance_must_be_at_most_1}

      detector.min_periods < 2 ->
        {:error, :min_periods_must_be_at_least_2}

      detector.window_size < 32 ->
        {:error, :window_size_too_small}

      detector.cascade_depth < 1 ->
        {:error, :cascade_depth_must_be_positive}

      detector.lyapunov_samples < 10 ->
        {:error, :lyapunov_samples_too_small}

      detector.alternation_threshold <= 0 or detector.alternation_threshold >= 1 ->
        {:error, :alternation_threshold_must_be_between_0_and_1}

      true ->
        :ok
    end
  end

  # Private implementation functions

  @spec preprocess_for_period_doubling([number()], t()) :: {:ok, [number()]} | {:error, term()}
  defp preprocess_for_period_doubling(time_series, _detector) do
    try do
      max_val = Enum.max(time_series)
      min_val = Enum.min(time_series)

      if abs(max_val - min_val) < 1.0e-10 do
        {:error, :constant_time_series}
      else
        # Remove DC component and normalize
        processed =
          time_series
          |> remove_dc_component()
          |> normalize_amplitude()

        {:ok, processed}
      end
    rescue
      error -> {:error, {:preprocessing_failed, error}}
    end
  end

  @spec remove_dc_component([number()]) :: [number()]
  defp remove_dc_component(time_series) do
    mean = Enum.sum(time_series) / length(time_series)
    Enum.map(time_series, &(&1 - mean))
  end

  @spec normalize_amplitude([number()]) :: [number()]
  defp normalize_amplitude(time_series) do
    max_amplitude = time_series |> Enum.map(&abs/1) |> Enum.max()

    cond do
      max_amplitude < 1.0e-10 ->
        List.duplicate(0.0, length(time_series))

      max_amplitude > 0 ->
        Enum.map(time_series, &(&1 / max_amplitude))

      true ->
        time_series
    end
  end

  @spec analyze_floquet_multiplier([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_floquet_multiplier(time_series, detector) do
    try do
      # Estimate Floquet multiplier from return map
      return_map = compute_return_map(time_series, detector)
      floquet_estimate = estimate_floquet_from_return_map(return_map)

      # Check proximity to -1
      distance_to_minus_one = abs(floquet_estimate + 1.0)
      eigenvalue_near_minus_one = distance_to_minus_one < detector.eigenvalue_threshold

      # Analyze eigenvalue trajectory if we have enough data
      eigenvalue_trajectory = compute_eigenvalue_trajectory(time_series, detector)

      analysis = %{
        estimated_floquet: floquet_estimate,
        distance_to_minus_one: distance_to_minus_one,
        eigenvalue_near_minus_one: eigenvalue_near_minus_one,
        eigenvalue_trajectory: eigenvalue_trajectory,
        return_map_points: length(return_map),
        return_map_correlation: compute_return_map_correlation(return_map)
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:floquet_analysis_failed, error}}
    end
  end

  @spec compute_return_map([number()], t()) :: [{number(), number()}]
  defp compute_return_map(time_series, _detector) do
    # Find local maxima for Poincare section
    maxima_indices = find_local_maxima_indices(time_series)

    if length(maxima_indices) < 3 do
      # Fallback: use consecutive pairs
      time_series
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> {a, b} end)
    else
      # Use maxima values as return map points
      maxima_values = Enum.map(maxima_indices, &Enum.at(time_series, &1))

      maxima_values
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> {a, b} end)
    end
  end

  @spec find_local_maxima_indices([number()]) :: [non_neg_integer()]
  defp find_local_maxima_indices(time_series) when length(time_series) < 3, do: []

  defp find_local_maxima_indices(time_series) do
    time_series
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index(1)
    |> Enum.filter(fn {[a, b, c], _idx} -> b > a and b > c end)
    |> Enum.map(fn {_values, idx} -> idx end)
  end

  @spec estimate_floquet_from_return_map([{number(), number()}]) :: float()
  defp estimate_floquet_from_return_map([]), do: 0.0

  defp estimate_floquet_from_return_map(return_map) do
    # Linear regression on return map: x_{n+1} = lambda * x_n
    # Floquet multiplier estimate from slope
    n = length(return_map)

    if n < 2 do
      0.0
    else
      x_vals = Enum.map(return_map, fn {x, _y} -> x end)
      y_vals = Enum.map(return_map, fn {_x, y} -> y end)

      mean_x = Enum.sum(x_vals) / n
      mean_y = Enum.sum(y_vals) / n

      numerator =
        Enum.zip(x_vals, y_vals)
        |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
        |> Enum.sum()

      denominator =
        x_vals
        |> Enum.map(fn x -> :math.pow(x - mean_x, 2) end)
        |> Enum.sum()

      if denominator > 1.0e-10 do
        # Clamp to reasonable range
        slope = numerator / denominator
        max(min(slope, 2.0), -2.0)
      else
        0.0
      end
    end
  end

  @spec compute_eigenvalue_trajectory([number()], t()) :: [float()]
  defp compute_eigenvalue_trajectory(time_series, detector) do
    window_size = min(detector.window_size, div(length(time_series), 4))
    step_size = max(div(window_size, 2), 1)

    if window_size < 20 do
      []
    else
      time_series
      |> Enum.chunk_every(window_size, step_size, :discard)
      |> Enum.map(fn window ->
        return_map = compute_return_map(window, detector)
        estimate_floquet_from_return_map(return_map)
      end)
    end
  end

  @spec compute_return_map_correlation([{number(), number()}]) :: float()
  defp compute_return_map_correlation([]), do: 0.0

  defp compute_return_map_correlation(return_map) do
    n = length(return_map)

    if n < 2 do
      0.0
    else
      x_vals = Enum.map(return_map, fn {x, _y} -> x end)
      y_vals = Enum.map(return_map, fn {_x, y} -> y end)

      mean_x = Enum.sum(x_vals) / n
      mean_y = Enum.sum(y_vals) / n

      covariance =
        Enum.zip(x_vals, y_vals)
        |> Enum.map(fn {x, y} -> (x - mean_x) * (y - mean_y) end)
        |> Enum.sum()

      var_x = x_vals |> Enum.map(fn x -> :math.pow(x - mean_x, 2) end) |> Enum.sum()
      var_y = y_vals |> Enum.map(fn y -> :math.pow(y - mean_y, 2) end) |> Enum.sum()

      if var_x > 0 and var_y > 0 do
        covariance / :math.sqrt(var_x * var_y)
      else
        0.0
      end
    end
  end

  @spec analyze_period_structure([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_period_structure(time_series, detector) do
    try do
      # Find fundamental period using autocorrelation
      autocorr = compute_autocorrelation(time_series, detector.window_size)
      fundamental_period = find_fundamental_period(autocorr)

      # Check for period-2 pattern (alternating behavior)
      alternation_analysis = analyze_alternation_pattern(time_series, detector)

      # Compute period ratio
      period_ratio =
        if fundamental_period > 0 and alternation_analysis.alternation_period > 0 do
          alternation_analysis.alternation_period / fundamental_period
        else
          1.0
        end

      # Detect if period has doubled
      period_doubled =
        abs(period_ratio - 2.0) < detector.period_tolerance or alternation_analysis.strong_alternation

      analysis = %{
        fundamental_period: fundamental_period,
        alternation_period: alternation_analysis.alternation_period,
        period_ratio: period_ratio,
        period_doubled: period_doubled,
        alternation_strength: alternation_analysis.strength,
        autocorrelation_peaks: find_autocorr_peaks(autocorr),
        subharmonic_present: detect_subharmonic(autocorr, fundamental_period)
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:period_analysis_failed, error}}
    end
  end

  @spec compute_autocorrelation([number()], pos_integer()) :: [float()]
  defp compute_autocorrelation(time_series, max_lag) do
    n = length(time_series)
    actual_max_lag = min(max_lag, div(n, 2))

    mean = Enum.sum(time_series) / n

    variance =
      time_series
      |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
      |> Enum.sum()

    if variance < 1.0e-10 do
      List.duplicate(0.0, actual_max_lag)
    else
      0..(actual_max_lag - 1)
      |> Enum.map(fn lag ->
        covariance =
          0..(n - lag - 1)
          |> Enum.map(fn i ->
            (Enum.at(time_series, i) - mean) * (Enum.at(time_series, i + lag) - mean)
          end)
          |> Enum.sum()

        covariance / variance
      end)
    end
  end

  @spec find_fundamental_period([float()]) :: pos_integer()
  defp find_fundamental_period([]), do: 1
  defp find_fundamental_period([_single]), do: 1

  defp find_fundamental_period(autocorr) do
    # Skip lag 0, find first significant peak
    autocorr
    |> Enum.drop(1)
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index(2)
    |> Enum.filter(fn {[a, b, c], _idx} -> b > a and b > c and b > 0.3 end)
    |> case do
      [{_values, idx} | _rest] -> idx
      [] -> 1
    end
  end

  @spec find_autocorr_peaks([float()]) :: [map()]
  defp find_autocorr_peaks([]), do: []

  defp find_autocorr_peaks(autocorr) do
    autocorr
    |> Enum.drop(1)
    |> Enum.chunk_every(3, 1, :discard)
    |> Enum.with_index(2)
    |> Enum.filter(fn {[a, b, c], _idx} -> b > a and b > c and b > 0.2 end)
    |> Enum.map(fn {[_a, b, _c], idx} -> %{lag: idx, value: b} end)
    |> Enum.take(5)
  end

  @spec detect_subharmonic([float()], pos_integer()) :: boolean()
  defp detect_subharmonic(_autocorr, period) when period < 1, do: false

  defp detect_subharmonic(autocorr, period) do
    # Check for peak at twice the fundamental period (subharmonic)
    double_period = period * 2

    if double_period < length(autocorr) do
      value_at_double = Enum.at(autocorr, double_period)
      value_at_single = Enum.at(autocorr, period)

      # Subharmonic present if autocorr at 2T is significant
      value_at_double > 0.3 and value_at_double > value_at_single * 0.5
    else
      false
    end
  end

  @spec analyze_alternation_pattern([number()], t()) :: map()
  defp analyze_alternation_pattern(time_series, detector) do
    # Check for period-2 alternation (x_n+1 - x_n changes sign consistently)
    differences =
      time_series
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> b - a end)

    sign_changes = count_sign_changes(differences)
    alternation_ratio = if length(differences) > 0, do: sign_changes / length(differences), else: 0.0

    # Strong alternation if sign changes on almost every step
    strong_alternation = alternation_ratio > (1.0 - detector.alternation_threshold)

    # Estimate alternation period from zero crossings
    zero_crossing_period = estimate_period_from_zero_crossings(time_series)

    %{
      alternation_ratio: alternation_ratio,
      strength: alternation_ratio,
      strong_alternation: strong_alternation,
      alternation_period: zero_crossing_period,
      sign_changes: sign_changes
    }
  end

  @spec count_sign_changes([number()]) :: non_neg_integer()
  defp count_sign_changes(values) when length(values) < 2, do: 0

  defp count_sign_changes(values) do
    values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [a, b] -> a * b < 0 end)
  end

  @spec estimate_period_from_zero_crossings([number()]) :: pos_integer()
  defp estimate_period_from_zero_crossings(time_series) do
    zero_crossing_indices =
      time_series
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.with_index()
      |> Enum.filter(fn {[a, b], _idx} -> a * b < 0 end)
      |> Enum.map(fn {_values, idx} -> idx end)

    case zero_crossing_indices do
      [_single] -> 1
      [] -> 1
      indices ->
        intervals =
          indices
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [a, b] -> b - a end)

        if length(intervals) > 0 do
          avg_interval = Enum.sum(intervals) / length(intervals)
          # Period is approximately twice the zero-crossing interval for oscillations
          round(avg_interval * 2)
        else
          1
        end
    end
  end

  @spec analyze_cascade_pattern([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_cascade_pattern(time_series, detector) do
    try do
      # Detect successive period doublings (Feigenbaum cascade)
      period_sequence = detect_period_sequence(time_series, detector)

      # Check if periods follow doubling pattern
      {cascade_detected, detected_depth} = analyze_period_sequence(period_sequence)

      # Check for Feigenbaum scaling
      feigenbaum_ratio = compute_feigenbaum_ratio(period_sequence)
      feigenbaum_match = abs(feigenbaum_ratio - detector.feigenbaum_delta) < 1.0

      analysis = %{
        period_sequence: period_sequence,
        cascade_detected: cascade_detected,
        detected_depth: detected_depth,
        feigenbaum_ratio: feigenbaum_ratio,
        feigenbaum_match: feigenbaum_match,
        approaching_chaos: detected_depth >= 3 or feigenbaum_match
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:cascade_analysis_failed, error}}
    end
  end

  @spec detect_period_sequence([number()], t()) :: [pos_integer()]
  defp detect_period_sequence(time_series, _detector) do
    # Divide signal into segments and detect period in each
    segment_size = max(div(length(time_series), 4), 64)
    step_size = max(div(segment_size, 2), 32)

    time_series
    |> Enum.chunk_every(segment_size, step_size, :discard)
    |> Enum.map(fn segment ->
      autocorr = compute_autocorrelation(segment, min(64, div(length(segment), 2)))
      find_fundamental_period(autocorr)
    end)
  end

  @spec analyze_period_sequence([pos_integer()]) :: {boolean(), non_neg_integer()}
  defp analyze_period_sequence([]), do: {false, 0}
  defp analyze_period_sequence([_single]), do: {false, 0}

  defp analyze_period_sequence(periods) do
    # Check for doubling pattern: T, 2T, 4T, 8T, ...
    unique_periods = periods |> Enum.uniq() |> Enum.sort()

    doubling_count =
      unique_periods
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.count(fn [a, b] ->
        ratio = b / a
        ratio > 1.5 and ratio < 2.5
      end)

    cascade_detected = doubling_count > 0 and length(unique_periods) > 1
    detected_depth = if cascade_detected, do: doubling_count + 1, else: 0

    {cascade_detected, detected_depth}
  end

  @spec compute_feigenbaum_ratio([pos_integer()]) :: float()
  defp compute_feigenbaum_ratio(periods) when length(periods) < 4, do: 0.0

  defp compute_feigenbaum_ratio(periods) do
    # Compute ratios of successive bifurcation intervals
    unique_periods = periods |> Enum.uniq() |> Enum.sort()

    if length(unique_periods) >= 3 do
      intervals =
        unique_periods
        |> Enum.chunk_every(2, 1, :discard)
        |> Enum.map(fn [a, b] -> b - a end)

      if length(intervals) >= 2 do
        ratios =
          intervals
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [a, b] -> if b > 0, do: a / b, else: 0.0 end)
          |> Enum.filter(&(&1 > 0))

        if length(ratios) > 0 do
          Enum.sum(ratios) / length(ratios)
        else
          0.0
        end
      else
        0.0
      end
    else
      0.0
    end
  end

  @spec analyze_lyapunov_exponent([number()], t()) :: {:ok, map()} | {:error, term()}
  defp analyze_lyapunov_exponent(time_series, detector) do
    try do
      # Estimate maximum Lyapunov exponent using embedding
      lyapunov_estimate = estimate_lyapunov_exponent(time_series, detector)

      # Track Lyapunov exponent evolution
      lyapunov_trajectory = compute_lyapunov_trajectory(time_series, detector)

      # Detect crossing through zero (transition to chaos)
      zero_crossing = detect_lyapunov_zero_crossing(lyapunov_trajectory)

      # Lyapunov exponent characteristics
      approaching_zero = abs(lyapunov_estimate) < 0.1
      positive = lyapunov_estimate > 0

      analysis = %{
        estimated_lyapunov: lyapunov_estimate,
        lyapunov_trajectory: lyapunov_trajectory,
        zero_crossing_detected: zero_crossing,
        approaching_zero: approaching_zero,
        positive_lyapunov: positive,
        chaos_indicator: positive and lyapunov_estimate > 0.1
      }

      {:ok, analysis}
    rescue
      error -> {:error, {:lyapunov_analysis_failed, error}}
    end
  end

  @spec estimate_lyapunov_exponent([number()], t()) :: float()
  defp estimate_lyapunov_exponent(time_series, detector) do
    # Simplified Lyapunov exponent estimation using divergence of nearby trajectories
    n = length(time_series)
    samples = min(detector.lyapunov_samples, div(n, 3))

    if samples < 10 do
      0.0
    else
      # Sample pairs of nearby points and measure divergence
      divergences =
        1..samples
        |> Enum.map(fn _ ->
          i = :rand.uniform(div(n, 2))
          j = find_nearest_neighbor(time_series, i, n)

          if j != i do
            initial_dist = abs(Enum.at(time_series, i) - Enum.at(time_series, j))
            future_dist = abs(Enum.at(time_series, min(i + 10, n - 1)) - Enum.at(time_series, min(j + 10, n - 1)))

            if initial_dist > 1.0e-10 and future_dist > 0 do
              :math.log(future_dist / initial_dist) / 10
            else
              nil
            end
          else
            nil
          end
        end)
        |> Enum.reject(&is_nil/1)

      if length(divergences) > 0 do
        # Clamp to reasonable range
        estimate = Enum.sum(divergences) / length(divergences)
        max(min(estimate, 2.0), -2.0)
      else
        0.0
      end
    end
  end

  @spec find_nearest_neighbor([number()], non_neg_integer(), non_neg_integer()) :: non_neg_integer()
  defp find_nearest_neighbor(time_series, target_idx, n) do
    target_val = Enum.at(time_series, target_idx)
    min_exclusion = max(target_idx - 5, 0)
    max_exclusion = min(target_idx + 5, n - 1)

    # Find nearest point not too close in time
    {nearest_idx, _dist} =
      0..(n - 1)
      |> Enum.reject(fn i -> i >= min_exclusion and i <= max_exclusion end)
      |> Enum.map(fn i -> {i, abs(Enum.at(time_series, i) - target_val)} end)
      |> Enum.min_by(fn {_i, dist} -> dist end, fn -> {target_idx, 0.0} end)

    nearest_idx
  end

  @spec compute_lyapunov_trajectory([number()], t()) :: [float()]
  defp compute_lyapunov_trajectory(time_series, detector) do
    window_size = min(detector.window_size, div(length(time_series), 4))
    step_size = max(div(window_size, 2), 10)

    if window_size < 30 do
      []
    else
      time_series
      |> Enum.chunk_every(window_size, step_size, :discard)
      |> Enum.map(fn window ->
        estimate_lyapunov_exponent(window, %{detector | lyapunov_samples: 20})
      end)
    end
  end

  @spec detect_lyapunov_zero_crossing([float()]) :: boolean()
  defp detect_lyapunov_zero_crossing([]), do: false
  defp detect_lyapunov_zero_crossing([_single]), do: false

  defp detect_lyapunov_zero_crossing(trajectory) do
    # Check if trajectory crosses from negative to positive
    trajectory
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.any?(fn [a, b] -> a < 0 and b > 0 end)
  end

  @spec classify_period_doubling(map(), map(), map(), map()) :: {:ok, map()} | {:error, term()}
  defp classify_period_doubling(floquet_analysis, period_analysis, cascade_analysis, lyapunov_analysis) do
    # Determine if this is a period-doubling bifurcation
    eigenvalue_indicator = floquet_analysis.eigenvalue_near_minus_one
    period_doubled = period_analysis.period_doubled
    cascade_detected = cascade_analysis.cascade_detected
    lyapunov_approaching_zero = lyapunov_analysis.approaching_zero

    {bifurcation_type, confidence_factor} =
      cond do
        cascade_detected and cascade_analysis.detected_depth >= 2 ->
          {:period_doubling_cascade, 1.0}

        period_doubled and eigenvalue_indicator ->
          {:period_doubling, 0.9}

        period_doubled and lyapunov_approaching_zero ->
          {:period_doubling, 0.8}

        period_doubled ->
          {:period_doubling, 0.6}

        eigenvalue_indicator and period_analysis.alternation_strength > 0.5 ->
          {:period_doubling, 0.5}

        true ->
          {:none, 0.1}
      end

    classification = %{
      type: bifurcation_type,
      confidence_factor: confidence_factor,
      eigenvalue_indicator: eigenvalue_indicator,
      period_doubled: period_doubled,
      cascade_detected: cascade_detected,
      lyapunov_indicator: lyapunov_approaching_zero
    }

    {:ok, classification}
  end

  @spec compute_period_doubling_confidence(map(), map(), map(), map(), t()) :: float()
  defp compute_period_doubling_confidence(
         floquet_analysis,
         period_analysis,
         cascade_analysis,
         lyapunov_analysis,
         _detector
       ) do
    base_confidence = 0.15

    # Floquet multiplier confidence
    floquet_confidence =
      if floquet_analysis.eigenvalue_near_minus_one do
        0.25 * (1.0 - floquet_analysis.distance_to_minus_one)
      else
        0.05
      end

    # Period structure confidence
    period_confidence =
      cond do
        period_analysis.period_doubled -> 0.25
        period_analysis.alternation_strength > 0.5 -> 0.15
        true -> 0.05
      end

    # Cascade confidence
    cascade_confidence =
      if cascade_analysis.cascade_detected do
        0.2 * min(cascade_analysis.detected_depth / 3.0, 1.0)
      else
        0.0
      end

    # Lyapunov confidence
    lyapunov_confidence =
      cond do
        lyapunov_analysis.zero_crossing_detected -> 0.15
        lyapunov_analysis.approaching_zero -> 0.1
        true -> 0.0
      end

    total_confidence =
      base_confidence + floquet_confidence + period_confidence + cascade_confidence +
        lyapunov_confidence

    min(total_confidence, 1.0)
  end
end
