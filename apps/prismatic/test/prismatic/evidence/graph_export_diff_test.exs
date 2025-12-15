defmodule Prismatic.Evidence.GraphExportDiffTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.{Graph, Node, Relation}

  @tenant_id "test_tenant_export"
  @investigation_id "inv_export_test"

  setup do
    {:ok, graph} = Graph.new(@tenant_id, @investigation_id, with_vault: false)

    on_exit(fn ->
      Graph.cleanup(graph)
    end)

    %{graph: graph}
  end

  describe "export/3" do
    test "exports graph as map with default options", %{graph: graph} do
      # Add some data
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Test Company"},
          confidence: 0.95
        })

      {:ok, graph} = Graph.append_node(graph, node)

      {:ok, export} = Graph.export(graph, :map)

      assert is_map(export)
      assert export.id == graph.id
      assert export.tenant_id == @tenant_id
      assert export.investigation_id == @investigation_id
      assert export.node_count == 1
      assert is_list(export.nodes)
      assert length(export.nodes) == 1
      assert is_list(export.relations)
      assert is_map(export.metadata)
    end

    test "exports graph as JSON", %{graph: graph} do
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "John Doe"},
          confidence: 0.85
        })

      {:ok, graph} = Graph.append_node(graph, node)

      {:ok, json} = Graph.export(graph, :json)

      assert is_binary(json)
      assert {:ok, decoded} = Jason.decode(json)
      assert decoded["node_count"] == 1
    end

    test "exports graph as binary", %{graph: graph} do
      {:ok, binary} = Graph.export(graph, :binary)

      assert is_binary(binary)

      # Can convert back to term
      decoded = :erlang.binary_to_term(binary)
      assert is_map(decoded)
      assert decoded.id == graph.id
    end

    test "excludes nodes when include_nodes: false", %{graph: graph} do
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Company"},
          confidence: 0.95
        })

      {:ok, graph} = Graph.append_node(graph, node)

      {:ok, export} = Graph.export(graph, :map, include_nodes: false)

      refute Map.has_key?(export, :nodes)
      assert export.node_count == 1
    end

    test "excludes relations when include_relations: false", %{graph: graph} do
      {:ok, export} = Graph.export(graph, :map, include_relations: false)

      refute Map.has_key?(export, :relations)
    end

    test "excludes metadata when include_metadata: false", %{graph: graph} do
      {:ok, export} = Graph.export(graph, :map, include_metadata: false)

      refute Map.has_key?(export, :metadata)
    end

    test "returns error for unsupported format", %{graph: graph} do
      assert {:error, :unsupported_format} = Graph.export(graph, :invalid_format)
    end
  end

  describe "import_from/4" do
    test "imports graph from map data", %{graph: graph} do
      # First export a graph with nodes
      node1 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Company 1"},
          confidence: 0.95
        })

      node2 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Person 1"},
          confidence: 0.85
        })

      {:ok, graph} = Graph.append_node(graph, node1)
      {:ok, graph} = Graph.append_node(graph, node2)

      # Add a relation
      relation =
        Relation.new(%{
          edge_type: :represents,
          target_node_id: node1.id,
          confidence: 0.90
        })

      {:ok, graph} = Graph.append_relation(graph, node2.id, relation)

      # Export
      {:ok, export_data} = Graph.export(graph, :map)

      # Import into new graph
      {:ok, imported} = Graph.import_from("new_tenant", "new_inv", export_data)

      # Cleanup source graph
      Graph.cleanup(graph)

      assert imported.tenant_id == "new_tenant"
      assert imported.investigation_id == "new_inv"
      assert imported.node_count == 2
      assert imported.relation_count == 1

      # Cleanup imported graph
      Graph.cleanup(imported)
    end

    test "imports graph from binary data", %{graph: graph} do
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Binary Test"},
          confidence: 0.95
        })

      {:ok, graph} = Graph.append_node(graph, node)

      # Export as binary
      {:ok, binary_data} = Graph.export(graph, :binary)

      # Import from binary
      {:ok, imported} = Graph.import_from("binary_tenant", "binary_inv", binary_data)

      assert imported.node_count == 1

      Graph.cleanup(imported)
    end

    test "returns error for invalid binary data" do
      assert {:error, :invalid_binary_data} =
               Graph.import_from("tenant", "inv", "invalid_binary")
    end
  end

  describe "diff/2" do
    test "computes basic diff between two graphs", %{graph: graph} do
      # Create second graph
      {:ok, graph2} = Graph.new(@tenant_id, "inv2", with_vault: false)

      # Add node to graph2
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "New Company"},
          confidence: 0.95
        })

      {:ok, graph2} = Graph.append_node(graph2, node)

      # Compute diff
      {:ok, diff} = Graph.diff(graph, graph2)

      assert diff.node_count_change == 1
      assert length(diff.added_nodes) == 1
      assert Enum.empty?(diff.removed_nodes)

      Graph.cleanup(graph2)
    end
  end

  describe "detailed_diff/2" do
    test "computes detailed diff with full node data", %{graph: graph} do
      # Add nodes to first graph
      node1 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Company 1"},
          confidence: 0.95
        })

      {:ok, graph} = Graph.append_node(graph, node1)

      # Create second graph with different node
      {:ok, graph2} = Graph.new(@tenant_id, "inv2", with_vault: false)

      node2 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Person 1"},
          confidence: 0.85
        })

      {:ok, graph2} = Graph.append_node(graph2, node2)

      # Compute detailed diff
      {:ok, diff} = Graph.detailed_diff(graph, graph2)

      assert is_list(diff.added_nodes)
      assert length(diff.added_nodes) == 1
      assert is_list(diff.removed_nodes)
      assert length(diff.removed_nodes) == 1

      # Check full node data is included
      added_node = hd(diff.added_nodes)
      assert Map.has_key?(added_node, :type)
      assert Map.has_key?(added_node, :attributes)

      removed_node = hd(diff.removed_nodes)
      assert Map.has_key?(removed_node, :type)

      # Stats included
      assert is_map(diff.graph1_stats)
      assert is_map(diff.graph2_stats)

      Graph.cleanup(graph2)
    end

    test "includes relation changes in detailed diff", %{graph: graph} do
      # Add nodes
      node1 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Company"},
          confidence: 0.95
        })

      node2 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Person"},
          confidence: 0.85
        })

      {:ok, graph} = Graph.append_node(graph, node1)
      {:ok, graph} = Graph.append_node(graph, node2)

      # Create second graph with same nodes but relation
      {:ok, graph2} = Graph.new(@tenant_id, "inv2", with_vault: false)
      {:ok, graph2} = Graph.append_node(graph2, node1)
      {:ok, graph2} = Graph.append_node(graph2, node2)

      relation =
        Relation.new(%{
          edge_type: :represents,
          target_node_id: node1.id,
          confidence: 0.90
        })

      {:ok, graph2} = Graph.append_relation(graph2, node2.id, relation)

      # Compute detailed diff
      {:ok, diff} = Graph.detailed_diff(graph, graph2)

      assert diff.added_relation_count == 1
      assert diff.removed_relation_count == 0
      assert length(diff.added_relations) == 1

      Graph.cleanup(graph2)
    end
  end

  describe "merge/2" do
    test "merges two graphs with same tenant", %{graph: graph} do
      # Add node to first graph
      node1 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Company 1"},
          confidence: 0.95
        })

      {:ok, graph} = Graph.append_node(graph, node1)

      # Create second graph
      {:ok, graph2} = Graph.new(@tenant_id, "inv2", with_vault: false)

      node2 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Person 1"},
          confidence: 0.85
        })

      {:ok, graph2} = Graph.append_node(graph2, node2)

      # Merge
      {:ok, merged} = Graph.merge(graph, graph2)

      assert merged.node_count == 2
      assert merged.tenant_id == @tenant_id

      Graph.cleanup(graph2)
      Graph.cleanup(merged)
    end

    test "returns error for different tenants", %{graph: graph} do
      {:ok, graph2} = Graph.new("different_tenant", "inv2", with_vault: false)

      assert {:error, :tenant_mismatch} = Graph.merge(graph, graph2)

      Graph.cleanup(graph2)
    end

    test "merges relations from both graphs", %{graph: graph} do
      # Setup graph 1 with nodes and relation
      node1 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Company"},
          confidence: 0.95
        })

      node2 =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Person"},
          confidence: 0.85
        })

      {:ok, graph} = Graph.append_node(graph, node1)
      {:ok, graph} = Graph.append_node(graph, node2)

      relation1 =
        Relation.new(%{
          edge_type: :represents,
          target_node_id: node1.id,
          confidence: 0.90
        })

      {:ok, graph} = Graph.append_relation(graph, node2.id, relation1)

      # Setup graph 2 with same nodes but different relation
      {:ok, graph2} = Graph.new(@tenant_id, "inv2", with_vault: false)
      {:ok, graph2} = Graph.append_node(graph2, node1)
      {:ok, graph2} = Graph.append_node(graph2, node2)

      relation2 =
        Relation.new(%{
          edge_type: :employed_by,
          target_node_id: node1.id,
          confidence: 0.80
        })

      {:ok, graph2} = Graph.append_relation(graph2, node2.id, relation2)

      # Merge
      {:ok, merged} = Graph.merge(graph, graph2)

      # Should have both relations
      assert merged.relation_count == 2

      Graph.cleanup(graph2)
      Graph.cleanup(merged)
    end
  end
end
