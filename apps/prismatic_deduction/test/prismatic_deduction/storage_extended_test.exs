defmodule PrismaticDeduction.StorageExtendedTest do
  @moduledoc """
  Extended tests for Storage module to achieve 100% coverage.

  Covers:
  - Compression/decompression tests
  - All query type branches
  - Storable/Queryable trait interface tests
  - External backend error handling
  - Custom adapter module support
  - Edge cases and error paths
  """
  use ExUnit.Case, async: false

  alias PrismaticDeduction.{Storage, Graph, Claim, Relation}

  setup do
    Storage.init()

    # Clean up test graphs
    case Storage.list_graphs() do
      {:ok, graph_ids} ->
        Enum.each(graph_ids, fn id ->
          if String.starts_with?(id, "test_ext_") do
            Storage.delete_graph(id)
          end
        end)

      _ ->
        :ok
    end

    :ok
  end

  describe "compression support" do
    test "saves and loads graph with compression enabled" do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25, confidence: 0.9})

      graph = Graph.new() |> Graph.put_claim(claim)
      graph_id = "test_ext_compressed"

      # Save with compression
      assert :ok = Storage.save_graph(graph_id, graph, compress: true)

      # Load with compression
      assert {:ok, loaded} = Storage.load_graph(graph_id, compress: true)
      assert Graph.claim_count(loaded) == 1

      Storage.delete_graph(graph_id)
    end

    test "compression with large graph" do
      claims =
        for i <- 1..50 do
          {:ok, claim} =
            Claim.new(%{
              id: "c#{i}",
              subject: :"entity_#{i}",
              predicate: :property,
              object: i * 100,
              confidence: 0.5 + i * 0.01
            })

          claim
        end

      graph = Enum.reduce(claims, Graph.new(), fn claim, g -> Graph.put_claim(g, claim) end)
      graph_id = "test_ext_large_compressed"

      assert :ok = Storage.save_graph(graph_id, graph, compress: true)
      assert {:ok, loaded} = Storage.load_graph(graph_id, compress: true)
      assert Graph.claim_count(loaded) == 50

      Storage.delete_graph(graph_id)
    end

    test "handles deserialization error gracefully" do
      # Save corrupted data directly to ETS
      Storage.init()

      :ets.insert(
        :prismatic_deduction_graphs,
        {"test_ext_corrupt", "invalid_binary", DateTime.utc_now()}
      )

      # Try to load - should fail gracefully
      assert {:error, {:deserialization_failed, _}} =
               Storage.load_graph("test_ext_corrupt")

      # Cleanup
      :ets.delete(:prismatic_deduction_graphs, "test_ext_corrupt")
    end
  end

  describe "query_claims/3 all branches" do
    setup do
      {:ok, claim1} =
        Claim.new(%{
          id: "c1",
          subject: :alice,
          predicate: :age,
          object: 25,
          confidence: 0.9,
          polarity: :pos,
          scope: {:scenario, :local}
        })

      {:ok, claim2} =
        Claim.new(%{
          id: "c2",
          subject: :alice,
          predicate: :name,
          object: "Alice",
          confidence: 0.5,
          polarity: :pos,
          scope: :global
        })

      {:ok, claim3} =
        Claim.new(%{
          id: "c3",
          subject: :bob,
          predicate: :age,
          object: 30,
          confidence: 0.3,
          polarity: :neg,
          scope: {:scenario, :local}
        })

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)
        |> Graph.put_claim(claim3)

      graph_id = "test_ext_query_claims"
      Storage.save_graph(graph_id, graph)

      on_exit(fn -> Storage.delete_graph(graph_id) end)

      {:ok, graph_id: graph_id}
    end

    test "query by subject", %{graph_id: graph_id} do
      assert {:ok, claims} = Storage.query_claims(graph_id, {:subject, :alice})
      assert length(claims) == 2
      assert Enum.all?(claims, fn c -> c.subject == :alice end)
    end

    test "query by confidence lte threshold", %{graph_id: graph_id} do
      assert {:ok, claims} = Storage.query_claims(graph_id, {:confidence, {:lte, 0.5}})
      assert length(claims) == 2
      assert Enum.all?(claims, fn c -> c.confidence <= 0.5 end)
    end

    test "query by polarity", %{graph_id: graph_id} do
      assert {:ok, claims} = Storage.query_claims(graph_id, {:polarity, :neg})
      assert length(claims) == 1
      assert hd(claims).polarity == :neg
    end

    test "query by scope", %{graph_id: graph_id} do
      assert {:ok, claims} = Storage.query_claims(graph_id, {:scope, {:scenario, :local}})
      assert length(claims) == 2
      assert Enum.all?(claims, fn c -> c.scope == {:scenario, :local} end)
    end

    test "query with unknown pattern returns empty list", %{graph_id: graph_id} do
      assert {:ok, claims} = Storage.query_claims(graph_id, {:unknown_query, :value})
      assert claims == []
    end

    test "query on non-existent graph returns error" do
      assert {:error, :not_found} = Storage.query_claims("non_existent_graph", :all)
    end
  end

  describe "query_relations/3 all branches" do
    setup do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :a, predicate: :val, object: 1})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :b, predicate: :val, object: 2})

      {:ok, claim3} =
        Claim.new(%{id: "c3", subject: :c, predicate: :val, object: 3})

      {:ok, rel1} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.8})

      {:ok, rel2} =
        Relation.new(%{from_id: "c2", to_id: "c3", type: :contradicts, weight: 0.3})

      {:ok, rel3} =
        Relation.new(%{from_id: "c1", to_id: "c3", type: :implies, weight: 0.6})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)
        |> Graph.put_claim(claim3)

      {:ok, graph} = Graph.put_relation(graph, rel1)
      {:ok, graph} = Graph.put_relation(graph, rel2)
      {:ok, graph} = Graph.put_relation(graph, rel3)

      graph_id = "test_ext_query_rels"
      Storage.save_graph(graph_id, graph)

      on_exit(fn -> Storage.delete_graph(graph_id) end)

      {:ok, graph_id: graph_id}
    end

    test "query by from claim_id", %{graph_id: graph_id} do
      assert {:ok, relations} = Storage.query_relations(graph_id, {:from, "c1"})
      assert length(relations) >= 1
    end

    test "query by to claim_id", %{graph_id: graph_id} do
      assert {:ok, relations} = Storage.query_relations(graph_id, {:to, "c3"})
      assert length(relations) >= 1
    end

    test "query by weight gte threshold", %{graph_id: graph_id} do
      assert {:ok, relations} = Storage.query_relations(graph_id, {:weight, {:gte, 0.5}})
      assert length(relations) >= 2
      assert Enum.all?(relations, fn r -> r.weight >= 0.5 end)
    end

    test "query by weight lte threshold", %{graph_id: graph_id} do
      assert {:ok, relations} = Storage.query_relations(graph_id, {:weight, {:lte, 0.5}})
      assert length(relations) >= 1
      assert Enum.all?(relations, fn r -> r.weight <= 0.5 end)
    end

    test "query with unknown pattern returns empty list", %{graph_id: graph_id} do
      assert {:ok, relations} = Storage.query_relations(graph_id, {:unknown_query, :value})
      assert relations == []
    end

    test "query on non-existent graph returns error" do
      assert {:error, :not_found} = Storage.query_relations("non_existent_graph", :all)
    end
  end

  describe "count_graph/3 all branches" do
    setup do
      {:ok, claim1} =
        Claim.new(%{id: "c1", subject: :a, predicate: :age, object: 25, confidence: 0.9})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :b, predicate: :name, object: "B", confidence: 0.5})

      {:ok, rel} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.7})

      graph =
        Graph.new()
        |> Graph.put_claim(claim1)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, rel)

      graph_id = "test_ext_count"
      Storage.save_graph(graph_id, graph)

      on_exit(fn -> Storage.delete_graph(graph_id) end)

      {:ok, graph_id: graph_id}
    end

    test "count relations", %{graph_id: graph_id} do
      assert {:ok, count} = Storage.count_graph(graph_id, :relations)
      assert count >= 1
    end

    test "count claims with filter", %{graph_id: graph_id} do
      assert {:ok, count} = Storage.count_graph(graph_id, {:claims, {:predicate, :age}})
      assert count == 1
    end

    test "count relations with filter", %{graph_id: graph_id} do
      assert {:ok, count} = Storage.count_graph(graph_id, {:relations, {:type, :implies}})
      assert count >= 1
    end

    test "unknown query returns 0", %{graph_id: graph_id} do
      assert {:ok, 0} = Storage.count_graph(graph_id, :unknown_query)
    end

    test "count on non-existent graph returns error" do
      assert {:error, :not_found} = Storage.count_graph("non_existent_graph", :claims)
    end
  end

  describe "Storable trait interface (get/put/delete)" do
    test "get/3 delegates to load_graph" do
      graph = Graph.new()
      graph_id = "test_ext_storable_get"
      Storage.save_graph(graph_id, graph)

      assert {:ok, _loaded} = Storage.get(:adapter, graph_id)

      Storage.delete_graph(graph_id)
    end

    test "put/4 delegates to save_graph" do
      graph = Graph.new()
      graph_id = "test_ext_storable_put"

      assert :ok = Storage.put(:adapter, graph_id, graph)
      assert {:ok, _} = Storage.load_graph(graph_id)

      Storage.delete_graph(graph_id)
    end

    test "delete/3 delegates to delete_graph" do
      graph = Graph.new()
      graph_id = "test_ext_storable_delete"
      Storage.save_graph(graph_id, graph)

      assert :ok = Storage.delete(:adapter, graph_id)
      assert {:error, :not_found} = Storage.load_graph(graph_id)
    end
  end

  describe "Queryable trait interface (query/count)" do
    setup do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :test, predicate: :val, object: 42})

      {:ok, claim2} =
        Claim.new(%{id: "c2", subject: :test, predicate: :val2, object: 43})

      {:ok, rel} =
        Relation.new(%{from_id: "c1", to_id: "c2", type: :implies, weight: 0.9})

      graph =
        Graph.new()
        |> Graph.put_claim(claim)
        |> Graph.put_claim(claim2)

      {:ok, graph} = Graph.put_relation(graph, rel)

      graph_id = "test_ext_queryable"
      Storage.save_graph(graph_id, graph)

      on_exit(fn -> Storage.delete_graph(graph_id) end)

      {:ok, graph_id: graph_id}
    end

    test "query/2 with :all returns list of graphs" do
      assert {:ok, graph_ids} = Storage.query(:adapter, :all)
      assert is_list(graph_ids)
    end

    test "query/2 with {:graph, id, query} queries claims", %{graph_id: graph_id} do
      assert {:ok, claims} = Storage.query(:adapter, {:graph, graph_id, :all})
      assert is_list(claims)
      assert length(claims) >= 1
    end

    test "query/2 with {:relations, id, query} queries relations", %{graph_id: graph_id} do
      assert {:ok, relations} = Storage.query(:adapter, {:relations, graph_id, :all})
      assert is_list(relations)
    end

    test "query/2 with unsupported query returns error" do
      assert {:error, :unsupported_query} = Storage.query(:adapter, {:unsupported, :query})
    end

    test "count/2 with :all counts all graphs" do
      assert {:ok, count} = Storage.count(:adapter, :all)
      assert is_integer(count)
      assert count >= 1
    end

    test "count/2 with {:graph, id, filter} counts claims", %{graph_id: graph_id} do
      assert {:ok, count} = Storage.count(:adapter, {:graph, graph_id, :claims})
      assert count >= 1
    end

    test "count/2 with unknown filter returns 0" do
      assert {:ok, 0} = Storage.count(:adapter, {:unknown, :filter})
    end
  end

  describe "external backend (placeholder)" do
    test "save_to_external returns error" do
      graph = Graph.new()
      graph_id = "test_ext_external"

      assert {:error, :external_backend_not_configured} =
               Storage.save_graph(graph_id, graph, adapter: :external)
    end

    test "load_from_external returns error" do
      assert {:error, :external_backend_not_configured} =
               Storage.load_graph("test_ext_external", adapter: :external)
    end

    test "delete_from_external returns error" do
      assert {:error, :external_backend_not_configured} =
               Storage.delete_graph("test_ext_external", adapter: :external)
    end

    test "list_from_external returns error" do
      assert {:error, :external_backend_not_configured} =
               Storage.list_graphs(adapter: :external)
    end
  end

  describe "custom adapter module" do
    defmodule MockAdapter do
      def put(key, _serialized, _opts), do: {:ok, key}

      def get(_key, _opts),
        do:
          {:ok,
           :erlang.term_to_binary(%{
             claims: [],
             edges_out: %{},
             edges_in: %{},
             index: %{},
             version: "1.0.0"
           })}

      def delete(_key, _opts), do: :ok
      def list_keys(_opts), do: {:ok, ["mock_graph_1", "mock_graph_2"]}
      def exists?(_key, _opts), do: true
    end

    test "save_graph with custom adapter module" do
      graph = Graph.new()
      assert {:ok, _} = Storage.save_graph("test_custom", graph, adapter: MockAdapter)
    end

    test "load_graph with custom adapter module" do
      assert {:ok, _graph} = Storage.load_graph("test_custom", adapter: MockAdapter)
    end

    test "delete_graph with custom adapter module" do
      assert :ok = Storage.delete_graph("test_custom", adapter: MockAdapter)
    end

    test "list_graphs with custom adapter module" do
      assert {:ok, keys} = Storage.list_graphs(adapter: MockAdapter)
      assert "mock_graph_1" in keys
    end

    test "graph_exists? with custom adapter module" do
      assert Storage.graph_exists?("test_custom", adapter: MockAdapter) == true
    end
  end

  describe "file backend edge cases" do
    test "list_graphs with non-existent directory" do
      assert {:ok, []} =
               Storage.list_graphs(adapter: :file, namespace: "non_existent_namespace_xyz")
    end

    test "delete_from_file for non-existent file returns ok" do
      assert :ok =
               Storage.delete_graph("non_existent_file_graph",
                 adapter: :file,
                 namespace: "test_ns"
               )
    end

    test "graph_file_path sanitizes special characters" do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :test, predicate: :val, object: 1})

      graph = Graph.new() |> Graph.put_claim(claim)

      # ID with special characters
      graph_id = "test/../special<>chars"

      # Should sanitize the ID
      assert :ok = Storage.save_graph(graph_id, graph, adapter: :file, namespace: "test_sanitize")
      assert {:ok, _} = Storage.load_graph(graph_id, adapter: :file, namespace: "test_sanitize")

      Storage.delete_graph(graph_id, adapter: :file, namespace: "test_sanitize")
    end

    test "graph_exists? with file adapter" do
      {:ok, claim} =
        Claim.new(%{id: "c1", subject: :test, predicate: :val, object: 1})

      graph = Graph.new() |> Graph.put_claim(claim)
      graph_id = "test_ext_exists_file"

      Storage.save_graph(graph_id, graph, adapter: :file, namespace: "test_exists")
      assert Storage.graph_exists?(graph_id, adapter: :file, namespace: "test_exists") == true

      assert Storage.graph_exists?("non_existent", adapter: :file, namespace: "test_exists") ==
               false

      Storage.delete_graph(graph_id, adapter: :file, namespace: "test_exists")
    end
  end

  describe "graph_exists? edge cases" do
    test "returns false for non-atom adapter value" do
      # Non-atom adapters should return false (fallback case)
      assert Storage.graph_exists?("test", adapter: {"not", "an", "atom"}) == false
    end

    test "returns false for integer adapter value" do
      # Integer adapter should return false (fallback case)
      assert Storage.graph_exists?("test", adapter: 12345) == false
    end
  end
end
