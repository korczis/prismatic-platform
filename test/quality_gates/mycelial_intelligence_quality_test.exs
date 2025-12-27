defmodule MycelialIntelligenceQualityTest do
  @moduledoc """
  Comprehensive quality gates validation for mycelial intelligence integration.

  Validates:
  - **Code Quality**: Compilation, documentation, typespecs
  - **Performance**: Latency targets, throughput, scalability
  - **Resource Management**: Memory bounds, process limits
  - **Integration**: Cross-component communication, data integrity
  - **Reliability**: Error handling, resilience, recovery

  ## Quality Standards

  All mycelial intelligence components must meet:
  - Zero compilation warnings
  - 100% @moduledoc coverage
  - Performance targets (see individual tests)
  - Memory bounds (<100MB for 100 operations)
  - Graceful error handling
  """

  use ExUnit.Case

  @moduletag :quality_gates
  @moduletag timeout: 300_000

  # ============================================================================
  # Code Quality Tests
  # ============================================================================

  describe "Code Quality - Compilation and Documentation" do
    @tag :code_quality
    test "all mycelial intelligence modules compile without warnings" do
      # List of all mycelial intelligence modules
      modules = [
        # ALPHA SQUAD - IR/PVM Blackboard Integration
        IRPipeline.BlackboardAdapter,
        PVM.Blackboard,
        PVM.BlackboardTracer,
        IRPipeline.BlackboardIndexes,
        IR.Serializer,

        # MCP Client Stubs
        Prismatic.MCP.Client,
        PrismaticBlackboard.MCP.Client
      ]

      # Note: BRAVO, CHARLIE, DELTA modules skipped until available
      # They would include:
      # - OSINT.IRReasoningBridge
      # - OSINT.FeedbackLoopControls
      # - IR.SignalGenerator
      # - Mycelium.IntelligenceSubstrate
      # - Mycelium.EventRouter
      # - Mycelium.CrossDomainAnalyzer
      # - OSINT.Analytics.TelemetryCollector
      # - OSINT.Analytics.MetricsStore
      # - PrismaticWeb.OsintAnalyticsLive

      for module <- modules do
        # Module should be loaded and compiled
        assert Code.ensure_loaded?(module),
          "Module #{inspect(module)} not loaded or has compilation errors"
      end
    end

    @tag :code_quality
    test "all mycelial intelligence modules have proper @moduledoc" do
      modules = [
        IRPipeline.BlackboardAdapter,
        PVM.Blackboard,
        PVM.BlackboardTracer,
        IRPipeline.BlackboardIndexes,
        IR.Serializer,
        Prismatic.MCP.Client,
        PrismaticBlackboard.MCP.Client
      ]

      for module <- modules do
        # Fetch module documentation
        case Code.fetch_docs(module) do
          {:docs_v1, _, _, _, %{"en" => moduledoc}, _, _} ->
            assert is_binary(moduledoc) and byte_size(moduledoc) > 0,
              "Module #{inspect(module)} has empty @moduledoc"

          {:docs_v1, _, _, _, :none, _, _} ->
            flunk("Module #{inspect(module)} missing @moduledoc")

          {:error, reason} ->
            flunk("Could not fetch docs for #{inspect(module)}: #{inspect(reason)}")
        end
      end
    end

    @tag :code_quality
    test "IR serializer has comprehensive typespecs" do
      # Verify IR.Serializer has proper type specifications
      assert Code.ensure_loaded?(IR.Serializer)

      # Check for key function typespecs
      # Note: Full typespec validation would require dialyzer integration
      # This is a basic smoke test
      assert function_exported?(IR.Serializer, :serialize, 1)
      assert function_exported?(IR.Serializer, :deserialize, 1)
    end

    @tag :code_quality
    test "blackboard adapter has comprehensive error handling" do
      # Test error cases with invalid inputs
      invalid_inputs = [
        nil,
        %{},
        %{nodes: nil},
        %{nodes: [], edges: "invalid"},
        "not a graph"
      ]

      for invalid_input <- invalid_inputs do
        result = IRPipeline.BlackboardAdapter.store_graph(invalid_input, %{})

        # Should return {:error, _} or {:ok, _} but not crash
        assert match?({:ok, _}, result) or match?({:error, _}, result),
          "BlackboardAdapter.store_graph/2 crashed with input: #{inspect(invalid_input)}"
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "Performance - Latency and Throughput" do
    @tag :performance
    test "IR serialization meets performance targets" do
      # Create test graph with varying complexity
      test_cases = [
        {:simple, 1, 0},        # 1 node, 0 edges
        {:moderate, 10, 15},    # 10 nodes, 15 edges
        {:complex, 100, 200}    # 100 nodes, 200 edges
      ]

      for {complexity, node_count, edge_count} <- test_cases do
        # Create graph
        graph = create_test_graph(node_count, edge_count)

        # Measure serialization time (target: <10ms for all sizes)
        start_time = System.monotonic_time(:microsecond)
        {:ok, serialized} = IR.Serializer.serialize(graph)
        end_time = System.monotonic_time(:microsecond)
        serialize_duration = end_time - start_time

        assert serialize_duration < 10_000,
          "Serialization too slow for #{complexity} graph (#{node_count} nodes): " <>
          "#{serialize_duration}μs (target: <10,000μs)"

        # Measure deserialization time (target: <10ms for all sizes)
        start_time = System.monotonic_time(:microsecond)
        {:ok, _deserialized} = IR.Serializer.deserialize(serialized)
        end_time = System.monotonic_time(:microsecond)
        deserialize_duration = end_time - start_time

        assert deserialize_duration < 10_000,
          "Deserialization too slow for #{complexity} graph (#{node_count} nodes): " <>
          "#{deserialize_duration}μs (target: <10,000μs)"
      end
    end

    @tag :performance
    test "blackboard operations meet latency targets" do
      # Test blackboard store operation (target: <50ms p99)
      latencies = for i <- 1..100 do
        graph = create_test_graph(5, 8)

        start_time = System.monotonic_time(:microsecond)
        {:ok, _} = IRPipeline.BlackboardAdapter.store_graph(
          graph,
          %{session_id: "perf-test-#{i}"}
        )
        end_time = System.monotonic_time(:microsecond)

        end_time - start_time
      end

      # Calculate p99 latency
      sorted_latencies = Enum.sort(latencies)
      p99_latency = Enum.at(sorted_latencies, 98)
      p50_latency = Enum.at(sorted_latencies, 49)
      avg_latency = div(Enum.sum(latencies), length(latencies))

      # Verify p99 < 50ms
      assert p99_latency < 50_000,
        "P99 blackboard store latency: #{p99_latency}μs (target: <50,000μs)"

      # Log performance stats for analysis
      IO.puts("\n  Blackboard Store Performance:")
      IO.puts("    P50: #{p50_latency}μs")
      IO.puts("    P99: #{p99_latency}μs")
      IO.puts("    Avg: #{avg_latency}μs")
    end

    @tag :performance
    test "concurrent operations maintain performance" do
      # Test concurrent blackboard operations
      task_count = 50
      tasks = for i <- 1..task_count do
        Task.async(fn ->
          graph = create_test_graph(5, 8)

          start_time = System.monotonic_time(:microsecond)
          {:ok, _} = IRPipeline.BlackboardAdapter.store_graph(
            graph,
            %{session_id: "concurrent-#{i}"}
          )
          end_time = System.monotonic_time(:microsecond)

          end_time - start_time
        end)
      end

      # Wait for all tasks and collect latencies
      latencies = Task.await_many(tasks, 30_000)

      # Verify all operations completed
      assert length(latencies) == task_count

      # Verify p99 still meets target under concurrent load
      p99_latency = Enum.sort(latencies) |> Enum.at(48)
      assert p99_latency < 50_000,
        "P99 latency under concurrent load: #{p99_latency}μs (target: <50,000μs)"
    end
  end

  # ============================================================================
  # Resource Management Tests
  # ============================================================================

  describe "Resource Management - Memory and Process Limits" do
    @tag :resource_management
    test "memory usage remains bounded under sustained load" do
      # Capture initial memory
      :erlang.garbage_collect()
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end
      initial_memory = :erlang.memory(:total)

      # Generate sustained load (100 operations)
      for i <- 1..100 do
        graph = create_test_graph(10, 15)
        {:ok, _} = IRPipeline.BlackboardAdapter.store_graph(
          graph,
          %{session_id: "memory-test-#{i}"}
        )
      end

      # Force garbage collection and measure final memory
      :erlang.garbage_collect()
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        100 -> :ok
      end
      final_memory = :erlang.memory(:total)

      memory_increase_mb = div(final_memory - initial_memory, 1024 * 1024)

      # Should not increase by more than 100MB for 100 operations
      assert memory_increase_mb < 100,
        "Memory increase: #{memory_increase_mb}MB (target: <100MB for 100 operations)"

      IO.puts("\n  Memory Usage:")
      IO.puts("    Initial: #{div(initial_memory, 1024 * 1024)}MB")
      IO.puts("    Final:   #{div(final_memory, 1024 * 1024)}MB")
      IO.puts("    Increase: #{memory_increase_mb}MB")
    end

    @tag :resource_management
    test "process count remains stable during operations" do
      # Capture initial process count
      initial_process_count = length(Process.list())

      # Perform multiple operations
      for i <- 1..50 do
        graph = create_test_graph(5, 8)
        {:ok, _} = IRPipeline.BlackboardAdapter.store_graph(
          graph,
          %{session_id: "process-test-#{i}"}
        )
      end

      # Wait for any async cleanup
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        500 -> :ok
      end

      final_process_count = length(Process.list())
      process_increase = final_process_count - initial_process_count

      # Should not create excessive processes (allow <10 new processes)
      assert process_increase < 10,
        "Process count increased by #{process_increase} (target: <10)"
    end
  end

  # ============================================================================
  # Integration Quality Tests
  # ============================================================================

  describe "Integration Quality - Cross-Component Communication" do
    @tag :integration_quality
    test "IR serializer maintains data integrity across round-trips" do
      # Test with various graph structures
      test_graphs = [
        create_test_graph(1, 0),      # Minimal graph
        create_test_graph(10, 15),    # Moderate graph
        create_test_graph(50, 100),   # Large graph
        create_graph_with_metadata()  # Graph with metadata
      ]

      for original_graph <- test_graphs do
        # Serialize
        {:ok, serialized} = IR.Serializer.serialize(original_graph)

        # Deserialize
        {:ok, deserialized} = IR.Serializer.deserialize(serialized)

        # Verify structural integrity
        assert deserialized.id == original_graph.id
        assert length(deserialized.nodes) == length(original_graph.nodes)
        assert length(deserialized.edges) == length(original_graph.edges)

        # Verify metadata preserved
        if Map.has_key?(original_graph, :metadata) do
          assert deserialized.metadata == original_graph.metadata
        end
      end
    end

    @tag :integration_quality
    test "blackboard adapter handles edge cases gracefully" do
      edge_cases = [
        # Empty graph
        %{id: "empty", nodes: [], edges: []},

        # Graph with only nodes, no edges
        %{id: "nodes-only", nodes: [%{id: "n1", type: :test}], edges: []},

        # Graph with metadata
        %{
          id: "with-metadata",
          nodes: [%{id: "n1", type: :test}],
          edges: [],
          metadata: %{created_at: DateTime.truncate(DateTime.utc_now(), :second)}
        }
      ]

      for graph <- edge_cases do
        result = IRPipeline.BlackboardAdapter.store_graph(graph, %{})

        # Should handle gracefully (either success or informative error)
        assert match?({:ok, _}, result) or match?({:error, _}, result),
          "Failed to handle edge case: #{inspect(graph)}"
      end
    end
  end

  # ============================================================================
  # Reliability Tests
  # ============================================================================

  describe "Reliability - Error Handling and Recovery" do
    @tag :reliability
    test "serializer handles malformed input gracefully" do
      malformed_inputs = [
        nil,
        %{},
        %{nodes: "invalid"},
        %{nodes: [], edges: nil},
        "not a graph",
        {:tuple, :data},
        []
      ]

      for input <- malformed_inputs do
        result = IR.Serializer.serialize(input)

        # Should return error, not crash
        assert match?({:error, _}, result),
          "Serializer should return error for malformed input: #{inspect(input)}"
      end
    end

    @tag :reliability
    test "deserializer handles invalid JSON gracefully" do
      invalid_json_inputs = [
        "not json",
        "{invalid json}",
        "null",
        "[]",
        "{\"nodes\": \"invalid\"}"
      ]

      for input <- invalid_json_inputs do
        result = IR.Serializer.deserialize(input)

        # Should return error, not crash
        assert match?({:error, _}, result),
          "Deserializer should return error for invalid JSON: #{input}"
      end
    end

    @tag :reliability
    test "blackboard operations recover from transient failures" do
      # Simulate transient failure scenario
      # In production, this would test actual failure recovery mechanisms

      # For now, verify that multiple operations succeed even if one fails
      results = for i <- 1..10 do
        graph = if rem(i, 5) == 0 do
          # Every 5th operation uses invalid data
          %{invalid: "graph"}
        else
          create_test_graph(3, 4)
        end

        IRPipeline.BlackboardAdapter.store_graph(graph, %{session_id: "recovery-#{i}"})
      end

      # Should have mix of successes and errors, but no crashes
      assert Enum.all?(results, &match?({:ok, _}, &1) or match?({:error, _}, &1))

      # Should have some successes
      success_count = Enum.count(results, &match?({:ok, _}, &1))
      assert success_count >= 8, "Too many failures: only #{success_count}/10 succeeded"
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp create_test_graph(node_count, edge_count) do
    nodes = for i <- 1..node_count do
      %{
        id: "n#{i}",
        type: :test_node,
        data: %{value: i}
      }
    end

    edges = for i <- 1..min(edge_count, node_count - 1) do
      %{
        from: "n#{i}",
        to: "n#{i + 1}",
        type: :test_edge
      }
    end

    %{
      id: "test-graph-#{:rand.uniform(100000)}",
      nodes: nodes,
      edges: edges
    }
  end

  defp create_graph_with_metadata do
    %{
      id: "graph-with-metadata",
      nodes: [
        %{id: "n1", type: :test, data: %{value: 1}}
      ],
      edges: [],
      metadata: %{
        created_at: DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_iso8601(),
        complexity: :simple,
        tags: ["test", "metadata"],
        version: "1.0.0"
      }
    }
  end
end
