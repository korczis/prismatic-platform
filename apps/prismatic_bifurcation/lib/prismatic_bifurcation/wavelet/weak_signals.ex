defmodule PrismaticBifurcation.Wavelet.WeakSignals do
  @moduledoc """
  Multi-scale weak signal aggregation for bifurcation prediction.

  This module implements the weak signal detection and aggregation pipeline
  that connects Daubechies DWT analysis to the bifurcation detection system.
  It provides the bridge between raw wavelet analysis and epistemic evaluation.

  ## Theoretical Foundation

  From the ChatGPT analysis:
  > "Weak signal = lokalni, nizkoenergeticka, strukturalni zmena, ktera predchazi
  >  makroskopickemu prechodu"

  Weak signals have three critical properties:
  1. **Locality** - Concentrated in time, not global phenomena
  2. **Low Energy** - Small magnitude relative to dominant signal
  3. **Structural** - Represent real system changes, not noise

  The key insight: weak signals are NOT single-scale phenomena. They manifest
  differently at different time scales, and their cross-scale coherence
  distinguishes them from noise.

  ## Integration Architecture

  ```
  [ Raw temporal signals/events ]
              |
              v
  [ Daubechies DWT (dwt.ex) ]
              |
              v
  [ Weak signal aggregation (this module) ]
              |
              v
  [ Epistemic stability/bifurcation detection ]
              |
              v
  [ Decision Integrity Layer ]
  ```

  ## Examples

      # Full weak signal analysis pipeline
      alias PrismaticBifurcation.Wavelet.WeakSignals

      {:ok, analysis} = WeakSignals.analyze(
        signal,
        wavelet: :db4,
        levels: 5,
        sensitivity: :high
      )

      # Bifurcation prediction from weak signals
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :medium)
      iex> is_list(analysis.signals)
      true
      iex> is_map(analysis.energy_analysis)
      true
      iex> analysis.cross_scale_coherence >= 0.0 and analysis.cross_scale_coherence <= 1.0
      true

  """

  alias PrismaticBifurcation.Wavelet.DWT

  @typedoc "Weak signal detection result"
  @type weak_signal :: %{
          location: integer(),
          strength: float(),
          persistence: pos_integer(),
          levels: [pos_integer()],
          type: atom(),
          confidence: float(),
          bifurcation_relevance: float()
        }

  @typedoc "Aggregated weak signal analysis"
  @type analysis_result :: %{
          signals: [weak_signal()],
          energy_analysis: map(),
          temporal_distribution: map(),
          cross_scale_coherence: float(),
          bifurcation_indicators: map(),
          overall_assessment: map()
        }

  @typedoc "Bifurcation prediction result"
  @type bifurcation_prediction :: %{
          probability: float(),
          predicted_type: atom() | nil,
          confidence: float(),
          time_to_bifurcation: pos_integer() | :unknown,
          warning_level: :none | :low | :medium | :high | :critical,
          supporting_evidence: [map()]
        }

  @typedoc "Sensitivity level"
  @type sensitivity :: :low | :medium | :high | :ultra

  # ============================================================================
  # Main Analysis Pipeline
  # ============================================================================

  @doc """
  Perform comprehensive weak signal analysis on a time series.

  This is the main entry point for weak signal detection. It performs:
  1. DWT decomposition at multiple scales
  2. Weak signal detection in detail coefficients
  3. Cross-scale aggregation and persistence analysis
  4. Energy distribution analysis
  5. Bifurcation indicator computation

  ## Options

  - `:wavelet` - Wavelet type (:db4, :db6, :db8), default: :db4
  - `:levels` - Decomposition levels (default: auto-computed)
  - `:sensitivity` - Detection sensitivity (:low, :medium, :high, :ultra)
  - `:min_persistence` - Minimum cross-scale persistence (default: 2)
  - `:energy_threshold` - Relative energy threshold (default: based on sensitivity)

  ## Examples

      signal = generate_signal_with_weak_transition(1024)

      {:ok, analysis} = WeakSignals.analyze(signal,
        wavelet: :db4,
        levels: 5,
        sensitivity: :high
      )

      IO.inspect(analysis.signals, label: "Detected weak signals")
      IO.inspect(analysis.bifurcation_indicators, label: "Bifurcation indicators")

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Stable sinusoidal signal
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.05 * i)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, wavelet: :db4, sensitivity: :low)
      iex> is_map(analysis.bifurcation_indicators)
      true
      iex> Map.has_key?(analysis.bifurcation_indicators, :combined_indicator)
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Signal with step transition
      iex> signal = List.duplicate(0.0, 32) ++ List.duplicate(1.0, 32)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      iex> is_map(analysis.overall_assessment)
      true
      iex> analysis.overall_assessment.risk_level in [:minimal, :low, :medium, :high, :critical]
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Different wavelet types produce valid results
      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i) + 0.1 * :rand.uniform()
      iex> {:ok, db4_analysis} = WeakSignals.analyze(signal, wavelet: :db4)
      iex> {:ok, db6_analysis} = WeakSignals.analyze(signal, wavelet: :db6)
      iex> is_map(db4_analysis) and is_map(db6_analysis)
      true

  """
  @spec analyze([float()], keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze(signal, opts \\ []) when is_list(signal) do
    wavelet = Keyword.get(opts, :wavelet, :db4)
    sensitivity = Keyword.get(opts, :sensitivity, :medium)

    # Get sensitivity-based parameters
    params = sensitivity_parameters(sensitivity)
    levels = Keyword.get(opts, :levels, params.default_levels)
    min_persistence = Keyword.get(opts, :min_persistence, params.min_persistence)
    energy_threshold = Keyword.get(opts, :energy_threshold, params.energy_threshold)

    with {:ok, decomposition} <- DWT.decompose(signal, wavelet, levels: levels),
         {:ok, weak_signals} <-
           DWT.analyze_weak_signals(decomposition,
             min_persistence: min_persistence,
             energy_threshold: energy_threshold
           ),
         {:ok, energy_analysis} <- DWT.energy_analysis(decomposition) do
      # Compute temporal distribution of signals
      temporal_distribution = compute_temporal_distribution(weak_signals, length(signal))

      # Compute cross-scale coherence
      cross_scale_coherence = compute_cross_scale_coherence(weak_signals, decomposition)

      # Compute bifurcation indicators
      bifurcation_indicators =
        compute_bifurcation_indicators(
          weak_signals,
          energy_analysis,
          cross_scale_coherence,
          sensitivity
        )

      # Overall assessment
      overall_assessment =
        compute_overall_assessment(
          weak_signals,
          bifurcation_indicators,
          cross_scale_coherence
        )

      {:ok,
       %{
         signals: weak_signals,
         energy_analysis: energy_analysis,
         temporal_distribution: temporal_distribution,
         cross_scale_coherence: cross_scale_coherence,
         bifurcation_indicators: bifurcation_indicators,
         overall_assessment: overall_assessment
       }}
    end
  end

  @doc """
  Analyze discrete temporal events for weak signals.

  Converts event sequences to time series and performs weak signal analysis.
  Essential for event-driven systems where bifurcations manifest as changes
  in event timing patterns.

  ## Options

  All options from `analyze/2` plus:
  - `:resolution` - Time bin resolution in milliseconds (default: 1000)
  - `:aggregation` - Event aggregation method (:count, :sum, :mean)

  ## Examples

      events = [
        %{timestamp: ~U[2024-01-01 10:00:00Z]},
        %{timestamp: ~U[2024-01-01 10:00:05Z]},
        # ... more events
      ]

      {:ok, analysis} = WeakSignals.analyze_events(events,
        resolution: 5000,
        sensitivity: :high
      )

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> base_time = DateTime.utc_now()
      iex> events = for i <- 0..31, do: %{timestamp: DateTime.add(base_time, i * 5, :second)}
      iex> {:ok, analysis} = WeakSignals.analyze_events(events, resolution: 5000, sensitivity: :medium)
      iex> is_list(analysis.signals)
      true
      iex> is_map(analysis.temporal_distribution)
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> base_time = DateTime.utc_now()
      iex> # Events with changing frequency pattern
      iex> events = for i <- 0..39 do
      ...>   interval = if i < 20, do: 10, else: 5
      ...>   %{timestamp: DateTime.add(base_time, i * interval, :second)}
      ...> end
      iex> {:ok, analysis} = WeakSignals.analyze_events(events, resolution: 5000, aggregation: :count)
      iex> is_float(analysis.cross_scale_coherence)
      true

  """
  @spec analyze_events([map()], keyword()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze_events(events, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 1000)
    aggregation = Keyword.get(opts, :aggregation, :count)

    with {:ok, signal} <-
           DWT.events_to_signal(events, resolution: resolution, aggregation: aggregation) do
      analyze(signal, opts)
    end
  end

  # ============================================================================
  # Bifurcation Prediction
  # ============================================================================

  @doc """
  Predict bifurcation from weak signal analysis.

  Uses aggregated weak signal patterns to estimate bifurcation probability,
  type, and time-to-occurrence. This is the primary output for the
  Decision Integrity Layer.

  ## Algorithm

  The prediction combines multiple indicators:
  1. Signal persistence and clustering patterns
  2. Energy distribution changes
  3. Cross-scale coherence
  4. Historical signal type patterns

  ## Examples

      {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      case prediction.warning_level do
        :critical -> trigger_emergency_response(prediction)
        :high -> escalate_monitoring(prediction)
        :medium -> increase_sampling_rate()
        _ -> continue_normal_operation()
      end

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.05 * i)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :medium)
      iex> {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
      iex> prediction.probability >= 0.0 and prediction.probability <= 1.0
      true
      iex> prediction.warning_level in [:none, :low, :medium, :high, :critical]
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Signal with oscillation onset pattern
      iex> signal = for i <- 0..127 do
      ...>   amplitude = (i / 127) * (i / 127)
      ...>   amplitude * :math.sin(2 * :math.pi() * 0.1 * i)
      ...> end
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      iex> {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
      iex> prediction.confidence >= 0.0 and prediction.confidence <= 1.0
      true
      iex> is_list(prediction.supporting_evidence)
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Stable signal should have low probability
      iex> signal = List.duplicate(1.0, 64)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :low)
      iex> {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)
      iex> prediction.warning_level in [:none, :low]
      true

  """
  @spec predict_bifurcation(analysis_result(), keyword()) ::
          {:ok, bifurcation_prediction()} | {:error, term()}
  def predict_bifurcation(analysis, opts \\ []) do
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.3)

    try do
      # Extract key indicators
      indicators = analysis.bifurcation_indicators
      signals = analysis.signals

      # Compute base probability from indicators
      base_probability = compute_base_probability(indicators)

      # Adjust for signal patterns
      signal_probability = compute_signal_probability(signals)

      # Combined probability with weighting
      combined_probability = 0.6 * base_probability + 0.4 * signal_probability

      # Predict bifurcation type from signal patterns
      predicted_type = predict_type_from_signals(signals, indicators)

      # Estimate time to bifurcation
      time_estimate = estimate_time_to_bifurcation(signals, analysis.temporal_distribution)

      # Compute confidence
      confidence = compute_prediction_confidence(analysis, combined_probability)

      # Determine warning level
      warning_level = determine_warning_level(combined_probability, confidence)

      # Collect supporting evidence
      evidence = collect_supporting_evidence(analysis, predicted_type)

      prediction =
        if combined_probability > confidence_threshold do
          %{
            probability: combined_probability,
            predicted_type: predicted_type,
            confidence: confidence,
            time_to_bifurcation: time_estimate,
            warning_level: warning_level,
            supporting_evidence: evidence
          }
        else
          %{
            probability: combined_probability,
            predicted_type: nil,
            confidence: confidence,
            time_to_bifurcation: :unknown,
            warning_level: :none,
            supporting_evidence: []
          }
        end

      {:ok, prediction}
    rescue
      error -> {:error, {:prediction_failed, error}}
    end
  end

  @doc """
  Monitor time series stream for bifurcation approach.

  Provides continuous monitoring capability with sliding window analysis.
  Returns updated predictions as new data arrives.

  ## Options

  - `:window_size` - Analysis window size (default: 256)
  - `:step_size` - Step size between analyses (default: 64)
  - All options from `analyze/2`

  ## Examples

      # Create monitor stream
      monitor_stream = WeakSignals.stream_monitor(data_stream,
        window_size: 512,
        sensitivity: :high
      )

      # Process predictions
      Enum.each(monitor_stream, fn
        {:ok, prediction} -> handle_prediction(prediction)
        {:error, reason} -> log_error(reason)
      end)

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Create a data stream of random values
      iex> data_stream = Stream.repeatedly(fn -> :rand.uniform() end) |> Stream.take(256)
      iex> monitor_stream = WeakSignals.stream_monitor(data_stream, window_size: 64, step_size: 32)
      iex> predictions = Enum.take(monitor_stream, 2)
      iex> length(predictions) > 0
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Stream with sinusoidal data
      iex> data = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> stream = Stream.cycle(data) |> Stream.take(512)
      iex> monitor = WeakSignals.stream_monitor(stream, window_size: 128, step_size: 64, sensitivity: :medium)
      iex> results = Enum.take(monitor, 3)
      iex> Enum.all?(results, fn r -> match?({:ok, _}, r) or match?({:error, _}, r) end)
      true

  """
  @spec stream_monitor(Enumerable.t(), keyword()) :: Enumerable.t()
  def stream_monitor(data_stream, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, 256)
    step_size = Keyword.get(opts, :step_size, 64)

    data_stream
    |> Stream.chunk_every(window_size, step_size, :discard)
    |> Stream.map(fn window ->
      with {:ok, analysis} <- analyze(window, opts),
           {:ok, prediction} <- predict_bifurcation(analysis, opts) do
        {:ok, prediction}
      end
    end)
  end

  # ============================================================================
  # Integration with Existing Bifurcation System
  # ============================================================================

  @doc """
  Convert weak signal analysis to Detection.ex compatible format.

  Transforms wavelet-based weak signals into the format expected by
  the existing Detection module for integration with the full
  bifurcation detection pipeline.

  ## Examples

      {:ok, analysis} = WeakSignals.analyze(signal)
      weak_signal_list = WeakSignals.to_detection_format(analysis)

      # Use with Detection module
      config = %{weak_signal_analysis: true}
      Detection.analyze(detector, time_series, config: config, external_weak_signals: weak_signal_list)

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Signal with step change to generate weak signals
      iex> signal = List.duplicate(0.0, 32) ++ [2.0, -2.0, 2.0] ++ List.duplicate(0.0, 29)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :ultra)
      iex> detection_format = WeakSignals.to_detection_format(analysis)
      iex> is_list(detection_format)
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Format structure verification
      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i) + (if i == 32, do: 3.0, else: 0.0)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      iex> detection_list = WeakSignals.to_detection_format(analysis)
      iex> Enum.all?(detection_list, fn item ->
      ...>   Map.has_key?(item, :signal_type) and
      ...>   Map.has_key?(item, :strength) and
      ...>   Map.has_key?(item, :temporal_pattern) and
      ...>   Map.has_key?(item, :confidence) and
      ...>   Map.has_key?(item, :description)
      ...> end)
      true

  """
  @spec to_detection_format(analysis_result()) :: [map()]
  def to_detection_format(analysis) do
    analysis.signals
    |> Enum.map(fn signal ->
      %{
        signal_type: signal.type,
        strength: signal.strength,
        temporal_pattern: temporal_pattern_from_persistence(signal),
        confidence: signal.confidence,
        description: generate_signal_description(signal)
      }
    end)
  end

  @doc """
  Convert to Epistemic.ex compatible interpretation shift data.

  Provides weak signal evidence in a format suitable for epistemic
  analysis of interpretation changes.

  ## Doctests

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> signal = for i <- 0..63, do: :math.sin(2 * :math.pi() * 0.1 * i)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :medium)
      iex> epistemic = WeakSignals.to_epistemic_format(analysis)
      iex> Map.has_key?(epistemic, :weak_signal_evidence)
      true
      iex> Map.has_key?(epistemic, :bifurcation_probability)
      true
      iex> Map.has_key?(epistemic, :confidence_reduction_factor)
      true
      iex> Map.has_key?(epistemic, :new_uncertainties)
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Epistemic evidence structure verification
      iex> signal = List.duplicate(0.0, 32) ++ List.duplicate(1.0, 32)
      iex> {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      iex> epistemic = WeakSignals.to_epistemic_format(analysis)
      iex> evidence = epistemic.weak_signal_evidence
      iex> is_integer(evidence.signal_count)
      true
      iex> is_integer(evidence.max_persistence) or evidence.max_persistence == 0
      true
      iex> is_float(evidence.cross_scale_coherence)
      true

      iex> alias PrismaticBifurcation.Wavelet.WeakSignals
      iex> # Confidence reduction factor bounds
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi() * 0.05 * i)
      iex> {:ok, analysis} = WeakSignals.analyze(signal)
      iex> epistemic = WeakSignals.to_epistemic_format(analysis)
      iex> epistemic.confidence_reduction_factor >= 0.5 and epistemic.confidence_reduction_factor <= 1.0
      true

  """
  @spec to_epistemic_format(analysis_result()) :: map()
  def to_epistemic_format(analysis) do
    %{
      weak_signal_evidence: %{
        signal_count: length(analysis.signals),
        max_persistence: max_persistence(analysis.signals),
        dominant_type: dominant_signal_type(analysis.signals),
        cross_scale_coherence: analysis.cross_scale_coherence,
        energy_entropy: analysis.energy_analysis.entropy
      },
      bifurcation_probability: analysis.overall_assessment.bifurcation_probability,
      confidence_reduction_factor:
        compute_confidence_reduction_factor(analysis.bifurcation_indicators),
      new_uncertainties: generate_uncertainties(analysis)
    }
  end

  # ============================================================================
  # Sensitivity Configuration
  # ============================================================================

  @spec sensitivity_parameters(sensitivity()) :: map()
  defp sensitivity_parameters(:low) do
    %{
      default_levels: 3,
      min_persistence: 3,
      energy_threshold: 0.15,
      probability_multiplier: 0.8
    }
  end

  defp sensitivity_parameters(:medium) do
    %{
      default_levels: 4,
      min_persistence: 2,
      energy_threshold: 0.10,
      probability_multiplier: 1.0
    }
  end

  defp sensitivity_parameters(:high) do
    %{
      default_levels: 5,
      min_persistence: 2,
      energy_threshold: 0.05,
      probability_multiplier: 1.2
    }
  end

  defp sensitivity_parameters(:ultra) do
    %{
      default_levels: 6,
      min_persistence: 1,
      energy_threshold: 0.02,
      probability_multiplier: 1.5
    }
  end

  # ============================================================================
  # Temporal Distribution Analysis
  # ============================================================================

  @spec compute_temporal_distribution([weak_signal()], pos_integer()) :: map()
  defp compute_temporal_distribution([], _signal_length) do
    %{
      distribution_type: :none,
      clustering_coefficient: 0.0,
      temporal_density: [],
      hotspots: []
    }
  end

  defp compute_temporal_distribution(signals, signal_length) do
    locations = Enum.map(signals, & &1.location)
    num_bins = max(div(signal_length, 32), 4)

    # Compute temporal density histogram
    temporal_density = compute_density_histogram(locations, signal_length, num_bins)

    # Identify hotspots (high-density regions)
    mean_density = Enum.sum(temporal_density) / length(temporal_density)
    std_density = compute_std(temporal_density, mean_density)

    hotspots =
      temporal_density
      |> Enum.with_index()
      |> Enum.filter(fn {density, _idx} -> density > mean_density + std_density end)
      |> Enum.map(fn {density, idx} ->
        %{
          bin: idx,
          density: density,
          z_score: (density - mean_density) / (std_density + 1.0e-10)
        }
      end)

    # Compute clustering coefficient
    clustering = compute_clustering_coefficient(locations, signal_length)

    # Determine distribution type
    distribution_type = classify_temporal_distribution(clustering, length(hotspots))

    %{
      distribution_type: distribution_type,
      clustering_coefficient: clustering,
      temporal_density: temporal_density,
      hotspots: hotspots,
      mean_density: mean_density,
      std_density: std_density
    }
  end

  @spec compute_density_histogram([integer()], pos_integer(), pos_integer()) :: [float()]
  defp compute_density_histogram(locations, signal_length, num_bins) do
    bin_size = max(div(signal_length, num_bins), 1)

    counts =
      locations
      |> Enum.map(fn loc -> min(div(loc, bin_size), num_bins - 1) end)
      |> Enum.frequencies()

    for bin_idx <- 0..(num_bins - 1) do
      Map.get(counts, bin_idx, 0) * 1.0
    end
  end

  @spec compute_clustering_coefficient([integer()], pos_integer()) :: float()
  defp compute_clustering_coefficient(locations, _signal_length) when length(locations) < 2 do
    0.0
  end

  defp compute_clustering_coefficient(locations, signal_length) do
    sorted = Enum.sort(locations)
    n = length(sorted)

    # Compute gaps between consecutive signals
    gaps =
      sorted
      |> Enum.chunk_every(2, 1, :discard)
      |> Enum.map(fn [a, b] -> b - a end)

    mean_gap = Enum.sum(gaps) / max(length(gaps), 1)
    expected_gap = signal_length / (n + 1)

    # Clustering coefficient: smaller gaps than expected = more clustering
    if expected_gap > 0 do
      coefficient = 1.0 - mean_gap / expected_gap
      max(min(coefficient, 1.0), -1.0)
    else
      0.0
    end
  end

  @spec classify_temporal_distribution(float(), pos_integer()) :: atom()
  defp classify_temporal_distribution(clustering, num_hotspots) do
    cond do
      clustering > 0.5 and num_hotspots <= 1 -> :concentrated
      clustering > 0.3 and num_hotspots > 1 -> :multi_clustered
      clustering < -0.3 -> :dispersed
      abs(clustering) < 0.3 and num_hotspots == 0 -> :uniform
      true -> :mixed
    end
  end

  # ============================================================================
  # Cross-Scale Coherence
  # ============================================================================

  @spec compute_cross_scale_coherence([weak_signal()], map()) :: float()
  defp compute_cross_scale_coherence([], _decomposition), do: 0.0

  defp compute_cross_scale_coherence(signals, decomposition) do
    total_levels = decomposition.total_levels

    # Compute how consistently signals appear across scales
    persistence_scores = Enum.map(signals, fn signal ->
      signal.persistence / total_levels
    end)

    # Average persistence across all signals
    avg_persistence =
      if length(persistence_scores) > 0 do
        Enum.sum(persistence_scores) / length(persistence_scores)
      else
        0.0
      end

    # Bonus for signals spanning wide scale range
    scale_spread_bonus =
      signals
      |> Enum.map(fn signal ->
        scale_range = Enum.max(signal.levels) - Enum.min(signal.levels)
        scale_range / (total_levels - 1 + 1)
      end)
      |> Enum.sum()
      |> Kernel./(max(length(signals), 1))

    coherence = 0.7 * avg_persistence + 0.3 * scale_spread_bonus
    min(max(coherence, 0.0), 1.0)
  end

  # ============================================================================
  # Bifurcation Indicators
  # ============================================================================

  @spec compute_bifurcation_indicators([weak_signal()], map(), float(), sensitivity()) :: map()
  defp compute_bifurcation_indicators(signals, energy_analysis, cross_scale_coherence, sensitivity) do
    params = sensitivity_parameters(sensitivity)

    # Signal-based indicators
    signal_density = length(signals) / 100.0
    avg_persistence = average_persistence(signals)
    type_diversity = count_unique_types(signals) / 5.0

    # Energy-based indicators
    energy_concentration =
      if energy_analysis.total_energy > 0 do
        1.0 - energy_analysis.entropy / :math.log2(length(energy_analysis.energy_distribution) + 1)
      else
        0.5
      end

    # Bifurcation type likelihood scores
    type_likelihoods = compute_type_likelihoods(signals)

    # Combined score
    combined_indicator =
      (0.25 * signal_density +
         0.25 * avg_persistence +
         0.20 * cross_scale_coherence +
         0.15 * energy_concentration +
         0.15 * type_diversity) *
        params.probability_multiplier

    %{
      signal_density: signal_density,
      average_persistence: avg_persistence,
      type_diversity: type_diversity,
      energy_concentration: energy_concentration,
      cross_scale_coherence: cross_scale_coherence,
      type_likelihoods: type_likelihoods,
      combined_indicator: min(combined_indicator, 1.0)
    }
  end

  @spec compute_type_likelihoods([weak_signal()]) :: map()
  defp compute_type_likelihoods(signals) do
    type_counts = Enum.frequencies_by(signals, & &1.type)
    total = max(length(signals), 1)

    # Map signal types to bifurcation types
    %{
      hopf:
        (Map.get(type_counts, :oscillation_onset, 0) / total * 0.9 +
           Map.get(type_counts, :structural_change, 0) / total * 0.3),
      saddle_node:
        (Map.get(type_counts, :step_change, 0) / total * 0.8 +
           Map.get(type_counts, :trend_change, 0) / total * 0.4),
      pitchfork:
        (Map.get(type_counts, :step_change, 0) / total * 0.5 +
           Map.get(type_counts, :structural_change, 0) / total * 0.5),
      crisis:
        (Map.get(type_counts, :impulse, 0) / total * 0.6 +
           Map.get(type_counts, :step_change, 0) / total * 0.4)
    }
  end

  @spec average_persistence([weak_signal()]) :: float()
  defp average_persistence([]), do: 0.0

  defp average_persistence(signals) do
    Enum.sum(Enum.map(signals, & &1.persistence)) / length(signals) / 5.0
  end

  @spec count_unique_types([weak_signal()]) :: pos_integer()
  defp count_unique_types(signals) do
    signals |> Enum.map(& &1.type) |> Enum.uniq() |> length()
  end

  # ============================================================================
  # Overall Assessment
  # ============================================================================

  @spec compute_overall_assessment([weak_signal()], map(), float()) :: map()
  defp compute_overall_assessment(signals, indicators, cross_scale_coherence) do
    bifurcation_probability = indicators.combined_indicator

    risk_level =
      cond do
        bifurcation_probability > 0.8 -> :critical
        bifurcation_probability > 0.6 -> :high
        bifurcation_probability > 0.4 -> :medium
        bifurcation_probability > 0.2 -> :low
        true -> :minimal
      end

    # Determine most likely bifurcation scenario
    most_likely_type =
      indicators.type_likelihoods
      |> Enum.max_by(fn {_type, likelihood} -> likelihood end, fn -> {:unknown, 0} end)
      |> elem(0)

    %{
      bifurcation_probability: bifurcation_probability,
      risk_level: risk_level,
      most_likely_type: most_likely_type,
      signal_summary: %{
        total_signals: length(signals),
        high_confidence_signals: Enum.count(signals, &(&1.confidence > 0.7)),
        high_relevance_signals: Enum.count(signals, &(&1.bifurcation_relevance > 0.7))
      },
      cross_scale_evidence: cross_scale_coherence > 0.5,
      action_recommended: bifurcation_probability > 0.4
    }
  end

  # ============================================================================
  # Prediction Helpers
  # ============================================================================

  @spec compute_base_probability(map()) :: float()
  defp compute_base_probability(indicators) do
    indicators.combined_indicator
  end

  @spec compute_signal_probability([weak_signal()]) :: float()
  defp compute_signal_probability([]), do: 0.0

  defp compute_signal_probability(signals) do
    # Weight signals by relevance and confidence
    weighted_sum =
      signals
      |> Enum.map(fn signal ->
        signal.bifurcation_relevance * signal.confidence
      end)
      |> Enum.sum()

    weighted_sum / (length(signals) + 1)
  end

  @spec predict_type_from_signals([weak_signal()], map()) :: atom() | nil
  defp predict_type_from_signals([], _indicators), do: nil

  defp predict_type_from_signals(_signals, indicators) do
    max_type =
      indicators.type_likelihoods
      |> Enum.max_by(fn {_type, likelihood} -> likelihood end, fn -> {nil, 0} end)

    case max_type do
      {type, likelihood} when likelihood > 0.3 -> type
      _ -> :unknown
    end
  end

  @spec estimate_time_to_bifurcation([weak_signal()], map()) :: pos_integer() | :unknown
  defp estimate_time_to_bifurcation([], _temporal), do: :unknown

  defp estimate_time_to_bifurcation(_signals, temporal_distribution) do
    case temporal_distribution.distribution_type do
      :concentrated ->
        # Signals are clustering - bifurcation may be imminent
        case temporal_distribution.hotspots do
          [hotspot | _] -> max(100 - hotspot.bin * 10, 10)
          [] -> :unknown
        end

      :multi_clustered ->
        # Multiple clusters suggest approaching transition
        50

      _ ->
        :unknown
    end
  end

  @spec compute_prediction_confidence(analysis_result(), float()) :: float()
  defp compute_prediction_confidence(analysis, probability) do
    # Confidence based on:
    # 1. Cross-scale coherence
    # 2. Number of supporting signals
    # 3. Probability magnitude (extreme values more confident)

    coherence_factor = analysis.cross_scale_coherence
    signal_factor = min(length(analysis.signals) / 10.0, 1.0)
    probability_factor = abs(probability - 0.5) * 2

    confidence = 0.4 * coherence_factor + 0.3 * signal_factor + 0.3 * probability_factor
    min(max(confidence, 0.0), 1.0)
  end

  @spec determine_warning_level(float(), float()) :: atom()
  defp determine_warning_level(probability, confidence) do
    effective_level = probability * (0.5 + 0.5 * confidence)

    cond do
      effective_level > 0.8 -> :critical
      effective_level > 0.6 -> :high
      effective_level > 0.4 -> :medium
      effective_level > 0.2 -> :low
      true -> :none
    end
  end

  @spec collect_supporting_evidence(analysis_result(), atom() | nil) :: [map()]
  defp collect_supporting_evidence(_analysis, nil), do: []

  defp collect_supporting_evidence(analysis, predicted_type) do
    # Collect relevant signals as evidence
    relevant_signals =
      analysis.signals
      |> Enum.filter(fn signal ->
        signal.bifurcation_relevance > 0.5 and
          signal_supports_type?(signal.type, predicted_type)
      end)
      |> Enum.take(5)
      |> Enum.map(fn signal ->
        %{
          type: :weak_signal,
          description: generate_signal_description(signal),
          strength: signal.strength,
          location: signal.location
        }
      end)

    # Add energy-based evidence
    energy_evidence = %{
      type: :energy_distribution,
      entropy: analysis.energy_analysis.entropy,
      dominant_scale: analysis.energy_analysis.dominant_scale
    }

    [energy_evidence | relevant_signals]
  end

  @spec signal_supports_type?(atom(), atom()) :: boolean()
  defp signal_supports_type?(:oscillation_onset, :hopf), do: true
  defp signal_supports_type?(:step_change, :saddle_node), do: true
  defp signal_supports_type?(:step_change, :pitchfork), do: true
  defp signal_supports_type?(:trend_change, :saddle_node), do: true
  defp signal_supports_type?(:impulse, :crisis), do: true
  defp signal_supports_type?(:structural_change, _), do: true
  defp signal_supports_type?(_, _), do: false

  # ============================================================================
  # Format Conversion Helpers
  # ============================================================================

  @spec temporal_pattern_from_persistence(weak_signal()) :: atom()
  defp temporal_pattern_from_persistence(signal) do
    cond do
      signal.persistence >= 4 -> :persistent
      signal.persistence >= 2 -> :intermittent
      true -> :isolated
    end
  end

  @spec generate_signal_description(weak_signal()) :: String.t()
  defp generate_signal_description(signal) do
    type_desc =
      case signal.type do
        :oscillation_onset -> "Oscillation onset detected"
        :step_change -> "Step change detected"
        :trend_change -> "Trend change detected"
        :impulse -> "Impulse detected"
        :structural_change -> "Structural change detected"
        _ -> "Unknown signal type"
      end

    "#{type_desc} at location #{signal.location} with #{signal.persistence}-scale persistence " <>
      "(strength: #{Float.round(signal.strength, 3)})"
  end

  @spec max_persistence([weak_signal()]) :: pos_integer()
  defp max_persistence([]), do: 0

  defp max_persistence(signals) do
    signals |> Enum.map(& &1.persistence) |> Enum.max()
  end

  @spec dominant_signal_type([weak_signal()]) :: atom()
  defp dominant_signal_type([]), do: :none

  defp dominant_signal_type(signals) do
    signals
    |> Enum.frequencies_by(& &1.type)
    |> Enum.max_by(fn {_type, count} -> count end, fn -> {:none, 0} end)
    |> elem(0)
  end

  @spec compute_confidence_reduction_factor(map()) :: float()
  defp compute_confidence_reduction_factor(indicators) do
    # High bifurcation indicators reduce epistemic confidence
    1.0 - indicators.combined_indicator * 0.5
  end

  @spec generate_uncertainties(analysis_result()) :: [String.t()]
  defp generate_uncertainties(analysis) do
    uncertainties = []

    uncertainties =
      if analysis.cross_scale_coherence > 0.5 do
        ["Cross-scale signal coherence suggests approaching regime change" | uncertainties]
      else
        uncertainties
      end

    uncertainties =
      if analysis.overall_assessment.bifurcation_probability > 0.5 do
        [
          "High bifurcation probability (#{Float.round(analysis.overall_assessment.bifurcation_probability * 100, 1)}%)"
          | uncertainties
        ]
      else
        uncertainties
      end

    uncertainties =
      if length(analysis.signals) > 5 do
        ["Multiple weak signals detected (#{length(analysis.signals)} signals)" | uncertainties]
      else
        uncertainties
      end

    uncertainties
  end

  # ============================================================================
  # Statistical Utilities
  # ============================================================================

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
end
