defmodule Prismatic.Evidence.GraphTest do
  @moduledoc """
  Tests for Prismatic.Evidence.Graph module.

  Verifies evidence graph creation, node/relation management,
  traversal, and multi-tenant isolation.
  """

  use ExUnit.Case, async: true

  alias Prismatic.Evidence.Graph
  alias Prismatic.Evidence.Node
  alias Prismatic.Evidence.Relation

  setup do
    # Create a graph without vault for faster tests
    {:ok, graph} = Graph.new("tenant-123", "inv-456", with_vault: false)

    on_exit(fn ->
      Graph.cleanup(graph)
    end)

    %{graph: graph}
  end

  describe "new/3" do
    test "creates a new graph with required fields" do
      {:ok, graph} = Graph.new("tenant-abc", "inv-xyz", with_vault: false)

      assert graph.tenant_id == "tenant-abc"
      assert graph.investigation_id == "inv-xyz"
      assert graph.node_count == 0
      assert graph.relation_count == 0
      assert graph.version == 1
      assert String.starts_with?(graph.id, "evgraph-")
      assert %DateTime{} = graph.created_at

      Graph.cleanup(graph)
    end

    test "returns error for invalid tenant_id" do
      assert {:error, :invalid_tenant_id} = Graph.new("", "inv-123")
      assert {:error, :invalid_tenant_id} = Graph.new(nil, "inv-123")
    end

    test "returns error for invalid investigation_id" do
      assert {:error, :invalid_investigation_id} = Graph.new("tenant-123", "")
      assert {:error, :invalid_investigation_id} = Graph.new("tenant-123", nil)
    end

    test "accepts metadata option" do
      {:ok, graph} =
        Graph.new("tenant-123", "inv-456",
          with_vault: false,
          metadata: %{source: "api"}
        )

      assert graph.metadata == %{source: "api"}
      Graph.cleanup(graph)
    end
  end

  describe "append_node/2" do
    test "appends a valid node", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Acme Corp"},
          confidence: 0.9
        })

      {:ok, updated_graph} = Graph.append_node(graph, node)

      assert updated_graph.node_count == 1
      assert Map.has_key?(updated_graph.nodes, node.id)
      assert updated_graph.version == graph.version + 1
    end

    test "updates type index", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, updated_graph} = Graph.append_node(graph, node)

      assert MapSet.member?(updated_graph.node_ids_by_type[:company], node.id)
    end

    test "returns error for tenant mismatch", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "different-tenant",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      assert {:error, :tenant_mismatch} = Graph.append_node(graph, node)
    end

    test "returns error for duplicate node id", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, graph_with_node} = Graph.append_node(graph, node)

      assert {:error, {:node_already_exists, _}} = Graph.append_node(graph_with_node, node)
    end

    test "caches node in ETS", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, updated_graph} = Graph.append_node(graph, node)
      node_id = node.id

      # Verify ETS cache
      [{^node_id, cached_node}] = :ets.lookup(updated_graph.ets_cache, node.id)
      assert cached_node.id == node_id
    end
  end

  describe "get_node/2" do
    test "returns existing node", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{name: "John"},
          confidence: 0.8
        })

      {:ok, updated_graph} = Graph.append_node(graph, node)
      {:ok, retrieved} = Graph.get_node(updated_graph, node.id)

      assert retrieved.id == node.id
      assert retrieved.attributes == %{name: "John"}
    end

    test "returns error for non-existent node", %{graph: graph} do
      assert {:error, :not_found} = Graph.get_node(graph, "non-existent")
    end
  end

  describe "list_nodes/2" do
    setup %{graph: graph} do
      nodes = [
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Company A"},
          confidence: 0.9
        }),
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :or,
          attributes: %{name: "Company B"},
          confidence: 0.7
        }),
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{name: "Person A"},
          confidence: 0.8
        })
      ]

      graph_with_nodes =
        Enum.reduce(nodes, graph, fn node, g ->
          {:ok, updated} = Graph.append_node(g, node)
          updated
        end)

      %{graph: graph_with_nodes, nodes: nodes}
    end

    test "returns all nodes", %{graph: graph} do
      {:ok, nodes} = Graph.list_nodes(graph)
      assert length(nodes) == 3
    end

    test "filters by type", %{graph: graph} do
      {:ok, companies} = Graph.list_nodes(graph, type: :company)
      assert length(companies) == 2
      assert Enum.all?(companies, fn n -> n.type == :company end)
    end

    test "filters by source", %{graph: graph} do
      {:ok, ares_nodes} = Graph.list_nodes(graph, source: :ares)
      assert length(ares_nodes) == 1
    end

    test "filters by min_confidence", %{graph: graph} do
      {:ok, high_conf} = Graph.list_nodes(graph, min_confidence: 0.85)
      assert length(high_conf) == 1
      assert hd(high_conf).confidence >= 0.85
    end

    test "applies pagination", %{graph: graph} do
      {:ok, page1} = Graph.list_nodes(graph, limit: 2, offset: 0)
      {:ok, page2} = Graph.list_nodes(graph, limit: 2, offset: 2)

      assert length(page1) == 2
      assert length(page2) == 1
    end
  end

  describe "list_nodes_by_type/2" do
    test "returns nodes of specific type", %{graph: graph} do
      company =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      person =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{},
          confidence: 0.8
        })

      {:ok, g1} = Graph.append_node(graph, company)
      {:ok, g2} = Graph.append_node(g1, person)

      {:ok, companies} = Graph.list_nodes_by_type(g2, :company)

      assert length(companies) == 1
      assert hd(companies).type == :company
    end
  end

  describe "append_relation/3" do
    setup %{graph: graph} do
      source =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{name: "CEO"},
          confidence: 0.9
        })

      target =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "Acme"},
          confidence: 0.9
        })

      {:ok, g1} = Graph.append_node(graph, source)
      {:ok, g2} = Graph.append_node(g1, target)

      %{graph: g2, source: source, target: target}
    end

    test "appends a valid relation", %{graph: graph, source: source, target: target} do
      relation =
        Relation.new(%{
          edge_type: :controls,
          target_node_id: target.id,
          confidence: 0.85
        })

      {:ok, updated_graph} = Graph.append_relation(graph, source.id, relation)

      assert updated_graph.relation_count == 1
      assert updated_graph.version == graph.version + 1

      # Check edge indexes
      assert target.id in Map.get(updated_graph.edges, source.id, [])
      assert source.id in Map.get(updated_graph.reverse_edges, target.id, [])
    end

    test "updates source node with relation", %{graph: graph, source: source, target: target} do
      relation =
        Relation.new(%{
          edge_type: :controls,
          target_node_id: target.id,
          confidence: 0.85
        })

      {:ok, updated_graph} = Graph.append_relation(graph, source.id, relation)
      {:ok, updated_source} = Graph.get_node(updated_graph, source.id)

      assert length(updated_source.relations) == 1
    end

    test "returns error for non-existent source node", %{graph: graph, target: target} do
      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: target.id,
          confidence: 0.8
        })

      assert {:error, :not_found} = Graph.append_relation(graph, "non-existent", relation)
    end

    test "returns error for non-existent target node", %{graph: graph, source: source} do
      relation =
        Relation.new(%{
          edge_type: :owns,
          target_node_id: "non-existent",
          confidence: 0.8
        })

      assert {:error, {:target_node_not_found, "non-existent"}} =
               Graph.append_relation(graph, source.id, relation)
    end
  end

  describe "get_relations/2" do
    test "returns relations from a node", %{graph: graph} do
      source =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{},
          confidence: 0.9
        })

      target =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, g1} = Graph.append_node(graph, source)
      {:ok, g2} = Graph.append_node(g1, target)

      relation =
        Relation.new(%{
          edge_type: :controls,
          target_node_id: target.id,
          confidence: 0.85
        })

      {:ok, g3} = Graph.append_relation(g2, source.id, relation)

      {:ok, relations} = Graph.get_relations(g3, source.id)

      assert length(relations) == 1
      assert hd(relations).edge_type == :controls
    end
  end

  describe "get_incoming_relations/2" do
    test "returns incoming relations to a node", %{graph: graph} do
      source =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :person,
          source: :manual,
          attributes: %{},
          confidence: 0.9
        })

      target =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, g1} = Graph.append_node(graph, source)
      {:ok, g2} = Graph.append_node(g1, target)

      relation =
        Relation.new(%{
          edge_type: :controls,
          target_node_id: target.id,
          confidence: 0.85
        })

      {:ok, g3} = Graph.append_relation(g2, source.id, relation)

      {:ok, incoming} = Graph.get_incoming_relations(g3, target.id)
      source_id = source.id

      assert length(incoming) == 1
      assert {^source_id, rel} = hd(incoming)
      assert rel.edge_type == :controls
    end
  end

  describe "traverse/3" do
    setup %{graph: graph} do
      # Create a simple graph: A -> B -> C
      node_a =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "A"},
          confidence: 0.9
        })

      node_b =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "B"},
          confidence: 0.9
        })

      node_c =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{name: "C"},
          confidence: 0.9
        })

      {:ok, g1} = Graph.append_node(graph, node_a)
      {:ok, g2} = Graph.append_node(g1, node_b)
      {:ok, g3} = Graph.append_node(g2, node_c)

      rel_ab = Relation.new(%{edge_type: :owns, target_node_id: node_b.id, confidence: 0.8})
      rel_bc = Relation.new(%{edge_type: :owns, target_node_id: node_c.id, confidence: 0.8})

      {:ok, g4} = Graph.append_relation(g3, node_a.id, rel_ab)
      {:ok, g5} = Graph.append_relation(g4, node_b.id, rel_bc)

      %{graph: g5, node_a: node_a, node_b: node_b, node_c: node_c}
    end

    test "traverses outgoing edges", %{
      graph: graph,
      node_a: node_a,
      node_b: node_b,
      node_c: node_c
    } do
      {:ok, reachable} = Graph.traverse(graph, node_a.id, depth: 2)

      reachable_ids = Enum.map(reachable, & &1.id)
      assert node_b.id in reachable_ids
      assert node_c.id in reachable_ids
    end

    test "respects depth limit", %{graph: graph, node_a: node_a, node_b: node_b, node_c: node_c} do
      {:ok, reachable} = Graph.traverse(graph, node_a.id, depth: 1)

      reachable_ids = Enum.map(reachable, & &1.id)
      assert node_b.id in reachable_ids
      refute node_c.id in reachable_ids
    end

    test "traverses incoming edges", %{graph: graph, node_a: node_a, node_c: node_c} do
      {:ok, reachable} = Graph.traverse(graph, node_c.id, depth: 2, direction: :incoming)

      reachable_ids = Enum.map(reachable, & &1.id)
      # Should reach A via B
      assert node_a.id in reachable_ids
    end

    test "traverses both directions", %{
      graph: graph,
      node_b: node_b,
      node_a: node_a,
      node_c: node_c
    } do
      {:ok, reachable} = Graph.traverse(graph, node_b.id, depth: 1, direction: :both)

      reachable_ids = Enum.map(reachable, & &1.id)
      assert node_a.id in reachable_ids
      assert node_c.id in reachable_ids
    end
  end

  describe "scope_by_tenant/2" do
    test "returns same graph for matching tenant", %{graph: graph} do
      scoped = Graph.scope_by_tenant(graph, "tenant-123")
      assert scoped == graph
    end

    test "returns empty graph for different tenant", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, graph_with_node} = Graph.append_node(graph, node)
      scoped = Graph.scope_by_tenant(graph_with_node, "different-tenant")

      assert scoped.node_count == 0
      assert scoped.relation_count == 0
      assert scoped.nodes == %{}
    end
  end

  describe "diff/2" do
    test "computes differences between graphs", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, graph2} = Graph.append_node(graph, node)

      {:ok, changes} = Graph.diff(graph, graph2)

      assert node.id in changes.added_nodes
      assert changes.node_count_change == 1
      assert changes.version_change == 1
    end
  end

  describe "stats/1" do
    test "returns graph statistics", %{graph: graph} do
      node =
        Node.new(%{
          tenant_id: "tenant-123",
          type: :company,
          source: :ares,
          attributes: %{},
          confidence: 0.9
        })

      {:ok, graph_with_node} = Graph.append_node(graph, node)
      stats = Graph.stats(graph_with_node)

      assert stats.tenant_id == "tenant-123"
      assert stats.investigation_id == "inv-456"
      assert stats.node_count == 1
      assert stats.relation_count == 0
      assert stats.nodes_by_type == %{company: 1}
    end
  end

  describe "cleanup/1" do
    test "cleans up resources" do
      {:ok, graph} = Graph.new("tenant-cleanup", "inv-cleanup", with_vault: false)

      assert :ok = Graph.cleanup(graph)

      # ETS table should be deleted
      assert :ets.info(graph.ets_cache) == :undefined
    end
  end

  describe "snapshot/1" do
    test "returns error when vault not started", %{graph: graph} do
      assert {:error, :vault_not_started} = Graph.snapshot(graph)
    end
  end
end
