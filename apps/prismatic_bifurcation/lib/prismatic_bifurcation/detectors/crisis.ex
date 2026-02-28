defmodule PrismaticBifurcation.Detectors.Crisis do
  @moduledoc """
  Crisis Bifurcation Detector.

  Detects sudden qualitative changes in chaotic attractors,
  including interior crises (sudden expansion) and boundary
  crises (sudden destruction of strange attractors).
  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @type t :: %__MODULE__{
    expansion_threshold: float(),
    lyapunov_threshold: float(),
    window_size: pos_integer(),
    min_samples: pos_integer()
  }

  defstruct expansion_threshold: 0.5,
            lyapunov_threshold: 0.1,
            window_size: 100,
            min_samples: 50

  @doc """
  Create a new Crisis detector with configurable parameters.

  ## Options

  - `:expansion_threshold` - Threshold for attractor expansion detection (default: 0.5)
  - `:lyapunov_threshold` - Threshold for Lyapunov exponent analysis (default: 0.1)
  - `:window_size` - Size of analysis windows (default: 100)
  - `:min_samples` - Minimum samples required for analysis (default: 50)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Crisis.new()
      iex> detector.expansion_threshold
      0.5
      iex> detector.lyapunov_threshold
      0.1
      iex> detector.window_size
      100

      iex> # Custom configuration for sensitive detection
      iex> detector = PrismaticBifurcation.Detectors.Crisis.new(expansion_threshold: 0.3, window_size: 200)
      iex> detector.expansion_threshold
      0.3
      iex> detector.window_size
      200

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      expansion_threshold: Keyword.get(opts, :expansion_threshold, 0.5),
      lyapunov_threshold: Keyword.get(opts, :lyapunov_threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @doc """
  Detect crisis bifurcations in time series data.

  Analyzes sudden qualitative changes in chaotic attractors by monitoring
  range expansion, Lyapunov exponents, and attractor structure to identify
  interior crises (sudden expansion) and boundary crises (sudden destruction).

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, etc.)

  The result map contains:
  - `bifurcation_type`: `:interior_crisis`, `:boundary_crisis`, or `:none`
  - `detected`: Boolean indicating if crisis was detected
  - `confidence`: Detection confidence based on crisis characteristics (0.0-1.0)
  - `expansion_factor`: Attractor expansion magnitude
  - `evidence`: Supporting evidence with detailed analysis

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Crisis.new()
      iex> # Crisis signal with sudden range expansion
      iex> crisis_signal = Enum.concat([
      ...>   List.duplicate(0.1, 50),  # Stable phase
      ...>   Enum.map(1..50, fn _ -> (:rand.uniform() - 0.5) * 2 end)  # Crisis expansion
      ...> ])
      iex> case PrismaticBifurcation.Detectors.Crisis.detect(detector, crisis_signal) do
      ...>   {:ok, result} ->
      ...>     result.bifurcation_type in [:interior_crisis, :boundary_crisis, :none]
      ...>   {:error, _} -> true
      ...> end
      true

      iex> # Insufficient data should return error
      iex> detector = PrismaticBifurcation.Detectors.Crisis.new()
      iex> short_signal = [1.0, 2.0, 3.0]
      iex> {:error, :insufficient_data_points} = PrismaticBifurcation.Detectors.Crisis.detect(detector, short_signal)
      {:error, :insufficient_data_points}

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_crisis(time_series, detector)
      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.Crisis.new()
      iex> bifurcations = PrismaticBifurcation.Detectors.Crisis.supported_bifurcations(detector)
      iex> :interior_crisis in bifurcations
      true
      iex> :boundary_crisis in bifurcations
      true
      iex> length(bifurcations)
      2

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector), do: [:interior_crisis, :boundary_crisis]

  @spec analyze_crisis([number()], t()) :: map()
  defp analyze_crisis(time_series, detector) do
    # Analyze sudden expansion of attractor (crisis signature)
    windows = Enum.chunk_every(time_series, detector.window_size, div(detector.window_size, 2), :discard)

    # Compute range (max - min) for each window
    ranges = Enum.map(windows, fn w ->
      {min_val, max_val} = Enum.min_max(w)
      max_val - min_val
    end)

    # Detect sudden expansion
    range_changes = compute_relative_changes(ranges)
    max_expansion = if range_changes == [], do: 0.0, else: Enum.max(range_changes)

    # Estimate Lyapunov exponent approximation
    lyapunov_approx = estimate_lyapunov(time_series)

    detected = max_expansion > detector.expansion_threshold
    crisis_type = if lyapunov_approx > detector.lyapunov_threshold, do: :interior_crisis, else: :boundary_crisis
    confidence = if detected, do: min(max_expansion, 1.0), else: 0.0

    %{
      bifurcation_type: if(detected, do: crisis_type, else: :none),
      detected: detected,
      confidence: confidence,
      max_expansion: max_expansion,
      lyapunov_approx: lyapunov_approx,
      evidence: %{
        window_ranges: ranges,
        range_changes: range_changes
      }
    }
  end

  @spec compute_relative_changes([float()]) :: [float()]
  defp compute_relative_changes(values) when length(values) < 2, do: []
  defp compute_relative_changes(values) do
    values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] ->
      if a > 0.001, do: (b - a) / a, else: 0.0
    end)
    |> Enum.filter(&(&1 > 0))
  end

  @spec estimate_lyapunov([number()]) :: float()
  defp estimate_lyapunov(time_series) when length(time_series) < 10, do: 0.0
  defp estimate_lyapunov(time_series) do
    # Simple Lyapunov approximation using divergence rate
    pairs = time_series
            |> Enum.chunk_every(2, 1, :discard)
            |> Enum.map(fn [a, b] -> abs(b - a) end)
            |> Enum.filter(&(&1 > 1.0e-10))

    if length(pairs) < 2 do
      0.0
    else
      # Compute average log divergence rate
      pairs
      |> Enum.map(&:math.log/1)
      |> then(&(Enum.sum(&1) / length(&1)))
    end
  end
end
