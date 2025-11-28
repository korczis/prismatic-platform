defmodule Prismatic.Mycelium.EpistemicGraph.MemoryStoreTest do
  use ExUnit.Case, async: false
  # Note: doctest disabled - MemoryStore has illustrative examples
  # doctest Prismatic.Mycelium.EpistemicGraph.MemoryStore

  alias Prismatic.Mycelium.EpistemicGraph.MemoryStore
  alias Prismatic.Mycelium.EpistemicGraph.Edge

  setup do
    # Initialize tables before each test
    MemoryStore.init()
    # Clear all data to ensure clean state
    MemoryStore.clear()
    :ok
  end

  describe "init/0 and clear/0" do
    test "initializes all required ETS tables" do
      assert :ok = MemoryStore.init()

      # Verify tables exist
      assert :ets.whereis(:epistemic_nodes) != :undefined
      assert :ets.whereis(:epistemic_edges) != :undefined
      assert :ets.whereis(:epistemic_nodes_by_type) != :undefined
      assert :ets.whereis(:epistemic_nodes_by_source) != :undefined
      assert :ets.whereis(:epistemic_edges_from) != :undefined
      assert :ets.whereis(:epistemic_edges_to) != :undefined
    end

    test "init is idempotent" do
      assert :ok = MemoryStore.init()
      assert :ok = MemoryStore.init()
      assert :ok = MemoryStore.init()
    end

    test "clear removes all data from tables" do
      {:ok, _node1} = MemoryStore.insert_node(:belief, %{claim: "test1"})
      {:ok, _node2} = MemoryStore.insert_node(:observation, %{data: "test2"})

      {:ok, nodes} = MemoryStore.list_nodes()
      assert length(nodes) == 2

      assert :ok = MemoryStore.clear()

      {:ok, nodes} = MemoryStore.list_nodes()
      assert Enum.empty?(nodes)
    end
  end

  describe "insert_node/3" do
    test "inserts a valid belief node" do
      content = %{claim: "Database is healthy"}

      assert {:ok, node} = MemoryStore.insert_node(:belief, content, confidence: 0.95)
      assert node.type == :belief
      assert node.content == content
      assert node.confidence == 0.95
      assert is_binary(node.id)
    end

    test "inserts a valid observation node" do
      content = %{sensor: "temp_1", value: 23.5}

      assert {:ok, node} =
               MemoryStore.insert_node(:observation, content, source: :agent, entropy: 0.1)

      assert node.type == :observation
      assert node.source == :agent
      assert node.entropy == 0.1
    end

    test "inserts multiple nodes with unique IDs" do
      {:ok, node1} = MemoryStore.insert_node(:belief, %{claim: "test1"})
      {:ok, node2} = MemoryStore.insert_node(:belief, %{claim: "test2"})

      assert node1.id != node2.id
    end

    test "rejects invalid node type" do
      assert {:error, _changeset} = MemoryStore.insert_node(:invalid, %{})
    end

    test "rejects invalid confidence" do
      assert {:error, _changeset} = MemoryStore.insert_node(:belief, %{}, confidence: 1.5)
    end
  end

  describe "get_node/1" do
    test "retrieves existing node by ID" do
      {:ok, inserted} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.9)

      assert {:ok, retrieved} = MemoryStore.get_node(inserted.id)
      assert retrieved.id == inserted.id
      assert retrieved.type == :belief
      assert retrieved.confidence == 0.9
    end

    test "returns error for non-existent node" do
      non_existent_id = Ecto.UUID.generate()
      assert {:error, :not_found} = MemoryStore.get_node(non_existent_id)
    end
  end

  describe "list_nodes/1" do
    setup do
      {:ok, belief1} = MemoryStore.insert_node(:belief, %{claim: "b1"}, confidence: 0.9)
      {:ok, belief2} = MemoryStore.insert_node(:belief, %{claim: "b2"}, confidence: 0.7)
      {:ok, obs1} = MemoryStore.insert_node(:observation, %{data: "o1"}, source: :agent)
      {:ok, obs2} = MemoryStore.insert_node(:observation, %{data: "o2"}, source: :system)

      {:ok, nodes: %{belief1: belief1, belief2: belief2, obs1: obs1, obs2: obs2}}
    end

    test "lists all nodes with no filters" do
      {:ok, nodes} = MemoryStore.list_nodes()
      assert length(nodes) == 4
    end

    test "filters nodes by type", %{nodes: nodes} do
      {:ok, beliefs} = MemoryStore.list_nodes(%{type: :belief})
      assert length(beliefs) == 2
      assert Enum.all?(beliefs, fn n -> n.type == :belief end)

      {:ok, observations} = MemoryStore.list_nodes(%{type: :observation})
      assert length(observations) == 2
      assert Enum.all?(observations, fn n -> n.type == :observation end)
    end

    test "filters nodes by source", %{nodes: nodes} do
      {:ok, agent_nodes} = MemoryStore.list_nodes(%{source: :agent})
      assert length(agent_nodes) == 1
      assert hd(agent_nodes).source == :agent

      {:ok, system_nodes} = MemoryStore.list_nodes(%{source: :system})
      assert length(system_nodes) == 1
      assert hd(system_nodes).source == :system
    end

    test "filters nodes by minimum confidence", %{nodes: _nodes} do
      {:ok, high_conf} = MemoryStore.list_nodes(%{min_confidence: 0.8})
      assert length(high_conf) == 1
      assert hd(high_conf).confidence >= 0.8
    end

    test "filters nodes by maximum entropy" do
      {:ok, _low_entropy} =
        MemoryStore.insert_node(:hypothesis, %{hyp: "test"}, entropy: 0.2, confidence: 0.6)

      {:ok, _high_entropy} =
        MemoryStore.insert_node(:hypothesis, %{hyp: "test2"}, entropy: 0.8, confidence: 0.6)

      {:ok, filtered} = MemoryStore.list_nodes(%{max_entropy: 0.5})
      assert length(filtered) > 0
      assert Enum.all?(filtered, fn n -> n.entropy <= 0.5 end)
    end

    test "filters nodes by context" do
      {:ok, _ctx1} = MemoryStore.insert_node(:action, %{act: "a1"}, context: "case-123")
      {:ok, _ctx2} = MemoryStore.insert_node(:action, %{act: "a2"}, context: "case-123")
      {:ok, _ctx3} = MemoryStore.insert_node(:action, %{act: "a3"}, context: "case-456")

      {:ok, case123_nodes} = MemoryStore.list_nodes(%{context: "case-123"})
      assert length(case123_nodes) == 2
      assert Enum.all?(case123_nodes, fn n -> n.context == "case-123" end)
    end

    test "filters nodes by timestamp" do
      past = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -3600, :second)
      _future = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 3600, :second)

      {:ok, _old} = MemoryStore.insert_node(:belief, %{claim: "old"}, timestamp: past)
      {:ok, _new} = MemoryStore.insert_node(:belief, %{claim: "new"})

      {:ok, recent} =
        MemoryStore.list_nodes(%{
          since: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -60, :second)
        })

      assert length(recent) >= 1
    end

    test "combines multiple filters" do
      {:ok, nodes} =
        MemoryStore.list_nodes(%{
          type: :belief,
          min_confidence: 0.8
        })

      assert length(nodes) >= 1
      assert Enum.all?(nodes, fn n -> n.type == :belief and n.confidence >= 0.8 end)
    end
  end

  describe "link_nodes/5" do
    setup do
      {:ok, obs} = MemoryStore.insert_node(:observation, %{data: "sensor reading"})
      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "system healthy"})
      {:ok, nodes: %{obs: obs, belief: belief}}
    end

    test "creates a supporting edge between nodes", %{nodes: %{obs: obs, belief: belief}} do
      assert {:ok, edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.9)
      assert edge.from == obs.id
      assert edge.to == belief.id
      assert edge.relation == :supports
      assert edge.weight == 0.9
    end

    test "creates edge with metadata", %{nodes: %{obs: obs, belief: belief}} do
      metadata = %{context: "investigation_123"}

      assert {:ok, edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports, 0.8, metadata)
      assert edge.metadata == metadata
    end

    test "creates different relation types", %{nodes: %{obs: obs, belief: belief}} do
      assert {:ok, _edge} = MemoryStore.link_nodes(obs.id, belief.id, :supports)
      assert {:ok, _edge} = MemoryStore.link_nodes(belief.id, obs.id, :derives)
    end

    test "rejects edge from non-existent node", %{nodes: %{belief: belief}} do
      fake_id = Ecto.UUID.generate()
      assert {:error, :node_not_found} = MemoryStore.link_nodes(fake_id, belief.id, :supports)
    end

    test "rejects edge to non-existent node", %{nodes: %{obs: obs}} do
      fake_id = Ecto.UUID.generate()
      assert {:error, :node_not_found} = MemoryStore.link_nodes(obs.id, fake_id, :supports)
    end

    test "rejects self-loop", %{nodes: %{obs: obs}} do
      assert {:error, _changeset} = MemoryStore.link_nodes(obs.id, obs.id, :supports)
    end
  end

  describe "get_edges/1" do
    setup do
      {:ok, n1} = MemoryStore.insert_node(:observation, %{data: "o1"})
      {:ok, n2} = MemoryStore.insert_node(:belief, %{claim: "b1"})
      {:ok, n3} = MemoryStore.insert_node(:hypothesis, %{hyp: "h1"})

      {:ok, e1} = MemoryStore.link_nodes(n1.id, n2.id, :supports, 0.9)
      {:ok, e2} = MemoryStore.link_nodes(n2.id, n3.id, :derives, 0.8)
      {:ok, e3} = MemoryStore.link_nodes(n3.id, n1.id, :observes, 0.7)

      {:ok, nodes: %{n1: n1, n2: n2, n3: n3}, edges: %{e1: e1, e2: e2, e3: e3}}
    end

    test "retrieves all edges for a node", %{nodes: %{n2: n2}} do
      {:ok, edges} = MemoryStore.get_edges(n2.id)
      assert length(edges) == 2
    end

    test "retrieves outgoing edges", %{nodes: %{n1: n1}, edges: %{e1: e1}} do
      {:ok, edges} = MemoryStore.get_edges(n1.id)
      outgoing = Enum.filter(edges, fn e -> e.from == n1.id end)
      assert length(outgoing) == 1
      assert hd(outgoing).to == e1.to
    end

    test "retrieves incoming edges", %{nodes: %{n3: n3}, edges: %{e2: e2}} do
      {:ok, edges} = MemoryStore.get_edges(n3.id)
      incoming = Enum.filter(edges, fn e -> e.to == n3.id end)
      assert length(incoming) == 1
      assert hd(incoming).from == e2.from
    end

    test "returns empty list for node with no edges" do
      {:ok, isolated} = MemoryStore.insert_node(:action, %{act: "isolated"})
      {:ok, edges} = MemoryStore.get_edges(isolated.id)
      assert edges == []
    end
  end

  describe "delete_node/1" do
    setup do
      {:ok, n1} = MemoryStore.insert_node(:observation, %{data: "o1"})
      {:ok, n2} = MemoryStore.insert_node(:belief, %{claim: "b1"})
      {:ok, _edge} = MemoryStore.link_nodes(n1.id, n2.id, :supports)

      {:ok, nodes: %{n1: n1, n2: n2}}
    end

    test "deletes a node successfully", %{nodes: %{n1: n1}} do
      assert :ok = MemoryStore.delete_node(n1.id)
      assert {:error, :not_found} = MemoryStore.get_node(n1.id)
    end

    test "deletes all connected edges", %{nodes: %{n1: n1, n2: n2}} do
      # n1 has 1 outgoing edge to n2
      {:ok, edges_before} = MemoryStore.get_edges(n2.id)
      assert length(edges_before) == 1

      assert :ok = MemoryStore.delete_node(n1.id)

      # After deleting n1, n2 should have no edges
      {:ok, edges_after} = MemoryStore.get_edges(n2.id)
      assert edges_after == []
    end

    test "returns error for non-existent node" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = MemoryStore.delete_node(fake_id)
    end
  end

  describe "update_confidence/2" do
    test "updates confidence of existing node" do
      {:ok, node} = MemoryStore.insert_node(:belief, %{claim: "test"}, confidence: 0.5)

      assert {:ok, updated} = MemoryStore.update_confidence(node.id, 0.95)
      assert updated.confidence == 0.95
      assert updated.revision == 2

      # Verify persistence
      {:ok, retrieved} = MemoryStore.get_node(node.id)
      assert retrieved.confidence == 0.95
    end

    test "rejects invalid confidence" do
      {:ok, node} = MemoryStore.insert_node(:belief, %{claim: "test"})

      assert {:error, _changeset} = MemoryStore.update_confidence(node.id, 1.5)
    end

    test "returns error for non-existent node" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = MemoryStore.update_confidence(fake_id, 0.9)
    end
  end

  describe "stats/0" do
    test "returns accurate statistics" do
      {:ok, b1} = MemoryStore.insert_node(:belief, %{claim: "b1"})
      {:ok, b2} = MemoryStore.insert_node(:belief, %{claim: "b2"})
      {:ok, o1} = MemoryStore.insert_node(:observation, %{data: "o1"})

      {:ok, _e1} = MemoryStore.link_nodes(o1.id, b1.id, :supports)
      {:ok, _e2} = MemoryStore.link_nodes(o1.id, b2.id, :supports)
      {:ok, _e3} = MemoryStore.link_nodes(b1.id, b2.id, :derives)

      stats = MemoryStore.stats()

      assert stats.node_count == 3
      assert stats.edge_count == 3
      assert stats.nodes_by_type[:belief] == 2
      assert stats.nodes_by_type[:observation] == 1
      assert stats.edges_by_relation[:supports] == 2
      assert stats.edges_by_relation[:derives] == 1
    end

    test "returns zeros for empty graph" do
      stats = MemoryStore.stats()

      assert stats.node_count == 0
      assert stats.edge_count == 0
      assert stats.nodes_by_type == %{}
      assert stats.edges_by_relation == %{}
    end
  end

  describe "complex graph operations" do
    test "builds multi-level evidence chain" do
      # Raw observation
      {:ok, obs} = MemoryStore.insert_node(:observation, %{sensor: "temp", value: 85})

      # Interpreted observation
      {:ok, interp} =
        MemoryStore.insert_node(:observation, %{interpretation: "high temperature"})

      {:ok, _} = MemoryStore.link_nodes(obs.id, interp.id, :derives)

      # Hypothesis based on interpretation
      {:ok, hyp} = MemoryStore.insert_node(:hypothesis, %{hyp: "cooling system failing"})
      {:ok, _} = MemoryStore.link_nodes(interp.id, hyp.id, :supports, 0.8)

      # Action recommendation
      {:ok, action} = MemoryStore.insert_node(:action, %{action: "inspect cooling system"})
      {:ok, _} = MemoryStore.link_nodes(hyp.id, action.id, :explains)

      # Verify chain
      {:ok, obs_edges} = MemoryStore.get_edges(obs.id)
      {:ok, interp_edges} = MemoryStore.get_edges(interp.id)
      {:ok, hyp_edges} = MemoryStore.get_edges(hyp.id)

      assert length(obs_edges) == 1
      assert length(interp_edges) == 2
      assert length(hyp_edges) == 2
    end

    test "handles contradictory evidence" do
      {:ok, belief} = MemoryStore.insert_node(:belief, %{claim: "system stable"})

      {:ok, support} = MemoryStore.insert_node(:observation, %{metric: "uptime", value: "99.9%"})

      {:ok, contradict} =
        MemoryStore.insert_node(:observation, %{metric: "errors", value: "increasing"})

      {:ok, support_edge} = MemoryStore.link_nodes(support.id, belief.id, :supports, 0.9)

      {:ok, contradict_edge} =
        MemoryStore.link_nodes(contradict.id, belief.id, :contradicts, 0.7)

      assert support_edge.relation == :supports
      assert contradict_edge.relation == :contradicts

      {:ok, edges} = MemoryStore.get_edges(belief.id)
      assert length(edges) == 2

      supporting = Enum.filter(edges, &Edge.supports?/1)
      contradicting = Enum.filter(edges, &Edge.contradicts?/1)

      assert length(supporting) == 1
      assert length(contradicting) == 1
    end

    test "handles large graph efficiently" do
      # Insert 100 nodes
      node_ids =
        Enum.map(1..100, fn i ->
          {:ok, node} = MemoryStore.insert_node(:belief, %{id: i})
          node.id
        end)

      # Create 200 edges
      Enum.each(1..200, fn _ ->
        from_id = Enum.random(node_ids)
        to_id = Enum.random(node_ids)

        if from_id != to_id do
          MemoryStore.link_nodes(from_id, to_id, :supports, 0.5)
        end
      end)

      stats = MemoryStore.stats()
      assert stats.node_count == 100
      assert stats.edge_count > 0

      # Query should still be fast
      {:ok, nodes} = MemoryStore.list_nodes()
      assert length(nodes) == 100
    end
  end
end
