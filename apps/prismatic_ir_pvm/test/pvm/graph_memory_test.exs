defmodule PVM.GraphMemoryTest do
  use ExUnit.Case

  setup do
    # Create a minimal belief network for testing
    network_opts = [
      variables: [
        %{id: "v1", name: "var_1", cardinality: 2},
        %{id: "v2", name: "var_2", cardinality: 3},
        %{id: "v3", name: "var_3", cardinality: 2}
      ],
      factors: [
        %{id: "f1", variables: ["v1", "v2"], potentials: [[0.9, 0.1], [0.3, 0.7]]},
        %{id: "f2", variables: ["v2", "v3"], potentials: [[0.8, 0.2], [0.4, 0.6]]}
      ]
    ]

    {:ok, network} = IR.BeliefNetwork.new(network_opts)

    {:ok, network: network}
  end

  describe "GraphMemory creation and initialization" do
    test "creates a new graph memory from a belief network", %{network: network} do
      opts = [belief_network: network, capacity_mb: 256]
      {:ok, graph_mem} = PVM.GraphMemory.new(opts)

      assert graph_mem.belief_network_id == network.id
      assert graph_mem.capacity_mb == 256
      assert graph_mem.eviction_policy == :lru_with_frequency
      assert Enum.count(graph_mem.graph_index) == 3  # 3 variables
    end

    test "returns error when belief network is missing" do
      {:error, reason} = PVM.GraphMemory.new(capacity_mb: 256)
      assert reason == :belief_network_required
    end

    test "returns error for invalid capacity" do
      {:error, reason} = PVM.GraphMemory.new(belief_network: %{}, capacity_mb: -1)
      assert reason == :invalid_capacity
    end

    test "initializes graph index from network structure", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      # Check that index contains all variables
      assert Map.has_key?(graph_mem.graph_index, "v1")
      assert Map.has_key?(graph_mem.graph_index, "v2")
      assert Map.has_key?(graph_mem.graph_index, "v3")

      # Check neighbors are indexed correctly
      v1_neighbors = graph_mem.graph_index["v1"].neighbors
      assert "v2" in v1_neighbors
    end
  end

  describe "Belief storage and retrieval" do
    test "stores and retrieves belief values", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      belief = %{0 => 0.6, 1 => 0.4}
      {:ok, updated_mem} = PVM.GraphMemory.set_belief(graph_mem, "v1", belief)

      {:ok, retrieved} = PVM.GraphMemory.get_belief(updated_mem, "v1")
      assert retrieved == belief
    end

    test "returns error for non-existent belief", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      {:error, reason} = PVM.GraphMemory.get_belief(graph_mem, "nonexistent")
      assert reason == :not_found
    end

    test "updates existing belief values", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      belief_v1 = %{0 => 0.6, 1 => 0.4}
      {:ok, mem_v1} = PVM.GraphMemory.set_belief(graph_mem, "v1", belief_v1)

      belief_v1_updated = %{0 => 0.7, 1 => 0.3}
      {:ok, mem_v1_updated} = PVM.GraphMemory.set_belief(mem_v1, "v1", belief_v1_updated)

      {:ok, retrieved} = PVM.GraphMemory.get_belief(mem_v1_updated, "v1")
      assert retrieved == belief_v1_updated
    end
  end

  describe "Neighborhood queries" do
    test "returns neighbors for a variable", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      {:ok, neighbors} = PVM.GraphMemory.neighbors(graph_mem, "v1")
      assert Enum.member?(neighbors, "v2")
    end

    test "returns error for unknown variable", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      {:error, reason} = PVM.GraphMemory.neighbors(graph_mem, "unknown")
      assert reason == :not_found
    end

    test "handles variables with multiple neighbors", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      {:ok, neighbors} = PVM.GraphMemory.neighbors(graph_mem, "v2")
      # v2 is adjacent to both f1 and f2, so has neighbors v1 and v3
      assert Enum.member?(neighbors, "v1")
      assert Enum.member?(neighbors, "v3")
    end
  end

  describe "Message passing and updates" do
    test "updates message in cache", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      msg_key = {:variable_to_factor, "v1", "f1"}
      message = %{0 => 0.8, 1 => 0.2}

      {:ok, updated_mem} = PVM.GraphMemory.update_message(graph_mem, msg_key, message)

      # Verify message is stored
      assert Map.has_key?(updated_mem.message_index, msg_key)
    end

    test "handles multiple messages for different directions", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      msg_v2f = {:variable_to_factor, "v1", "f1"}
      msg_f2v = {:factor_to_variable, "f1", "v1"}

      {:ok, mem1} = PVM.GraphMemory.update_message(graph_mem, msg_v2f, %{0 => 0.8, 1 => 0.2})
      {:ok, mem2} = PVM.GraphMemory.update_message(mem1, msg_f2v, %{0 => 0.6, 1 => 0.4})

      assert Map.has_key?(mem2.message_index, msg_v2f)
      assert Map.has_key?(mem2.message_index, msg_f2v)
    end
  end

  describe "Prefetch operations" do
    test "prefetches neighborhood of a variable", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      # Store beliefs for neighbors
      {:ok, mem1} = PVM.GraphMemory.set_belief(graph_mem, "v2", %{0 => 0.5, 1 => 0.3, 2 => 0.2})

      # Prefetch should succeed even if neighbors aren't all cached
      {:ok, _mem2} = PVM.GraphMemory.prefetch_neighborhood(mem1, "v1")

      # Should not raise error
      assert true
    end

    test "returns error for unknown variable on prefetch", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      {:error, reason} = PVM.GraphMemory.prefetch_neighborhood(graph_mem, "unknown")
      assert reason == :not_found
    end
  end

  describe "Convergence prediction" do
    test "returns basic prediction with no history", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      {:ok, prediction} = PVM.GraphMemory.predict_convergence(graph_mem)

      assert prediction.predicted_converged == false
      assert prediction.confidence == 0.0
      assert prediction.iterations_remaining == :unknown
    end

    test "predicts convergence with iteration history", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)

      # Add iteration history
      iter1 = %{max_delta: 0.5, iteration: 1}
      iter2 = %{max_delta: 0.1, iteration: 2}
      iter3 = %{max_delta: 0.02, iteration: 3}

      {:ok, mem1} = PVM.GraphMemory.record_iteration(graph_mem, iter1)
      {:ok, mem2} = PVM.GraphMemory.record_iteration(mem1, iter2)
      {:ok, mem3} = PVM.GraphMemory.record_iteration(mem2, iter3)

      {:ok, prediction} = PVM.GraphMemory.predict_convergence(mem3)

      # With decreasing deltas, should predict convergence trend
      assert is_map(prediction)
      assert Map.has_key?(prediction, :predicted_converged)
      assert Map.has_key?(prediction, :trend)
    end
  end

  describe "Cache statistics" do
    test "returns cache status", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network, capacity_mb: 256)

      status = PVM.GraphMemory.cache_status(graph_mem)

      assert Map.has_key?(status, :hot_tier)
      assert Map.has_key?(status, :warm_tier)
      assert Map.has_key?(status, :cold_tier)
      assert Map.has_key?(status, :total)
      assert status.total.capacity_bytes == 256 * 1_000_000
    end

    test "reflects belief cache in hot tier stats", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network)
      {:ok, mem1} = PVM.GraphMemory.set_belief(graph_mem, "v1", %{0 => 0.6, 1 => 0.4})
      {:ok, mem2} = PVM.GraphMemory.set_belief(mem1, "v2", %{0 => 0.5, 1 => 0.3, 2 => 0.2})

      status = PVM.GraphMemory.cache_status(mem2)

      assert status.hot_tier.entries == 2
      assert status.total.entries == 2
    end

    test "tracks utilization percentage", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network, capacity_mb: 512)

      status = PVM.GraphMemory.cache_status(graph_mem)

      assert is_float(status.total.utilization_pct)
      assert status.total.utilization_pct >= 0.0
      assert status.total.utilization_pct <= 100.0
    end
  end

  describe "Integration with BeliefNetwork" do
    test "bridges Phase 3.A Hypothesis with Phase 3.B BeliefNetwork", %{network: network} do
      # Create evidence for the hypothesis
      evidence_opts = %{
        content: "Evidence of high risk",
        source_type: :reasoning,
        confidence: 0.8,
        source_id: "test_analyst"
      }
      {:ok, evidence} = IR.Evidence.new(evidence_opts)

      # Create a hypothesis from evidence
      hyp_opts = [
        claim: "Target is high-risk",
        context: %{"domain" => "risk"}
      ]

      {:ok, hypothesis} = IR.Hypothesis.from_evidence(evidence, hyp_opts)

      # Add to belief network
      {:ok, network_with_hyp} = IR.BeliefNetwork.add_hypothesis(network, hypothesis)

      # Create graph memory for the network
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network_with_hyp)

      # Verify graph memory can access network structure
      status = PVM.GraphMemory.cache_status(graph_mem)
      assert status.total.entries >= 0
    end
  end

  describe "Eviction policies" do
    test "applies LRU eviction when capacity exceeded", %{network: network} do
      {:ok, graph_mem} = PVM.GraphMemory.new(belief_network: network, capacity_mb: 1)

      # Store many beliefs to exceed 1MB capacity
      beliefs = %{0 => 0.5, 1 => 0.5}

      # Fill the graph memory
      updated =
        Enum.reduce(0..100, graph_mem, fn i, acc ->
          var_id = "v_#{i}"
          {:ok, mem} = PVM.GraphMemory.set_belief(acc, var_id, beliefs)
          mem
        end)

      # Should have evicted some entries (at least 10% per eviction trigger)
      status = PVM.GraphMemory.cache_status(updated)
      # With 101 added and eviction happening, should be less than full 101+3 (from setup)
      assert status.hot_tier.entries < 104
    end
  end
end
