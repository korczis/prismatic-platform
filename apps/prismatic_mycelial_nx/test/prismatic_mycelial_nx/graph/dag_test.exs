defmodule PrismaticMycelialNx.Graph.DAGTest do
  @moduledoc """
  Unit tests for the DAG (Directed Acyclic Graph) module.
  """
  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Graph.{DAG, Node}

  describe "new/1" do
    test "creates empty DAG" do
      dag = DAG.new()
      assert DAG.node_count(dag) == 0
      assert DAG.edge_count(dag) == 0
    end

    test "creates named DAG" do
      dag = DAG.new(name: :test_dag)
      assert dag.name == :test_dag
    end
  end

  describe "add_node/2" do
    test "adds node to empty DAG" do
      dag = DAG.new()
      node = Node.new("node-1")

      {:ok, dag} = DAG.add_node(dag, node)

      assert DAG.node_count(dag) == 1
      assert DAG.has_node?(dag, "node-1")
    end

    test "adds multiple nodes" do
      dag = DAG.new()

      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      assert DAG.node_count(dag) == 3
    end

    test "rejects duplicate node IDs" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))

      assert {:error, :node_exists} = DAG.add_node(dag, Node.new("a"))
    end
  end

  describe "add_edge/3" do
    test "adds edge between existing nodes" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))

      {:ok, dag} = DAG.add_edge(dag, "a", "b")

      assert DAG.edge_count(dag) == 1
      assert DAG.has_edge?(dag, "a", "b")
    end

    test "rejects edge to non-existent target" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))

      assert {:error, :node_not_found} = DAG.add_edge(dag, "a", "nonexistent")
    end

    test "rejects edge from non-existent source" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))

      assert {:error, :node_not_found} = DAG.add_edge(dag, "nonexistent", "b")
    end

    test "rejects self-loop" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))

      assert {:error, :self_loop} = DAG.add_edge(dag, "a", "a")
    end

    test "rejects cycle-creating edge" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "b")
      {:ok, dag} = DAG.add_edge(dag, "b", "c")

      # This would create a cycle: a -> b -> c -> a
      assert {:error, :would_create_cycle} = DAG.add_edge(dag, "c", "a")
    end
  end

  describe "topological_sort/1" do
    test "returns nodes in dependency order" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "b")
      {:ok, dag} = DAG.add_edge(dag, "b", "c")

      {:ok, sorted} = DAG.topological_sort(dag)

      # a must come before b, b must come before c
      assert Enum.find_index(sorted, &(&1 == "a")) < Enum.find_index(sorted, &(&1 == "b"))
      assert Enum.find_index(sorted, &(&1 == "b")) < Enum.find_index(sorted, &(&1 == "c"))
    end

    test "returns all nodes" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "c")
      {:ok, dag} = DAG.add_edge(dag, "b", "c")

      {:ok, sorted} = DAG.topological_sort(dag)

      assert length(sorted) == 3
      assert Enum.sort(sorted) == ["a", "b", "c"]
    end

    test "handles empty DAG" do
      dag = DAG.new()
      {:ok, sorted} = DAG.topological_sort(dag)
      assert sorted == []
    end

    test "handles DAG with no edges" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))

      {:ok, sorted} = DAG.topological_sort(dag)

      assert length(sorted) == 2
    end
  end

  describe "dependents/2" do
    test "returns direct dependents" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "b")
      {:ok, dag} = DAG.add_edge(dag, "a", "c")

      dependents = DAG.dependents(dag, "a")

      assert MapSet.new(dependents) == MapSet.new(["b", "c"])
    end

    test "returns empty list for node with no dependents" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_edge(dag, "a", "b")

      dependents = DAG.dependents(dag, "b")

      assert dependents == []
    end
  end

  describe "dependencies/2" do
    test "returns direct dependencies" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "c")
      {:ok, dag} = DAG.add_edge(dag, "b", "c")

      dependencies = DAG.dependencies(dag, "c")

      assert MapSet.new(dependencies) == MapSet.new(["a", "b"])
    end
  end

  describe "remove_node/2" do
    test "removes node and its edges" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "b")
      {:ok, dag} = DAG.add_edge(dag, "b", "c")

      {:ok, dag} = DAG.remove_node(dag, "b")

      assert DAG.node_count(dag) == 2
      assert not DAG.has_node?(dag, "b")
      assert DAG.edge_count(dag) == 0
    end
  end

  describe "roots/1 and leaves/1" do
    test "identifies root nodes" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "c")
      {:ok, dag} = DAG.add_edge(dag, "b", "c")

      roots = DAG.roots(dag)

      assert MapSet.new(roots) == MapSet.new(["a", "b"])
    end

    test "identifies leaf nodes" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_node(dag, Node.new("c"))

      {:ok, dag} = DAG.add_edge(dag, "a", "b")
      {:ok, dag} = DAG.add_edge(dag, "a", "c")

      leaves = DAG.leaves(dag)

      assert MapSet.new(leaves) == MapSet.new(["b", "c"])
    end
  end
end
