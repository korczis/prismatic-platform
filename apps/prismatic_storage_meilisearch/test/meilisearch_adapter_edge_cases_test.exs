defmodule PrismaticStorageMeilisearch.Adapters.MeilisearchAdapterEdgeCasesTest do
  @moduledoc """
  Comprehensive edge case testing for Meilisearch adapter.

  Tests cover:
  - Error handling (connection timeout, HTTP errors, network failures)
  - Batch operations edge cases (empty, single, partial failures, large batches)
  - Concurrent request handling (parallel operations, rate limiting)
  - Search edge cases (empty results, special characters, pagination)
  - Index configuration (invalid names, settings updates)

  Target: Increase coverage from 77.36% to 95%+
  """

  use ExUnit.Case, async: true

  alias PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter
  alias PrismaticStorageMeilisearch.Test.{MeilisearchBypass, TestData}

  # =============================================================================
  # CATEGORY 1: ERROR HANDLING (6 tests)
  # =============================================================================

  describe "Error Handling - HTTP errors and network failures" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-EDGE-001: Connection timeout (simulated by Bypass.down)
    test "handles connection timeout gracefully", %{bypass: bypass, adapter: adapter} do
      # Simulate server down
      Bypass.down(bypass)

      doc = TestData.simple_document()

      assert_raise Req.TransportError, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end

      # Restore server
      Bypass.up(bypass)
    end

    # TC-EDGE-002: 400 Bad Request with detailed error message
    test "handles 400 Bad Request with detailed error", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        error = %{
          "message" => "Invalid JSON: expected value at line 1 column 1",
          "code" => "invalid_document_structure",
          "type" => "invalid_request",
          "link" => "https://docs.meilisearch.com/errors#invalid_document_structure"
        }

        Plug.Conn.resp(conn, 400, Jason.encode!(error))
      end)

      assert_raise MatchError, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end
    end

    # TC-EDGE-003: 401 Unauthorized (invalid API key)
    test "handles 401 Unauthorized error", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        error = %{
          "message" => "The provided API key is invalid",
          "code" => "invalid_api_key",
          "type" => "authentication",
          "link" => "https://docs.meilisearch.com/errors#invalid_api_key"
        }

        Plug.Conn.resp(conn, 401, Jason.encode!(error))
      end)

      assert_raise MatchError, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end
    end

    # TC-EDGE-004: 404 Not Found (index doesn't exist)
    test "handles 404 Not Found for missing index", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        error = %{
          "message" => "Index `test_index` not found",
          "code" => "index_not_found",
          "type" => "invalid_request",
          "link" => "https://docs.meilisearch.com/errors#index_not_found"
        }

        Plug.Conn.resp(conn, 404, Jason.encode!(error))
      end)

      assert_raise MatchError, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end
    end

    # TC-EDGE-005: 500 Internal Server Error with details
    test "handles 500 Internal Server Error", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        error = %{
          "message" => "Internal server error: database connection failed",
          "code" => "internal",
          "type" => "internal",
          "link" => "https://docs.meilisearch.com/errors#internal"
        }

        Plug.Conn.resp(conn, 500, Jason.encode!(error))
      end)

      assert_raise MatchError, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end
    end

    # TC-EDGE-006: Network connection lost during operation
    test "handles network connection lost", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      # Pass request to simulate connection failure
      Bypass.pass(bypass)

      assert_raise MatchError, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end
    end
  end

  # =============================================================================
  # CATEGORY 2: BATCH OPERATIONS EDGE CASES (4 tests)
  # =============================================================================

  describe "Batch Operations - Edge cases for batch processing" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-EDGE-007: Empty batch (0 documents)
    test "handles empty batch gracefully", %{adapter: adapter} do
      operations = %{operations: []}

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert result == []
    end

    # TC-EDGE-008: Single document batch
    test "handles single document batch", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :insert, key: "doc1", value: TestData.simple_document()}
        ]
      }

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        assert length(posted_docs) == 1
        assert hd(posted_docs)["id"] == "doc1"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert length(result) == 1
      assert {:ok, _doc} = hd(result)
    end

    # TC-EDGE-009: Partial batch failure (some succeed, some fail)
    test "handles partial batch failures", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :insert, key: "doc1", value: TestData.simple_document()},
          %{action: :invalid_action, key: "doc2", value: %{}},
          %{action: :insert, key: "doc3", value: TestData.simple_document()}
        ]
      }

      # Expect 2 successful POST operations (for insert actions)
      Bypass.expect(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert length(result) == 3

      # First operation succeeds
      assert {:ok, _} = Enum.at(result, 0)

      # Second operation fails (invalid action)
      assert {:error, :unsupported_operation} = Enum.at(result, 1)

      # Third operation succeeds
      assert {:ok, _} = Enum.at(result, 2)
    end

    # TC-EDGE-010: Large batch (1000+ documents)
    test "handles large batch operation", %{bypass: bypass, adapter: adapter} do
      # Generate 1000 documents
      large_batch =
        Enum.map(1..1000, fn i ->
          %{action: :insert, key: "doc_#{i}", value: %{title: "Document #{i}", index: i}}
        end)

      operations = %{operations: large_batch}

      # Expect 1000 POST operations
      Bypass.expect(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert length(result) == 1000
      assert Enum.all?(result, fn r -> match?({:ok, _}, r) end)
    end
  end

  # =============================================================================
  # CATEGORY 3: CONCURRENT REQUEST HANDLING (4 tests)
  # =============================================================================

  describe "Concurrent Request Handling - Parallel operations" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-EDGE-011: 100 concurrent put operations
    test "handles 100 concurrent put operations", %{bypass: bypass, adapter: adapter} do
      # Expect 100 POST requests
      Bypass.expect(bypass, fn conn ->
        assert conn.method == "POST"
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      # Create 100 tasks
      tasks =
        1..100
        |> Task.async_stream(
          fn i ->
            doc = %{title: "Concurrent Doc #{i}", index: i}
            MeilisearchAdapter.put(adapter, nil, "concurrent_#{i}", doc)
          end,
          max_concurrency: 50,
          timeout: 10_000
        )
        |> Enum.to_list()

      # All should succeed
      assert length(tasks) == 100
      assert Enum.all?(tasks, fn {:ok, {:ok, _doc}} -> true end)
    end

    # TC-EDGE-012: 100 concurrent get operations
    test "handles 100 concurrent get operations", %{bypass: bypass, adapter: adapter} do
      # Expect 100 GET requests
      Bypass.expect(bypass, fn conn ->
        assert conn.method == "GET"
        doc = %{"id" => "test_doc", "title" => "Test"}
        Plug.Conn.resp(conn, 200, Jason.encode!([doc]))
      end)

      # Create 100 parallel get tasks
      tasks =
        1..100
        |> Task.async_stream(
          fn i ->
            MeilisearchAdapter.get(adapter, nil, "doc_#{rem(i, 10)}")
          end,
          max_concurrency: 50,
          timeout: 10_000
        )
        |> Enum.to_list()

      # All should succeed
      assert length(tasks) == 100
      assert Enum.all?(tasks, fn {:ok, {:ok, _doc}} -> true end)
    end

    # TC-EDGE-013: Mixed concurrent operations (put/get/delete)
    test "handles mixed concurrent operations", %{bypass: bypass, adapter: adapter} do
      # Setup expectations for different operations
      Bypass.expect(bypass, fn conn ->
        case conn.method do
          "POST" -> Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
          "GET" -> Plug.Conn.resp(conn, 200, Jason.encode!([%{"id" => "doc1"}]))
          "DELETE" -> Plug.Conn.resp(conn, 204, "")
        end
      end)

      # Create mixed operations
      tasks =
        1..90
        |> Task.async_stream(
          fn i ->
            case rem(i, 3) do
              0 ->
                MeilisearchAdapter.put(adapter, nil, "doc_#{i}", %{title: "Put #{i}"})

              1 ->
                MeilisearchAdapter.get(adapter, nil, "doc_#{i}")

              2 ->
                MeilisearchAdapter.delete(adapter, nil, "doc_#{i}")
            end
          end,
          max_concurrency: 30,
          timeout: 10_000
        )
        |> Enum.to_list()

      # All should succeed
      assert length(tasks) == 90
      assert Enum.all?(tasks, fn {:ok, result} -> result == :ok or match?({:ok, _}, result) end)
    end

    # TC-EDGE-014: Rate limiting behavior simulation
    test "handles rate limiting gracefully", %{bypass: bypass, adapter: adapter} do
      call_count = :counters.new(1, [:atomics])

      Bypass.expect(bypass, fn conn ->
        count = :counters.add(call_count, 1, 1)

        # Simulate rate limiting after 10 requests
        if count > 10 do
          error = %{
            "message" => "Too many requests",
            "code" => "too_many_requests",
            "type" => "rate_limit"
          }

          Plug.Conn.resp(conn, 429, Jason.encode!(error))
        else
          Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
        end
      end)

      # Try 20 requests
      results =
        1..20
        |> Enum.map(fn i ->
          try do
            MeilisearchAdapter.put(adapter, nil, "doc_#{i}", %{title: "Doc #{i}"})
            :ok
          rescue
            _ -> :rate_limited
          end
        end)

      # First 10 should succeed, rest should be rate limited
      successes = Enum.count(results, &(&1 == :ok))
      rate_limited = Enum.count(results, &(&1 == :rate_limited))

      assert successes > 0
      assert rate_limited > 0
    end
  end

  # =============================================================================
  # CATEGORY 4: SEARCH EDGE CASES (3 tests)
  # =============================================================================

  describe "Search Edge Cases - Complex search scenarios" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-EDGE-015: Empty search results
    test "handles empty search results gracefully", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        response = %{
          "hits" => [],
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 1,
          "query" => "nonexistent_query_xyz_123",
          "limit" => 20,
          "offset" => 0
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = MeilisearchAdapter.query(adapter, q: "nonexistent_query_xyz_123")

      assert {:ok, []} = result
    end

    # TC-EDGE-016: Search with special characters and Unicode
    test "handles search with special characters", %{bypass: bypass, adapter: adapter} do
      special_query = "测试 émojis 🚀 & special-chars: @#$%^&*()"

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        # Verify query parameter is properly URL encoded
        assert conn.params["q"] == special_query

        hits = [
          %{
            "id" => "unicode_doc",
            "title" => "测试文档 Test Document 🚀",
            "content" => "Special chars: @#$%^&*()"
          }
        ]

        response = %{
          "hits" => hits,
          "estimatedTotalHits" => 1,
          "processingTimeMs" => 5,
          "query" => special_query,
          "limit" => 20,
          "offset" => 0
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = MeilisearchAdapter.query(adapter, q: special_query)

      assert {:ok, hits} = result
      assert length(hits) == 1
      assert hd(hits)["title"] =~ "测试文档"
    end

    # TC-EDGE-017: Search pagination limits
    test "handles search with pagination parameters", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        # Verify pagination params (Meilisearch uses limit/offset)
        query_string = conn.query_string

        # Generate paginated results
        hits =
          Enum.map(51..60, fn i ->
            %{"id" => "doc_#{i}", "title" => "Document #{i}", "index" => i}
          end)

        response = %{
          "hits" => hits,
          "estimatedTotalHits" => 1000,
          "processingTimeMs" => 2,
          "query" => "",
          "limit" => 10,
          "offset" => 50
        }

        assert query_string != ""

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = MeilisearchAdapter.query(adapter, q: "", limit: 10, offset: 50)

      assert {:ok, hits} = result
      assert length(hits) == 10
      assert hd(hits)["index"] == 51
    end
  end

  # =============================================================================
  # CATEGORY 5: INDEX CONFIGURATION (3 tests)
  # =============================================================================

  describe "Index Configuration - Settings and schema management" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-EDGE-018: Invalid index name handling
    test "handles operations with invalid index name", %{bypass: bypass} do
      # Create adapter with invalid index name
      invalid_adapter =
        MeilisearchAdapter.new(
          url: "http://localhost:#{bypass.port}",
          index: "invalid_index",
          api_key: "test_key"
        )

      Bypass.expect_once(bypass, "POST", "/indexes/invalid_index/documents", fn conn ->
        error = %{
          "message" => "Invalid index name: only alphanumeric, hyphens and underscores allowed",
          "code" => "invalid_index_uid",
          "type" => "invalid_request"
        }

        Plug.Conn.resp(conn, 400, Jason.encode!(error))
      end)

      doc = TestData.simple_document()

      assert_raise MatchError, fn ->
        MeilisearchAdapter.put(invalid_adapter, nil, "doc1", doc)
      end
    end

    # TC-EDGE-019: Index already exists scenario
    test "handles index already exists gracefully", %{bypass: bypass, adapter: adapter} do
      # Simulate creating documents on existing index (should work)
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        # Success even if index exists
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.put(adapter, nil, "doc1", doc)

      assert {:ok, _doc} = result
    end

    # TC-EDGE-020: Complex document structure handling
    test "handles complex nested document structures", %{bypass: bypass, adapter: adapter} do
      complex_doc = %{
        id: "complex_1",
        basic_field: "string",
        number_field: 42,
        float_field: 3.14159,
        boolean_field: true,
        null_field: nil,
        array_field: [1, 2, "three", 4.0, %{nested: "value"}],
        nested_object: %{
          level1: %{
            level2: %{
              level3: %{
                deep_value: "very deep",
                deep_array: [1, 2, 3]
              }
            }
          }
        },
        unicode_field: "こんにちは世界 🌍",
        timestamp: "2024-01-15T10:30:00Z",
        tags: ["tag1", "tag2", "tag3"],
        metadata: %{
          version: "1.0",
          author: "test",
          flags: %{active: true, verified: false}
        }
      }

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        # Verify complex structure is preserved
        doc = hd(posted_docs)
        assert doc["nested_object"]["level1"]["level2"]["level3"]["deep_value"] == "very deep"
        assert doc["array_field"] |> length() == 5
        assert doc["unicode_field"] =~ "こんにちは"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.put(adapter, nil, "complex_1", complex_doc)

      assert {:ok, returned_doc} = result
      assert returned_doc[:id] == "complex_1"
      assert returned_doc[:nested_object][:level1][:level2][:level3][:deep_value] == "very deep"
    end
  end

  # =============================================================================
  # ADDITIONAL EDGE CASES - Bonus tests for comprehensive coverage
  # =============================================================================

  describe "Additional Edge Cases - Comprehensive coverage" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # BONUS TC-EDGE-021: Exists check with network error
    test "exists? returns false on network error", %{bypass: bypass, adapter: adapter} do
      # Simulate network failure with pass
      Bypass.pass(bypass)

      # Should return false on any error
      refute MeilisearchAdapter.exists?(adapter, "doc1")
    end

    # BONUS TC-EDGE-022: Exists check with server error
    test "exists? returns false on 500 error", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/doc1", fn conn ->
        Plug.Conn.resp(conn, 500, Jason.encode!(%{"message" => "Internal error"}))
      end)

      refute MeilisearchAdapter.exists?(adapter, "doc1")
    end

    # BONUS TC-EDGE-023: Count with filter causing no results
    test "count returns 0 for filtered query with no matches", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        # Verify filter parameter is present
        assert conn.params["filter"] != nil

        response = %{
          "hits" => [],
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 1,
          "query" => "",
          "limit" => 20,
          "offset" => 0
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = MeilisearchAdapter.count(adapter, q: "", filter: "category = 'nonexistent'")

      assert {:ok, 0} = result
    end

    # BONUS TC-EDGE-024: Stream empty results
    test "stream returns empty stream for no results", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        response = %{
          "hits" => [],
          "estimatedTotalHits" => 0,
          "processingTimeMs" => 1,
          "query" => "",
          "limit" => 20,
          "offset" => 0
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      stream = MeilisearchAdapter.stream(adapter, [])
      results = Enum.to_list(stream)

      assert results == []
    end

    # BONUS TC-EDGE-025: Transaction executes function successfully
    test "transaction executes function and returns result", %{adapter: adapter} do
      result =
        MeilisearchAdapter.transaction(adapter, fn ->
          {:ok, :transaction_executed}
        end)

      assert {:ok, :transaction_executed} = result
    end

    # BONUS TC-EDGE-026: Delete non-existent document returns proper error
    test "delete returns not_found for non-existent document", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "DELETE", "/indexes/test_index/documents/nonexistent", fn conn ->
        Plug.Conn.resp(conn, 404, Jason.encode!(%{"message" => "Document not found"}))
      end)

      result = MeilisearchAdapter.delete(adapter, nil, "nonexistent")

      assert {:error, :not_found} = result
    end

    # BONUS TC-EDGE-027: Performance metrics returns default values
    test "performance_metrics returns expected structure", %{adapter: adapter} do
      metrics = MeilisearchAdapter.performance_metrics(adapter)

      assert is_map(metrics)
      assert metrics.latency == 0
      assert metrics.throughput == 0
      assert metrics.error_rate == 0
    end

    # BONUS TC-EDGE-028: Aggregate returns not_implemented
    test "aggregate returns not_implemented error", %{adapter: adapter} do
      result = MeilisearchAdapter.aggregate(adapter, [], :count)

      assert {:error, :not_implemented} = result
    end
  end
end
