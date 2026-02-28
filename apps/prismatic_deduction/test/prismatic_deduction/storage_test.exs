defmodule PrismaticDeduction.StorageTest do
  use ExUnit.Case, async: false

  alias PrismaticDeduction.{Storage, Graph, Claim, Relation}

  setup do
    # Initialize storage before each test
    Storage.init()

    # Clean up any existing test graphs
    case Storage.list_graphs() do
      {:ok, graph_ids} ->
        Enum.each(graph_ids, fn id ->
          if String.starts_with?(id, "test_") do
            Storage.delete_graph(id)
          end
        end)

      _ ->
        :ok
    end

    :ok
  end

  describe "init/0" do
    test "initializes storage successfully" do
      assert :ok = Storage.init()
    end
  end

  describe "save_graph/3 and load_graph/2" do
    test "saves and loads an empty graph" do
      graph = Graph.new()
      graph_id = "test_empty_graph"

      assert :ok = Storage.save_graph(graph_id, graph)
      assert {:ok, loaded_graph} = Storage.load_graph(graph_id)

      assert Graph.claim_count(loaded_graph) == 0
      assert Graph.relation_count(loaded_graph) == 0

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "saves and loads a graph with claims" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25, confidence: 0.9})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30, confidence: 0.8})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      graph_id = "test_graph_with_claims"

      assert :ok = Storage.save_graph(graph_id, graph)
      assert {:ok, loaded_graph} = Storage.load_graph(graph_id)

      assert Graph.claim_count(loaded_graph) == 2
      assert {:ok, _} = Graph.get_claim(loaded_graph, "c1")
      assert {:ok, _} = Graph.get_claim(loaded_graph, "c2")

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "saves and loads a graph with relations" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

      {:ok, relation} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph = Graph.new() |> Graph.put_claim(claim1) |> Graph.put_claim(claim2)
      {:ok, graph} = Graph.put_relation(graph, relation)

      graph_id = "test_graph_with_relations"

      assert :ok = Storage.save_graph(graph_id, graph)
      assert {:ok, loaded_graph} = Storage.load_graph(graph_id)

      assert Graph.relation_count(loaded_graph) > 0

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "returns error for non-existent graph" do
      assert {:error, :not_found} = Storage.load_graph("non_existent_graph")
    end
  end

  describe "delete_graph/2" do
    test "deletes an existing graph" do
      graph = Graph.new()
      graph_id = "test_delete_graph"

      Storage.save_graph(graph_id, graph)
      assert :ok = Storage.delete_graph(graph_id)
      assert {:error, :not_found} = Storage.load_graph(graph_id)
    end

    test "returns ok for non-existent graph" do
      assert :ok = Storage.delete_graph("non_existent_for_delete")
    end
  end

  describe "list_graphs/1" do
    test "lists all saved graphs" do
      graph = Graph.new()
      Storage.save_graph("test_list_1", graph)
      Storage.save_graph("test_list_2", graph)

      assert {:ok, graph_ids} = Storage.list_graphs()

      assert "test_list_1" in graph_ids
      assert "test_list_2" in graph_ids

      # Cleanup
      Storage.delete_graph("test_list_1")
      Storage.delete_graph("test_list_2")
    end

    test "returns empty list when no graphs" do
      # Clean all test graphs first
      {:ok, ids} = Storage.list_graphs()

      Enum.each(ids, fn id ->
        if String.starts_with?(id, "test_") do
          Storage.delete_graph(id)
        end
      end)

      {:ok, remaining} = Storage.list_graphs()
      test_graphs = Enum.filter(remaining, &String.starts_with?(&1, "test_"))
      assert test_graphs == []
    end
  end

  describe "graph_exists?/2" do
    test "returns true for existing graph" do
      graph = Graph.new()
      graph_id = "test_exists_graph"

      Storage.save_graph(graph_id, graph)
      assert Storage.graph_exists?(graph_id) == true

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "returns false for non-existent graph" do
      assert Storage.graph_exists?("definitely_not_exists") == false
    end
  end

  describe "query_claims/3" do
    test "queries all claims" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :name, object: "Bob"})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      graph_id = "test_query_claims"
      Storage.save_graph(graph_id, graph)

      assert {:ok, claims} = Storage.query_claims(graph_id, :all)
      assert length(claims) == 2

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "queries claims by predicate" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :name, object: "Bob"})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      graph_id = "test_query_predicate"
      Storage.save_graph(graph_id, graph)

      assert {:ok, claims} = Storage.query_claims(graph_id, {:predicate, :age})
      assert length(claims) == 1
      assert hd(claims).predicate == :age

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "queries claims by confidence threshold" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25, confidence: 0.9})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30, confidence: 0.5})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      graph_id = "test_query_confidence"
      Storage.save_graph(graph_id, graph)

      assert {:ok, claims} = Storage.query_claims(graph_id, {:confidence, {:gte, 0.8}})
      assert length(claims) == 1
      assert hd(claims).confidence >= 0.8

      # Cleanup
      Storage.delete_graph(graph_id)
    end
  end

  describe "query_relations/3" do
    test "queries all relations" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

      {:ok, relation} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph = Graph.new() |> Graph.put_claim(claim1) |> Graph.put_claim(claim2)
      {:ok, graph} = Graph.put_relation(graph, relation)

      graph_id = "test_query_relations"
      Storage.save_graph(graph_id, graph)

      assert {:ok, relations} = Storage.query_relations(graph_id, :all)
      assert length(relations) > 0

      # Cleanup
      Storage.delete_graph(graph_id)
    end

    test "queries relations by type" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

      {:ok, relation} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      graph = Graph.new() |> Graph.put_claim(claim1) |> Graph.put_claim(claim2)
      {:ok, graph} = Graph.put_relation(graph, relation)

      graph_id = "test_query_relation_type"
      Storage.save_graph(graph_id, graph)

      assert {:ok, relations} = Storage.query_relations(graph_id, {:type, :implies})
      assert Enum.all?(relations, fn r -> r.type == :implies end)

      # Cleanup
      Storage.delete_graph(graph_id)
    end
  end

  describe "count_graph/3" do
    test "counts claims in graph" do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :bob, predicate: :age, object: 30})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      graph_id = "test_count_graph"
      Storage.save_graph(graph_id, graph)

      assert {:ok, 2} = Storage.count_graph(graph_id, :claims)

      # Cleanup
      Storage.delete_graph(graph_id)
    end
  end

  describe "file backend" do
    test "saves and loads graph using file backend" do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :test, predicate: :value, object: 42})

      graph = Graph.new() |> Graph.put_claim(claim)
      graph_id = "test_file_backend"

      assert :ok = Storage.save_graph(graph_id, graph, adapter: :file, namespace: "test")
      assert {:ok, loaded_graph} = Storage.load_graph(graph_id, adapter: :file, namespace: "test")

      assert Graph.claim_count(loaded_graph) == 1

      # Cleanup
      Storage.delete_graph(graph_id, adapter: :file, namespace: "test")
    end
  end
end
