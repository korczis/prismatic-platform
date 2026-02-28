defmodule PrismaticBifurcation.Detectors.SaddleNode do
  @moduledoc """
  Saddle-Node Bifurcation Detector.

  Detects transitions where two equilibrium points (one stable, one unstable)
  collide and annihilate each other. This is one of the most common local
  bifurcations in dynamical systems.

  ## Mathematical Background

  **Normal Form**: ẋ = μ - x²

  At μ = 0, two equilibria x = ±√μ collide and annihilate. The detector identifies
  this by monitoring sudden variance changes in time series data, indicating
  the abrupt loss or appearance of equilibrium states.

  ## Detection Algorithm

  1. **Windowing**: Divides time series into overlapping windows
  2. **Variance Computation**: Calculates variance per window
  3. **Change Detection**: Identifies sudden variance jumps
  4. **Threshold Comparison**: Classifies based on maximum change magnitude

  ## Typical Signatures

  - **Pre-bifurcation**: Low variance (near equilibrium)
  - **Transition**: Sudden variance spike
  - **Post-bifurcation**: Either return to equilibrium or loss of stability

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.SaddleNode.new(threshold: 0.1)
      iex> detector.threshold
      0.1
      iex> detector.window_size
      100

      iex> # Stable signal (no bifurcation)
      iex> detector = PrismaticBifurcation.Detectors.SaddleNode.new()
      iex> stable_signal = List.duplicate(1.0, 200)
      iex> case PrismaticBifurcation.Detectors.SaddleNode.detect(detector, stable_signal) do
      ...>   {:ok, result} -> result.detected
      ...>   {:error, _} -> false  # Constant signals return error
      ...> end
      false

  """

  use PrismaticBifurcation.Core.Behaviours.Detector

  @type t :: %__MODULE__{
    threshold: float(),
    window_size: pos_integer(),
    min_samples: pos_integer()
  }

  defstruct threshold: 0.1,
            window_size: 100,
            min_samples: 50

  @doc """
  Create a new SaddleNode detector with configurable parameters.

  ## Options

  - `:threshold` - Minimum variance change to trigger detection (default: 0.1)
  - `:window_size` - Size of analysis windows (default: 100)
  - `:min_samples` - Minimum samples required for analysis (default: 50)

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.SaddleNode.new()
      iex> detector.threshold
      0.1
      iex> detector.window_size
      100
      iex> detector.min_samples
      50

      iex> # Custom configuration
      iex> detector = PrismaticBifurcation.Detectors.SaddleNode.new(threshold: 0.05, window_size: 200)
      iex> detector.threshold
      0.05
      iex> detector.window_size
      200

  """
  @impl true
  @spec new(keyword()) :: t()
  def new(opts \\ []) do
    %__MODULE__{
      threshold: Keyword.get(opts, :threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @doc """
  Detect saddle-node bifurcations in time series data.

  Analyzes variance changes in overlapping windows to identify the sudden
  transitions characteristic of saddle-node bifurcations.

  ## Returns

  - `{:ok, result}` - Detection completed successfully
  - `{:error, reason}` - Analysis failed (insufficient data, non-numeric, etc.)

  The result map contains:
  - `bifurcation_type`: Always `:saddle_node`
  - `detected`: Boolean indicating if bifurcation was detected
  - `confidence`: Detection confidence (0.0-1.0)
  - `max_variance_change`: Maximum variance change observed
  - `evidence`: Supporting evidence including window variances

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.SaddleNode.new(threshold: 0.1)
      iex> # Create test signal with sudden transition
      iex> signal = List.duplicate(1.0, 100) ++ List.duplicate(5.0, 100)
      iex> {:ok, result} = PrismaticBifurcation.Detectors.SaddleNode.detect(detector, signal)
      iex> result.bifurcation_type
      :saddle_node
      iex> is_boolean(result.detected)
      true
      iex> result.confidence >= 0.0 and result.confidence <= 1.0
      true

  """
  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      # Detect sudden transitions characteristic of saddle-node bifurcations
      result = analyze_saddle_node(time_series, detector)
      {:ok, result}
    end
  end

  @doc """
  Returns the list of bifurcation types this detector can identify.

  ## Examples

      iex> detector = PrismaticBifurcation.Detectors.SaddleNode.new()
      iex> PrismaticBifurcation.Detectors.SaddleNode.supported_bifurcations(detector)
      [:saddle_node]

  """
  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  def supported_bifurcations(_detector), do: [:saddle_node]

  @spec analyze_saddle_node([number()], t()) :: map()
  defp analyze_saddle_node(time_series, detector) do
    # Compute variance in windows to detect sudden changes
    windows = Enum.chunk_every(time_series, detector.window_size, div(detector.window_size, 2), :discard)
    variances = Enum.map(windows, &compute_variance/1)

    # Detect sudden jumps in variance (characteristic of saddle-node)
    variance_changes = compute_consecutive_changes(variances)
    max_change = if variance_changes == [], do: 0.0, else: Enum.max(variance_changes)

    detected = max_change > detector.threshold
    confidence = min(max_change / detector.threshold, 1.0)

    %{
      bifurcation_type: :saddle_node,
      detected: detected,
      confidence: if(detected, do: confidence, else: 0.0),
      max_variance_change: max_change,
      evidence: %{
        window_variances: variances,
        variance_changes: variance_changes
      }
    }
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

  @spec compute_consecutive_changes([float()]) :: [float()]
  defp compute_consecutive_changes(values) when length(values) < 2, do: []
  defp compute_consecutive_changes(values) do
    values
    |> Enum.chunk_every(2, 1, :discard)
    |> Enum.map(fn [a, b] -> abs(b - a) end)
  end
end
