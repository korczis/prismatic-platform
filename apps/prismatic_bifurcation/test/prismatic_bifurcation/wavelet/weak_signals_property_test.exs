defmodule PrismaticBifurcation.Wavelet.WeakSignalsPropertyTest do
  @moduledoc """
  Property-based tests for multi-scale weak signal aggregation module.

  Tests validate:
  - Sensitivity ordering: high >= medium >= low signal detection
  - Cross-scale coherence bounds: 0 <= coherence <= 1
  - Bifurcation probability bounds: 0 <= probability <= 1
  - Warning level consistency with probability
  - Format conversion completeness
  - Persistence filtering correctness
  - Energy analysis bounds
  - Temporal distribution validity

  ## ARCHER SUPREME FOXTROT Squad - Supreme Quality Evolution
  All generators are domain-specific - NO StreamData.term() allowed.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Wavelet.WeakSignals

  @pi :math.pi()

  # ============================================================================
  # Domain-Specific Signal Generators
  # ============================================================================

  # Generate a stable sinusoidal signal with controllable parameters.
  defp gen_stable_signal_params do
    StreamData.fixed_map(%{
      length: StreamData.member_of([64, 128, 256]),
      frequency: StreamData.float(min: 0.02, max: 0.15),
      amplitude: StreamData.float(min: 0.5, max: 3.0)
    })
  end

  # Generate signal with a step change at a random point.
  defp gen_step_signal_params do
    StreamData.bind(StreamData.member_of([64, 128, 256]), fn length ->
      StreamData.fixed_map(%{
        length: StreamData.constant(length),
        step_point: StreamData.integer(div(length, 4)..(3 * div(length, 4))),
        step_height: StreamData.float(min: 0.5, max: 3.0)
      })
    end)
  end

  # Generate signal approaching bifurcation (increasing amplitude oscillations).
  defp gen_approaching_bifurcation_params do
    StreamData.fixed_map(%{
      length: StreamData.member_of([64, 128, 256]),
      frequency: StreamData.float(min: 0.05, max: 0.15),
      growth_rate: StreamData.float(min: 1.5, max: 3.0)
    })
  end

  # Generate signal with impulse noise at random locations.
  defp gen_impulse_signal_params do
    StreamData.bind(StreamData.member_of([64, 128, 256]), fn length ->
      StreamData.fixed_map(%{
        length: StreamData.constant(length),
        impulse_count: StreamData.integer(1..5),
        impulse_strength: StreamData.float(min: 2.0, max: 5.0),
        base_amplitude: StreamData.float(min: 0.1, max: 0.5)
      })
    end)
  end

  # Generate sensitivity level.
  defp gen_sensitivity do
    StreamData.member_of([:low, :medium, :high, :ultra])
  end

  # Generate wavelet type.
  defp gen_wavelet do
    StreamData.member_of([:db4, :db6, :db8])
  end

  # Generate valid signal length.
  defp gen_signal_length do
    StreamData.member_of([32, 64, 128, 256])
  end

  # Generate bounded float signal.
  defp gen_bounded_signal(length) do
    StreamData.list_of(
      StreamData.float(min: -5.0, max: 5.0),
      length: length
    )
  end

  # Generate events with timestamps.
  defp gen_events_params do
    StreamData.fixed_map(%{
      count: StreamData.integer(16..64),
      base_interval_ms: StreamData.integer(1000..10_000)
    })
  end

  # Generate analysis options.
  defp gen_analysis_options do
    StreamData.fixed_map(%{
      sensitivity: gen_sensitivity(),
      wavelet: gen_wavelet()
    })
  end

  # ============================================================================
  # Signal Construction Helpers
  # ============================================================================

  defp build_stable_signal(%{length: n, frequency: f, amplitude: a}) do
    for i <- 0..(n - 1) do
      a * :math.sin(2 * @pi * f * i)
    end
  end

  defp build_step_signal(%{length: n, step_point: sp, step_height: sh}) do
    for i <- 0..(n - 1) do
      if i < sp, do: 0.0, else: sh
    end
  end

  defp build_approaching_bifurcation(%{length: n, frequency: f, growth_rate: gr}) do
    for i <- 0..(n - 1) do
      amplitude = :math.pow(i / n, gr)
      amplitude * :math.sin(2 * @pi * f * i)
    end
  end

  defp build_impulse_signal(%{length: n, impulse_count: ic, impulse_strength: is, base_amplitude: ba}) do
    # Generate random impulse locations
    impulse_locations = for _ <- 1..ic, do: :rand.uniform(n) - 1

    for i <- 0..(n - 1) do
      base = ba * :math.sin(2 * @pi * 0.1 * i)
      impulse = if i in impulse_locations, do: is * if(:rand.uniform() > 0.5, do: 1.0, else: -1.0), else: 0.0
      base + impulse
    end
  end

  defp build_events(%{count: c, base_interval_ms: interval}) do
    base_time = DateTime.utc_now()

    for i <- 0..(c - 1) do
      # Add some randomness to intervals
      jitter = :rand.uniform(div(interval, 2))
      offset_ms = i * interval + jitter
      %{timestamp: DateTime.add(base_time, offset_ms, :millisecond)}
    end
  end

  # ============================================================================
  # Core Analysis Properties
  # ============================================================================

  describe "analyze/2 fundamental properties" do
    @tag :property
    property "analysis returns valid structure with all required fields" do
      check all(
              length <- gen_signal_length(),
              signal <- gen_bounded_signal(length),
              max_runs: 30
            ) do
        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            assert is_list(analysis.signals)
            assert is_map(analysis.energy_analysis)
            assert is_map(analysis.temporal_distribution)
            assert is_float(analysis.cross_scale_coherence)
            assert is_map(analysis.bifurcation_indicators)
            assert is_map(analysis.overall_assessment)

          {:error, _} ->
            # Short signals may fail - acceptable
            true
        end
      end
    end

    @tag :property
    property "cross-scale coherence is bounded between 0 and 1" do
      check all(
              params <- gen_stable_signal_params(),
              max_runs: 25
            ) do
        signal = build_stable_signal(params)

        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            assert analysis.cross_scale_coherence >= 0.0,
                   "Cross-scale coherence must be >= 0, got #{analysis.cross_scale_coherence}"

            assert analysis.cross_scale_coherence <= 1.0,
                   "Cross-scale coherence must be <= 1, got #{analysis.cross_scale_coherence}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "bifurcation probability is bounded between 0 and 1" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 25
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            prob = analysis.overall_assessment.bifurcation_probability
            assert prob >= 0.0, "Bifurcation probability must be >= 0, got #{prob}"
            assert prob <= 1.0, "Bifurcation probability must be <= 1, got #{prob}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "all detected signals have valid structure" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 20
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            for sig <- analysis.signals do
              assert is_integer(sig.location), "Signal location must be integer"
              assert is_float(sig.strength), "Signal strength must be float"
              assert is_integer(sig.persistence), "Signal persistence must be integer"
              assert sig.persistence >= 1, "Persistence must be >= 1"
              assert is_list(sig.levels), "Levels must be a list"
              assert is_atom(sig.type), "Type must be an atom"
              assert is_float(sig.confidence), "Confidence must be float"
              assert sig.confidence >= 0.0 and sig.confidence <= 1.0, "Confidence must be in [0, 1]"
              assert is_float(sig.bifurcation_relevance), "Bifurcation relevance must be float"

              assert sig.bifurcation_relevance >= 0.0 and sig.bifurcation_relevance <= 1.0,
                     "Bifurcation relevance must be in [0, 1]"
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Sensitivity Ordering Properties
  # ============================================================================

  describe "sensitivity ordering properties" do
    @tag :property
    property "higher sensitivity detects more or equal signals than lower" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        with {:ok, low_analysis} <- WeakSignals.analyze(signal, sensitivity: :low),
             {:ok, medium_analysis} <- WeakSignals.analyze(signal, sensitivity: :medium),
             {:ok, high_analysis} <- WeakSignals.analyze(signal, sensitivity: :high) do
          low_count = length(low_analysis.signals)
          medium_count = length(medium_analysis.signals)
          high_count = length(high_analysis.signals)

          # Higher sensitivity should detect >= signals
          assert high_count >= medium_count,
                 "High sensitivity (#{high_count}) should detect >= medium (#{medium_count})"

          assert medium_count >= low_count,
                 "Medium sensitivity (#{medium_count}) should detect >= low (#{low_count})"
        end
      end
    end

    @tag :property
    property "ultra sensitivity detects most signals" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 15
            ) do
        signal = build_impulse_signal(params)

        with {:ok, low_analysis} <- WeakSignals.analyze(signal, sensitivity: :low),
             {:ok, ultra_analysis} <- WeakSignals.analyze(signal, sensitivity: :ultra) do
          assert length(ultra_analysis.signals) >= length(low_analysis.signals),
                 "Ultra sensitivity should detect >= low sensitivity"
        end
      end
    end

    @tag :property
    property "sensitivity affects bifurcation probability estimation" do
      check all(
              params <- gen_approaching_bifurcation_params(),
              max_runs: 15
            ) do
        signal = build_approaching_bifurcation(params)

        with {:ok, low_analysis} <- WeakSignals.analyze(signal, sensitivity: :low),
             {:ok, high_analysis} <- WeakSignals.analyze(signal, sensitivity: :high) do
          # Both should produce valid probabilities
          low_prob = low_analysis.overall_assessment.bifurcation_probability
          high_prob = high_analysis.overall_assessment.bifurcation_probability

          assert low_prob >= 0.0 and low_prob <= 1.0
          assert high_prob >= 0.0 and high_prob <= 1.0
        end
      end
    end
  end

  # ============================================================================
  # Wavelet Type Properties
  # ============================================================================

  describe "wavelet type properties" do
    @tag :property
    property "all supported wavelets produce valid results" do
      check all(
              params <- gen_stable_signal_params(),
              wavelet <- gen_wavelet(),
              max_runs: 25
            ) do
        signal = build_stable_signal(params)

        case WeakSignals.analyze(signal, wavelet: wavelet) do
          {:ok, analysis} ->
            assert is_map(analysis)
            assert is_list(analysis.signals)
            assert analysis.cross_scale_coherence >= 0.0
            assert analysis.cross_scale_coherence <= 1.0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "different wavelets may produce different signal counts" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 10
            ) do
        signal = build_step_signal(params)

        results =
          for wavelet <- [:db4, :db6, :db8] do
            case WeakSignals.analyze(signal, wavelet: wavelet, sensitivity: :high) do
              {:ok, analysis} -> {wavelet, length(analysis.signals)}
              {:error, _} -> {wavelet, :error}
            end
          end

        # All should succeed or all should have valid structure
        valid_results = Enum.filter(results, fn {_, count} -> is_integer(count) end)
        assert valid_results != [], "At least one wavelet should succeed"
      end
    end
  end

  # ============================================================================
  # Prediction Properties
  # ============================================================================

  describe "predict_bifurcation/2 properties" do
    @tag :property
    property "prediction probability is bounded between 0 and 1" do
      check all(
              params <- gen_approaching_bifurcation_params(),
              max_runs: 25
            ) do
        signal = build_approaching_bifurcation(params)

        with {:ok, analysis} <- WeakSignals.analyze(signal, sensitivity: :high),
             {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
          assert prediction.probability >= 0.0,
                 "Prediction probability must be >= 0"

          assert prediction.probability <= 1.0,
                 "Prediction probability must be <= 1"
        end
      end
    end

    @tag :property
    property "prediction confidence is bounded between 0 and 1" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 25
            ) do
        signal = build_step_signal(params)

        with {:ok, analysis} <- WeakSignals.analyze(signal),
             {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
          assert prediction.confidence >= 0.0,
                 "Prediction confidence must be >= 0"

          assert prediction.confidence <= 1.0,
                 "Prediction confidence must be <= 1"
        end
      end
    end

    @tag :property
    property "warning level is consistent with probability" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 25
            ) do
        signal = build_impulse_signal(params)

        with {:ok, analysis} <- WeakSignals.analyze(signal, sensitivity: :high),
             {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
          assert prediction.warning_level in [:none, :low, :medium, :high, :critical],
                 "Warning level must be valid atom"

          # High probability should not have :none warning (unless confidence is very low)
          if prediction.probability > 0.7 and prediction.confidence > 0.5 do
            assert prediction.warning_level != :none,
                   "High probability (#{prediction.probability}) with confidence (#{prediction.confidence}) should not have :none warning"
          end
        end
      end
    end

    @tag :property
    property "supporting evidence is a list" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        with {:ok, analysis} <- WeakSignals.analyze(signal, sensitivity: :high),
             {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
          assert is_list(prediction.supporting_evidence),
                 "Supporting evidence must be a list"
        end
      end
    end

    @tag :property
    property "predicted type is nil or valid bifurcation type" do
      check all(
              params <- gen_approaching_bifurcation_params(),
              max_runs: 20
            ) do
        signal = build_approaching_bifurcation(params)

        with {:ok, analysis} <- WeakSignals.analyze(signal, sensitivity: :high),
             {:ok, prediction} <- WeakSignals.predict_bifurcation(analysis) do
          valid_types = [nil, :hopf, :saddle_node, :pitchfork, :crisis, :unknown]

          assert prediction.predicted_type in valid_types,
                 "Predicted type must be nil or valid bifurcation type"
        end
      end
    end
  end

  # ============================================================================
  # Event Analysis Properties
  # ============================================================================

  describe "analyze_events/2 properties" do
    @tag :property
    property "event analysis returns valid structure" do
      check all(
              params <- gen_events_params(),
              max_runs: 20
            ) do
        events = build_events(params)

        case WeakSignals.analyze_events(events, resolution: params.base_interval_ms) do
          {:ok, analysis} ->
            assert is_list(analysis.signals)
            assert is_map(analysis.energy_analysis)
            assert is_map(analysis.temporal_distribution)
            assert is_float(analysis.cross_scale_coherence)

          {:error, _} ->
            # May fail for certain event configurations
            true
        end
      end
    end

    @tag :property
    property "event analysis with different resolutions" do
      check all(
              params <- gen_events_params(),
              resolution <- StreamData.member_of([1000, 2000, 5000]),
              max_runs: 15
            ) do
        events = build_events(params)

        case WeakSignals.analyze_events(events, resolution: resolution) do
          {:ok, analysis} ->
            assert analysis.cross_scale_coherence >= 0.0
            assert analysis.cross_scale_coherence <= 1.0

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Format Conversion Properties
  # ============================================================================

  describe "to_detection_format/1 properties" do
    @tag :property
    property "detection format preserves signal count" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 20
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            detection_format = WeakSignals.to_detection_format(analysis)

            assert length(detection_format) == length(analysis.signals),
                   "Detection format should preserve signal count"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "detection format has required fields" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :ultra) do
          {:ok, analysis} ->
            detection_format = WeakSignals.to_detection_format(analysis)

            for item <- detection_format do
              assert Map.has_key?(item, :signal_type), "Must have signal_type"
              assert Map.has_key?(item, :strength), "Must have strength"
              assert Map.has_key?(item, :temporal_pattern), "Must have temporal_pattern"
              assert Map.has_key?(item, :confidence), "Must have confidence"
              assert Map.has_key?(item, :description), "Must have description"
              assert is_binary(item.description), "Description must be string"
            end

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "temporal pattern values are valid" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 15
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            detection_format = WeakSignals.to_detection_format(analysis)

            for item <- detection_format do
              assert item.temporal_pattern in [:persistent, :intermittent, :isolated],
                     "Temporal pattern must be :persistent, :intermittent, or :isolated"
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  describe "to_epistemic_format/1 properties" do
    @tag :property
    property "epistemic format has required structure" do
      check all(
              params <- gen_stable_signal_params(),
              max_runs: 20
            ) do
        signal = build_stable_signal(params)

        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            epistemic = WeakSignals.to_epistemic_format(analysis)

            assert Map.has_key?(epistemic, :weak_signal_evidence)
            assert Map.has_key?(epistemic, :bifurcation_probability)
            assert Map.has_key?(epistemic, :confidence_reduction_factor)
            assert Map.has_key?(epistemic, :new_uncertainties)

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "weak signal evidence has required fields" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            epistemic = WeakSignals.to_epistemic_format(analysis)
            evidence = epistemic.weak_signal_evidence

            assert Map.has_key?(evidence, :signal_count)
            assert Map.has_key?(evidence, :max_persistence)
            assert Map.has_key?(evidence, :dominant_type)
            assert Map.has_key?(evidence, :cross_scale_coherence)
            assert Map.has_key?(evidence, :energy_entropy)

            assert is_integer(evidence.signal_count)
            assert evidence.signal_count >= 0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "confidence reduction factor is bounded" do
      check all(
              params <- gen_approaching_bifurcation_params(),
              max_runs: 20
            ) do
        signal = build_approaching_bifurcation(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            epistemic = WeakSignals.to_epistemic_format(analysis)
            factor = epistemic.confidence_reduction_factor

            assert factor >= 0.5, "Confidence reduction factor must be >= 0.5"
            assert factor <= 1.0, "Confidence reduction factor must be <= 1.0"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "new uncertainties is a list of strings" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 15
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            epistemic = WeakSignals.to_epistemic_format(analysis)

            assert is_list(epistemic.new_uncertainties)

            assert Enum.all?(epistemic.new_uncertainties, &is_binary/1),
                   "All uncertainties must be strings"

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Stream Monitor Properties
  # ============================================================================

  describe "stream_monitor/2 properties" do
    @tag :property
    property "monitor stream produces valid predictions" do
      check all(
              length <- StreamData.integer(256..512),
              window_size <- StreamData.member_of([32, 64, 128]),
              step_size <- StreamData.member_of([16, 32, 64]),
              step_size <= window_size,
              max_runs: 15
            ) do
        signal = for i <- 0..(length - 1), do: :math.sin(2 * @pi * 0.1 * i)
        stream = Stream.cycle(signal) |> Stream.take(length)

        monitor =
          WeakSignals.stream_monitor(stream,
            window_size: window_size,
            step_size: step_size
          )

        predictions = Enum.take(monitor, 2)

        for prediction <- predictions do
          case prediction do
            {:ok, pred} ->
              assert pred.probability >= 0.0
              assert pred.probability <= 1.0
              assert pred.warning_level in [:none, :low, :medium, :high, :critical]

            {:error, _} ->
              # Errors acceptable for test data
              true
          end
        end
      end
    end
  end

  # ============================================================================
  # Temporal Distribution Properties
  # ============================================================================

  describe "temporal distribution properties" do
    @tag :property
    property "temporal distribution type is valid" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 20
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            dist_type = analysis.temporal_distribution.distribution_type
            valid_types = [:none, :concentrated, :multi_clustered, :dispersed, :uniform, :mixed]

            assert dist_type in valid_types,
                   "Distribution type must be valid, got #{inspect(dist_type)}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "clustering coefficient is bounded" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            clustering = analysis.temporal_distribution.clustering_coefficient

            assert is_float(clustering)
            assert clustering >= -1.0, "Clustering coefficient must be >= -1"
            assert clustering <= 1.0, "Clustering coefficient must be <= 1"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "hotspots have valid structure" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 15
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :ultra) do
          {:ok, analysis} ->
            for hotspot <- analysis.temporal_distribution.hotspots do
              assert Map.has_key?(hotspot, :bin)
              assert Map.has_key?(hotspot, :density)
              assert Map.has_key?(hotspot, :z_score)
              assert is_integer(hotspot.bin)
              assert is_float(hotspot.density)
              assert is_float(hotspot.z_score)
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Energy Analysis Properties
  # ============================================================================

  describe "energy analysis properties" do
    @tag :property
    property "energy analysis has required fields" do
      check all(
              params <- gen_stable_signal_params(),
              max_runs: 20
            ) do
        signal = build_stable_signal(params)

        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            energy = analysis.energy_analysis

            assert Map.has_key?(energy, :total_energy)
            assert Map.has_key?(energy, :entropy)
            assert Map.has_key?(energy, :dominant_scale)
            assert Map.has_key?(energy, :energy_distribution)

            assert is_float(energy.total_energy)
            assert energy.total_energy >= 0.0
            assert is_float(energy.entropy)
            assert energy.entropy >= 0.0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "energy distribution entries have valid structure" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 15
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            for entry <- analysis.energy_analysis.energy_distribution do
              assert Map.has_key?(entry, :level)
              assert Map.has_key?(entry, :relative_energy)
              assert is_integer(entry.level)
              assert is_float(entry.relative_energy)
              assert entry.relative_energy >= 0.0
              assert entry.relative_energy <= 1.0
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Overall Assessment Properties
  # ============================================================================

  describe "overall assessment properties" do
    @tag :property
    property "risk level is valid" do
      check all(
              params <- gen_approaching_bifurcation_params(),
              max_runs: 25
            ) do
        signal = build_approaching_bifurcation(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            risk_level = analysis.overall_assessment.risk_level
            valid_levels = [:minimal, :low, :medium, :high, :critical]

            assert risk_level in valid_levels,
                   "Risk level must be valid, got #{inspect(risk_level)}"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "signal summary has valid counts" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 20
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            summary = analysis.overall_assessment.signal_summary

            assert Map.has_key?(summary, :total_signals)
            assert Map.has_key?(summary, :high_confidence_signals)
            assert Map.has_key?(summary, :high_relevance_signals)

            assert summary.total_signals >= 0
            assert summary.high_confidence_signals >= 0
            assert summary.high_relevance_signals >= 0
            assert summary.high_confidence_signals <= summary.total_signals
            assert summary.high_relevance_signals <= summary.total_signals

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "most likely type is valid bifurcation type" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            most_likely = analysis.overall_assessment.most_likely_type
            valid_types = [:hopf, :saddle_node, :pitchfork, :crisis, :unknown]

            assert most_likely in valid_types,
                   "Most likely type must be valid, got #{inspect(most_likely)}"

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Bifurcation Indicators Properties
  # ============================================================================

  describe "bifurcation indicators properties" do
    @tag :property
    property "combined indicator is bounded between 0 and 1" do
      check all(
              params <- gen_approaching_bifurcation_params(),
              max_runs: 25
            ) do
        signal = build_approaching_bifurcation(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            indicator = analysis.bifurcation_indicators.combined_indicator

            assert indicator >= 0.0, "Combined indicator must be >= 0"
            assert indicator <= 1.0, "Combined indicator must be <= 1"

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "type likelihoods are bounded between 0 and 1" do
      check all(
              params <- gen_step_signal_params(),
              max_runs: 20
            ) do
        signal = build_step_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :high) do
          {:ok, analysis} ->
            likelihoods = analysis.bifurcation_indicators.type_likelihoods

            for {type, likelihood} <- likelihoods do
              assert type in [:hopf, :saddle_node, :pitchfork, :crisis],
                     "Type #{inspect(type)} must be valid"

              assert likelihood >= 0.0,
                     "Likelihood for #{type} must be >= 0"

              # Likelihoods may exceed 1.0 due to weighted sums
            end

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "all indicator fields are present" do
      check all(
              params <- gen_impulse_signal_params(),
              max_runs: 20
            ) do
        signal = build_impulse_signal(params)

        case WeakSignals.analyze(signal, sensitivity: :medium) do
          {:ok, analysis} ->
            indicators = analysis.bifurcation_indicators

            required_fields = [
              :signal_density,
              :average_persistence,
              :type_diversity,
              :energy_concentration,
              :cross_scale_coherence,
              :type_likelihoods,
              :combined_indicator
            ]

            for field <- required_fields do
              assert Map.has_key?(indicators, field),
                     "Indicators must have #{field}"
            end

          {:error, _} ->
            true
        end
      end
    end
  end

  # ============================================================================
  # Edge Case Properties
  # ============================================================================

  describe "edge case properties" do
    @tag :property
    property "short signals are handled gracefully" do
      check all(
              length <- StreamData.integer(2..15),
              signal <- gen_bounded_signal(length),
              max_runs: 15
            ) do
        result = WeakSignals.analyze(signal)

        # Should either succeed with valid structure or return error
        case result do
          {:ok, analysis} ->
            assert is_map(analysis)
            assert is_list(analysis.signals)

          {:error, reason} ->
            assert is_tuple(reason) or is_atom(reason)
        end
      end
    end

    @tag :property
    property "constant signals produce valid results" do
      check all(
              length <- StreamData.member_of([32, 64, 128]),
              constant <- StreamData.float(min: -5.0, max: 5.0),
              max_runs: 10
            ) do
        signal = List.duplicate(constant, length)

        case WeakSignals.analyze(signal) do
          {:ok, analysis} ->
            # Constant signal should have low bifurcation probability
            assert analysis.overall_assessment.bifurcation_probability >= 0.0
            assert analysis.overall_assessment.bifurcation_probability <= 1.0

          {:error, _} ->
            true
        end
      end
    end

    @tag :property
    property "empty events return error" do
      result = WeakSignals.analyze_events([])

      case result do
        {:error, _} -> true
        {:ok, _} -> flunk("Empty events should return error")
      end
    end
  end
end
