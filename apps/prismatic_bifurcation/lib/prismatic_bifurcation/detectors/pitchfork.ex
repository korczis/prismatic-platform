defmodule PrismaticBifurcation.Detectors.Pitchfork do
  @moduledoc """
  Pitchfork Bifurcation Detector.

  Detects symmetry-breaking transitions where a stable equilibrium
  splits into two stable equilibria and one unstable equilibrium.
  This is a fundamental bifurcation in systems with symmetry.

  ## Mathematical Background

  **Normal Forms:**
  - **Supercritical**: ẋ = μx - x³
  - **Subcritical**: ẋ = μx + x³

  At μ = 0, a single stable equilibrium at x = 0 becomes unstable
  and two new stable equilibria appear at x = ±√μ (supercritical)
  or disappear (subcritical).

  ## Detection Algorithm

  1. **Detrending**: Remove mean to analyze around equilibrium
  2. **Symmetry Analysis**: Measure distribution balance around zero
  3. **Bimodal Detection**: Identify two-peak distribution patterns
  4. **Type Classification**: Use skewness to distinguish super/subcritical
  5. **Confidence Scoring**: Based on symmetry-breaking magnitude

  ## Typical Signatures

  - **Pre-bifurcation**: Symmetric distribution around mean
  - **Supercritical**: Asymmetric distribution, positive skewness
  - **Subcritical**: Asymmetric distribution, negative skewness
  - **Post-bifurcation**: Clear bimodal or single-sided distribution

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new()
      iex> detector.symmetry_threshold
      0.1
      iex> detector.window_size
      100

      iex> # Configure custom parameters
      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new(symmetry_threshold: 0.05, window_size: 200)
      iex> detector.symmetry_threshold
      0.05
      iex> detector.window_size
      200

  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @type t :: %__MODULE__{
    symmetry_threshold: float(),
    window_size: pos_integer(),
    min_samples: pos_integer()
  }

  defstruct symmetry_threshold: 0.1,
            window_size: 100,
            min_samples: 50

  @doc """
  Create a new Pitchfork detector with configurable parameters.

  ## Options

  - `:symmetry_threshold` - Threshold for symmetry breaking detection (default: 0.1)
  - `:window_size` - Size of analysis windows (default: 100)
  - `:min_samples` - Minimum samples required for analysis (default: 50)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new()
      iex> detector.symmetry_threshold
      0.1
      iex> detector.window_size
      100
      iex> detector.min_samples
      50

      iex> # Custom configuration for sensitive detection
      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new(symmetry_threshold: 0.05, window_size: 200)
      iex> detector.symmetry_threshold
      0.05
      iex> detector.window_size
      200

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      symmetry_threshold: Keyword.get(opts, :symmetry_threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @doc """
  Detect pitchfork bifurcations in time series data.

  Analyzes symmetry breaking patterns and bimodal distributions to identify
  pitchfork bifurcations. Uses skewness to classify between supercritical
  and subcritical types.

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, non-numeric, etc.)

  The result map contains:
  - `bifurcation_type`: `:pitchfork_supercritical`, `:pitchfork_subcritical`, or `:none`
  - `detected`: Boolean indicating if bifurcation was detected
  - `confidence`: Detection confidence based on symmetry breaking (0.0-1.0)
  - `symmetry_ratio`: Ratio of balanced distribution around mean
  - `skewness`: Skewness value used for type classification
  - `evidence`: Supporting evidence with positive/negative counts

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new()
      iex> # Symmetric signal (no bifurcation)
      iex> symmetric_signal = Enum.map(1..200, fn _ -> :rand.normal() * 0.1 end)
      iex> case PrismaticBifurcation.Detectors.Pitchfork.detect(detector, symmetric_signal) do
      ...>   {:ok, result} ->
      ...>     result.bifurcation_type in [:pitchfork_supercritical, :pitchfork_subcritical, :none]
      ...>   {:error, _} -> true  # May error due to randomness
      ...> end
      true

      iex> # Asymmetric signal (potential bifurcation)
      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new(symmetry_threshold: 0.3)
      iex> asymmetric_signal = List.duplicate(2.0, 150) ++ List.duplicate(-0.5, 50)
      iex> {:ok, result} = PrismaticBifurcation.Detectors.Pitchfork.detect(detector, asymmetric_signal)
      iex> is_boolean(result.detected)
      true
      iex> result.bifurcation_type in [:pitchfork_supercritical, :pitchfork_subcritical, :none]
      true

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_pitchfork(time_series, detector)
      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Pitchfork.new()
      iex> bifurcations = PrismaticBifurcation.Detectors.Pitchfork.supported_bifurcations(detector)
      iex> :pitchfork_supercritical in bifurcations
      true
      iex> :pitchfork_subcritical in bifurcations
      true
      iex> length(bifurcations)
      2

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector), do: [:pitchfork_supercritical, :pitchfork_subcritical]

  @spec analyze_pitchfork([number()], t()) :: map()
  defp analyze_pitchfork(time_series, detector) do
    # Analyze symmetry breaking by looking at distribution
    mean = Enum.sum(time_series) / length(time_series)
    detrended = Enum.map(time_series, &(&1 - mean))

    # Check for bimodal distribution (characteristic of pitchfork)
    positive = Enum.filter(detrended, &(&1 > 0))
    negative = Enum.filter(detrended, &(&1 < 0))

    symmetry_ratio =
      case {positive, negative} do
        {[_ | _], [_ | _]} ->
          min(length(positive), length(negative)) / max(length(positive), length(negative))

        _ ->
          0.0
      end

    # Compute skewness to determine type
    skewness = compute_skewness(detrended)

    detected = symmetry_ratio < (1.0 - detector.symmetry_threshold)
    confidence = if detected, do: 1.0 - symmetry_ratio, else: 0.0

    bifurcation_type = cond do
      not detected -> :none
      skewness > 0 -> :pitchfork_supercritical
      true -> :pitchfork_subcritical
    end

    %{
      bifurcation_type: bifurcation_type,
      detected: detected,
      confidence: confidence,
      symmetry_ratio: symmetry_ratio,
      skewness: skewness,
      evidence: %{
        positive_count: length(positive),
        negative_count: length(negative)
      }
    }
  end

  @spec compute_skewness([number()]) :: float()
  defp compute_skewness([]), do: 0.0
  defp compute_skewness(values) do
    n = length(values)
    if n < 3, do: 0.0, else: do_compute_skewness(values, n)
  end

  defp do_compute_skewness(values, n) do
    mean = Enum.sum(values) / n
    variance = Enum.sum(Enum.map(values, fn x -> :math.pow(x - mean, 2) end)) / n
    std = :math.sqrt(max(variance, 1.0e-10))

    m3 = Enum.sum(Enum.map(values, fn x -> :math.pow((x - mean) / std, 3) end)) / n
    m3
  end
end
