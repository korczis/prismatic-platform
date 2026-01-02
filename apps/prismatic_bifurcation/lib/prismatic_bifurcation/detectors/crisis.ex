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

  @impl true
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticBifurcation.Detectors.Crisis.new(arg_1)
    result

iex> PrismaticBifurcation.Detectors.Crisis.new(arg_2)
    result

iex> PrismaticBifurcation.Detectors.Crisis.new(arg_3)
    result
  """
  def new(opts \\ []) do
    %__MODULE__{
      expansion_threshold: Keyword.get(opts, :expansion_threshold, 0.5),
      lyapunov_threshold: Keyword.get(opts, :lyapunov_threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes detect.

iex> PrismaticBifurcation.Detectors.Crisis.detect(match_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detectors.Crisis.detect(match_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detectors.Crisis.detect(match_3, ~T[12:00:03], arg_3)
    result
  """
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_crisis(time_series, detector)
      {:ok, result}
    end
  end

  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  @doc """
  Executes supported bifurcations.

iex> PrismaticBifurcation.Detectors.Crisis.supported_bifurcations(arg_1)
    result

iex> PrismaticBifurcation.Detectors.Crisis.supported_bifurcations(arg_2)
    result

iex> PrismaticBifurcation.Detectors.Crisis.supported_bifurcations(arg_3)
    result
  """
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
