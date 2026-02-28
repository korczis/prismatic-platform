defmodule PrismaticBifurcation.Wavelet.DWT do
  @moduledoc """
  Daubechies Discrete Wavelet Transform for bifurcation detection.

  This module implements the Daubechies family of wavelets (db4, db6, db8) optimized
  for detecting weak signals, discontinuities, and regime changes that precede
  bifurcations in dynamical systems.

  ## Mathematical Foundation

  The Daubechies wavelets are a family of orthogonal wavelets characterized by:
  - Compact support (finite duration)
  - Maximum number of vanishing moments for given support width
  - Excellent time-frequency localization

  ## Bifurcation Detection Philosophy

  As described in the ChatGPT analysis:
  > "Daubechies DWT je prirozeny senzor bifurkaci, zlomu a latentnich prechodu"
  > "DWT rozklada signal na meritka zmeny, izoluje diskontinuity, impulsy, skoky"

  The detail coefficients at each scale capture different types of changes:
  - High-frequency details (level 1): Impulses, noise, rapid fluctuations
  - Mid-frequency details (levels 2-3): Structural changes, local transitions
  - Low-frequency details (levels 4+): Global trends, slow regime shifts

  Weak signals are local, low-energy structural changes that precede macroscopic
  transitions. DWT detail coefficients are natural weak signal sensors.

  ## Examples

      # Perform multi-level decomposition
      signal = [1.0, 2.0, 3.0, 2.5, 2.0, 1.5, 1.0, 0.5]
      {:ok, decomposition} = DWT.decompose(signal, :db4, levels: 3)

      # Analyze detail coefficients for weak signals
      {:ok, weak_signals} = DWT.analyze_weak_signals(decomposition)

  """

  @typedoc "Wavelet family type"
  @type wavelet_type :: :db4 | :db6 | :db8

  @typedoc "Single-level decomposition result"
  @type decomposition_level :: %{
          approximation: [float()],
          detail: [float()],
          level: pos_integer()
        }

  @typedoc "Multi-level decomposition result"
  @type decomposition :: %{
          original: [float()],
          levels: [decomposition_level()],
          final_approximation: [float()],
          wavelet: wavelet_type(),
          total_levels: pos_integer()
        }

  @typedoc "Wavelet filter coefficients"
  @type filter_coefficients :: %{
          low_pass: [float()],
          high_pass: [float()],
          low_pass_reconstruction: [float()],
          high_pass_reconstruction: [float()]
        }

  # ============================================================================
  # Daubechies Filter Coefficients
  # ============================================================================

  @doc """
  Get Daubechies wavelet filter coefficients.

  Returns decomposition (analysis) and reconstruction (synthesis) filters
  for the specified Daubechies wavelet.

  ## Wavelet Types

  - `:db4` (Daubechies-4): 8 coefficients, 4 vanishing moments
  - `:db6` (Daubechies-6): 12 coefficients, 6 vanishing moments
  - `:db8` (Daubechies-8): 16 coefficients, 8 vanishing moments

  Higher order wavelets provide better frequency resolution but worse
  time localization. For bifurcation detection, db4-db6 are often optimal.

  ## Examples

      iex> {:ok, filters} = PrismaticBifurcation.Wavelet.DWT.get_filters(:db4)
      iex> length(filters.low_pass)
      8

      iex> {:ok, filters} = PrismaticBifurcation.Wavelet.DWT.get_filters(:db6)
      iex> length(filters.low_pass)
      12

      iex> {:ok, filters} = PrismaticBifurcation.Wavelet.DWT.get_filters(:db8)
      iex> length(filters.low_pass)
      16

      iex> PrismaticBifurcation.Wavelet.DWT.get_filters(:db99)
      {:error, {:unknown_wavelet, :db99}}

      iex> {:ok, filters} = PrismaticBifurcation.Wavelet.DWT.get_filters(:db4)
      iex> energy = filters.low_pass |> Enum.map(&(&1 * &1)) |> Enum.sum()
      iex> abs(energy - 1.0) < 0.1
      true

  """
  @spec get_filters(wavelet_type()) :: {:ok, filter_coefficients()} | {:error, term()}
  def get_filters(:db4) do
    # Daubechies-4 coefficients (8 taps)
    # These are the orthonormal filter coefficients for db4
    h = [
      0.32580343,
      1.01094572,
      0.89220014,
      -0.03957503,
      -0.26450717,
      0.0436163,
      0.0465036,
      -0.01498699
    ]

    # Normalize to unit energy
    norm = :math.sqrt(Enum.sum(Enum.map(h, &(&1 * &1))))
    h_normalized = Enum.map(h, &(&1 / norm))

    # High-pass filter via quadrature mirror filter relationship
    g = quadrature_mirror_filter(h_normalized)

    {:ok,
     %{
       low_pass: h_normalized,
       high_pass: g,
       low_pass_reconstruction: Enum.reverse(h_normalized),
       high_pass_reconstruction: Enum.reverse(g)
     }}
  end

  def get_filters(:db6) do
    # Daubechies-6 coefficients (12 taps)
    h = [
      0.11154074,
      0.49462389,
      0.75113391,
      0.31525035,
      -0.22626469,
      -0.12976687,
      0.09750161,
      0.02752287,
      -0.03158203,
      0.0005538,
      0.00477725,
      -0.00107731
    ]

    norm = :math.sqrt(Enum.sum(Enum.map(h, &(&1 * &1))))
    h_normalized = Enum.map(h, &(&1 / norm))
    g = quadrature_mirror_filter(h_normalized)

    {:ok,
     %{
       low_pass: h_normalized,
       high_pass: g,
       low_pass_reconstruction: Enum.reverse(h_normalized),
       high_pass_reconstruction: Enum.reverse(g)
     }}
  end

  def get_filters(:db8) do
    # Daubechies-8 coefficients (16 taps)
    h = [
      0.05441584,
      0.31287159,
      0.67563074,
      0.58535469,
      -0.01582911,
      -0.28401554,
      0.00047248,
      0.12874743,
      -0.01736930,
      -0.04408826,
      0.01398102,
      0.00874609,
      -0.00487035,
      -0.00039174,
      0.00067545,
      -0.00011747
    ]

    norm = :math.sqrt(Enum.sum(Enum.map(h, &(&1 * &1))))
    h_normalized = Enum.map(h, &(&1 / norm))
    g = quadrature_mirror_filter(h_normalized)

    {:ok,
     %{
       low_pass: h_normalized,
       high_pass: g,
       low_pass_reconstruction: Enum.reverse(h_normalized),
       high_pass_reconstruction: Enum.reverse(g)
     }}
  end

  def get_filters(wavelet), do: {:error, {:unknown_wavelet, wavelet}}

  # Quadrature mirror filter: g[n] = (-1)^n * h[L-1-n]
  @spec quadrature_mirror_filter([float()]) :: [float()]
  defp quadrature_mirror_filter(h) do
    l = length(h)

    h
    |> Enum.reverse()
    |> Enum.with_index()
    |> Enum.map(fn {coeff, n} ->
      sign = if rem(l - 1 - n, 2) == 0, do: 1.0, else: -1.0
      sign * coeff
    end)
  end

  # ============================================================================
  # Forward DWT (Decomposition)
  # ============================================================================

  @doc """
  Perform multi-level Daubechies wavelet decomposition.

  Decomposes the input signal into approximation and detail coefficients
  at multiple resolution levels. Each level captures changes at different
  time scales, essential for multi-scale weak signal detection.

  ## Options

  - `:levels` - Number of decomposition levels (default: max possible)
  - `:boundary` - Boundary handling (:periodic, :symmetric, :zero_pad)

  ## Signal Requirements

  Signal length should be at least 2^levels for meaningful decomposition.
  The function will automatically adjust levels if signal is too short.

  ## Examples

      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 2)
      iex> decomp.wavelet
      :db4

      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 2)
      iex> decomp.total_levels
      2

      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 2)
      iex> length(decomp.levels)
      2

      iex> signal = for i <- 0..31, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 1)
      iex> hd(decomp.levels).level
      1

      iex> PrismaticBifurcation.Wavelet.DWT.decompose([], :db4)
      {:error, :empty_signal}

      iex> signal = for i <- 0..127, do: i * 1.0
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db6, levels: 3)
      iex> is_list(decomp.final_approximation)
      true

  """
  @spec decompose([float()], wavelet_type(), keyword()) ::
          {:ok, decomposition()} | {:error, term()}
  def decompose(signal, wavelet, opts \\ []) when is_list(signal) do
    with {:ok, filters} <- get_filters(wavelet),
         {:ok, validated_signal} <- validate_signal(signal),
         {:ok, max_levels} <- compute_max_levels(validated_signal, filters) do
      requested_levels = Keyword.get(opts, :levels, max_levels)
      levels = min(requested_levels, max_levels)
      boundary = Keyword.get(opts, :boundary, :periodic)

      if levels < 1 do
        {:error, :signal_too_short}
      else
        decomposition_levels = decompose_recursive(validated_signal, filters, levels, [], boundary)

        final_approx =
          case List.last(decomposition_levels) do
            %{approximation: approx} -> approx
            nil -> validated_signal
          end

        {:ok,
         %{
           original: validated_signal,
           levels: decomposition_levels,
           final_approximation: final_approx,
           wavelet: wavelet,
           total_levels: length(decomposition_levels)
         }}
      end
    end
  end

  @spec decompose_recursive([float()], filter_coefficients(), pos_integer(), list(), atom()) ::
          [decomposition_level()]
  defp decompose_recursive(_signal, _filters, 0, acc, _boundary), do: Enum.reverse(acc)

  defp decompose_recursive(signal, filters, levels_remaining, acc, boundary)
       when length(signal) >= length(filters.low_pass) do
    # Single-level decomposition
    {approximation, detail} = single_level_decomposition(signal, filters, boundary)

    level_result = %{
      approximation: approximation,
      detail: detail,
      level: length(acc) + 1
    }

    # Continue with approximation coefficients
    decompose_recursive(
      approximation,
      filters,
      levels_remaining - 1,
      [level_result | acc],
      boundary
    )
  end

  defp decompose_recursive(_signal, _filters, _levels, acc, _boundary), do: Enum.reverse(acc)

  @spec single_level_decomposition([float()], filter_coefficients(), atom()) ::
          {[float()], [float()]}
  defp single_level_decomposition(signal, filters, boundary) do
    # Apply boundary extension
    extended_signal = extend_signal(signal, length(filters.low_pass), boundary)

    # Convolve with low-pass and high-pass filters
    low_conv = convolve(extended_signal, filters.low_pass)
    high_conv = convolve(extended_signal, filters.high_pass)

    # Downsample by 2
    approximation = downsample(low_conv, 2)
    detail = downsample(high_conv, 2)

    {approximation, detail}
  end

  # ============================================================================
  # Inverse DWT (Reconstruction)
  # ============================================================================

  @doc """
  Reconstruct signal from wavelet decomposition.

  Performs the inverse DWT to reconstruct the original signal from its
  wavelet coefficients. Useful for signal denoising and modified
  reconstruction experiments.

  ## Examples

      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 2)
      iex> {:ok, reconstructed} = PrismaticBifurcation.Wavelet.DWT.reconstruct(decomp)
      iex> is_list(reconstructed)
      true

      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 2)
      iex> {:ok, reconstructed} = PrismaticBifurcation.Wavelet.DWT.reconstruct(decomp)
      iex> length(reconstructed) > 0
      true

      iex> signal = for i <- 0..31, do: i * 1.0
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 1)
      iex> {:ok, reconstructed} = PrismaticBifurcation.Wavelet.DWT.reconstruct(decomp)
      iex> length(reconstructed) > 0
      true

  """
  @spec reconstruct(decomposition()) :: {:ok, [float()]} | {:error, term()}
  def reconstruct(%{levels: [], final_approximation: approx}), do: {:ok, approx}

  def reconstruct(%{levels: levels, final_approximation: final_approx, wavelet: wavelet}) do
    with {:ok, filters} <- get_filters(wavelet) do
      # Reconstruct from coarsest level to finest
      reconstructed =
        levels
        |> Enum.reverse()
        |> Enum.reduce(final_approx, fn level, approx ->
          single_level_reconstruction(approx, level.detail, filters)
        end)

      {:ok, reconstructed}
    end
  end

  @spec single_level_reconstruction([float()], [float()], filter_coefficients()) :: [float()]
  defp single_level_reconstruction(approximation, detail, filters) do
    # Upsample by 2
    approx_up = upsample(approximation, 2)
    detail_up = upsample(detail, 2)

    # Convolve with reconstruction filters
    approx_conv = convolve(approx_up, filters.low_pass_reconstruction)
    detail_conv = convolve(detail_up, filters.high_pass_reconstruction)

    # Sum and trim to original length
    target_length = length(approximation) * 2

    Enum.zip(approx_conv, detail_conv)
    |> Enum.map(fn {a, d} -> a + d end)
    |> Enum.take(target_length)
  end

  # ============================================================================
  # Weak Signal Analysis
  # ============================================================================

  @doc """
  Analyze decomposition for weak signals.

  Identifies potential weak signals in the detail coefficients across all
  decomposition levels. Weak signals are characterized by:
  - Local energy concentration (not noise)
  - Temporal coherence across scales
  - Low absolute magnitude but significant relative to local context

  ## Detection Philosophy

  From the ChatGPT analysis:
  > "Weak signal = lokalni, nizkoenergeticka, strukturalni zmena, ktera predchazi
  >  makroskopickemu prechodu"

  The algorithm looks for:
  1. Local energy anomalies in detail coefficients
  2. Cross-scale correlation patterns
  3. Temporal clustering of anomalies

  ## Options

  - `:threshold_method` - Thresholding method (:universal, :adaptive, :bayesian)
  - `:min_persistence` - Minimum persistence across scales (default: 2)
  - `:energy_threshold` - Relative energy threshold (default: 0.1)

  ## Examples

      iex> step_signal = List.duplicate(0.0, 32) ++ List.duplicate(2.0, 32)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(step_signal, :db4, levels: 3)
      iex> {:ok, weak_signals} = PrismaticBifurcation.Wavelet.DWT.analyze_weak_signals(decomp)
      iex> is_list(weak_signals)
      true

      iex> step_signal = List.duplicate(0.0, 32) ++ List.duplicate(2.0, 32)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(step_signal, :db4, levels: 3)
      iex> {:ok, weak_signals} = PrismaticBifurcation.Wavelet.DWT.analyze_weak_signals(decomp, min_persistence: 1)
      iex> if length(weak_signals) > 0, do: Map.has_key?(hd(weak_signals), :location), else: true
      true

      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.05 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 4)
      iex> {:ok, signals_low} = PrismaticBifurcation.Wavelet.DWT.analyze_weak_signals(decomp, min_persistence: 1)
      iex> {:ok, signals_high} = PrismaticBifurcation.Wavelet.DWT.analyze_weak_signals(decomp, min_persistence: 3)
      iex> length(signals_low) >= length(signals_high)
      true

  """
  @spec analyze_weak_signals(decomposition(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def analyze_weak_signals(decomposition, opts \\ []) do
    threshold_method = Keyword.get(opts, :threshold_method, :adaptive)
    min_persistence = Keyword.get(opts, :min_persistence, 2)
    energy_threshold = Keyword.get(opts, :energy_threshold, 0.1)

    try do
      # Extract detail coefficients from all levels
      detail_analysis =
        decomposition.levels
        |> Enum.map(fn level ->
          analyze_detail_level(level.detail, level.level, threshold_method, energy_threshold)
        end)

      # Find cross-scale persistent patterns
      persistent_signals = find_persistent_signals(detail_analysis, min_persistence)

      # Classify signal types
      classified_signals =
        persistent_signals
        |> Enum.map(&classify_weak_signal(&1, decomposition))
        |> Enum.sort_by(& &1.strength, :desc)

      {:ok, classified_signals}
    rescue
      error -> {:error, {:weak_signal_analysis_failed, error}}
    end
  end

  @spec analyze_detail_level([float()], pos_integer(), atom(), float()) :: map()
  defp analyze_detail_level(detail, level, threshold_method, energy_threshold) do
    # Compute statistics
    mean = compute_mean(detail)
    std = compute_std(detail, mean)
    energy = compute_energy(detail)

    # Compute adaptive threshold
    threshold = compute_threshold(detail, threshold_method, std)

    # Find significant coefficients
    significant_indices =
      detail
      |> Enum.with_index()
      |> Enum.filter(fn {coeff, _idx} -> abs(coeff) > threshold end)
      |> Enum.filter(fn {coeff, _idx} -> coeff * coeff / energy > energy_threshold end)
      |> Enum.map(fn {coeff, idx} ->
        %{
          index: idx,
          value: coeff,
          relative_magnitude: abs(coeff) / (std + 1.0e-10),
          local_energy: coeff * coeff
        }
      end)

    %{
      level: level,
      mean: mean,
      std: std,
      energy: energy,
      threshold: threshold,
      significant_coefficients: significant_indices
    }
  end

  @spec compute_threshold([float()], atom(), float()) :: float()
  defp compute_threshold(detail, :universal, _std) do
    # Universal threshold (Donoho-Johnstone)
    n = length(detail)
    median_abs = detail |> Enum.map(&abs/1) |> median()
    sigma = median_abs / 0.6745
    sigma * :math.sqrt(2 * :math.log(n))
  end

  defp compute_threshold(_detail, :adaptive, std) do
    # Adaptive threshold based on local standard deviation
    2.0 * std
  end

  defp compute_threshold(detail, :bayesian, std) do
    # Bayesian threshold with shrinkage
    sigma_signal = max(std * std - 1.0, 0.0)
    bayes_factor = sigma_signal / (sigma_signal + 1.0)
    std * :math.sqrt(2 * :math.log(length(detail))) * (1 - bayes_factor)
  end

  @spec find_persistent_signals([map()], pos_integer()) :: [map()]
  defp find_persistent_signals(detail_analysis, min_persistence) do
    # Group signals by approximate time location (accounting for downsampling)
    all_signals =
      detail_analysis
      |> Enum.flat_map(fn level_analysis ->
        scale_factor = :math.pow(2, level_analysis.level - 1)

        Enum.map(level_analysis.significant_coefficients, fn coeff ->
          %{
            original_index: coeff.index,
            scaled_index: round(coeff.index * scale_factor),
            level: level_analysis.level,
            value: coeff.value,
            relative_magnitude: coeff.relative_magnitude
          }
        end)
      end)

    # Cluster by scaled index (allowing some tolerance)
    cluster_tolerance = 4

    all_signals
    |> Enum.group_by(fn sig -> div(sig.scaled_index, cluster_tolerance) end)
    |> Enum.filter(fn {_cluster, signals} ->
      unique_levels = signals |> Enum.map(& &1.level) |> Enum.uniq() |> length()
      unique_levels >= min_persistence
    end)
    |> Enum.map(fn {cluster_id, signals} ->
      %{
        cluster_id: cluster_id,
        location: Enum.map(signals, & &1.scaled_index) |> compute_mean() |> round(),
        levels: Enum.map(signals, & &1.level) |> Enum.uniq() |> Enum.sort(),
        persistence: signals |> Enum.map(& &1.level) |> Enum.uniq() |> length(),
        strength:
          (Enum.map(signals, & &1.relative_magnitude) |> Enum.sum()) / length(signals),
        max_magnitude: Enum.map(signals, &abs(&1.value)) |> Enum.max(),
        signals: signals
      }
    end)
  end

  @spec classify_weak_signal(map(), decomposition()) :: map()
  defp classify_weak_signal(signal_cluster, decomposition) do
    # Analyze signal characteristics across scales
    level_values =
      signal_cluster.signals
      |> Enum.map(fn s -> {s.level, s.value} end)
      |> Enum.into(%{})

    # Determine signal type based on scale behavior
    signal_type = determine_signal_type(level_values, decomposition.total_levels)

    Map.merge(signal_cluster, %{
      type: signal_type,
      confidence: compute_signal_confidence(signal_cluster, signal_type),
      bifurcation_relevance: compute_bifurcation_relevance(signal_cluster, signal_type)
    })
  end

  @spec determine_signal_type(map(), pos_integer()) :: atom()
  defp determine_signal_type(level_values, total_levels) do
    levels = Map.keys(level_values)

    # Analyze scale distribution
    min_level = Enum.min(levels)
    max_level = Enum.max(levels)

    # Analyze sign consistency
    values = Map.values(level_values)
    all_positive = Enum.all?(values, &(&1 > 0))
    all_negative = Enum.all?(values, &(&1 < 0))
    sign_consistent = all_positive or all_negative

    cond do
      # Impulse: Strong at high frequencies (low levels), weak at low frequencies
      min_level <= 2 and max_level <= div(total_levels, 2) + 1 ->
        :impulse

      # Step change: Present across all scales with consistent sign
      max_level - min_level >= div(total_levels, 2) and sign_consistent ->
        :step_change

      # Trend change: Strongest at low frequencies (high levels)
      min_level >= div(total_levels, 2) ->
        :trend_change

      # Oscillation onset: Present at mid-scales with alternating signs
      min_level >= 2 and max_level <= total_levels - 1 and not sign_consistent ->
        :oscillation_onset

      # Default: structural change
      true ->
        :structural_change
    end
  end

  @spec compute_signal_confidence(map(), atom()) :: float()
  defp compute_signal_confidence(signal_cluster, signal_type) do
    base_confidence = signal_cluster.persistence / 5.0

    type_factor =
      case signal_type do
        :step_change -> 1.2
        :trend_change -> 1.1
        :oscillation_onset -> 1.0
        :impulse -> 0.8
        :structural_change -> 0.9
      end

    strength_factor = min(signal_cluster.strength / 3.0, 1.0)

    confidence = base_confidence * type_factor * (0.5 + 0.5 * strength_factor)
    min(max(confidence, 0.0), 1.0)
  end

  @spec compute_bifurcation_relevance(map(), atom()) :: float()
  defp compute_bifurcation_relevance(signal_cluster, signal_type) do
    # Certain signal types are more relevant to bifurcation detection
    type_relevance =
      case signal_type do
        :oscillation_onset -> 0.95
        :step_change -> 0.85
        :trend_change -> 0.75
        :structural_change -> 0.70
        :impulse -> 0.40
      end

    # Persistence increases relevance
    persistence_factor = min(signal_cluster.persistence / 4.0, 1.0)

    # Cross-scale presence is strong indicator
    scale_spread = length(signal_cluster.levels)
    scale_factor = min(scale_spread / 3.0, 1.0)

    relevance = type_relevance * (0.3 + 0.4 * persistence_factor + 0.3 * scale_factor)
    min(max(relevance, 0.0), 1.0)
  end

  # ============================================================================
  # Multi-Scale Energy Analysis
  # ============================================================================

  @doc """
  Compute multi-scale energy distribution.

  Analyzes how signal energy is distributed across decomposition levels.
  Changes in energy distribution can indicate approaching bifurcations.

  ## Returns

  Map with:
  - `:level_energies` - Energy at each decomposition level
  - `:total_energy` - Total signal energy
  - `:energy_distribution` - Normalized energy per level
  - `:entropy` - Wavelet entropy (disorder measure)
  - `:dominant_scale` - Level with highest energy

  ## Examples

      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 4)
      iex> {:ok, energy} = PrismaticBifurcation.Wavelet.DWT.energy_analysis(decomp)
      iex> energy.total_energy > 0
      true

      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 4)
      iex> {:ok, energy} = PrismaticBifurcation.Wavelet.DWT.energy_analysis(decomp)
      iex> length(energy.level_energies) == 4
      true

      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 4)
      iex> {:ok, energy} = PrismaticBifurcation.Wavelet.DWT.energy_analysis(decomp)
      iex> energy.entropy >= 0
      true

      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 4)
      iex> {:ok, energy} = PrismaticBifurcation.Wavelet.DWT.energy_analysis(decomp)
      iex> is_integer(energy.dominant_scale)
      true

  """
  @spec energy_analysis(decomposition()) :: {:ok, map()} | {:error, term()}
  def energy_analysis(decomposition) do
    try do
      # Compute energy at each level
      level_energies =
        decomposition.levels
        |> Enum.map(fn level ->
          %{
            level: level.level,
            detail_energy: compute_energy(level.detail),
            approximation_energy: compute_energy(level.approximation)
          }
        end)

      # Final approximation energy
      final_energy = compute_energy(decomposition.final_approximation)

      # Total energy
      total_detail_energy = level_energies |> Enum.map(& &1.detail_energy) |> Enum.sum()
      total_energy = total_detail_energy + final_energy

      # Normalized distribution
      energy_distribution =
        level_energies
        |> Enum.map(fn le ->
          %{
            level: le.level,
            relative_energy: le.detail_energy / (total_energy + 1.0e-10)
          }
        end)

      # Wavelet entropy
      probs =
        energy_distribution
        |> Enum.map(& &1.relative_energy)
        |> Enum.filter(&(&1 > 0))

      entropy =
        probs
        |> Enum.map(fn p -> -p * :math.log2(p + 1.0e-10) end)
        |> Enum.sum()

      # Dominant scale
      dominant =
        energy_distribution
        |> Enum.max_by(& &1.relative_energy)

      {:ok,
       %{
         level_energies: level_energies,
         total_energy: total_energy,
         energy_distribution: energy_distribution,
         entropy: entropy,
         dominant_scale: dominant.level,
         approximation_energy: final_energy
       }}
    rescue
      error -> {:error, {:energy_analysis_failed, error}}
    end
  end

  @doc """
  Compute energy concentration measure.

  Measures how concentrated the signal energy is across scales.
  High concentration suggests deterministic structure, while
  uniform distribution suggests noise or chaos.

  Returns value in [0, 1] where:
  - 0 = uniform distribution (maximum entropy)
  - 1 = complete concentration at single scale

  ## Examples

      iex> signal = for i <- 0..255, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(signal, :db4, levels: 5)
      iex> {:ok, concentration} = PrismaticBifurcation.Wavelet.DWT.energy_concentration(decomp)
      iex> concentration >= 0.0 and concentration <= 1.0
      true

      iex> noisy_signal = for _ <- 1..256, do: :rand.uniform() - 0.5
      iex> {:ok, decomp} = PrismaticBifurcation.Wavelet.DWT.decompose(noisy_signal, :db4, levels: 5)
      iex> {:ok, concentration} = PrismaticBifurcation.Wavelet.DWT.energy_concentration(decomp)
      iex> concentration >= 0.0
      true

  """
  @spec energy_concentration(decomposition()) :: {:ok, float()} | {:error, term()}
  def energy_concentration(decomposition) do
    case energy_analysis(decomposition) do
      {:ok, analysis} ->
        max_entropy = :math.log2(length(analysis.energy_distribution))

        if max_entropy > 0 do
          {:ok, 1.0 - analysis.entropy / max_entropy}
        else
          {:ok, 1.0}
        end

      error ->
        error
    end
  end

  # ============================================================================
  # Temporal Event Processing
  # ============================================================================

  @doc """
  Process discrete temporal events for weak signal analysis.

  Converts a sequence of timestamped events into a signal suitable
  for wavelet analysis. This is essential for analyzing event-driven
  systems where bifurcations manifest as changes in event patterns.

  ## Event Format

  Events can be:
  - List of timestamps (DateTimes or integers)
  - List of `{timestamp, value}` tuples
  - List of maps with `:timestamp` and optional `:value` keys

  ## Options

  - `:resolution` - Time bin resolution in milliseconds (default: 1000)
  - `:aggregation` - How to aggregate multiple events (:count, :sum, :mean)
  - `:duration` - Total analysis duration (auto-computed if not specified)

  ## Examples

      iex> events = [1000, 2000, 3000, 4000, 5000]
      iex> {:ok, signal} = PrismaticBifurcation.Wavelet.DWT.events_to_signal(events, resolution: 1000)
      iex> is_list(signal)
      true

      iex> events = [1000, 2000, 3000, 4000, 5000]
      iex> {:ok, signal} = PrismaticBifurcation.Wavelet.DWT.events_to_signal(events, resolution: 1000)
      iex> length(signal) > 0
      true

      iex> events = [{1000, 1.0}, {2000, 2.0}, {3000, 3.0}]
      iex> {:ok, signal} = PrismaticBifurcation.Wavelet.DWT.events_to_signal(events, resolution: 1000, aggregation: :sum)
      iex> Enum.all?(signal, &is_float/1)
      true

      iex> PrismaticBifurcation.Wavelet.DWT.events_to_signal([])
      {:error, :empty_events}

      iex> events = [{0, 1.0}, {1000, 2.0}, {1000, 3.0}, {2000, 4.0}]
      iex> {:ok, signal} = PrismaticBifurcation.Wavelet.DWT.events_to_signal(events, resolution: 1000, aggregation: :count)
      iex> Enum.at(signal, 1) == 2.0
      true

  """
  @spec events_to_signal([map() | {term(), number()} | DateTime.t()], keyword()) ::
          {:ok, [float()]} | {:error, term()}
  def events_to_signal(events, opts \\ []) when is_list(events) do
    resolution = Keyword.get(opts, :resolution, 1000)
    aggregation = Keyword.get(opts, :aggregation, :count)

    try do
      # Normalize events to {timestamp_ms, value} format
      normalized =
        events
        |> Enum.map(&normalize_event/1)
        |> Enum.sort_by(fn {ts, _val} -> ts end)

      case normalized do
        [] ->
          {:error, :empty_events}

        [_ | _] ->
          {min_ts, _} = hd(normalized)
          {max_ts, _} = List.last(normalized)

          # Compute duration
          duration = Keyword.get(opts, :duration, max_ts - min_ts + resolution)
          num_bins = max(div(duration, resolution), 1)

          # Bin events
          bins = bin_events(normalized, min_ts, resolution, num_bins, aggregation)

          {:ok, bins}
      end
    rescue
      error -> {:error, {:event_conversion_failed, error}}
    end
  end

  @spec normalize_event(map() | {term(), number()} | DateTime.t()) :: {integer(), float()}
  defp normalize_event(%{timestamp: ts, value: val}) do
    {datetime_to_ms(ts), val * 1.0}
  end

  defp normalize_event(%{timestamp: ts}) do
    {datetime_to_ms(ts), 1.0}
  end

  defp normalize_event({ts, val}) when is_number(val) do
    {datetime_to_ms(ts), val * 1.0}
  end

  defp normalize_event(%DateTime{} = ts) do
    {datetime_to_ms(ts), 1.0}
  end

  defp normalize_event(ts) when is_integer(ts) do
    {ts, 1.0}
  end

  @spec datetime_to_ms(DateTime.t() | integer()) :: integer()
  defp datetime_to_ms(%DateTime{} = dt), do: DateTime.to_unix(dt, :millisecond)
  defp datetime_to_ms(ts) when is_integer(ts), do: ts

  @spec bin_events([{integer(), float()}], integer(), integer(), pos_integer(), atom()) ::
          [float()]
  defp bin_events(events, min_ts, resolution, num_bins, aggregation) do
    # Create bins
    bins =
      for bin_idx <- 0..(num_bins - 1), into: %{} do
        {bin_idx, []}
      end

    # Assign events to bins
    bins_with_events =
      Enum.reduce(events, bins, fn {ts, val}, acc ->
        bin_idx = min(div(ts - min_ts, resolution), num_bins - 1)
        Map.update(acc, bin_idx, [val], &[val | &1])
      end)

    # Aggregate
    for bin_idx <- 0..(num_bins - 1) do
      values = Map.get(bins_with_events, bin_idx, [])
      aggregate_bin(values, aggregation)
    end
  end

  @spec aggregate_bin([float()], atom()) :: float()
  defp aggregate_bin([], _aggregation), do: 0.0
  defp aggregate_bin(values, :count), do: length(values) * 1.0
  defp aggregate_bin(values, :sum), do: Enum.sum(values)

  defp aggregate_bin(values, :mean) do
    Enum.sum(values) / length(values)
  end

  # ============================================================================
  # Signal Processing Utilities
  # ============================================================================

  @spec validate_signal([float()]) :: {:ok, [float()]} | {:error, term()}
  defp validate_signal([]), do: {:error, :empty_signal}

  defp validate_signal(signal) do
    if Enum.all?(signal, &is_number/1) do
      {:ok, Enum.map(signal, &(&1 * 1.0))}
    else
      {:error, :non_numeric_signal}
    end
  end

  @spec compute_max_levels([float()], filter_coefficients()) :: {:ok, pos_integer()}
  defp compute_max_levels(signal, filters) do
    filter_len = length(filters.low_pass)
    n = length(signal)

    max_levels =
      if n > filter_len do
        floor(:math.log2(n / filter_len))
      else
        0
      end

    {:ok, max(max_levels, 1)}
  end

  @spec extend_signal([float()], pos_integer(), atom()) :: [float()]
  defp extend_signal(signal, filter_length, :periodic) do
    extension = filter_length - 1
    prefix = signal |> Enum.reverse() |> Enum.take(extension) |> Enum.reverse()
    suffix = Enum.take(signal, extension)
    prefix ++ signal ++ suffix
  end

  defp extend_signal(signal, filter_length, :symmetric) do
    extension = filter_length - 1
    prefix = signal |> Enum.take(extension) |> Enum.reverse()
    suffix = signal |> Enum.reverse() |> Enum.take(extension) |> Enum.reverse()
    prefix ++ signal ++ suffix
  end

  defp extend_signal(signal, filter_length, :zero_pad) do
    extension = filter_length - 1
    padding = List.duplicate(0.0, extension)
    padding ++ signal ++ padding
  end

  @spec convolve([float()], [float()]) :: [float()]
  defp convolve(signal, filter) do
    filter_len = length(filter)

    for i <- 0..(length(signal) - filter_len) do
      signal
      |> Enum.drop(i)
      |> Enum.take(filter_len)
      |> Enum.zip(filter)
      |> Enum.map(fn {s, f} -> s * f end)
      |> Enum.sum()
    end
  end

  @spec downsample([float()], pos_integer()) :: [float()]
  defp downsample(signal, factor) do
    signal
    |> Enum.with_index()
    |> Enum.filter(fn {_val, idx} -> rem(idx, factor) == 0 end)
    |> Enum.map(fn {val, _idx} -> val end)
  end

  @spec upsample([float()], pos_integer()) :: [float()]
  defp upsample(signal, factor) do
    signal
    |> Enum.flat_map(fn val ->
      [val | List.duplicate(0.0, factor - 1)]
    end)
  end

  @spec compute_mean([number()]) :: float()
  defp compute_mean([]), do: 0.0

  defp compute_mean(values) do
    Enum.sum(values) / length(values)
  end

  @spec compute_std([number()], float()) :: float()
  defp compute_std(values, _mean) when length(values) < 2, do: 0.0

  defp compute_std(values, mean) do
    variance =
      values
      |> Enum.map(fn v -> :math.pow(v - mean, 2) end)
      |> Enum.sum()
      |> Kernel./(length(values))

    :math.sqrt(variance)
  end

  @spec compute_energy([number()]) :: float()
  defp compute_energy(values) do
    values
    |> Enum.map(&(&1 * &1))
    |> Enum.sum()
  end

  @spec median([number()]) :: float()
  defp median([]), do: 0.0

  defp median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    mid = div(n, 2)

    if rem(n, 2) == 0 do
      (Enum.at(sorted, mid - 1) + Enum.at(sorted, mid)) / 2.0
    else
      Enum.at(sorted, mid) * 1.0
    end
  end
end
