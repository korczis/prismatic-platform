defmodule Prismatic.Evidence.EventsTest do
  use ExUnit.Case, async: true

  alias Prismatic.Evidence.{Events, Graph, Node, Relation}

  @tenant_id "test_tenant_events"
  @investigation_id "inv_events_test"

  setup do
    # Subscribe to events for this test
    Events.subscribe(:investigation, @investigation_id)
    Events.subscribe(:tenant, @tenant_id)
    Events.subscribe(:all, nil)

    {:ok, graph} = Graph.new(@tenant_id, @investigation_id, with_vault: false)

    on_exit(fn ->
      Events.unsubscribe(:investigation, @investigation_id)
      Events.unsubscribe(:tenant, @tenant_id)
      Events.unsubscribe(:all, nil)
      Graph.cleanup(graph)
    end)

    %{graph: graph}
  end

  describe "subscription" do
    test "subscribe/2 returns :ok for valid scope" do
      assert :ok = Events.subscribe(:investigation, "test-inv-123")
      Events.unsubscribe(:investigation, "test-inv-123")
    end

    test "subscribe_graph/1 subscribes to graph topic" do
      assert :ok = Events.subscribe_graph("graph-123")
      Events.unsubscribe(:graph, "graph-123")
    end

    test "subscribe_investigation/1 subscribes to investigation topic" do
      assert :ok = Events.subscribe_investigation("inv-123")
      Events.unsubscribe(:investigation, "inv-123")
    end

    test "subscribe_tenant/1 subscribes to tenant topic" do
      assert :ok = Events.subscribe_tenant("tenant-123")
      Events.unsubscribe(:tenant, "tenant-123")
    end
  end

  describe "broadcast_node_appended/2" do
    test "broadcasts node_appended event", %{graph: graph} do
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Test Company", ico: "12345678"},
          confidence: 0.95
        })

      # First add node to graph
      {:ok, updated_graph} = Graph.append_node(graph, node)

      # Then broadcast event
      assert :ok = Events.broadcast_node_appended(updated_graph, node)

      # Should receive event
      assert_receive {:evidence_event, event}, 1000

      assert event.type == :node_appended
      assert event.graph_id == updated_graph.id
      assert event.tenant_id == @tenant_id
      assert event.investigation_id == @investigation_id
      assert event.payload.node_id == node.id
      assert event.payload.node_type == :company
      assert event.payload.node_source == :ares
      assert event.payload.confidence == 0.95
    end

    test "broadcasts to multiple topics", %{graph: graph} do
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "John Doe"},
          confidence: 0.85
        })

      {:ok, updated_graph} = Graph.append_node(graph, node)
      Events.broadcast_node_appended(updated_graph, node)

      # Should receive on investigation topic
      assert_receive {:evidence_event, _event1}, 1000

      # Should receive on tenant topic
      assert_receive {:evidence_event, _event2}, 1000

      # Should receive on all topic
      assert_receive {:evidence_event, _event3}, 1000
    end
  end

  describe "broadcast_relation_appended/3" do
    test "broadcasts relation_appended event", %{graph: graph} do
      # Create two nodes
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

      # Create relation
      relation =
        Relation.new(%{
          edge_type: :represents,
          target_node_id: node1.id,
          confidence: 0.90
        })

      {:ok, updated_graph} = Graph.append_relation(graph, node2.id, relation)

      # Broadcast event
      assert :ok = Events.broadcast_relation_appended(updated_graph, node2.id, relation)

      # Should receive event
      assert_receive {:evidence_event, event}, 1000

      assert event.type == :relation_appended
      assert event.payload.source_node_id == node2.id
      assert event.payload.target_node_id == node1.id
      assert event.payload.edge_type == :represents
      assert event.payload.confidence == 0.90
    end
  end

  describe "broadcast_graph_created/1" do
    test "broadcasts graph_created event", %{graph: graph} do
      assert :ok = Events.broadcast_graph_created(graph)

      assert_receive {:evidence_event, event}, 1000

      assert event.type == :graph_created
      assert event.graph_id == graph.id
      assert event.payload.initial_node_count == 0
      assert event.payload.initial_relation_count == 0
    end
  end

  describe "broadcast_graph_snapshot/3" do
    test "broadcasts graph_snapshot event", %{graph: graph} do
      snapshot_id = "snap-#{System.unique_integer([:positive])}"
      merkle_hash = :crypto.hash(:sha256, "test") |> Base.encode16(case: :lower)

      assert :ok = Events.broadcast_graph_snapshot(graph, snapshot_id, merkle_hash)

      assert_receive {:evidence_event, event}, 1000

      assert event.type == :graph_snapshot
      assert event.payload.snapshot_id == snapshot_id
      assert event.payload.merkle_hash == merkle_hash
    end
  end

  describe "broadcast_ingest_completed/4" do
    test "broadcasts ingest_completed event", %{graph: graph} do
      nodes = [
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Co1"},
          confidence: 0.95
        }),
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :person,
          source: :ares,
          attributes: %{name: "Person1"},
          confidence: 0.85
        })
      ]

      relations = [
        Relation.new(%{
          edge_type: :represents,
          target_node_id: "target-1",
          confidence: 0.90
        })
      ]

      assert :ok =
               Events.broadcast_ingest_completed(
                 graph,
                 Prismatic.Evidence.Ingestors.AresIngestor,
                 nodes,
                 relations
               )

      assert_receive {:evidence_event, event}, 1000

      assert event.type == :ingest_completed
      assert event.payload.nodes_added == 2
      assert event.payload.relations_added == 1
      assert :company in event.payload.node_types
      assert :person in event.payload.node_types
    end
  end

  describe "broadcast_batch_ingest_completed/2" do
    test "broadcasts batch_ingest_completed event", %{graph: graph} do
      summary = %{
        sources_processed: 3,
        nodes_added: 15,
        relations_added: 8
      }

      assert :ok = Events.broadcast_batch_ingest_completed(graph, summary)

      assert_receive {:evidence_event, event}, 1000

      assert event.type == :batch_ingest_completed
      assert event.payload.sources_processed == 3
      assert event.payload.nodes_added == 15
      assert event.payload.relations_added == 8
    end
  end

  describe "broadcast_graph_diff/2" do
    test "broadcasts graph_diff event", %{graph: graph} do
      diff = %{
        added_nodes: ["node-1", "node-2"],
        removed_nodes: [],
        node_count_change: 2,
        relation_count_change: 1
      }

      assert :ok = Events.broadcast_graph_diff(graph, diff)

      assert_receive {:evidence_event, event}, 1000

      assert event.type == :graph_diff
      assert event.payload.added_nodes == ["node-1", "node-2"]
      assert event.payload.node_count_change == 2
    end
  end

  describe "event structure" do
    test "event contains required fields", %{graph: graph} do
      Events.broadcast_graph_created(graph)

      assert_receive {:evidence_event, event}, 1000

      assert is_atom(event.type)
      assert is_binary(event.graph_id)
      assert is_binary(event.tenant_id)
      assert is_binary(event.investigation_id)
      assert %DateTime{} = event.timestamp
      assert is_map(event.payload)
      assert is_map(event.metadata)
    end

    test "event metadata includes graph stats", %{graph: graph} do
      node =
        Node.new!(%{
          tenant_id: @tenant_id,
          type: :company,
          source: :ares,
          attributes: %{name: "Test"},
          confidence: 0.95
        })

      {:ok, updated_graph} = Graph.append_node(graph, node)
      Events.broadcast_node_appended(updated_graph, node)

      assert_receive {:evidence_event, event}, 1000

      assert event.metadata.graph_version >= 1
      assert event.metadata.node_count >= 0
      assert event.metadata.relation_count >= 0
    end
  end
end
