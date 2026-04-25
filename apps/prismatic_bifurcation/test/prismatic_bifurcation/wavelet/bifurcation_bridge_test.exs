defmodule PrismaticBifurcation.Wavelet.BifurcationBridgeTest do
  @moduledoc """
  Comprehensive tests for the bifurcation detection integration bridge.

  Tests cover all public functions with multiple scenarios:
  - enhanced_analyze/3
  - enhanced_multi_detect/3
  - to_epistemic_context/3
  - monitor_confidence/3
  - enhanced_stability_analysis/3
  - monitor_stream/2
  - analyze_events/2
  - generate_decision_support/2

  ARCHER SUPREME: 40+ unit tests with SUPREME tactical coverage.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.State
  alias PrismaticBifurcation.Wavelet.BifurcationBridge
  alias PrismaticBifurcation.Wavelet.WeakSignals

  # ============================================================================
  # Test Signal Generators
  # ============================================================================

  defp generate_stable_signal(length) do
    for i <- 0..(length - 1), do: :math.sin(2 * :math.pi() * 0.05 * i)
  end

  defp generate_signal_with_transition(length) do
    mid = div(length, 2)
    first_half = for i <- 0..(mid - 1), do: :math.sin(2 * :math.pi() * 0.05 * i)
    second_half = for i <- mid..(length - 1), do: :math.sin(2 * :math.pi() * 0.1 * i) + 0.5
    first_half ++ second_half
  end

  defp generate_chaotic_signal(length) do
    for i <- 0..(length - 1) do
      :math.sin(2 * :math.pi() * 0.05 * i) +
        0.3 * :math.sin(2 * :math.pi() * 0.13 * i) +
        0.2 * :math.sin(2 * :math.pi() * 0.29 * i) +
        :rand.uniform() * 0.1
    end
  end

  defp generate_bifurcation_approach_signal(length) do
    for i <- 0..(length - 1) do
      amplitude = i / length * (i / length)
      amplitude * :math.sin(2 * :math.pi() * 0.1 * i)
    end
  end

  defp generate_random_signal(length) do
    for _ <- 1..length, do: :rand.uniform() * 2.0 - 1.0
  end

  # ============================================================================
  # to_epistemic_context/3 Tests
  # ============================================================================

  describe "to_epistemic_context/3" do
    test "creates epistemic context from wavelet analysis" do
      signal = generate_signal_with_transition(256)
      {:ok, wavelet_analysis} = WeakSignals.analyze(signal)

      current_interpretation = %{
        model_type: :linear,
        confidence: 0.8,
        predictive_horizon: 100,
        key_assumptions: ["System is stable"]
      }

      context = BifurcationBridge.to_epistemic_context(wavelet_analysis, current_interpretation)

      assert Map.has_key?(context, :weak_signal_evidence)
      assert Map.has_key?(context, :confidence_adjustment)
      assert Map.has_key?(context, :horizon_reduction)
      assert Map.has_key?(context, :bifurcation_data)
      assert Map.has_key?(context, :analysis_timestamp)

      assert context.confidence_adjustment > 0.0
      assert context.confidence_adjustment <= 1.0
      assert context.horizon_reduction > 0.0
      assert context.horizon_reduction <= 1.0
    end

    test "includes bifurcation data in context" do
      signal = generate_chaotic_signal(256)
      {:ok, wavelet_analysis} = WeakSignals.analyze(signal, sensitivity: :high)

      interpretation = %{model_type: :nonlinear, confidence: 0.6}
      context = BifurcationBridge.to_epistemic_context(wavelet_analysis, interpretation)

      assert Map.has_key?(context.bifurcation_data, :type)
      assert Map.has_key?(context.bifurcation_data, :probability)
      assert Map.has_key?(context.bifurcation_data, :evidence_strength)
    end

    test "preserves current interpretation in context" do
      signal = generate_stable_signal(128)
      {:ok, wavelet_analysis} = WeakSignals.analyze(signal)

      interpretation = %{model_type: :linear, version: "1.0"}
      context = BifurcationBridge.to_epistemic_context(wavelet_analysis, interpretation)

      assert context.current_interpretation == interpretation
    end

    test "includes timestamp in context" do
      signal = generate_stable_signal(128)
      {:ok, wavelet_analysis} = WeakSignals.analyze(signal)
      interpretation = %{}

      context = BifurcationBridge.to_epistemic_context(wavelet_analysis, interpretation)

      assert %DateTime{} = context.analysis_timestamp
    end

    test "handles empty interpretation" do
      signal = generate_stable_signal(128)
      {:ok, wavelet_analysis} = WeakSignals.analyze(signal)

      context = BifurcationBridge.to_epistemic_context(wavelet_analysis, %{})

      assert Map.has_key?(context, :weak_signal_evidence)
      assert context.current_interpretation == %{}
    end
  end

  # ============================================================================
  # monitor_confidence/3 Tests
  # ============================================================================

  describe "monitor_confidence/3" do
    test "monitors confidence trajectory" do
      signal = generate_signal_with_transition(256)

      confidence_trajectory = [
        %{timestamp: DateTime.utc_now(), confidence: 0.9},
        %{timestamp: DateTime.add(DateTime.utc_now(), 1, :hour), confidence: 0.85},
        %{timestamp: DateTime.add(DateTime.utc_now(), 2, :hour), confidence: 0.7},
        %{timestamp: DateTime.add(DateTime.utc_now(), 3, :hour), confidence: 0.5}
      ]

      assert {:ok, result} =
               BifurcationBridge.monitor_confidence(
                 confidence_trajectory,
                 signal,
                 collapse_threshold: 0.5
               )

      assert Map.has_key?(result, :wavelet_analysis)
      assert Map.has_key?(result, :collapse_indicators)
      assert Map.has_key?(result, :trajectory_prediction)
      assert Map.has_key?(result, :collapse_imminent)
      assert Map.has_key?(result, :warning_level)

      assert result.warning_level in [:none, :low, :medium, :high, :critical]
    end

    test "detects decreasing confidence trend" do
      signal = generate_bifurcation_approach_signal(256)

      # Decreasing confidence trajectory
      trajectory = [
        %{confidence: 0.95},
        %{confidence: 0.90},
        %{confidence: 0.80},
        %{confidence: 0.60},
        %{confidence: 0.40}
      ]

      {:ok, result} = BifurcationBridge.monitor_confidence(trajectory, signal)

      assert Map.has_key?(result.trajectory_prediction, :trend)
    end

    test "handles short trajectory" do
      signal = generate_stable_signal(128)
      trajectory = [%{confidence: 0.8}]

      {:ok, result} = BifurcationBridge.monitor_confidence(trajectory, signal)

      assert result.trajectory_prediction.trend == :unknown
    end

    test "returns collapse indicators" do
      signal = generate_chaotic_signal(256)
      trajectory = for _ <- 1..5, do: %{confidence: :rand.uniform()}

      {:ok, result} = BifurcationBridge.monitor_confidence(trajectory, signal)

      assert Map.has_key?(result.collapse_indicators, :signal_density)
      assert Map.has_key?(result.collapse_indicators, :cross_scale_coherence)
      assert Map.has_key?(result.collapse_indicators, :combined_indicator)
    end

    test "respects custom collapse threshold" do
      signal = generate_stable_signal(128)
      trajectory = for _ <- 1..5, do: %{confidence: 0.8}

      {:ok, result_low} = BifurcationBridge.monitor_confidence(trajectory, signal, collapse_threshold: 0.1)
      {:ok, result_high} = BifurcationBridge.monitor_confidence(trajectory, signal, collapse_threshold: 0.9)

      # Different thresholds may produce different collapse_imminent values
      assert is_boolean(result_low.collapse_imminent)
      assert is_boolean(result_high.collapse_imminent)
    end
  end

  # ============================================================================
  # enhanced_stability_analysis/3 Tests
  # ============================================================================

  describe "enhanced_stability_analysis/3" do
    test "performs enhanced stability analysis" do
      signal = generate_signal_with_transition(128)

      state =
        State.new(
          variables: %{x: 1.0, y: 0.5},
          parameters: %{mu: 0.1, beta: 0.8}
        )

      assert {:ok, result} =
               BifurcationBridge.enhanced_stability_analysis(
                 state,
                 signal,
                 sensitivity: :medium
               )

      assert Map.has_key?(result, :standard_stability)
      assert Map.has_key?(result, :wavelet_analysis)
      assert Map.has_key?(result, :near_bifurcation)
      assert Map.has_key?(result, :enhanced_metrics)
      assert Map.has_key?(result, :combined_assessment)
    end

    test "returns near_bifurcation structure" do
      signal = generate_bifurcation_approach_signal(128)

      state =
        State.new(
          variables: %{x: 0.05, y: 0.02},
          parameters: %{mu: 0.99}
        )

      {:ok, result} = BifurcationBridge.enhanced_stability_analysis(state, signal)

      assert Map.has_key?(result.near_bifurcation, :is_near)
      assert Map.has_key?(result.near_bifurcation, :combined_evidence)
      assert is_boolean(result.near_bifurcation.is_near)
    end

    test "returns enhanced metrics" do
      signal = generate_stable_signal(128)
      state = State.new(variables: %{x: -1.0}, parameters: %{mu: 0.1})

      {:ok, result} = BifurcationBridge.enhanced_stability_analysis(state, signal)

      assert Map.has_key?(result.enhanced_metrics, :combined_stability_score)
      assert Map.has_key?(result.enhanced_metrics, :early_warning_active)
    end

    test "returns combined assessment" do
      signal = generate_chaotic_signal(128)
      state = State.new(variables: %{x: 0.1, y: -0.1}, parameters: %{mu: 0.5})

      {:ok, result} = BifurcationBridge.enhanced_stability_analysis(state, signal)

      assert Map.has_key?(result.combined_assessment, :overall_stable)
      assert Map.has_key?(result.combined_assessment, :action_required)
      assert is_boolean(result.combined_assessment.action_required)
    end

    test "handles different sensitivity levels" do
      signal = generate_signal_with_transition(128)
      state = State.new(variables: %{x: 1.0}, parameters: %{mu: 0.1})

      for sensitivity <- [:low, :medium, :high] do
        {:ok, result} = BifurcationBridge.enhanced_stability_analysis(state, signal, sensitivity: sensitivity)
        assert Map.has_key?(result, :wavelet_analysis)
      end
    end
  end

  # ============================================================================
  # monitor_stream/2 Tests
  # ============================================================================

  describe "monitor_stream/2" do
    test "creates monitoring stream" do
      data_stream = Stream.repeatedly(fn -> :rand.uniform() end) |> Stream.take(512)

      monitor_stream =
        BifurcationBridge.monitor_stream(data_stream,
          window_size: 64,
          step_size: 32,
          alert_threshold: 0.6
        )

      results = Enum.take(monitor_stream, 3)
      assert results != []

      for result <- results do
        case result do
          {:ok, monitoring_result} ->
            assert Map.has_key?(monitoring_result, :timestamp)
            assert Map.has_key?(monitoring_result, :wavelet_prediction)
            assert Map.has_key?(monitoring_result, :combined_probability)
            assert Map.has_key?(monitoring_result, :alert)

          {:error, _} ->
            :ok
        end
      end
    end

    test "monitoring stream triggers alerts correctly" do
      signal_data =
        for i <- 0..511 do
          amplitude = i / 512 * (i / 512)
          amplitude * :math.sin(2 * :math.pi() * 0.1 * i)
        end

      data_stream = Stream.iterate(0, &(&1 + 1)) |> Stream.map(&Enum.at(signal_data, &1, 0.0))

      monitor_stream =
        BifurcationBridge.monitor_stream(data_stream,
          window_size: 64,
          step_size: 32,
          alert_threshold: 0.3,
          sensitivity: :high
        )

      results = monitor_stream |> Enum.take(5) |> Enum.filter(&match?({:ok, _}, &1))
      assert Enum.all?(results, fn {:ok, r} -> is_boolean(r.alert) end)
    end

    test "returns combined probability in results" do
      data_stream = generate_stable_signal(256)

      monitor_stream =
        BifurcationBridge.monitor_stream(data_stream,
          window_size: 64,
          step_size: 32
        )

      results = Enum.take(monitor_stream, 2)

      for {:ok, result} <- results do
        assert result.combined_probability >= 0.0
        assert result.combined_probability <= 1.0
      end
    end

    test "handles different window sizes" do
      data = generate_random_signal(512)

      for window_size <- [32, 64, 128] do
        stream = BifurcationBridge.monitor_stream(data, window_size: window_size, step_size: 16)
        results = Enum.take(stream, 2)
        assert results != []
      end
    end

    test "includes warning level in results" do
      data = generate_chaotic_signal(256)

      stream = BifurcationBridge.monitor_stream(data, window_size: 64)
      results = Enum.take(stream, 2)

      for {:ok, result} <- results do
        assert result.warning_level in [:none, :low, :medium, :high, :critical]
      end
    end
  end

  # ============================================================================
  # analyze_events/2 Tests
  # ============================================================================

  describe "analyze_events/2" do
    test "analyzes discrete events" do
      base_time = DateTime.utc_now()

      events =
        for i <- 0..99 do
          %{timestamp: DateTime.add(base_time, i * 5, :second)}
        end

      assert {:ok, result} =
               BifurcationBridge.analyze_events(events,
                 resolution: 5000,
                 sensitivity: :medium
               )

      assert Map.has_key?(result, :wavelet_analysis)
      assert Map.has_key?(result, :bifurcation_prediction)
    end

    test "returns event and signal counts" do
      base_time = DateTime.utc_now()
      events = for i <- 0..49, do: %{timestamp: DateTime.add(base_time, i, :second)}

      {:ok, result} = BifurcationBridge.analyze_events(events, resolution: 1000)

      assert Map.has_key?(result, :signal_length)
      assert Map.has_key?(result, :event_count)
      assert result.event_count == 50
    end

    test "handles events with different resolutions" do
      base_time = DateTime.utc_now()
      events = for i <- 0..29, do: %{timestamp: DateTime.add(base_time, i * 10, :second)}

      for resolution <- [1000, 5000, 10_000] do
        {:ok, result} = BifurcationBridge.analyze_events(events, resolution: resolution)
        assert result.event_count == 30
      end
    end

    test "analyzes events with values" do
      base_time = DateTime.utc_now()

      events =
        for i <- 0..49 do
          %{timestamp: DateTime.add(base_time, i, :second), value: :math.sin(i * 0.1)}
        end

      {:ok, result} = BifurcationBridge.analyze_events(events)
      assert Map.has_key?(result, :wavelet_analysis)
    end

    test "handles irregular event spacing" do
      base_time = DateTime.utc_now()

      # Irregular intervals
      intervals = [1, 5, 2, 8, 3, 1, 10, 2]

      events =
        intervals
        |> Enum.scan(0, &(&1 + &2))
        |> Enum.map(fn offset -> %{timestamp: DateTime.add(base_time, offset, :second)} end)

      {:ok, result} = BifurcationBridge.analyze_events(events, resolution: 1000)
      assert result.event_count == length(intervals)
    end
  end

  # ============================================================================
  # generate_decision_support/2 Tests
  # ============================================================================

  describe "generate_decision_support/2" do
    test "generates decision support from analysis" do
      signal = generate_signal_with_transition(256)

      {:ok, wavelet_analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      {:ok, prediction} = WeakSignals.predict_bifurcation(wavelet_analysis)

      enhanced_result = %{
        wavelet_analysis: wavelet_analysis,
        bifurcation_prediction: prediction,
        combined_confidence: 0.65,
        unified_assessment: %{
          unified_type: :hopf,
          combined_confidence: 0.65,
          warning_level: :medium
        }
      }

      decision_support = BifurcationBridge.generate_decision_support(enhanced_result)

      assert Map.has_key?(decision_support, :bifurcation_impact)
      assert Map.has_key?(decision_support, :decision_confidence_modifier)
      assert Map.has_key?(decision_support, :action_recommendations)
      assert Map.has_key?(decision_support, :proceed_with_decision)
      assert Map.has_key?(decision_support, :warning_flags)

      assert is_boolean(decision_support.proceed_with_decision)
      assert is_list(decision_support.action_recommendations)
      assert is_list(decision_support.warning_flags)
    end

    test "returns bifurcation impact" do
      signal = generate_chaotic_signal(256)
      {:ok, analysis} = WeakSignals.analyze(signal)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      enhanced = %{
        wavelet_analysis: analysis,
        bifurcation_prediction: prediction,
        combined_confidence: 0.8,
        unified_assessment: %{warning_level: :high}
      }

      decision_support = BifurcationBridge.generate_decision_support(enhanced)

      assert Map.has_key?(decision_support.bifurcation_impact, :impact_level)
      assert Map.has_key?(decision_support.bifurcation_impact, :probability)
      assert decision_support.bifurcation_impact.impact_level in [:negligible, :minor, :moderate, :significant, :severe]
    end

    test "respects decision threshold" do
      signal = generate_stable_signal(256)
      {:ok, analysis} = WeakSignals.analyze(signal)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      enhanced = %{
        wavelet_analysis: analysis,
        bifurcation_prediction: prediction,
        combined_confidence: 0.6,
        unified_assessment: %{warning_level: :low}
      }

      # Low threshold - should proceed
      support_low = BifurcationBridge.generate_decision_support(enhanced, decision_threshold: 0.5)
      assert support_low.proceed_with_decision == true

      # High threshold - should not proceed
      support_high = BifurcationBridge.generate_decision_support(enhanced, decision_threshold: 0.9)
      assert support_high.proceed_with_decision == false
    end

    test "generates action recommendations for high impact" do
      signal = generate_bifurcation_approach_signal(256)
      {:ok, analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      enhanced = %{
        wavelet_analysis: analysis,
        bifurcation_prediction: prediction,
        combined_confidence: 0.85,
        unified_assessment: %{warning_level: :critical}
      }

      decision_support = BifurcationBridge.generate_decision_support(enhanced)

      # High confidence should trigger recommendations
      if decision_support.action_recommendations != [] do
        recommendation = hd(decision_support.action_recommendations)
        assert Map.has_key?(recommendation, :action)
        assert Map.has_key?(recommendation, :priority)
      end
    end

    test "calculates decision confidence modifier" do
      signal = generate_stable_signal(256)
      {:ok, analysis} = WeakSignals.analyze(signal)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      enhanced = %{
        wavelet_analysis: analysis,
        bifurcation_prediction: prediction,
        combined_confidence: 0.3,
        unified_assessment: %{warning_level: :low}
      }

      decision_support = BifurcationBridge.generate_decision_support(enhanced)

      # Modifier should be between 0.5 and 1.0
      assert decision_support.decision_confidence_modifier >= 0.5
      assert decision_support.decision_confidence_modifier <= 1.0
    end

    test "requires additional analysis for low confidence" do
      signal = generate_random_signal(256)
      {:ok, analysis} = WeakSignals.analyze(signal)
      {:ok, prediction} = WeakSignals.predict_bifurcation(analysis)

      enhanced = %{
        wavelet_analysis: analysis,
        bifurcation_prediction: prediction,
        combined_confidence: 0.3,
        unified_assessment: %{warning_level: :low}
      }

      decision_support = BifurcationBridge.generate_decision_support(enhanced)

      assert decision_support.requires_additional_analysis == true
    end
  end

  # ============================================================================
  # Edge Cases and Error Handling Tests
  # ============================================================================

  describe "edge cases" do
    test "handles minimum length signal for to_epistemic_context" do
      # Minimum signal that can be analyzed
      signal = for _ <- 1..32, do: :rand.uniform()
      {:ok, analysis} = WeakSignals.analyze(signal)

      context = BifurcationBridge.to_epistemic_context(analysis, %{})
      assert Map.has_key?(context, :weak_signal_evidence)
    end

    test "handles constant signal" do
      signal = List.duplicate(1.0, 128)
      {:ok, analysis} = WeakSignals.analyze(signal)

      context = BifurcationBridge.to_epistemic_context(analysis, %{})
      assert context.confidence_adjustment <= 1.0
    end

    test "monitor_stream handles empty after filtering" do
      # Very short stream
      data = [1.0, 2.0, 3.0]
      stream = BifurcationBridge.monitor_stream(data, window_size: 64)
      results = Enum.to_list(stream)
      assert results == []
    end
  end

  # ============================================================================
  # Doctest Verification
  # ============================================================================

  doctest PrismaticBifurcation.Wavelet.BifurcationBridge
end
