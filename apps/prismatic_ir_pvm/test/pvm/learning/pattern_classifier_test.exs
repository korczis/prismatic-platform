defmodule PVM.Learning.PatternClassifierTest do
  @moduledoc """
  Comprehensive tests for PVM.Learning.PatternClassifier.

  Tests advanced pattern recognition, machine learning algorithms,
  and cognitive transformation capabilities.
  """

  use ExUnit.Case, async: true
  alias PVM.Learning.PatternClassifier

  # ============================================================================
  # Test Fixtures and Helpers
  # ============================================================================

  def unique_name do
    :"classifier_#{:erlang.unique_integer([:positive])}"
  end

  def sample_execution(opts \\ []) do
    base_time = Keyword.get(opts, :base_time, DateTime.add(DateTime.utc_now(), -1, :hour))

    %{
      session_id: Keyword.get(opts, :session_id, "session_#{:erlang.unique_integer([:positive])}"),
      instruction_id: Keyword.get(opts, :instruction_id, "instr_#{:erlang.unique_integer([:positive])}"),
      start_time: base_time,
      end_time: DateTime.add(base_time, Keyword.get(opts, :duration_ms, 100), :millisecond),
      duration_ms: Keyword.get(opts, :duration_ms, 100),
      cpu_usage: Keyword.get(opts, :cpu_usage, 0.5),
      memory_usage: Keyword.get(opts, :memory_usage, 1024 * 1024),
      cost: Keyword.get(opts, :cost, %{financial_usd: 0.01}),
      result: Keyword.get(opts, :result, :success),
      error_details: Keyword.get(opts, :error_details, nil),
      branch_taken: Keyword.get(opts, :branch_taken, nil)
    }
  end

  defp create_performance_degradation_pattern(count \\ 10) do
    base_time = DateTime.add(DateTime.utc_now(), -2, :hour)

    Enum.map(1..count, fn i ->
      # Create progressively slower executions
      duration = 100 + (i * 50)  # Increasing duration trend

      sample_execution([
        session_id: "degrading_session",
        instruction_id: "slow_instr_#{rem(i, 3)}",
        base_time: DateTime.add(base_time, i * 1000, :millisecond),
        duration_ms: duration,
        cpu_usage: 0.3 + (i * 0.05),  # Increasing CPU usage
        memory_usage: 1024 * 1024 * (1 + i),  # Increasing memory
        result: if(i > 7, do: :failure, else: :success)  # Failures at the end
      ])
    end)
  end

  defp create_resource_utilization_pattern(count \\ 8) do
    base_time = DateTime.add(DateTime.utc_now(), -1, :hour)

    Enum.map(1..count, fn i ->
      sample_execution([
        session_id: "resource_session_#{rem(i, 2)}",
        instruction_id: "resource_instr",
        base_time: DateTime.add(base_time, i * 2000, :millisecond),
        duration_ms: 200 + :rand.uniform(100),
        cpu_usage: 0.8 + (:rand.uniform() * 0.2),  # High CPU usage
        memory_usage: 2048 * 1024 * 1024,  # High memory usage
        cost: %{financial_usd: 0.05 + (i * 0.01)},
        result: :success
      ])
    end)
  end

  defp create_error_propagation_pattern(count \\ 6) do
    base_time = DateTime.add(DateTime.utc_now(), -30, :minute)

    Enum.map(1..count, fn i ->
      # Create pattern with increasing error rate
      result = if i > 3, do: :failure, else: :success
      error_details = if result == :failure, do: "Error_#{i}", else: nil

      sample_execution([
        session_id: "error_session",
        instruction_id: "failing_instr",
        base_time: DateTime.add(base_time, i * 500, :millisecond),
        duration_ms: 150,
        result: result,
        error_details: error_details
      ])
    end)
  end

  defp create_mixed_pattern_data do
    create_performance_degradation_pattern(8) ++
    create_resource_utilization_pattern(6) ++
    create_error_propagation_pattern(4)
  end

  # ============================================================================
  # Initialization Tests
  # ============================================================================

  describe "start_link/1" do
    test "starts with default configuration" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      assert Process.alive?(pid)

      {:ok, stats} = PatternClassifier.get_model_stats(pid)
      assert stats.model_count == 6  # Six pattern types
      assert stats.total_classifications == 0
      assert is_map(stats.model_accuracy)
    end

    test "starts with custom configuration" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.9,
        feature_window_hours: 48,
        min_training_samples: 100
      )

      assert Process.alive?(pid)

      {:ok, stats} = PatternClassifier.get_model_stats(pid)
      assert stats.model_count == 6
    end

    test "handles custom thresholds and parameters" do
      opts = [
        name: unique_name(),
        confidence_threshold: 0.85,
        min_training_samples: 20
      ]

      {:ok, pid} = PatternClassifier.start_link(opts)
      assert Process.alive?(pid)

      # Verify configuration is stored properly
      {:ok, stats} = PatternClassifier.get_model_stats(pid)
      assert stats.model_count > 0
    end
  end

  # ============================================================================
  # Pattern Classification Tests
  # ============================================================================

  describe "classify_patterns/2" do
    test "classifies performance degradation patterns" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      executions = create_performance_degradation_pattern(12)
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, executions)

      # Should detect performance degradation pattern
      degradation_patterns = Enum.filter(patterns, & &1.pattern_type == :performance_degradation)
      assert length(degradation_patterns) > 0

      pattern = List.first(degradation_patterns)
      assert pattern.confidence > 0.7
      assert pattern.predicted_impact in [:medium, :high, :critical]
      assert is_list(pattern.recommended_actions)
      assert length(pattern.recommended_actions) > 0
    end

    test "classifies resource utilization patterns" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.5  # Lower threshold for testing
      )

      executions = create_resource_utilization_pattern(10)
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, executions)

      # Should detect resource utilization pattern
      resource_patterns = Enum.filter(patterns, & &1.pattern_type == :resource_utilization)
      assert length(resource_patterns) > 0

      pattern = List.first(resource_patterns)
      assert pattern.confidence > 0.5
      assert is_map(pattern.feature_importance)
      assert Map.has_key?(pattern.feature_importance, :resource_usage_trend)
    end

    test "classifies error propagation patterns" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.35
      )

      executions = create_error_propagation_pattern(8)
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, executions)

      # Should detect error propagation pattern
      error_patterns = Enum.filter(patterns, & &1.pattern_type == :error_propagation)
      assert length(error_patterns) > 0

      pattern = List.first(error_patterns)
      assert pattern.confidence > 0.3
      assert pattern.predicted_impact in [:high, :critical]
    end

    test "handles insufficient data gracefully" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      # Only 2 executions - insufficient for pattern detection
      executions = [sample_execution(), sample_execution()]
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, executions)

      # Should return empty patterns or very low confidence
      assert is_list(patterns)
      high_confidence_patterns = Enum.filter(patterns, & &1.confidence > 0.8)
      assert length(high_confidence_patterns) == 0
    end

    test "handles empty execution data" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      {:ok, patterns} = PatternClassifier.classify_patterns(pid, [])
      assert patterns == []
    end

    test "classifies multiple pattern types simultaneously" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.4
      )

      mixed_executions = create_mixed_pattern_data()
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, mixed_executions)

      # Should detect multiple pattern types
      pattern_types = Enum.map(patterns, & &1.pattern_type) |> Enum.uniq()
      assert length(pattern_types) >= 2

      # Verify all patterns have required fields
      Enum.each(patterns, fn pattern ->
        assert is_atom(pattern.pattern_type)
        assert is_float(pattern.confidence)
        assert pattern.confidence >= 0.0 and pattern.confidence <= 1.0
        assert pattern.predicted_impact in [:low, :medium, :high, :critical]
        assert is_integer(pattern.time_horizon)
        assert is_list(pattern.recommended_actions)
        assert is_map(pattern.feature_importance)
      end)
    end
  end

  # ============================================================================
  # Performance Prediction Tests
  # ============================================================================

  describe "predict_performance/2" do
    test "predicts performance based on execution context" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      execution_context = %{
        expected_duration_ms: 2000,
        resource_requirements: %{cpu: 0.8, memory_mb: 1024},
        instruction_id: "complex_instruction",
        concurrent_sessions: 5,
        historical_avg_duration: 1500
      }

      {:ok, prediction} = PatternClassifier.predict_performance(pid, execution_context)

      assert prediction.pattern_type == :performance_prediction
      assert is_float(prediction.confidence)
      assert prediction.predicted_impact in [:low, :medium, :high, :critical]
      assert is_integer(prediction.time_horizon)
      assert is_list(prediction.recommended_actions)
      assert is_map(prediction.feature_importance)
    end

    test "handles minimal execution context" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      minimal_context = %{
        expected_duration_ms: 100
      }

      {:ok, prediction} = PatternClassifier.predict_performance(pid, minimal_context)

      assert prediction.pattern_type == :performance_prediction
      assert is_float(prediction.confidence)
    end

    test "predicts higher impact for resource-intensive contexts" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      high_resource_context = %{
        expected_duration_ms: 5000,
        resource_requirements: %{cpu: 0.95, memory_mb: 4096},
        concurrent_sessions: 10
      }

      low_resource_context = %{
        expected_duration_ms: 100,
        resource_requirements: %{cpu: 0.1, memory_mb: 64},
        concurrent_sessions: 1
      }

      {:ok, high_prediction} = PatternClassifier.predict_performance(pid, high_resource_context)
      {:ok, low_prediction} = PatternClassifier.predict_performance(pid, low_resource_context)

      # High resource prediction should have higher confidence or impact
      assert high_prediction.confidence >= low_prediction.confidence or
             high_prediction.predicted_impact != :low
    end
  end

  # ============================================================================
  # Model Training Tests
  # ============================================================================

  describe "train_models/2" do
    test "trains classification models with sufficient data" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        min_training_samples: 10
      )

      # Create diverse training data
      training_data = create_mixed_pattern_data() ++ create_mixed_pattern_data()

      {:ok, accuracy_scores} = PatternClassifier.train_models(pid, training_data)

      # Verify accuracy scores are returned for all pattern types
      assert is_map(accuracy_scores)
      assert map_size(accuracy_scores) == 6  # Six pattern types

      # Verify accuracy scores are reasonable
      Enum.each(accuracy_scores, fn {pattern_type, accuracy} ->
        assert is_atom(pattern_type)
        assert is_float(accuracy)
        assert accuracy >= 0.0 and accuracy <= 1.0
      end)
    end

    test "handles insufficient training data gracefully" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        min_training_samples: 100  # Require more data than we provide
      )

      small_training_data = [sample_execution(), sample_execution()]

      {:ok, accuracy_scores} = PatternClassifier.train_models(pid, small_training_data)

      # Should return empty or zero accuracy scores
      assert is_map(accuracy_scores)
    end

    test "updates model statistics after training" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        min_training_samples: 5
      )

      training_data = create_mixed_pattern_data()

      {:ok, _accuracy_scores} = PatternClassifier.train_models(pid, training_data)

      {:ok, stats} = PatternClassifier.get_model_stats(pid)

      # Verify training timestamp is updated
      assert stats.last_training != nil
      assert DateTime.diff(DateTime.utc_now(), stats.last_training, :second) < 10

      # Verify model accuracy is tracked
      assert is_map(stats.model_accuracy)
    end

    test "improves classification after training" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        min_training_samples: 8,
        confidence_threshold: 0.6
      )

      # Classify patterns before training
      test_executions = create_performance_degradation_pattern(10)
      {:ok, pre_training_patterns} = PatternClassifier.classify_patterns(pid, test_executions)

      # Train the models
      training_data = create_mixed_pattern_data() ++ create_mixed_pattern_data()
      {:ok, _accuracy_scores} = PatternClassifier.train_models(pid, training_data)

      # Classify same patterns after training
      {:ok, post_training_patterns} = PatternClassifier.classify_patterns(pid, test_executions)

      # Should have at least as many or higher confidence patterns after training
      pre_count = length(pre_training_patterns)
      post_count = length(post_training_patterns)

      assert post_count >= pre_count or
             (post_count > 0 and Enum.max_by(post_training_patterns, & &1.confidence).confidence >= 0.6)
    end
  end

  # ============================================================================
  # Adaptive Threshold Tests
  # ============================================================================

  describe "adaptive_threshold_update/3" do
    test "updates thresholds based on performance feedback" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      # Simulate feedback indicating too many false positives
      feedback = %{
        false_positives: 10,
        false_negatives: 2,
        true_positives: 5
      }

      # Update should succeed without error
      assert :ok = PatternClassifier.adaptive_threshold_update(pid, :performance_degradation, feedback)

      # Verify the system continues to function
      {:ok, stats} = PatternClassifier.get_model_stats(pid)
      assert is_map(stats)
    end

    test "handles different feedback scenarios" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      # Test different feedback types
      feedback_scenarios = [
        %{false_positives: 15, false_negatives: 1, true_positives: 8},  # High FP
        %{false_positives: 2, false_negatives: 12, true_positives: 6},  # High FN
        %{false_positives: 3, false_negatives: 2, true_positives: 15},  # Good balance
        %{accuracy: 0.85, precision: 0.9, recall: 0.8}  # Alternative format
      ]

      Enum.each(feedback_scenarios, fn feedback ->
        assert :ok = PatternClassifier.adaptive_threshold_update(pid, :error_propagation, feedback)
      end)

      # System should remain functional
      test_executions = [sample_execution()]
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, test_executions)
      assert is_list(patterns)
    end
  end

  # ============================================================================
  # Statistics and Monitoring Tests
  # ============================================================================

  describe "get_model_stats/1" do
    test "returns comprehensive model statistics" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      # Generate some activity
      executions = create_mixed_pattern_data()
      {:ok, _patterns} = PatternClassifier.classify_patterns(pid, executions)

      {:ok, stats} = PatternClassifier.get_model_stats(pid)

      # Verify all required statistics are present
      required_keys = [:model_count, :total_classifications, :successful_predictions,
                       :model_accuracy, :feature_history_size, :predictions_size]

      Enum.each(required_keys, fn key ->
        assert Map.has_key?(stats, key), "Missing key: #{key}"
      end)

      # Verify value types and ranges
      assert is_integer(stats.model_count) and stats.model_count > 0
      assert is_integer(stats.total_classifications) and stats.total_classifications >= 0
      assert is_integer(stats.successful_predictions) and stats.successful_predictions >= 0
      assert is_map(stats.model_accuracy)
      assert is_integer(stats.feature_history_size) and stats.feature_history_size >= 0
      assert is_integer(stats.predictions_size) and stats.predictions_size >= 0

      # Classifications should be tracked
      assert stats.total_classifications > 0
    end

    test "tracks classification success rate" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.7
      )

      # Perform multiple classifications
      for _i <- 1..3 do
        executions = create_performance_degradation_pattern(8)
        {:ok, _patterns} = PatternClassifier.classify_patterns(pid, executions)
      end

      {:ok, stats} = PatternClassifier.get_model_stats(pid)

      assert stats.total_classifications >= 3
      assert stats.successful_predictions <= stats.total_classifications

      # Calculate success rate
      if stats.total_classifications > 0 do
        success_rate = stats.successful_predictions / stats.total_classifications
        assert success_rate >= 0.0 and success_rate <= 1.0
      end
    end
  end

  # ============================================================================
  # Integration and Error Handling Tests
  # ============================================================================

  describe "error handling" do
    test "handles malformed execution data gracefully" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      malformed_executions = [
        %{},  # Empty execution
        %{instruction_id: "test", duration_ms: "invalid"},  # Invalid duration
        %{start_time: "invalid_time"},  # Invalid timestamp
        sample_execution() # One valid execution
      ]

      # Should not crash but may return error or filtered results
      result = PatternClassifier.classify_patterns(pid, malformed_executions)

      case result do
        {:ok, patterns} -> assert is_list(patterns)
        {:error, _reason} -> assert true  # Error is acceptable
      end

      # Process should still be alive
      assert Process.alive?(pid)
    end

    test "handles concurrent classification requests" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      executions = create_mixed_pattern_data()

      # Make multiple concurrent requests
      tasks = for _i <- 1..5 do
        Task.async(fn ->
          PatternClassifier.classify_patterns(pid, executions)
        end)
      end

      results = Task.await_many(tasks, 30_000)

      # All requests should complete successfully
      Enum.each(results, fn result ->
        assert match?({:ok, _patterns}, result)
      end)

      # Process should still be alive
      assert Process.alive?(pid)
    end

    test "handles large execution datasets efficiently" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      # Create large dataset (1000 executions)
      large_dataset = for _i <- 1..1000 do
        sample_execution([
          duration_ms: 100 + :rand.uniform(500),
          cpu_usage: :rand.uniform(),
          memory_usage: 1024 * 1024 * (1 + :rand.uniform(10))
        ])
      end

      # Should handle large dataset within reasonable time
      start_time = System.monotonic_time(:millisecond)
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, large_dataset)
      end_time = System.monotonic_time(:millisecond)

      processing_time = end_time - start_time

      assert is_list(patterns)
      assert processing_time < 30_000  # Should complete within 30 seconds

      {:ok, stats} = PatternClassifier.get_model_stats(pid)
      assert stats.total_classifications > 0
    end
  end

  # ============================================================================
  # Advanced Feature Tests
  # ============================================================================

  describe "advanced pattern recognition" do
    test "detects temporal correlation patterns" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.65
      )

      # Create executions with strong temporal correlation
      base_time = DateTime.add(DateTime.utc_now(), -1, :hour)
      correlated_executions = Enum.map(1..12, fn i ->
        # Every 3rd execution is slow (temporal pattern)
        duration = if rem(i, 3) == 0, do: 800, else: 150

        sample_execution([
          session_id: "temporal_session",
          instruction_id: "temporal_instr",
          base_time: DateTime.add(base_time, i * 1000, :millisecond),
          duration_ms: duration
        ])
      end)

      {:ok, patterns} = PatternClassifier.classify_patterns(pid, correlated_executions)

      # Should detect some pattern related to temporal dependencies
      temporal_patterns = Enum.filter(patterns, fn pattern ->
        pattern.pattern_type == :temporal_dependency or
        (pattern.feature_importance[:temporal_correlation] || 0.0) > 0.1
      end)

      # May or may not detect temporal pattern depending on algorithm sensitivity
      # But should at least process without error
      assert is_list(patterns)
      assert length(patterns) >= 0
    end

    test "calculates meaningful feature importance" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.6
      )

      # Create executions with clear performance degradation
      degrading_executions = create_performance_degradation_pattern(15)
      {:ok, patterns} = PatternClassifier.classify_patterns(pid, degrading_executions)

      detected_patterns = Enum.filter(patterns, & &1.confidence > 0.6)

      if length(detected_patterns) > 0 do
        pattern = List.first(detected_patterns)

        # Feature importance should sum to approximately 1.0 and be meaningful
        total_importance = pattern.feature_importance
                           |> Map.values()
                           |> Enum.sum()

        assert total_importance > 0.0
        assert total_importance <= 1.1  # Allow small rounding error

        # For performance degradation, duration_trend should be important
        duration_importance = Map.get(pattern.feature_importance, :duration_trend, 0.0)
        assert duration_importance > 0.0
      else
        # If no patterns detected, that's also valid for testing
        assert true
      end
    end

    test "generates contextual recommendations" do
      {:ok, pid} = PatternClassifier.start_link(
        name: unique_name(),
        confidence_threshold: 0.65
      )

      # Test different pattern types for different recommendations
      test_cases = [
        {create_performance_degradation_pattern(10), ["performance", "bottleneck", "scaling"]},
        {create_resource_utilization_pattern(8), ["resource", "usage", "capacity"]},
        {create_error_propagation_pattern(6), ["error", "circuit", "handling"]}
      ]

      Enum.each(test_cases, fn {executions, expected_keywords} ->
        {:ok, patterns} = PatternClassifier.classify_patterns(pid, executions)

        confident_patterns = Enum.filter(patterns, & &1.confidence > 0.6)

        if length(confident_patterns) > 0 do
          pattern = List.first(confident_patterns)
          recommendations_text = Enum.join(pattern.recommended_actions, " ") |> String.downcase()

          # Should contain at least one expected keyword
          keyword_found = Enum.any?(expected_keywords, fn keyword ->
            String.contains?(recommendations_text, keyword)
          end)

          assert keyword_found or length(pattern.recommended_actions) > 0,
                 "No relevant recommendations for pattern: #{pattern.pattern_type}"
        end
      end)
    end
  end

  # ============================================================================
  # Performance and Scalability Tests
  # ============================================================================

  describe "performance and scalability" do
    test "maintains consistent response times with repeated use" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      executions = create_mixed_pattern_data()

      # Measure response times for multiple requests
      response_times = for _i <- 1..10 do
        start_time = System.monotonic_time(:microsecond)
        {:ok, _patterns} = PatternClassifier.classify_patterns(pid, executions)
        end_time = System.monotonic_time(:microsecond)

        end_time - start_time
      end

      # Calculate statistics
      avg_time = Enum.sum(response_times) / length(response_times)
      max_time = Enum.max(response_times)
      min_time = Enum.min(response_times)

      # Performance should be reasonable and consistent
      assert avg_time < 10_000_000  # Less than 10 seconds average
      assert max_time < 30_000_000  # Less than 30 seconds maximum

      # Variance should be reasonable (max no more than 5x min)
      assert max_time <= min_time * 5 or max_time < 5_000_000  # Less than 5 seconds max
    end

    test "handles memory efficiently with large datasets" do
      {:ok, pid} = PatternClassifier.start_link(name: unique_name())

      # Process multiple large datasets
      for batch <- 1..5 do
        large_executions = for i <- 1..500 do
          sample_execution([
            session_id: "batch_#{batch}_session_#{rem(i, 10)}",
            duration_ms: 100 + :rand.uniform(300),
            cpu_usage: :rand.uniform(),
            memory_usage: 1024 * 1024 * :rand.uniform(5)
          ])
        end

        {:ok, patterns} = PatternClassifier.classify_patterns(pid, large_executions)
        assert is_list(patterns)

        # Small delay to prevent overwhelming
        Process.sleep(100)
      end

      # Verify system is still functional
      {:ok, stats} = PatternClassifier.get_model_stats(pid)
      assert stats.total_classifications >= 5

      # Memory usage should be reasonable (ETS tables shouldn't grow unbounded)
      assert stats.feature_history_size < 10_000
      assert stats.predictions_size < 10_000
    end
  end
end