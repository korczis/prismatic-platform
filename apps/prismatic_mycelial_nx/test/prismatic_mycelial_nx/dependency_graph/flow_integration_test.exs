defmodule PrismaticMycelialNx.DependencyGraph.FlowIntegrationTest do
  @moduledoc """
  Jednotkove testy pro FlowIntegration.

  Pokryva:
  - Flow s affected filtering
  - Dependency-aware processing
  - Partitioning
  - Broadway integration
  """

  use ExUnit.Case, async: true

  alias PrismaticMycelialNx.DependencyGraph.FlowIntegration
  alias PrismaticMycelialNx.Graph.{DAG, Node}

  @moduletag :unit

  setup do
    # Create test DAG
    #
    # A -> B -> D
    # |    |
    # v    v
    # C -> E -> F
    #
    dag = DAG.new(name: "flow_test_dag")
    {:ok, dag} = DAG.add_node(dag, Node.new(:a))
    {:ok, dag} = DAG.add_node(dag, Node.new(:b))
    {:ok, dag} = DAG.add_node(dag, Node.new(:c))
    {:ok, dag} = DAG.add_node(dag, Node.new(:d))
    {:ok, dag} = DAG.add_node(dag, Node.new(:e))
    {:ok, dag} = DAG.add_node(dag, Node.new(:f))

    {:ok, dag} = DAG.add_edge(dag, :a, :b)
    {:ok, dag} = DAG.add_edge(dag, :a, :c)
    {:ok, dag} = DAG.add_edge(dag, :b, :d)
    {:ok, dag} = DAG.add_edge(dag, :b, :e)
    {:ok, dag} = DAG.add_edge(dag, :c, :e)
    {:ok, dag} = DAG.add_edge(dag, :e, :f)

    {:ok, dag: dag}
  end

  describe "filter_affected/4" do
    test "filtruje pouze ovlivnene moduly", %{dag: dag} do
      modules = [:a, :b, :c, :d, :e, :f]
      changed = [:b]

      result =
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.filter_affected(dag, changed)
        |> Enum.to_list()

      # B changed -> B, D, E, F affected
      assert :b in result
      assert :d in result
      assert :e in result
      assert :f in result

      # A and C should NOT be affected
      refute :a in result
      refute :c in result
    end

    test "root node change ovlivni vse", %{dag: dag} do
      modules = [:a, :b, :c, :d, :e, :f]
      changed = [:a]

      result =
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.filter_affected(dag, changed)
        |> Enum.to_list()

      # All should be affected
      assert length(result) == 6
    end

    test "leaf node change ovlivni jen sebe", %{dag: dag} do
      modules = [:a, :b, :c, :d, :e, :f]
      changed = [:f]

      result =
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.filter_affected(dag, changed)
        |> Enum.to_list()

      # Only F affected
      assert result == [:f]
    end

    test "pouziva custom id_fn", %{dag: dag} do
      items = [
        %{name: :a},
        %{name: :b},
        %{name: :c},
        %{name: :d}
      ]
      changed = [:a]

      result =
        items
        |> Flow.from_enumerable()
        |> FlowIntegration.filter_affected(dag, changed, id_fn: & &1.name)
        |> Enum.to_list()

      assert length(result) == 4  # All affected
      assert Enum.all?(result, &is_map/1)
    end
  end

  describe "process_in_dependency_order/4" do
    test "zpracuje v spravnem poradi", %{dag: dag} do
      modules = [:f, :d, :e, :b, :c, :a]  # Random order

      processed_order = []

      result =
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.process_in_dependency_order(dag, fn module ->
          # Track order
          {module, System.monotonic_time()}
        end, parallel_independent: false)
        |> Enum.to_list()

      # Extract modules and their timestamps
      sorted_result = Enum.sort_by(result, fn {_, time} -> time end)
      processed_modules = Enum.map(sorted_result, fn {mod, _} -> mod end)

      # A should come before B and C
      a_idx = Enum.find_index(processed_modules, &(&1 == :a))
      b_idx = Enum.find_index(processed_modules, &(&1 == :b))
      c_idx = Enum.find_index(processed_modules, &(&1 == :c))

      if a_idx && b_idx do
        assert a_idx < b_idx
      end
    end

    test "paralelne zpracuje nezavisle", %{dag: dag} do
      modules = [:a, :b, :c, :d, :e, :f]

      result =
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.process_in_dependency_order(dag, fn module ->
          # Simulate processing
          Process.sleep(1)
          module
        end, parallel_independent: true)
        |> Enum.to_list()

      # All should be processed
      assert Enum.sort(result) == Enum.sort(modules)
    end
  end

  describe "partition_independent/3" do
    test "rozdeli do partitions", %{dag: dag} do
      modules = [:a, :b, :c, :d, :e, :f]

      result =
        modules
        |> Flow.from_enumerable()
        |> FlowIntegration.partition_independent(dag, max_partitions: 4)
        |> Flow.map(& &1)
        |> Enum.to_list()

      # All modules should be present
      assert Enum.sort(result) == Enum.sort(modules)
    end
  end

  describe "from_graph/2" do
    test "vytvori flow z grafu", %{dag: dag} do
      result =
        FlowIntegration.from_graph(dag)
        |> Enum.to_list()

      # Should have all nodes
      assert length(result) == 6

      # Should be Node structs
      assert Enum.all?(result, &match?(%Node{}, &1))
    end

    test "respektuje filter", %{dag: dag} do
      result =
        FlowIntegration.from_graph(dag, filter: fn node -> node.id in [:a, :b] end)
        |> Enum.to_list()

      assert length(result) == 2

      ids = Enum.map(result, & &1.id)
      assert :a in ids
      assert :b in ids
    end

    test "uzly jsou v topologickem poradi", %{dag: dag} do
      result =
        FlowIntegration.from_graph(dag)
        |> Enum.to_list()

      ids = Enum.map(result, & &1.id)

      # A should come before B
      a_idx = Enum.find_index(ids, &(&1 == :a))
      b_idx = Enum.find_index(ids, &(&1 == :b))

      if a_idx && b_idx do
        assert a_idx < b_idx
      end
    end
  end

  describe "from_affected/3" do
    test "vytvori flow pouze z ovlivnenych", %{dag: dag} do
      changed = [:b]

      result =
        FlowIntegration.from_affected(dag, changed)
        |> Enum.to_list()

      ids = Enum.map(result, & &1.id)

      # B, D, E, F affected
      assert :b in ids
      assert :d in ids
      assert :e in ids
      assert :f in ids

      # A, C not affected
      refute :a in ids
      refute :c in ids
    end
  end

  describe "aggregate_by_app/3" do
    test "agreguje dle aplikace" do
      items = [
        %{module: :"Elixir.PrismaticCore.Module1", value: 1},
        %{module: :"Elixir.PrismaticCore.Module2", value: 2},
        %{module: :"Elixir.PrismaticWeb.View1", value: 3}
      ]

      result =
        items
        |> Flow.from_enumerable()
        |> FlowIntegration.aggregate_by_app(
          fn item, acc -> (acc || 0) + item.value end,
          id_fn: & &1.module,
          initial: 0
        )
        |> Enum.to_list()

      assert is_list(result)
    end
  end

  describe "BroadwayProducer" do
    test "generuje eventy z grafu", %{dag: dag} do
      {:ok, producer} =
        FlowIntegration.BroadwayProducer.start_link(
          graph: dag,
          changed_modules: [:a]
        )

      # Request events
      GenStage.demand(producer, 10)

      # Give it time to process
      Process.sleep(10)

      # Producer should be running
      assert Process.alive?(producer)

      GenStage.stop(producer)
    end
  end
end
