defmodule Prismatic.Orchestrator.JobDistributorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Orchestrator.JobDistributor

  describe "select_node/4" do
    test "returns error when no nodes available" do
      assert {:error, :no_nodes} =
               JobDistributor.select_node([], %{}, :normal, nil)
    end

    test "selects single available node" do
      node_info = %{
        node: :node1@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 4.0,
          memory_available_mb: 8192,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        },
        last_heartbeat: DateTime.utc_now()
      }

      assert {:ok, :node1@localhost} =
               JobDistributor.select_node([node_info], %{}, :normal, nil)
    end

    test "selects node with affinity when available" do
      node1 = %{
        node: :node1@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 4.0,
          memory_available_mb: 8192,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        },
        last_heartbeat: DateTime.utc_now()
      }

      node2 = %{
        node: :node2@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 8.0,
          memory_available_mb: 16_384,
          network_bandwidth_mbps: 10_000,
          gpu_units: 2
        },
        last_heartbeat: DateTime.utc_now()
      }

      # Request affinity to node1
      assert {:ok, :node1@localhost} =
               JobDistributor.select_node([node1, node2], %{}, :normal, :node1@localhost)
    end

    test "ignores affinity if node doesn't meet requirements" do
      node1 = %{
        node: :node1@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 1.0,
          memory_available_mb: 1024,
          network_bandwidth_mbps: 100,
          gpu_units: 0
        },
        last_heartbeat: DateTime.utc_now()
      }

      node2 = %{
        node: :node2@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 8.0,
          memory_available_mb: 16_384,
          network_bandwidth_mbps: 10_000,
          gpu_units: 2
        },
        last_heartbeat: DateTime.utc_now()
      }

      requirements = %{cpu_cores: 4.0, memory_mb: 8192}

      # Affinity to node1 but it doesn't meet requirements
      assert {:ok, :node2@localhost} =
               JobDistributor.select_node([node1, node2], requirements, :normal, :node1@localhost)
    end

    test "returns error when no node meets resource requirements" do
      node1 = %{
        node: :node1@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 2.0,
          memory_available_mb: 2048,
          network_bandwidth_mbps: 100,
          gpu_units: 0
        },
        last_heartbeat: DateTime.utc_now()
      }

      requirements = %{cpu_cores: 8.0, memory_mb: 16_384, gpu_units: 4}

      assert {:error, :insufficient_resources} =
               JobDistributor.select_node([node1], requirements, :normal, nil)
    end

    test "selects best node based on resource availability" do
      node1 = %{
        node: :node1@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 2.0,
          memory_available_mb: 4096,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        },
        last_heartbeat: DateTime.utc_now()
      }

      node2 = %{
        node: :node2@localhost,
        state: :healthy,
        capabilities: %{
          cpu_available: 8.0,
          memory_available_mb: 16_384,
          network_bandwidth_mbps: 10_000,
          gpu_units: 2
        },
        last_heartbeat: DateTime.utc_now()
      }

      requirements = %{cpu_cores: 2.0, memory_mb: 4096}

      # node2 should be selected (more available resources)
      assert {:ok, :node2@localhost} =
               JobDistributor.select_node([node1, node2], requirements, :normal, nil)
    end
  end

  describe "calculate_score/3" do
    test "calculates perfect score for node with 2x requirements" do
      node_info = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 8.0,
          memory_available_mb: 16_384,
          network_bandwidth_mbps: 2000,
          gpu_units: 4
        }
      }

      requirements = %{
        cpu_cores: 4.0,
        memory_mb: 8192,
        network_bandwidth_mbps: 1000,
        gpu_units: 2
      }

      score = JobDistributor.calculate_score(node_info, requirements, :normal)

      # Score should be high (exact 2x gives good score)
      assert score >= 75.0
      assert score <= 100.0
    end

    test "calculates lower score for node just meeting requirements" do
      node_info = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 2.0,
          memory_available_mb: 4096,
          network_bandwidth_mbps: 100,
          gpu_units: 0
        }
      }

      requirements = %{
        cpu_cores: 2.0,
        memory_mb: 4096,
        network_bandwidth_mbps: 100,
        gpu_units: 0
      }

      score = JobDistributor.calculate_score(node_info, requirements, :normal)

      # Score should be lower (just meeting requirements)
      assert score >= 45.0
      assert score <= 60.0
    end

    test "applies priority multiplier correctly" do
      node_info = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 4.0,
          memory_available_mb: 8192,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        }
      }

      requirements = %{cpu_cores: 2.0, memory_mb: 4096}

      normal_score = JobDistributor.calculate_score(node_info, requirements, :normal)
      high_score = JobDistributor.calculate_score(node_info, requirements, :high)
      critical_score = JobDistributor.calculate_score(node_info, requirements, :critical)
      low_score = JobDistributor.calculate_score(node_info, requirements, :low)

      # Higher priority should give higher score
      assert critical_score > high_score
      assert high_score > normal_score
      assert normal_score > low_score
    end

    test "handles zero requirements correctly" do
      node_info = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 4.0,
          memory_available_mb: 8192,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        }
      }

      # Empty requirements - any node is perfect
      score = JobDistributor.calculate_score(node_info, %{}, :normal)

      # Score should be 100.0 (perfect match for zero requirements)
      assert score == 100.0
    end

    test "calculates weighted score based on component weights" do
      # Node with high CPU but low memory
      node_high_cpu = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 16.0,
          memory_available_mb: 2048,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        }
      }

      # Node with low CPU but high memory
      node_high_memory = %{
        node: :node2@localhost,
        capabilities: %{
          cpu_available: 2.0,
          memory_available_mb: 32_768,
          network_bandwidth_mbps: 1000,
          gpu_units: 0
        }
      }

      # Job requiring both CPU and memory equally
      requirements = %{cpu_cores: 4.0, memory_mb: 8192}

      score1 = JobDistributor.calculate_score(node_high_cpu, requirements, :normal)
      score2 = JobDistributor.calculate_score(node_high_memory, requirements, :normal)

      # Both should have reasonable scores, but weighted differently
      # CPU weight (40%) is higher than memory weight (30%)
      assert score1 > score2
    end
  end

  describe "filter_qualified_nodes/2" do
    test "filters nodes meeting all requirements" do
      node1 = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 8.0,
          memory_available_mb: 16_384,
          network_bandwidth_mbps: 10_000,
          gpu_units: 2
        }
      }

      node2 = %{
        node: :node2@localhost,
        capabilities: %{
          cpu_available: 2.0,
          memory_available_mb: 2048,
          network_bandwidth_mbps: 100,
          gpu_units: 0
        }
      }

      requirements = %{cpu_cores: 4.0, memory_mb: 8192, gpu_units: 1}

      assert {:ok, [qualified]} =
               JobDistributor.filter_qualified_nodes([node1, node2], requirements)

      assert qualified.node == :node1@localhost
    end

    test "returns error when no nodes qualify" do
      node1 = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 2.0,
          memory_available_mb: 2048,
          network_bandwidth_mbps: 100,
          gpu_units: 0
        }
      }

      requirements = %{cpu_cores: 8.0, memory_mb: 16_384}

      assert {:error, :insufficient_resources} =
               JobDistributor.filter_qualified_nodes([node1], requirements)
    end

    test "allows nodes with zero requirements" do
      node1 = %{
        node: :node1@localhost,
        capabilities: %{
          cpu_available: 1.0,
          memory_available_mb: 1024,
          network_bandwidth_mbps: 10,
          gpu_units: 0
        }
      }

      # Empty requirements - all nodes qualify
      assert {:ok, [qualified]} = JobDistributor.filter_qualified_nodes([node1], %{})
      assert qualified.node == :node1@localhost
    end

    test "filters by CPU requirement" do
      nodes = [
        %{node: :node1@localhost, capabilities: %{cpu_available: 1.0}},
        %{node: :node2@localhost, capabilities: %{cpu_available: 4.0}},
        %{node: :node3@localhost, capabilities: %{cpu_available: 8.0}}
      ]

      requirements = %{cpu_cores: 4.0}

      assert {:ok, qualified} = JobDistributor.filter_qualified_nodes(nodes, requirements)
      assert length(qualified) == 2
      assert Enum.any?(qualified, fn n -> n.node == :node2@localhost end)
      assert Enum.any?(qualified, fn n -> n.node == :node3@localhost end)
    end

    test "filters by memory requirement" do
      nodes = [
        %{node: :node1@localhost, capabilities: %{memory_available_mb: 2048}},
        %{node: :node2@localhost, capabilities: %{memory_available_mb: 8192}},
        %{node: :node3@localhost, capabilities: %{memory_available_mb: 16_384}}
      ]

      requirements = %{memory_mb: 8192}

      assert {:ok, qualified} = JobDistributor.filter_qualified_nodes(nodes, requirements)
      assert length(qualified) == 2
    end

    test "filters by GPU requirement" do
      nodes = [
        %{node: :node1@localhost, capabilities: %{gpu_units: 0}},
        %{node: :node2@localhost, capabilities: %{gpu_units: 1}},
        %{node: :node3@localhost, capabilities: %{gpu_units: 4}}
      ]

      requirements = %{gpu_units: 2}

      assert {:ok, qualified} = JobDistributor.filter_qualified_nodes(nodes, requirements)
      assert length(qualified) == 1
      assert List.first(qualified).node == :node3@localhost
    end
  end

  describe "select_round_robin/1" do
    test "selects nodes in round-robin order" do
      nodes = [
        %{node: :node1@localhost},
        %{node: :node2@localhost},
        %{node: :node3@localhost}
      ]

      # Select 6 times (2 full rounds)
      selections =
        Enum.map(1..6, fn _ ->
          {:ok, node} = JobDistributor.select_round_robin(nodes)
          node
        end)

      # Should see pattern: node1, node2, node3, node1, node2, node3
      assert Enum.at(selections, 0) == :node1@localhost
      assert Enum.at(selections, 1) == :node2@localhost
      assert Enum.at(selections, 2) == :node3@localhost
      assert Enum.at(selections, 3) == :node1@localhost
      assert Enum.at(selections, 4) == :node2@localhost
      assert Enum.at(selections, 5) == :node3@localhost
    end

    test "handles single node correctly" do
      nodes = [%{node: :node1@localhost}]

      {:ok, node1} = JobDistributor.select_round_robin(nodes)
      {:ok, node2} = JobDistributor.select_round_robin(nodes)
      {:ok, node3} = JobDistributor.select_round_robin(nodes)

      # Should always select the same node
      assert node1 == :node1@localhost
      assert node2 == :node1@localhost
      assert node3 == :node1@localhost
    end

    test "maintains state across multiple selections" do
      nodes = [
        %{node: :node1@localhost},
        %{node: :node2@localhost}
      ]

      # First selection
      {:ok, first} = JobDistributor.select_round_robin(nodes)

      # Second selection should be different
      {:ok, second} = JobDistributor.select_round_robin(nodes)

      assert first != second
    end
  end

  describe "concurrent selection" do
    test "handles concurrent select_node calls" do
      nodes = [
        %{
          node: :node1@localhost,
          state: :healthy,
          capabilities: %{
            cpu_available: 8.0,
            memory_available_mb: 16_384,
            network_bandwidth_mbps: 10_000,
            gpu_units: 2
          },
          last_heartbeat: DateTime.utc_now()
        },
        %{
          node: :node2@localhost,
          state: :healthy,
          capabilities: %{
            cpu_available: 8.0,
            memory_available_mb: 16_384,
            network_bandwidth_mbps: 10_000,
            gpu_units: 2
          },
          last_heartbeat: DateTime.utc_now()
        }
      ]

      requirements = %{cpu_cores: 2.0, memory_mb: 4096}

      # 10 concurrent selections
      tasks =
        1..10
        |> Enum.map(fn _ ->
          Task.async(fn ->
            JobDistributor.select_node(nodes, requirements, :normal, nil)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _node} -> true
               _ -> false
             end)
    end

    test "handles concurrent round-robin selections" do
      nodes = [
        %{node: :node1@localhost},
        %{node: :node2@localhost},
        %{node: :node3@localhost}
      ]

      # 30 concurrent selections (10 full rounds)
      tasks =
        1..30
        |> Enum.map(fn _ ->
          Task.async(fn ->
            JobDistributor.select_round_robin(nodes)
          end)
        end)

      results = Task.await_many(tasks, 5000)

      # All should succeed
      assert Enum.all?(results, fn
               {:ok, _node} -> true
               _ -> false
             end)

      # Should have relatively even distribution (allow some variance due to concurrency)
      selected_nodes = Enum.map(results, fn {:ok, node} -> node end)
      node1_count = Enum.count(selected_nodes, &(&1 == :node1@localhost))
      node2_count = Enum.count(selected_nodes, &(&1 == :node2@localhost))
      node3_count = Enum.count(selected_nodes, &(&1 == :node3@localhost))

      # Each should be selected approximately 10 times (allow variance)
      assert node1_count >= 8 and node1_count <= 12
      assert node2_count >= 8 and node2_count <= 12
      assert node3_count >= 8 and node3_count <= 12
    end
  end
end
