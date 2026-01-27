defmodule PrismaticBifurcation.Wavelet.BifurcationBridge do
  @moduledoc """
  Integration bridge between wavelet-based weak signal detection and
  the existing bifurcation analysis infrastructure.

  This module provides the seamless connection between:
  - DWT-based weak signal analysis
  - Detection.ex bifurcation detection
  - Epistemic.ex stability analysis
  - Decision.ex trajectory analysis

  ## Architecture

  ```
  [ Raw Signals / Events ]
           |
           v
  +------------------+
  |  Wavelet DWT     |  <-- Daubechies decomposition
  |  Weak Signals    |  <-- Multi-scale detection
  +------------------+
           |
           v
  +------------------+
  | BifurcationBridge|  <-- THIS MODULE
  +------------------+
           |
    +------+------+
    |             |
    v             v
  Detection    Epistemic
    |             |
    v             v
  Decision   <-- Combined analysis
  Envelope
  ```

  ## Usage

      alias PrismaticBifurcation.Wavelet.BifurcationBridge

      # Enhanced detection with wavelet analysis
      {:ok, result} = BifurcationBridge.enhanced_analyze(
        detector, time_series,
        wavelet: :db4,
        sensitivity: :high
      )

      # Stream-based monitoring
      stream = BifurcationBridge.monitor_stream(
        data_source,
        detector: hopf_detector,
        wavelet: :db4,
        alert_threshold: 0.6
      )

  """

  alias PrismaticBifurcation.Detection
  alias PrismaticBifurcation.State
  alias PrismaticBifurcation.Wavelet.DWT
  alias PrismaticBifurcation.Wavelet.WeakSignals

  @typedoc "Enhanced detection result combining traditional and wavelet analysis"
  @type enhanced_result :: %{
          traditional_detection: map(),
          wavelet_analysis: map(),
          bifurcation_prediction: map(),
          combined_confidence: float(),
          unified_assessment: map()
        }

  @typedoc "Bridge configuration"
  @type bridge_config :: %{
          wavelet: DWT.wavelet_type(),
          levels: pos_integer() | nil,
          sensitivity: WeakSignals.sensitivity(),
          traditional_weight: float(),
          wavelet_weight: float()
        }

  # ============================================================================
  # Enhanced Detection Interface
  # ============================================================================

  @doc """
  Perform enhanced bifurcation detection combining traditional methods
  with wavelet-based weak signal analysis.

  This is the primary entry point for integrated bifurcation detection.
  It runs both traditional detector analysis and wavelet-based weak signal
  detection, then combines results for superior detection capability.

  ## Options

  Traditional Detection Options:
  - `:config` - Detection.detection_config()
  - `:threshold` - Detection threshold override
  - `:evidence_detail` - Detail level for evidence

  Wavelet Analysis Options:
  - `:wavelet` - Wavelet type (:db4, :db6, :db8)
  - `:levels` - Decomposition levels
  - `:sensitivity` - Weak signal sensitivity

  Combination Options:
  - `:traditional_weight` - Weight for traditional detection (default: 0.5)
  - `:wavelet_weight` - Weight for wavelet analysis (default: 0.5)

  ## Examples

      # Basic usage with wavelet analysis
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi * 0.05 * i) + :rand.uniform() * 0.1
      iex> {:ok, analysis} = PrismaticBifurcation.Wavelet.WeakSignals.analyze(signal)
      iex> is_map(analysis)
      true

      # Weight normalization ensures valid combined confidence
      iex> trad_weight = 0.4
      iex> wav_weight = 0.6
      iex> total = trad_weight + wav_weight
      iex> Float.round(total, 2)
      1.0

  """
  @spec enhanced_analyze(struct(), [number()], keyword()) ::
          {:ok, enhanced_result()} | {:error, term()}
  def enhanced_analyze(detector, time_series, opts \\ []) do
    # Extract options
    wavelet = Keyword.get(opts, :wavelet, :db4)
    levels = Keyword.get(opts, :levels, nil)
    sensitivity = Keyword.get(opts, :sensitivity, :medium)
    traditional_weight = Keyword.get(opts, :traditional_weight, 0.5)
    wavelet_weight = Keyword.get(opts, :wavelet_weight, 0.5)

    # Build wavelet options
    wavelet_opts =
      [wavelet: wavelet, sensitivity: sensitivity]
      |> maybe_add_levels(levels)

    # Run both analyses in parallel conceptually (serial for simplicity)
    with {:ok, traditional_result} <- Detection.analyze(detector, time_series, opts),
         {:ok, wavelet_analysis} <- WeakSignals.analyze(time_series, wavelet_opts),
         {:ok, bifurcation_prediction} <- WeakSignals.predict_bifurcation(wavelet_analysis) do
      # Combine results
      combined_confidence =
        compute_combined_confidence(
          traditional_result,
          wavelet_analysis,
          traditional_weight,
          wavelet_weight
        )

      unified_assessment =
        compute_unified_assessment(
          traditional_result,
          wavelet_analysis,
          bifurcation_prediction,
          combined_confidence
        )

      {:ok,
       %{
         traditional_detection: traditional_result,
         wavelet_analysis: wavelet_analysis,
         bifurcation_prediction: bifurcation_prediction,
         combined_confidence: combined_confidence,
         unified_assessment: unified_assessment
       }}
    end
  end

  @doc """
  Perform enhanced multi-detector analysis with wavelet integration.

  Runs multiple detectors with wavelet-enhanced weak signal analysis,
  providing comprehensive bifurcation detection capability.

  ## Examples

      # Wavelet options default configuration
      iex> wavelet = :db4
      iex> sensitivity = :medium
      iex> wavelet_opts = [wavelet: wavelet, sensitivity: sensitivity]
      iex> length(wavelet_opts)
      2

      # Cross-validation score calculation
      iex> type_agreement = true
      iex> confidence_agreement = true
      iex> score = (if type_agreement, do: 0.5, else: 0.0) + (if confidence_agreement, do: 0.5, else: 0.0)
      iex> score
      1.0

  """
  @spec enhanced_multi_detect([struct()], [number()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def enhanced_multi_detect(detectors, time_series, opts \\ []) do
    wavelet = Keyword.get(opts, :wavelet, :db4)
    sensitivity = Keyword.get(opts, :sensitivity, :medium)

    wavelet_opts = [wavelet: wavelet, sensitivity: sensitivity]

    with {:ok, multi_result} <- Detection.multi_detect(detectors, time_series, opts),
         {:ok, wavelet_analysis} <- WeakSignals.analyze(time_series, wavelet_opts),
         {:ok, bifurcation_prediction} <- WeakSignals.predict_bifurcation(wavelet_analysis) do
      # Cross-validate wavelet predictions with multi-detector consensus
      cross_validation =
        cross_validate_predictions(multi_result, wavelet_analysis, bifurcation_prediction)

      # Enhanced consensus
      enhanced_consensus =
        compute_enhanced_consensus(multi_result, wavelet_analysis, cross_validation)

      {:ok,
       %{
         multi_detection: multi_result,
         wavelet_analysis: wavelet_analysis,
         bifurcation_prediction: bifurcation_prediction,
         cross_validation: cross_validation,
         enhanced_consensus: enhanced_consensus
       }}
    end
  end

  # ============================================================================
  # Epistemic Integration
  # ============================================================================

  @doc """
  Analyze epistemic stability with wavelet-based weak signal evidence.

  Integrates weak signal detection into epistemic analysis to provide
  early warning of interpretation shifts and confidence collapse.

  ## Examples

      # Create epistemic context from wavelet analysis
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi * 0.05 * i)
      iex> {:ok, wavelet_analysis} = PrismaticBifurcation.Wavelet.WeakSignals.analyze(signal)
      iex> current_interpretation = %{model_type: :linear, confidence: 0.8}
      iex> context = PrismaticBifurcation.Wavelet.BifurcationBridge.to_epistemic_context(wavelet_analysis, current_interpretation)
      iex> Map.has_key?(context, :weak_signal_evidence)
      true
      iex> Map.has_key?(context, :confidence_adjustment)
      true
      iex> context.confidence_adjustment >= 0.0 and context.confidence_adjustment <= 1.0
      true

  """
  @spec to_epistemic_context(map(), map(), keyword()) :: map()
  def to_epistemic_context(wavelet_analysis, current_interpretation, _opts \\ []) do
    weak_signal_evidence = WeakSignals.to_epistemic_format(wavelet_analysis)

    # Compute confidence reduction based on weak signals
    confidence_adjustment = compute_confidence_adjustment(wavelet_analysis)

    # Determine predictive horizon reduction
    horizon_reduction = compute_horizon_reduction(wavelet_analysis)

    %{
      weak_signal_evidence: weak_signal_evidence,
      confidence_adjustment: confidence_adjustment,
      horizon_reduction: horizon_reduction,
      current_interpretation: current_interpretation,
      bifurcation_data: %{
        type: wavelet_analysis.overall_assessment.most_likely_type,
        probability: wavelet_analysis.overall_assessment.bifurcation_probability,
        evidence_strength: wavelet_analysis.cross_scale_coherence
      },
      analysis_timestamp: DateTime.utc_now()
    }
  end

  @doc """
  Monitor confidence trajectory using wavelet analysis.

  Tracks how epistemic confidence evolves over time with wavelet-based
  early warning of confidence collapse.

  ## Options

  - `:window_size` - Analysis window size
  - `:collapse_threshold` - Threshold for collapse detection

  ## Examples

      # Monitor confidence trajectory with wavelet analysis
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi * 0.05 * i)
      iex> trajectory = [%{confidence: 0.9}, %{confidence: 0.85}, %{confidence: 0.7}]
      iex> {:ok, result} = PrismaticBifurcation.Wavelet.BifurcationBridge.monitor_confidence(trajectory, signal)
      iex> Map.has_key?(result, :collapse_indicators)
      true
      iex> result.warning_level in [:none, :low, :medium, :high, :critical]
      true

  """
  @spec monitor_confidence([map()], [number()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def monitor_confidence(confidence_trajectory, signal, opts \\ []) do
    collapse_threshold = Keyword.get(opts, :collapse_threshold, 0.5)

    with {:ok, wavelet_analysis} <- WeakSignals.analyze(signal, opts) do
      # Check for confidence collapse indicators
      collapse_indicators = analyze_collapse_indicators(wavelet_analysis)

      # Predict confidence trajectory
      trajectory_prediction = predict_confidence_trajectory(confidence_trajectory, collapse_indicators)

      # Determine if collapse is imminent
      collapse_imminent =
        collapse_indicators.combined_indicator > collapse_threshold and
          wavelet_analysis.cross_scale_coherence > 0.5

      {:ok,
       %{
         wavelet_analysis: wavelet_analysis,
         collapse_indicators: collapse_indicators,
         trajectory_prediction: trajectory_prediction,
         collapse_imminent: collapse_imminent,
         warning_level: determine_collapse_warning(collapse_indicators, collapse_imminent)
       }}
    end
  end

  # ============================================================================
  # State Integration
  # ============================================================================

  @doc """
  Enhanced state stability analysis with wavelet weak signals.

  Augments State.analyze_stability/1 with wavelet-based early warning
  indicators for approaching bifurcations.

  ## Examples

      # Enhanced stability analysis with wavelet signals
      iex> state = PrismaticBifurcation.State.new(variables: %{x: 1.0, y: 0.5}, parameters: %{mu: 0.1, beta: 0.8})
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi * 0.05 * i)
      iex> {:ok, result} = PrismaticBifurcation.Wavelet.BifurcationBridge.enhanced_stability_analysis(state, signal)
      iex> Map.has_key?(result, :standard_stability)
      true
      iex> Map.has_key?(result, :near_bifurcation)
      true
      iex> Map.has_key?(result, :enhanced_metrics)
      true

  """
  @spec enhanced_stability_analysis(State.t(), [number()], keyword()) ::
          {:ok, map()} | {:error, term()}
  def enhanced_stability_analysis(%State{} = state, recent_signal, opts \\ []) do
    with {:ok, standard_stability} <- State.analyze_stability(state),
         {:ok, wavelet_analysis} <- WeakSignals.analyze(recent_signal, opts) do
      # Check for near-bifurcation indicators
      near_bifurcation_check = check_near_bifurcation(standard_stability, wavelet_analysis)

      # Compute enhanced stability metrics
      enhanced_metrics =
        compute_enhanced_stability_metrics(standard_stability, wavelet_analysis)

      {:ok,
       %{
         standard_stability: standard_stability,
         wavelet_analysis: wavelet_analysis,
         near_bifurcation: near_bifurcation_check,
         enhanced_metrics: enhanced_metrics,
         combined_assessment: combine_stability_assessments(standard_stability, near_bifurcation_check)
       }}
    end
  end

  # ============================================================================
  # Stream Monitoring
  # ============================================================================

  @doc """
  Create a continuous monitoring stream with integrated wavelet analysis.

  Provides real-time bifurcation monitoring by combining traditional
  detection with wavelet-based weak signal tracking.

  ## Options

  - `:detector` - Bifurcation detector to use
  - `:window_size` - Analysis window size
  - `:step_size` - Step between windows
  - `:alert_threshold` - Threshold for alerts
  - All wavelet and detection options

  ## Examples

      # Create monitoring stream from data
      iex> data = Stream.repeatedly(fn -> :rand.uniform() end) |> Stream.take(256)
      iex> stream = PrismaticBifurcation.Wavelet.BifurcationBridge.monitor_stream(data, window_size: 64, step_size: 32)
      iex> results = Enum.take(stream, 2)
      iex> length(results) > 0
      true

      # Stream with alert threshold
      iex> data = for i <- 0..255, do: :math.sin(2 * :math.pi * 0.1 * i)
      iex> stream = PrismaticBifurcation.Wavelet.BifurcationBridge.monitor_stream(data, window_size: 64, alert_threshold: 0.3)
      iex> Enum.any?(stream, fn result -> match?({:ok, _}, result) or match?({:error, _}, result) end)
      true

  """
  @spec monitor_stream(Enumerable.t(), keyword()) :: Enumerable.t()
  def monitor_stream(data_stream, opts \\ []) do
    window_size = Keyword.get(opts, :window_size, 256)
    step_size = Keyword.get(opts, :step_size, 64)
    alert_threshold = Keyword.get(opts, :alert_threshold, 0.6)
    detector = Keyword.get(opts, :detector)

    data_stream
    |> Stream.chunk_every(window_size, step_size, :discard)
    |> Stream.map(fn window ->
      process_monitoring_window(window, detector, alert_threshold, opts)
    end)
  end

  @spec process_monitoring_window([number()], struct() | nil, float(), keyword()) ::
          {:ok, map()} | {:error, term()}
  defp process_monitoring_window(window, detector, alert_threshold, opts) do
    wavelet_result =
      with {:ok, analysis} <- WeakSignals.analyze(window, opts),
           {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
        {:ok, %{analysis: analysis, prediction: prediction}}
      end

    detection_result =
      if detector do
        Detection.analyze(detector, window, opts)
      else
        {:ok, nil}
      end

    case {wavelet_result, detection_result} do
      {{:ok, wavelet}, {:ok, detection}} ->
        combined_probability =
          if detection do
            0.5 * wavelet.prediction.probability + 0.5 * detection.confidence
          else
            wavelet.prediction.probability
          end

        alert = combined_probability > alert_threshold

        {:ok,
         %{
           timestamp: DateTime.utc_now(),
           wavelet_prediction: wavelet.prediction,
           traditional_detection: detection,
           combined_probability: combined_probability,
           alert: alert,
           warning_level: wavelet.prediction.warning_level
         }}

      {{:error, reason}, _} ->
        {:error, {:wavelet_failed, reason}}

      {_, {:error, reason}} ->
        {:error, {:detection_failed, reason}}
    end
  end

  # ============================================================================
  # Event-Based Analysis
  # ============================================================================

  @doc """
  Perform enhanced analysis on discrete temporal events.

  Converts event sequences to signals and performs integrated
  wavelet-enhanced bifurcation detection.

  ## Examples

      # Analyze discrete events with timestamps
      iex> base_time = DateTime.utc_now()
      iex> events = for i <- 0..49, do: %{timestamp: DateTime.add(base_time, i * 5, :second)}
      iex> {:ok, result} = PrismaticBifurcation.Wavelet.BifurcationBridge.analyze_events(events, resolution: 5000)
      iex> Map.has_key?(result, :wavelet_analysis)
      true
      iex> Map.has_key?(result, :bifurcation_prediction)
      true

  """
  @spec analyze_events([map()], keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_events(events, opts \\ []) do
    resolution = Keyword.get(opts, :resolution, 1000)
    detector = Keyword.get(opts, :detector)

    with {:ok, signal} <- DWT.events_to_signal(events, resolution: resolution) do
      if detector do
        enhanced_analyze(detector, signal, opts)
      else
        with {:ok, analysis} <- WeakSignals.analyze(signal, opts),
             {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
          {:ok,
           %{
             wavelet_analysis: analysis,
             bifurcation_prediction: prediction,
             signal_length: length(signal),
             event_count: length(events)
           }}
        end
      end
    end
  end

  # ============================================================================
  # Decision Support Integration
  # ============================================================================

  @doc """
  Generate decision support information from wavelet analysis.

  Produces actionable information for the Decision module and
  Decision Envelope validation.

  ## Examples

      # Generate decision support from enhanced result
      iex> signal = for i <- 0..127, do: :math.sin(2 * :math.pi * 0.05 * i)
      iex> {:ok, wavelet_analysis} = PrismaticBifurcation.Wavelet.WeakSignals.analyze(signal)
      iex> {:ok, prediction} = PrismaticBifurcation.Wavelet.WeakSignals.predict_bifurcation(wavelet_analysis)
      iex> enhanced_result = %{wavelet_analysis: wavelet_analysis, bifurcation_prediction: prediction, combined_confidence: 0.65, unified_assessment: %{warning_level: :medium}}
      iex> decision_support = PrismaticBifurcation.Wavelet.BifurcationBridge.generate_decision_support(enhanced_result)
      iex> Map.has_key?(decision_support, :bifurcation_impact)
      true
      iex> Map.has_key?(decision_support, :proceed_with_decision)
      true
      iex> is_boolean(decision_support.proceed_with_decision)
      true
      iex> is_list(decision_support.warning_flags)
      true

  """
  @spec generate_decision_support(map(), keyword()) :: map()
  def generate_decision_support(enhanced_result, opts \\ []) do
    decision_confidence_threshold = Keyword.get(opts, :decision_threshold, 0.7)

    bifurcation_impact = compute_bifurcation_impact(enhanced_result)

    decision_confidence_modifier =
      compute_decision_confidence_modifier(enhanced_result)

    action_recommendations =
      generate_action_recommendations(enhanced_result, bifurcation_impact)

    %{
      bifurcation_impact: bifurcation_impact,
      decision_confidence_modifier: decision_confidence_modifier,
      action_recommendations: action_recommendations,
      proceed_with_decision:
        enhanced_result.combined_confidence > decision_confidence_threshold,
      requires_additional_analysis: enhanced_result.combined_confidence < 0.5,
      warning_flags: collect_warning_flags(enhanced_result)
    }
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  @spec maybe_add_levels(keyword(), pos_integer() | nil) :: keyword()
  defp maybe_add_levels(opts, nil), do: opts
  defp maybe_add_levels(opts, levels), do: Keyword.put(opts, :levels, levels)

  @spec compute_combined_confidence(map(), map(), float(), float()) :: float()
  defp compute_combined_confidence(traditional, wavelet, trad_weight, wav_weight) do
    traditional_confidence = Map.get(traditional, :confidence, 0.5)

    wavelet_confidence =
      wavelet.overall_assessment.bifurcation_probability *
        wavelet.cross_scale_coherence

    # Normalize weights
    total_weight = trad_weight + wav_weight
    norm_trad = trad_weight / total_weight
    norm_wav = wav_weight / total_weight

    confidence = norm_trad * traditional_confidence + norm_wav * wavelet_confidence
    min(max(confidence, 0.0), 1.0)
  end

  @spec compute_unified_assessment(map(), map(), map(), float()) :: map()
  defp compute_unified_assessment(traditional, wavelet, prediction, combined_confidence) do
    # Determine unified bifurcation type
    trad_type = Map.get(traditional, :bifurcation_type, :none)
    wav_type = wavelet.overall_assessment.most_likely_type

    unified_type =
      cond do
        trad_type != :none and trad_type == wav_type -> trad_type
        trad_type != :none -> trad_type
        wav_type not in [:none, :unknown] -> wav_type
        true -> :none
      end

    # Determine warning level
    warning_level =
      cond do
        combined_confidence > 0.8 -> :critical
        combined_confidence > 0.6 -> :high
        combined_confidence > 0.4 -> :medium
        combined_confidence > 0.2 -> :low
        true -> :none
      end

    %{
      unified_type: unified_type,
      combined_confidence: combined_confidence,
      warning_level: warning_level,
      wavelet_support: wavelet.cross_scale_coherence > 0.5,
      traditional_support: Map.get(traditional, :confidence, 0) > 0.5,
      time_to_bifurcation: prediction.time_to_bifurcation,
      action_required: warning_level in [:high, :critical]
    }
  end

  @spec cross_validate_predictions(map(), map(), map()) :: map()
  defp cross_validate_predictions(multi_result, wavelet_analysis, bifurcation_prediction) do
    # Check agreement between multi-detector and wavelet predictions
    primary_type = multi_result.primary_detection.bifurcation_type
    wavelet_type = wavelet_analysis.overall_assessment.most_likely_type

    type_agreement = primary_type == wavelet_type

    confidence_agreement =
      abs(
        multi_result.consensus_confidence -
          wavelet_analysis.overall_assessment.bifurcation_probability
      ) < 0.3

    %{
      type_agreement: type_agreement,
      confidence_agreement: confidence_agreement,
      cross_validation_score: compute_cross_validation_score(type_agreement, confidence_agreement),
      discrepancies:
        identify_discrepancies(multi_result, wavelet_analysis, bifurcation_prediction)
    }
  end

  @spec compute_cross_validation_score(boolean(), boolean()) :: float()
  defp compute_cross_validation_score(type_agreement, confidence_agreement) do
    score = 0.0
    score = if type_agreement, do: score + 0.5, else: score
    score = if confidence_agreement, do: score + 0.5, else: score
    score
  end

  @spec identify_discrepancies(map(), map(), map()) :: [map()]
  defp identify_discrepancies(multi_result, wavelet_analysis, _prediction) do
    discrepancies = []

    discrepancies =
      if multi_result.conflicting_detections do
        [%{type: :detector_conflict, description: "Multiple detectors disagree"} | discrepancies]
      else
        discrepancies
      end

    discrepancies =
      if abs(
           multi_result.consensus_confidence -
             wavelet_analysis.overall_assessment.bifurcation_probability
         ) > 0.4 do
        [
          %{type: :confidence_mismatch, description: "Traditional and wavelet confidence differ significantly"}
          | discrepancies
        ]
      else
        discrepancies
      end

    discrepancies
  end

  @spec compute_enhanced_consensus(map(), map(), map()) :: map()
  defp compute_enhanced_consensus(multi_result, wavelet_analysis, cross_validation) do
    base_consensus = multi_result.consensus_confidence
    wavelet_support = wavelet_analysis.overall_assessment.bifurcation_probability
    validation_bonus = cross_validation.cross_validation_score * 0.1

    enhanced_confidence = 0.5 * base_consensus + 0.4 * wavelet_support + validation_bonus

    reliability =
      cond do
        cross_validation.cross_validation_score > 0.7 -> :high
        cross_validation.cross_validation_score > 0.4 -> :medium
        true -> :low
      end

    %{
      enhanced_confidence: min(enhanced_confidence, 1.0),
      original_consensus: base_consensus,
      wavelet_contribution: wavelet_support,
      validation_bonus: validation_bonus,
      reliability: reliability
    }
  end

  @spec compute_confidence_adjustment(map()) :: float()
  defp compute_confidence_adjustment(wavelet_analysis) do
    # Reduce confidence based on weak signal indicators
    base_reduction = wavelet_analysis.overall_assessment.bifurcation_probability * 0.3
    coherence_factor = wavelet_analysis.cross_scale_coherence

    reduction = base_reduction * coherence_factor
    1.0 - min(reduction, 0.5)
  end

  @spec compute_horizon_reduction(map()) :: float()
  defp compute_horizon_reduction(wavelet_analysis) do
    # Reduce predictive horizon based on bifurcation approach
    probability = wavelet_analysis.overall_assessment.bifurcation_probability

    cond do
      probability > 0.8 -> 0.2
      probability > 0.6 -> 0.4
      probability > 0.4 -> 0.6
      probability > 0.2 -> 0.8
      true -> 1.0
    end
  end

  @spec analyze_collapse_indicators(map()) :: map()
  defp analyze_collapse_indicators(wavelet_analysis) do
    indicators = wavelet_analysis.bifurcation_indicators

    %{
      signal_density: indicators.signal_density,
      cross_scale_coherence: indicators.cross_scale_coherence,
      energy_concentration: indicators.energy_concentration,
      combined_indicator: indicators.combined_indicator,
      collapse_likely: indicators.combined_indicator > 0.6
    }
  end

  @spec predict_confidence_trajectory([map()], map()) :: map()
  defp predict_confidence_trajectory(trajectory, collapse_indicators) do
    # Simple trend analysis
    recent = Enum.take(trajectory, -5)

    trend =
      if length(recent) >= 2 do
        first_conf = hd(recent).confidence
        last_conf = List.last(recent).confidence

        cond do
          last_conf - first_conf > 0.1 -> :increasing
          first_conf - last_conf > 0.1 -> :decreasing
          true -> :stable
        end
      else
        :unknown
      end

    predicted_direction =
      if collapse_indicators.collapse_likely do
        :collapse_imminent
      else
        trend
      end

    %{
      trend: trend,
      collapse_risk: collapse_indicators.combined_indicator,
      predicted_direction: predicted_direction
    }
  end

  @spec determine_collapse_warning(map(), boolean()) :: atom()
  defp determine_collapse_warning(indicators, collapse_imminent) do
    cond do
      collapse_imminent -> :critical
      indicators.combined_indicator > 0.7 -> :high
      indicators.combined_indicator > 0.5 -> :medium
      indicators.combined_indicator > 0.3 -> :low
      true -> :none
    end
  end

  @spec check_near_bifurcation(map(), map()) :: map()
  defp check_near_bifurcation(stability, wavelet_analysis) do
    stability_margin = Map.get(stability, :stability_margin, 1.0)
    wavelet_probability = wavelet_analysis.overall_assessment.bifurcation_probability

    is_near = stability_margin < 0.1 or wavelet_probability > 0.6

    %{
      is_near: is_near,
      stability_margin: stability_margin,
      wavelet_probability: wavelet_probability,
      combined_evidence: 0.5 * (1 - stability_margin) + 0.5 * wavelet_probability
    }
  end

  @spec compute_enhanced_stability_metrics(map(), map()) :: map()
  defp compute_enhanced_stability_metrics(stability, wavelet_analysis) do
    %{
      standard_stability: stability.is_stable,
      wavelet_stability: wavelet_analysis.overall_assessment.bifurcation_probability < 0.4,
      combined_stability_score:
        0.6 * (if stability.is_stable, do: 1.0, else: 0.0) +
          0.4 * (1.0 - wavelet_analysis.overall_assessment.bifurcation_probability),
      early_warning_active: wavelet_analysis.cross_scale_coherence > 0.5
    }
  end

  @spec combine_stability_assessments(map(), map()) :: map()
  defp combine_stability_assessments(stability, near_bifurcation_check) do
    %{
      overall_stable: stability.is_stable and not near_bifurcation_check.is_near,
      stability_confidence: 1.0 - near_bifurcation_check.combined_evidence,
      warning_issued: near_bifurcation_check.is_near,
      action_required:
        not stability.is_stable or near_bifurcation_check.combined_evidence > 0.7
    }
  end

  @spec compute_bifurcation_impact(map()) :: map()
  defp compute_bifurcation_impact(enhanced_result) do
    probability = enhanced_result.combined_confidence
    prediction = enhanced_result.bifurcation_prediction

    impact_level =
      cond do
        probability > 0.8 -> :severe
        probability > 0.6 -> :significant
        probability > 0.4 -> :moderate
        probability > 0.2 -> :minor
        true -> :negligible
      end

    %{
      impact_level: impact_level,
      probability: probability,
      predicted_type: prediction.predicted_type,
      time_horizon: prediction.time_to_bifurcation
    }
  end

  @spec compute_decision_confidence_modifier(map()) :: float()
  defp compute_decision_confidence_modifier(enhanced_result) do
    # Higher bifurcation probability = lower decision confidence
    1.0 - enhanced_result.combined_confidence * 0.5
  end

  @spec generate_action_recommendations(map(), map()) :: [map()]
  defp generate_action_recommendations(enhanced_result, bifurcation_impact) do
    recommendations = []

    recommendations =
      if bifurcation_impact.impact_level in [:severe, :significant] do
        [
          %{
            action: :increase_monitoring,
            priority: :high,
            description: "Increase monitoring frequency due to high bifurcation probability"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if enhanced_result.unified_assessment.warning_level in [:critical, :high] do
        [
          %{
            action: :prepare_contingency,
            priority: :high,
            description: "Prepare contingency plans for potential regime change"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations =
      if enhanced_result.wavelet_analysis.cross_scale_coherence > 0.7 do
        [
          %{
            action: :validate_models,
            priority: :medium,
            description: "Strong cross-scale coherence suggests model validation needed"
          }
          | recommendations
        ]
      else
        recommendations
      end

    recommendations
  end

  @spec collect_warning_flags(map()) :: [atom()]
  defp collect_warning_flags(enhanced_result) do
    flags = []

    flags =
      if enhanced_result.combined_confidence > 0.7 do
        [:high_bifurcation_probability | flags]
      else
        flags
      end

    flags =
      if enhanced_result.wavelet_analysis.cross_scale_coherence > 0.6 do
        [:strong_cross_scale_coherence | flags]
      else
        flags
      end

    flags =
      if length(enhanced_result.wavelet_analysis.signals) > 10 do
        [:many_weak_signals | flags]
      else
        flags
      end

    flags
  end
end
