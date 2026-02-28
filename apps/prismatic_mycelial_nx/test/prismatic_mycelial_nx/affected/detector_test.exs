defmodule PrismaticMycelialNx.Affected.DetectorTest do
  @moduledoc """
  Unit tests for the affected analysis detector.
  """
  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.Affected.Detector
  alias PrismaticMycelialNx.Graph.{DAG, Node}

  # Helper to build a test DAG
  defp build_test_dag do
    dag = DAG.new()

    # Build a simple dependency graph:
    #   a -> b -> d
    #   a -> c -> d
    #          -> e
    {:ok, dag} = DAG.add_node(dag, Node.new("a"))
    {:ok, dag} = DAG.add_node(dag, Node.new("b"))
    {:ok, dag} = DAG.add_node(dag, Node.new("c"))
    {:ok, dag} = DAG.add_node(dag, Node.new("d"))
    {:ok, dag} = DAG.add_node(dag, Node.new("e"))

    {:ok, dag} = DAG.add_edge(dag, "a", "b")
    {:ok, dag} = DAG.add_edge(dag, "a", "c")
    {:ok, dag} = DAG.add_edge(dag, "b", "d")
    {:ok, dag} = DAG.add_edge(dag, "c", "d")
    {:ok, dag} = DAG.add_edge(dag, "c", "e")

    dag
  end

  describe "detect/2" do
    test "detects affected nodes from single change" do
      dag = build_test_dag()

      affected = Detector.detect(dag, ["a"])

      # When 'a' changes, all dependent nodes should be affected
      assert MapSet.member?(affected, "a")
      assert MapSet.member?(affected, "b")
      assert MapSet.member?(affected, "c")
      assert MapSet.member?(affected, "d")
      assert MapSet.member?(affected, "e")
    end

    test "detects affected from leaf change" do
      dag = build_test_dag()

      affected = Detector.detect(dag, ["e"])

      # When leaf 'e' changes, only 'e' is affected
      assert affected == MapSet.new(["e"])
    end

    test "detects affected from middle node change" do
      dag = build_test_dag()

      affected = Detector.detect(dag, ["c"])

      # When 'c' changes, 'c', 'd', and 'e' are affected
      assert MapSet.member?(affected, "c")
      assert MapSet.member?(affected, "d")
      assert MapSet.member?(affected, "e")

      # 'a' and 'b' should NOT be affected
      refute MapSet.member?(affected, "a")
      refute MapSet.member?(affected, "b")
    end

    test "detects affected from multiple changes" do
      dag = build_test_dag()

      affected = Detector.detect(dag, ["b", "e"])

      assert MapSet.member?(affected, "b")
      assert MapSet.member?(affected, "d")
      assert MapSet.member?(affected, "e")
    end

    test "handles change set map" do
      dag = build_test_dag()

      change_set = %{
        "a" => :modified,
        "e" => :deleted
      }

      affected = Detector.detect(dag, change_set)

      # All nodes should be affected because 'a' is the root
      assert MapSet.size(affected) == 5
    end

    test "handles empty changes" do
      dag = build_test_dag()

      affected = Detector.detect(dag, [])

      assert MapSet.size(affected) == 0
    end
  end

  describe "affected?/2" do
    test "returns true for directly changed node" do
      change_set = MapSet.new(["a", "b"])

      assert Detector.affected?("a", change_set)
      assert Detector.affected?("b", change_set)
    end

    test "returns false for unchanged node" do
      change_set = MapSet.new(["a", "b"])

      refute Detector.affected?("c", change_set)
    end

    test "works with map change set" do
      change_set = %{"a" => :modified, "b" => :deleted}

      assert Detector.affected?("a", change_set)
      assert Detector.affected?("b", change_set)
      refute Detector.affected?("c", change_set)
    end

    test "checks dependencies for struct nodes" do
      node = %{
        __struct__: Node,
        id: "test",
        dependencies: ["a", "b"],
        metadata: %{}
      }

      change_set = MapSet.new(["a"])

      # Node depends on "a" which is in change set
      assert Detector.affected?(node, change_set)

      # Node doesn't depend on "x"
      change_set2 = MapSet.new(["x"])
      refute Detector.affected?(node, change_set2)
    end
  end

  describe "filter_affected/2" do
    test "filters collection to affected items" do
      change_set = MapSet.new(["a", "c"])

      items = [
        %{id: "a", value: 1},
        %{id: "b", value: 2},
        %{id: "c", value: 3}
      ]

      affected = Detector.filter_affected(items, change_set)

      assert length(affected) == 2
      assert Enum.any?(affected, &(&1.id == "a"))
      assert Enum.any?(affected, &(&1.id == "c"))
    end
  end

  describe "affected_by_depth/2" do
    test "groups affected by distance from changes" do
      dag = build_test_dag()

      by_depth = Detector.affected_by_depth(dag, ["a"])

      # Depth 0: the changed node itself
      assert "a" in Map.get(by_depth, 0, [])

      # Depth 1: direct dependents of 'a'
      depth_1 = Map.get(by_depth, 1, [])
      assert "b" in depth_1 or "c" in depth_1

      # Deeper depths should have 'd' and 'e'
      all_affected =
        by_depth
        |> Map.values()
        |> List.flatten()
        |> MapSet.new()

      assert MapSet.member?(all_affected, "d")
      assert MapSet.member?(all_affected, "e")
    end
  end

  describe "estimate_impact/3" do
    test "provides impact estimation" do
      dag = build_test_dag()

      impact = Detector.estimate_impact(dag, ["a"], 3)

      assert impact.direct == 1
      assert impact.estimated_affected >= 1
      assert is_list(impact.sample)
    end

    test "respects max_depth" do
      dag = build_test_dag()

      impact = Detector.estimate_impact(dag, ["a"], 1)

      assert impact.explored_depth == 1
    end
  end

  describe "edge cases" do
    test "handles disconnected nodes" do
      dag = DAG.new()
      {:ok, dag} = DAG.add_node(dag, Node.new("isolated"))
      {:ok, dag} = DAG.add_node(dag, Node.new("a"))
      {:ok, dag} = DAG.add_node(dag, Node.new("b"))
      {:ok, dag} = DAG.add_edge(dag, "a", "b")

      affected = Detector.detect(dag, ["isolated"])

      # Only the isolated node is affected
      assert affected == MapSet.new(["isolated"])
    end

    test "handles non-existent changed nodes gracefully" do
      dag = build_test_dag()

      # Change a node that doesn't exist in the graph
      affected = Detector.detect(dag, ["nonexistent"])

      # Should just return the change set without error
      assert MapSet.member?(affected, "nonexistent")
    end
  end
end
