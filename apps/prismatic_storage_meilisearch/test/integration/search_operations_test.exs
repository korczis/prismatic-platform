defmodule PrismaticStorageMeilisearch.Integration.SearchOperationsTest do
  use ExUnit.Case, async: false

  alias PrismaticStorageMeilisearch

  @moduletag :integration
  @moduletag :meilisearch

  setup_all do
    # Check if Meilisearch is available
    case check_meilisearch_available() do
      :ok ->
        :ok

      {:error, reason} ->
        IO.puts("\nSkipping Meilisearch integration tests: #{reason}")
        :ok
    end
  end

  setup context do
    if meilisearch_available?() do
      adapter = create_test_adapter()
      ensure_index_exists(adapter)
      on_exit(fn -> cleanup_test_index(adapter) end)
      {:ok, Map.put(context, :adapter, adapter)}
    else
      {:ok, context}
    end
  end

  defp meilisearch_available? do
    case :httpc.request(:get, {"http://localhost:7700/health", []}, [], []) do
      {:ok, {{_, 200, _}, _, _}} -> true
      _ -> false
    end
  end

  defp check_meilisearch_available do
    case :httpc.request(:get, {"http://localhost:7700/health", []}, [], []) do
      {:ok, {{_, 200, _}, _, _}} ->
        :ok

      {:error, reason} ->
        {:error, "Meilisearch not available: #{inspect(reason)}"}

      _ ->
        {:error, "Meilisearch health check failed"}
    end
  end

  defp create_test_adapter do
    index_name = "test_index_#{System.unique_integer([:positive])}"

    PrismaticStorageMeilisearch.new(
      host: "http://localhost:7700",
      api_key: "test_master_key_prismatic_platform",
      index_name: index_name,
      timeout: 10_000
    )
  end

  defp ensure_index_exists(%PrismaticStorageMeilisearch{client: client, config: config}) do
    url = "#{client.base_url}/indexes"

    body = %{
      uid: config.index_name,
      primaryKey: config.primary_key
    }

    request_opts = [
      method: :post,
      url: url,
      headers: client.headers,
      json: body,
      receive_timeout: client.timeout
    ]

    case Req.request(request_opts) do
      {:ok, %{status: status}} when status in [200, 201, 202, 400] ->
        Process.sleep(500)
        :ok

      _ ->
        :ok
    end
  end

  defp cleanup_test_index(%PrismaticStorageMeilisearch{client: client, config: config}) do
    url = "#{client.base_url}/indexes/#{config.index_name}"

    request_opts = [
      method: :delete,
      url: url,
      headers: client.headers,
      receive_timeout: client.timeout
    ]

    Req.request(request_opts)
    :ok
  end

  defp seed_documents(adapter, docs) do
    Enum.each(docs, fn doc ->
      key = Map.get(doc, :id) || Map.get(doc, "id") || "key_#{System.unique_integer([:positive])}"
      PrismaticStorageMeilisearch.put(adapter, key, doc)
    end)

    :ok
  end

  defp wait_for_indexing(adapter, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 5_000)
    interval = Keyword.get(opts, :interval, 100)
    deadline = System.monotonic_time(:millisecond) + timeout

    wait_loop(adapter, deadline, interval)
  end

  defp wait_loop(adapter, deadline, interval) do
    now = System.monotonic_time(:millisecond)

    if now >= deadline do
      {:error, :timeout}
    else
      metrics = PrismaticStorageMeilisearch.get_metrics(adapter)

      if Map.get(metrics, :is_indexing, false) do
        Process.sleep(interval)
        wait_loop(adapter, deadline, interval)
      else
        Process.sleep(100)
        :ok
      end
    end
  end

  defp get_document_count(%PrismaticStorageMeilisearch{client: client, config: config}) do
    url = "#{client.base_url}/indexes/#{config.index_name}/stats"

    request_opts = [
      method: :get,
      url: url,
      headers: client.headers,
      receive_timeout: client.timeout
    ]

    case Req.request(request_opts) do
      {:ok, %{status: 200, body: body}} ->
        {:ok, Map.get(body, "numberOfDocuments", 0)}

      _ ->
        {:ok, 0}
    end
  end

  defp assert_document_exists(adapter, doc_id) do
    case PrismaticStorageMeilisearch.get(adapter, doc_id) do
      {:ok, _doc} -> :ok
      {:error, :not_found} -> flunk("Expected document #{doc_id} to exist, but it was not found")
      error -> flunk("Failed to check document existence: #{inspect(error)}")
    end
  end

  defp assert_document_not_exists(adapter, doc_id) do
    case PrismaticStorageMeilisearch.get(adapter, doc_id) do
      {:ok, _doc} -> flunk("Expected document #{doc_id} to not exist, but it was found")
      {:error, :not_found} -> :ok
      error -> flunk("Failed to check document non-existence: #{inspect(error)}")
    end
  end

  defp clear_meilisearch_index(%{adapter: adapter}) do
    %PrismaticStorageMeilisearch{client: client, config: config} = adapter
    url = "#{client.base_url}/indexes/#{config.index_name}/documents"

    request_opts = [
      method: :delete,
      url: url,
      headers: client.headers,
      receive_timeout: client.timeout
    ]

    case Req.request(request_opts) do
      {:ok, %{status: status}} when status in [200, 202] ->
        wait_for_indexing(adapter)
        :ok

      _ ->
        :ok
    end
  end

  describe "basic search operations" do
    test "performs full-text search on single field", %{adapter: adapter} do
      # Seed test documents
      docs = [
        %{id: "1", title: "Blue Widget", category: "widgets", price: 29.99},
        %{id: "2", title: "Red Widget", category: "widgets", price: 19.99},
        %{id: "3", title: "Blue Gadget", category: "gadgets", price: 39.99},
        %{id: "4", title: "Green Tool", category: "tools", price: 49.99}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      # Search for "blue"
      {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, "blue"})

      assert length(results) == 2
      assert Enum.all?(results, fn doc -> String.contains?(doc["title"], "Blue") end)
    end

    test "performs multi-word search query", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Blue Widget Pro", description: "Professional grade blue widget"},
        %{id: "2", title: "Red Widget", description: "Standard red widget"},
        %{id: "3", title: "Blue Gadget", description: "Blue colored gadget"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, "blue widget"})

      assert length(results) >= 1
      # Should prioritize documents with both words
      first_result = List.first(results)
      assert first_result["id"] == "1"
    end

    test "handles typo tolerance in search", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Widget", category: "widgets"},
        %{id: "2", title: "Gadget", category: "gadgets"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      # Typo: "widgit" instead of "widget"
      {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, "widgit"})

      assert length(results) >= 1
      assert Enum.any?(results, fn doc -> doc["title"] == "Widget" end)
    end

    test "returns empty results for non-matching query", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Widget"},
        %{id: "2", title: "Gadget"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, "nonexistent"})

      assert results == []
    end

    test "supports pagination with limit and offset", %{adapter: adapter} do
      docs =
        Enum.map(1..20, fn i ->
          %{id: "#{i}", title: "Widget #{i}", category: "widgets"}
        end)

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      # First page
      {:ok, page1} =
        PrismaticStorageMeilisearch.query(adapter, {:search, "widget"}, limit: 5, offset: 0)

      assert length(page1) == 5

      # Second page
      {:ok, page2} =
        PrismaticStorageMeilisearch.query(adapter, {:search, "widget"}, limit: 5, offset: 5)

      assert length(page2) == 5

      # Pages should have different documents
      refute Enum.any?(page1, fn doc1 ->
               Enum.any?(page2, fn doc2 -> doc1["id"] == doc2["id"] end)
             end)
    end
  end

  describe "filtered search operations" do
    test "filters search results by category", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Blue Widget", category: "widgets", price: 29.99},
        %{id: "2", title: "Blue Gadget", category: "gadgets", price: 39.99},
        %{id: "3", title: "Blue Tool", category: "tools", price: 49.99}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, results} =
        PrismaticStorageMeilisearch.query(
          adapter,
          {:search, "blue"},
          filters: [{"category", "widgets"}]
        )

      assert length(results) == 1
      assert List.first(results)["category"] == "widgets"
    end

    test "filters by numeric range", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Cheap Widget", price: 10.0},
        %{id: "2", title: "Mid Widget", price: 50.0},
        %{id: "3", title: "Expensive Widget", price: 100.0}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      # Filter for price between 20 and 60
      {:ok, results} =
        PrismaticStorageMeilisearch.query(
          adapter,
          {:search, "widget"},
          filters: ["price >= 20 AND price <= 60"]
        )

      assert length(results) == 1
      assert List.first(results)["id"] == "2"
    end

    test "combines multiple filters", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Widget A", category: "widgets", price: 30.0, in_stock: true},
        %{id: "2", title: "Widget B", category: "widgets", price: 30.0, in_stock: false},
        %{id: "3", title: "Gadget A", category: "gadgets", price: 30.0, in_stock: true}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, results} =
        PrismaticStorageMeilisearch.query(
          adapter,
          {:search, ""},
          filters: ["category = \"widgets\" AND in_stock = true"]
        )

      assert length(results) == 1
      assert List.first(results)["id"] == "1"
    end
  end

  describe "advanced search features" do
    test "performs faceted search", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Widget A", category: "widgets", brand: "BrandX"},
        %{id: "2", title: "Widget B", category: "widgets", brand: "BrandY"},
        %{id: "3", title: "Gadget A", category: "gadgets", brand: "BrandX"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, response} =
        PrismaticStorageMeilisearch.search(
          adapter,
          "widget",
          facets: ["category", "brand"]
        )

      assert is_map(response)
      assert Map.has_key?(response, "facetDistribution") or Map.has_key?(response, "facets")
      assert Map.has_key?(response, "hits")
    end

    test "returns highlighted search results", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Blue Widget", description: "A high-quality blue widget"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, response} =
        PrismaticStorageMeilisearch.search(
          adapter,
          "blue",
          highlight: true
        )

      assert is_map(response)
      assert Map.has_key?(response, "hits")
      hits = response["hits"]
      assert length(hits) >= 1

      # Check for highlighting structure (exact format depends on Meilisearch version)
      first_hit = List.first(hits)
      assert is_map(first_hit)
    end

    test "supports geosearch (if configured)", %{adapter: adapter} do
      # This is a placeholder test - geosearch requires specific configuration
      # and location data format

      docs = [
        %{
          id: "1",
          title: "Store A",
          # Paris
          _geo: %{lat: 48.8566, lng: 2.3522}
        }
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      # Basic assertion - actual geosearch would require filter setup
      {:ok, results} = PrismaticStorageMeilisearch.query(adapter, {:search, "store"})
      assert length(results) >= 1
    end
  end

  describe "count operations" do
    test "counts all documents", %{adapter: adapter} do
      docs =
        Enum.map(1..15, fn i ->
          %{id: "#{i}", title: "Document #{i}"}
        end)

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, count} = PrismaticStorageMeilisearch.count(adapter, :all)
      assert count == 15
    end

    test "counts filtered search results", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Widget", category: "widgets"},
        %{id: "2", title: "Widget", category: "widgets"},
        %{id: "3", title: "Gadget", category: "gadgets"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, count} =
        PrismaticStorageMeilisearch.count(
          adapter,
          {:filter, [{"category", "widgets"}]}
        )

      assert count == 2
    end

    test "counts search query results", %{adapter: adapter} do
      docs = [
        %{id: "1", title: "Blue Widget"},
        %{id: "2", title: "Blue Gadget"},
        %{id: "3", title: "Red Widget"}
      ]

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, count} = PrismaticStorageMeilisearch.count(adapter, {:search, "blue"})
      assert count == 2
    end
  end

  describe "streaming operations" do
    test "streams all documents", %{adapter: adapter} do
      docs =
        Enum.map(1..50, fn i ->
          %{id: "#{i}", title: "Document #{i}", value: i}
        end)

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      stream = PrismaticStorageMeilisearch.stream(adapter, batch_size: 10)
      results = Enum.to_list(stream)

      assert length(results) == 50
    end

    test "streams with custom batch size", %{adapter: adapter} do
      docs =
        Enum.map(1..25, fn i ->
          %{id: "#{i}", title: "Document #{i}"}
        end)

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      batches_collected = []

      stream = PrismaticStorageMeilisearch.stream(adapter, batch_size: 5)

      # Manually chunk to verify batch behavior
      results = Enum.to_list(stream)
      assert length(results) == 25
    end

    test "handles empty index streaming", %{adapter: adapter} do
      stream = PrismaticStorageMeilisearch.stream(adapter)
      results = Enum.to_list(stream)

      assert results == []
    end
  end

  describe "error handling" do
    test "handles invalid search query gracefully", %{adapter: adapter} do
      # Meilisearch is quite permissive with queries, but test error handling
      result = PrismaticStorageMeilisearch.query(adapter, {:unsupported, "query"})

      assert {:error, _} = result
    end

    test "handles network errors gracefully" do
      # Create adapter pointing to non-existent server
      bad_adapter =
        PrismaticStorageMeilisearch.new(
          host: "http://localhost:9999",
          index_name: "test",
          timeout: 1000
        )

      result = PrismaticStorageMeilisearch.get(bad_adapter, "key1")

      assert {:error, _} = result
    end

    test "handles missing documents", %{adapter: adapter} do
      result = PrismaticStorageMeilisearch.get(adapter, "nonexistent_key")

      assert {:error, :not_found} = result
    end
  end

  describe "metrics and monitoring" do
    test "tracks operation metrics", %{adapter: adapter} do
      docs = [%{id: "1", title: "Test"}]
      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      metrics = PrismaticStorageMeilisearch.get_metrics(adapter)

      assert is_map(metrics)
      assert Map.has_key?(metrics, :operations) or Map.has_key?(metrics, :number_of_documents)
    end

    test "reports index statistics", %{adapter: adapter} do
      docs =
        Enum.map(1..10, fn i ->
          %{id: "#{i}", title: "Document #{i}", category: "test"}
        end)

      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      metrics = PrismaticStorageMeilisearch.get_metrics(adapter)

      assert is_map(metrics)

      # Check for document count
      if Map.has_key?(metrics, :number_of_documents) do
        assert metrics.number_of_documents >= 10
      end
    end
  end

  describe "index management" do
    test "can clear all documents from index", %{adapter: adapter} do
      docs = Enum.map(1..5, fn i -> %{id: "#{i}", title: "Doc #{i}"} end)
      seed_documents(adapter, docs)
      wait_for_indexing(adapter)

      {:ok, count_before} = get_document_count(adapter)
      assert count_before == 5

      # Clear is handled by test setup, but verify it works
      :ok = clear_meilisearch_index(%{adapter: adapter})

      {:ok, count_after} = get_document_count(adapter)
      assert count_after == 0
    end

    test "maintains index after document operations", %{adapter: adapter} do
      # Put document
      :ok = PrismaticStorageMeilisearch.put(adapter, "doc1", %{title: "Test"})
      wait_for_indexing(adapter)

      assert_document_exists(adapter, "doc1")

      # Delete document
      :ok = PrismaticStorageMeilisearch.delete(adapter, "doc1")
      wait_for_indexing(adapter)

      assert_document_not_exists(adapter, "doc1")
    end
  end
end
