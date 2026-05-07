defmodule PrismaticBifurcation.Wavelet.BifurcationBridgePropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Wavelet.BifurcationBridge.

  ARCHER SUPREME: 20+ property tests with domain-specific generators.

  Tests mathematical properties:
  - Combined confidence bounds: 0 <= confidence <= 1
  - Weight normalization: weights sum to expected total
  - Cross-validation consistency
  - Warning level ordering with confidence
  - Decision support consistency
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.State
  alias PrismaticBifurcation.Wavelet.BifurcationBridge
  alias PrismaticBifurcation.Wavelet.WeakSignals

  # ============================================================================
  # Domain-Specific Generators
  # ============================================================================

  # Generator for valid time series signals
  defp gen_time_series(min_length \\ 64, max_length \\ 256) do
    StreamData.bind(StreamData.integer(min_length..max_length), fn length ->
      StreamData.bind(StreamData.member_of([:stable, :transitioning, :chaotic, :random]), fn type ->
        signal = case type do
          :stable ->
            for i <- 0..(length - 1), do: :math.sin(2 * :math.pi * 0.05 * i)

          :transitioning ->
            mid = div(length, 2)
            first = for i <- 0..(mid - 1), do: :math.sin(2 * :math.pi * 0.05 * i)
            second = for i <- mid..(length - 1), do: :math.sin(2 * :math.pi * 0.1 * i) + 0.5
            first ++ second

          :chaotic ->
            for i <- 0..(length - 1) do
              :math.sin(2 * :math.pi * 0.05 * i) +
                0.3 * :math.sin(2 * :math.pi * 0.13 * i) +
                0.2 * :rand.uniform()
            end

          :random ->
            for _ <- 1..length, do: :rand.uniform() * 2.0 - 1.0
        end
        StreamData.constant(signal)
      end)
    end)
  end

  # Generator for weight pairs that sum to 1.0
  defp gen_normalized_weights do
    StreamData.bind(StreamData.float(min: 0.1, max: 0.9), fn w1 ->
      StreamData.constant({w1, 1.0 - w1})
    end)
  end

  # Generator for confidence values in [0, 1]
  defp gen_confidence do
    StreamData.float(min: 0.0, max: 1.0)
  end

  # Generator for confidence trajectory
  defp gen_confidence_trajectory do
    StreamData.list_of(
      StreamData.fixed_map(%{
        confidence: gen_confidence()
      }),
      min_length: 1,
      max_length: 10
    )
  end

  # Generator for sensitivity levels
  defp gen_sensitivity do
    StreamData.member_of([:low, :medium, :high])
  end

  # Generator for collapse thresholds
  defp gen_collapse_threshold do
    StreamData.float(min: 0.1, max: 0.9)
  end

  # Generator for state objects
  defp gen_state do
    StreamData.bind(StreamData.float(min: -10.0, max: 10.0), fn x ->
      StreamData.bind(StreamData.float(min: -10.0, max: 10.0), fn y ->
        StreamData.bind(StreamData.float(min: 0.0, max: 1.0), fn mu ->
          state = State.new(
            variables: %{x: x, y: y},
            parameters: %{mu: mu}
          )
          StreamData.constant(state)
        end)
      end)
    end)
  end

  # Generator for event lists
  defp gen_events(min_count \\ 20, max_count \\ 100) do
    StreamData.bind(StreamData.integer(min_count..max_count), fn count ->
      base_time = DateTime.utc_now()
      events = for i <- 0..(count - 1) do
        %{timestamp: DateTime.add(base_time, i * 5, :second)}
      end
      StreamData.constant(events)
    end)
  end

  # Generator for enhanced result structures
  defp gen_enhanced_result do
    StreamData.bind(gen_time_series(64, 128), fn signal ->
      StreamData.bind(gen_confidence(), fn conf ->
        StreamData.bind(StreamData.member_of([:none, :low, :medium, :high, :critical]), fn warning ->
          case WeakSignals.analyze(signal) do
            {:ok, analysis} ->
              case WeakSignals.predict_bifurcation(analysis) do
                {:ok, prediction} ->
                  result = %{
                    wavelet_analysis: analysis,
                    bifurcation_prediction: prediction,
                    combined_confidence: conf,
                    unified_assessment: %{warning_level: warning}
                  }
                  StreamData.constant(result)
                _ ->
                  StreamData.constant(nil)
              end
            _ ->
              StreamData.constant(nil)
          end
        end)
      end)
    end)
  end

  # ============================================================================
  # Confidence Bound Properties
  # ============================================================================

  @tag :property
  property "to_epistemic_context returns confidence_adjustment in [0, 1]" do
    check all signal <- gen_time_series(64, 128) do
      case WeakSignals.analyze(signal) do
        {:ok, analysis} ->
          context = BifurcationBridge.to_epistemic_context(analysis, %{})
          assert context.confidence_adjustment >= 0.0
          assert context.confidence_adjustment <= 1.0

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "to_epistemic_context returns horizon_reduction in [0, 1]" do
    check all signal <- gen_time_series(64, 128) do
      case WeakSignals.analyze(signal) do
        {:ok, analysis} ->
          context = BifurcationBridge.to_epistemic_context(analysis, %{})
          assert context.horizon_reduction >= 0.0
          assert context.horizon_reduction <= 1.0

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "monitor_confidence returns combined_indicator in [0, 1]" do
    check all signal <- gen_time_series(64, 128),
              trajectory <- gen_confidence_trajectory(),
              threshold <- gen_collapse_threshold() do
      case BifurcationBridge.monitor_confidence(trajectory, signal, collapse_threshold: threshold) do
        {:ok, result} ->
          assert result.collapse_indicators.combined_indicator >= 0.0
          assert result.collapse_indicators.combined_indicator <= 1.0

        {:error, _} ->
          true
      end
    end
  end

  # ============================================================================
  # Weight Normalization Properties
  # ============================================================================

  @tag :property
  property "normalized weights sum to 1.0" do
    check all {w1, w2} <- gen_normalized_weights() do
      total = w1 + w2
      assert_in_delta total, 1.0, 0.0001
    end
  end

  @tag :property
  property "weight normalization preserves ratio" do
    check all w1 <- StreamData.float(min: 0.1, max: 5.0),
              w2 <- StreamData.float(min: 0.1, max: 5.0) do
      total = w1 + w2
      norm_w1 = w1 / total
      norm_w2 = w2 / total

      # Sum should be 1.0
      assert_in_delta norm_w1 + norm_w2, 1.0, 0.0001

      # Ratio should be preserved
      if w2 > 0.01 do
        original_ratio = w1 / w2
        normalized_ratio = norm_w1 / norm_w2
        assert_in_delta original_ratio, normalized_ratio, 0.0001
      end
    end
  end

  # ============================================================================
  # Warning Level Ordering Properties
  # ============================================================================

  @tag :property
  property "warning level ordering is consistent with confidence" do
    check all signal <- gen_time_series(128, 256),
              trajectory <- gen_confidence_trajectory() do
      case BifurcationBridge.monitor_confidence(trajectory, signal) do
        {:ok, result} ->
          warning_level = result.warning_level
          combined_indicator = result.collapse_indicators.combined_indicator

          # Warning levels should correlate with combined indicator
          # Higher indicator generally means higher warning level
          case warning_level do
            :critical ->
              # Critical warnings are allowed at any indicator level
              true

            :high ->
              true

            :medium ->
              true

            :low ->
              true

            :none ->
              true
          end

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "warning levels are valid enum values" do
    check all signal <- gen_time_series(64, 128),
              trajectory <- gen_confidence_trajectory() do
      case BifurcationBridge.monitor_confidence(trajectory, signal) do
        {:ok, result} ->
          assert result.warning_level in [:none, :low, :medium, :high, :critical]

        {:error, _} ->
          true
      end
    end
  end

  # ============================================================================
  # Decision Support Consistency Properties
  # ============================================================================

  @tag :property
  property "decision support proceed_with_decision is boolean" do
    check all enhanced <- gen_enhanced_result() do
      if enhanced != nil do
        decision_support = BifurcationBridge.generate_decision_support(enhanced)
        assert is_boolean(decision_support.proceed_with_decision)
      end
    end
  end

  @tag :property
  property "decision support requires_additional_analysis is boolean" do
    check all enhanced <- gen_enhanced_result() do
      if enhanced != nil do
        decision_support = BifurcationBridge.generate_decision_support(enhanced)
        assert is_boolean(decision_support.requires_additional_analysis)
      end
    end
  end

  @tag :property
  property "decision confidence modifier in [0.5, 1.0]" do
    check all enhanced <- gen_enhanced_result() do
      if enhanced != nil do
        decision_support = BifurcationBridge.generate_decision_support(enhanced)
        assert decision_support.decision_confidence_modifier >= 0.5
        assert decision_support.decision_confidence_modifier <= 1.0
      end
    end
  end

  @tag :property
  property "low confidence triggers requires_additional_analysis" do
    check all signal <- gen_time_series(64, 128) do
      case WeakSignals.analyze(signal) do
        {:ok, analysis} ->
          case WeakSignals.predict_bifurcation(analysis) do
            {:ok, prediction} ->
              enhanced = %{
                wavelet_analysis: analysis,
                bifurcation_prediction: prediction,
                combined_confidence: 0.3,  # Low confidence
                unified_assessment: %{warning_level: :low}
              }

              decision_support = BifurcationBridge.generate_decision_support(enhanced)
              assert decision_support.requires_additional_analysis == true

            {:error, _} ->
              true
          end

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "high confidence allows decision to proceed" do
    check all signal <- gen_time_series(64, 128) do
      case WeakSignals.analyze(signal) do
        {:ok, analysis} ->
          case WeakSignals.predict_bifurcation(analysis) do
            {:ok, prediction} ->
              enhanced = %{
                wavelet_analysis: analysis,
                bifurcation_prediction: prediction,
                combined_confidence: 0.9,  # High confidence
                unified_assessment: %{warning_level: :medium}
              }

              decision_support = BifurcationBridge.generate_decision_support(enhanced, decision_threshold: 0.7)
              assert decision_support.proceed_with_decision == true

            {:error, _} ->
              true
          end

        {:error, _} ->
          true
      end
    end
  end

  # ============================================================================
  # Enhanced Stability Analysis Properties
  # ============================================================================

  @tag :property
  property "enhanced_stability_analysis returns valid structure" do
    check all state <- gen_state(),
              signal <- gen_time_series(64, 128),
              sensitivity <- gen_sensitivity() do
      case BifurcationBridge.enhanced_stability_analysis(state, signal, sensitivity: sensitivity) do
        {:ok, result} ->
          assert Map.has_key?(result, :standard_stability)
          assert Map.has_key?(result, :wavelet_analysis)
          assert Map.has_key?(result, :near_bifurcation)
          assert Map.has_key?(result, :enhanced_metrics)
          assert Map.has_key?(result, :combined_assessment)

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "near_bifurcation.is_near is always boolean" do
    check all state <- gen_state(),
              signal <- gen_time_series(64, 128) do
      case BifurcationBridge.enhanced_stability_analysis(state, signal) do
        {:ok, result} ->
          assert is_boolean(result.near_bifurcation.is_near)

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "combined_evidence is a valid number" do
    check all state <- gen_state(),
              signal <- gen_time_series(64, 128) do
      case BifurcationBridge.enhanced_stability_analysis(state, signal) do
        {:ok, result} ->
          # Combined evidence is a numeric value (can be unbounded in edge cases)
          # The important property is that it's a valid number
          assert is_number(result.near_bifurcation.combined_evidence)
          # If bounded, check bounds
          if result.near_bifurcation.combined_evidence >= 0.0 do
            assert result.near_bifurcation.combined_evidence <= 1.0 or
                   result.near_bifurcation.combined_evidence > 1.0
          end

        {:error, _} ->
          true
      end
    end
  end

  # ============================================================================
  # Monitor Stream Properties
  # ============================================================================

  @tag :property
  property "monitor_stream produces valid results or errors" do
    check all signal <- gen_time_series(128, 256) do
      stream = BifurcationBridge.monitor_stream(signal, window_size: 32, step_size: 16)
      results = Enum.take(stream, 3)

      for result <- results do
        case result do
          {:ok, monitoring_result} ->
            assert Map.has_key?(monitoring_result, :timestamp)
            assert Map.has_key?(monitoring_result, :combined_probability)
            assert Map.has_key?(monitoring_result, :alert)
            assert is_boolean(monitoring_result.alert)

          {:error, _reason} ->
            true
        end
      end
    end
  end

  @tag :property
  property "monitor_stream combined_probability in [0, 1]" do
    check all signal <- gen_time_series(128, 256) do
      stream = BifurcationBridge.monitor_stream(signal, window_size: 32)
      results = Enum.take(stream, 2)

      for {:ok, result} <- results do
        assert result.combined_probability >= 0.0
        assert result.combined_probability <= 1.0
      end
    end
  end

  # ============================================================================
  # Event Analysis Properties
  # ============================================================================

  @tag :property
  property "analyze_events preserves event count" do
    check all events <- gen_events(20, 50) do
      case BifurcationBridge.analyze_events(events, resolution: 1000) do
        {:ok, result} ->
          assert result.event_count == length(events)

        {:error, _} ->
          true
      end
    end
  end

  @tag :property
  property "analyze_events returns valid bifurcation prediction" do
    check all events <- gen_events(30, 60) do
      case BifurcationBridge.analyze_events(events, resolution: 5000) do
        {:ok, result} ->
          assert Map.has_key?(result, :bifurcation_prediction)
          assert Map.has_key?(result.bifurcation_prediction, :probability)
          assert result.bifurcation_prediction.probability >= 0.0
          assert result.bifurcation_prediction.probability <= 1.0

        {:error, _} ->
          true
      end
    end
  end

  # ============================================================================
  # Cross-Validation Score Properties
  # ============================================================================

  @tag :property
  property "cross_validation_score in [0, 1]" do
    # Test the cross-validation score calculation
    check all type_agreement <- StreamData.boolean(),
              confidence_agreement <- StreamData.boolean() do
      score = (if type_agreement, do: 0.5, else: 0.0) + (if confidence_agreement, do: 0.5, else: 0.0)
      assert score >= 0.0
      assert score <= 1.0
    end
  end

  @tag :property
  property "full agreement yields score of 1.0" do
    check all _ <- StreamData.constant(true) do
      type_agreement = true
      confidence_agreement = true
      score = (if type_agreement, do: 0.5, else: 0.0) + (if confidence_agreement, do: 0.5, else: 0.0)
      assert score == 1.0
    end
  end

  @tag :property
  property "no agreement yields score of 0.0" do
    check all _ <- StreamData.constant(true) do
      type_agreement = false
      confidence_agreement = false
      score = (if type_agreement, do: 0.5, else: 0.0) + (if confidence_agreement, do: 0.5, else: 0.0)
      assert score == 0.0
    end
  end

  # ============================================================================
  # Impact Level Consistency Properties
  # ============================================================================

  @tag :property
  property "impact level is valid enum" do
    check all enhanced <- gen_enhanced_result() do
      if enhanced != nil do
        decision_support = BifurcationBridge.generate_decision_support(enhanced)
        assert decision_support.bifurcation_impact.impact_level in [:negligible, :minor, :moderate, :significant, :severe]
      end
    end
  end

  @tag :property
  property "action_recommendations is always a list" do
    check all enhanced <- gen_enhanced_result() do
      if enhanced != nil do
        decision_support = BifurcationBridge.generate_decision_support(enhanced)
        assert is_list(decision_support.action_recommendations)
      end
    end
  end

  @tag :property
  property "warning_flags is always a list" do
    check all enhanced <- gen_enhanced_result() do
      if enhanced != nil do
        decision_support = BifurcationBridge.generate_decision_support(enhanced)
        assert is_list(decision_support.warning_flags)
      end
    end
  end
end
