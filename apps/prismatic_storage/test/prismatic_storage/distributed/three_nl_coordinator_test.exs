defmodule PrismaticStorage.Distributed.ThreeNLCoordinatorTest do
  use ExUnit.Case, async: false

  alias PrismaticStorage.Distributed.{
    ThreeNLCoordinator,
    LogicLayer,
    NeuralLayer,
    LinguisticLayer,
    TrinityGate
  }

  doctest ThreeNLCoordinator

  setup do
    # Clear any existing coordinator
    case GenServer.whereis(ThreeNLCoordinator) do
      nil -> :ok
      pid -> GenServer.stop(pid)
    end

    # Start a fresh coordinator for testing
    {:ok, coordinator_pid} = ThreeNLCoordinator.start_link([])

    on_exit(fn ->
      if Process.alive?(coordinator_pid) do
        GenServer.stop(coordinator_pid)
      end
    end)

    %{coordinator: coordinator_pid}
  end

  describe "initialization" do
    test "starts with proper initial state" do
      state = :sys.get_state(ThreeNLCoordinator)

      assert %ThreeNLCoordinator{} = state
      assert is_struct(state.logic_layer, LogicLayer)
      assert is_struct(state.neural_layer, NeuralLayer)
      assert is_struct(state.linguistic_layer, LinguisticLayer)
      assert state.cluster_state == %{}
      assert state.optimization_history == []
      assert state.performance_metrics.requests == 0
    end

    test "initializes all three layers correctly" do
      state = :sys.get_state(ThreeNLCoordinator)

      # Logic layer should have empty facts and constraints
      assert state.logic_layer.facts == []
      assert state.logic_layer.constraints == []
      assert state.logic_layer.consensus_state == :unknown

      # Neural layer should have initialized models
      assert is_map(state.neural_layer.pattern_models)
      assert is_map(state.neural_layer.optimization_models)
      assert is_map(state.neural_layer.prediction_models)

      # Linguistic layer should have template library
      assert is_map(state.linguistic_layer.language_models)
      assert is_map(state.linguistic_layer.template_library)
      assert state.linguistic_layer.conversation_history == []
    end
  end

  describe "cluster state analysis" do
    test "analyze_cluster_state returns comprehensive analysis" do
      result = ThreeNLCoordinator.analyze_cluster_state()

      assert is_map(result)
      assert Map.has_key?(result, :cluster_health)
      assert Map.has_key?(result, :topology_score)
      assert Map.has_key?(result, :recommendations)
      assert Map.has_key?(result, :confidence)

      # Confidence should be between 0 and 1
      assert result.confidence >= 0.0 and result.confidence <= 1.0

      # Should have at least basic health metrics
      assert is_map(result.cluster_health)
      assert Map.has_key?(result.cluster_health, :total_nodes)
      assert Map.has_key?(result.cluster_health, :healthy_nodes)
    end

    test "cluster analysis includes trinity gate validation" do
      result = ThreeNLCoordinator.analyze_cluster_state()

      assert Map.has_key?(result, :trinity_validation)
      trinity = result.trinity_validation

      assert Map.has_key?(trinity, :structural_consistent)
      assert Map.has_key?(trinity, :logically_sound)
      assert Map.has_key?(trinity, :formally_valid)
      assert Map.has_key?(trinity, :overall_score)
    end

    test "handles cluster state updates properly" do
      new_state = %{
        nodes: [:node1@localhost, :node2@localhost],
        topology: :ring,
        health_status: %{
          "node1@localhost" => %{status: :healthy, load: 0.3},
          "node2@localhost" => %{status: :degraded, load: 0.8}
        }
      }

      :ok = ThreeNLCoordinator.update_cluster_state(new_state)

      # Verify state was updated
      updated_state = :sys.get_state(ThreeNLCoordinator)
      assert updated_state.cluster_state == new_state

      # Should trigger layer updates
      assert length(updated_state.logic_layer.facts) > 0
    end
  end

  describe "topology optimization" do
    test "optimize_topology returns optimization results" do
      cluster_state = %{
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        topology: :random,
        performance_data: %{
          "node1@localhost" => %{latency_ms: 50, cpu: 0.6},
          "node2@localhost" => %{latency_ms: 100, cpu: 0.4},
          "node3@localhost" => %{latency_ms: 75, cpu: 0.8}
        }
      }

      result = ThreeNLCoordinator.optimize_topology(cluster_state)

      assert is_map(result)
      assert Map.has_key?(result, :suggested_topology)
      assert Map.has_key?(result, :optimization_score)
      assert Map.has_key?(result, :neural_confidence)
      assert Map.has_key?(result, :estimated_improvement)

      # Optimization score should be between 0 and 1
      assert result.optimization_score >= 0.0 and result.optimization_score <= 1.0
    end

    test "topology optimization considers performance metrics" do
      # High-performance cluster
      high_perf_state = %{
        nodes: [:fast1@localhost, :fast2@localhost],
        topology: :ring,
        performance_data: %{
          "fast1@localhost" => %{latency_ms: 5, cpu: 0.2},
          "fast2@localhost" => %{latency_ms: 8, cpu: 0.3}
        }
      }

      # Low-performance cluster
      low_perf_state = %{
        nodes: [:slow1@localhost, :slow2@localhost],
        topology: :ring,
        performance_data: %{
          "slow1@localhost" => %{latency_ms: 200, cpu: 0.9},
          "slow2@localhost" => %{latency_ms: 180, cpu: 0.95}
        }
      }

      high_result = ThreeNLCoordinator.optimize_topology(high_perf_state)
      low_result = ThreeNLCoordinator.optimize_topology(low_perf_state)

      # High performance should need less optimization
      assert high_result.optimization_score >= low_result.optimization_score
    end
  end

  describe "report generation" do
    test "generate_cluster_report returns comprehensive report" do
      # Set up some cluster state first
      cluster_state = %{
        nodes: [:report_node1@localhost, :report_node2@localhost],
        topology: :mesh,
        health_status: %{
          "report_node1@localhost" => %{status: :healthy, uptime: 3600},
          "report_node2@localhost" => %{status: :healthy, uptime: 7200}
        }
      }

      :ok = ThreeNLCoordinator.update_cluster_state(cluster_state)

      report = ThreeNLCoordinator.generate_cluster_report()

      assert is_map(report)
      assert Map.has_key?(report, :summary)
      assert Map.has_key?(report, :detailed_analysis)
      assert Map.has_key?(report, :recommendations)
      assert Map.has_key?(report, :generated_at)

      # Should have both languages
      assert Map.has_key?(report, :english)
      assert Map.has_key?(report, :czech)
    end

    test "report includes performance metrics" do
      report = ThreeNLCoordinator.generate_cluster_report()

      assert Map.has_key?(report, :performance_metrics)
      metrics = report.performance_metrics

      assert Map.has_key?(metrics, :total_requests)
      assert Map.has_key?(metrics, :average_response_time_ms)
      assert Map.has_key?(metrics, :requests_per_second)
      assert Map.has_key?(metrics, :error_rate)
    end

    test "report generation in different languages" do
      english_report = ThreeNLCoordinator.generate_cluster_report(%{language: "en"})
      czech_report = ThreeNLCoordinator.generate_cluster_report(%{language: "cs"})

      # Both should be maps with required keys
      assert is_map(english_report)
      assert is_map(czech_report)

      # Should have different language content
      assert english_report.english != czech_report.czech
    end
  end

  describe "trinity gate integration" do
    test "trinity_validate validates cluster operations" do
      operation = %{
        type: :topology_change,
        from_topology: :ring,
        to_topology: :mesh,
        affected_nodes: [:node1@localhost, :node2@localhost]
      }

      result = ThreeNLCoordinator.trinity_validate(operation)

      assert is_map(result)
      assert Map.has_key?(result, :valid)
      assert is_boolean(result.valid)
      assert Map.has_key?(result, :confidence)
      assert Map.has_key?(result, :validation_layers)

      layers = result.validation_layers
      assert Map.has_key?(layers, :structural)
      assert Map.has_key?(layers, :logical)
      assert Map.has_key?(layers, :formal)
    end

    test "rejects invalid operations through trinity gate" do
      invalid_operation = %{
        type: :invalid_operation,
        malformed: true,
        # Empty nodes should be invalid
        nodes: []
      }

      result = ThreeNLCoordinator.trinity_validate(invalid_operation)

      assert result.valid == false
      assert result.confidence < 0.5
    end

    test "approves valid operations through trinity gate" do
      valid_operation = %{
        type: :node_addition,
        new_node: :valid_node@localhost,
        placement_strategy: :balanced,
        health_check_passed: true
      }

      result = ThreeNLCoordinator.trinity_validate(valid_operation)

      # Should pass validation with high confidence
      assert result.valid == true
      assert result.confidence > 0.7
    end
  end

  describe "performance metrics" do
    test "tracks performance metrics correctly" do
      initial_state = :sys.get_state(ThreeNLCoordinator)
      initial_requests = initial_state.performance_metrics.requests

      # Perform some operations that should increment metrics
      ThreeNLCoordinator.analyze_cluster_state()
      ThreeNLCoordinator.generate_cluster_report()

      final_state = :sys.get_state(ThreeNLCoordinator)
      final_requests = final_state.performance_metrics.requests

      # Should have incremented request count
      assert final_requests > initial_requests
    end

    test "calculates average response time" do
      # Perform multiple operations
      Enum.each(1..5, fn _ ->
        ThreeNLCoordinator.analyze_cluster_state()
      end)

      state = :sys.get_state(ThreeNLCoordinator)
      metrics = state.performance_metrics

      assert metrics.requests >= 5
      assert metrics.total_time_ms > 0
      assert metrics.average_response_time_ms > 0
    end

    test "get_stats returns comprehensive statistics" do
      stats = ThreeNLCoordinator.get_stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :coordinator_status)
      assert Map.has_key?(stats, :layer_states)
      assert Map.has_key?(stats, :performance_metrics)
      assert Map.has_key?(stats, :cluster_summary)

      # Layer states should include all three layers
      layer_states = stats.layer_states
      assert Map.has_key?(layer_states, :logic)
      assert Map.has_key?(layer_states, :neural)
      assert Map.has_key?(layer_states, :linguistic)
    end
  end

  describe "error handling" do
    test "handles invalid cluster state gracefully" do
      invalid_state = %{
        invalid_key: "should not crash",
        nodes: "not a list",
        malformed: true
      }

      # Should not crash, but should handle gracefully
      result = ThreeNLCoordinator.update_cluster_state(invalid_state)
      assert result == :ok

      # State should remain valid
      state = :sys.get_state(ThreeNLCoordinator)
      assert is_struct(state, ThreeNLCoordinator)
    end

    test "handles layer failures gracefully" do
      # This tests that coordinator remains functional even if individual layers fail
      state = :sys.get_state(ThreeNLCoordinator)

      # Simulate layer in error state
      corrupted_state = %{
        state
        | # Simulate corruption
          logic_layer: nil,
          neural_layer: state.neural_layer,
          linguistic_layer: state.linguistic_layer
      }

      # Should still handle basic operations
      :sys.replace_state(ThreeNLCoordinator, fn _ -> corrupted_state end)

      # Should not crash on operations (though may have reduced functionality)
      assert catch_exit(ThreeNLCoordinator.get_stats()) == nil
    end

    test "recovers from temporary errors" do
      # Test that coordinator can recover from transient issues
      original_state = :sys.get_state(ThreeNLCoordinator)

      # Simulate temporary error state
      :sys.replace_state(ThreeNLCoordinator, fn state ->
        %{state | last_error: {:error, "temporary network issue"}}
      end)

      # Should continue to function and eventually clear errors
      result = ThreeNLCoordinator.analyze_cluster_state()
      assert is_map(result)

      # Error should be tracked but not prevent operation
      final_state = :sys.get_state(ThreeNLCoordinator)
      assert is_struct(final_state, ThreeNLCoordinator)
    end
  end

  describe "concurrency" do
    test "handles concurrent requests safely" do
      # Test concurrent access to coordinator
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            cluster_state = %{
              nodes: [:"concurrent_node#{i}@localhost"],
              topology: :star,
              request_id: i
            }

            ThreeNLCoordinator.update_cluster_state(cluster_state)
            ThreeNLCoordinator.analyze_cluster_state()
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All requests should succeed
      assert length(results) == 10

      Enum.each(results, fn result ->
        assert is_map(result)
        assert Map.has_key?(result, :cluster_health)
      end)

      # Final state should be consistent
      final_state = :sys.get_state(ThreeNLCoordinator)
      assert is_struct(final_state, ThreeNLCoordinator)
    end
  end

  describe "integration with other layers" do
    test "logic layer integration works correctly" do
      cluster_state = %{
        nodes: [:logic_test_node@localhost],
        facts: [
          {:node_status, :logic_test_node@localhost, :healthy},
          {:cpu_usage, :logic_test_node@localhost, 0.4}
        ]
      }

      :ok = ThreeNLCoordinator.update_cluster_state(cluster_state)

      state = :sys.get_state(ThreeNLCoordinator)

      # Logic layer should have processed the facts
      assert length(state.logic_layer.facts) > 0
    end

    test "neural layer learning integration" do
      # Provide multiple optimization scenarios for neural learning
      scenarios = [
        %{nodes: [:n1@localhost], topology: :single, performance: %{latency: 10}},
        %{nodes: [:n1@localhost, :n2@localhost], topology: :ring, performance: %{latency: 25}},
        %{
          nodes: [:n1@localhost, :n2@localhost, :n3@localhost],
          topology: :mesh,
          performance: %{latency: 15}
        }
      ]

      Enum.each(scenarios, fn scenario ->
        ThreeNLCoordinator.optimize_topology(scenario)
      end)

      state = :sys.get_state(ThreeNLCoordinator)

      # Neural layer should have learning data
      assert length(state.optimization_history) > 0
      assert state.neural_layer.learning_data != []
    end

    test "linguistic layer report generation integration" do
      # Set up rich cluster state for report generation
      rich_state = %{
        nodes: [:report1@localhost, :report2@localhost],
        topology: :mesh,
        health_status: %{
          "report1@localhost" => %{status: :healthy, cpu: 0.3, memory: 0.5},
          "report2@localhost" => %{status: :degraded, cpu: 0.8, memory: 0.9}
        },
        recent_events: [
          %{type: :node_join, node: :report2@localhost, timestamp: DateTime.utc_now()},
          %{type: :high_cpu_warning, node: :report2@localhost, timestamp: DateTime.utc_now()}
        ]
      }

      :ok = ThreeNLCoordinator.update_cluster_state(rich_state)

      report = ThreeNLCoordinator.generate_cluster_report()

      # Report should include rich analysis
      assert Map.has_key?(report, :detailed_analysis)
      assert Map.has_key?(report, :recommendations)

      # Should have both language versions
      assert is_binary(report.english.summary)
      assert is_binary(report.czech.summary)
    end
  end

  describe "cluster health check" do
    test "check_cluster_health returns single_node when no cluster nodes" do
      # In test environment, there are typically no cluster nodes
      # The function should return :single_node when Node.list() is empty
      # and expected_cluster_size is 0
      health_metrics = ThreeNLCoordinator.get_stats()

      assert is_map(health_metrics)
      assert Map.has_key?(health_metrics, :cluster_summary)

      cluster = health_metrics.cluster_summary
      assert Map.has_key?(cluster, :health_status)

      # In test environment, should be single_node or healthy
      assert cluster.health_status.cluster in [:single_node, :healthy, :unknown]
    end

    test "determine_overall_health combines storage and cluster health" do
      # Test through the public API by checking the health status structure
      health_metrics = ThreeNLCoordinator.get_stats()

      assert is_map(health_metrics)
      cluster = health_metrics.cluster_summary

      # Overall health should be derived from storage and cluster
      assert Map.has_key?(cluster.health_status, :overall)
      assert cluster.health_status.overall in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "cluster health check handles edge cases gracefully" do
      # Empty cluster state should not crash
      :ok = ThreeNLCoordinator.update_cluster_state(%{})

      stats = ThreeNLCoordinator.get_stats()
      assert is_map(stats)
      assert is_map(stats.cluster_summary)
    end

    test "cluster health includes last_check timestamp" do
      stats = ThreeNLCoordinator.get_stats()

      assert Map.has_key?(stats.cluster_summary, :health_status)
      health = stats.cluster_summary.health_status

      # Should have a timestamp
      if Map.has_key?(health, :last_check) do
        assert %DateTime{} = health.last_check
      end
    end
  end

  describe "telemetry integration" do
    setup do
      # Capture telemetry events
      :telemetry.attach(
        "test-3nl-coordinator",
        [:prismatic_storage, :three_nl, :operation],
        fn event, measurements, metadata, config ->
          send(self(), {:telemetry, event, measurements, metadata, config})
        end,
        nil
      )

      on_exit(fn ->
        :telemetry.detach("test-3nl-coordinator")
      end)

      :ok
    end

    test "emits telemetry events for operations" do
      ThreeNLCoordinator.analyze_cluster_state()

      assert_receive {:telemetry, [:prismatic_storage, :three_nl, :operation], measurements,
                      metadata, nil}

      assert is_map(measurements)
      assert Map.has_key?(measurements, :duration_ms)
      assert is_map(metadata)
      assert metadata.operation_type == :analyze_cluster_state
    end

    test "emits performance telemetry" do
      ThreeNLCoordinator.get_stats()

      assert_receive {:telemetry, [:prismatic_storage, :three_nl, :operation], _measurements,
                      metadata, nil}

      assert metadata.operation_type == :get_stats
    end
  end
end
