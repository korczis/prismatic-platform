defmodule Prismatic.Evidence.Reference.ResolverTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.Evidence.Reference.{Edge, Node, Resolver}

  defp new_node!(canonical_id, kind \\ :document) do
    {:ok, node} = Node.upsert(%{canonical_id: canonical_id, kind: kind, title: canonical_id})
    node
  end

  describe "outgoing/2 and incoming/2" do
    test "incoming is derived from the other node's outgoing edge, not a stored second row" do
      a = new_node!("a")
      b = new_node!("b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})

      assert [%{edge_type: :cites, target_id: target_id}] = Resolver.outgoing(a.id)
      assert target_id == b.id

      assert [%{edge_type: :cites, source_id: source_id}] = Resolver.incoming(b.id)
      assert source_id == a.id

      assert Resolver.incoming(a.id) == []
      assert Resolver.outgoing(b.id) == []
    end

    test "filters by edge_type" do
      a = new_node!("a")
      b = new_node!("b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :cites})
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})

      assert [%{edge_type: :cites}] = Resolver.outgoing(a.id, edge_type: :cites)
    end
  end

  describe "traverse/3" do
    test "is bounded by max_depth and reports truncated: true when the limit is hit" do
      nodes = for i <- 0..5, do: new_node!("chain-#{i}")

      nodes
      |> Enum.zip(tl(nodes))
      |> Enum.each(fn {from, to} ->
        {:ok, _} = Edge.create(%{source_id: from.id, target_id: to.id, edge_type: :references})
      end)

      root = hd(nodes)
      {:ok, result} = Resolver.traverse(root.id, :outgoing, max_depth: 2)

      assert result.truncated == true
      assert length(result.nodes) == 3
    end

    test "reports truncated: false when the frontier runs dry before the depth limit" do
      a = new_node!("a")
      b = new_node!("b")
      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})

      {:ok, result} = Resolver.traverse(a.id, :outgoing, max_depth: 10)

      assert result.truncated == false
      node_ids = Enum.map(result.nodes, & &1.id)
      assert a.id in node_ids
      assert b.id in node_ids
    end

    test "is cycle-safe — a graph with a cycle terminates and visits each node once" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :references})
      {:ok, _} = Edge.create(%{source_id: c.id, target_id: a.id, edge_type: :references})

      {:ok, result} = Resolver.traverse(a.id, :outgoing, max_depth: 20)

      node_ids = Enum.map(result.nodes, & &1.id)
      assert length(node_ids) == length(Enum.uniq(node_ids))
      assert Enum.sort(node_ids) == Enum.sort([a.id, b.id, c.id])
    end

    test ":both direction traverses regardless of edge orientation" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :references})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :references})

      {:ok, result} = Resolver.traverse(a.id, :both, max_depth: 5)
      node_ids = Enum.map(result.nodes, & &1.id) |> Enum.sort()

      assert node_ids == Enum.sort([a.id, b.id, c.id])
    end
  end

  describe "explain/3" do
    test "finds the shortest path between two connected nodes" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :references})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :references})

      assert {:ok, path} = Resolver.explain(a.id, c.id)
      assert length(path) == 2
    end

    test "returns an error when no path exists within max_depth" do
      a = new_node!("a")
      b = new_node!("b")

      assert {:error, :no_path_within_depth} = Resolver.explain(a.id, b.id, max_depth: 3)
    end
  end

  describe "orphans/1 and edge_type/1 delegation" do
    test "orphans delegates to Node.orphans/1" do
      orphan = new_node!("lonely")
      assert orphan.id in Enum.map(Resolver.orphans(), & &1.id)
    end

    test "edge_type delegates to EdgeType.get/1" do
      assert %{type: :cites, inverse: :cited_by} = Resolver.edge_type(:cites)
    end
  end

  describe "find_cycles/2" do
    test "reports no cycles for an acyclic subgraph" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :depends_on})

      assert {:ok, %{cycles: [], truncated: false}} = Resolver.find_cycles(:depends_on)
    end

    test "finds a two-node cycle exactly once" do
      a = new_node!("a")
      b = new_node!("b")

      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :depends_on})

      assert {:ok, %{cycles: [cycle]}} = Resolver.find_cycles(:depends_on)
      assert Enum.sort(cycle -- [List.last(cycle)]) == Enum.sort([a.id, b.id])
    end

    test "does not misfire on an unrelated node after finding a cycle elsewhere — regression for stale on_stack/visited state" do
      a = new_node!("a")
      b = new_node!("b")
      unrelated = new_node!("unrelated")
      other = new_node!("other")

      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: a.id, edge_type: :depends_on})

      {:ok, _} =
        Edge.create(%{source_id: unrelated.id, target_id: other.id, edge_type: :depends_on})

      assert {:ok, %{cycles: cycles}} = Resolver.find_cycles(:depends_on)
      assert length(cycles) == 1

      [cycle] = cycles
      cycle_node_ids = MapSet.new(cycle)
      refute MapSet.member?(cycle_node_ids, unrelated.id)
      refute MapSet.member?(cycle_node_ids, other.id)
    end

    test "finds a three-node cycle" do
      a = new_node!("a")
      b = new_node!("b")
      c = new_node!("c")

      {:ok, _} = Edge.create(%{source_id: a.id, target_id: b.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: b.id, target_id: c.id, edge_type: :depends_on})
      {:ok, _} = Edge.create(%{source_id: c.id, target_id: a.id, edge_type: :depends_on})

      assert {:ok, %{cycles: [cycle]}} = Resolver.find_cycles(:depends_on)
      assert length(cycle) == 4
    end
  end
end
