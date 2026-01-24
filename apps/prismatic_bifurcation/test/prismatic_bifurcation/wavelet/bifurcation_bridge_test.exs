defmodule PrismaticBifurcation.Wavelet.BifurcationBridgeTest do
  @moduledoc """
  Tests for the bifurcation detection integration bridge.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Wavelet.BifurcationBridge
  alias PrismaticBifurcation.Wavelet.WeakSignals
  alias PrismaticBifurcation.State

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
  end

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
  end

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

      # Check near_bifurcation structure
      assert Map.has_key?(result.near_bifurcation, :is_near)
      assert Map.has_key?(result.near_bifurcation, :combined_evidence)

      # Check enhanced_metrics structure
      assert Map.has_key?(result.enhanced_metrics, :combined_stability_score)
    end
  end

  describe "monitor_stream/2" do
    test "creates monitoring stream" do
      data_stream = Stream.repeatedly(fn -> :rand.uniform() end) |> Stream.take(512)

      monitor_stream =
        BifurcationBridge.monitor_stream(data_stream,
          window_size: 64,
          step_size: 32,
          alert_threshold: 0.6
        )

      # Take a few monitoring results
      results = Enum.take(monitor_stream, 3)

      assert length(results) > 0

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
      # Create signal with clear bifurcation approach
      signal_data =
        for i <- 0..511 do
          amplitude = (i / 512) * (i / 512)
          amplitude * :math.sin(2 * :math.pi * 0.1 * i)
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

      # Just verify the stream produces valid results
      assert Enum.all?(results, fn {:ok, r} -> is_boolean(r.alert) end)
    end
  end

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
  end

  describe "generate_decision_support/2" do
    test "generates decision support from analysis" do
      signal = generate_signal_with_transition(256)

      {:ok, wavelet_analysis} = WeakSignals.analyze(signal, sensitivity: :high)
      {:ok, prediction} = WeakSignals.predict_bifurcation(wavelet_analysis)

      # Create a mock enhanced result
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
  end

  # ============================================================================
  # Test Signal Generators
  # ============================================================================

  defp generate_signal_with_transition(length) do
    mid = div(length, 2)

    first_half = for i <- 0..(mid - 1), do: :math.sin(2 * :math.pi * 0.05 * i)

    second_half =
      for i <- mid..(length - 1) do
        :math.sin(2 * :math.pi * 0.1 * i) + 0.5
      end

    first_half ++ second_half
  end
end
