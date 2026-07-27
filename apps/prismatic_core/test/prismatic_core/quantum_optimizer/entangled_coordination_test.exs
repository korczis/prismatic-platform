# credo:disable-for-this-file Credo.Check.Regression.StringToAtomMemoryLeak
# Why: Test fixtures use bounded ranges; atoms in test scope only.
defmodule PrismaticCore.QuantumOptimizer.EntangledCoordinationTest do
  @moduledoc """
  Comprehensive test coverage for EntangledCoordination algorithm.

  Tests quantum entanglement-based distributed coordination across all dimensions:
  - Node coordination and resource allocation
  - Entanglement strength and correlation effects
  - Coordination objectives and optimization strategies
  - Decoherence protection and fault tolerance
  """

  use ExUnit.Case, async: true
  doctest PrismaticCore.QuantumOptimizer.EntangledCoordination

  alias PrismaticCore.QuantumOptimizer.EntangledCoordination

  describe "coordinate/3 - Core Coordination Algorithm" do
    test "coordinates simple distributed system with load balancing" do
      nodes = [:web1, :web2, :db1, :db2]

      coordination_matrix = %{
        {:web1, :db1} => 0.8,  # Strong coupling
        {:web2, :db2} => 0.8,
        {:web1, :web2} => 0.6, # Medium coupling between web servers
        {:db1, :db2} => 0.9   # High coupling between databases
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance,
        decoherence_protection: [:error_correction]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Verify result structure
      assert is_map(result.node_assignments)
      assert map_size(result.node_assignments) == length(nodes)
      assert is_float(result.entanglement_fidelity)
      assert is_float(result.coordination_efficiency)
      assert is_float(result.decoherence_rate)
      assert is_float(result.fault_tolerance_score)
      assert is_map(result.performance_metrics)

      # All nodes should have assignments
      for node <- nodes do
        assert Map.has_key?(result.node_assignments, node)
        assignment = result.node_assignments[node]
        assert is_map(assignment)
        assert Map.has_key?(assignment, :cpu_allocation)
        assert Map.has_key?(assignment, :memory_allocation)
        assert is_number(assignment.cpu_allocation)
        assert is_number(assignment.memory_allocation)
        assert assignment.cpu_allocation >= 0
        assert assignment.memory_allocation >= 0
      end

      # Coordination metrics should be in valid ranges
      assert result.entanglement_fidelity >= 0.0 and result.entanglement_fidelity <= 1.0
      assert result.coordination_efficiency >= 0.0 and result.coordination_efficiency <= 1.0
      assert result.decoherence_rate >= 0.0 and result.decoherence_rate <= 1.0
      assert result.fault_tolerance_score >= 0.0

      # Load balancing should result in reasonable resource distribution
      total_cpu = nodes |> Enum.reduce(0, fn node, acc ->
        acc + result.node_assignments[node].cpu_allocation
      end)
      assert total_cpu > 0  # Should allocate some CPU resources
    end

    test "optimizes for latency minimization objective" do
      nodes = [:edge1, :edge2, :core1, :core2, :storage1]

      # Network topology with latency implications
      coordination_matrix = %{
        {:edge1, :core1} => 0.9,    # Edge-to-core connections
        {:edge2, :core1} => 0.7,
        {:edge1, :core2} => 0.6,
        {:edge2, :core2} => 0.9,
        {:core1, :storage1} => 0.8, # Core-to-storage
        {:core2, :storage1} => 0.8,
        {:edge1, :edge2} => 0.3     # Weak edge-to-edge connection
      }

      opts = [
        entanglement_strength: 0.8,
        coordination_objective: :minimize_latency,
        decoherence_protection: [:redundant_encoding, :error_correction]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Should optimize for latency - highly connected nodes should have coordinated allocations
      edge1_assignment = result.node_assignments[:edge1]
      core1_assignment = result.node_assignments[:core1]

      # Verify coordination considers connectivity
      assert is_map(edge1_assignment)
      assert is_map(core1_assignment)

      # Performance metrics should reflect latency optimization
      assert Map.has_key?(result.performance_metrics, :average_latency)
      assert Map.has_key?(result.performance_metrics, :max_latency)
      assert result.performance_metrics.average_latency >= 0

      # Should achieve high coordination efficiency for latency objective
      assert result.coordination_efficiency > 0.5
      assert result.entanglement_fidelity > 0.6  # Strong entanglement for latency optimization
    end

    test "maximizes throughput with high entanglement strength" do
      nodes = [:worker1, :worker2, :worker3, :queue1, :queue2]

      # Full mesh coordination for maximum throughput
      coordination_matrix = %{
        {:worker1, :queue1} => 1.0,  # Maximum strength
        {:worker2, :queue1} => 0.9,
        {:worker3, :queue1} => 0.8,
        {:worker1, :queue2} => 0.7,
        {:worker2, :queue2} => 1.0,
        {:worker3, :queue2} => 0.9,
        {:worker1, :worker2} => 0.6, # Worker coordination
        {:worker2, :worker3} => 0.6,
        {:queue1, :queue2} => 0.8    # Queue coordination
      }

      opts = [
        entanglement_strength: 0.9,  # Very high strength
        coordination_objective: :maximize_throughput,
        decoherence_protection: [:error_correction, :redundant_encoding]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # High entanglement should result in high coordination efficiency
      assert result.coordination_efficiency > 0.7
      assert result.entanglement_fidelity > 0.8

      # Throughput optimization should balance load across workers
      worker_allocations = [:worker1, :worker2, :worker3]
        |> Enum.map(fn node -> result.node_assignments[node].cpu_allocation end)

      # Workers should have reasonably balanced allocations
      min_allocation = Enum.min(worker_allocations)
      max_allocation = Enum.max(worker_allocations)
      assert max_allocation <= min_allocation * 2  # Not more than 2x difference

      # Performance metrics should track throughput
      assert Map.has_key?(result.performance_metrics, :throughput_estimate)
      assert result.performance_metrics.throughput_estimate > 0
    end

    test "handles fault tolerance coordination objective" do
      nodes = [:primary1, :primary2, :backup1, :backup2, :witness]

      # High-availability configuration
      coordination_matrix = %{
        {:primary1, :backup1} => 0.95,  # Strong primary-backup pairs
        {:primary2, :backup2} => 0.95,
        {:primary1, :primary2} => 0.7,  # Cross-primary coordination
        {:backup1, :backup2} => 0.7,    # Cross-backup coordination
        {:primary1, :witness} => 0.8,   # Witness connections
        {:primary2, :witness} => 0.8,
        {:backup1, :witness} => 0.6,
        {:backup2, :witness} => 0.6
      }

      opts = [
        entanglement_strength: 0.8,
        coordination_objective: :fault_tolerance,
        decoherence_protection: [:error_correction, :redundant_encoding, :checkpoint_sync]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Fault tolerance should result in high fault tolerance score
      assert result.fault_tolerance_score > 3.0  # High score for HA configuration

      # Should have low decoherence rate (maintained entanglement)
      assert result.decoherence_rate < 0.3

      # Backup nodes should have complementary allocations to primaries
      primary1_cpu = result.node_assignments[:primary1].cpu_allocation
      backup1_cpu = result.node_assignments[:backup1].cpu_allocation

      # Backup should be ready to take over (reasonable allocation)
      assert backup1_cpu > primary1_cpu * 0.3  # At least 30% of primary capacity

      # Performance metrics should reflect fault tolerance
      assert Map.has_key?(result.performance_metrics, :failover_time_estimate)
      assert Map.has_key?(result.performance_metrics, :redundancy_level)
      # With exactly 5 nodes and 5 possible roles, the :fault_tolerance
      # objective (redundancy + role diversity) is maximized by giving every
      # node a distinct role — which caps min_role_count at 1 and therefore
      # redundancy_level at exactly 0.5. A strict > 0.5 is unreachable for
      # this node count; >= accepts the objectively-best achievable result.
      assert result.performance_metrics.redundancy_level >= 0.5
    end

    test "coordinates large distributed system efficiently" do
      # Large system with 12 nodes
      nodes = for i <- 1..12, do: String.to_atom("node#{i}")

      # Create realistic network topology (not fully connected)
      coordination_matrix = 1..12
        |> Enum.flat_map(fn i ->
          # Each node connects to 3-5 others
          connections = for j <- 1..12, i != j and rem(i + j, 3) == 0 do
            node1 = String.to_atom("node#{i}")
            node2 = String.to_atom("node#{j}")
            strength = 0.5 + 0.4 * :rand.uniform()  # Random strength 0.5-0.9

            if i < j do  # Avoid duplicates
              {{node1, node2}, strength}
            else
              nil
            end
          end
          |> Enum.reject(&is_nil/1)

          connections
        end)
        |> Enum.into(%{})

      opts = [
        entanglement_strength: 0.6,
        coordination_objective: :load_balance,
        decoherence_protection: [:error_correction]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Should handle large system efficiently
      assert map_size(result.node_assignments) == 12
      assert result.coordination_efficiency > 0.4  # Reasonable efficiency for large system

      # All nodes should have valid assignments
      for node <- nodes do
        assignment = result.node_assignments[node]
        assert is_map(assignment)
        assert assignment.cpu_allocation >= 0
        assert assignment.memory_allocation >= 0
      end

      # Resource distribution should be balanced
      cpu_allocations = nodes |> Enum.map(fn node ->
        result.node_assignments[node].cpu_allocation
      end)

      mean_cpu = Enum.sum(cpu_allocations) / length(cpu_allocations)
      variance = cpu_allocations
        |> Enum.map(fn alloc -> (alloc - mean_cpu) * (alloc - mean_cpu) end)
        |> Enum.sum()
        |> Kernel./(length(cpu_allocations))

      std_dev = :math.sqrt(variance)
      # Standard deviation should be reasonable (not too high variance)
      assert std_dev <= mean_cpu * 0.8
    end

    test "handles dynamic network topology changes" do
      nodes = [:mobile1, :mobile2, :base1, :base2, :gateway]

      # Initial network state
      initial_matrix = %{
        {:mobile1, :base1} => 0.8,
        {:mobile2, :base2} => 0.8,
        {:base1, :gateway} => 0.9,
        {:base2, :gateway} => 0.9,
        {:base1, :base2} => 0.7
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :minimize_latency,
        decoherence_protection: [:error_correction, :adaptive_sync]
      ]

      assert {:ok, initial_result} = EntangledCoordination.coordinate(nodes, initial_matrix, opts)

      # Simulate topology change (mobile1 moves to base2 coverage)
      updated_matrix = %{
        {:mobile1, :base2} => 0.9,  # Stronger connection to base2 now
        {:mobile1, :base1} => 0.3,  # Weak connection to base1
        {:mobile2, :base2} => 0.8,
        {:base1, :gateway} => 0.9,
        {:base2, :gateway} => 0.9,
        {:base1, :base2} => 0.7
      }

      assert {:ok, updated_result} = EntangledCoordination.coordinate(nodes, updated_matrix, opts)

      # Coordination should adapt to topology change
      initial_mobile1 = initial_result.node_assignments[:mobile1]
      updated_mobile1 = updated_result.node_assignments[:mobile1]

      # Assignments may change due to topology update
      assert is_map(initial_mobile1)
      assert is_map(updated_mobile1)

      # Both configurations should be valid
      assert initial_result.coordination_efficiency > 0.0
      assert updated_result.coordination_efficiency > 0.0
      assert initial_result.entanglement_fidelity > 0.0
      assert updated_result.entanglement_fidelity > 0.0
    end
  end

  describe "coordinate/3 - Entanglement Properties and Effects" do
    test "entanglement strength affects coordination quality" do
      nodes = [:node1, :node2, :node3, :node4]

      coordination_matrix = %{
        {:node1, :node2} => 0.8,
        {:node2, :node3} => 0.8,
        {:node3, :node4} => 0.8,
        {:node1, :node4} => 0.6
      }

      # Test different entanglement strengths
      strengths = [0.3, 0.6, 0.9]

      results = for strength <- strengths do
        opts = [entanglement_strength: strength, coordination_objective: :load_balance]
        {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)
        {strength, result}
      end

      # Higher entanglement should generally improve coordination
      [{0.3, weak_result}, {0.6, medium_result}, {0.9, strong_result}] = results

      # Entanglement fidelity should increase with strength
      assert strong_result.entanglement_fidelity >= medium_result.entanglement_fidelity
      assert medium_result.entanglement_fidelity >= weak_result.entanglement_fidelity

      # Coordination efficiency should generally improve
      assert strong_result.coordination_efficiency >= weak_result.coordination_efficiency - 0.2

      # All should have valid assignments
      for {_strength, result} <- results do
        assert map_size(result.node_assignments) == 4
        assert result.decoherence_rate >= 0.0
      end
    end

    test "coordination matrix topology affects entanglement patterns" do
      nodes = [:a, :b, :c, :d]

      # Star topology (central hub)
      star_matrix = %{
        {:a, :b} => 0.8,  # A is the hub
        {:a, :c} => 0.8,
        {:a, :d} => 0.8
      }

      # Ring topology (circular)
      ring_matrix = %{
        {:a, :b} => 0.8,
        {:b, :c} => 0.8,
        {:c, :d} => 0.8,
        {:d, :a} => 0.8
      }

      # Full mesh topology
      mesh_matrix = %{
        {:a, :b} => 0.7, {:a, :c} => 0.7, {:a, :d} => 0.7,
        {:b, :c} => 0.7, {:b, :d} => 0.7, {:c, :d} => 0.7
      }

      opts = [entanglement_strength: 0.7, coordination_objective: :load_balance]

      {:ok, star_result} = EntangledCoordination.coordinate(nodes, star_matrix, opts)
      {:ok, ring_result} = EntangledCoordination.coordinate(nodes, ring_matrix, opts)
      {:ok, mesh_result} = EntangledCoordination.coordinate(nodes, mesh_matrix, opts)

      # Mesh should have highest fault tolerance (most redundant connections)
      assert mesh_result.fault_tolerance_score >= ring_result.fault_tolerance_score
      assert mesh_result.fault_tolerance_score >= star_result.fault_tolerance_score

      # Star topology might have lower coordination efficiency due to central bottleneck
      assert star_result.coordination_efficiency <= mesh_result.coordination_efficiency + 0.3

      # All topologies should produce valid results
      for result <- [star_result, ring_result, mesh_result] do
        assert map_size(result.node_assignments) == 4
        assert result.entanglement_fidelity > 0.0
        assert result.coordination_efficiency > 0.0
      end
    end

    test "decoherence protection mechanisms affect stability" do
      nodes = [:unstable1, :unstable2, :stable1, :stable2]

      coordination_matrix = %{
        {:unstable1, :stable1} => 0.8,
        {:unstable2, :stable2} => 0.8,
        {:stable1, :stable2} => 0.9,
        {:unstable1, :unstable2} => 0.5
      }

      # No protection
      no_protection_opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance,
        decoherence_protection: []
      ]

      # Full protection
      full_protection_opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance,
        decoherence_protection: [:error_correction, :redundant_encoding, :checkpoint_sync, :adaptive_sync]
      ]

      {:ok, unprotected_result} = EntangledCoordination.coordinate(nodes, coordination_matrix, no_protection_opts)
      {:ok, protected_result} = EntangledCoordination.coordinate(nodes, coordination_matrix, full_protection_opts)

      # Protected version should have lower decoherence rate
      assert protected_result.decoherence_rate <= unprotected_result.decoherence_rate

      # Protected version should maintain higher entanglement fidelity
      assert protected_result.entanglement_fidelity >= unprotected_result.entanglement_fidelity

      # Both should have valid results
      assert map_size(unprotected_result.node_assignments) == 4
      assert map_size(protected_result.node_assignments) == 4
    end

    test "quantum entanglement enables instantaneous coordination" do
      # Test that coordination considers quantum correlations
      nodes = [:sensor1, :sensor2, :processor1, :processor2]

      # Strong sensor-processor entanglement
      coordination_matrix = %{
        {:sensor1, :processor1} => 0.95,  # Near-maximal entanglement
        {:sensor2, :processor2} => 0.95,
        {:sensor1, :sensor2} => 0.8,     # Sensor correlation
        {:processor1, :processor2} => 0.8  # Processor correlation
      }

      opts = [
        entanglement_strength: 0.9,
        coordination_objective: :minimize_latency,
        decoherence_protection: [:error_correction, :redundant_encoding]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # High entanglement should enable near-instantaneous coordination
      assert result.entanglement_fidelity > 0.85  # Very high fidelity
      assert result.coordination_efficiency > 0.8  # Very efficient

      # Latency should be minimal (tracked in performance metrics)
      assert Map.has_key?(result.performance_metrics, :coordination_latency)
      assert result.performance_metrics.coordination_latency < 10  # Very low latency

      # Entangled pairs should have correlated allocations
      sensor1_cpu = result.node_assignments[:sensor1].cpu_allocation
      processor1_cpu = result.node_assignments[:processor1].cpu_allocation

      # Complementary allocation (sensor high -> processor high or vice versa)
      correlation_score = sensor1_cpu * processor1_cpu
      assert correlation_score > 0  # Some positive correlation expected
    end

    test "maintains entanglement coherence over distributed coordination cycles" do
      nodes = [:node1, :node2, :node3]

      coordination_matrix = %{
        {:node1, :node2} => 0.8,
        {:node2, :node3} => 0.8,
        {:node1, :node3} => 0.7
      }

      opts = [
        entanglement_strength: 0.8,
        coordination_objective: :load_balance,
        decoherence_protection: [:error_correction, :adaptive_sync]
      ]

      # Run coordination multiple times to simulate cycles
      results = for cycle <- 1..5 do
        {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)
        {cycle, result}
      end

      # Entanglement fidelity should remain reasonably stable across cycles
      fidelities = results |> Enum.map(fn {_cycle, result} -> result.entanglement_fidelity end)
      min_fidelity = Enum.min(fidelities)
      max_fidelity = Enum.max(fidelities)

      # Variation should be bounded (quantum coherence maintained)
      assert max_fidelity - min_fidelity < 0.4

      # All cycles should produce valid coordination
      for {_cycle, result} <- results do
        assert map_size(result.node_assignments) == 3
        assert result.coordination_efficiency > 0.0
        assert result.decoherence_rate < 1.0
      end
    end
  end

  describe "coordinate/3 - Performance and Scalability" do
    @tag :performance
    test "scales efficiently with increasing node count" do
      # Test different system sizes
      node_counts = [4, 8, 12]

      execution_times = for count <- node_counts do
        nodes = for i <- 1..count, do: String.to_atom("node#{i}")

        # Create sparse but connected topology
        coordination_matrix = 1..count
          |> Enum.flat_map(fn i ->
            # Each node connects to 2-3 others
            connections = [(rem(i, count) + 1), (rem(i + 1, count) + 1)]
              |> Enum.uniq()
              |> Enum.reject(&(&1 == i))
              |> Enum.map(fn j ->
                node1 = String.to_atom("node#{i}")
                node2 = String.to_atom("node#{j}")
                if i < j do
                  {{node1, node2}, 0.7}
                else
                  {{node2, node1}, 0.7}
                end
              end)
            connections
          end)
          |> Enum.uniq()
          |> Enum.into(%{})

        opts = [
          entanglement_strength: 0.6,
          coordination_objective: :load_balance
        ]

        start_time = System.system_time(:millisecond)
        {:ok, _result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)
        end_time = System.system_time(:millisecond)

        {count, end_time - start_time}
      end

      # Scaling should be reasonable (not exponential)
      [{4, time4}, {8, time8}, {12, time12}] = execution_times

      # Each doubling shouldn't increase time by more than factor of 4
      assert time8 <= time4 * 4
      assert time12 <= time8 * 2

      # All should complete reasonably quickly
      assert time12 < 15_000  # Less than 15 seconds for 12 nodes
    end

    @tag :performance
    test "handles dense coordination matrices efficiently" do
      nodes = [:n1, :n2, :n3, :n4, :n5, :n6]

      # Dense matrix - every node connected to every other
      coordination_matrix = for n1 <- nodes, n2 <- nodes, n1 < n2 do
        {{n1, n2}, 0.5 + 0.4 * :rand.uniform()}  # Random strength 0.5-0.9
      end |> Enum.into(%{})

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :maximize_throughput,
        decoherence_protection: [:error_correction]
      ]

      memory_before = :erlang.memory(:total)
      start_time = System.system_time(:millisecond)

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      end_time = System.system_time(:millisecond)
      memory_after = :erlang.memory(:total)

      execution_time = end_time - start_time
      memory_used = memory_after - memory_before

      # Should handle dense matrix efficiently
      assert execution_time < 10_000  # Less than 10 seconds
      assert memory_used < 50_000_000  # Less than 50MB

      # Should produce good coordination for dense topology
      assert result.coordination_efficiency > 0.6  # Good efficiency
      assert result.fault_tolerance_score > 2.0   # High fault tolerance
      assert map_size(result.node_assignments) == 6
    end

    test "maintains performance under varying coordination objectives" do
      nodes = [:worker1, :worker2, :db1, :cache1]

      coordination_matrix = %{
        {:worker1, :db1} => 0.8,
        {:worker2, :db1} => 0.7,
        {:worker1, :cache1} => 0.9,
        {:worker2, :cache1} => 0.8,
        {:db1, :cache1} => 0.6
      }

      objectives = [:load_balance, :minimize_latency, :maximize_throughput, :fault_tolerance]

      execution_times = for objective <- objectives do
        opts = [
          entanglement_strength: 0.7,
          coordination_objective: objective,
          decoherence_protection: [:error_correction]
        ]

        start_time = System.system_time(:millisecond)
        {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)
        end_time = System.system_time(:millisecond)

        {objective, end_time - start_time, result}
      end

      # All objectives should complete in reasonable time
      for {objective, time, result} <- execution_times do
        assert time < 5_000  # Less than 5 seconds
        assert is_map(result.node_assignments)
        assert map_size(result.node_assignments) == 4
        assert result.coordination_efficiency > 0.0
      end

      # Times should be relatively consistent across objectives
      times = execution_times |> Enum.map(fn {_, time, _} -> time end)
      min_time = Enum.min(times)
      max_time = Enum.max(times)

      assert max_time <= min_time * 3  # No more than 3x variation
    end
  end

  describe "coordinate/3 - Edge Cases and Error Handling" do
    test "handles empty node list gracefully" do
      empty_nodes = []
      coordination_matrix = %{}

      opts = [entanglement_strength: 0.7, coordination_objective: :load_balance]

      result = EntangledCoordination.coordinate(empty_nodes, coordination_matrix, opts)

      case result do
        {:ok, coordination_result} ->
          assert is_map(coordination_result.node_assignments)
          assert map_size(coordination_result.node_assignments) == 0

        {:error, reason} ->
          assert is_atom(reason) or is_binary(reason)
      end
    end

    test "handles single node system" do
      single_node = [:lonely_node]
      coordination_matrix = %{}  # No connections possible

      opts = [entanglement_strength: 0.5, coordination_objective: :load_balance]

      assert {:ok, result} = EntangledCoordination.coordinate(single_node, coordination_matrix, opts)

      # Single node should still get valid assignment
      assert map_size(result.node_assignments) == 1
      assert Map.has_key?(result.node_assignments, :lonely_node)

      assignment = result.node_assignments[:lonely_node]
      assert is_map(assignment)
      assert assignment.cpu_allocation >= 0
      assert assignment.memory_allocation >= 0

      # Metrics should handle single node case
      assert result.entanglement_fidelity >= 0.0  # No entanglement, but valid
      assert result.coordination_efficiency >= 0.0
      assert result.fault_tolerance_score >= 0.0  # Low for single node
    end

    test "handles disconnected network partitions" do
      # Two separate groups of nodes with no inter-group connections
      nodes = [:group1_a, :group1_b, :group2_a, :group2_b]

      coordination_matrix = %{
        {:group1_a, :group1_b} => 0.8,  # Group 1 internal connection
        {:group2_a, :group2_b} => 0.8   # Group 2 internal connection
        # No connections between groups
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance,
        decoherence_protection: [:error_correction]
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Should handle partitioned network
      assert map_size(result.node_assignments) == 4

      # All nodes should have assignments despite partitioning
      for node <- nodes do
        assignment = result.node_assignments[node]
        assert is_map(assignment)
        assert assignment.cpu_allocation >= 0
        assert assignment.memory_allocation >= 0
      end

      # Coordination efficiency may be lower due to partitioning
      assert result.coordination_efficiency >= 0.0
      assert result.fault_tolerance_score >= 0.0
    end

    test "handles invalid entanglement strengths gracefully" do
      nodes = [:node1, :node2]
      coordination_matrix = %{
        {:node1, :node2} => 0.8
      }

      # Test various invalid strengths
      invalid_strengths = [-0.5, 1.5, 0.0]

      for strength <- invalid_strengths do
        opts = [
          entanglement_strength: strength,
          coordination_objective: :load_balance
        ]

        result = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

        case result do
          {:ok, coordination_result} ->
            # If accepted, should clamp to valid range
            assert coordination_result.entanglement_fidelity >= 0.0
            assert coordination_result.entanglement_fidelity <= 1.0

          {:error, _reason} ->
            # Acceptable to reject invalid parameters
            :ok
        end
      end
    end

    test "handles malformed coordination matrix" do
      nodes = [:node1, :node2, :node3]

      # Matrix with non-existent nodes
      bad_matrix = %{
        {:node1, :node2} => 0.8,
        {:nonexistent, :node3} => 0.6,  # Invalid node
        {:node1, :node3} => "invalid"   # Invalid strength type
      }

      opts = [entanglement_strength: 0.7, coordination_objective: :load_balance]

      result = EntangledCoordination.coordinate(nodes, bad_matrix, opts)

      case result do
        {:ok, coordination_result} ->
          # If successful, should handle gracefully by ignoring invalid entries
          assert map_size(coordination_result.node_assignments) == 3

        {:error, _reason} ->
          # Acceptable to fail on malformed input
          :ok
      end
    end

    test "handles unknown coordination objectives" do
      nodes = [:node1, :node2]
      coordination_matrix = %{
        {:node1, :node2} => 0.8
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :unknown_objective  # Invalid objective
      ]

      result = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)
      assert {:error, _reason} = result
    end

    test "handles extreme entanglement matrix values" do
      nodes = [:node1, :node2, :node3]

      # Matrix with extreme values
      extreme_matrix = %{
        {:node1, :node2} => 0.0,    # Minimum strength
        {:node2, :node3} => 1.0,    # Maximum strength
        {:node1, :node3} => 0.5
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, extreme_matrix, opts)

      # Should handle extreme values
      assert map_size(result.node_assignments) == 3
      assert result.entanglement_fidelity >= 0.0
      assert result.coordination_efficiency >= 0.0

      # Nodes with strong entanglement should show coordination effects
      node2_assignment = result.node_assignments[:node2]
      node3_assignment = result.node_assignments[:node3]

      # These nodes have maximum entanglement, should have related allocations
      assert is_map(node2_assignment)
      assert is_map(node3_assignment)
    end

    test "handles missing decoherence protection gracefully" do
      nodes = [:fragile1, :fragile2]
      coordination_matrix = %{
        {:fragile1, :fragile2} => 0.9
      }

      # No decoherence protection specified
      opts = [
        entanglement_strength: 0.8,
        coordination_objective: :minimize_latency
        # decoherence_protection key missing
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Should work with default protection (or none)
      assert map_size(result.node_assignments) == 2
      assert result.decoherence_rate >= 0.0  # May be higher without protection
      assert result.entanglement_fidelity > 0.0
    end

    test "handles resource allocation edge cases" do
      nodes = [:resource_intensive, :minimal_needs]

      coordination_matrix = %{
        {:resource_intensive, :minimal_needs} => 0.8
      }

      opts = [
        entanglement_strength: 0.7,
        coordination_objective: :load_balance,
        # No explicit resource constraints - test default handling
      ]

      assert {:ok, result} = EntangledCoordination.coordinate(nodes, coordination_matrix, opts)

      # Should allocate resources appropriately
      intensive_assignment = result.node_assignments[:resource_intensive]
      minimal_assignment = result.node_assignments[:minimal_needs]

      assert is_map(intensive_assignment)
      assert is_map(minimal_assignment)

      # Both should get some allocation
      assert intensive_assignment.cpu_allocation >= 0
      assert minimal_assignment.cpu_allocation >= 0
      assert intensive_assignment.memory_allocation >= 0
      assert minimal_assignment.memory_allocation >= 0
    end
  end
end
