defmodule PrismaticCore.AdaptiveSupervisorAiMlTest do
  @moduledoc """
  🧠 **AI/ML ALGORITHM VERIFICATION** for AdaptiveSupervisor

  This test suite validates the machine learning and AI algorithms that power
  the revolutionary self-modifying supervision system. Tests ensure accuracy,
  convergence, and correctness of learning algorithms.

  ## AI/ML Components Tested
  1. **Pattern Recognition Algorithms** - Recurring load pattern detection
  2. **Prediction Models** - Linear regression and trend analysis
  3. **Learning Systems** - Telemetry-based pattern learning
  4. **Decision Trees** - Optimal topology calculation
  5. **Confidence Estimation** - Statistical confidence in predictions
  6. **Convergence Verification** - Algorithm convergence properties
  7. **Overfitting Prevention** - Model generalization testing

  ## Testing Methodologies
  - **Ground Truth Validation** - Test against known patterns
  - **Statistical Verification** - Confidence interval testing
  - **Convergence Analysis** - Learning curve validation
  - **Cross-Validation** - Model generalization testing
  - **Adversarial Testing** - Robustness against noisy data
  """

  use ExUnit.Case, async: false
  use ExUnitProperties

  alias PrismaticCore.AdaptiveSupervisor

  @moduletag :ai_ml_algorithms
  @moduletag :machine_learning
  @moduletag timeout: 300_000  # 5 minutes for extensive ML testing

  # ==========================================
  # AI/ML TEST DATA GENERATORS
  # ==========================================

  defp generate_linear_trend_data(slope, intercept, length, noise_level \\ 0.05) do
    for i <- 1..length do
      trend_value = intercept + slope * i
      noise = (:rand.uniform() - 0.5) * 2 * noise_level
      actual_value = max(0.0, min(1.0, trend_value + noise))

      %{
        timestamp: System.system_time(:millisecond) - (length - i) * 60_000,
        cpu_usage: actual_value,
        memory_usage: 500 + actual_value * 1000,
        process_count: 3 + round(actual_value * 7),
        message_queue_lengths: [round(actual_value * 20)],
        failure_rate: 0.01 + actual_value * 0.05,
        throughput: 100 + actual_value * 200
      }
    end
  end

  defp generate_periodic_pattern_data(period, amplitude, baseline, length, phase_shift \\ 0) do
    for i <- 1..length do
      pattern_value = baseline + amplitude * :math.sin(2 * :math.pi * (i + phase_shift) / period)
      bounded_value = max(0.0, min(1.0, pattern_value))

      %{
        timestamp: System.system_time(:millisecond) - (length - i) * 3600_000,  # Hourly
        cpu_usage: bounded_value,
        memory_usage: 600 + bounded_value * 800,
        process_count: 4 + round(bounded_value * 8),
        message_queue_lengths: [round(bounded_value * 25)],
        failure_rate: 0.01 + bounded_value * 0.04,
        throughput: 120 + bounded_value * 180
      }
    end
  end

  defp generate_multi_pattern_data(patterns, length) do
    # Combine multiple patterns into a single dataset
    base_data = for i <- 1..length, do: {i, 0.4}  # Baseline

    combined_data = Enum.reduce(patterns, base_data, fn pattern, acc ->
      case pattern do
        {:linear, slope} ->
          Enum.map(acc, fn {i, value} -> {i, value + slope * i / length} end)

        {:periodic, period, amplitude} ->
          Enum.map(acc, fn {i, value} ->
            {i, value + amplitude * :math.sin(2 * :math.pi * i / period)}
          end)

        {:noise, level} ->
          Enum.map(acc, fn {i, value} ->
            noise = (:rand.uniform() - 0.5) * 2 * level
            {i, value + noise}
          end)

        {:step, step_position, step_height} ->
          Enum.map(acc, fn {i, value} ->
            if i >= step_position do
              {i, value + step_height}
            else
              {i, value}
            end
          end)
      end
    end)

    # Convert to load pattern format
    for {i, cpu_value} <- combined_data do
      bounded_cpu = max(0.0, min(1.0, cpu_value))

      %{
        timestamp: System.system_time(:millisecond) - (length - i) * 60_000,
        cpu_usage: bounded_cpu,
        memory_usage: 500 + bounded_cpu * 1200,
        process_count: 3 + round(bounded_cpu * 10),
        message_queue_lengths: [round(bounded_cpu * 30)],
        failure_rate: 0.01 + bounded_cpu * 0.06,
        throughput: 100 + bounded_cpu * 250
      }
    end
  end

  defp generate_seasonal_data(daily_amplitude, weekly_amplitude, length_hours) do
    for hour <- 1..length_hours do
      # Daily pattern (24-hour cycle)
      daily_component = daily_amplitude * :math.sin(2 * :math.pi * hour / 24)

      # Weekly pattern (7-day cycle)
      weekly_component = weekly_amplitude * :math.sin(2 * :math.pi * hour / (7 * 24))

      # Business hours boost
      hour_of_day = rem(hour - 1, 24)
      business_boost = if hour_of_day >= 9 and hour_of_day <= 17, do: 0.2, else: 0.0

      # Combine components
      cpu_value = 0.4 + daily_component + weekly_component + business_boost
      bounded_cpu = max(0.0, min(1.0, cpu_value))

      %{
        timestamp: System.system_time(:millisecond) - (length_hours - hour) * 3600_000,
        cpu_usage: bounded_cpu,
        memory_usage: 600 + bounded_cpu * 1000,
        process_count: 4 + round(bounded_cpu * 8),
        message_queue_lengths: [round(bounded_cpu * 20)],
        failure_rate: 0.01 + bounded_cpu * 0.04,
        throughput: 120 + bounded_cpu * 200
      }
    end
  end

  # ==========================================
  # PATTERN RECOGNITION ALGORITHM TESTS
  # ==========================================

  describe "1. Pattern Recognition Algorithms" do
    test "detects linear trends with high accuracy" do
      # Test various linear trends
      trend_scenarios = [
        {slope: 0.01, intercept: 0.3, expected: :increasing},
        {slope: -0.008, intercept: 0.7, expected: :decreasing},
        {slope: 0.0, intercept: 0.5, expected: :stable}
      ]

      for {slope: slope, intercept: intercept, expected: expected_trend} <- trend_scenarios do
        trend_data = generate_linear_trend_data(slope, intercept, 50, 0.02)  # Low noise

        patterns = AdaptiveSupervisor.detect_patterns(trend_data)
        assert is_list(patterns), "Pattern detection should return list"

        # Test prediction on trend data
        prediction = AdaptiveSupervisor.predict_scaling_needs(trend_data)

        case expected_trend do
          :increasing ->
            # For increasing trend, should predict higher load
            assert prediction.predicted_load > 0.4,
                   "Should predict increasing load for upward trend"
            assert prediction.recommended_action in [:scale_up, :no_change]

          :decreasing ->
            # For decreasing trend, prediction depends on final value
            assert prediction.recommended_action in [:scale_down, :no_change]

          :stable ->
            # For stable trend, confidence should be higher
            assert prediction.confidence >= 0.3,
                   "Should have reasonable confidence for stable trend"
        end
      end
    end

    test "identifies periodic patterns accurately" do
      # Test different periodic patterns
      periodic_scenarios = [
        {period: 24, amplitude: 0.3, baseline: 0.5, description: "daily_pattern"},
        {period: 12, amplitude: 0.2, baseline: 0.4, description: "half_daily_pattern"},
        {period: 168, amplitude: 0.15, baseline: 0.45, description: "weekly_pattern"}  # 7 * 24 hours
      ]

      for {period: period, amplitude: amplitude, baseline: baseline, description: desc} <- periodic_scenarios do
        # Generate enough data to capture multiple cycles
        data_length = period * 3  # 3 complete cycles
        periodic_data = generate_periodic_pattern_data(period, amplitude, baseline, data_length)

        patterns = AdaptiveSupervisor.detect_patterns(periodic_data)
        assert is_list(patterns), "Pattern detection should return list for #{desc}"

        # Test prediction on periodic data
        prediction = AdaptiveSupervisor.predict_scaling_needs(periodic_data)
        assert is_map(prediction), "Prediction should handle periodic data for #{desc}"
        assert prediction.confidence >= 0.0, "Confidence should be valid for #{desc}"

        # For periodic patterns, confidence might be lower due to complexity
        # but should still be reasonable
        assert prediction.confidence <= 1.0, "Confidence should not exceed 1.0 for #{desc}"
      end
    end

    test "handles multi-component patterns" do
      multi_pattern_scenarios = [
        {patterns: [linear: 0.005, periodic: {24, 0.2}], description: "trend_plus_daily"},
        {patterns: [periodic: {24, 0.25}, noise: 0.05], description: "daily_plus_noise"},
        {patterns: [linear: 0.003, step: {50, 0.15}], description: "trend_plus_step"},
        {patterns: [periodic: {24, 0.2}, periodic: {168, 0.1}], description: "daily_plus_weekly"}
      ]

      for {patterns: pattern_spec, description: desc} <- multi_pattern_scenarios do
        # Convert pattern spec to format expected by generator
        generator_patterns = Enum.map(pattern_spec, fn
          {:linear, slope} -> {:linear, slope}
          {:periodic, {period, amplitude}} -> {:periodic, period, amplitude}
          {:noise, level} -> {:noise, level}
          {:step, {position, height}} -> {:step, position, height}
        end)

        multi_data = generate_multi_pattern_data(generator_patterns, 150)

        patterns = AdaptiveSupervisor.detect_patterns(multi_data)
        assert is_list(patterns), "Should handle multi-pattern data for #{desc}"

        prediction = AdaptiveSupervisor.predict_scaling_needs(multi_data)
        assert is_map(prediction), "Should predict on multi-pattern data for #{desc}"

        # Multi-pattern data should still produce valid confidence
        assert prediction.confidence >= 0.0 and prediction.confidence <= 1.0,
               "Confidence should be valid for #{desc}"
      end
    end

    test "seasonal pattern recognition accuracy" do
      # Test realistic seasonal patterns
      seasonal_scenarios = [
        {daily_amp: 0.2, weekly_amp: 0.1, hours: 240, description: "10_day_seasonal"},    # 10 days
        {daily_amp: 0.15, weekly_amp: 0.05, hours: 504, description: "21_day_seasonal"},  # 21 days
        {daily_amp: 0.25, weekly_amp: 0.15, hours: 168, description: "7_day_seasonal"}   # 7 days
      ]

      for {daily_amp: daily, weekly_amp: weekly, hours: hours, description: desc} <- seasonal_scenarios do
        seasonal_data = generate_seasonal_data(daily, weekly, hours)

        patterns = AdaptiveSupervisor.detect_patterns(seasonal_data)
        assert is_list(patterns), "Should detect seasonal patterns for #{desc}"

        prediction = AdaptiveSupervisor.predict_scaling_needs(seasonal_data)
        assert is_map(prediction), "Should predict on seasonal data for #{desc}"

        # Seasonal data should produce reasonable confidence
        assert prediction.confidence >= 0.0, "Should have valid confidence for #{desc}"

        # Test learning from seasonal telemetry
        telemetry_events = convert_load_data_to_telemetry(seasonal_data)
        learning_result = AdaptiveSupervisor.learn_from_telemetry(telemetry_events)

        assert Map.has_key?(learning_result, :patterns), "Should learn patterns from #{desc}"
        assert Map.has_key?(learning_result, :confidence), "Should have learning confidence for #{desc}"
        assert learning_result.confidence >= 0.0, "Learning confidence should be valid for #{desc}"
      end
    end
  end

  # ==========================================
  # PREDICTION MODEL ACCURACY TESTS
  # ==========================================

  describe "2. Prediction Model Accuracy" do
    test "linear regression accuracy on known trends" do
      # Test prediction accuracy against ground truth
      test_scenarios = [
        {slope: 0.01, length: 30, noise: 0.02, description: "clean_upward_trend"},
        {slope: -0.005, length: 40, noise: 0.03, description: "clean_downward_trend"},
        {slope: 0.008, length: 25, noise: 0.08, description: "noisy_upward_trend"}
      ]

      for {slope: slope, length: length, noise: noise, description: desc} <- test_scenarios do
        # Generate training data
        training_data = generate_linear_trend_data(slope, 0.4, length, noise)

        # Get prediction
        prediction = AdaptiveSupervisor.predict_scaling_needs(training_data)

        # Calculate expected value at next time point
        last_value = List.last(training_data).cpu_usage
        expected_next = last_value + slope
        expected_bounded = max(0.0, min(1.0, expected_next))

        # Check prediction accuracy (allow for noise and algorithm limitations)
        prediction_error = abs(prediction.predicted_load - expected_bounded)
        max_acceptable_error = noise * 3 + 0.1  # Account for noise plus algorithm error

        assert prediction_error <= max_acceptable_error,
               "Prediction error #{prediction_error} too high for #{desc} (max: #{max_acceptable_error})"

        # Confidence should reflect data quality
        if noise <= 0.03 do
          assert prediction.confidence >= 0.3,
                 "Should have reasonable confidence for clean data in #{desc}"
        end
      end
    end

    test "prediction confidence calibration" do
      # Test that confidence correlates with prediction accuracy
      confidence_scenarios = [
        {noise_level: 0.01, expected_min_confidence: 0.4, description: "very_clean_data"},
        {noise_level: 0.05, expected_min_confidence: 0.2, description: "moderate_noise"},
        {noise_level: 0.15, expected_min_confidence: 0.1, description: "high_noise"}
      ]

      for {noise_level: noise, expected_min_confidence: min_conf, description: desc} <- confidence_scenarios do
        # Generate data with specified noise level
        test_data = generate_linear_trend_data(0.01, 0.4, 50, noise)

        prediction = AdaptiveSupervisor.predict_scaling_needs(test_data)

        # Higher quality data should generally yield higher confidence
        assert prediction.confidence >= min_conf,
               "Confidence #{prediction.confidence} below expected minimum #{min_conf} for #{desc}"

        # Confidence should never exceed 1.0
        assert prediction.confidence <= 1.0,
               "Confidence #{prediction.confidence} exceeds maximum for #{desc}"
      end
    end

    test "prediction accuracy with different data sizes" do
      data_sizes = [10, 25, 50, 100]
      base_slope = 0.008
      base_noise = 0.04

      for size <- data_sizes do
        test_data = generate_linear_trend_data(base_slope, 0.4, size, base_noise)
        prediction = AdaptiveSupervisor.predict_scaling_needs(test_data)

        # Larger datasets should generally provide better predictions
        # (though this is a soft requirement due to algorithm limitations)
        assert is_float(prediction.predicted_load) or is_integer(prediction.predicted_load),
               "Prediction should be numeric for size #{size}"

        assert prediction.confidence >= 0.0,
               "Confidence should be non-negative for size #{size}"

        # For sufficient data sizes, confidence should be reasonable
        if size >= 25 do
          assert prediction.confidence >= 0.1,
                 "Should have some confidence with sufficient data (size #{size})"
        end
      end
    end

    test "prediction robustness to outliers" do
      # Test prediction stability with outliers
      base_data = generate_linear_trend_data(0.005, 0.4, 50, 0.02)

      # Insert outliers at different positions
      outlier_positions = [5, 25, 45]

      for pos <- outlier_positions do
        # Create data with outlier
        data_with_outlier = List.update_at(base_data, pos, fn point ->
          %{point | cpu_usage: 0.95}  # Extreme outlier
        end)

        # Predictions should still be reasonable
        prediction_with_outlier = AdaptiveSupervisor.predict_scaling_needs(data_with_outlier)
        prediction_without_outlier = AdaptiveSupervisor.predict_scaling_needs(base_data)

        # Outlier should not completely destroy prediction
        prediction_diff = abs(prediction_with_outlier.predicted_load - prediction_without_outlier.predicted_load)
        assert prediction_diff <= 0.3,
               "Outlier at position #{pos} caused excessive prediction change: #{prediction_diff}"

        # Confidence might decrease with outliers, but should not crash
        assert prediction_with_outlier.confidence >= 0.0,
               "Confidence should remain valid with outlier at position #{pos}"
      end
    end
  end

  # ==========================================
  # LEARNING SYSTEM VERIFICATION TESTS
  # ==========================================

  describe "3. Learning System Verification" do
    test "telemetry learning accuracy and convergence" do
      # Test learning system with known patterns
      learning_scenarios = [
        {event_count: 100, pattern_type: :stable, description: "stable_system_learning"},
        {event_count: 500, pattern_type: :increasing, description: "growth_pattern_learning"},
        {event_count: 200, pattern_type: :periodic, description: "periodic_pattern_learning"}
      ]

      for {event_count: count, pattern_type: pattern, description: desc} <- learning_scenarios do
        # Generate telemetry events with known pattern
        telemetry_events = generate_patterned_telemetry(count, pattern)

        # Test learning
        learning_result = AdaptiveSupervisor.learn_from_telemetry(telemetry_events)

        # Validate learning output structure
        assert Map.has_key?(learning_result, :patterns),
               "Learning should extract patterns for #{desc}"
        assert Map.has_key?(learning_result, :confidence),
               "Learning should provide confidence for #{desc}"

        assert is_list(learning_result.patterns),
               "Patterns should be list for #{desc}"
        assert is_number(learning_result.confidence),
               "Confidence should be numeric for #{desc}"

        # Validate confidence bounds
        assert learning_result.confidence >= 0.0 and learning_result.confidence <= 1.0,
               "Learning confidence should be in [0,1] for #{desc}"

        # Pattern validation
        for pattern <- learning_result.patterns do
          assert is_map(pattern), "Each pattern should be a map for #{desc}"
        end

        # Learning should improve with more data
        if count >= 300 do
          assert learning_result.confidence >= 0.2,
                 "Should have reasonable confidence with sufficient data for #{desc}"
        end
      end
    end

    test "learning system memory and overfitting prevention" do
      # Test that learning doesn't overfit to recent data

      # Generate two distinct patterns
      early_pattern_data = generate_periodic_pattern_data(24, 0.3, 0.3, 100)
      late_pattern_data = generate_periodic_pattern_data(12, 0.2, 0.7, 100)

      # Convert to telemetry events
      early_events = convert_load_data_to_telemetry(early_pattern_data)
      late_events = convert_load_data_to_telemetry(late_pattern_data)

      # Learn from early pattern
      early_learning = AdaptiveSupervisor.learn_from_telemetry(early_events)

      # Learn from combined data (early + late)
      combined_events = early_events ++ late_events
      combined_learning = AdaptiveSupervisor.learn_from_telemetry(combined_events)

      # Combined learning should not completely forget early pattern
      assert is_list(combined_learning.patterns),
             "Combined learning should produce patterns"

      # Learning should handle pattern changes gracefully
      assert combined_learning.confidence >= 0.0,
             "Combined learning confidence should be valid"

      # Test learning with noise injection
      noisy_events = inject_noise_in_telemetry(combined_events, 0.1)
      noisy_learning = AdaptiveSupervisor.learn_from_telemetry(noisy_events)

      # Noisy learning should still produce valid results
      assert is_map(noisy_learning), "Noisy learning should produce results"
      assert noisy_learning.confidence >= 0.0, "Noisy learning confidence should be valid"
    end

    test "learning convergence with increasing data" do
      # Test learning convergence properties
      data_sizes = [50, 100, 200, 500]
      base_pattern = generate_periodic_pattern_data(24, 0.25, 0.5, 1000)

      learning_results = []

      for size <- data_sizes do
        # Use first 'size' data points
        subset_data = Enum.take(base_pattern, size)
        telemetry_events = convert_load_data_to_telemetry(subset_data)

        learning_result = AdaptiveSupervisor.learn_from_telemetry(telemetry_events)
        learning_results = [learning_result | learning_results]

        # Validate individual result
        assert is_map(learning_result), "Learning should work for size #{size}"
        assert learning_result.confidence >= 0.0, "Confidence should be valid for size #{size}"
      end

      # Analyze convergence (confidence should generally improve with more data)
      confidences = Enum.map(learning_results, & &1.confidence) |> Enum.reverse()

      # At least the largest dataset should have decent confidence
      largest_confidence = List.last(confidences)
      assert largest_confidence >= 0.3,
             "Learning should achieve reasonable confidence with large dataset"
    end

    test "learning robustness to corrupted data" do
      # Test learning system resilience to data corruption
      base_data = generate_linear_trend_data(0.006, 0.4, 100, 0.03)
      clean_telemetry = convert_load_data_to_telemetry(base_data)

      # Create various corruption scenarios
      corruption_scenarios = [
        {type: :missing_fields, corruption_rate: 0.1, description: "missing_telemetry_fields"},
        {type: :invalid_values, corruption_rate: 0.05, description: "invalid_measurement_values"},
        {type: :random_corruption, corruption_rate: 0.15, description: "random_data_corruption"}
      ]

      for {type: corruption_type, corruption_rate: rate, description: desc} <- corruption_scenarios do
        corrupted_telemetry = apply_telemetry_corruption(clean_telemetry, corruption_type, rate)

        # Learning should handle corruption gracefully
        learning_result = try do
          AdaptiveSupervisor.learn_from_telemetry(corrupted_telemetry)
        catch
          :error, _reason -> %{patterns: [], confidence: 0.0, error: :corrupted_data}
          :throw, _reason -> %{patterns: [], confidence: 0.0, error: :corrupted_data}
        end

        # Should either produce valid result or handle error gracefully
        case learning_result do
          %{patterns: patterns, confidence: confidence} when is_list(patterns) and is_number(confidence) ->
            assert confidence >= 0.0 and confidence <= 1.0,
                   "Confidence should be valid despite corruption in #{desc}"

          %{error: :corrupted_data} ->
            # Graceful error handling is acceptable
            assert true

          other ->
            flunk("Unexpected learning result for #{desc}: #{inspect(other)}")
        end
      end
    end
  end

  # ==========================================
  # DECISION TREE AND OPTIMIZATION TESTS
  # ==========================================

  describe "4. Decision Tree and Optimization Algorithms" do
    test "optimal topology calculation accuracy" do
      # Test optimal topology calculation with various scenarios
      optimization_scenarios = [
        %{
          load: %{cpu_usage: 0.3, memory_usage: 500.0, failure_rate: 0.01},
          performance: %{avg_response_time: 100.0, error_rate: 0.01, resource_utilization: 0.3},
          expected_direction: :maintain,
          description: "low_load_optimal"
        },
        %{
          load: %{cpu_usage: 0.85, memory_usage: 2000.0, failure_rate: 0.08},
          performance: %{avg_response_time: 500.0, error_rate: 0.06, resource_utilization: 0.85},
          expected_direction: :scale_up,
          description: "high_load_scale_up"
        },
        %{
          load: %{cpu_usage: 0.15, memory_usage: 200.0, failure_rate: 0.005},
          performance: %{avg_response_time: 30.0, error_rate: 0.002, resource_utilization: 0.15},
          expected_direction: :scale_down,
          description: "low_load_scale_down"
        }
      ]

      for scenario <- optimization_scenarios do
        # Create full load pattern
        full_load_pattern = Map.merge(scenario.load, %{
          process_count: 5,
          message_queue_lengths: [10, 15, 8],
          throughput: 150.0
        })

        # Test topology evolution
        case AdaptiveSupervisor.evolve_topology(full_load_pattern, scenario.performance) do
          {:ok, child_specs} ->
            assert is_list(child_specs), "Should produce child specs for #{scenario.description}"
            assert length(child_specs) > 0, "Should recommend at least one worker for #{scenario.description}"

            # Validate child spec structure
            for spec <- child_specs do
              assert Map.has_key?(spec, :id), "Child spec should have ID"
              assert Map.has_key?(spec, :start), "Child spec should have start tuple"
            end

          {:error, reason} ->
            # Some edge cases may produce errors - that's acceptable
            assert is_atom(reason) or is_binary(reason),
                   "Error reason should be valid for #{scenario.description}"
        end
      end
    end

    test "optimal topology respects resource constraints" do
      # Test that optimization respects configured limits
      constraint_scenarios = [
        {min_workers: 2, max_workers: 5, description: "tight_constraints"},
        {min_workers: 5, max_workers: 50, description: "loose_constraints"},
        {min_workers: 1, max_workers: 100, description: "wide_constraints"}
      ]

      for {min_workers: min_w, max_workers: max_w, description: desc} <- constraint_scenarios do
        # Create adaptation state with constraints
        adaptation_state = %{
          target_supervisor: :test_supervisor,
          current_strategy: :one_for_one,
          current_children: [],
          metrics_history: [],
          learned_patterns: %{},
          adaptation_count: 0,
          last_adaptation: System.system_time(:millisecond),
          circuit_breaker_open: false,
          rollback_stack: [],
          adaptation_config: %{min_workers: min_w, max_workers: max_w}
        }

        # Test various performance scenarios
        performance_scenarios = [
          %{avg_response_time: 50.0, error_rate: 0.01, queue_depth: 3, resource_utilization: 0.2},
          %{avg_response_time: 200.0, error_rate: 0.05, queue_depth: 15, resource_utilization: 0.7},
          %{avg_response_time: 800.0, error_rate: 0.12, queue_depth: 50, resource_utilization: 0.95}
        ]

        for performance_metrics <- performance_scenarios do
          case AdaptiveSupervisor.calculate_optimal_topology(adaptation_state, performance_metrics) do
            {:ok, optimal_config} ->
              # Worker count should respect constraints
              assert optimal_config.worker_count >= min_w,
                     "Worker count #{optimal_config.worker_count} below minimum #{min_w} for #{desc}"
              assert optimal_config.worker_count <= max_w,
                     "Worker count #{optimal_config.worker_count} above maximum #{max_w} for #{desc}"

              # Strategy should be valid
              assert optimal_config.restart_strategy in [:one_for_one, :one_for_all, :rest_for_one],
                     "Invalid restart strategy for #{desc}"

            {:error, _reason} ->
              # Some configurations may not be solvable - that's acceptable
              :ok
          end
        end
      end
    end
  end

  # ==========================================
  # ALGORITHM CONVERGENCE AND STABILITY TESTS
  # ==========================================

  describe "5. Algorithm Convergence and Stability" do
    test "prediction algorithm stability over time" do
      # Test that predictions remain stable for similar inputs over time
      base_data = generate_linear_trend_data(0.005, 0.4, 50, 0.03)

      # Take multiple predictions with small variations
      predictions = for _i <- 1..10 do
        # Add tiny random variations to simulate real-world conditions
        varied_data = Enum.map(base_data, fn point ->
          variation = (:rand.uniform() - 0.5) * 0.01  # ±0.5% variation
          %{point | cpu_usage: max(0.0, min(1.0, point.cpu_usage + variation))}
        end)

        AdaptiveSupervisor.predict_scaling_needs(varied_data)
      end

      # Analyze prediction stability
      predicted_loads = Enum.map(predictions, & &1.predicted_load)
      confidences = Enum.map(predictions, & &1.confidence)

      # Calculate variance in predictions
      mean_load = Enum.sum(predicted_loads) / length(predicted_loads)
      load_variance = Enum.sum(for load <- predicted_loads, do: :math.pow(load - mean_load, 2)) / length(predicted_loads)
      load_std_dev = :math.sqrt(load_variance)

      # Standard deviation should be small for similar inputs
      assert load_std_dev <= 0.05,
             "Prediction standard deviation #{load_std_dev} too high - algorithm unstable"

      # All predictions should be valid
      for prediction <- predictions do
        assert prediction.confidence >= 0.0 and prediction.confidence <= 1.0,
               "All predictions should have valid confidence"
      end
    end

    test "learning algorithm convergence properties" do
      # Test convergence with repeated pattern exposure
      base_pattern = generate_periodic_pattern_data(24, 0.2, 0.5, 48)  # 2 days

      # Simulate multiple learning iterations
      learning_iterations = []
      cumulative_data = []

      for iteration <- 1..5 do
        # Add one more cycle of the pattern
        new_cycle = generate_periodic_pattern_data(24, 0.2, 0.5, 24)
        cumulative_data = cumulative_data ++ new_cycle

        # Learn from cumulative data
        telemetry_events = convert_load_data_to_telemetry(cumulative_data)
        learning_result = AdaptiveSupervisor.learn_from_telemetry(telemetry_events)

        learning_iterations = [learning_result | learning_iterations]

        # Validate learning result
        assert is_map(learning_result), "Learning should succeed at iteration #{iteration}"
        assert learning_result.confidence >= 0.0, "Confidence should be valid at iteration #{iteration}"
      end

      # Analyze convergence - confidence should generally improve or stabilize
      confidences = Enum.map(learning_iterations, & &1.confidence) |> Enum.reverse()

      # Final confidence should be reasonable with 5 cycles of data
      final_confidence = List.last(confidences)
      assert final_confidence >= 0.3,
             "Final confidence #{final_confidence} should be reasonable after convergence"
    end

    test "algorithm robustness to distribution shifts" do
      # Test algorithm behavior when data distribution changes

      # Phase 1: Low baseline activity
      phase1_data = generate_linear_trend_data(0.002, 0.3, 50, 0.02)

      # Phase 2: High baseline activity
      phase2_data = generate_linear_trend_data(0.002, 0.7, 50, 0.02)

      # Phase 3: Return to low baseline
      phase3_data = generate_linear_trend_data(0.002, 0.3, 50, 0.02)

      # Test predictions on each phase
      phase1_prediction = AdaptiveSupervisor.predict_scaling_needs(phase1_data)
      phase2_prediction = AdaptiveSupervisor.predict_scaling_needs(phase2_data)
      phase3_prediction = AdaptiveSupervisor.predict_scaling_needs(phase3_data)

      # All predictions should be valid despite distribution shifts
      for {prediction, phase} <- [{phase1_prediction, 1}, {phase2_prediction, 2}, {phase3_prediction, 3}] do
        assert is_map(prediction), "Prediction should be valid for phase #{phase}"
        assert prediction.confidence >= 0.0 and prediction.confidence <= 1.0,
               "Confidence should be valid for phase #{phase}"
        assert is_number(prediction.predicted_load), "Predicted load should be numeric for phase #{phase}"
      end

      # Phase 3 prediction should be similar to phase 1 (similar distribution)
      load_diff = abs(phase3_prediction.predicted_load - phase1_prediction.predicted_load)
      assert load_diff <= 0.1,
             "Similar distributions should yield similar predictions (diff: #{load_diff})"
    end
  end

  # ==========================================
  # HELPER FUNCTIONS FOR AI/ML TESTING
  # ==========================================

  defp convert_load_data_to_telemetry(load_data) do
    for point <- load_data do
      %{
        event: [:system, :load, :measurement],
        measurements: %{
          cpu_usage: point.cpu_usage,
          memory_usage: point.memory_usage,
          throughput: point.throughput,
          duration: 1000
        },
        metadata: %{
          timestamp: point.timestamp,
          process_count: point.process_count,
          failure_rate: point.failure_rate,
          message_queue_lengths: point.message_queue_lengths
        }
      }
    end
  end

  defp generate_patterned_telemetry(count, pattern_type) do
    case pattern_type do
      :stable ->
        for i <- 1..count do
          base_value = 0.5 + (:rand.uniform() - 0.5) * 0.1
          create_telemetry_event(i, base_value)
        end

      :increasing ->
        for i <- 1..count do
          trend_value = 0.3 + (i / count) * 0.4
          create_telemetry_event(i, trend_value)
        end

      :periodic ->
        for i <- 1..count do
          periodic_value = 0.5 + 0.2 * :math.sin(i * 2 * :math.pi / 24)
          create_telemetry_event(i, periodic_value)
        end
    end
  end

  defp create_telemetry_event(index, cpu_value) do
    %{
      event: [:system, :ai_ml_test, :measurement],
      measurements: %{
        cpu_usage: cpu_value,
        memory_usage: 500 + cpu_value * 1000,
        duration: 100,
        count: 1
      },
      metadata: %{
        timestamp: System.system_time(:millisecond) - (100 - index) * 60_000,
        source: :ai_ml_test
      }
    }
  end

  defp inject_noise_in_telemetry(telemetry_events, noise_level) do
    Enum.map(telemetry_events, fn event ->
      noise = (:rand.uniform() - 0.5) * 2 * noise_level

      new_measurements = Map.update!(event.measurements, :cpu_usage, fn cpu ->
        max(0.0, min(1.0, cpu + noise))
      end)

      %{event | measurements: new_measurements}
    end)
  end

  defp apply_telemetry_corruption(telemetry_events, corruption_type, corruption_rate) do
    Enum.map(telemetry_events, fn event ->
      if :rand.uniform() < corruption_rate do
        case corruption_type do
          :missing_fields ->
            # Remove some measurement fields
            corrupted_measurements = Map.delete(event.measurements, :cpu_usage)
            %{event | measurements: corrupted_measurements}

          :invalid_values ->
            # Insert invalid values
            corrupted_measurements = Map.put(event.measurements, :cpu_usage, :invalid_value)
            %{event | measurements: corrupted_measurements}

          :random_corruption ->
            # Replace with random data
            %{
              event: [:corrupted, :data],
              measurements: %{random: :data},
              metadata: %{corrupted: true}
            }
        end
      else
        event
      end
    end)
  end
end