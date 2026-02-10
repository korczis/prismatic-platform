defmodule PrismaticSupervisor.DependencyResolverTest do
  use ExUnit.Case, async: true

  alias PrismaticSupervisor.DependencyResolver

  describe "resolve/1 (explicit graph)" do
    test "returns the graph as-is" do
      graph = %{a: [:b], b: []}
      assert {:ok, ^graph} = DependencyResolver.resolve(graph)
    end

    test "handles empty graph" do
      assert {:ok, %{}} = DependencyResolver.resolve(%{})
    end
  end

  describe "startup_order/1" do
    test "returns correct order for linear chain" do
      graph = %{a: [:b], b: [:c], c: []}
      assert {:ok, [:c, :b, :a]} = DependencyResolver.startup_order(graph)
    end

    test "returns empty list for empty graph" do
      assert {:ok, []} = DependencyResolver.startup_order(%{})
    end

    test "handles single node with no deps" do
      graph = %{a: []}
      assert {:ok, [:a]} = DependencyResolver.startup_order(graph)
    end

    test "handles multiple independent nodes" do
      graph = %{a: [], b: [], c: []}
      {:ok, order} = DependencyResolver.startup_order(graph)
      assert length(order) == 3
      # All should be present, sorted alphabetically since they have same level
      assert Enum.sort(order) == [:a, :b, :c]
    end

    test "handles diamond dependency" do
      #     a
      #    / \
      #   b   c
      #    \ /
      #     d
      graph = %{a: [:b, :c], b: [:d], c: [:d], d: []}
      {:ok, order} = DependencyResolver.startup_order(graph)
      assert hd(order) == :d
      assert List.last(order) == :a
      # b and c must come after d, before a
      d_pos = Enum.find_index(order, &(&1 == :d))
      b_pos = Enum.find_index(order, &(&1 == :b))
      c_pos = Enum.find_index(order, &(&1 == :c))
      a_pos = Enum.find_index(order, &(&1 == :a))
      assert d_pos < b_pos
      assert d_pos < c_pos
      assert b_pos < a_pos
      assert c_pos < a_pos
    end

    test "handles complex graph" do
      graph = %{
        prismatic_web: [:prismatic, :prismatic_auth],
        prismatic_auth: [:prismatic_core],
        prismatic: [:prismatic_core],
        prismatic_core: []
      }

      {:ok, order} = DependencyResolver.startup_order(graph)
      assert hd(order) == :prismatic_core
      assert List.last(order) == :prismatic_web

      core_pos = Enum.find_index(order, &(&1 == :prismatic_core))
      auth_pos = Enum.find_index(order, &(&1 == :prismatic_auth))
      main_pos = Enum.find_index(order, &(&1 == :prismatic))
      web_pos = Enum.find_index(order, &(&1 == :prismatic_web))

      assert core_pos < auth_pos
      assert core_pos < main_pos
      assert auth_pos < web_pos
      assert main_pos < web_pos
    end

    test "handles deps referencing undefined nodes" do
      # Node c referenced but not in graph keys
      graph = %{a: [:c], b: []}
      {:ok, order} = DependencyResolver.startup_order(graph)
      assert length(order) == 3
      assert :c in order
      c_pos = Enum.find_index(order, &(&1 == :c))
      a_pos = Enum.find_index(order, &(&1 == :a))
      assert c_pos < a_pos
    end

    test "detects simple two-node cycle" do
      graph = %{a: [:b], b: [:a]}
      assert {:error, {:cycle_detected, _remaining}} = DependencyResolver.startup_order(graph)
    end

    test "detects three-node cycle" do
      graph = %{a: [:b], b: [:c], c: [:a]}
      assert {:error, {:cycle_detected, _remaining}} = DependencyResolver.startup_order(graph)
    end

    test "detects cycle in partial graph" do
      # d has no cycle but a->b->c->a forms one
      graph = %{a: [:b], b: [:c], c: [:a], d: []}
      {:error, {:cycle_detected, remaining}} = DependencyResolver.startup_order(graph)
      assert Enum.sort(remaining) == [:a, :b, :c]
    end

    test "handles self-referencing node" do
      graph = %{a: [:a]}
      assert {:error, {:cycle_detected, [:a]}} = DependencyResolver.startup_order(graph)
    end

    test "alphabetical ordering within same level" do
      graph = %{z: [], m: [], a: []}
      {:ok, order} = DependencyResolver.startup_order(graph)
      assert order == [:a, :m, :z]
    end
  end

  describe "startup_levels/1" do
    test "returns correct levels for linear chain" do
      graph = %{a: [:b], b: [:c], c: []}
      {:ok, levels} = DependencyResolver.startup_levels(graph)
      assert levels == [{0, [:c]}, {1, [:b]}, {2, [:a]}]
    end

    test "groups independent nodes at same level" do
      graph = %{a: [], b: [], c: []}
      {:ok, levels} = DependencyResolver.startup_levels(graph)
      assert length(levels) == 1
      [{0, apps}] = levels
      assert Enum.sort(apps) == [:a, :b, :c]
    end

    test "returns empty for empty graph" do
      {:ok, levels} = DependencyResolver.startup_levels(%{})
      assert levels == []
    end

    test "handles diamond dependency levels" do
      graph = %{a: [:b, :c], b: [:d], c: [:d], d: []}
      {:ok, levels} = DependencyResolver.startup_levels(graph)
      assert length(levels) == 3

      {0, level_0} = Enum.at(levels, 0)
      {1, level_1} = Enum.at(levels, 1)
      {2, level_2} = Enum.at(levels, 2)

      assert level_0 == [:d]
      assert Enum.sort(level_1) == [:b, :c]
      assert level_2 == [:a]
    end

    test "detects cycles" do
      graph = %{a: [:b], b: [:a]}
      assert {:error, {:cycle_detected, _}} = DependencyResolver.startup_levels(graph)
    end

    test "handles wide tree" do
      # Many nodes depend on a single root
      graph = %{
        root: [],
        child_a: [:root],
        child_b: [:root],
        child_c: [:root],
        child_d: [:root],
        child_e: [:root]
      }

      {:ok, levels} = DependencyResolver.startup_levels(graph)
      assert length(levels) == 2
      {0, [first]} = Enum.at(levels, 0)
      assert first == :root
      {1, children} = Enum.at(levels, 1)
      assert length(children) == 5
    end
  end

  describe "detect_cycles/1" do
    test "returns :no_cycles for acyclic graph" do
      graph = %{a: [:b], b: [:c], c: []}
      assert :no_cycles = DependencyResolver.detect_cycles(graph)
    end

    test "returns :no_cycles for empty graph" do
      assert :no_cycles = DependencyResolver.detect_cycles(%{})
    end

    test "returns :no_cycles for single node" do
      assert :no_cycles = DependencyResolver.detect_cycles(%{a: []})
    end

    test "detects two-node cycle" do
      graph = %{a: [:b], b: [:a]}
      assert {:cycles, cycles} = DependencyResolver.detect_cycles(graph)
      assert length(cycles) >= 1
      # The cycle should contain both a and b
      all_cycle_nodes = cycles |> List.flatten() |> Enum.uniq() |> Enum.sort()
      assert :a in all_cycle_nodes
      assert :b in all_cycle_nodes
    end

    test "detects three-node cycle" do
      graph = %{a: [:b], b: [:c], c: [:a]}
      assert {:cycles, cycles} = DependencyResolver.detect_cycles(graph)
      assert length(cycles) >= 1
    end

    test "detects cycle in graph with acyclic parts" do
      graph = %{
        x: [:y],
        y: [],
        a: [:b],
        b: [:c],
        c: [:a]
      }

      assert {:cycles, _cycles} = DependencyResolver.detect_cycles(graph)
    end

    test "handles self-loop" do
      graph = %{a: [:a]}
      assert {:cycles, _cycles} = DependencyResolver.detect_cycles(graph)
    end
  end

  describe "dependents/2" do
    test "finds apps that depend on given app" do
      graph = %{
        a: [:c],
        b: [:c],
        c: []
      }

      result = DependencyResolver.dependents(graph, :c)
      assert Enum.sort(result) == [:a, :b]
    end

    test "returns empty list for leaf node with no dependents" do
      graph = %{a: [:b], b: []}
      assert DependencyResolver.dependents(graph, :a) == []
    end

    test "returns empty list for node not in graph" do
      graph = %{a: [:b], b: []}
      assert DependencyResolver.dependents(graph, :nonexistent) == []
    end

    test "returns sorted results" do
      graph = %{z: [:target], a: [:target], m: [:target], target: []}
      result = DependencyResolver.dependents(graph, :target)
      assert result == [:a, :m, :z]
    end
  end

  describe "transitive_deps/2" do
    test "finds all transitive dependencies" do
      graph = %{a: [:b], b: [:c], c: [:d], d: []}
      result = DependencyResolver.transitive_deps(graph, :a)
      assert Enum.sort(result) == [:b, :c, :d]
    end

    test "handles node with no deps" do
      graph = %{a: [], b: [:a]}
      assert DependencyResolver.transitive_deps(graph, :a) == []
    end

    test "handles diamond dependency" do
      graph = %{a: [:b, :c], b: [:d], c: [:d], d: []}
      result = DependencyResolver.transitive_deps(graph, :a)
      assert Enum.sort(result) == [:b, :c, :d]
    end

    test "does not include the app itself" do
      graph = %{a: [:b], b: []}
      result = DependencyResolver.transitive_deps(graph, :a)
      refute :a in result
    end

    test "handles node not in graph" do
      graph = %{a: [:b], b: []}
      assert DependencyResolver.transitive_deps(graph, :nonexistent) == []
    end

    test "returns sorted results" do
      graph = %{a: [:z, :m, :b], z: [], m: [], b: []}
      result = DependencyResolver.transitive_deps(graph, :a)
      assert result == [:b, :m, :z]
    end

    test "handles cycles without infinite loop" do
      # Transitive deps uses visited set so it handles cycles
      graph = %{a: [:b], b: [:c], c: [:a]}
      result = DependencyResolver.transitive_deps(graph, :a)
      assert Enum.sort(result) == [:b, :c]
    end
  end

  describe "dependency_graph/0" do
    test "delegates to resolve/0" do
      # This calls AutoDiscovery.discover() which reads the real filesystem
      # Just verify it returns a valid result type
      result = DependencyResolver.dependency_graph()
      assert match?({:ok, %{}}, result)
    end
  end
end
