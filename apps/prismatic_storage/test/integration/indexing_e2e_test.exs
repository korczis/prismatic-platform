defmodule PrismaticStorage.Integration.IndexingE2ETest do
  @moduledoc """
  End-to-End tests for complete indexing flow: Store → Index → Query

  Tests the full lifecycle of data through the storage system:
  1. Store documents in primary storage (Ecto/ETS)
  2. Index documents in search engine (Meilisearch)
  3. Query indexed data and verify results
  4. Verify Unicode support throughout the flow

  These tests require:
  - PostgreSQL running on localhost:5432
  - Meilisearch running on localhost:7700
  - Test database created
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag :e2e

  alias PrismaticStorage
  alias PrismaticStorage.Registry

  # Test timeout for indexing operations
  @indexing_timeout 10_000

  setup_all do
    # Check if required services are available
    with :ok <- check_postgres_available(),
         :ok <- check_meilisearch_available() do
      :ok
    else
      {:error, reason} ->
        IO.puts("\nSkipping E2E indexing tests: #{reason}")
        :ok
    end
  end

  setup context do
    if services_available?() do
      # Use unique test index name to avoid conflicts
      test_id = System.unique_integer([:positive])
      context = Map.put(context, :test_index, "e2e_test_#{test_id}")

      # Register test adapters
      Registry.register(:ets_cache, create_ets_adapter())
      Registry.register(:meilisearch_search, create_meilisearch_adapter(context.test_index))

      on_exit(fn ->
        # Cleanup
        cleanup_meilisearch_index(context.test_index)
        Registry.unregister(:ets_cache)
        Registry.unregister(:meilisearch_search)
      end)

      {:ok, context}
    else
      {:ok, context}
    end
  end

  # ========================================================================
  # Basic Store → Index → Query Flow
  # ========================================================================

  describe "basic indexing flow" do
    @tag :basic_flow
    test "stores document, indexes it, and retrieves via search", %{test_index: test_index} do
      document = %{
        id: "product:1001",
        name: "Blue Widget",
        description: "A high-quality blue widget for professional use",
        category: "tools",
        price: 29.99,
        in_stock: true,
        tags: ["blue", "widget", "professional"]
      }

      # Step 1: Store in primary storage (ETS)
      assert :ok = PrismaticStorage.put(:ets_cache, "product:1001", document)

      # Step 2: Verify stored
      assert {:ok, stored} = PrismaticStorage.get(:ets_cache, "product:1001")
      assert stored.name == "Blue Widget"

      # Step 3: Index in Meilisearch
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:1001", document)

      # Step 4: Wait for indexing to complete
      wait_for_indexing(test_index)

      # Step 5: Query via search
      {:ok, results, _metadata} = PrismaticStorage.search("blue widget")

      # Step 6: Verify results
      assert is_list(results)
      assert length(results) > 0

      result = Enum.find(results, fn r -> r["id"] == "product:1001" end)
      assert result != nil
      assert result["name"] == "Blue Widget"
      assert result["category"] == "tools"
    end

    @tag :batch_indexing
    test "batch stores and indexes multiple documents", %{test_index: _test_index} do
      documents = [
        %{id: "p1", name: "Widget A", category: "tools", price: 10.00},
        %{id: "p2", name: "Widget B", category: "tools", price: 20.00},
        %{id: "p3", name: "Widget C", category: "electronics", price: 30.00},
        %{id: "p4", name: "Widget D", category: "electronics", price: 40.00},
        %{id: "p5", name: "Widget E", category: "home", price: 50.00}
      ]

      # Step 1: Store all documents in ETS
      Enum.each(documents, fn doc ->
        assert :ok = PrismaticStorage.put(:ets_cache, doc.id, doc)
      end)

      # Step 2: Verify all stored
      Enum.each(documents, fn doc ->
        assert {:ok, _} = PrismaticStorage.get(:ets_cache, doc.id)
      end)

      # Step 3: Batch index in Meilisearch
      Enum.each(documents, fn doc ->
        assert :ok = PrismaticStorage.put(:meilisearch_search, doc.id, doc)
      end)

      # Step 4: Wait for indexing
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # Step 5: Query and verify
      {:ok, results, _metadata} = PrismaticStorage.search("widget")

      assert length(results) >= 5

      # Verify all documents indexed
      ids = Enum.map(results, fn r -> r["id"] end)
      assert "p1" in ids
      assert "p5" in ids
    end

    @tag :update_flow
    test "updates document in storage and re-indexes", %{test_index: _test_index} do
      original = %{
        id: "product:2001",
        name: "Original Name",
        description: "Original description",
        version: 1
      }

      updated = %{
        id: "product:2001",
        name: "Updated Name",
        description: "Updated description",
        version: 2
      }

      # Store original
      assert :ok = PrismaticStorage.put(:ets_cache, "product:2001", original)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:2001", original)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Update
      assert :ok = PrismaticStorage.put(:ets_cache, "product:2001", updated)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:2001", updated)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Verify update in storage
      assert {:ok, stored} = PrismaticStorage.get(:ets_cache, "product:2001")
      assert stored.name == "Updated Name"
      assert stored.version == 2

      # Verify update in search
      {:ok, results, _} = PrismaticStorage.search("Updated Name")
      result = Enum.find(results, fn r -> r["id"] == "product:2001" end)
      assert result != nil
      assert result["version"] == 2
    end
  end

  # ========================================================================
  # Unicode Support Tests
  # ========================================================================

  describe "unicode support" do
    @tag :unicode_basic
    test "indexes and searches documents with Czech characters", %{test_index: _test_index} do
      document = %{
        id: "product:czech:1",
        name: "Český Výrobek",
        description: "Příliš žluťoučký kůň úpěl ďábelské ódy",
        category: "České Produkty",
        manufacturer: "Společnost s.r.o.",
        tags: ["český", "žluťoučký", "úpěl"]
      }

      # Store and index
      assert :ok = PrismaticStorage.put(:ets_cache, "product:czech:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:czech:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Search with Czech characters
      {:ok, results, _} = PrismaticStorage.search("Český Výrobek")

      assert length(results) > 0
      result = Enum.find(results, fn r -> r["id"] == "product:czech:1" end)
      assert result != nil
      assert result["name"] == "Český Výrobek"
      assert result["description"] =~ "žluťoučký"
    end

    @tag :unicode_japanese
    test "indexes and searches documents with Japanese characters", %{test_index: _test_index} do
      document = %{
        id: "product:jp:1",
        name: "日本製品",
        description: "これは日本語の説明文です。高品質な製品です。",
        category: "電子機器",
        manufacturer: "東京電気株式会社",
        tags: ["日本語", "高品質", "電子機器"]
      }

      assert :ok = PrismaticStorage.put(:ets_cache, "product:jp:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:jp:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      {:ok, results, _} = PrismaticStorage.search("日本製品")

      result = Enum.find(results, fn r -> r["id"] == "product:jp:1" end)
      assert result != nil
      assert result["name"] == "日本製品"
    end

    @tag :unicode_emoji
    test "indexes and searches documents with emoji characters", %{test_index: _test_index} do
      document = %{
        id: "product:emoji:1",
        name: "Premium Widget 🔧",
        description: "The best widget ever! 🚀 100% quality ✅",
        category: "Tools 🛠️",
        rating: "⭐⭐⭐⭐⭐",
        tags: ["premium", "🔧", "🚀", "✅"]
      }

      assert :ok = PrismaticStorage.put(:ets_cache, "product:emoji:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:emoji:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      {:ok, results, _} = PrismaticStorage.search("Premium Widget")

      result = Enum.find(results, fn r -> r["id"] == "product:emoji:1" end)
      assert result != nil
      assert result["name"] == "Premium Widget 🔧"
      assert result["rating"] == "⭐⭐⭐⭐⭐"
    end

    @tag :unicode_cyrillic
    test "indexes and searches documents with Cyrillic characters", %{test_index: _test_index} do
      document = %{
        id: "product:ru:1",
        name: "Русский Продукт",
        description: "Высококачественный продукт российского производства",
        category: "Инструменты",
        manufacturer: "Московская Компания",
        tags: ["русский", "качество", "производство"]
      }

      assert :ok = PrismaticStorage.put(:ets_cache, "product:ru:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:ru:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      {:ok, results, _} = PrismaticStorage.search("Русский")

      result = Enum.find(results, fn r -> r["id"] == "product:ru:1" end)
      assert result != nil
      assert result["name"] == "Русский Продукт"
    end

    @tag :unicode_mixed
    test "indexes and searches documents with mixed Unicode scripts", %{test_index: _test_index} do
      document = %{
        id: "product:mixed:1",
        name: "Global Product - 世界製品 - Мировой Продукт",
        description: "Available worldwide 🌍 | Dostupné po celém světě | 世界中で利用可能",
        category: "International/国際/Международный",
        languages: ["English", "日本語", "Čeština", "Русский"],
        tags: ["global", "世界", "světový", "мировой", "🌍"]
      }

      assert :ok = PrismaticStorage.put(:ets_cache, "product:mixed:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "product:mixed:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Search with English
      {:ok, results1, _} = PrismaticStorage.search("Global Product")
      assert length(results1) > 0

      # Search with Japanese
      {:ok, results2, _} = PrismaticStorage.search("世界製品")
      assert length(results2) > 0

      # Search with Cyrillic
      {:ok, results3, _} = PrismaticStorage.search("Мировой")
      assert length(results3) > 0

      # Verify same document found in all searches
      result = Enum.find(results1, fn r -> r["id"] == "product:mixed:1" end)
      assert result != nil
      assert result["name"] =~ "Global Product"
      assert result["name"] =~ "世界製品"
      assert result["name"] =~ "Мировой Продукт"
    end
  end

  # ========================================================================
  # Search Features Tests
  # ========================================================================

  describe "search features" do
    @tag :filtered_search
    test "searches with filters across storage and index", %{test_index: _test_index} do
      documents = [
        %{id: "f1", name: "Widget A", category: "tools", price: 10.00, in_stock: true},
        %{id: "f2", name: "Widget B", category: "tools", price: 20.00, in_stock: false},
        %{id: "f3", name: "Widget C", category: "electronics", price: 30.00, in_stock: true},
        %{id: "f4", name: "Widget D", category: "electronics", price: 40.00, in_stock: true}
      ]

      # Store and index
      Enum.each(documents, fn doc ->
        PrismaticStorage.put(:ets_cache, doc.id, doc)
        PrismaticStorage.put(:meilisearch_search, doc.id, doc)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # Search with filter: in_stock = true AND price < 35
      {:ok, results, _} =
        PrismaticStorage.query(:meilisearch_search, {:search, "widget"},
          filters: "in_stock = true AND price < 35"
        )

      # Should return f1 and f3 only
      ids = Enum.map(results, fn r -> r["id"] end)
      assert "f1" in ids
      assert "f3" in ids
      refute "f2" in ids
      refute "f4" in ids
    end

    @tag :pagination
    test "paginates search results correctly", %{test_index: _test_index} do
      # Create 25 documents
      documents =
        Enum.map(1..25, fn i ->
          %{
            id: "page:#{i}",
            name: "Paginated Item #{i}",
            category: "test",
            order: i
          }
        end)

      Enum.each(documents, fn doc ->
        PrismaticStorage.put(:ets_cache, doc.id, doc)
        PrismaticStorage.put(:meilisearch_search, doc.id, doc)
      end)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        2000 -> :ok
      end

      # Get first page (10 items)
      {:ok, page1, _} =
        PrismaticStorage.query(:meilisearch_search, {:search, "Paginated"},
          limit: 10,
          offset: 0
        )

      assert length(page1) == 10

      # Get second page
      {:ok, page2, _} =
        PrismaticStorage.query(:meilisearch_search, {:search, "Paginated"},
          limit: 10,
          offset: 10
        )

      assert length(page2) == 10

      # Verify pages are different
      page1_ids = Enum.map(page1, fn r -> r["id"] end)
      page2_ids = Enum.map(page2, fn r -> r["id"] end)

      refute Enum.any?(page1_ids, fn id -> id in page2_ids end)
    end
  end

  # ========================================================================
  # Error Handling and Edge Cases
  # ========================================================================

  describe "error handling" do
    @tag :missing_document
    test "handles document not found gracefully", %{test_index: _test_index} do
      # Try to get non-existent document
      assert {:error, :not_found} = PrismaticStorage.get(:ets_cache, "nonexistent:doc")

      # Search for non-existent content
      {:ok, results, _} = PrismaticStorage.search("xyznonexistentquery123")
      assert results == []
    end

    @tag :large_document
    test "handles large documents correctly", %{test_index: _test_index} do
      # Create document with large description
      large_text = String.duplicate("Lorem ipsum dolor sit amet. ", 1000)

      document = %{
        id: "large:doc:1",
        name: "Large Document",
        description: large_text,
        category: "test"
      }

      assert :ok = PrismaticStorage.put(:ets_cache, "large:doc:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "large:doc:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      # Verify stored
      {:ok, stored} = PrismaticStorage.get(:ets_cache, "large:doc:1")
      assert byte_size(stored.description) > 10_000

      # Verify searchable
      {:ok, results, _} = PrismaticStorage.search("Large Document")
      result = Enum.find(results, fn r -> r["id"] == "large:doc:1" end)
      assert result != nil
    end

    @tag :special_characters
    test "handles documents with special characters", %{test_index: _test_index} do
      document = %{
        id: "special:1",
        name: "Product with \"quotes\" and 'apostrophes'",
        description: "Has <html> & special $characters! @#%^&*()",
        tags: ["tag/with/slash", "tag\\with\\backslash", "tag:with:colon"]
      }

      assert :ok = PrismaticStorage.put(:ets_cache, "special:1", document)
      assert :ok = PrismaticStorage.put(:meilisearch_search, "special:1", document)

      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        1000 -> :ok
      end

      {:ok, results, _} = PrismaticStorage.search("special characters")
      result = Enum.find(results, fn r -> r["id"] == "special:1" end)
      assert result != nil
      assert result["description"] =~ "special $characters"
    end
  end

  # ========================================================================
  # Performance Tests
  # ========================================================================

  describe "performance" do
    @tag :slow
    @tag :performance
    test "indexes 1000 documents within reasonable time", %{test_index: _test_index} do
      documents =
        Enum.map(1..1000, fn i ->
          %{
            id: "perf:#{i}",
            name: "Performance Test Item #{i}",
            description: "Description for item number #{i}",
            category: Enum.random(["tools", "electronics", "home"]),
            price: :rand.uniform(100) * 1.0,
            value: i
          }
        end)

      # Measure storage time
      {storage_time, _} =
        :timer.tc(fn ->
          Enum.each(documents, fn doc ->
            PrismaticStorage.put(:ets_cache, doc.id, doc)
          end)
        end)

      # Measure indexing time
      {indexing_time, _} =
        :timer.tc(fn ->
          Enum.each(documents, fn doc ->
            PrismaticStorage.put(:meilisearch_search, doc.id, doc)
          end)
        end)

      IO.puts("\nPerformance Results:")
      IO.puts("  Storage (ETS):     #{storage_time / 1000}ms")
      IO.puts("  Indexing (Meili):  #{indexing_time / 1000}ms")

      # Wait for indexing to complete
      receive do
        {:cancel_operation} -> {:error, :operation_cancelled}
      after
        5000 -> :ok
      end

      # Measure search time
      {search_time, {:ok, results, _}} =
        :timer.tc(fn ->
          PrismaticStorage.search("Performance Test Item")
        end)

      IO.puts("  Search:            #{search_time / 1000}ms")
      IO.puts("  Results:           #{length(results)} documents\n")

      # Reasonable performance thresholds
      # < 5s for 1000 documents
      assert storage_time < 5_000_000
      # < 30s for 1000 documents
      assert indexing_time < 30_000_000
      # < 1s for search
      assert search_time < 1_000_000
      # Should find many results
      assert length(results) >= 100
    end
  end

  # ========================================================================
  # Helper Functions
  # ========================================================================

  defp check_postgres_available do
    case :gen_tcp.connect(~c"localhost", 5432, [], 1000) do
      {:ok, socket} ->
        :gen_tcp.close(socket)
        :ok

      _ ->
        {:error, "PostgreSQL not available on port 5432"}
    end
  end

  defp check_meilisearch_available do
    case :httpc.request(:get, {~c"http://localhost:7700/health", []}, [], []) do
      {:ok, {{_, 200, _}, _, _}} ->
        :ok

      _ ->
        {:error, "Meilisearch not available on port 7700"}
    end
  end

  defp services_available? do
    case {check_postgres_available(), check_meilisearch_available()} do
      {:ok, :ok} -> true
      _ -> false
    end
  end

  defp create_ets_adapter do
    # ETS adapter for primary storage - use proper adapter constructor
    try do
      PrismaticStorageEts.new(table_name: :"e2e_test_#{System.unique_integer([:positive])}")
    rescue
      UndefinedFunctionError ->
        # Fallback for test environment - create mock struct
        %{
          __struct__: PrismaticStorageEts,
          table_name: :"e2e_test_#{System.unique_integer([:positive])}"
        }
    end
  end

  defp create_meilisearch_adapter(index_name) do
    # Meilisearch adapter for search indexing - create simple struct-like map
    %{
      __struct__: PrismaticStorage.Adapters.Meilisearch,
      adapter_module: PrismaticStorage.Adapters.Meilisearch,
      host: "http://localhost:7700",
      api_key: "test_master_key_prismatic_platform",
      index_name: index_name,
      timeout: @indexing_timeout
    }
  end

  defp wait_for_indexing(index_name) do
    url = "http://localhost:7700/indexes/#{index_name}/stats"

    wait_loop = fn wait_loop_fn ->
      case :httpc.request(:get, {String.to_charlist(url), []}, [], []) do
        {:ok, {{_, 200, _}, _, body}} ->
          case Jason.decode(to_string(body)) do
            {:ok, %{"isIndexing" => false}} ->
              receive do
                {:cancel_operation} -> {:error, :operation_cancelled}
              after
                100 -> :ok
              end

              :ok

            {:ok, %{"isIndexing" => true}} ->
              receive do
                {:cancel_operation} -> {:error, :operation_cancelled}
              after
                200 -> :ok
              end

              wait_loop_fn.(wait_loop_fn)

            _ ->
              :ok
          end

        _ ->
          :ok
      end
    end

    wait_loop.(wait_loop)
  end

  defp cleanup_meilisearch_index(index_name) do
    url = "http://localhost:7700/indexes/#{index_name}"

    :httpc.request(:delete, {String.to_charlist(url), []}, [], [])
    :ok
  end
end
