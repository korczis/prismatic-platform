defmodule PrismaticCzechAutocrawler.L3Meta.StrategyOptimizerTest do
  @moduledoc """
  Comprehensive test suite for L3 meta-learning and strategy optimization.

  Tests machine learning-driven performance optimization, adaptive learning,
  and strategic decision making for Czech registry crawling operations.
  """

  # GenServer tests need sequential execution
  use ExUnit.Case, async: false
  use ExUnitProperties
  alias PrismaticCzechAutocrawler.L3Meta.StrategyOptimizer

  describe "start_link/1 and basic GenServer functionality" do
    test "starts optimizer with default configuration" do
      assert {:ok, pid} = StrategyOptimizer.start_link([])
      assert Process.alive?(pid)

      # Test initial state
      state = :sys.get_state(pid)
      assert state.learning_rate > 0.0
      assert state.adaptation_threshold > 0.0
      assert is_map(state.performance_history)

      GenServer.stop(pid)
    end

    test "starts optimizer with custom configuration" do
      opts = [
        learning_rate: 0.05,
        adaptation_threshold: 0.15,
        max_history_size: 500
      ]

      assert {:ok, pid} = StrategyOptimizer.start_link(opts)
      state = :sys.get_state(pid)

      assert state.learning_rate == 0.05
      assert state.adaptation_threshold == 0.15
      assert state.max_history_size == 500

      GenServer.stop(pid)
    end

    test "handles invalid configuration gracefully" do
      invalid_opts = [
        # Invalid negative rate
        learning_rate: -1.0,
        # Invalid threshold > 1.0
        adaptation_threshold: 1.5
      ]

      assert {:error, reason} = StrategyOptimizer.start_link(invalid_opts)
      assert reason =~ "Invalid configuration"
    end
  end

  describe "optimize_strategy/2" do
    setup do
      {:ok, pid} = StrategyOptimizer.start_link([])
      %{optimizer: pid}
    end

    test "optimizes strategy based on current performance", %{optimizer: pid} do
      performance_data = %{
        # entities/hour
        throughput: 450,
        # 5% errors
        error_rate: 0.05,
        # 82% quality
        quality_score: 0.82,
        # 2.5s average
        response_time: 2500,
        registry_distribution: %{
          ares: 0.6,
          justice: 0.3,
          cuzk: 0.1
        },
        time_patterns: %{
          peak_hours: [9, 10, 11, 14, 15],
          success_by_hour: %{
            9 => 0.95,
            10 => 0.92,
            11 => 0.88,
            14 => 0.90,
            15 => 0.85,
            16 => 0.75
          }
        }
      }

      assert {:ok, strategy} = StrategyOptimizer.optimize_strategy(pid, performance_data)

      # Strategy should contain optimization recommendations
      assert %{
               recommendations: recommendations,
               predicted_improvement: improvement,
               confidence: confidence,
               strategy_changes: changes
             } = strategy

      assert is_list(recommendations) and length(recommendations) > 0
      assert improvement.throughput >= 0.0
      assert confidence >= 0.0 and confidence <= 1.0
      assert is_map(changes)

      # Should recommend improvements based on current performance
      assert Enum.any?(recommendations, fn rec ->
               rec.type in [
                 :rate_limiting,
                 :registry_balancing,
                 :error_reduction,
                 :timing_optimization
               ]
             end)
    end

    test "adapts recommendations to poor performance", %{optimizer: pid} do
      poor_performance = %{
        # Low throughput
        throughput: 120,
        # High error rate
        error_rate: 0.25,
        # Poor quality
        quality_score: 0.45,
        # Slow responses
        response_time: 8000,
        registry_distribution: %{
          # Over-reliance on one source
          ares: 0.9,
          justice: 0.1,
          cuzk: 0.0
        }
      }

      assert {:ok, strategy} = StrategyOptimizer.optimize_strategy(pid, poor_performance)

      # Should prioritize critical fixes
      critical_recommendations =
        Enum.filter(strategy.recommendations, &(&1.priority == :critical))

      assert length(critical_recommendations) >= 2

      # Should recommend load balancing
      load_balance_rec = Enum.find(strategy.recommendations, &(&1.type == :registry_balancing))
      assert load_balance_rec != nil
      assert load_balance_rec.target_distribution != poor_performance.registry_distribution

      # Should recommend error reduction
      error_reduction_rec = Enum.find(strategy.recommendations, &(&1.type == :error_reduction))
      assert error_reduction_rec != nil
      assert error_reduction_rec.target_error_rate < poor_performance.error_rate
    end

    test "learns from historical performance patterns", %{optimizer: pid} do
      # Feed multiple performance samples to build history
      historical_data = [
        %{
          timestamp: ~N[2024-01-01 09:00:00],
          throughput: 400,
          error_rate: 0.08,
          quality_score: 0.75,
          strategy_applied: "default"
        },
        %{
          timestamp: ~N[2024-01-01 10:00:00],
          throughput: 520,
          error_rate: 0.04,
          quality_score: 0.85,
          strategy_applied: "rate_limited"
        },
        %{
          timestamp: ~N[2024-01-01 11:00:00],
          throughput: 480,
          error_rate: 0.06,
          quality_score: 0.82,
          strategy_applied: "balanced_registries"
        }
      ]

      # Feed historical data
      for data <- historical_data do
        StrategyOptimizer.record_performance(pid, data)
      end

      current_performance = %{
        throughput: 350,
        error_rate: 0.12,
        quality_score: 0.70
      }

      assert {:ok, strategy} = StrategyOptimizer.optimize_strategy(pid, current_performance)

      # Should learn that "rate_limited" strategy performed best
      rate_limit_rec = Enum.find(strategy.recommendations, &(&1.type == :rate_limiting))
      assert rate_limit_rec != nil
      # High confidence due to historical success
      assert rate_limit_rec.confidence >= 0.7
    end

    test "predicts performance improvements accurately", %{optimizer: pid} do
      baseline_performance = %{
        throughput: 300,
        error_rate: 0.10,
        quality_score: 0.75,
        response_time: 3000
      }

      assert {:ok, strategy} = StrategyOptimizer.optimize_strategy(pid, baseline_performance)

      # Predictions should be realistic and bounded
      assert strategy.predicted_improvement.throughput >= 0.0
      # Max 100% improvement
      assert strategy.predicted_improvement.throughput <= 2.0

      assert strategy.predicted_improvement.error_rate <= 0.0
      # Can't reduce errors by more than current rate
      assert strategy.predicted_improvement.error_rate >= -0.09

      assert strategy.predicted_improvement.quality_score >= 0.0
      # Max 25% quality improvement
      assert strategy.predicted_improvement.quality_score <= 0.25

      # Overall improvement score should be reasonable
      assert strategy.predicted_improvement.overall_score >= 0.0
      assert strategy.predicted_improvement.overall_score <= 1.0
    end
  end

  describe "record_performance/2" do
    setup do
      {:ok, pid} = StrategyOptimizer.start_link([])
      %{optimizer: pid}
    end

    test "records performance data correctly", %{optimizer: pid} do
      performance_data = %{
        timestamp: ~N[2024-01-01 12:00:00],
        throughput: 500,
        error_rate: 0.03,
        quality_score: 0.90,
        strategy_applied: "optimized_timing"
      }

      assert :ok = StrategyOptimizer.record_performance(pid, performance_data)

      # Verify data was stored
      state = :sys.get_state(pid)
      assert length(state.performance_history) == 1

      recorded = List.first(state.performance_history)
      assert recorded.throughput == 500
      assert recorded.strategy_applied == "optimized_timing"
    end

    test "maintains maximum history size", %{optimizer: pid} do
      # Configure small history size for testing
      GenServer.cast(pid, {:update_config, %{max_history_size: 3}})

      # Add more records than max size
      for i <- 1..5 do
        performance_data = %{
          timestamp: ~N[2024-01-01 12:00:00] |> NaiveDateTime.add(i * 3600),
          throughput: 400 + i * 10,
          error_rate: 0.05,
          quality_score: 0.8
        }

        StrategyOptimizer.record_performance(pid, performance_data)
      end

      # Should keep only the 3 most recent records
      state = :sys.get_state(pid)
      assert length(state.performance_history) == 3

      # Should keep the most recent ones
      throughputs = Enum.map(state.performance_history, & &1.throughput)
      # Record 5
      assert 450 in throughputs
      # Record 4
      assert 440 in throughputs
      # Record 3
      assert 430 in throughputs
      # Record 1 should be dropped
      refute 410 in throughputs
    end

    test "calculates performance trends", %{optimizer: pid} do
      # Add trending performance data
      trend_data = [
        %{timestamp: ~N[2024-01-01 09:00:00], throughput: 300, error_rate: 0.10},
        %{timestamp: ~N[2024-01-01 10:00:00], throughput: 350, error_rate: 0.08},
        %{timestamp: ~N[2024-01-01 11:00:00], throughput: 400, error_rate: 0.06},
        %{timestamp: ~N[2024-01-01 12:00:00], throughput: 450, error_rate: 0.04}
      ]

      for data <- trend_data do
        StrategyOptimizer.record_performance(pid, data)
      end

      # Get calculated trends
      trends = StrategyOptimizer.get_performance_trends(pid)

      assert trends.throughput.direction == :improving
      assert trends.throughput.rate > 0.0

      assert trends.error_rate.direction == :improving
      # Negative rate = decreasing errors = good
      assert trends.error_rate.rate < 0.0

      assert trends.overall_trend == :improving
    end
  end

  describe "adapt_to_patterns/2" do
    setup do
      {:ok, pid} = StrategyOptimizer.start_link([])
      %{optimizer: pid}
    end

    test "adapts to time-based patterns", %{optimizer: pid} do
      time_patterns = %{
        hourly_success_rates: %{
          # Morning peak
          8 => 0.95,
          9 => 0.92,
          10 => 0.88,
          11 => 0.85,
          # Lunch dip
          12 => 0.70,
          13 => 0.75,
          # Afternoon peak
          14 => 0.90,
          15 => 0.87,
          16 => 0.80,
          # Evening decline
          17 => 0.60
        },
        registry_availability: %{
          ares: %{peak_hours: [8, 9, 14, 15], low_hours: [12, 17]},
          justice: %{peak_hours: [10, 11, 13], low_hours: [8, 16]},
          cuzk: %{peak_hours: [9, 14], low_hours: [12, 13, 17]}
        }
      }

      # Lunch time - low performance period
      current_hour = 12

      adaptation =
        StrategyOptimizer.adapt_to_patterns(pid, time_patterns, %{current_hour: current_hour})

      assert %{
               timing_adjustments: timing,
               registry_routing: routing,
               rate_adjustments: rates
             } = adaptation

      # Should recommend avoiding lunch time or reducing rates
      assert timing.avoid_hours == [12]
      assert timing.preferred_hours == [14, 15]

      # Should route more traffic to registries that perform well at lunch
      # Justice performs better at lunch
      assert routing.justice > routing.ares

      # Should reduce rate during low-performance period
      assert rates.current_multiplier < 1.0
    end

    test "adapts to registry-specific patterns", %{optimizer: pid} do
      registry_patterns = %{
        error_patterns: %{
          ares: %{frequent_errors: ["timeout", "rate_limit"], error_rate: 0.08},
          justice: %{frequent_errors: ["format_error"], error_rate: 0.12},
          cuzk: %{frequent_errors: ["unavailable"], error_rate: 0.15}
        },
        response_patterns: %{
          ares: %{avg_response: 1500, reliability: 0.92},
          justice: %{avg_response: 3000, reliability: 0.85},
          cuzk: %{avg_response: 4500, reliability: 0.78}
        }
      }

      adaptation = StrategyOptimizer.adapt_to_patterns(pid, registry_patterns, %{})

      # Should prioritize ARES (fastest, most reliable)
      assert adaptation.registry_routing.ares > 0.5
      assert adaptation.registry_routing.ares > adaptation.registry_routing.justice
      assert adaptation.registry_routing.ares > adaptation.registry_routing.cuzk

      # Should recommend specific error handling per registry
      assert Map.has_key?(adaptation.error_handling, :ares)
      assert "timeout" in adaptation.error_handling.ares.retry_strategies
      assert "rate_limit" in adaptation.error_handling.ares.backoff_triggers
    end
  end

  describe "get_optimization_insights/1" do
    setup do
      {:ok, pid} = StrategyOptimizer.start_link([])

      # Populate with historical data
      historical_data = [
        %{
          timestamp: ~N[2024-01-01 09:00:00],
          throughput: 300,
          error_rate: 0.10,
          strategy: "default"
        },
        %{
          timestamp: ~N[2024-01-01 10:00:00],
          throughput: 450,
          error_rate: 0.05,
          strategy: "rate_limited"
        },
        %{
          timestamp: ~N[2024-01-01 11:00:00],
          throughput: 400,
          error_rate: 0.07,
          strategy: "balanced"
        },
        %{
          timestamp: ~N[2024-01-01 12:00:00],
          throughput: 520,
          error_rate: 0.03,
          strategy: "rate_limited"
        }
      ]

      for data <- historical_data do
        StrategyOptimizer.record_performance(pid, data)
      end

      %{optimizer: pid}
    end

    test "provides actionable optimization insights", %{optimizer: pid} do
      insights = StrategyOptimizer.get_optimization_insights(pid)

      assert %{
               performance_analysis: analysis,
               strategy_effectiveness: effectiveness,
               recommendations: recommendations,
               learning_status: learning
             } = insights

      # Performance analysis should identify patterns
      assert analysis.best_performing_strategy != nil
      assert analysis.performance_variance >= 0.0
      assert is_list(analysis.improvement_opportunities)

      # Strategy effectiveness should rank strategies
      assert Map.has_key?(effectiveness, :strategy_scores)
      assert Map.has_key?(effectiveness, :confidence_levels)

      # Should have learned from data
      assert learning.data_points >= 4
      assert learning.learning_progress > 0.0
    end

    test "identifies bottlenecks and optimization opportunities", %{optimizer: pid} do
      # Add data showing specific bottlenecks
      bottleneck_data = %{
        timestamp: ~N[2024-01-01 13:00:00],
        # Very low
        throughput: 150,
        # Very high
        error_rate: 0.25,
        # Poor quality
        quality_score: 0.4,
        bottlenecks: %{
          network_latency: 0.8,
          registry_errors: 0.6,
          parsing_failures: 0.3
        }
      }

      StrategyOptimizer.record_performance(pid, bottleneck_data)

      insights = StrategyOptimizer.get_optimization_insights(pid)

      # Should identify the major bottlenecks
      bottlenecks = insights.performance_analysis.identified_bottlenecks
      assert "network_latency" in bottlenecks
      assert "registry_errors" in bottlenecks

      # Should recommend specific improvements
      network_rec =
        Enum.find(insights.recommendations, fn rec ->
          rec.target == :network_optimization
        end)

      assert network_rec != nil
      assert network_rec.priority in [:high, :critical]
    end
  end

  describe "machine learning and prediction capabilities" do
    setup do
      {:ok, pid} = StrategyOptimizer.start_link([])
      %{optimizer: pid}
    end

    test "trains predictive models from historical data", %{optimizer: pid} do
      # Add substantial training data
      training_data =
        for hour <- 8..17, day <- 1..7 do
          # Simulate realistic patterns: better performance in morning, worse at lunch
          base_throughput =
            case hour do
              h when h in [8, 9] -> 500
              h when h in [10, 11] -> 450
              # Lunch dip
              12 -> 250
              h when h in [13, 14, 15] -> 400
              _ -> 350
            end

          %{
            timestamp:
              ~N[2024-01-01 00:00:00] |> NaiveDateTime.add((day - 1) * 24 * 3600 + hour * 3600),
            throughput: base_throughput + :rand.uniform(100) - 50,
            error_rate: 0.05 + :rand.uniform(10) / 100,
            quality_score: 0.75 + :rand.uniform(20) / 100,
            hour: hour,
            day_of_week: day
          }
        end

      for data <- training_data do
        StrategyOptimizer.record_performance(pid, data)
      end

      # Train model and get predictions
      training_result = StrategyOptimizer.train_prediction_model(pid)
      assert training_result.status == :success
      assert training_result.model_accuracy > 0.6

      # Test predictions
      prediction_input = %{hour: 9, day_of_week: 2, current_strategy: "default"}
      prediction = StrategyOptimizer.predict_performance(pid, prediction_input)

      # Should predict good morning performance
      assert prediction.predicted_throughput > 400
      assert prediction.confidence >= 0.6
      assert prediction.prediction_interval != nil
    end

    test "adapts learning parameters based on prediction accuracy", %{optimizer: pid} do
      # Get initial learning parameters
      initial_state = :sys.get_state(pid)
      initial_learning_rate = initial_state.learning_rate

      # Feed data that shows poor prediction accuracy
      poor_predictions = [
        %{predicted: 500, actual: 200, strategy: "test1"},
        %{predicted: 300, actual: 600, strategy: "test2"},
        %{predicted: 450, actual: 150, strategy: "test3"}
      ]

      for pred <- poor_predictions do
        StrategyOptimizer.update_prediction_accuracy(pid, pred)
      end

      # Should increase learning rate to adapt faster
      adapted_state = :sys.get_state(pid)
      assert adapted_state.learning_rate > initial_learning_rate

      # Feed data showing good prediction accuracy
      good_predictions = [
        %{predicted: 500, actual: 495, strategy: "test4"},
        %{predicted: 300, actual: 310, strategy: "test5"},
        %{predicted: 450, actual: 440, strategy: "test6"}
      ]

      for pred <- good_predictions do
        StrategyOptimizer.update_prediction_accuracy(pid, pred)
      end

      # Should stabilize learning rate
      stabilized_state = :sys.get_state(pid)
      assert stabilized_state.learning_rate <= adapted_state.learning_rate
    end
  end

  # Performance tests
  @tag :benchmark
  test "optimization performance with large datasets" do
    {:ok, pid} = StrategyOptimizer.start_link([])

    # Generate large dataset
    large_performance_data = %{
      throughput: 400,
      error_rate: 0.05,
      quality_score: 0.8,
      detailed_metrics:
        Enum.into(1..1000, %{}, fn i ->
          {"metric_#{i}", :rand.uniform()}
        end),
      time_series_data:
        Enum.map(1..1000, fn i ->
          %{timestamp: i, value: :rand.uniform(1000)}
        end)
    }

    start_time = System.monotonic_time()
    {:ok, _strategy} = StrategyOptimizer.optimize_strategy(pid, large_performance_data)
    end_time = System.monotonic_time()

    duration = System.convert_time_unit(end_time - start_time, :native, :microsecond)

    # Should handle large datasets efficiently
    assert duration < 1_000_000, "Strategy optimization took #{duration}μs for large dataset"

    GenServer.stop(pid)
  end

  # Property-based tests
  @tag :property
  property "strategy optimization properties" do
    performance_generator =
      StreamData.fixed_map(%{
        throughput: StreamData.integer(100..1000),
        error_rate: StreamData.float(min: 0.0, max: 0.5),
        quality_score: StreamData.float(min: 0.1, max: 1.0),
        response_time: StreamData.integer(500..10000)
      })

    check all(performance <- performance_generator, max_runs: 20) do
      {:ok, pid} = StrategyOptimizer.start_link([])

      {:ok, strategy} = StrategyOptimizer.optimize_strategy(pid, performance)

      # Strategy should always have required structure
      assert is_map(strategy)
      assert Map.has_key?(strategy, :recommendations)
      assert Map.has_key?(strategy, :predicted_improvement)
      assert Map.has_key?(strategy, :confidence)

      # Recommendations should be valid
      assert is_list(strategy.recommendations)

      for rec <- strategy.recommendations do
        assert is_map(rec)
        assert Map.has_key?(rec, :type)
        assert Map.has_key?(rec, :priority)
        assert rec.priority in [:low, :medium, :high, :critical]
      end

      # Confidence should be valid
      assert strategy.confidence >= 0.0 and strategy.confidence <= 1.0

      # Predicted improvements should be bounded
      improvements = strategy.predicted_improvement

      if Map.has_key?(improvements, :throughput) do
        assert improvements.throughput >= -1.0 and improvements.throughput <= 5.0
      end

      GenServer.stop(pid)
    end
  end

  # Error handling and edge cases
  describe "error handling" do
    test "handles corrupted performance data gracefully" do
      {:ok, pid} = StrategyOptimizer.start_link([])

      # Test various types of corrupted data
      corrupted_data = [
        # Negative throughput
        %{throughput: -100},
        # Error rate > 1.0
        %{error_rate: 1.5},
        # Negative quality
        %{quality_score: -0.5},
        # Empty data
        %{},
        # Nil data
        nil,
        # String instead of map
        "invalid"
      ]

      for data <- corrupted_data do
        # Should handle gracefully without crashing
        result = StrategyOptimizer.optimize_strategy(pid, data)

        case result do
          {:ok, strategy} ->
            # If it succeeds, strategy should be valid
            assert is_map(strategy)
            # Low confidence for bad data
            assert strategy.confidence <= 0.5

          {:error, reason} ->
            # Error should be descriptive
            assert is_binary(reason)
            assert String.contains?(reason, "Invalid") or String.contains?(reason, "corrupted")
        end
      end

      GenServer.stop(pid)
    end

    test "handles memory pressure by cleaning old data" do
      {:ok, pid} = StrategyOptimizer.start_link(max_history_size: 10)

      # Simulate memory pressure by adding many large records
      for i <- 1..50 do
        large_data = %{
          timestamp: ~N[2024-01-01 12:00:00] |> NaiveDateTime.add(i * 3600),
          throughput: 400,
          # 10KB per record
          large_metadata: String.duplicate("x", 10_000),
          detailed_logs: Enum.map(1..1000, &"log_entry_#{&1}")
        }

        StrategyOptimizer.record_performance(pid, large_data)
      end

      # Should maintain memory limits
      state = :sys.get_state(pid)
      assert length(state.performance_history) <= 10

      # Should still be functional
      performance_data = %{throughput: 400, error_rate: 0.05}
      assert {:ok, _strategy} = StrategyOptimizer.optimize_strategy(pid, performance_data)

      GenServer.stop(pid)
    end

    test "recovers from model training failures" do
      {:ok, pid} = StrategyOptimizer.start_link([])

      # Add insufficient data for training
      insufficient_data = [
        %{throughput: 400, error_rate: 0.05},
        # Only 2 data points
        %{throughput: 450, error_rate: 0.04}
      ]

      for data <- insufficient_data do
        StrategyOptimizer.record_performance(pid, data)
      end

      # Training should fail gracefully
      result = StrategyOptimizer.train_prediction_model(pid)
      assert result.status == :insufficient_data
      assert result.required_minimum >= 10

      # But optimization should still work with rule-based fallback
      assert {:ok, strategy} =
               StrategyOptimizer.optimize_strategy(pid, %{throughput: 400, error_rate: 0.05})

      # Lower confidence without ML model
      assert strategy.confidence < 0.7

      GenServer.stop(pid)
    end
  end
end
