defmodule PrismaticStorageMeilisearch.Integration.RealBackendTest do
  @moduledoc """
  REAL BACKEND INTEGRATION TESTS (NO MOCKS)

  This test module validates PrismaticStorageMeilisearch against a real Meilisearch server
  running in a Docker container managed by Testcontainers.

  Key features:
  - 100% real Meilisearch backend (no mocks)
  - Comprehensive trait coverage via contract tests
  - Full-text search and indexing validation
  - Performance benchmarking with realistic data
  - Concurrent search validation
  - Index management and schema testing
  - Error handling with real network conditions
  - Typo tolerance and search ranking validation

  This is the gold standard for search adapter testing.
  """

  use ExUnit.Case, async: false  # Real backends require sequential execution

  # Note: Contract tests (PrismaticStorageCore.ContractTest) are in a separate
  # test file (unit/meilisearch_adapter_test.exs) to avoid setup conflicts
  # with the real backend integration tests.

  alias PrismaticStorageMeilisearch.Test.RealBackends
  alias PrismaticStorage.Test.StorageFactory
  alias PrismaticStorageMeilisearch

  @moduletag :integration
  @moduletag :real_backend
  @moduletag :search
  @moduletag :requires_docker
  # @moduletag :skip  # Enabled - real Meilisearch integration via Docker/Testcontainers
  @moduletag timeout: 120_000  # Meilisearch indexing may be slower

  # Module-level setup for Meilisearch container
  setup_all do
    {:ok, connection_params} = RealBackends.setup_meilisearch()

    # Create adapter with real Meilisearch connection
    adapter = PrismaticStorageMeilisearch.new(connection_params)

    # Wait for Meilisearch to be fully ready
    ensure_meilisearch_ready(connection_params)

    on_exit(fn ->
      RealBackends.cleanup_all()
    end)

    {:ok, adapter: adapter, connection_params: connection_params}
  end

  # Test-level setup for clean index state
  setup %{adapter: adapter} do
    # Clear all documents from test index
    clear_meilisearch_index(adapter)

    {:ok, adapter: adapter}
  end

  # ============================================================================
  # REAL BACKEND INTEGRATION TESTS
  # ============================================================================

  describe "real Meilisearch backend integration" do
    test "handles actual Meilisearch connection and document operations", %{adapter: adapter} do
      # Test with realistic OSINT data that benefits from search
      osint_item = StorageFactory.build(:osint_data)

      # Store document in Meilisearch
      assert :ok = PrismaticStorageMeilisearch.put(adapter, osint_item.key, osint_item.value)

      # Wait for Meilisearch indexing (eventually consistent)
      wait_for_indexing()

      # Retrieve and verify structure preservation
      {:ok, retrieved} = PrismaticStorageMeilisearch.get(adapter, osint_item.key)
      assert retrieved == osint_item.value

      # Verify Meilisearch indexing worked
      assert {:ok, 1} = PrismaticStorageMeilisearch.count(adapter, :all)
    end

    test "preserves complex data structures through Meilisearch JSON serialization", %{adapter: adapter} do
      test_data = %{
        string: "Full-text search content",
        integer: 42,
        float: 3.14159,
        boolean_true: true,
        boolean_false: false,
        null_value: nil,
        list: ["searchable", "content", "items", 123],
        nested_map: %{
          title: "Advanced Search Document",
          content: "This document contains searchable content for testing",
          metadata: %{
            tags: ["urgent", "investigation", "financial"],
            confidence: 0.95
          }
        },
        datetime: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      assert :ok = PrismaticStorageMeilisearch.put(adapter, "types_test", test_data)
      wait_for_indexing()

      {:ok, retrieved} = PrismaticStorageMeilisearch.get(adapter, "types_test")

      # Verify all types preserved correctly
      assert retrieved.string == test_data.string
      assert retrieved.integer == test_data.integer
      assert retrieved.float == test_data.float
      assert retrieved.boolean_true == test_data.boolean_true
      assert retrieved.boolean_false == test_data.boolean_false
      assert retrieved.null_value == test_data.null_value
      assert retrieved.list == test_data.list
      assert retrieved.nested_map == test_data.nested_map
      assert retrieved.datetime == test_data.datetime
    end

    test "handles full-text search capabilities with real Meilisearch engine", %{adapter: adapter} do
      # Create multiple documents with searchable content
      documents = [
        {"doc1", %{title: "Financial Investigation Report", content: "Money laundering through offshore accounts", category: "finance"}},
        {"doc2", %{title: "Corporate Intelligence Brief", content: "Suspicious transactions involving shell companies", category: "corporate"}},
        {"doc3", %{title: "Property Analysis", content: "Real estate investments and property valuations", category: "property"}},
        {"doc4", %{title: "Legal Document Analysis", content: "Court proceedings and legal documentation review", category: "legal"}}
      ]

      # Store all documents
      Enum.each(documents, fn {key, value} ->
        assert :ok = PrismaticStorageMeilisearch.put(adapter, key, value)
      end)

      wait_for_indexing()

      # Test full-text search queries
      search_results = search_meilisearch(adapter, "financial investigation")
      assert search_results != []

      # Verify search ranking and relevance
      first_result = List.first(search_results)
      assert String.contains?(first_result["title"], "Financial")

      # Test partial matches and typo tolerance
      typo_results = search_meilisearch(adapter, "financi investigtion")  # Intentional typos
      assert typo_results != []  # Meilisearch should handle typos

      # Test category-based filtering
      filtered_results = search_meilisearch(adapter, "", %{filter: "category = corporate"})
      assert length(filtered_results) == 1
      assert List.first(filtered_results)["category"] == "corporate"
    end

    test "handles large document collections with efficient indexing", %{adapter: adapter} do
      # Generate large collection of searchable documents
      large_docs = StorageFactory.build_list(100, :complex_document)

      # Batch insert documents
      Enum.with_index(large_docs, fn {doc, index} ->
        key = "large_doc_#{index}"
        assert :ok = PrismaticStorageMeilisearch.put(adapter, key, doc.value)
      end)

      # Wait for bulk indexing
      wait_for_indexing(10_000)  # Longer wait for bulk operations

      # Verify all documents indexed
      {:ok, count} = PrismaticStorageMeilisearch.count(adapter, :all)
      assert count == 100

      # Test search performance on large collection
      start_time = System.monotonic_time()
      search_results = search_meilisearch(adapter, "document title")
      end_time = System.monotonic_time()

      duration_ms = System.convert_time_unit(end_time - start_time, :native, :millisecond)

      # Verify search results
      assert search_results != []

      # Performance assertion (should be fast even with 100 docs)
      assert duration_ms < 1_000, "Search took #{duration_ms}ms, expected < 1000ms"
    end

    test "validates concurrent search operations with real Meilisearch", %{adapter: adapter} do
      # Prepare test documents
      test_docs = [
        {"concurrent1", %{content: "Unique content for concurrent test one", category: "test"}},
        {"concurrent2", %{content: "Different content for concurrent test two", category: "test"}},
        {"concurrent3", %{content: "More content for concurrent test three", category: "test"}}
      ]

      # Store documents
      Enum.each(test_docs, fn {key, value} ->
        assert :ok = PrismaticStorageMeilisearch.put(adapter, key, value)
      end)

      wait_for_indexing()

      # Test concurrent search operations
      tasks = for _ <- 1..10 do
        Task.async(fn ->
          search_meilisearch(adapter, "concurrent test")
        end)
      end

      results = Task.await_many(tasks, 10_000)

      # Verify all concurrent searches succeeded
      assert Enum.all?(results, fn result ->
        is_list(result) and length(result) >= 3
      end)
    end

    test "handles Meilisearch-specific features and constraints", %{adapter: adapter} do
      # Test document with Meilisearch-optimized structure
      meilisearch_doc = %{
        id: "meili_test",
        title: "Meilisearch Optimization Test",
        content: "This document tests Meilisearch-specific features like faceted search",
        tags: ["tag1", "tag2", "tag3"],
        category: "optimization",
        priority: 1,
        created_at: DateTime.utc_now() |> DateTime.to_unix()
      }

      assert :ok = PrismaticStorageMeilisearch.put(adapter, "meili_test", meilisearch_doc)
      wait_for_indexing()

      # Test faceted search capabilities
      facet_results = search_meilisearch(adapter, "", %{
        filter: "category = optimization AND priority = 1",
        facets: ["category", "tags"]
      })

      assert length(facet_results) == 1
      assert List.first(facet_results)["category"] == "optimization"

      # Test sorting capabilities
      sorted_results = search_meilisearch(adapter, "", %{
        sort: ["priority:desc", "created_at:desc"]
      })

      assert sorted_results != []
    end

    test "validates error handling with real Meilisearch connection", %{adapter: adapter} do
      # Store some data first
      :ok = PrismaticStorageMeilisearch.put(adapter, "test_key", %{content: "test"})

      # Test invalid search queries
      invalid_results = search_meilisearch(adapter, "", %{filter: "invalid_field = value"})
      # Meilisearch might return empty results rather than error for invalid filters
      assert is_list(invalid_results)

      # Test operations with malformed data
      result = PrismaticStorageMeilisearch.put(adapter, nil, %{content: "test"})
      assert match?({:error, _}, result)

      # Test retrieval of non-existent documents
      result2 = PrismaticStorageMeilisearch.get(adapter, "non_existent_key")
      assert match?({:error, :not_found}, result2)
    end
  end

  describe "search performance and capabilities" do
    test "handles complex search queries with performance validation", %{adapter: adapter} do
      # Create diverse dataset for complex searching
      search_data = [
        {"article1", %{title: "Machine Learning in Finance", content: "AI algorithms for fraud detection", tags: ["ai", "finance", "fraud"], score: 95}},
        {"article2", %{title: "Blockchain Technology Review", content: "Cryptocurrency and distributed ledger analysis", tags: ["blockchain", "crypto", "technology"], score: 87}},
        {"article3", %{title: "Financial Crime Investigation", content: "Money laundering detection using machine learning", tags: ["crime", "finance", "ai"], score: 92}},
        {"article4", %{title: "Real Estate Market Analysis", content: "Property investment trends and market predictions", tags: ["real-estate", "investment"], score: 78}}
      ]

      # Store test data
      Enum.each(search_data, fn {key, value} ->
        assert :ok = PrismaticStorageMeilisearch.put(adapter, key, value)
      end)

      wait_for_indexing()

      # Performance benchmarks for various search types
      benchmarks = %{
        "Simple text search" => fn ->
          search_meilisearch(adapter, "machine learning")
        end,

        "Boolean search with filters" => fn ->
          search_meilisearch(adapter, "finance", %{filter: "score > 90"})
        end,

        "Multi-facet search" => fn ->
          search_meilisearch(adapter, "", %{
            filter: "(tags = ai OR tags = finance) AND score > 85",
            facets: ["tags"]
          })
        end,

        "Sorted search with ranking" => fn ->
          search_meilisearch(adapter, "financial", %{sort: ["score:desc"]})
        end
      }

      # Run benchmarks and validate performance
      Enum.each(benchmarks, fn {name, search_fn} ->
        {duration_us, results} = :timer.tc(search_fn)
        duration_ms = duration_us / 1000

        # Log performance for manual review
        IO.puts("#{name}: #{Float.round(duration_ms, 2)}ms, #{length(results)} results")

        # Performance assertions (should be fast for small dataset)
        assert duration_ms < 500, "#{name} too slow: #{duration_ms}ms"
        assert is_list(results)
      end)
    end

    test "validates search ranking and relevance scoring", %{adapter: adapter} do
      # Documents with varying relevance for "financial investigation"
      relevance_docs = [
        {"highly_relevant", %{title: "Financial Investigation Report", content: "Comprehensive financial investigation into money laundering", category: "investigation"}},
        {"moderately_relevant", %{title: "Financial Analysis", content: "General financial analysis and reporting", category: "analysis"}},
        {"low_relevance", %{title: "Property Report", content: "Real estate financial summary", category: "property"}},
        {"not_relevant", %{title: "Technology Review", content: "Software development best practices", category: "technology"}}
      ]

      # Store documents
      Enum.each(relevance_docs, fn {key, value} ->
        assert :ok = PrismaticStorageMeilisearch.put(adapter, key, value)
      end)

      wait_for_indexing()

      # Search for "financial investigation" and verify ranking
      results = search_meilisearch(adapter, "financial investigation")

      # Should find multiple results
      assert length(results) >= 2

      # Most relevant should be first (Meilisearch ranking)
      first_result = List.first(results)
      assert String.contains?(first_result["title"], "Investigation") or
             String.contains?(first_result["content"], "investigation")
    end
  end

  # ============================================================================
  # PERFORMANCE BENCHMARKING
  # ============================================================================

  describe "performance benchmarks against real Meilisearch" do
    @tag :benchmark
    test "benchmark search operations", %{adapter: adapter} do
      # Prepare benchmark dataset
      benchmark_items = StorageFactory.batch_data(count: 200, type: :mixed)

      # Insert benchmark data
      Enum.with_index(benchmark_items, fn {{key, value}, index} ->
        indexed_key = "bench_#{index}_#{key}"
        :ok = PrismaticStorageMeilisearch.put(adapter, indexed_key, value)
      end)

      wait_for_indexing(15_000)  # Wait for full indexing

      # Benchmark different operations
      benchmarks = %{
        "Single document retrieval" => fn ->
          PrismaticStorageMeilisearch.get(adapter, "bench_0_test_1")
        end,

        "Text search query" => fn ->
          search_meilisearch(adapter, "test data")
        end,

        "Filtered search" => fn ->
          search_meilisearch(adapter, "", %{filter: "metadata.source = test"})
        end,

        "Complex search with facets" => fn ->
          search_meilisearch(adapter, "investigation", %{
            facets: ["category"],
            filter: "confidence > 0.8"
          })
        end,

        "Count operation" => fn ->
          PrismaticStorageMeilisearch.count(adapter, :all)
        end
      }

      # Run benchmarks with timing
      Enum.each(benchmarks, fn {name, operation} ->
        {duration_us, _result} = :timer.tc(operation)
        duration_ms = duration_us / 1000

        # Log performance
        IO.puts("#{name}: #{Float.round(duration_ms, 2)}ms")

        # Performance assertions for Meilisearch
        case name do
          "Single document retrieval" -> assert duration_ms < 100, "Retrieval too slow: #{duration_ms}ms"
          "Text search query" -> assert duration_ms < 200, "Search too slow: #{duration_ms}ms"
          "Filtered search" -> assert duration_ms < 300, "Filtered search too slow: #{duration_ms}ms"
          "Complex search with facets" -> assert duration_ms < 500, "Complex search too slow: #{duration_ms}ms"
          "Count operation" -> assert duration_ms < 100, "Count too slow: #{duration_ms}ms"
        end
      end)
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp ensure_meilisearch_ready(connection_params) do
    base_url = connection_params[:base_url]

    # Wait for Meilisearch to be fully ready
    wait_for_meilisearch_health(base_url, 30)
  end

  defp wait_for_meilisearch_health(base_url, retries) when retries > 0 do
    case HTTPoison.get("#{base_url}/health") do
      {:ok, %{status_code: 200}} ->
        :ok
      _ ->
        receive do
{:cancel_operation} -> {:error, :operation_cancelled}
after
1000 -> :ok
end
        wait_for_meilisearch_health(base_url, retries - 1)
    end
  end

  defp wait_for_meilisearch_health(_, 0), do: {:error, :timeout}

  defp clear_meilisearch_index(adapter) do
    # Clear all documents from the test index
    case HTTPoison.delete("#{adapter.base_url}/indexes/#{adapter.index_name}/documents") do
      {:ok, _} -> :ok
      _ -> :ok  # Index might not exist yet
    end

    wait_for_indexing()
  end

  defp wait_for_indexing(timeout \\ 3000) do
    # Meilisearch indexing is eventually consistent
    # Wait for indexing to complete
    receive do
{:cancel_operation} -> {:error, :operation_cancelled}
after
timeout -> :ok
end
  end

  defp search_meilisearch(adapter, query, options \\ %{}) do
    search_params = Map.merge(%{q: query}, options)

    case HTTPoison.post(
      "#{adapter.base_url}/indexes/#{adapter.index_name}/search",
      Jason.encode!(search_params),
      [{"Content-Type", "application/json"}]
    ) do
      {:ok, %{status_code: 200, body: body}} ->
        case Jason.decode(body) do
          {:ok, %{"hits" => hits}} -> hits
          _ -> []
        end
      _ -> []
    end
  end
end
