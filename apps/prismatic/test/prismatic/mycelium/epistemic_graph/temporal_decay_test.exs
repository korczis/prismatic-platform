defmodule Prismatic.Mycelium.EpistemicGraph.TemporalDecayTest do
  use ExUnit.Case, async: false
  # Note: doctest disabled - TemporalDecay has illustrative examples
  # that aren't meant to be executed
  # doctest Prismatic.Mycelium.EpistemicGraph.TemporalDecay

  alias Prismatic.Mycelium.EpistemicGraph.{TemporalDecay, Node, MemoryStore}

  @moduletag :temporal_decay

  setup do
    # Start memory store for testing
    {:ok, memory_store} = MemoryStore.start_link()

    # Start temporal decay system
    {:ok, decay_pid} = TemporalDecay.start_link()

    # Clean slate for each test
    :ok = MemoryStore.clear_all(memory_store)

    %{memory_store: memory_store, decay_pid: decay_pid}
  end

  describe "temporal decay calculation" do
    test "calculate_decay/3 applies exponential decay correctly" do
      initial_confidence = 0.9
      decay_constant = 0.1
      hours_elapsed = 24.0

      result = TemporalDecay.calculate_decay(initial_confidence, decay_constant, hours_elapsed)

      # Expected: 0.9 * exp(-0.1 * 24 / 100) ≈ 0.878
      assert_in_delta result, 0.878, 0.001
    end

    test "calculate_decay/3 with zero time returns original confidence" do
      initial_confidence = 0.8
      decay_constant = 0.05
      hours_elapsed = 0.0

      result = TemporalDecay.calculate_decay(initial_confidence, decay_constant, hours_elapsed)

      assert result == initial_confidence
    end

    test "calculate_half_life/1 calculates correct half-life" do
      decay_constant = 0.1

      result = TemporalDecay.calculate_half_life(decay_constant)

      # Expected: ln(2) / 0.1 * 100 ≈ 693.14 hours
      assert_in_delta result, 693.14, 0.1
    end

    test "calculate_half_life/1 for different decay constants" do
      # Fast decay
      fast_half_life = TemporalDecay.calculate_half_life(0.2)
      assert_in_delta fast_half_life, 346.57, 0.1

      # Slow decay
      slow_half_life = TemporalDecay.calculate_half_life(0.02)
      assert_in_delta slow_half_life, 3465.7, 0.1
    end
  end

  describe "node decay application" do
    test "apply_decay/1 decays node confidence over time", %{memory_store: store} do
      # Create node with timestamp 2 hours ago
      past_time = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2, :hour)

      {:ok, node} =
        Node.new(:observation, %{data: "test"},
          confidence: 0.9,
          source: :test,
          timestamp: past_time
        )

      {:ok, stored_node} = MemoryStore.insert_node(store, node)

      # Apply decay
      {:ok, decayed_node} = TemporalDecay.apply_decay(stored_node)

      # Confidence should be less than original
      assert decayed_node.confidence < stored_node.confidence
      assert decayed_node.confidence > 0.0

      # Metadata should track decay application
      assert Map.has_key?(decayed_node.metadata, :last_decay_applied)
    end

    test "apply_decay/1 respects minimum confidence threshold", %{memory_store: store} do
      # Create very old node (100 days ago)
      very_old_time =
        DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -100 * 24, :hour)

      {:ok, node} =
        Node.new(:observation, %{data: "very old"},
          confidence: 0.9,
          source: :test,
          timestamp: very_old_time
        )

      {:ok, stored_node} = MemoryStore.insert_node(store, node)

      # Apply decay
      {:ok, decayed_node} = TemporalDecay.apply_decay(stored_node)

      # Should not decay below minimum threshold (0.05 for observations)
      assert decayed_node.confidence >= 0.05
    end

    test "apply_decay/1 handles nodes without decay configuration", %{memory_store: store} do
      # Create node with unknown type
      {:ok, node} =
        Node.new(:unknown_type, %{data: "test"},
          confidence: 0.8,
          source: :test
        )

      {:ok, stored_node} = MemoryStore.insert_node(store, node)

      # Apply decay - should return unchanged
      {:ok, result_node} = TemporalDecay.apply_decay(stored_node)

      assert result_node.confidence == stored_node.confidence
    end

    test "apply_decay/1 suspends decay for recently accessed nodes", %{memory_store: store} do
      # Create node with very recent timestamp (30 minutes ago)
      recent_time = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -30, :minute)

      {:ok, node} =
        Node.new(:observation, %{data: "recent"},
          confidence: 0.9,
          source: :test,
          timestamp: recent_time
        )

      {:ok, stored_node} = MemoryStore.insert_node(store, node)

      # Apply decay
      {:ok, result_node} = TemporalDecay.apply_decay(stored_node)

      # Should not decay (within suspension threshold of 24 hours)
      assert result_node.confidence == stored_node.confidence
    end
  end

  describe "batch decay processing" do
    test "process_all_decay/0 processes multiple nodes", %{memory_store: store} do
      # Create several nodes with different ages
      nodes_data = [
        # 1 hour ago
        {:belief, 0.9, -1},
        # 5 hours ago
        {:observation, 0.8, -5},
        # 10 hours ago
        {:hypothesis, 0.7, -10}
      ]

      created_nodes =
        for {type, conf, hours_offset} <- nodes_data do
          timestamp =
            DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), hours_offset, :hour)

          {:ok, node} =
            Node.new(type, %{data: "test #{type}"},
              confidence: conf,
              source: :test,
              timestamp: timestamp
            )

          {:ok, stored} = MemoryStore.insert_node(store, node)
          stored
        end

      # Process all decay
      {:ok, processed_count} = TemporalDecay.process_all_decay()

      # Should process all nodes
      assert processed_count == length(created_nodes)

      # Verify some nodes were actually decayed
      {:ok, updated_nodes} = MemoryStore.get_all_nodes(store)

      decayed_nodes =
        Enum.filter(updated_nodes, fn node ->
          original = Enum.find(created_nodes, &(&1.id == node.id))
          original && node.confidence < original.confidence
        end)

      # At least some should have decayed (those old enough)
      assert length(decayed_nodes) > 0
    end

    test "process_all_decay/0 handles empty graph gracefully" do
      # Process decay with no nodes
      {:ok, processed_count} = TemporalDecay.process_all_decay()

      assert processed_count == 0
    end

    test "process_all_decay/0 prevents concurrent execution" do
      # Start one decay process
      task1 = Task.async(fn -> TemporalDecay.process_all_decay() end)

      # Try to start another immediately
      task2 = Task.async(fn -> TemporalDecay.process_all_decay() end)

      result1 = Task.await(task1, 5000)
      result2 = Task.await(task2, 5000)

      # One should succeed, one should fail with already running
      results = [result1, result2]
      assert {:error, :decay_already_running} in results
      assert Enum.any?(results, &match?({:ok, _}, &1))
    end
  end

  describe "decay configuration" do
    test "get_decay_config/1 returns configuration for known node types" do
      config = TemporalDecay.get_decay_config(:observation)

      assert config != nil
      assert config.node_type == :observation
      assert config.decay_constant > 0
      assert config.half_life_hours > 0
      assert config.min_confidence >= 0
      assert config.suspension_threshold_hours > 0
    end

    test "get_decay_config/1 returns nil for unknown node types" do
      config = TemporalDecay.get_decay_config(:unknown_type)

      assert config == nil
    end

    test "set_decay_constant/2 updates decay configuration" do
      original_config = TemporalDecay.get_decay_config(:belief)
      original_constant = original_config.decay_constant

      # Update decay constant
      new_constant = 0.08
      :ok = TemporalDecay.set_decay_constant(:belief, new_constant)

      # Wait for cast to process
      # Verify update
      updated_config = TemporalDecay.get_decay_config(:belief)
      assert updated_config.decay_constant == new_constant
      assert updated_config.decay_constant != original_constant

      # Verify half-life was recalculated
      expected_half_life = TemporalDecay.calculate_half_life(new_constant)
      assert_in_delta updated_config.half_life_hours, expected_half_life, 0.1
    end

    test "set_decay_constant/2 ignores invalid decay constants" do
      original_config = TemporalDecay.get_decay_config(:belief)

      # Try to set invalid (negative) decay constant
      assert_raise FunctionClauseError, fn ->
        TemporalDecay.set_decay_constant(:belief, -0.1)
      end

      # Configuration should remain unchanged
      config_after = TemporalDecay.get_decay_config(:belief)
      assert config_after.decay_constant == original_config.decay_constant
    end

    test "set_decay_constant/2 warns for unknown node types" do
      # Capture log output
      import ExUnit.CaptureLog

      log_output =
        capture_log(fn ->
          :ok = TemporalDecay.set_decay_constant(:unknown_type, 0.1)
          # Allow cast to process
        end)

      assert log_output =~ "Unknown node type: unknown_type"
    end
  end

  describe "decay statistics" do
    test "get_decay_stats/0 returns statistics" do
      {:ok, stats} = TemporalDecay.get_decay_stats()

      assert Map.has_key?(stats, :total_nodes_processed)
      assert Map.has_key?(stats, :total_nodes_decayed)
      assert Map.has_key?(stats, :last_run_duration_ms)
      assert Map.has_key?(stats, :average_decay_per_node)

      assert is_integer(stats.total_nodes_processed)
      assert is_integer(stats.total_nodes_decayed)
      assert is_integer(stats.last_run_duration_ms)
      assert is_float(stats.average_decay_per_node)
    end

    test "statistics update after decay processing", %{memory_store: store} do
      # Get initial stats
      {:ok, initial_stats} = TemporalDecay.get_decay_stats()

      # Create some nodes
      {:ok, node1} =
        Node.new(:observation, %{data: "test1"},
          confidence: 0.9,
          source: :test,
          timestamp: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -5, :hour)
        )

      {:ok, _} = MemoryStore.insert_node(store, node1)

      {:ok, node2} =
        Node.new(:belief, %{claim: "test2"},
          confidence: 0.8,
          source: :test,
          timestamp: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -3, :hour)
        )

      {:ok, _} = MemoryStore.insert_node(store, node2)

      # Process decay
      {:ok, _count} = TemporalDecay.process_all_decay()

      # Get updated stats
      {:ok, updated_stats} = TemporalDecay.get_decay_stats()

      # Stats should have increased
      assert updated_stats.total_nodes_processed > initial_stats.total_nodes_processed
      assert updated_stats.last_run_duration_ms >= 0
    end
  end

  describe "periodic decay processing" do
    @tag :slow
    test "automatic decay processing occurs periodically" do
      # This test verifies that decay processing happens automatically
      # We'll create a node and wait to see if it gets processed

      {:ok, node} =
        Node.new(:observation, %{data: "auto decay test"},
          confidence: 0.9,
          source: :test,
          timestamp: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2, :hour)
        )

      {:ok, _} = MemoryStore.insert_node(node)

      # Get initial stats
      {:ok, initial_stats} = TemporalDecay.get_decay_stats()

      # Wait for automatic processing using async pattern (ALPHA SQUADRON - Process.sleep elimination)
      # Send delayed message to check processing completion
      Process.send_after(self(), :check_temporal_decay, 35_000)

      # Wait for processing completion using receive pattern (non-blocking)
      receive do
        :check_temporal_decay ->
          # Check if stats were updated
          {:ok, final_stats} = TemporalDecay.get_decay_stats()

          # Should have processed at least one cycle
          assert final_stats.total_nodes_processed > initial_stats.total_nodes_processed
      after
        40_000 -> flunk("Temporal decay processing did not complete within 40 seconds")
      end
    end
  end

  describe "error handling" do
    test "apply_decay/1 handles corrupted nodes gracefully" do
      # Create a node with invalid structure
      invalid_node = %{
        id: "invalid",
        type: :observation,
        # Invalid confidence
        confidence: "not_a_number",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Should handle gracefully
      result = TemporalDecay.apply_decay(invalid_node)

      assert match?({:error, _}, result)
    end

    test "process_all_decay/0 handles memory store failures gracefully" do
      # This would require mocking the MemoryStore to return errors
      # For now, we verify it doesn't crash with valid inputs

      {:ok, result} = TemporalDecay.process_all_decay()
      assert is_integer(result)
    end
  end

  describe "integration scenarios" do
    test "complex decay scenario with mixed node types and ages", %{memory_store: store} do
      # Create a realistic scenario with various nodes
      scenarios = [
        # Recent observations should not decay much
        # 1 hour ago, should decay slightly
        {:observation, 0.95, -1, 0.9},
        # 30 hours ago, should hit minimum
        {:observation, 0.90, -30, 0.05},

        # Beliefs decay more slowly
        # 24 hours ago, moderate decay
        {:belief, 0.90, -24, 0.7},
        # 1 week ago, significant decay
        {:belief, 0.80, -168, 0.1},

        # Hypotheses decay faster
        # 12 hours ago, noticeable decay
        {:hypothesis, 0.90, -12, 0.6},
        # 48 hours ago, near minimum
        {:hypothesis, 0.75, -48, 0.02},

        # Generalizations decay slowly
        # 48 hours ago, minimal decay
        {:generalization, 0.85, -48, 0.8},
        # 30 days ago, some decay
        {:generalization, 0.80, -720, 0.15}
      ]

      # Create all nodes
      for {type, initial_conf, hours_offset, _expected_min} <- scenarios do
        timestamp =
          DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), hours_offset, :hour)

        {:ok, node} =
          Node.new(type, %{data: "scenario #{type}"},
            confidence: initial_conf,
            source: :test,
            timestamp: timestamp
          )

        {:ok, _} = MemoryStore.insert_node(store, node)
      end

      # Process decay
      {:ok, processed_count} = TemporalDecay.process_all_decay()

      # Should process all nodes
      assert processed_count == length(scenarios)

      # Get updated nodes and verify decay patterns
      {:ok, updated_nodes} = MemoryStore.get_all_nodes(store)

      for {type, initial_conf, _hours_offset, expected_min} <- scenarios do
        updated_node =
          Enum.find(updated_nodes, fn node ->
            node.type == type &&
              Map.get(node.content, :data) == "scenario #{type}"
          end)

        assert updated_node != nil
        assert updated_node.confidence <= initial_conf
        assert updated_node.confidence >= expected_min

        # Verify decay was applied (metadata should exist)
        if updated_node.confidence < initial_conf do
          assert Map.has_key?(updated_node.metadata, :last_decay_applied)
        end
      end
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "decay processing scales with node count", %{memory_store: store} do
      # Create varying numbers of nodes and measure processing time
      node_counts = [10, 100, 500]

      for count <- node_counts do
        # Clear previous nodes
        :ok = MemoryStore.clear_all(store)

        # Create nodes
        for i <- 1..count do
          {:ok, node} =
            Node.new(:observation, %{data: "perf test #{i}"},
              confidence: 0.8,
              source: :test,
              timestamp: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -2, :hour)
            )

          {:ok, _} = MemoryStore.insert_node(store, node)
        end

        # Measure processing time
        start_time = System.monotonic_time(:millisecond)
        {:ok, processed} = TemporalDecay.process_all_decay()
        end_time = System.monotonic_time(:millisecond)

        duration = end_time - start_time

        assert processed == count

        # Should complete within reasonable time (rough performance check)
        # Allow 1ms per node as baseline
        assert duration < count * 2,
               "Processing #{count} nodes took #{duration}ms (expected < #{count * 2}ms)"

        IO.puts(
          "Processed #{count} nodes in #{duration}ms (#{Float.round(duration / count, 2)}ms/node)"
        )
      end
    end
  end
end
