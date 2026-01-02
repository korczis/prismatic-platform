defmodule PrismaticBifurcation.Detectors.SaddleNode do
  @moduledoc """
  Saddle-Node Bifurcation Detector.

  Detects transitions where two equilibrium points (one stable, one unstable)
  collide and annihilate each other.

  Normal form: ẋ = μ - x²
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

  @impl true
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticBifurcation.Detectors.SaddleNode.new(arg_1)
    result

iex> PrismaticBifurcation.Detectors.SaddleNode.new(arg_2)
    result

iex> PrismaticBifurcation.Detectors.SaddleNode.new(arg_3)
    result
  """
  def new(opts \\ []) do
    %__MODULE__{
      threshold: Keyword.get(opts, :threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes detect.

iex> PrismaticBifurcation.Detectors.SaddleNode.detect(match_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detectors.SaddleNode.detect(match_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detectors.SaddleNode.detect(match_3, ~T[12:00:03], arg_3)
    result
  """
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      # Detect sudden transitions characteristic of saddle-node bifurcations
      result = analyze_saddle_node(time_series, detector)
      {:ok, result}
    end
  end

  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  @doc """
  Executes supported bifurcations.

iex> PrismaticBifurcation.Detectors.SaddleNode.supported_bifurcations(arg_1)
    result

iex> PrismaticBifurcation.Detectors.SaddleNode.supported_bifurcations(arg_2)
    result

iex> PrismaticBifurcation.Detectors.SaddleNode.supported_bifurcations(arg_3)
    result
  """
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
