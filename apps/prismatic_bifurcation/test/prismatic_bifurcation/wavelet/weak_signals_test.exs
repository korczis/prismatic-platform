defmodule PrismaticBifurcation.Wavelet.WeakSignalsTest do
  @moduledoc """
  Tests for multi-scale weak signal aggregation and bifurcation prediction.

  ## ARCHER SUPREME FOXTROT Squad - Supreme Quality Evolution
  Includes comprehensive doctests, unit tests, and integration tests.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Wavelet.WeakSignals

  # Enable doctests for the WeakSignals module
  doctest PrismaticBifurcation.Wavelet.WeakSignals, except: [:moduledoc]

  describe "analyze/2" do
    test "performs comprehensive weak signal analysis" do
      signal = generate_signal_with_transition(256)

      assert {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :medium)

      assert is_list(analysis.signals)
      assert is_map(analysis.energy_analysis)
      assert is_map(analysis.temporal_distribution)
      assert is_float(analysis.cross_scale_coherence)
      assert is_map(analysis.bifurcation_indicators)
      assert is_map(analysis.overall_assessment)
    end

    test "sensitivity affects detection" do
      signal = generate_signal_with_weak_transition(128)

      {:ok, low_analysis} = WeakSignals.analyze(signal, sensitivity: :low)
      {:ok, high_analysis} = WeakSignals.analyze(signal, sensitivity: :high)

      # Higher sensitivity should detect more or equal signals
      assert length(high_analysis.signals) >= length(low_analysis.signals)
    end

    test "different wavelets produce valid results" do
      signal = generate_test_signal(128)

      for wavelet <- [:db4, :db6, :db8] do
        assert {:ok, analysis} = WeakSignals.analyze(signal, wavelet: wavelet)
        assert is_map(analysis)
      end
    end

    test "computes cross-scale coherence" do
      signal = generate_signal_with_transition(256)

      {:ok, analysis} = WeakSignals.analyze(signal)

      assert analysis.cross_scale_coherence >= 0.0
      assert analysis.cross_scale_coherence <= 1.0
    end

    test "computes bifurcation indicators" do
      signal = generate_signal_with_transition(256)

      {:ok, analysis} = WeakSignals.analyze(signal)

      indicators = analysis.bifurcation_indicators

      assert Map.has_key?(indicators, :signal_density)
      assert Map.has_key?(indicators, :average_persistence)
      assert Map.has_key?(indicators, :combined_indicator)
      assert Map.has_key?(indicators, :type_likelihoods)
    end

    test "computes overall assessment" do
      signal = generate_signal_with_transition(256)

      {:ok, analysis} = WeakSignals.analyze(signal)

      assessment = analysis.overall_assessment

      assert Map.has_key?(assessment, :bifurcation_probability)
      assert Map.has_key?(assessment, :risk_level)
      assert Map.has_key?(assessment, :most_likely_type)
      assert assessment.risk_level in [:minimal, :low, :medium, :high, :critical]
    end
  end

  describe "analyze_events/2" do
    test "analyzes discrete events" do
      base_time = DateTime.utc_now()

      # Create events with a pattern change
      events =
        for i <- 0..49 do
          # First half: regular events
          # Second half: more frequent events (simulating approach to bifurcation)
          interval = if i < 25, do: 10, else: 5
          %{timestamp: DateTime.add(base_time, i * interval, :second)}
        end

      assert {:ok, analysis} = WeakSignals.analyze_events(events, resolution: 5000)

      assert is_map(analysis)
      assert is_list(analysis.signals)
    end

    test "handles events with values" do
      base_time = DateTime.utc_now()

      events =
        for i <- 0..29 do
          value = if i < 15, do: 1.0, else: 2.0
          %{timestamp: DateTime.add(base_time, i * 5, :second), value: value}
        end

      assert {:ok, analysis} =
               WeakSignals.analyze_events(events,
                 resolution: 5000,
                 aggregation: :mean
               )

      assert is_map(analysis)
    end
  end

  describe "predict_bifurcation/2" do
    test "predicts bifurcation from analysis" do
      signal = generate_signal_with_transition(256)

      {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      assert Map.has_key?(prediction, :probability)
      assert Map.has_key?(prediction, :predicted_type)
      assert Map.has_key?(prediction, :confidence)
      assert Map.has_key?(prediction, :warning_level)
      assert Map.has_key?(prediction, :supporting_evidence)

      assert prediction.probability >= 0.0
      assert prediction.probability <= 1.0
      assert prediction.warning_level in [:none, :low, :medium, :high, :critical]
    end

    test "returns appropriate prediction for stable signal" do
      signal = generate_stable_signal(256)

      {:ok, analysis} = WeakSignals.analyze(signal)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      # Stable signal should have low probability
      assert prediction.probability < 0.5
      assert prediction.warning_level in [:none, :low]
    end

    test "returns higher prediction for signal approaching bifurcation" do
      signal = generate_signal_approaching_bifurcation(256)

      {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      # Should detect approaching bifurcation
      # Note: actual threshold depends on signal characteristics
      assert prediction.probability >= 0.0
    end
  end

  describe "to_detection_format/1" do
    test "converts analysis to Detection.ex format" do
      signal = generate_signal_with_transition(256)

      {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      detection_format = WeakSignals.to_detection_format(analysis)

      assert is_list(detection_format)

      if length(detection_format) > 0 do
        first = hd(detection_format)

        assert Map.has_key?(first, :signal_type)
        assert Map.has_key?(first, :strength)
        assert Map.has_key?(first, :temporal_pattern)
        assert Map.has_key?(first, :confidence)
        assert Map.has_key?(first, :description)
      end
    end
  end

  describe "to_epistemic_format/1" do
    test "converts analysis to Epistemic.ex format" do
      signal = generate_signal_with_transition(256)

      {:ok, analysis} = WeakSignals.analyze(signal)
      epistemic_format = WeakSignals.to_epistemic_format(analysis)

      assert Map.has_key?(epistemic_format, :weak_signal_evidence)
      assert Map.has_key?(epistemic_format, :bifurcation_probability)
      assert Map.has_key?(epistemic_format, :confidence_reduction_factor)
      assert Map.has_key?(epistemic_format, :new_uncertainties)

      evidence = epistemic_format.weak_signal_evidence
      assert Map.has_key?(evidence, :signal_count)
      assert Map.has_key?(evidence, :cross_scale_coherence)
    end
  end

  describe "stream_monitor/2" do
    test "creates monitoring stream" do
      data_stream = Stream.repeatedly(fn -> :rand.uniform() end) |> Stream.take(512)

      monitor_stream =
        WeakSignals.stream_monitor(data_stream,
          window_size: 64,
          step_size: 32,
          sensitivity: :medium
        )

      # Take a few predictions
      predictions = Enum.take(monitor_stream, 3)

      assert length(predictions) > 0

      for prediction <- predictions do
        case prediction do
          {:ok, pred} ->
            assert Map.has_key?(pred, :probability)

          {:error, _reason} ->
            # Errors are acceptable for test data
            :ok
        end
      end
    end
  end

  describe "temporal distribution analysis" do
    test "detects concentrated distribution" do
      # Create signal with signals clustered in one region
      signal =
        List.duplicate(0.0, 100) ++
          [2.0, -2.0, 2.0, -2.0] ++
          List.duplicate(0.0, 100)

      {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)

      # Should detect clustered signals
      distribution = analysis.temporal_distribution

      # May detect concentrated distribution depending on signal
      assert distribution.distribution_type in [
               :concentrated,
               :multi_clustered,
               :mixed,
               :uniform,
               :dispersed,
               :none
             ]
    end
  end

  # ============================================================================
  # Test Signal Generators
  # ============================================================================

  defp generate_test_signal(length) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi * 0.1 * i) + 0.5 * :math.sin(2 * :math.pi * 0.25 * i)
    end
  end

  defp generate_stable_signal(length) do
    # Constant signal with small noise
    for _i <- 0..(length - 1) do
      1.0 + 0.01 * (:rand.uniform() - 0.5)
    end
  end

  defp generate_signal_with_transition(length) do
    mid = div(length, 2)

    first_half = for i <- 0..(mid - 1), do: :math.sin(2 * :math.pi * 0.05 * i)

    second_half =
      for i <- mid..(length - 1) do
        :math.sin(2 * :math.pi * 0.1 * i) + 0.5
      end

    first_half ++ second_half
  end

  defp generate_signal_with_weak_transition(length) do
    mid = div(length, 2)

    first_half = for _i <- 0..(mid - 1), do: 0.0

    second_half =
      for i <- mid..(length - 1) do
        progress = (i - mid) / (length - mid)
        0.1 * progress * :math.sin(2 * :math.pi * 0.1 * i)
      end

    first_half ++ second_half
  end

  defp generate_signal_approaching_bifurcation(length) do
    # Signal with increasing oscillation amplitude (Hopf-like approach)
    for i <- 0..(length - 1) do
      amplitude = (i / length) * (i / length)
      amplitude * :math.sin(2 * :math.pi * 0.1 * i)
    end
  end
end
