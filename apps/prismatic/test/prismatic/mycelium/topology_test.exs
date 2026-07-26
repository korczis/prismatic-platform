defmodule Prismatic.Mycelium.TopologyTest do
  @moduledoc """
  Correctness tests for the mycelium graph metrics.

  Every expected value here is computed by hand from a small, fully specified
  graph — the point is to catch a wrong formula, not merely to assert that some
  keys are present in the result map.
  """
  use ExUnit.Case, async: true

  alias Prismatic.Mycelium.Topology

  doctest Prismatic.Mycelium.Topology

  # a - b, b - c, c - a : every node sees its two neighbours connected.
  @triangle %{a: [:b, :c], b: [:a, :c], c: [:a, :b]}

  # a - b - c : the middle node's neighbours are not connected to each other.
  @path %{a: [:b], b: [:a, :c], c: [:b]}

  # hub connected to three leaves, leaves connected only to the hub.
  @star %{hub: [:a, :b, :c], a: [:hub], b: [:hub], c: [:hub]}

  describe "edge_count/1" do
    test "sums the adjacency list lengths" do
      assert Topology.edge_count(@triangle) == 6
      assert Topology.edge_count(@path) == 4
      assert Topology.edge_count(@star) == 6
    end

    test "an empty graph has no edges" do
      assert Topology.edge_count(%{}) == 0
      assert Topology.edge_count(%{a: [], b: []}) == 0
    end
  end

  describe "clustering_coefficient/1" do
    test "a triangle is fully clustered" do
      # Each node: 2 neighbours, 1 link between them -> 2*1 / (2*1) = 1.0
      assert Topology.clustering_coefficient(@triangle) == 1.0
    end

    test "a path has no closed triples" do
      # a and c have degree 1 -> 0.0; b's neighbours a and c are not linked -> 0.0
      assert Topology.clustering_coefficient(@path) == 0.0
    end

    test "a star centre sees no links between its leaves" do
      assert Topology.clustering_coefficient(@star) == 0.0
    end

    test "averages over nodes, so one clustered node in a path is diluted" do
      # a: [b,c] with b-c linked -> 1.0 ; b: [a,c] with a-c linked -> 1.0 ;
      # c: [a,b] with a-b linked -> 1.0 ; d: [c] degree 1 -> 0.0
      graph = %{a: [:b, :c], b: [:a, :c], c: [:a, :b, :d], d: [:c]}

      # c has 3 neighbours (a, b, d): pairs a-b linked, a-d no, b-d no
      # -> 2*1 / (3*2) = 0.3333...
      expected = (1.0 + 1.0 + 2 * 1 / (3 * 2) + 0.0) / 4

      assert_in_delta Topology.clustering_coefficient(graph), expected, 1.0e-9
    end

    test "an empty graph is 0.0 rather than a division error" do
      assert Topology.clustering_coefficient(%{}) == 0.0
    end
  end

  describe "distances_from/2" do
    test "walks the graph breadth-first" do
      assert Topology.distances_from(%{a: [:b], b: [:c], c: []}, :a) == [a: 0, b: 1, c: 2]
    end

    test "the source is always at distance zero" do
      assert Topology.distances_from(@triangle, :a) == [a: 0, b: 1, c: 1]
    end

    test "unreachable nodes are omitted" do
      assert Topology.distances_from(%{a: [], b: [:a]}, :a) == [a: 0]
    end

    test "takes the shortest of several routes" do
      # a reaches d directly (1 hop) and via b-c (3 hops); the shorter one wins.
      graph = %{a: [:b, :d], b: [:c], c: [:d], d: []}

      assert Topology.distances_from(graph, :a) == [a: 0, b: 1, d: 1, c: 2]
    end
  end

  describe "avg_path_length/1" do
    test "every pair in a triangle is one hop apart" do
      assert Topology.avg_path_length(@triangle) == 1.0
    end

    test "a three-node path averages 8/6 over ordered pairs" do
      # a->b 1, a->c 2, b->a 1, b->c 1, c->b 1, c->a 2  => 8 / 6
      assert_in_delta Topology.avg_path_length(@path), 8 / 6, 1.0e-9
    end

    test "a star averages 18/12 = 1.5 over its ordered pairs" do
      # hub->a,b,c = 1 each (3) ; each leaf->hub = 1 (3) ;
      # each leaf->other two leaves = 2 each (6 pairs x 2 = 12)
      # total = 3 + 3 + 12 = 18 over 12 ordered pairs
      assert_in_delta Topology.avg_path_length(@star), 18 / 12, 1.0e-9
    end

    test "a graph with no reachable pairs is 0.0" do
      assert Topology.avg_path_length(%{a: [], b: []}) == 0.0
      assert Topology.avg_path_length(%{}) == 0.0
    end
  end

  describe "build/1" do
    test "reports measured values for a triangle" do
      assert Topology.build(@triangle) == %{
               nodes: 3,
               connections: 6,
               clustering: 1.0,
               avg_path: 1.0
             }
    end

    test "reports measured values for a path" do
      assert Topology.build(@path) == %{
               nodes: 3,
               connections: 4,
               clustering: 0.0,
               avg_path: 1.3333
             }
    end

    test "an empty graph yields zeroes, not placeholders" do
      assert Topology.build(%{}) == %{nodes: 0, connections: 0, clustering: 0.0, avg_path: 0.0}
    end

    test "is deterministic across repeated calls" do
      assert Topology.build(@star) == Topology.build(@star)
    end
  end

  describe "invariants" do
    test "clustering stays within 0.0..1.0 for every fixture" do
      for graph <- [@triangle, @path, @star, %{}, %{a: []}] do
        coefficient = Topology.clustering_coefficient(graph)
        assert coefficient >= 0.0 and coefficient <= 1.0
      end
    end

    test "distances are non-negative and monotonic from the source" do
      distances = Topology.distances_from(%{a: [:b], b: [:c], c: [:d], d: []}, :a)
      values = Enum.map(distances, fn {_node, distance} -> distance end)

      assert Enum.all?(values, &(&1 >= 0))
      assert values == Enum.sort(values)
    end
  end
end
