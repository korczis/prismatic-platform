defmodule PrismaticStorage.Distributed.NeuralLayerTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Distributed.NeuralLayer

  doctest NeuralLayer

  describe "initialization" do
    test "init_state/0 returns proper initial state" do
      state = NeuralLayer.init_state()

      assert %NeuralLayer{} = state
      assert is_map(state.pattern_models)
      assert is_map(state.optimization_models)
      assert is_map(state.prediction_models)
      assert state.learning_data == []
      assert state.training_history == []
      assert state.feature_weights == %{}
      assert state.last_training == nil
    end

    test "initializes all model types correctly" do
      state = NeuralLayer.init_state()

      # Pattern models should include various analysis types
      pattern_model_keys = Map.keys(state.pattern_models)
      assert :isolation_forest in pattern_model_keys
      assert :anomaly_detection in pattern_model_keys
      assert :clustering in pattern_model_keys

      # Optimization models should include reinforcement learning
      optimization_model_keys = Map.keys(state.optimization_models)
      assert :q_learning in optimization_model_keys
      assert :policy_gradient in optimization_model_keys

      # Prediction models should include various ML approaches
      prediction_model_keys = Map.keys(state.prediction_models)
      assert :neural_network in prediction_model_keys
      assert :decision_tree in prediction_model_keys
      assert :random_forest in prediction_model_keys
    end
  end

  describe "pattern analysis" do
    test "analyze_patterns/1 detects performance patterns" do
      state = NeuralLayer.init_state()

      cluster_data = %{
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        performance_metrics: %{
          "node1@localhost" => %{cpu: 0.3, memory: 0.4, latency_ms: 50},
          # High load
          "node2@localhost" => %{cpu: 0.9, memory: 0.8, latency_ms: 200},
          "node3@localhost" => %{cpu: 0.4, memory: 0.5, latency_ms: 60}
        },
        time_series: [
          %{timestamp: ~N[2023-01-01 10:00:00], node: :node1@localhost, cpu: 0.3},
          %{timestamp: ~N[2023-01-01 10:01:00], node: :node1@localhost, cpu: 0.35},
          %{timestamp: ~N[2023-01-01 10:00:00], node: :node2@localhost, cpu: 0.85},
          %{timestamp: ~N[2023-01-01 10:01:00], node: :node2@localhost, cpu: 0.9}
        ]
      }

      analysis = NeuralLayer.analyze_patterns(state, cluster_data)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :anomalies)
      assert Map.has_key?(analysis, :clusters)
      assert Map.has_key?(analysis, :trends)
      assert Map.has_key?(analysis, :confidence)

      # Should detect node2 as anomalous due to high resource usage
      assert length(analysis.anomalies) > 0
      anomaly_nodes = Enum.map(analysis.anomalies, & &1.node)
      assert :node2@localhost in anomaly_nodes

      # Confidence should be reasonable
      assert analysis.confidence >= 0.0 and analysis.confidence <= 1.0
    end

    test "analyze_patterns/1 identifies cluster groups" do
      state = NeuralLayer.init_state()

      # Create data with clear clustering pattern
      cluster_data = %{
        nodes: [
          :frontend1@localhost,
          :frontend2@localhost,
          :backend1@localhost,
          :backend2@localhost
        ],
        performance_metrics: %{
          # Frontend nodes (similar pattern)
          "frontend1@localhost" => %{cpu: 0.2, memory: 0.3, requests_per_sec: 100},
          "frontend2@localhost" => %{cpu: 0.25, memory: 0.35, requests_per_sec: 95},
          # Backend nodes (different pattern)
          "backend1@localhost" => %{cpu: 0.6, memory: 0.7, requests_per_sec: 20},
          "backend2@localhost" => %{cpu: 0.65, memory: 0.75, requests_per_sec: 18}
        }
      }

      analysis = NeuralLayer.analyze_patterns(state, cluster_data)

      # Should identify 2 distinct clusters
      assert Map.has_key?(analysis, :clusters)
      assert is_list(analysis.clusters)
      assert length(analysis.clusters) >= 2

      # Each cluster should have nodes assigned
      Enum.each(analysis.clusters, fn cluster ->
        assert Map.has_key?(cluster, :nodes)
        assert Map.has_key?(cluster, :characteristics)
        assert length(cluster.nodes) > 0
      end)
    end

    test "analyze_patterns/1 detects temporal trends" do
      state = NeuralLayer.init_state()

      # Create time series data with clear trend
      time_series_data = %{
        nodes: [:trending_node@localhost],
        time_series:
          Enum.map(0..10, fn i ->
            %{
              timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
              node: :trending_node@localhost,
              # Increasing trend
              cpu: 0.2 + i * 0.05,
              memory: 0.3 + i * 0.03
            }
          end)
      }

      analysis = NeuralLayer.analyze_patterns(state, time_series_data)

      assert Map.has_key?(analysis, :trends)
      trends = analysis.trends

      # Should detect increasing trends
      assert is_list(trends)

      increasing_trends =
        Enum.filter(trends, fn trend ->
          trend.direction == :increasing
        end)

      assert length(increasing_trends) > 0
    end
  end

  describe "topology optimization" do
    test "predict_optimal_topology/2 suggests improvements" do
      state = NeuralLayer.init_state()

      current_topology = %{
        type: :ring,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        performance: %{
          latency_ms: 150,
          throughput: 500,
          fault_tolerance: 0.6
        }
      }

      performance_data = %{
        "node1@localhost" => %{cpu: 0.8, memory: 0.7, network_io: 1000},
        "node2@localhost" => %{cpu: 0.3, memory: 0.4, network_io: 300},
        "node3@localhost" => %{cpu: 0.5, memory: 0.6, network_io: 600}
      }

      prediction = NeuralLayer.predict_optimal_topology(state, current_topology, performance_data)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :suggested_topology)
      assert Map.has_key?(prediction, :confidence)
      assert Map.has_key?(prediction, :expected_improvement)
      assert Map.has_key?(prediction, :reasoning)

      # Suggested topology should be valid
      suggested = prediction.suggested_topology
      assert suggested.type in [:ring, :mesh, :star, :tree, :hybrid]
      assert is_list(suggested.nodes)
      assert length(suggested.nodes) >= length(current_topology.nodes)

      # Confidence should be reasonable
      assert prediction.confidence >= 0.0 and prediction.confidence <= 1.0

      # Expected improvement should be quantified
      assert is_map(prediction.expected_improvement)
      assert Map.has_key?(prediction.expected_improvement, :latency_improvement)
      assert Map.has_key?(prediction.expected_improvement, :throughput_improvement)
    end

    test "predict_optimal_topology/2 considers load balancing" do
      state = NeuralLayer.init_state()

      # Heavily imbalanced load
      imbalanced_topology = %{
        type: :star,
        nodes: [:hub@localhost, :spoke1@localhost, :spoke2@localhost],
        performance: %{
          latency_ms: 200,
          throughput: 300
        }
      }

      imbalanced_performance = %{
        # Overloaded hub
        "hub@localhost" => %{cpu: 0.95, memory: 0.9, network_io: 5000},
        # Underutilized
        "spoke1@localhost" => %{cpu: 0.1, memory: 0.2, network_io: 100},
        "spoke2@localhost" => %{cpu: 0.15, memory: 0.25, network_io: 150}
      }

      prediction =
        NeuralLayer.predict_optimal_topology(state, imbalanced_topology, imbalanced_performance)

      # Should suggest a more balanced topology
      assert prediction.suggested_topology.type != :star
      assert prediction.expected_improvement.load_balancing_score > 0
    end
  end

  describe "learning from optimization" do
    test "learn_from_optimization/3 updates models with feedback" do
      state = NeuralLayer.init_state()

      optimization_result = %{
        original_topology: :ring,
        suggested_topology: :mesh,
        actual_improvement: %{
          # 30% improvement
          latency_improvement: 0.3,
          throughput_improvement: 0.25,
          fault_tolerance_improvement: 0.5
        },
        success: true
      }

      performance_delta = %{
        before: %{latency_ms: 150, throughput: 400},
        after: %{latency_ms: 105, throughput: 500}
      }

      updated_state =
        NeuralLayer.learn_from_optimization(state, optimization_result, performance_delta)

      # Learning data should be updated
      assert length(updated_state.learning_data) > length(state.learning_data)

      # Training history should include this optimization
      assert length(updated_state.training_history) > length(state.training_history)

      # Feature weights should be adjusted
      assert updated_state.feature_weights != state.feature_weights

      # Last training timestamp should be updated
      assert updated_state.last_training != nil
    end

    test "learn_from_optimization/3 handles failed optimizations" do
      state = NeuralLayer.init_state()

      failed_optimization = %{
        original_topology: :ring,
        suggested_topology: :mesh,
        actual_improvement: %{
          # Worse performance
          latency_improvement: -0.1,
          throughput_improvement: -0.05
        },
        success: false,
        failure_reason: "increased network overhead"
      }

      performance_delta = %{
        before: %{latency_ms: 100, throughput: 500},
        after: %{latency_ms: 110, throughput: 475}
      }

      updated_state =
        NeuralLayer.learn_from_optimization(state, failed_optimization, performance_delta)

      # Should still learn from failures
      assert length(updated_state.learning_data) > length(state.learning_data)

      # Failed optimization should be recorded differently
      latest_entry = List.last(updated_state.learning_data)
      assert latest_entry.success == false
    end
  end

  describe "background learning" do
    test "background_learning/2 processes historical data" do
      state = NeuralLayer.init_state()

      # Simulate historical performance data
      historical_data =
        Enum.map(1..20, fn i ->
          %{
            # i hours ago
            timestamp: DateTime.add(DateTime.utc_now(), -i * 3600, :second),
            topology: if(rem(i, 2) == 0, do: :ring, else: :mesh),
            # 3-5 nodes
            nodes: 3 + rem(i, 3),
            performance: %{
              # Variable latency
              latency_ms: 50 + rem(i * 7, 100),
              # Variable throughput
              throughput: 400 + rem(i * 11, 200),
              cpu_utilization: 0.3 + rem(i, 5) * 0.1
            }
          }
        end)

      learning_config = %{
        batch_size: 5,
        learning_rate: 0.01,
        epochs: 3
      }

      updated_state = NeuralLayer.background_learning(state, historical_data, learning_config)

      # Models should be updated from background learning
      assert updated_state.pattern_models != state.pattern_models
      assert updated_state.optimization_models != state.optimization_models

      # Training history should reflect background learning
      assert length(updated_state.training_history) > length(state.training_history)

      # Feature weights should be adjusted
      assert map_size(updated_state.feature_weights) > 0
    end

    test "background_learning/2 handles incremental learning" do
      # Start with some existing training data
      initial_state = NeuralLayer.init_state()

      # Add some initial learning data
      initial_learning_data = [
        %{topology: :ring, performance: %{latency_ms: 100}, timestamp: DateTime.utc_now()}
      ]

      state_with_data = %{initial_state | learning_data: initial_learning_data}

      # New data for incremental learning
      new_data = [
        %{
          timestamp: DateTime.utc_now(),
          topology: :mesh,
          performance: %{latency_ms: 80, throughput: 600}
        }
      ]

      learning_config = %{
        incremental: true,
        learning_rate: 0.005
      }

      updated_state = NeuralLayer.background_learning(state_with_data, new_data, learning_config)

      # Should have combined old and new data
      assert length(updated_state.learning_data) > length(state_with_data.learning_data)
    end
  end

  describe "model prediction" do
    test "get_prediction/3 makes topology predictions" do
      state = NeuralLayer.init_state()

      # Add some training data first
      training_data = [
        %{topology: :ring, nodes: 3, performance: %{latency_ms: 100, throughput: 400}},
        %{topology: :mesh, nodes: 3, performance: %{latency_ms: 80, throughput: 500}},
        %{topology: :ring, nodes: 5, performance: %{latency_ms: 150, throughput: 600}},
        %{topology: :mesh, nodes: 5, performance: %{latency_ms: 120, throughput: 700}}
      ]

      state = %{state | learning_data: training_data}

      # Make prediction for new scenario
      input_features = %{
        current_topology: :ring,
        nodes: 4,
        cpu_load: 0.6,
        network_usage: 0.5
      }

      prediction = NeuralLayer.get_prediction(state, :topology_optimization, input_features)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :predicted_topology)
      assert Map.has_key?(prediction, :confidence)
      assert Map.has_key?(prediction, :predicted_performance)

      # Predictions should be reasonable
      assert prediction.predicted_topology in [:ring, :mesh, :star, :tree]
      assert prediction.confidence >= 0.0 and prediction.confidence <= 1.0
    end

    test "get_prediction/3 makes performance predictions" do
      state = NeuralLayer.init_state()

      input_features = %{
        topology: :mesh,
        nodes: 4,
        cpu_utilization: 0.5,
        memory_utilization: 0.6,
        network_load: 0.4
      }

      prediction = NeuralLayer.get_prediction(state, :performance_forecast, input_features)

      assert is_map(prediction)
      assert Map.has_key?(prediction, :predicted_latency_ms)
      assert Map.has_key?(prediction, :predicted_throughput)
      assert Map.has_key?(prediction, :confidence)

      # Performance predictions should be positive numbers
      assert prediction.predicted_latency_ms > 0
      assert prediction.predicted_throughput > 0
    end
  end

  describe "feature engineering" do
    test "extract_features/1 converts cluster data to ML features" do
      cluster_data = %{
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        topology: :ring,
        performance_metrics: %{
          "node1@localhost" => %{cpu: 0.3, memory: 0.4, latency_ms: 50},
          "node2@localhost" => %{cpu: 0.6, memory: 0.5, latency_ms: 75},
          "node3@localhost" => %{cpu: 0.4, memory: 0.6, latency_ms: 60}
        },
        network_metrics: %{
          total_bandwidth: 1000,
          utilization: 0.4,
          packet_loss: 0.01
        }
      }

      features = NeuralLayer.extract_features(cluster_data)

      assert is_map(features)

      # Should have basic cluster features
      assert Map.has_key?(features, :node_count)
      assert Map.has_key?(features, :topology_type)

      # Should have aggregate performance features
      assert Map.has_key?(features, :avg_cpu)
      assert Map.has_key?(features, :avg_memory)
      assert Map.has_key?(features, :avg_latency)

      # Should have network features
      assert Map.has_key?(features, :network_utilization)
      assert Map.has_key?(features, :packet_loss_rate)

      # Feature values should be reasonable
      assert features.node_count == 3
      assert features.avg_cpu >= 0.0 and features.avg_cpu <= 1.0
      assert features.avg_latency > 0
    end

    test "normalize_features/1 scales features appropriately" do
      raw_features = %{
        node_count: 10,
        avg_cpu: 0.8,
        avg_memory: 0.6,
        avg_latency: 150,
        total_bandwidth: 5000,
        network_utilization: 0.4
      }

      normalized = NeuralLayer.normalize_features(raw_features)

      assert is_map(normalized)

      # Normalized features should be in [0, 1] range or standardized
      Enum.each(normalized, fn {_key, value} ->
        assert is_number(value)
        # Most normalized features should be in reasonable range
        assert value >= -5.0 and value <= 5.0
      end)
    end
  end

  describe "model evaluation" do
    test "evaluate_model_performance/2 assesses model accuracy" do
      state = NeuralLayer.init_state()

      # Create test data with known patterns
      test_data = [
        %{features: %{nodes: 3, topology: :ring}, actual_latency: 100},
        %{features: %{nodes: 3, topology: :mesh}, actual_latency: 80},
        %{features: %{nodes: 5, topology: :ring}, actual_latency: 150},
        %{features: %{nodes: 5, topology: :mesh}, actual_latency: 120}
      ]

      evaluation = NeuralLayer.evaluate_model_performance(state, test_data)

      assert is_map(evaluation)
      assert Map.has_key?(evaluation, :accuracy)
      assert Map.has_key?(evaluation, :mean_absolute_error)
      assert Map.has_key?(evaluation, :predictions_vs_actual)

      # Accuracy should be between 0 and 1
      assert evaluation.accuracy >= 0.0 and evaluation.accuracy <= 1.0

      # MAE should be non-negative
      assert evaluation.mean_absolute_error >= 0.0
    end
  end

  describe "adaptation and tuning" do
    test "adapt_learning_rate/2 adjusts learning parameters" do
      state = NeuralLayer.init_state()

      performance_metrics = %{
        recent_accuracy: 0.85,
        # Slow improvement
        improvement_rate: 0.02,
        training_loss: 0.15,
        epochs_since_improvement: 5
      }

      updated_state = NeuralLayer.adapt_learning_rate(state, performance_metrics)

      # Learning parameters should be adjusted
      assert updated_state != state

      # Should have recorded adaptation in history
      assert length(updated_state.training_history) >= length(state.training_history)
    end

    test "tune_hyperparameters/2 optimizes model parameters" do
      state = NeuralLayer.init_state()

      tuning_config = %{
        parameter_space: %{
          learning_rate: [0.001, 0.01, 0.1],
          batch_size: [16, 32, 64],
          regularization: [0.0001, 0.001, 0.01]
        },
        optimization_metric: :accuracy,
        max_iterations: 5
      }

      # This might take some time, so we'll test with minimal config
      updated_state = NeuralLayer.tune_hyperparameters(state, tuning_config)

      # State should be updated with tuned parameters
      assert updated_state != state

      # Should have some record of tuning process
      assert length(updated_state.training_history) > 0
    end
  end

  describe "error handling and edge cases" do
    test "handles empty performance data gracefully" do
      state = NeuralLayer.init_state()

      empty_data = %{
        nodes: [],
        performance_metrics: %{},
        time_series: []
      }

      # Should not crash on empty data
      analysis = NeuralLayer.analyze_patterns(state, empty_data)

      assert is_map(analysis)
      assert analysis.anomalies == []
      assert analysis.clusters == []
      assert analysis.trends == []
      assert analysis.confidence >= 0.0
    end

    test "handles malformed performance data" do
      state = NeuralLayer.init_state()

      malformed_data = %{
        nodes: "not_a_list",
        performance_metrics: "not_a_map",
        invalid_key: :ignored
      }

      # Should handle malformed data gracefully
      analysis = NeuralLayer.analyze_patterns(state, malformed_data)

      assert is_map(analysis)
      # Should have default/empty results rather than crash
    end

    test "handles prediction with insufficient training data" do
      # No training data
      state = NeuralLayer.init_state()

      input_features = %{
        topology: :ring,
        nodes: 3,
        cpu_load: 0.5
      }

      prediction = NeuralLayer.get_prediction(state, :topology_optimization, input_features)

      # Should make a prediction even with no training data (using defaults)
      assert is_map(prediction)
      assert Map.has_key?(prediction, :confidence)
      # Confidence should be low with no training data
      assert prediction.confidence < 0.5
    end

    test "handles extreme performance values" do
      state = NeuralLayer.init_state()

      extreme_data = %{
        nodes: [:extreme_node@localhost],
        performance_metrics: %{
          "extreme_node@localhost" => %{
            # > 100%
            cpu: 1.5,
            # Negative
            memory: -0.1,
            # Very high
            latency_ms: 999_999,
            # Zero throughput
            throughput: 0
          }
        }
      }

      # Should handle extreme values without crashing
      analysis = NeuralLayer.analyze_patterns(state, extreme_data)
      assert is_map(analysis)

      # Should detect these as anomalies
      assert length(analysis.anomalies) > 0
    end
  end

  describe "performance and scalability" do
    test "handles large datasets efficiently" do
      state = NeuralLayer.init_state()

      # Generate large dataset
      large_dataset = %{
        nodes: Enum.map(1..100, fn i -> :"node#{i}@localhost" end),
        performance_metrics:
          Enum.reduce(1..100, %{}, fn i, acc ->
            Map.put(acc, :"node#{i}@localhost", %{
              cpu: :rand.uniform(),
              memory: :rand.uniform(),
              latency_ms: :rand.uniform(200)
            })
          end),
        time_series:
          Enum.map(1..500, fn i ->
            %{
              timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second),
              node: :"node#{rem(i, 100) + 1}@localhost",
              cpu: :rand.uniform(),
              memory: :rand.uniform()
            }
          end)
      }

      start_time = System.monotonic_time(:millisecond)

      analysis = NeuralLayer.analyze_patterns(state, large_dataset)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete in reasonable time (< 5 seconds for 100 nodes, 500 time points)
      assert duration < 5000

      # Should produce meaningful results
      assert is_map(analysis)
      assert analysis.confidence > 0.0
    end

    test "memory usage remains reasonable with large training data" do
      state = NeuralLayer.init_state()

      # Add large amount of training data
      large_training_data =
        Enum.map(1..1000, fn i ->
          %{
            topology: Enum.random([:ring, :mesh, :star]),
            nodes: 3 + rem(i, 7),
            performance: %{
              latency_ms: 50 + rem(i * 7, 150),
              throughput: 400 + rem(i * 11, 400),
              cpu: :rand.uniform()
            },
            timestamp: DateTime.add(DateTime.utc_now(), -i * 60, :second)
          }
        end)

      state_with_data = %{state | learning_data: large_training_data}

      # Should handle large training dataset
      prediction =
        NeuralLayer.get_prediction(state_with_data, :topology_optimization, %{
          current_topology: :ring,
          nodes: 4,
          cpu_load: 0.5
        })

      assert is_map(prediction)
      assert prediction.confidence > 0.0
    end
  end
end
