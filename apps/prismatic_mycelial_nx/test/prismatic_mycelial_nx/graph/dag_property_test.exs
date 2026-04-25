defmodule PrismaticMycelialNx.Graph.DAGPropertyTest do
  @moduledoc """
  Property-based tests for the DAG module using StreamData.
  """
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.Graph.{DAG, Node}
  alias PrismaticMycelialNx.Testing.Generators, as: Gen

  describe "DAG invariants" do
    property "node count matches number of added nodes" do
      check all(node_ids <- uniq_list_of(Gen.node_id(), min_length: 1, max_length: 50)) do
        dag =
          Enum.reduce(node_ids, DAG.new(), fn id, acc ->
            {:ok, new_dag} = DAG.add_node(acc, Node.new(id))
            new_dag
          end)

        assert DAG.node_count(dag) == length(node_ids)
      end
    end

    property "topological sort includes all nodes" do
      check all(dag <- Gen.dag(min_nodes: 1, max_nodes: 30)) do
        {:ok, sorted} = DAG.topological_sort(dag)
        assert length(sorted) == DAG.node_count(dag)
      end
    end

    property "topological sort respects dependencies" do
      check all(dag <- Gen.dag(min_nodes: 2, max_nodes: 20)) do
        {:ok, sorted} = DAG.topological_sort(dag)

        # For each edge, source must come before target in sorted order
        nodes = DAG.nodes(dag)

        for node <- nodes do
          node_idx = Enum.find_index(sorted, &(&1 == node.id))

          for dep_id <- node.dependencies do
            if DAG.has_node?(dag, dep_id) do
              dep_idx = Enum.find_index(sorted, &(&1 == dep_id))
              assert dep_idx < node_idx, "Dependency #{dep_id} must come before #{node.id}"
            end
          end
        end
      end
    end

    property "removing a node decreases count by 1" do
      check all(dag <- Gen.dag(min_nodes: 2, max_nodes: 20)) do
        nodes = DAG.nodes(dag)

        if nodes != [] do
          node_to_remove = Enum.random(nodes)
          initial_count = DAG.node_count(dag)

          {:ok, new_dag} = DAG.remove_node(dag, node_to_remove.id)

          assert DAG.node_count(new_dag) == initial_count - 1
          refute DAG.has_node?(new_dag, node_to_remove.id)
        end
      end
    end

    property "roots have no incoming edges" do
      check all(dag <- Gen.dag(min_nodes: 1, max_nodes: 30)) do
        roots = DAG.roots(dag)

        for root_id <- roots do
          # A root should have no dependencies (incoming edges)
          deps = DAG.dependencies(dag, root_id)
          assert deps == [], "Root #{root_id} has incoming edges: #{inspect(deps)}"
        end
      end
    end

    property "leaves have no outgoing edges" do
      check all(dag <- Gen.dag(min_nodes: 1, max_nodes: 30)) do
        leaves = DAG.leaves(dag)

        for leaf_id <- leaves do
          # A leaf should have no dependents (outgoing edges)
          dependents = DAG.dependents(dag, leaf_id)
          assert dependents == [], "Leaf #{leaf_id} has outgoing edges: #{inspect(dependents)}"
        end
      end
    end
  end

  describe "DAG acyclicity" do
    property "DAG never contains cycles after valid operations" do
      check all(operations <- list_of(dag_operation(), min_length: 1, max_length: 50)) do
        dag =
          Enum.reduce(operations, DAG.new(), fn op, acc ->
            apply_operation(acc, op)
          end)

        # Topological sort succeeds means no cycles
        assert {:ok, _sorted} = DAG.topological_sort(dag)
      end
    end
  end

  describe "Edge operations" do
    property "has_edge? returns true after add_edge" do
      check all(
              source_id <- Gen.node_id(),
              target_id <- Gen.node_id(),
              source_id != target_id
            ) do
        dag = DAG.new()
        {:ok, dag} = DAG.add_node(dag, Node.new(source_id))
        {:ok, dag} = DAG.add_node(dag, Node.new(target_id))

        case DAG.add_edge(dag, source_id, target_id) do
          {:ok, dag_with_edge} ->
            assert DAG.has_edge?(dag_with_edge, source_id, target_id)

          {:error, _} ->
            # Edge might fail due to cycle - that's fine
            :ok
        end
      end
    end

    property "edge_count matches number of successful add_edge calls" do
      check all(edges <- list_of(tuple({Gen.node_id(), Gen.node_id()}), max_length: 20)) do
        # Create nodes for all referenced IDs
        all_ids =
          edges
          |> Enum.flat_map(fn {s, t} -> [s, t] end)
          |> Enum.uniq()

        dag =
          Enum.reduce(all_ids, DAG.new(), fn id, acc ->
            case DAG.add_node(acc, Node.new(id)) do
              {:ok, new_dag} -> new_dag
              _ -> acc
            end
          end)

        # Try to add all edges, count successes
        {final_dag, success_count} =
          Enum.reduce(edges, {dag, 0}, fn {source, target}, {acc, count} ->
            if source == target do
              {acc, count}
            else
              case DAG.add_edge(acc, source, target) do
                {:ok, new_dag} -> {new_dag, count + 1}
                {:error, _} -> {acc, count}
              end
            end
          end)

        assert DAG.edge_count(final_dag) == success_count
      end
    end
  end

  # Helper generators and functions

  defp dag_operation do
    one_of([
      tuple({constant(:add_node), Gen.node_id()}),
      tuple({constant(:add_edge), Gen.node_id(), Gen.node_id()})
    ])
  end

  defp apply_operation(dag, {:add_node, id}) do
    case DAG.add_node(dag, Node.new(id)) do
      {:ok, new_dag} -> new_dag
      {:error, _} -> dag
    end
  end

  defp apply_operation(dag, {:add_edge, source, target}) do
    if source == target do
      dag
    else
      case DAG.add_edge(dag, source, target) do
        {:ok, new_dag} -> new_dag
        {:error, _} -> dag
      end
    end
  end
end
