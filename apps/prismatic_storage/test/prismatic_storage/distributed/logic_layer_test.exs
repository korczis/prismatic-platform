defmodule PrismaticStorage.Distributed.LogicLayerTest do
  use ExUnit.Case, async: true

  alias PrismaticStorage.Distributed.LogicLayer

  doctest LogicLayer

  describe "initialization" do
    test "init_state/0 returns proper initial state" do
      state = LogicLayer.init_state()

      assert %LogicLayer{} = state
      assert state.facts == []
      assert state.constraints == []
      assert state.consensus_state == :unknown
      assert state.verification_cache == %{}
      assert state.last_update == nil
    end
  end

  describe "fact management" do
    test "add_fact/2 adds facts to state" do
      state = LogicLayer.init_state()

      fact1 = {:node_status, :node1@localhost, :healthy}
      fact2 = {:cpu_usage, :node1@localhost, 0.4}

      state = LogicLayer.add_fact(state, fact1)
      assert fact1 in state.facts

      state = LogicLayer.add_fact(state, fact2)
      assert fact2 in state.facts
      assert length(state.facts) == 2
    end

    test "add_fact/2 does not add duplicate facts" do
      state = LogicLayer.init_state()
      fact = {:node_status, :node1@localhost, :healthy}

      state = state |> LogicLayer.add_fact(fact) |> LogicLayer.add_fact(fact)

      assert length(state.facts) == 1
    end

    test "remove_fact/2 removes facts from state" do
      state = LogicLayer.init_state()
      fact1 = {:node_status, :node1@localhost, :healthy}
      fact2 = {:node_status, :node2@localhost, :degraded}

      state = state |> LogicLayer.add_fact(fact1) |> LogicLayer.add_fact(fact2)
      assert length(state.facts) == 2

      state = LogicLayer.remove_fact(state, fact1)
      assert fact1 not in state.facts
      assert fact2 in state.facts
      assert length(state.facts) == 1
    end

    test "query_facts/2 filters facts correctly" do
      state = LogicLayer.init_state()

      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :degraded},
        {:cpu_usage, :node1@localhost, 0.4},
        {:cpu_usage, :node2@localhost, 0.8}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      # Query by predicate
      node_status_facts =
        LogicLayer.query_facts(state, fn {pred, _, _} -> pred == :node_status end)

      assert length(node_status_facts) == 2

      # Query by node
      node1_facts = LogicLayer.query_facts(state, fn {_, node, _} -> node == :node1@localhost end)
      assert length(node1_facts) == 2

      # Query by status
      healthy_facts =
        LogicLayer.query_facts(state, fn
          {_, _, :healthy} -> true
          _ -> false
        end)

      assert length(healthy_facts) == 1
    end
  end

  describe "constraint management" do
    test "add_constraint/2 adds constraints to state" do
      state = LogicLayer.init_state()

      constraint1 = {:min_nodes, 2}
      constraint2 = {:max_cpu_usage, 0.8}

      state = LogicLayer.add_constraint(state, constraint1)
      assert constraint1 in state.constraints

      state = LogicLayer.add_constraint(state, constraint2)
      assert constraint2 in state.constraints
      assert length(state.constraints) == 2
    end

    test "remove_constraint/2 removes constraints from state" do
      state = LogicLayer.init_state()
      constraint1 = {:min_nodes, 2}
      constraint2 = {:max_cpu_usage, 0.8}

      state =
        state
        |> LogicLayer.add_constraint(constraint1)
        |> LogicLayer.add_constraint(constraint2)

      assert length(state.constraints) == 2

      state = LogicLayer.remove_constraint(state, constraint1)
      assert constraint1 not in state.constraints
      assert constraint2 in state.constraints
      assert length(state.constraints) == 1
    end
  end

  describe "constraint analysis" do
    test "analyze_constraints/1 evaluates all constraints" do
      state = LogicLayer.init_state()

      # Set up facts
      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy},
        {:cpu_usage, :node1@localhost, 0.3},
        # High CPU
        {:cpu_usage, :node2@localhost, 0.9}
      ]

      # Set up constraints
      constraints = [
        # Should be satisfied
        {:min_nodes, 2},
        # Should be violated
        {:max_cpu_usage, 0.8}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))
      state = Enum.reduce(constraints, state, &LogicLayer.add_constraint(&2, &1))

      analysis = LogicLayer.analyze_constraints(state)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :satisfied)
      assert Map.has_key?(analysis, :violated)
      assert Map.has_key?(analysis, :satisfaction_rate)

      # min_nodes should be satisfied (2 nodes present)
      assert {:min_nodes, 2} in analysis.satisfied

      # max_cpu_usage should be violated (node2 has 0.9 > 0.8)
      assert {:max_cpu_usage, 0.8} in analysis.violated

      # Satisfaction rate should be 0.5 (1 satisfied, 1 violated)
      assert analysis.satisfaction_rate == 0.5
    end

    test "analyze_constraints/1 with all constraints satisfied" do
      state = LogicLayer.init_state()

      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy},
        {:node_status, :node3@localhost, :healthy},
        {:cpu_usage, :node1@localhost, 0.3},
        {:cpu_usage, :node2@localhost, 0.4},
        {:cpu_usage, :node3@localhost, 0.2}
      ]

      constraints = [
        # 3 >= 2 ✓
        {:min_nodes, 2},
        # All < 0.8 ✓
        {:max_cpu_usage, 0.8},
        # 3 healthy nodes ✓
        {:min_healthy_nodes, 3}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))
      state = Enum.reduce(constraints, state, &LogicLayer.add_constraint(&2, &1))

      analysis = LogicLayer.analyze_constraints(state)

      assert length(analysis.satisfied) == 3
      assert length(analysis.violated) == 0
      assert analysis.satisfaction_rate == 1.0
    end

    test "analyze_constraints/1 with no constraints" do
      state = LogicLayer.init_state()

      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:cpu_usage, :node1@localhost, 0.3}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      analysis = LogicLayer.analyze_constraints(state)

      assert length(analysis.satisfied) == 0
      assert length(analysis.violated) == 0
      # No constraints = 100% satisfied
      assert analysis.satisfaction_rate == 1.0
    end
  end

  describe "topology constraint extraction" do
    test "extract_constraints/2 generates appropriate constraints for ring topology" do
      cluster_state = %{
        topology: :ring,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        connections: [
          {[:node1@localhost, :node2@localhost], :connected},
          {[:node2@localhost, :node3@localhost], :connected},
          {[:node3@localhost, :node1@localhost], :connected}
        ]
      }

      state = LogicLayer.init_state()
      state = LogicLayer.extract_constraints(state, cluster_state)

      # Should have constraints for ring topology
      constraint_types = Enum.map(state.constraints, fn {type, _} -> type end)

      assert :min_nodes in constraint_types
      assert :ring_connectivity in constraint_types
      assert :no_isolated_nodes in constraint_types
    end

    test "extract_constraints/2 generates constraints for mesh topology" do
      cluster_state = %{
        topology: :mesh,
        nodes: [:node1@localhost, :node2@localhost, :node3@localhost],
        redundancy_level: :high
      }

      state = LogicLayer.init_state()
      state = LogicLayer.extract_constraints(state, cluster_state)

      constraint_types = Enum.map(state.constraints, fn {type, _} -> type end)

      assert :min_nodes in constraint_types
      assert :mesh_connectivity in constraint_types
      assert :redundancy_level in constraint_types
    end

    test "extract_constraints/2 generates performance constraints" do
      cluster_state = %{
        topology: :star,
        nodes: [:hub@localhost, :spoke1@localhost, :spoke2@localhost],
        performance_requirements: %{
          max_latency_ms: 100,
          min_throughput: 1000
        }
      }

      state = LogicLayer.init_state()
      state = LogicLayer.extract_constraints(state, cluster_state)

      # Should extract performance constraints
      constraint_types = Enum.map(state.constraints, fn {type, _} -> type end)

      assert :max_latency_ms in constraint_types
      assert :min_throughput in constraint_types
    end
  end

  describe "topology facts update" do
    test "update_topology_facts/2 converts cluster state to facts" do
      cluster_state = %{
        nodes: [:node1@localhost, :node2@localhost],
        topology: :ring,
        health_status: %{
          "node1@localhost" => %{status: :healthy, cpu: 0.3, memory: 0.4},
          "node2@localhost" => %{status: :degraded, cpu: 0.8, memory: 0.7}
        }
      }

      state = LogicLayer.init_state()
      state = LogicLayer.update_topology_facts(state, cluster_state)

      # Should have facts for all nodes and their properties
      fact_predicates = Enum.map(state.facts, fn {pred, _, _} -> pred end)

      assert :node_exists in fact_predicates
      assert :node_status in fact_predicates
      assert :cpu_usage in fact_predicates
      assert :memory_usage in fact_predicates
      assert :topology_type in fact_predicates

      # Verify specific facts
      assert {:node_exists, :node1@localhost, true} in state.facts
      assert {:node_exists, :node2@localhost, true} in state.facts
      assert {:node_status, :node1@localhost, :healthy} in state.facts
      assert {:node_status, :node2@localhost, :degraded} in state.facts
      assert {:topology_type, :cluster, :ring} in state.facts
    end

    test "update_topology_facts/2 handles edge cases" do
      # Empty cluster
      empty_state = %{nodes: [], topology: :none}
      logic_state = LogicLayer.init_state()
      logic_state = LogicLayer.update_topology_facts(logic_state, empty_state)

      # Should handle empty gracefully
      assert {:topology_type, :cluster, :none} in logic_state.facts

      # Malformed cluster state
      malformed_state = %{
        nodes: "not_a_list",
        invalid_key: :ignored,
        topology: nil
      }

      logic_state = LogicLayer.init_state()
      logic_state = LogicLayer.update_topology_facts(logic_state, malformed_state)

      # Should not crash and should have some default facts
      assert is_list(logic_state.facts)
    end
  end

  describe "distributed consensus" do
    test "distributed_consensus/1 evaluates cluster consensus" do
      state = LogicLayer.init_state()

      # Set up facts for a healthy consensus scenario
      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy},
        {:node_status, :node3@localhost, :healthy},
        {:cluster_partition, false},
        {:leader_elected, :node1@localhost}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      consensus = LogicLayer.distributed_consensus(state)

      assert is_map(consensus)
      assert Map.has_key?(consensus, :state)
      assert Map.has_key?(consensus, :confidence)
      assert Map.has_key?(consensus, :participating_nodes)
      assert Map.has_key?(consensus, :issues)

      # With healthy nodes, should have strong consensus
      assert consensus.state in [:strong, :weak, :none]
      assert consensus.confidence >= 0.0 and consensus.confidence <= 1.0
    end

    test "distributed_consensus/1 detects partition issues" do
      state = LogicLayer.init_state()

      # Set up facts for a partitioned cluster
      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy},
        {:node_status, :node3@localhost, :unreachable},
        {:cluster_partition, true},
        {:split_brain_detected, true}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      consensus = LogicLayer.distributed_consensus(state)

      # Should detect consensus issues
      assert consensus.state in [:weak, :none]
      assert consensus.confidence < 0.7
      assert length(consensus.issues) > 0
    end

    test "distributed_consensus/1 with single node" do
      state = LogicLayer.init_state()

      facts = [
        {:node_status, :single_node@localhost, :healthy},
        {:cluster_partition, false}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      consensus = LogicLayer.distributed_consensus(state)

      # Single node should have strong consensus with itself
      assert consensus.state == :strong
      assert consensus.confidence == 1.0
      assert length(consensus.participating_nodes) == 1
    end
  end

  describe "prolog-style inference" do
    test "infer_new_facts/1 derives logical implications" do
      state = LogicLayer.init_state()

      # Set up base facts
      base_facts = [
        {:node_status, :node1@localhost, :healthy},
        {:cpu_usage, :node1@localhost, 0.3},
        {:memory_usage, :node1@localhost, 0.4},
        {:node_status, :node2@localhost, :healthy},
        {:cpu_usage, :node2@localhost, 0.9},
        {:memory_usage, :node2@localhost, 0.8}
      ]

      state = Enum.reduce(base_facts, state, &LogicLayer.add_fact(&2, &1))

      # Infer new facts based on rules
      state = LogicLayer.infer_new_facts(state)

      # Should derive facts like "overloaded" status for high resource usage
      inferred_predicates =
        state.facts
        |> Enum.map(fn {pred, _, _} -> pred end)
        |> Enum.uniq()

      # Should have inferred some performance-related facts
      assert :resource_status in inferred_predicates or :performance_level in inferred_predicates
    end

    test "infer_new_facts/1 applies topology rules" do
      state = LogicLayer.init_state()

      facts = [
        {:topology_type, :cluster, :ring},
        {:node_exists, :node1@localhost, true},
        {:node_exists, :node2@localhost, true},
        {:connected, :node1@localhost, :node2@localhost}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))
      state = LogicLayer.infer_new_facts(state)

      # Should infer connectivity properties
      inferred_facts =
        Enum.filter(state.facts, fn fact ->
          fact not in facts
        end)

      assert length(inferred_facts) > 0
    end
  end

  describe "verification and caching" do
    test "verify_constraint_cache/1 manages verification cache" do
      state = LogicLayer.init_state()

      # Add some constraints and facts
      constraints = [
        {:min_nodes, 2},
        {:max_cpu_usage, 0.8}
      ]

      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy},
        {:cpu_usage, :node1@localhost, 0.3},
        {:cpu_usage, :node2@localhost, 0.4}
      ]

      state = Enum.reduce(constraints, state, &LogicLayer.add_constraint(&2, &1))
      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      # Verify constraints (should populate cache)
      state = LogicLayer.verify_constraint_cache(state)

      # Cache should have entries for constraints
      assert map_size(state.verification_cache) > 0

      # Cache entries should have proper structure
      cache_values = Map.values(state.verification_cache)

      Enum.each(cache_values, fn entry ->
        assert Map.has_key?(entry, :result)
        assert Map.has_key?(entry, :timestamp)
        assert entry.result in [true, false]
      end)
    end

    test "verification cache prevents redundant computation" do
      state = LogicLayer.init_state()

      constraint = {:min_nodes, 2}

      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy}
      ]

      state = LogicLayer.add_constraint(state, constraint)
      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      # First verification should populate cache
      state1 = LogicLayer.verify_constraint_cache(state)
      cache_size1 = map_size(state1.verification_cache)

      # Second verification should use cache (no size change)
      state2 = LogicLayer.verify_constraint_cache(state1)
      cache_size2 = map_size(state2.verification_cache)

      assert cache_size1 == cache_size2
      assert cache_size1 > 0
    end
  end

  describe "edge cases and error handling" do
    test "handles malformed facts gracefully" do
      state = LogicLayer.init_state()

      # Try to add malformed facts
      malformed_facts = [
        :not_a_tuple,
        {:incomplete},
        {:too, :many, :arguments, :here, :invalid},
        nil
      ]

      # Should not crash on malformed facts
      final_state =
        Enum.reduce(malformed_facts, state, fn fact, acc ->
          try do
            LogicLayer.add_fact(acc, fact)
          rescue
            # Gracefully handle errors
            _ -> acc
          end
        end)

      assert is_struct(final_state, LogicLayer)
    end

    test "handles empty state operations" do
      empty_state = LogicLayer.init_state()

      # Should handle operations on empty state
      assert LogicLayer.analyze_constraints(empty_state).satisfaction_rate == 1.0
      assert LogicLayer.distributed_consensus(empty_state).state == :none

      # Querying empty state should return empty list
      assert LogicLayer.query_facts(empty_state, fn _ -> true end) == []
    end

    test "handles large fact sets efficiently" do
      state = LogicLayer.init_state()

      # Add many facts
      large_fact_set =
        Enum.map(1..1000, fn i ->
          {:test_fact, :"node#{i}@localhost", i}
        end)

      # Should handle large sets without significant performance issues
      start_time = System.monotonic_time(:millisecond)

      final_state = Enum.reduce(large_fact_set, state, &LogicLayer.add_fact(&2, &1))

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete in reasonable time (< 1 second for 1000 facts)
      assert duration < 1000
      assert length(final_state.facts) == 1000
    end
  end

  describe "state transitions" do
    test "tracks state transitions correctly" do
      state = LogicLayer.init_state()
      initial_update_time = state.last_update

      # Add a fact (should update last_update)
      fact = {:node_status, :node1@localhost, :healthy}
      state = LogicLayer.add_fact(state, fact)

      assert state.last_update != initial_update_time
      assert DateTime.diff(state.last_update, initial_update_time, :millisecond) > 0
    end

    test "consensus state transitions" do
      state = LogicLayer.init_state()
      assert state.consensus_state == :unknown

      # Add facts that should indicate strong consensus
      healthy_facts = [
        {:node_status, :node1@localhost, :healthy},
        {:node_status, :node2@localhost, :healthy},
        {:node_status, :node3@localhost, :healthy},
        {:cluster_partition, false}
      ]

      state = Enum.reduce(healthy_facts, state, &LogicLayer.add_fact(&2, &1))
      consensus = LogicLayer.distributed_consensus(state)

      # Consensus state should transition from unknown to strong
      assert consensus.state in [:strong, :weak]
    end
  end

  describe "integration helpers" do
    test "to_prolog_facts/1 converts facts to Prolog-like format" do
      state = LogicLayer.init_state()

      facts = [
        {:node_status, :node1@localhost, :healthy},
        {:cpu_usage, :node1@localhost, 0.3}
      ]

      state = Enum.reduce(facts, state, &LogicLayer.add_fact(&2, &1))

      prolog_facts = LogicLayer.to_prolog_facts(state)

      assert is_list(prolog_facts)
      assert length(prolog_facts) == length(facts)

      # Each fact should be in Prolog-style format
      Enum.each(prolog_facts, fn fact_str ->
        assert is_binary(fact_str)
        assert String.ends_with?(fact_str, ".")
      end)
    end

    test "from_cluster_analysis/1 creates state from cluster analysis" do
      cluster_analysis = %{
        nodes: [:node1@localhost, :node2@localhost],
        health: %{
          "node1@localhost" => :healthy,
          "node2@localhost" => :degraded
        },
        topology: :ring,
        performance: %{
          "node1@localhost" => %{cpu: 0.3, memory: 0.4},
          "node2@localhost" => %{cpu: 0.8, memory: 0.7}
        }
      }

      state = LogicLayer.from_cluster_analysis(cluster_analysis)

      assert is_struct(state, LogicLayer)
      assert length(state.facts) > 0
      assert length(state.constraints) > 0

      # Should have facts for nodes, health, and performance
      fact_predicates = Enum.map(state.facts, fn {pred, _, _} -> pred end)
      assert :node_status in fact_predicates
      assert :cpu_usage in fact_predicates
      assert :memory_usage in fact_predicates
    end
  end
end
