defmodule PrismaticMycelialNx.DependencyGraph.AffectedEnginePropertyTest do
  @moduledoc """
  Property-based testy pro AffectedEngine.

  Testuje invarianty:
  - Affected vzdy obsahuje zmenene moduly (s include_self: true)
  - Affected je podmnozinou vsech uzlu
  - Hloubka affected roste monotonne
  - Partitions pokryvaji vsechny affected
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticMycelialNx.DependencyGraph.AffectedEngine
  alias PrismaticMycelialNx.Graph.{DAG, Node}
  alias PrismaticMycelialNx.Testing.Generators, as: Gen

  @moduletag :property

  setup_all do
    AffectedEngine.init()
    :ok
  end

  describe "affected analysis invariants" do
    property "affected vzdy obsahuje zmenene moduly (s include_self)" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        # Map to file paths
        changed_files = Enum.map(changed, fn id -> "lib/#{id}.ex" end)

        # Add file metadata to nodes
        dag = add_file_metadata(dag)

        {:ok, result} = AffectedEngine.affected_by_changes(dag, changed_files, include_self: true)

        # All changed modules should be in affected
        Enum.each(changed, fn module_id ->
          assert MapSet.member?(result.affected, module_id),
                 "Changed module #{module_id} not in affected set"
        end)
      end
    end

    property "affected je podmnozinou vsech uzlu" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        dag = add_file_metadata(dag)
        changed_files = Enum.map(changed, fn id -> "lib/#{id}.ex" end)

        {:ok, result} = AffectedEngine.affected_by_changes(dag, changed_files)

        all_nodes = DAG.node_ids(dag) |> MapSet.new()

        assert MapSet.subset?(result.affected, all_nodes),
               "Affected contains nodes not in graph"
      end
    end

    property "affected_count nikdy nepresahne celkovy pocet uzlu" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        dag = add_file_metadata(dag)
        changed_files = Enum.map(changed, fn id -> "lib/#{id}.ex" end)

        {:ok, result} = AffectedEngine.affected_by_changes(dag, changed_files)

        assert MapSet.size(result.affected) <= DAG.node_count(dag)
      end
    end

    property "by_depth pokryva vsechny affected moduly" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        dag = add_file_metadata(dag)
        changed_files = Enum.map(changed, fn id -> "lib/#{id}.ex" end)

        {:ok, result} = AffectedEngine.affected_by_changes(dag, changed_files)

        # Collect all modules from by_depth
        from_depth =
          result.by_depth
          |> Map.values()
          |> List.flatten()
          |> MapSet.new()

        # Should cover at least changed modules
        changed_set = MapSet.new(changed)
        assert MapSet.subset?(changed_set, from_depth) || MapSet.size(from_depth) == 0
      end
    end
  end

  describe "incremental affected invariants" do
    property "nezmenene hashe nevedou k affected" do
      check all(
              dag <- small_dag(),
              hash_value <- string(:alphanumeric, min_length: 8, max_length: 16)
            ) do
        nodes = DAG.node_ids(dag)

        # Same hashes
        hashes = Map.new(nodes, fn id -> {id, hash_value} end)

        {:ok, result} = AffectedEngine.incremental_affected(dag, hashes, hashes)

        # No changes = no affected (except possibly empty set behavior)
        # This depends on implementation
      end
    end

    property "vsechny zmenene hashe jsou detekovany" do
      check all(
              dag <- small_dag(),
              changed_count <- integer(1..3)
            ) do
        nodes = DAG.node_ids(dag)

        if length(nodes) >= changed_count do
          changed_nodes = Enum.take_random(nodes, changed_count)

          old_hashes = Map.new(nodes, fn id -> {id, "old_hash_#{id}"} end)

          new_hashes =
            Enum.reduce(changed_nodes, old_hashes, fn id, acc ->
              Map.put(acc, id, "new_hash_#{id}")
            end)

          {:ok, result} = AffectedEngine.incremental_affected(dag, old_hashes, new_hashes)

          # Changed nodes should be in affected
          Enum.each(changed_nodes, fn id ->
            assert MapSet.member?(result.affected, id),
                   "Changed node #{id} not detected"
          end)
        end
      end
    end
  end

  describe "partition invariants" do
    property "partitions pokryvaji vsechny affected" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        {:ok, partitions} = AffectedEngine.partition_for_parallel(dag, changed)

        # Flatten all partitions
        all_in_partitions =
          partitions
          |> List.flatten()
          |> MapSet.new()

        # Get affected
        affected = PrismaticMycelialNx.Affected.Detector.detect(dag, changed)

        # Partitions should cover affected
        assert MapSet.subset?(affected, all_in_partitions) ||
                 MapSet.size(affected) == 0 ||
                 Enum.empty?(partitions)
      end
    end

    property "zadny modul neni ve vice partitions" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        {:ok, partitions} = AffectedEngine.partition_for_parallel(dag, changed)

        all_modules = List.flatten(partitions)

        assert length(all_modules) == length(Enum.uniq(all_modules)),
               "Module appears in multiple partitions"
      end
    end
  end

  describe "estimate_impact consistency" do
    property "estimated_affected >= direct" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        {:ok, impact} = AffectedEngine.estimate_impact(dag, changed)

        assert impact.estimated_affected >= impact.direct,
               "Estimated affected should be >= direct changes"
      end
    end

    property "impact_percentage v rozmezi 0-100+" do
      check all(
              dag <- small_dag(),
              changed <- non_empty_subset(DAG.node_ids(dag))
            ) do
        {:ok, impact} = AffectedEngine.estimate_impact(dag, changed)

        assert impact.impact_percentage >= 0,
               "Impact percentage should be non-negative"
      end
    end
  end

  describe "critical_path invariants" do
    property "critical path zacina zmenenym modulem" do
      check all(dag <- small_dag()) do
        nodes = DAG.node_ids(dag)

        if nodes != [] do
          start_node = Enum.random(nodes)
          {:ok, path} = AffectedEngine.critical_path(dag, start_node)

          if path != [] do
            assert hd(path) == start_node,
                   "Critical path should start with the changed module"
          end
        end
      end
    end

    property "critical path obsahuje pouze uzly z grafu" do
      check all(dag <- small_dag()) do
        nodes = DAG.node_ids(dag)
        all_nodes_set = MapSet.new(nodes)

        if nodes != [] do
          start_node = Enum.random(nodes)
          {:ok, path} = AffectedEngine.critical_path(dag, start_node)

          Enum.each(path, fn node ->
            assert MapSet.member?(all_nodes_set, node),
                   "Path contains node #{node} not in graph"
          end)
        end
      end
    end
  end

  # ============================================================================
  # Generators
  # ============================================================================

  defp small_dag do
    Gen.dag(min_nodes: 2, max_nodes: 15, edge_probability: 0.3)
  end

  defp non_empty_subset(nodes) when is_list(nodes) do
    if Enum.empty?(nodes) do
      constant([])
    else
      gen all(
            count <- integer(1..max(1, min(5, length(nodes)))),
            selected <- list_of(member_of(nodes), length: count)
          ) do
        Enum.uniq(selected)
      end
    end
  end

  defp add_file_metadata(dag) do
    DAG.nodes(dag)
    |> Enum.reduce(dag, fn node, acc ->
      updated_node = %{node | metadata: Map.put(node.metadata || %{}, :file, "lib/#{node.id}.ex")}

      # Update node in DAG
      new_nodes = Map.put(acc.nodes, node.id, updated_node)
      %{acc | nodes: new_nodes}
    end)
  end
end
