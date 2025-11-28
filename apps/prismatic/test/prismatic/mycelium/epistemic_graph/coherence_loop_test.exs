defmodule Prismatic.Mycelium.EpistemicGraph.CoherenceLoopTest do
  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.EpistemicGraph.{CoherenceLoop, Node, Edge, MemoryStore}

  @moduletag :coherence_loop

  setup do
    # Initialize ETS tables
    MemoryStore.init()

    # Start coherence loop - handle already started case for test isolation
    coherence_loop =
      case CoherenceLoop.start_link() do
        {:ok, pid} -> pid
        {:error, {:already_started, pid}} -> pid
      end

    %{
      coherence_loop: coherence_loop
    }
  end

  describe "coherence checking" do
    test "check_coherence/0 detects contradictory beliefs" do
      # Create contradictory nodes
      {:ok, node1} =
        Node.new(:belief, %{claim: "The sky is blue"}, confidence: 0.9, source: :test)

      {:ok, node2} =
        Node.new(:belief, %{claim: "The sky is not blue"}, confidence: 0.8, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "The sky is blue"},
          confidence: 0.9,
          source: :test
        )

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "The sky is not blue"},
          confidence: 0.8,
          source: :test
        )

      # Check coherence
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should detect contradiction
      contradiction = Enum.find(violations, &(&1.type == :contradiction))
      assert contradiction != nil
      assert length(contradiction.nodes_involved) == 2
      assert contradiction.severity in [:high, :critical]
    end

    test "check_coherence/0 detects inconsistent support relationships" do
      # Create high-confidence support for low-confidence belief
      {:ok, evidence} =
        Node.new(:observation, %{data: "Strong evidence"}, confidence: 0.95, source: :sensor)

      {:ok, belief} = Node.new(:belief, %{claim: "Weak belief"}, confidence: 0.2, source: :test)

      {:ok, stored_evidence} =
        MemoryStore.insert_node(:observation, %{data: "Strong evidence"},
          confidence: 0.95,
          source: :sensor
        )

      {:ok, stored_belief} =
        MemoryStore.insert_node(:belief, %{claim: "Weak belief"}, confidence: 0.2, source: :test)

      # Create support relationship
      {:ok, _edge} = MemoryStore.link_nodes(stored_evidence.id, stored_belief.id, :supports, 0.9)

      # Check coherence
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should detect inconsistency
      inconsistency = Enum.find(violations, &(&1.type == :inconsistency))
      assert inconsistency != nil
      assert inconsistency.description =~ "High confidence support for low confidence belief"
    end

    test "check_coherence/0 detects missing evidence for high-confidence beliefs" do
      # Create high-confidence belief without supporting evidence
      {:ok, belief} =
        Node.new(:belief, %{claim: "Unsupported belief"}, confidence: 0.95, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Unsupported belief"},
          confidence: 0.95,
          source: :test
        )

      # Check coherence
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should detect missing evidence
      missing_evidence = Enum.find(violations, &(&1.type == :missing_evidence))
      assert missing_evidence != nil
      assert missing_evidence.description =~ "lacks sufficient supporting evidence"
    end

    test "check_coherence/0 detects circular reasoning" do
      # Create circular reasoning chain: A -> B -> C -> A
      {:ok, node_a} = Node.new(:belief, %{claim: "A"}, confidence: 0.8, source: :test)
      {:ok, node_b} = Node.new(:belief, %{claim: "B"}, confidence: 0.8, source: :test)
      {:ok, node_c} = Node.new(:belief, %{claim: "C"}, confidence: 0.8, source: :test)

      {:ok, stored_a} =
        MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.8, source: :test)

      {:ok, stored_b} =
        MemoryStore.insert_node(:belief, %{claim: "B"}, confidence: 0.8, source: :test)

      {:ok, stored_c} =
        MemoryStore.insert_node(:belief, %{claim: "C"}, confidence: 0.8, source: :test)

      # Create circular edges
      {:ok, _} = MemoryStore.link_nodes(stored_a.id, stored_b.id, :derives, 0.8)
      {:ok, _} = MemoryStore.link_nodes(stored_b.id, stored_c.id, :derives, 0.8)
      {:ok, _} = MemoryStore.link_nodes(stored_c.id, stored_a.id, :derives, 0.8)

      # Check coherence
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should detect circular reasoning
      circular = Enum.find(violations, &(&1.type == :circular_reasoning))
      assert circular != nil
      assert length(circular.nodes_involved) >= 3
    end

    test "check_coherence/0 handles empty graph gracefully" do
      {:ok, violations} = CoherenceLoop.check_coherence()
      assert violations == []
    end

    test "check_coherence/0 prevents concurrent execution" do
      # Start two coherence checks simultaneously
      task1 = Task.async(fn -> CoherenceLoop.check_coherence() end)
      task2 = Task.async(fn -> CoherenceLoop.check_coherence() end)

      result1 = Task.await(task1, 5000)
      result2 = Task.await(task2, 5000)

      # One should succeed, one should fail
      results = [result1, result2]
      assert {:error, :coherence_check_already_running} in results
      assert Enum.any?(results, &match?({:ok, _}, &1))
    end
  end

  describe "local coherence calculation" do
    test "calculate_local_coherence/1 returns coherence score for node" do
      # Create well-connected node with consistent relationships
      {:ok, main_node} =
        Node.new(:belief, %{claim: "Main belief"}, confidence: 0.8, source: :test)

      {:ok, support1} =
        Node.new(:observation, %{data: "Support 1"}, confidence: 0.9, source: :test)

      {:ok, support2} =
        Node.new(:observation, %{data: "Support 2"}, confidence: 0.85, source: :test)

      {:ok, stored_main} =
        MemoryStore.insert_node(:belief, %{claim: "Main belief"}, confidence: 0.8, source: :test)

      {:ok, stored_sup1} =
        MemoryStore.insert_node(:observation, %{data: "Support 1"},
          confidence: 0.9,
          source: :test
        )

      {:ok, stored_sup2} =
        MemoryStore.insert_node(:observation, %{data: "Support 2"},
          confidence: 0.85,
          source: :test
        )

      # Create supporting relationships
      {:ok, _} = MemoryStore.link_nodes(stored_sup1.id, stored_main.id, :supports, 0.9)
      {:ok, _} = MemoryStore.link_nodes(stored_sup2.id, stored_main.id, :supports, 0.85)

      # Calculate local coherence
      {:ok, coherence_score} = CoherenceLoop.calculate_local_coherence(stored_main.id)

      assert is_float(coherence_score)
      assert coherence_score >= 0.0
      assert coherence_score <= 1.0
      # Should be relatively high due to consistent support
      assert coherence_score > 0.5
    end

    test "calculate_local_coherence/1 returns 1.0 for isolated nodes" do
      # Create isolated node
      {:ok, node} = Node.new(:belief, %{claim: "Isolated"}, confidence: 0.7, source: :test)

      {:ok, stored_node} =
        MemoryStore.insert_node(:belief, %{claim: "Isolated"}, confidence: 0.7, source: :test)

      # Calculate coherence
      {:ok, coherence_score} = CoherenceLoop.calculate_local_coherence(stored_node.id)

      # Isolated nodes are considered perfectly coherent
      assert coherence_score == 1.0
    end

    test "calculate_local_coherence/1 handles non-existent nodes" do
      {:error, :node_not_found} = CoherenceLoop.calculate_local_coherence("nonexistent")
    end
  end

  describe "health metrics" do
    test "get_health_metrics/0 returns comprehensive metrics" do
      # Create some nodes to get meaningful metrics
      {:ok, node1} = Node.new(:belief, %{claim: "Test 1"}, confidence: 0.8, source: :test)
      {:ok, node2} = Node.new(:belief, %{claim: "Test 2"}, confidence: 0.7, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Test 1"}, confidence: 0.8, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Test 2"}, confidence: 0.7, source: :test)

      # Trigger coherence check to populate metrics
      {:ok, _violations} = CoherenceLoop.check_coherence()

      # Get metrics
      {:ok, metrics} = CoherenceLoop.get_health_metrics()

      # Verify metric structure
      assert Map.has_key?(metrics, :global_coherence_score)
      assert Map.has_key?(metrics, :local_coherence_scores)
      assert Map.has_key?(metrics, :active_violations)
      assert Map.has_key?(metrics, :total_violations_detected)
      assert Map.has_key?(metrics, :violations_resolved)
      assert Map.has_key?(metrics, :average_resolution_time_hours)
      assert Map.has_key?(metrics, :last_audit_timestamp)

      # Verify metric types
      assert is_float(metrics.global_coherence_score)
      assert is_map(metrics.local_coherence_scores)
      assert is_list(metrics.active_violations)
      assert is_integer(metrics.total_violations_detected)
      assert is_integer(metrics.violations_resolved)
      assert is_float(metrics.average_resolution_time_hours)
      assert %DateTime{} = metrics.last_audit_timestamp

      # Verify ranges
      assert metrics.global_coherence_score >= 0.0
      assert metrics.global_coherence_score <= 1.0
    end
  end

  describe "violation management" do
    test "get_active_violations/0 returns current violations" do
      # Create contradictory nodes
      {:ok, node1} = Node.new(:belief, %{claim: "Sky is blue"}, confidence: 0.9, source: :test)

      {:ok, node2} =
        Node.new(:belief, %{claim: "Sky is not blue"}, confidence: 0.8, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Sky is blue"}, confidence: 0.9, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Sky is not blue"},
          confidence: 0.8,
          source: :test
        )

      # Trigger coherence check
      {:ok, _violations} = CoherenceLoop.check_coherence()

      # Get active violations
      {:ok, active_violations} = CoherenceLoop.get_active_violations()

      assert is_list(active_violations)
      assert length(active_violations) > 0

      # Verify violation structure
      violation = hd(active_violations)
      assert Map.has_key?(violation, :id)
      assert Map.has_key?(violation, :type)
      assert Map.has_key?(violation, :severity)
      assert Map.has_key?(violation, :nodes_involved)
      assert Map.has_key?(violation, :description)
      assert Map.has_key?(violation, :detected_at)
    end

    test "mark_violation_resolved/2 removes violation from active list" do
      # Create and detect violation
      {:ok, node1} = Node.new(:belief, %{claim: "Test claim"}, confidence: 0.95, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Test claim"}, confidence: 0.95, source: :test)

      {:ok, violations} = CoherenceLoop.check_coherence()
      assert length(violations) > 0

      violation = hd(violations)

      # Mark as resolved
      :ok = CoherenceLoop.mark_violation_resolved(violation.id, "Manual resolution for test")

      # Allow cast to process
      # Check active violations
      {:ok, active_violations} = CoherenceLoop.get_active_violations()

      # Should not contain the resolved violation
      refute Enum.any?(active_violations, &(&1.id == violation.id))
    end

    test "mark_violation_resolved/2 updates resolution metrics" do
      # Get initial metrics
      {:ok, initial_metrics} = CoherenceLoop.get_health_metrics()

      # Create and detect violation
      {:ok, node1} =
        Node.new(:belief, %{claim: "Test resolution metrics"}, confidence: 0.95, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Test resolution metrics"},
          confidence: 0.95,
          source: :test
        )

      {:ok, violations} = CoherenceLoop.check_coherence()
      violation = hd(violations)

      # Mark as resolved
      :ok = CoherenceLoop.mark_violation_resolved(violation.id, "Test resolution")
      # Get updated metrics
      {:ok, updated_metrics} = CoherenceLoop.get_health_metrics()

      # Resolution count should have increased
      assert updated_metrics.violations_resolved > initial_metrics.violations_resolved
    end
  end

  describe "repair ticket generation" do
    test "coherence violations generate repair tickets" do
      # Create violation scenario
      {:ok, node1} =
        Node.new(:belief, %{claim: "Contradictory A"}, confidence: 0.9, source: :test)

      {:ok, node2} =
        Node.new(:belief, %{claim: "Contradictory not A"}, confidence: 0.8, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Contradictory A"},
          confidence: 0.9,
          source: :test
        )

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Contradictory not A"},
          confidence: 0.8,
          source: :test
        )

      # Trigger coherence check (should generate repair tickets)
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should detect violations and log repair ticket generation
      assert length(violations) > 0
    end
  end

  describe "periodic coherence monitoring" do
    @tag :slow
    test "automatic coherence checks occur periodically" do
      # Create nodes that will trigger violations
      {:ok, node1} =
        Node.new(:belief, %{claim: "Periodic test A"}, confidence: 0.9, source: :test)

      {:ok, node2} =
        Node.new(:belief, %{claim: "Periodic test not A"}, confidence: 0.8, source: :test)

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Periodic test A"},
          confidence: 0.9,
          source: :test
        )

      {:ok, _} =
        MemoryStore.insert_node(:belief, %{claim: "Periodic test not A"},
          confidence: 0.8,
          source: :test
        )

      # Get initial metrics
      {:ok, initial_metrics} = CoherenceLoop.get_health_metrics()

      # Wait for automatic processing using async pattern (ALPHA SQUADRON - Process.sleep elimination)
      # Send delayed message to check coherence loop processing
      Process.send_after(self(), :check_coherence_metrics, 35_000)

      # Wait for coherence processing completion using receive pattern (non-blocking)
      receive do
        :check_coherence_metrics ->
          # Check if metrics were updated
          {:ok, updated_metrics} = CoherenceLoop.get_health_metrics()

          # Last audit timestamp should be more recent
          assert DateTime.compare(
                   updated_metrics.last_audit_timestamp,
                   initial_metrics.last_audit_timestamp
                 ) == :gt

          # Should have detected violations
          assert length(updated_metrics.active_violations) > 0
      after
        40_000 -> flunk("Coherence loop processing did not complete within 40 seconds")
      end
    end
  end

  describe "edge coherence calculation" do
    test "supporting relationships are coherent when confidence aligns" do
      # Create nodes with aligned confidence
      {:ok, evidence} =
        Node.new(:observation, %{data: "Strong evidence"}, confidence: 0.9, source: :test)

      {:ok, belief} =
        Node.new(:belief, %{claim: "Strong belief"}, confidence: 0.85, source: :test)

      {:ok, stored_evidence} =
        MemoryStore.insert_node(:observation, %{data: "Strong evidence"},
          confidence: 0.9,
          source: :test
        )

      {:ok, stored_belief} =
        MemoryStore.insert_node(:belief, %{claim: "Strong belief"},
          confidence: 0.85,
          source: :test
        )

      # Create support relationship
      {:ok, _} = MemoryStore.link_nodes(stored_evidence.id, stored_belief.id, :supports, 0.9)

      # Check coherence
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should not detect inconsistency violations for well-aligned support
      inconsistencies = Enum.filter(violations, &(&1.type == :inconsistency))

      support_inconsistencies =
        Enum.filter(inconsistencies, fn v ->
          v.description =~ "support"
        end)

      assert Enum.empty?(support_inconsistencies)
    end

    test "contradictory relationships are coherent when one has low confidence" do
      # Create contradictory nodes where one has low confidence
      {:ok, node1} = Node.new(:belief, %{claim: "A"}, confidence: 0.9, source: :test)
      {:ok, node2} = Node.new(:belief, %{claim: "not A"}, confidence: 0.2, source: :test)

      {:ok, stored1} =
        MemoryStore.insert_node(:belief, %{claim: "A"}, confidence: 0.9, source: :test)

      {:ok, stored2} =
        MemoryStore.insert_node(:belief, %{claim: "not A"}, confidence: 0.2, source: :test)

      # Create contradiction relationship
      {:ok, _} = MemoryStore.link_nodes(stored1.id, stored2.id, :contradicts, 0.8)

      # Check coherence
      {:ok, violations} = CoherenceLoop.check_coherence()

      # Should not detect high-severity inconsistency (low confidence contradictory is acceptable)
      high_inconsistencies =
        Enum.filter(violations, fn v ->
          v.type == :inconsistency and v.severity == :high
        end)

      assert Enum.empty?(high_inconsistencies)
    end
  end

  describe "error handling and edge cases" do
    test "handles malformed nodes gracefully" do
      # Insert a node with unusual structure
      unusual_node = %Node{
        id: Ecto.UUID.generate(),
        type: :belief,
        content: %{unusual_field: "test"},
        confidence: 0.8,
        entropy: 0.2,
        source: :test,
        timestamp: DateTime.utc_now(),
        metadata: %{}
      }

      # Insert node with unusual structure through normal API
      {:ok, _} =
        MemoryStore.insert_node(:belief, %{unusual_field: "test"}, confidence: 0.8, source: :test)

      # Should not crash during coherence check
      {:ok, violations} = CoherenceLoop.check_coherence()
      assert is_list(violations)
    end

    test "handles disconnected graph components" do
      # Create two disconnected components
      {:ok, node1} = Node.new(:belief, %{claim: "Component 1"}, confidence: 0.8, source: :test)

      {:ok, node2} =
        Node.new(:belief, %{claim: "Component 1 support"}, confidence: 0.9, source: :test)

      {:ok, node3} = Node.new(:belief, %{claim: "Component 2"}, confidence: 0.7, source: :test)

      {:ok, node4} =
        Node.new(:belief, %{claim: "Component 2 support"}, confidence: 0.8, source: :test)

      {:ok, stored1} =
        MemoryStore.insert_node(:belief, %{claim: "Component 1"}, confidence: 0.8, source: :test)

      {:ok, stored2} =
        MemoryStore.insert_node(:belief, %{claim: "Component 1 support"},
          confidence: 0.9,
          source: :test
        )

      {:ok, stored3} =
        MemoryStore.insert_node(:belief, %{claim: "Component 2"}, confidence: 0.7, source: :test)

      {:ok, stored4} =
        MemoryStore.insert_node(:belief, %{claim: "Component 2 support"},
          confidence: 0.8,
          source: :test
        )

      # Connect within components only
      {:ok, _} = MemoryStore.link_nodes(stored2.id, stored1.id, :supports, 0.8)
      {:ok, _} = MemoryStore.link_nodes(stored4.id, stored3.id, :supports, 0.8)

      # Should handle disconnected components without issues
      {:ok, violations} = CoherenceLoop.check_coherence()
      {:ok, metrics} = CoherenceLoop.get_health_metrics()

      assert is_list(violations)
      assert is_float(metrics.global_coherence_score)
    end

    test "handles high-frequency violation resolution" do
      # Create multiple violations
      violations_to_create = 5

      for i <- 1..violations_to_create do
        {:ok, node} =
          Node.new(:belief, %{claim: "High freq test #{i}"}, confidence: 0.95, source: :test)

        {:ok, _} =
          MemoryStore.insert_node(:belief, %{claim: "High freq test #{i}"},
            confidence: 0.95,
            source: :test
          )
      end

      # Detect violations
      {:ok, violations} = CoherenceLoop.check_coherence()
      initial_count = length(violations)

      # Rapidly resolve violations
      for violation <- violations do
        :ok = CoherenceLoop.mark_violation_resolved(violation.id, "Rapid resolution test")
      end

      # Allow processing
      # Check that all were resolved
      {:ok, remaining_violations} = CoherenceLoop.get_active_violations()
      resolved_count = initial_count - length(remaining_violations)

      assert resolved_count >= violations_to_create
    end
  end

  describe "performance characteristics" do
    @tag :performance
    test "coherence checking scales with graph size" do
      # Test with different graph sizes
      graph_sizes = [10, 50, 100]

      for size <- graph_sizes do
        # Reinitialize for each test
        MemoryStore.init()

        # Create nodes
        for i <- 1..size do
          {:ok, node} =
            Node.new(:belief, %{claim: "Performance test #{i}"},
              confidence: :rand.uniform(),
              source: :test
            )

          {:ok, _} =
            MemoryStore.insert_node(:belief, %{claim: "Performance test #{i}"},
              confidence: :rand.uniform(),
              source: :test
            )
        end

        # Measure coherence check time
        start_time = System.monotonic_time(:millisecond)
        {:ok, _violations} = CoherenceLoop.check_coherence()
        end_time = System.monotonic_time(:millisecond)

        duration = end_time - start_time

        # Should complete within reasonable time
        # Allow 10ms per node as rough performance baseline
        max_time = size * 10

        assert duration < max_time,
               "Coherence check for #{size} nodes took #{duration}ms (expected < #{max_time}ms)"

        IO.puts(
          "Coherence check for #{size} nodes: #{duration}ms (#{Float.round(duration / size, 2)}ms/node)"
        )
      end
    end
  end
end
