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

  @impl true
  @spec new(keyword()) :: t()
  @doc """
  Executes new.

iex> PrismaticBifurcation.Detectors.Codimension2.new(arg_1)
    result

iex> PrismaticBifurcation.Detectors.Codimension2.new(arg_2)
    result

iex> PrismaticBifurcation.Detectors.Codimension2.new(arg_3)
    result
  """
  def new(opts \\ []) do
    %__MODULE__{
      sensitivity: Keyword.get(opts, :sensitivity, 0.1),
      window_size: Keyword.get(opts, :window_size, 100),
      min_samples: Keyword.get(opts, :min_samples, 50)
    }
  end

  @impl true
  @spec detect(t(), [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes detect.

iex> PrismaticBifurcation.Detectors.Codimension2.detect(match_1, ~T[12:00:01], arg_1)
    result

iex> PrismaticBifurcation.Detectors.Codimension2.detect(match_2, ~T[12:00:02], arg_2)
    result

iex> PrismaticBifurcation.Detectors.Codimension2.detect(match_3, ~T[12:00:03], arg_3)
    result
  """
  def detect(%__MODULE__{} = detector, time_series, _opts \\ []) do
    with :ok <- validate_time_series(time_series) do
      result = analyze_codimension2(time_series, detector)
      {:ok, result}
    end
  end

  @impl true
  @spec supported_bifurcations(t()) :: [atom()]
  @doc """
  Executes supported bifurcations.

iex> PrismaticBifurcation.Detectors.Codimension2.supported_bifurcations(arg_1)
    result

iex> PrismaticBifurcation.Detectors.Codimension2.supported_bifurcations(arg_2)
    result

iex> PrismaticBifurcation.Detectors.Codimension2.supported_bifurcations(arg_3)
    result
  """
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
