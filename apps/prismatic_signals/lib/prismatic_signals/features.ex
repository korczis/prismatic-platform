defmodule PrismaticSignals.Features do
  @moduledoc """
  Feature extraction and turbulence computation from DWT decomposition results.

  This module bridges the raw DWT outputs from PrismaticBifurcation.Wavelet.DWT
  to structured features used for weak signal detection and decision gating.

  ## Key Features

  - Per-scale detail energy computation
  - Robust normalization using median/MAD
  - Peak detection with configurable thresholds
  - Persistence analysis across time windows
  - Multiscale consensus scoring
  - Turbulence aggregation for decision gating

  ## Mathematical Foundation

  Based on the ChatGPT analysis:
  > "Detail koeficienty Dk jsou tve 'senzory'. Pak nasleduje disciplina"

  Detail coefficients at each scale k capture different temporal phenomena:
  - D1: High-frequency changes, noise, rapid fluctuations
  - D2-D3: Structural changes, local transitions
  - D4+: Global trends, slow regime shifts

  Weak signals manifest as correlated peaks across multiple scales.
  """

  alias PrismaticSignals.Types

  require Logger

  @typedoc "Per-scale energy time series"
  @type scale_energy :: %{
          scale: pos_integer(),
          energy: [float()],
          normalized: [float()],
          peaks: [pos_integer()],
          statistics: %{
            median: float(),
            mad: float(),
            peak_count: non_neg_integer()
          }
        }

  @typedoc "Feature extraction result"
  @type features :: %{
          scale_energies: [scale_energy()],
          consensus: float(),
          persistence: float(),
          overall_strength: float(),
          entropy: float()
        }

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Extract features from DWT decomposition result.

  Takes a DWT decomposition and extracts:
  - Per-scale detail energies
  - Peak detection results
  - Multiscale consensus
  - Persistence measures

  ## Parameters

  - `decomposition` - Result from DWT.decompose/3
  - `opts` - Options for feature extraction

  ## Options

  - `:peak_percentile` - Percentile threshold for peak detection (default: 0.95)
  - `:persistence_window` - Window size for persistence analysis (default: 8)
  - `:consensus_tolerance` - Tolerance for peak alignment across scales (default: 2)

  ## Examples

      {:ok, decomp} = DWT.decompose(signal, :db4, 5)
      features = Features.extract(decomp, peak_percentile: 0.9)

  """
  @spec extract(map(), keyword()) :: features()
  def extract(decomposition, opts \\ []) do
    peak_percentile = Keyword.get(opts, :peak_percentile, 0.95)
    persistence_window = Keyword.get(opts, :persistence_window, 8)
    consensus_tolerance = Keyword.get(opts, :consensus_tolerance, 2)

    # Extract detail levels from decomposition
    detail_levels = extract_detail_levels(decomposition)

    # Compute per-scale energies and features
    scale_energies =
      detail_levels
      |> Enum.with_index(1)
      |> Enum.map(fn {detail_coeffs, scale} ->
        compute_scale_energy(detail_coeffs, scale, peak_percentile)
      end)

    # Compute aggregate features
    consensus = compute_multiscale_consensus(scale_energies, consensus_tolerance)
    persistence = compute_persistence(scale_energies, persistence_window)
    overall_strength = compute_overall_strength(scale_energies)
    entropy = compute_entropy(scale_energies)

    %{
      scale_energies: scale_energies,
      consensus: consensus,
      persistence: persistence,
      overall_strength: overall_strength,
      entropy: entropy
    }
  end

  @doc """
  Compute turbulence measure from DWT decomposition.

  Returns a turbulence structure suitable for decision gating.
  Higher values indicate epistemic instability.
  """
  @spec compute_turbulence(map()) :: Types.turbulence()
  def compute_turbulence(decomposition) do
    features = extract(decomposition)

    # Aggregate turbulence components
    detail_energy = features.overall_strength
    entropy = features.entropy
    variance = compute_variance_component(features)
    flip_rate = estimate_flip_rate(features)

    # Compute overall turbulence value
    value = 0.4 * detail_energy + 0.3 * entropy + 0.2 * variance + 0.1 * flip_rate

    level =
      cond do
        value < 0.25 -> :low
        value < 0.5 -> :medium
        value < 0.75 -> :high
        true -> :critical
      end

    %{
      value: Float.round(value, 4),
      level: level,
      components: %{
        detail_energy: Float.round(detail_energy, 4),
        entropy: Float.round(entropy, 4),
        variance: Float.round(variance, 4),
        flip_rate: Float.round(flip_rate, 4)
      },
      computed_at: DateTime.utc_now()
    }
  end

  # ============================================================================
  # Private Functions - Detail Level Extraction
  # ============================================================================

  defp extract_detail_levels(%{levels: levels}) when is_list(levels) do
    levels
    |> Enum.map(fn level -> Map.get(level, :detail, []) end)
    |> Enum.reject(fn details -> length(details) == 0 end)
  end

  defp extract_detail_levels(%{d: detail_coeffs}) when is_list(detail_coeffs) do
    detail_coeffs
  end

  defp extract_detail_levels(decomposition) do
    Logger.warning("Unknown decomposition format: #{inspect(Map.keys(decomposition))}")
    []
  end

  # ============================================================================
  # Private Functions - Energy Computation
  # ============================================================================

  defp compute_scale_energy(detail_coeffs, scale, peak_percentile) do
    # Compute absolute energy
    energy = Enum.map(detail_coeffs, &abs/1)

    # Robust statistics
    median_energy = median(energy)
    mad_energy = mad(energy, median_energy)

    # Robust normalization
    normalized = robust_normalize(energy, median_energy, mad_energy)

    # Peak detection
    threshold = percentile(normalized, peak_percentile)
    peaks = detect_peaks(normalized, threshold)

    %{
      scale: scale,
      energy: energy,
      normalized: normalized,
      peaks: peaks,
      statistics: %{
        median: median_energy,
        mad: mad_energy,
        peak_count: length(peaks)
      }
    }
  end

  defp robust_normalize(values, median_val, mad_val) do
    # Avoid division by zero
    scale = if mad_val > 1.0e-10, do: mad_val, else: 1.0

    Enum.map(values, fn val ->
      (val - median_val) / scale
    end)
  end

  # ============================================================================
  # Private Functions - Statistical Operations
  # ============================================================================

  defp median([]), do: 0.0

  defp median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)

    cond do
      rem(n, 2) == 1 ->
        # Odd number of elements
        Enum.at(sorted, div(n, 2))

      true ->
        # Even number of elements
        mid1 = Enum.at(sorted, div(n, 2) - 1)
        mid2 = Enum.at(sorted, div(n, 2))
        (mid1 + mid2) / 2.0
    end
  end

  defp mad(values, median_val) do
    deviations = Enum.map(values, fn val -> abs(val - median_val) end)
    median(deviations)
  end

  defp percentile(values, p) when p >= 0.0 and p <= 1.0 do
    if length(values) == 0 do
      0.0
    else
      sorted = Enum.sort(values)
      n = length(sorted)
      index = max(0, min(n - 1, round((n - 1) * p)))
      Enum.at(sorted, index)
    end
  end

  defp detect_peaks(values, threshold) do
    values
    |> Enum.with_index()
    |> Enum.filter(fn {val, _idx} -> val > threshold end)
    |> Enum.map(fn {_val, idx} -> idx end)
    |> filter_local_maxima(values)
  end

  defp filter_local_maxima(candidate_indices, values) do
    candidate_indices
    |> Enum.filter(fn idx ->
      val = Enum.at(values, idx)
      left_val = if idx > 0, do: Enum.at(values, idx - 1), else: 0.0
      right_val = if idx < length(values) - 1, do: Enum.at(values, idx + 1), else: 0.0

      val >= left_val and val >= right_val
    end)
  end

  # ============================================================================
  # Private Functions - Aggregate Features
  # ============================================================================

  defp compute_multiscale_consensus(scale_energies, tolerance) do
    # Find peaks that align across multiple scales
    if length(scale_energies) < 2 do
      0.0
    else
      # Get all peak positions across scales
      all_peaks =
        scale_energies
        |> Enum.flat_map(fn %{peaks: peaks, scale: scale} ->
          Enum.map(peaks, fn pos -> {scale, pos} end)
        end)

      # Group peaks by position (with tolerance)
      consensus_groups = group_peaks_by_position(all_peaks, tolerance)

      # Score based on multi-scale participation
      total_possible_scales = length(scale_energies)

      consensus_scores =
        consensus_groups
        |> Enum.map(fn group_peaks ->
          unique_scales = group_peaks |> Enum.map(fn {scale, _pos} -> scale end) |> Enum.uniq()
          length(unique_scales) / total_possible_scales
        end)

      if length(consensus_scores) > 0 do
        Enum.max(consensus_scores)
      else
        0.0
      end
    end
  end

  defp group_peaks_by_position(peaks, tolerance) do
    # Simple grouping by position proximity
    peaks
    |> Enum.group_by(fn {_scale, pos} -> div(pos, tolerance + 1) end)
    |> Map.values()
  end

  defp compute_persistence(scale_energies, _window) do
    # Measure how consistently peaks appear over time windows
    if length(scale_energies) == 0 do
      0.0
    else
      # For simplicity, compute based on peak density
      total_peaks = scale_energies |> Enum.map(&length(&1.peaks)) |> Enum.sum()
      total_possible = scale_energies |> Enum.map(&length(&1.energy)) |> Enum.sum()

      if total_possible > 0 do
        total_peaks / total_possible
      else
        0.0
      end
    end
  end

  defp compute_overall_strength(scale_energies) do
    if length(scale_energies) == 0 do
      0.0
    else
      # Weight lower scales more heavily (they contain weak signals)
      weighted_strengths =
        scale_energies
        |> Enum.with_index(1)
        |> Enum.map(fn {%{statistics: stats}, scale} ->
          weight = 1.0 / scale  # Lower scales get higher weight
          peak_density = stats.peak_count / max(1, length(scale_energies))
          weight * peak_density
        end)

      Enum.sum(weighted_strengths) / length(weighted_strengths)
    end
  end

  defp compute_entropy(scale_energies) do
    # Compute Shannon entropy of peak distribution across scales
    if length(scale_energies) == 0 do
      0.0
    else
      peak_counts = Enum.map(scale_energies, fn %{statistics: stats} -> stats.peak_count end)
      total_peaks = Enum.sum(peak_counts)

      if total_peaks == 0 do
        0.0
      else
        probabilities =
          peak_counts
          |> Enum.map(fn count -> count / total_peaks end)
          |> Enum.reject(fn p -> p == 0.0 end)

        -Enum.reduce(probabilities, 0.0, fn p, acc ->
          acc + p * :math.log2(p)
        end)
      end
    end
  end

  # ============================================================================
  # Private Functions - Turbulence Components
  # ============================================================================

  defp compute_variance_component(features) do
    # Compute variance of strength across scales
    if length(features.scale_energies) == 0 do
      0.0
    else
      strengths = Enum.map(features.scale_energies, fn %{statistics: stats} ->
        stats.peak_count / 10.0  # Normalize
      end)

      mean_strength = Enum.sum(strengths) / length(strengths)

      variance =
        strengths
        |> Enum.map(fn s -> (s - mean_strength) ** 2 end)
        |> Enum.sum()
        |> Kernel./(length(strengths))

      Float.round(:math.sqrt(variance), 4)
    end
  end

  defp estimate_flip_rate(features) do
    # Estimate rate of regime changes (simplified)
    # This would be better computed from actual decision history
    features.entropy * 0.1
  end
end