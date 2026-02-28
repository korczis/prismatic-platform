defmodule IRPipeline.BlackboardAdapterTest do
  use ExUnit.Case, async: false

  alias IRPipeline.BlackboardAdapter
  alias IR.{Case, Node, Edge}
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  # Test frame for isolation
  @test_frame "ir_graphs_test"

  setup do
    # Clean up test frame before each test
    cleanup_test_frame()

    :ok
  end

  describe "store_graph/2" do
    test "stores IR graph with metadata" do
      ir_case = create_test_ir_case("test-case-1", :moderate, 15)

      metadata = %{
        domain: "email_intelligence",
        session_id: "session-123",
        tags: ["osint", "email"]
      }

      assert {:ok, graph_id} = BlackboardAdapter.store_graph(ir_case, metadata)
      assert is_binary(graph_id)
      assert String.starts_with?(graph_id, "graph-")
    end

    test "auto-computes complexity if not provided" do
      # Simple graph (5 nodes)
      simple_case = create_test_ir_case("simple-case", nil, 5)

      metadata = %{domain: "test"}

      assert {:ok, graph_id} = BlackboardAdapter.store_graph(simple_case, metadata)

      # Verify complexity was computed as :simple
      {:ok, metadata} = get_graph_metadata(graph_id)
      assert metadata["complexity"] == "simple"
    end

    test "stores complex graph correctly" do
      # Complex graph (50 nodes)
      complex_case = create_test_ir_case("complex-case", nil, 50)

      metadata = %{domain: "large_analysis"}

      assert {:ok, graph_id} = BlackboardAdapter.store_graph(complex_case, metadata)

      # Verify complexity was computed as :complex
      {:ok, metadata} = get_graph_metadata(graph_id)
      assert metadata["complexity"] == "complex"
    end

    test "enriches metadata with computed fields" do
      ir_case = create_test_ir_case("enriched-case", :moderate, 20)

      metadata = %{
        domain: "enrichment_test",
        session_id: "session-abc"
      }

      assert {:ok, graph_id} = BlackboardAdapter.store_graph(ir_case, metadata)

      {:ok, stored_metadata} = get_graph_metadata(graph_id)

      assert stored_metadata["graph_id"] == graph_id
      assert stored_metadata["complexity"] == "moderate"
      assert stored_metadata["node_count"] == 20
      assert stored_metadata["edge_count"] >= 19  # At least n-1 edges
      assert stored_metadata["stored_at"] != nil
    end
  end

  describe "get_graph/1" do
    test "retrieves stored IR graph" do
      ir_case = create_test_ir_case("retrieve-case", :moderate, 15)

      metadata = %{domain: "retrieval_test"}

      {:ok, graph_id} = BlackboardAdapter.store_graph(ir_case, metadata)

      assert {:ok, retrieved_case} = BlackboardAdapter.get_graph(graph_id)

      # Verify roundtrip
      assert retrieved_case.case_id == ir_case.case_id
      assert length(retrieved_case.nodes) == length(ir_case.nodes)
      assert length(retrieved_case.edges) == length(ir_case.edges)
    end

    test "returns not_found for non-existent graph" do
      assert {:error, :not_found} = BlackboardAdapter.get_graph("non-existent-graph-id")
    end

    test "preserves all node metadata" do
      ir_case = create_test_ir_case_with_metadata("metadata-case", :simple, 5)

      {:ok, graph_id} = BlackboardAdapter.store_graph(ir_case, %{domain: "metadata_test"})
      {:ok, retrieved_case} = BlackboardAdapter.get_graph(graph_id)

      # Check first node has preserved metadata
      original_node = Enum.at(ir_case.nodes, 0)
      retrieved_node = Enum.at(retrieved_case.nodes, 0)

      assert retrieved_node.description == original_node.description
      assert retrieved_node.tags == original_node.tags
      assert retrieved_node.guards == original_node.guards
    end
  end

  describe "query_by_complexity/1" do
    setup do
      # Create graphs of different complexities
      simple_case = create_test_ir_case("simple-query", :simple, 5)
      moderate_case1 = create_test_ir_case("moderate-query-1", :moderate, 15)
      moderate_case2 = create_test_ir_case("moderate-query-2", :moderate, 25)
      complex_case = create_test_ir_case("complex-query", :complex, 50)

      {:ok, _} = BlackboardAdapter.store_graph(simple_case, %{domain: "query_test"})
      {:ok, _} = BlackboardAdapter.store_graph(moderate_case1, %{domain: "query_test"})
      {:ok, _} = BlackboardAdapter.store_graph(moderate_case2, %{domain: "query_test"})
      {:ok, _} = BlackboardAdapter.store_graph(complex_case, %{domain: "query_test"})

      :ok
    end

    test "returns only moderate complexity graphs" do
      assert {:ok, moderate_graphs} = BlackboardAdapter.query_by_complexity(:moderate)

      assert length(moderate_graphs) == 2
      assert Enum.all?(moderate_graphs, fn graph ->
        node_count = length(graph.nodes)
        node_count > 10 and node_count <= 30
      end)
    end

    test "returns only simple complexity graphs" do
      assert {:ok, simple_graphs} = BlackboardAdapter.query_by_complexity(:simple)

      assert length(simple_graphs) == 1
      assert Enum.all?(simple_graphs, fn graph ->
        length(graph.nodes) <= 10
      end)
    end

    test "returns only complex complexity graphs" do
      assert {:ok, complex_graphs} = BlackboardAdapter.query_by_complexity(:complex)

      assert length(complex_graphs) == 1
      assert Enum.all?(complex_graphs, fn graph ->
        length(graph.nodes) > 30
      end)
    end

    test "returns empty list for complexity with no graphs" do
      # Clean up and create only simple graphs
      cleanup_test_frame()
      simple_case = create_test_ir_case("only-simple", :simple, 5)
      BlackboardAdapter.store_graph(simple_case, %{domain: "test"})

      assert {:ok, complex_graphs} = BlackboardAdapter.query_by_complexity(:complex)
      assert complex_graphs == []
    end
  end

  describe "query_by_domain/1" do
    setup do
      # Create graphs in different domains
      email_case1 = create_test_ir_case("email-1", :moderate, 15)
      email_case2 = create_test_ir_case("email-2", :moderate, 20)
      legal_case = create_test_ir_case("legal-1", :simple, 8)

      {:ok, _} = BlackboardAdapter.store_graph(email_case1, %{domain: "email_intelligence"})
      {:ok, _} = BlackboardAdapter.store_graph(email_case2, %{domain: "email_intelligence"})
      {:ok, _} = BlackboardAdapter.store_graph(legal_case, %{domain: "legal_analysis"})

      :ok
    end

    test "returns graphs from specific domain" do
      assert {:ok, email_graphs} = BlackboardAdapter.query_by_domain("email_intelligence")

      assert length(email_graphs) == 2
      assert Enum.all?(email_graphs, fn graph ->
        String.contains?(graph.case_id, "email")
      end)
    end

    test "returns empty list for non-existent domain" do
      assert {:ok, graphs} = BlackboardAdapter.query_by_domain("non_existent_domain")
      assert graphs == []
    end

    test "handles special characters in domain name" do
      special_case = create_test_ir_case("special-domain", :simple, 5)

      {:ok, _} = BlackboardAdapter.store_graph(special_case, %{
        domain: "special@domain#with$chars"
      })

      # Domain should be sanitized and queryable
      assert {:ok, graphs} = BlackboardAdapter.query_by_domain("special@domain#with$chars")
      assert length(graphs) == 1
    end
  end

  describe "query_by_node_count/2" do
    setup do
      # Create graphs with different node counts
      small_case = create_test_ir_case("small", :simple, 5)
      medium_case1 = create_test_ir_case("medium-1", :moderate, 15)
      medium_case2 = create_test_ir_case("medium-2", :moderate, 25)
      large_case = create_test_ir_case("large", :complex, 50)

      {:ok, _} = BlackboardAdapter.store_graph(small_case, %{domain: "node_count_test"})
      {:ok, _} = BlackboardAdapter.store_graph(medium_case1, %{domain: "node_count_test"})
      {:ok, _} = BlackboardAdapter.store_graph(medium_case2, %{domain: "node_count_test"})
      {:ok, _} = BlackboardAdapter.store_graph(large_case, %{domain: "node_count_test"})

      :ok
    end

    test "returns graphs within node count range" do
      # Query for medium-sized graphs (10-30 nodes)
      assert {:ok, graphs} = BlackboardAdapter.query_by_node_count(10, 30)

      assert length(graphs) == 2
      assert Enum.all?(graphs, fn graph ->
        node_count = length(graph.nodes)
        node_count >= 10 and node_count <= 30
      end)
    end

    test "returns graphs in exact range" do
      # Query for small graphs (0-10 nodes)
      assert {:ok, graphs} = BlackboardAdapter.query_by_node_count(0, 10)

      assert length(graphs) == 1
      assert Enum.all?(graphs, fn graph ->
        length(graph.nodes) <= 10
      end)
    end

    test "returns graphs in large range" do
      # Query for large graphs (40-100 nodes)
      assert {:ok, graphs} = BlackboardAdapter.query_by_node_count(40, 100)

      assert length(graphs) == 1
      assert Enum.all?(graphs, fn graph ->
        length(graph.nodes) >= 40
      end)
    end

    test "returns empty list for range with no matches" do
      # Query for very large graphs (200-300 nodes)
      assert {:ok, graphs} = BlackboardAdapter.query_by_node_count(200, 300)
      assert graphs == []
    end
  end

  describe "find_similar_graphs/2" do
    setup do
      # Create reference graph and similar/dissimilar graphs
      reference_case = create_test_ir_case("reference", :moderate, 20)
      similar_case1 = create_test_ir_case("similar-1", :moderate, 22)
      similar_case2 = create_test_ir_case("similar-2", :moderate, 18)
      dissimilar_case = create_test_ir_case("dissimilar", :complex, 50)

      {:ok, ref_id} = BlackboardAdapter.store_graph(reference_case, %{domain: "similarity_test"})
      {:ok, _} = BlackboardAdapter.store_graph(similar_case1, %{domain: "similarity_test"})
      {:ok, _} = BlackboardAdapter.store_graph(similar_case2, %{domain: "similarity_test"})
      {:ok, _} = BlackboardAdapter.store_graph(dissimilar_case, %{domain: "similarity_test"})

      {:ok, reference_case: reference_case, reference_id: ref_id}
    end

    test "finds similar graphs above threshold", %{reference_case: reference_case} do
      assert {:ok, similar_graphs} = BlackboardAdapter.find_similar_graphs(reference_case, 0.85)

      # Should find 2 similar graphs (reference is excluded)
      assert length(similar_graphs) >= 2

      # All should be moderate complexity
      assert Enum.all?(similar_graphs, fn graph ->
        node_count = length(graph.nodes)
        node_count > 10 and node_count <= 30
      end)
    end

    test "excludes dissimilar graphs", %{reference_case: reference_case} do
      assert {:ok, similar_graphs} = BlackboardAdapter.find_similar_graphs(reference_case, 0.90)

      # Should not include the 50-node complex graph
      assert Enum.all?(similar_graphs, fn graph ->
        length(graph.nodes) < 40
      end)
    end

    test "returns empty list for very high threshold", %{reference_case: reference_case} do
      assert {:ok, similar_graphs} = BlackboardAdapter.find_similar_graphs(reference_case, 0.99)

      # Very few (if any) graphs should match 99% similarity
      assert length(similar_graphs) <= 1
    end
  end

  describe "performance" do
    @tag :performance
    test "stores graph in <50ms" do
      ir_case = create_test_ir_case("perf-store", :moderate, 20)
      metadata = %{domain: "performance_test"}

      {duration_us, {:ok, _graph_id}} = :timer.tc(fn ->
        BlackboardAdapter.store_graph(ir_case, metadata)
      end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < 50, "Store operation took #{duration_ms}ms (target: <50ms)"
    end

    @tag :performance
    test "retrieves graph in <10ms" do
      ir_case = create_test_ir_case("perf-retrieve", :moderate, 20)
      {:ok, graph_id} = BlackboardAdapter.store_graph(ir_case, %{domain: "performance_test"})

      {duration_us, {:ok, _retrieved}} = :timer.tc(fn ->
        BlackboardAdapter.get_graph(graph_id)
      end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < 10, "Retrieve operation took #{duration_ms}ms (target: <10ms)"
    end

    @tag :performance
    test "queries by complexity in <20ms" do
      # Pre-populate with 10 moderate graphs
      for i <- 1..10 do
        ir_case = create_test_ir_case("perf-query-#{i}", :moderate, 15 + i)
        BlackboardAdapter.store_graph(ir_case, %{domain: "performance_test"})
      end

      {duration_us, {:ok, _graphs}} = :timer.tc(fn ->
        BlackboardAdapter.query_by_complexity(:moderate)
      end)

      duration_ms = div(duration_us, 1000)

      assert duration_ms < 20, "Query operation took #{duration_ms}ms (target: <20ms)"
    end
  end

  describe "concurrent operations" do
    @tag :concurrent
    test "handles concurrent stores without data loss" do
      # Create 20 concurrent store operations
      tasks = for i <- 1..20 do
        Task.async(fn ->
          ir_case = create_test_ir_case("concurrent-#{i}", :moderate, 15)
          BlackboardAdapter.store_graph(ir_case, %{domain: "concurrent_test"})
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn
        {:ok, _graph_id} -> true
        _ -> false
      end)

      # Verify all 20 graphs are retrievable
      {:ok, graphs} = BlackboardAdapter.query_by_complexity(:moderate)
      assert length(graphs) >= 20
    end

    @tag :concurrent
    test "handles concurrent queries safely" do
      # Pre-populate with graphs
      for i <- 1..5 do
        ir_case = create_test_ir_case("concurrent-query-#{i}", :moderate, 15)
        BlackboardAdapter.store_graph(ir_case, %{domain: "concurrent_query_test"})
      end

      # Run 10 concurrent queries
      tasks = for _i <- 1..10 do
        Task.async(fn ->
          BlackboardAdapter.query_by_complexity(:moderate)
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # All should succeed
      assert Enum.all?(results, fn
        {:ok, graphs} when is_list(graphs) -> true
        _ -> false
      end)

      # All should return same count
      counts = Enum.map(results, fn {:ok, graphs} -> length(graphs) end)
      assert Enum.uniq(counts) |> length() == 1
    end
  end

  # === Test Helpers ===

  defp create_test_ir_case(case_id, explicit_complexity, node_count) do
    nodes = for i <- 1..node_count do
      %Node{
        id: "node-#{i}",
        kind: :transform,
        name: "Node #{i}",
        op: "process",
        inputs: if(i == 1, do: [], else: ["artifact-#{i - 1}"]),
        outputs: [%{artifact: "artifact-#{i}", type: :json}],
        constraints: %{
          required: true,
          max_retries: 3,
          timeout_ms: 30_000
        },
        tags: []
      }
    end

    # Create chain of edges
    edges = for i <- 2..node_count do
      %Edge{
        from: "node-#{i - 1}",
        to: "node-#{i}",
        artifacts: ["artifact-#{i - 1}"],
        kind: :data
      }
    end

    %Case{
      case_id: case_id,
      version: "1.0.0",
      pilot_scenario: "test_scenario",
      created_at: DateTime.utc_now(),
      metadata: %{
        "test" => true,
        "complexity" => to_string(explicit_complexity || :auto)
      },
      nodes: nodes,
      edges: edges,
      outputs: ["artifact-#{node_count}"]
    }
  end

  defp create_test_ir_case_with_metadata(case_id, complexity, node_count) do
    ir_case = create_test_ir_case(case_id, complexity, node_count)

    # Add metadata to first node
    updated_nodes = case ir_case.nodes do
      [first_node | rest] ->
        enriched_node = %{first_node |
          description: "This is a test node with metadata",
          tags: ["test", "metadata", "enriched"],
          guards: ["guard_condition_1", "guard_condition_2"]
        }
        [enriched_node | rest]
      [] ->
        []
    end

    %{ir_case | nodes: updated_nodes}
  end

  defp get_graph_metadata(graph_id) do
    metadata_key = "ir:graphs:metadata:#{graph_id}"
    MCPClient.retrieve(metadata_key, frame: @test_frame)
  end

  defp cleanup_test_frame do
    # Note: This is a simplified cleanup for tests
    # In production, would use MCPClient.clear_frame or similar
    :ok
  end
end
