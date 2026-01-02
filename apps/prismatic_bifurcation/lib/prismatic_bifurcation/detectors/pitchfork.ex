defmodule PrismaticBifurcation.Detectors.Pitchfork do
  @moduledoc """
  Pitchfork Bifurcation Detector.

  Detects symmetry-breaking transitions where a stable equilibrium
  splits into two stable equilibria and one unstable equilibrium.

  Normal form: ẋ = μx - x³ (supercritical)
               ẋ = μx + x³ (subcritical)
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

  @impl true
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticBifurcation.Detectors.Pitchfork.new(arg_1)
    result

iex> PrismaticBifurcation.Detectors.Pitchfork.new(arg_2)
    result

iex> PrismaticBifurcation.Detectors.Pitchfork.new(arg_3)
    result
  """
  def new(opts \\ []) do
    %__MODULE__{
      symmetry_threshold: Keyword.get(opts, :symmetry_threshold, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes detect.

iex> PrismaticBifurcation.Detectors.Pitchfork.detect(match_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detectors.Pitchfork.detect(match_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detectors.Pitchfork.detect(match_3, ~T[12:00:03], arg_3)
    result
  """
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_pitchfork(time_series, detector)
      {:ok, result}
    end
  end

  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  @doc """
  Executes supported bifurcations.

iex> PrismaticBifurcation.Detectors.Pitchfork.supported_bifurcations(arg_1)
    result

iex> PrismaticBifurcation.Detectors.Pitchfork.supported_bifurcations(arg_2)
    result

iex> PrismaticBifurcation.Detectors.Pitchfork.supported_bifurcations(arg_3)
    result
  """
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
