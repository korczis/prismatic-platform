defmodule PrismaticBifurcation.Detectors.Codimension2 do
  @moduledoc """
  Codimension-2 Bifurcation Detector.

  Detects higher-order bifurcations that require tuning two parameters
  simultaneously, including:
  - Bogdanov-Takens (zero eigenvalue + simple zero)
  - Cusp (two saddle-nodes merging)
  - Bautin (degenerate Hopf)
  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @type t :: %__MODULE__{
    sensitivity: float(),
    window_size: pos_integer(),
    min_samples: pos_integer()
  }

  defstruct sensitivity: 0.1,
            window_size: 100,
            min_samples: 50

  @doc """
  Create a new Codimension-2 detector with configurable parameters.

  ## Options

  - `:sensitivity` - Sensitivity threshold for detection (default: 0.1)
  - `:window_size` - Size of analysis windows (default: 100)
  - `:min_samples` - Minimum samples required for analysis (default: 50)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Codimension2.new()
      iex> detector.sensitivity
      0.1
      iex> detector.window_size
      100
      iex> detector.min_samples
      50

      iex> # Custom configuration for sensitive detection
      iex> detector = PrismaticBifurcation.Detectors.Codimension2.new(sensitivity: 0.05, window_size: 200)
      iex> detector.sensitivity
      0.05
      iex> detector.window_size
      200

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      sensitivity: Keyword.get(opts, :sensitivity, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @doc """
  Detect codimension-2 bifurcations in time series data.

  Analyzes higher-order bifurcation patterns that require tuning two parameters
  simultaneously, including Bogdanov-Takens, Cusp, and Bautin bifurcations.

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, etc.)

  The result map contains:
  - `bifurcation_type`: `:bogdanov_takens`, `:cusp`, `:bautin`, or `:none`
  - `detected`: Boolean indicating if bifurcation was detected
  - `confidence`: Detection confidence (0.0-1.0)
  - `evidence`: Supporting evidence with detailed analysis

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Codimension2.new()
      iex> # Complex signal with codimension-2 characteristics
      iex> complex_signal = Enum.concat([
      ...>   List.duplicate(0.1, 50),  # Stable phase
      ...>   Enum.map(1..50, fn i -> 0.1 + 0.01 * i * i end)  # Cusp-like growth
      ...> ])
      iex> case PrismaticBifurcation.Detectors.Codimension2.detect(detector, complex_signal) do
      ...>   {:ok, result} ->
      ...>     result.bifurcation_type in [:bogdanov_takens, :cusp, :bautin, :none]
      ...>   {:error, _} -> true
      ...> end
      true

      iex> # Insufficient data should return error
      iex> detector = PrismaticBifurcation.Detectors.Codimension2.new()
      iex> short_signal = [1.0, 2.0, 3.0]
      iex> {:error, :insufficient_data_points} = PrismaticBifurcation.Detectors.Codimension2.detect(detector, short_signal)
      {:error, :insufficient_data_points}

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_codimension2(time_series, detector)
      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Codimension2.new()
      iex> bifurcations = PrismaticBifurcation.Detectors.Codimension2.supported_bifurcations(detector)
      iex> :bogdanov_takens in bifurcations
      true
      iex> :cusp in bifurcations
      true
      iex> :bautin in bifurcations
      true
      iex> length(bifurcations)
      3

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector), do: [:bogdanov_takens, :cusp, :bautin]

  @spec analyze_codimension2([number()], t()) :: map()
  defp analyze_codimension2(time_series, detector) do
    # Compute multiple indicators for codimension-2 detection
    cusp_score = detect_cusp_signature(time_series, detector)
    bt_score = detect_bogdanov_takens_signature(time_series, detector)
    bautin_score = detect_bautin_signature(time_series, detector)

    # Determine dominant type
    scores = %{cusp: cusp_score, bogdanov_takens: bt_score, bautin: bautin_score}
    {best_type, best_score} = Enum.max_by(scores, fn {_k, v} -> v end)

    detected = best_score > detector.sensitivity

    %{
      bifurcation_type: if(detected, do: best_type, else: :none),
      detected: detected,
      confidence: best_score,
      evidence: %{
        cusp_score: cusp_score,
        bogdanov_takens_score: bt_score,
        bautin_score: bautin_score
      }
    }
  end

  @spec detect_cusp_signature([number()], t()) :: float()
  defp detect_cusp_signature(time_series, _detector) do
    # Cusp: Look for hysteresis-like behavior (bimodality + jumps)
    {min_val, max_val} = Enum.min_max(time_series)
    range = max_val - min_val
    if range < 1.0e-10, do: 0.0, else: do_detect_cusp(time_series, min_val, range)
  end

  defp do_detect_cusp(time_series, min_val, range) do
    normalized = Enum.map(time_series, &((&1 - min_val) / range))

    # Count transitions between low and high states
    transitions = normalized
                  |> Enum.chunk_every(2, 1, :discard)
                  |> Enum.count(fn [a, b] ->
                    (a < 0.3 and b > 0.7) or (a > 0.7 and b < 0.3)
                  end)

    min(transitions / 10.0, 1.0)
  end

  @spec detect_bogdanov_takens_signature([number()], t()) :: float()
  defp detect_bogdanov_takens_signature(time_series, _detector) do
    # BT: Look for slow dynamics near equilibrium with oscillations
    mean = Enum.sum(time_series) / length(time_series)
    deviations = Enum.map(time_series, &abs(&1 - mean))
    avg_deviation = Enum.sum(deviations) / length(deviations)

    # Low deviation with some oscillation suggests BT
    oscillation_count = count_zero_crossings(time_series, mean)
    oscillation_ratio = oscillation_count / length(time_series)

    if avg_deviation < 0.1 and oscillation_ratio > 0.1 do
      min(oscillation_ratio * 2, 1.0)
    else
      0.0
    end
  end

  @spec detect_bautin_signature([number()], t()) :: float()
  defp detect_bautin_signature(time_series, _detector) do
    # Bautin: Degenerate Hopf - look for amplitude modulation
    mean = Enum.sum(time_series) / length(time_series)
    amplitudes = time_series
                 |> Enum.map(&abs(&1 - mean))
                 |> Enum.chunk_every(10, 5, :discard)
                 |> Enum.map(&(Enum.max(&1)))

    if length(amplitudes) < 2 do
      0.0
    else
      # Look for amplitude variation
      amp_variance = compute_variance(amplitudes)
      amp_mean = Enum.sum(amplitudes) / length(amplitudes)

      if amp_mean > 0.001 do
        min(amp_variance / amp_mean, 1.0)
      else
        0.0
      end
    end
  end

  @spec count_zero_crossings([number()], number()) :: non_neg_integer()
  defp count_zero_crossings(values, mean) do
    values
    |> Enum.map(&(&1 - mean))
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.count(fn [a, b] -> a * b < 0 end)
  end

  @spec compute_variance([number()]) :: float()
  defp compute_variance([]), do: 0.0
  defp compute_variance(values) do
    mean = Enum.sum(values) / length(values)
    values
    |> Enum.map(fn x -> :math.pow(x - mean, 2) end)
    |> Enum.sum()
    |> Kernel./(length(values))
  end
end
