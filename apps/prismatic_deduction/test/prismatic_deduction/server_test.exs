defmodule PrismaticDeduction.ServerTest do
  use ExUnit.Case, async: false

  alias PrismaticDeduction.Server
  alias PrismaticDeduction.{Graph, Claim, Relation, Findings}

  setup do
    # Start a unique server for each test
    server_name = :"test_server_#{System.unique_integer([:positive])}"
    {:ok, pid} = Server.start_link(name: server_name)

    on_exit(fn ->
      if Process.alive?(pid) do
        GenServer.stop(pid)
      end
    end)

    {:ok, server: server_name}
  end

  describe "start_link/1" do
    test "starts server with default options" do
      name = :"server_default_#{System.unique_integer([:positive])}"
      assert {:ok, pid} = Server.start_link(name: name)
      assert Process.alive?(pid)
      GenServer.stop(pid)
    end

    test "starts server with custom options" do
      name = :"server_custom_#{System.unique_integer([:positive])}"

      assert {:ok, pid} =
               Server.start_link(
                 name: name,
                 default_rule_opts: [min_confidence: 0.8],
                 auto_persist: false
               )

      assert Process.alive?(pid)
      GenServer.stop(pid)
    end
  end

  describe "create_graph/3" do
    test "creates a new graph", %{server: server} do
      assert :ok = Server.create_graph(server, "test_graph_1")
    end

    test "returns error for duplicate graph", %{server: server} do
      Server.create_graph(server, "duplicate_graph")
      assert {:error, :already_exists} = Server.create_graph(server, "duplicate_graph")
    end

    test "creates graph with initial graph", %{server: server} do
      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      initial_graph = Graph.new() |> Graph.put_claim(claim)

      assert :ok = Server.create_graph(server, "graph_with_initial", initial_graph: initial_graph)
      assert {:ok, graph} = Server.get_graph(server, "graph_with_initial")
      assert Graph.claim_count(graph) == 1
    end
  end

  describe "delete_graph/2" do
    test "deletes existing graph", %{server: server} do
      Server.create_graph(server, "to_delete")
      assert :ok = Server.delete_graph(server, "to_delete")
      assert {:error, :not_found} = Server.get_graph(server, "to_delete")
    end

    test "returns error for non-existent graph", %{server: server} do
      assert {:error, :not_found} = Server.delete_graph(server, "nonexistent")
    end
  end

  describe "list_graphs/1" do
    test "lists all graphs", %{server: server} do
      Server.create_graph(server, "list_1")
      Server.create_graph(server, "list_2")

      assert {:ok, graph_ids} = Server.list_graphs(server)

      assert "list_1" in graph_ids
      assert "list_2" in graph_ids
    end

    test "returns empty list when no graphs", %{server: server} do
      assert {:ok, []} = Server.list_graphs(server)
    end
  end

  describe "get_graph/2" do
    test "gets existing graph", %{server: server} do
      Server.create_graph(server, "get_test")

      assert {:ok, graph} = Server.get_graph(server, "get_test")
      assert is_struct(graph, Graph)
    end

    test "returns error for non-existent graph", %{server: server} do
      assert {:error, :not_found} = Server.get_graph(server, "nonexistent")
    end
  end

  describe "add_claim/3" do
    test "adds claim to graph", %{server: server} do
      Server.create_graph(server, "claim_test")
      {:ok, claim} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      assert :ok = Server.add_claim(server, "claim_test", claim)

      {:ok, graph} = Server.get_graph(server, "claim_test")
      assert Graph.claim_count(graph) == 1
    end

    test "returns error for non-existent graph", %{server: server} do
      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})

      assert {:error, :not_found} = Server.add_claim(server, "nonexistent", claim)
    end
  end

  describe "add_relation/3" do
    test "adds relation to graph", %{server: server} do
      Server.create_graph(server, "relation_test")

      {:ok, claim1} = Claim.new(%{id: "c1", subject: :a, predicate: :p, object: 1})
      {:ok, claim2} = Claim.new(%{id: "c2", subject: :b, predicate: :p, object: 2})

      Server.add_claim(server, "relation_test", claim1)
      Server.add_claim(server, "relation_test", claim2)

      {:ok, relation} = Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.9})

      assert :ok = Server.add_relation(server, "relation_test", relation)

      {:ok, graph} = Server.get_graph(server, "relation_test")
      assert Graph.relation_count(graph) > 0
    end

    test "returns error for relation with non-existent claims", %{server: server} do
      Server.create_graph(server, "bad_relation")
      {:ok, relation} = Relation.new(%{from_id: "x", to_id: "y", type: :implies})

      assert {:error, :claim_not_found} = Server.add_relation(server, "bad_relation", relation)
    end
  end

  describe "run/3" do
    test "runs deduction rules on graph", %{server: server} do
      Server.create_graph(server, "run_test")

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      Server.add_claim(server, "run_test", claim)

      assert {:ok, findings} = Server.run(server, "run_test")
      assert is_struct(findings, Findings)
    end

    test "returns error for non-existent graph", %{server: server} do
      assert {:error, :not_found} = Server.run(server, "nonexistent")
    end

    test "accepts rule options", %{server: server} do
      Server.create_graph(server, "run_opts")

      assert {:ok, findings} = Server.run(server, "run_opts", min_confidence: 0.9)
      assert is_struct(findings, Findings)
    end
  end

  describe "get_findings/2" do
    test "gets latest findings", %{server: server} do
      Server.create_graph(server, "findings_test")
      Server.run(server, "findings_test")

      assert {:ok, findings} = Server.get_findings(server, "findings_test")
      assert is_struct(findings, Findings)
    end

    test "returns error for non-existent graph", %{server: server} do
      assert {:error, :not_found} = Server.get_findings(server, "nonexistent")
    end
  end

  describe "subscribe/2 and unsubscribe/2" do
    test "subscribes to graph notifications", %{server: server} do
      Server.create_graph(server, "subscribe_test")

      assert :ok = Server.subscribe(server, "subscribe_test")
    end

    test "unsubscribes from graph notifications", %{server: server} do
      Server.create_graph(server, "unsubscribe_test")
      Server.subscribe(server, "unsubscribe_test")

      assert :ok = Server.unsubscribe(server, "unsubscribe_test")
    end

    test "receives notifications after subscribing", %{server: server} do
      Server.create_graph(server, "notify_test")
      Server.subscribe(server, "notify_test")

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      Server.add_claim(server, "notify_test", claim)

      Server.run(server, "notify_test")

      # Should receive completion notification
      assert_receive {:deduction_complete, "notify_test", _summary}, 1000
    end
  end

  describe "stats/1" do
    test "returns server statistics", %{server: server} do
      stats = Server.stats(server)

      assert is_map(stats)
      assert Map.has_key?(stats, :graphs_created)
      assert Map.has_key?(stats, :claims_added)
      assert Map.has_key?(stats, :rules_run)
      assert Map.has_key?(stats, :active_graphs)
    end

    test "tracks statistics correctly", %{server: server} do
      Server.create_graph(server, "stats_test")

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      Server.add_claim(server, "stats_test", claim)

      Server.run(server, "stats_test")

      stats = Server.stats(server)

      assert stats.graphs_created >= 1
      assert stats.claims_added >= 1
      assert stats.rules_run >= 1
      assert stats.active_graphs >= 1
    end
  end

  describe "persist_graph/2 and load_graph/2" do
    test "persists and loads graph", %{server: server} do
      Server.create_graph(server, "persist_test")

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :p, object: 1})
      Server.add_claim(server, "persist_test", claim)

      assert :ok = Server.persist_graph(server, "persist_test")

      # Delete from memory
      Server.delete_graph(server, "persist_test")

      # Load back
      assert :ok = Server.load_graph(server, "persist_test")

      {:ok, graph} = Server.get_graph(server, "persist_test")
      assert Graph.claim_count(graph) == 1
    end

    test "returns error for persisting non-existent graph", %{server: server} do
      assert {:error, :not_found} = Server.persist_graph(server, "nonexistent")
    end

    test "returns error for loading non-existent graph", %{server: server} do
      assert {:error, :not_found} = Server.load_graph(server, "definitely_not_saved_graph")
    end
  end
end
