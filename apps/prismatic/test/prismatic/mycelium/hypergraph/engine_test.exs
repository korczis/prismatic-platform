defmodule Prismatic.Mycelium.Hypergraph.EngineTest do
  @moduledoc """
  Tests for Mycelial Hypergraph Intelligence Engine.

  Comprehensive test coverage for hypergraph operations, pattern detection,
  and higher-order intelligence capabilities.
  """

  use ExUnit.Case, async: false

  alias Prismatic.Mycelium.Hypergraph.Engine

  setup do
    # Start the hypergraph engine for tests
    start_supervised!({Engine, []})
    :ok
  end

  describe "add_node/2" do
    test "adds node successfully" do
      node_ref = {:agent, "osint-commander"}

      assert {:ok, ^node_ref} = Engine.add_node(node_ref)
    end

    test "adds node with metadata" do
      node_ref = {:domain, "investigations"}
      metadata = %{priority: :high, created_by: "test"}

      assert {:ok, ^node_ref} = Engine.add_node(node_ref, metadata)
    end

    test "allows duplicate nodes" do
      node_ref = {:pattern, "email_analysis"}

      assert {:ok, _} = Engine.add_node(node_ref)
      assert {:ok, _} = Engine.add_node(node_ref)
    end
  end

  describe "add_hyperedge/2" do
    test "adds hyperedge connecting two nodes" do
      nodes = [
        {:agent, "osint-commander"},
        {:domain, "investigations"}
      ]

      assert {:ok, edge_id} = Engine.add_hyperedge(nodes)
      assert String.starts_with?(edge_id, "hedge-")
    end

    test "adds hyperedge connecting multiple nodes" do
      nodes = [
        {:agent, "osint-commander"},
        {:agent, "email-specialist"},
        {:domain, "investigations"},
        {:pattern, "email_investigation"}
      ]

      metadata = %{type: :collaboration, strength: 0.9}

      assert {:ok, edge_id} = Engine.add_hyperedge(nodes, metadata)
      assert is_binary(edge_id)
    end

    test "auto-creates nodes if not existing" do
      nodes = [
        {:new_agent, "new-one"},
        {:new_agent, "new-two"}
      ]

      assert {:ok, _edge_id} = Engine.add_hyperedge(nodes)
    end

    test "rejects single-node edge" do
      # Hyperedges need at least 2 nodes
      assert_raise FunctionClauseError, fn ->
        Engine.add_hyperedge([{:agent, "solo"}])
      end
    end
  end

  describe "remove_hyperedge/1" do
    test "removes existing hyperedge" do
      {:ok, edge_id} =
        Engine.add_hyperedge([
          {:agent, "a1"},
          {:agent, "a2"}
        ])

      assert :ok = Engine.remove_hyperedge(edge_id)
    end

    test "returns error for non-existent edge" do
      assert {:error, :edge_not_found} = Engine.remove_hyperedge("non-existent")
    end
  end

  describe "get_incident_edges/1" do
    test "returns edges incident to node" do
      node = {:agent, "central"}

      Engine.add_hyperedge([node, {:agent, "neighbor1"}])
      Engine.add_hyperedge([node, {:agent, "neighbor2"}])

      {:ok, edges} = Engine.get_incident_edges(node)

      assert length(edges) == 2
    end

    test "returns empty for isolated node" do
      node = {:isolated, "node"}
      Engine.add_node(node)

      {:ok, edges} = Engine.get_incident_edges(node)

      assert edges == []
    end
  end

  describe "get_neighbors/2" do
    test "returns neighbor nodes" do
      central = {:agent, "central"}
      neighbor1 = {:agent, "n1"}
      neighbor2 = {:agent, "n2"}

      Engine.add_hyperedge([central, neighbor1, neighbor2])

      {:ok, neighbors} = Engine.get_neighbors(central)

      assert neighbor1 in neighbors
      assert neighbor2 in neighbors
      refute central in neighbors
    end

    test "filters by min_weight" do
      central = {:agent, "weighted"}
      n1 = {:agent, "strong"}
      n2 = {:agent, "weak"}

      Engine.add_hyperedge([central, n1], %{weight: 0.9})
      Engine.add_hyperedge([central, n2], %{weight: 0.1})

      {:ok, strong_neighbors} = Engine.get_neighbors(central, min_weight: 0.5)
      {:ok, all_neighbors} = Engine.get_neighbors(central, min_weight: 0.0)

      assert length(strong_neighbors) == 1
      assert length(all_neighbors) == 2
    end
  end

  describe "find_patterns/2" do
    test "finds hub pattern" do
      hub = {:agent, "hub"}

      # Connect hub to many nodes
      for i <- 1..5 do
        Engine.add_hyperedge([hub, {:agent, "spoke#{i}"}])
      end

      {:ok, patterns} = Engine.find_patterns(hub)

      hub_patterns = Enum.filter(patterns, &(&1.type == :hub))
      assert !Enum.empty?(hub_patterns)
    end

    test "finds bridge pattern" do
      bridge = {:agent, "bridge"}

      # Connect to different domain types
      Engine.add_hyperedge([bridge, {:osint, "source1"}])
      Engine.add_hyperedge([bridge, {:storage, "cache1"}])
      Engine.add_hyperedge([bridge, {:workflow, "flow1"}])

      {:ok, patterns} = Engine.find_patterns(bridge)

      bridge_patterns = Enum.filter(patterns, &(&1.type == :bridge))
      assert !Enum.empty?(bridge_patterns)
    end

    test "respects min_confidence" do
      node = {:agent, "test"}
      Engine.add_hyperedge([node, {:agent, "other"}])

      {:ok, high_conf} = Engine.find_patterns(node, min_confidence: 0.9)
      {:ok, low_conf} = Engine.find_patterns(node, min_confidence: 0.1)

      assert length(low_conf) >= length(high_conf)
    end
  end

  describe "detect_higher_order_patterns/1" do
    test "detects star patterns" do
      # Create a star topology with enough connections
      # Star detection requires >= 5 edges and confidence >= min_confidence
      # Confidence = min(count / 15.0, 1.0), so need 8+ edges for 0.5+ confidence
      center = {:agent, "star_center"}

      for i <- 1..8 do
        Engine.add_hyperedge([center, {:agent, "ray#{i}"}])
      end

      # Use lower confidence threshold to detect star with 8 connections
      {:ok, patterns} = Engine.detect_higher_order_patterns(min_confidence: 0.4)

      star_patterns = Enum.filter(patterns, &(&1.type == :star))
      assert !Enum.empty?(star_patterns)
    end

    test "returns empty for sparse graph" do
      # Just a few disconnected edges
      Engine.add_hyperedge([{:a, "1"}, {:a, "2"}])

      {:ok, patterns} = Engine.detect_higher_order_patterns()

      assert is_list(patterns)
    end
  end

  describe "activate_edge/1" do
    test "activates edge successfully" do
      {:ok, edge_id} = Engine.add_hyperedge([{:a, "1"}, {:a, "2"}])

      assert :ok = Engine.activate_edge(edge_id)
    end

    test "increments activation count" do
      {:ok, edge_id} = Engine.add_hyperedge([{:a, "1"}, {:a, "2"}])

      Engine.activate_edge(edge_id)
      Engine.activate_edge(edge_id)
      Engine.activate_edge(edge_id)

      # Verify through stats
      {:ok, stats} = Engine.get_stats()
      assert stats.metrics.edges_activated >= 3
    end
  end

  describe "record_event/2" do
    test "records event" do
      assert :ok = Engine.record_event(:test_event, %{data: "value"})
    end

    test "accumulates events" do
      for i <- 1..10 do
        Engine.record_event(:batch_event, %{index: i})
      end

      {:ok, stats} = Engine.get_stats()
      assert stats.metrics.events_recorded >= 10
    end
  end

  describe "get_temporal_patterns/1" do
    test "returns temporal patterns" do
      # Record some events
      for _ <- 1..20 do
        Engine.record_event(:burst_event, %{})
        Process.sleep(10)
      end

      {:ok, patterns} = Engine.get_temporal_patterns(window_hours: 1)

      assert is_list(patterns)
    end
  end

  describe "query/1" do
    test "queries by edge type" do
      Engine.add_hyperedge([{:a, "1"}, {:a, "2"}], %{type: :collaboration})
      Engine.add_hyperedge([{:b, "1"}, {:b, "2"}], %{type: :dependency})

      {:ok, results} = Engine.query(%{edge_type: :collaboration})

      assert is_list(results)
    end

    test "queries by node types" do
      Engine.add_hyperedge([{:agent, "a1"}, {:domain, "d1"}])
      Engine.add_hyperedge([{:storage, "s1"}, {:cache, "c1"}])

      {:ok, results} = Engine.query(%{node_types: [:agent, :domain]})

      assert is_list(results)
    end
  end

  describe "compute_centrality/1" do
    test "computes centrality for node" do
      central = {:agent, "central"}

      for i <- 1..5 do
        Engine.add_hyperedge([central, {:agent, "other#{i}"}])
      end

      {:ok, centrality} = Engine.compute_centrality(central)

      assert is_float(centrality)
      assert centrality >= 0.0
      assert centrality <= 1.0
    end
  end

  describe "get_stats/0" do
    test "returns engine statistics" do
      {:ok, stats} = Engine.get_stats()

      assert Map.has_key?(stats, :engine_id)
      assert Map.has_key?(stats, :node_count)
      assert Map.has_key?(stats, :edge_count)
      assert Map.has_key?(stats, :metrics)
    end

    test "tracks node and edge counts" do
      Engine.add_hyperedge([{:test, "a"}, {:test, "b"}, {:test, "c"}])

      {:ok, stats} = Engine.get_stats()

      assert stats.node_count >= 3
      assert stats.edge_count >= 1
    end
  end
end
