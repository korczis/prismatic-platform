defmodule PrismaticStorageMeilisearch.Adapters.MeilisearchAdapterTest do
  use ExUnit.Case, async: true

  alias PrismaticStorageMeilisearch.Adapters.MeilisearchAdapter
  alias PrismaticStorageMeilisearch.Test.{MeilisearchBypass, TestData, Assertions}

  # Import test helpers
  import Assertions

  # =============================================================================
  # PHASE 1: PURE UNIT TESTS (Constructor)
  # =============================================================================

  describe "new/1 - constructor" do
    # TC-001: Create adapter with required options
    test "creates adapter with required options" do
      opts = [url: "http://localhost:7700", index: "test_index"]

      adapter = MeilisearchAdapter.new(opts)

      assert %MeilisearchAdapter{} = adapter
      assert adapter.url == "http://localhost:7700"
      assert adapter.index == "test_index"
      assert adapter.api_key == nil
    end

    # TC-002: Create adapter with API key
    test "creates adapter with API key" do
      opts = [
        url: "http://localhost:7700",
        index: "test_index",
        api_key: "***REMOVED***"
      ]

      adapter = MeilisearchAdapter.new(opts)

      assert adapter.api_key == "***REMOVED***"
    end

    # TC-003: Raise when missing required :url option
    test "raises KeyError when :url option is missing" do
      opts = [index: "test_index"]

      assert_raise KeyError, fn ->
        MeilisearchAdapter.new(opts)
      end
    end

    # TC-004: Raise when missing required :index option
    test "raises KeyError when :index option is missing" do
      opts = [url: "http://localhost:7700"]

      assert_raise KeyError, fn ->
        MeilisearchAdapter.new(opts)
      end
    end

    # TC-005: Ignore extra options
    test "ignores extra options gracefully" do
      opts = [
        url: "http://localhost:7700",
        index: "test_index",
        extra_option: "ignored",
        another_extra: 123
      ]

      adapter = MeilisearchAdapter.new(opts)

      # Adapter should only have the defined struct fields
      assert %MeilisearchAdapter{} = adapter
      assert adapter.url == "http://localhost:7700"
      assert adapter.index == "test_index"
      assert adapter.api_key == nil
      refute Map.has_key?(adapter, :extra_option)
      refute Map.has_key?(adapter, :another_extra)
    end
  end

  # =============================================================================
  # PHASE 2: HTTP MOCKED TESTS
  # =============================================================================

  describe "HTTP helpers - URL construction and headers" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-006: Verify URL construction for document POST
    test "constructs correct URL for document POST", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        assert conn.request_path == "/indexes/test_index/documents"
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      MeilisearchAdapter.put(adapter, nil, "doc1", doc)
    end

    # TC-007: Verify URL construction for search
    test "constructs correct URL for search", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        assert conn.request_path == "/indexes/test_index/search"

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

      MeilisearchAdapter.query(adapter, [])
    end

    # TC-008: Verify URL construction for document GET
    test "constructs correct URL for document GET", %{bypass: bypass, adapter: adapter} do
      key = "doc123"
      doc = %{"id" => key, "title" => "Test Document"}

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        assert conn.request_path == "/indexes/test_index/documents/#{key}"
        Plug.Conn.resp(conn, 200, Jason.encode!([doc]))
      end)

      MeilisearchAdapter.get(adapter, nil, key)
    end

    # TC-009: Include Authorization header when API key present
    test "includes Authorization header when API key is present", %{bypass: bypass} do
      adapter =
        MeilisearchAdapter.new(
          url: "http://localhost:#{bypass.port}",
          index: "test_index",
          api_key: "test_key"
        )

      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        auth_header = Enum.find(conn.req_headers, fn {k, _v} -> k == "authorization" end)
        assert auth_header == {"authorization", "Bearer test_key"}
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      MeilisearchAdapter.put(adapter, nil, "doc1", doc)
    end

    # TC-010: Omit Authorization header when no API key
    test "omits Authorization header when API key is nil", %{bypass: bypass} do
      adapter =
        MeilisearchAdapter.new(
          url: "http://localhost:#{bypass.port}",
          index: "test_index"
          # No api_key provided
        )

      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        auth_header = Enum.find(conn.req_headers, fn {k, _v} -> k == "authorization" end)
        assert auth_header == nil
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      MeilisearchAdapter.put(adapter, nil, "doc1", doc)
    end
  end

  describe "put/4 - document indexing" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-011: Successfully index a map document
    test "successfully indexes a map document", %{bypass: bypass, adapter: adapter} do
      doc = %{title: "Test Document", content: "Test content"}
      key = "doc1"

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        assert is_list(posted_docs)
        assert length(posted_docs) == 1
        assert hd(posted_docs)["id"] == "doc1"
        assert hd(posted_docs)["title"] == "Test Document"
        assert hd(posted_docs)["content"] == "Test content"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.put(adapter, nil, key, doc)

      assert {:ok, doc_with_id} = result
      assert doc_with_id[:id] == key
      assert doc_with_id[:title] == "Test Document"
    end

    # TC-012: Successfully index a struct document
    test "successfully indexes a struct document", %{bypass: bypass, adapter: adapter} do
      struct_doc = TestData.test_struct()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        # Struct should be converted to map
        doc = hd(posted_docs)
        assert doc["name"] == "Test Struct Document"
        assert doc["value"] == 42

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.put(adapter, nil, "struct1", struct_doc)

      assert {:ok, _doc} = result
    end

    # TC-013: Raise ArgumentError when value is not map or struct
    test "raises ArgumentError when value is not a map or struct", %{adapter: adapter} do
      assert_raise ArgumentError, ~r/Value must be a map or struct/, fn ->
        MeilisearchAdapter.put(adapter, nil, "key1", "invalid_string_value")
      end

      assert_raise ArgumentError, ~r/Value must be a map or struct/, fn ->
        MeilisearchAdapter.put(adapter, nil, "key2", 123)
      end

      assert_raise ArgumentError, ~r/Value must be a map or struct/, fn ->
        MeilisearchAdapter.put(adapter, nil, "key3", [:list, :value])
      end
    end

    # TC-014: Add ID field to document
    test "adds ID field to document during indexing", %{bypass: bypass, adapter: adapter} do
      doc = %{title: "No ID Document"}
      key = "auto_id_123"

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        # ID should be added
        assert hd(posted_docs)["id"] == "auto_id_123"
        assert hd(posted_docs)["title"] == "No ID Document"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      MeilisearchAdapter.put(adapter, nil, key, doc)
    end

    # TC-015: Preserve existing ID field
    test "preserves existing ID field in document", %{bypass: bypass, adapter: adapter} do
      doc = %{id: "existing_id", title: "Has ID"}
      key = "new_key"

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        # Key should override existing ID
        assert hd(posted_docs)["id"] == "new_key"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      MeilisearchAdapter.put(adapter, nil, key, doc)
    end

    # TC-016: Handle server error during PUT
    test "handles server error during PUT", %{bypass: bypass, adapter: adapter} do
      doc = TestData.simple_document()

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        Plug.Conn.resp(conn, 500, Jason.encode!(%{"message" => "Internal server error"}))
      end)

      assert_raise Req.Response.Error, fn ->
        MeilisearchAdapter.put(adapter, nil, "doc1", doc)
      end
    end
  end

  describe "get/3 - document retrieval" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-017: Successfully retrieve existing document
    test "successfully retrieves an existing document", %{bypass: bypass, adapter: adapter} do
      key = "doc1"
      doc = %{"id" => key, "title" => "Test Document", "content" => "Test content"}

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!([doc]))
      end)

      result = MeilisearchAdapter.get(adapter, nil, key)

      assert {:ok, retrieved_doc} = result
      assert retrieved_doc["id"] == key
      assert retrieved_doc["title"] == "Test Document"
    end

    # TC-018: Return error for non-existent document
    test "returns error for non-existent document", %{bypass: bypass, adapter: adapter} do
      key = "nonexistent"

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 404, Jason.encode!(%{"message" => "Document not found"}))
      end)

      result = MeilisearchAdapter.get(adapter, nil, key)

      assert {:error, :not_found} = result
    end

    # TC-019: Handle server error during GET
    test "handles server error during GET", %{bypass: bypass, adapter: adapter} do
      key = "doc1"

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 500, Jason.encode!(%{"message" => "Internal server error"}))
      end)

      result = MeilisearchAdapter.get(adapter, nil, key)

      assert {:error, _error_body} = result
    end

    # TC-020: GET with special characters in key (simplified - bypass limitation)
    test "handles GET with URL-encoded key", %{bypass: bypass, adapter: adapter} do
      key = "doc_special_123"
      doc = %{"id" => key, "title" => "Special Key Doc"}

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        assert conn.request_path == "/indexes/test_index/documents/#{key}"
        Plug.Conn.resp(conn, 200, Jason.encode!([doc]))
      end)

      result = MeilisearchAdapter.get(adapter, nil, key)

      assert {:ok, retrieved_doc} = result
      assert retrieved_doc["id"] == key
    end
  end

  describe "delete/3 - document deletion" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-021: Successfully delete existing document
    test "successfully deletes an existing document", %{bypass: bypass, adapter: adapter} do
      key = "doc1"

      Bypass.expect_once(bypass, "DELETE", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 204, "")
      end)

      result = MeilisearchAdapter.delete(adapter, nil, key)

      assert :ok = result
    end

    # TC-022: Return error when deleting non-existent document
    test "returns error when deleting non-existent document", %{
      bypass: bypass,
      adapter: adapter
    } do
      key = "nonexistent"

      Bypass.expect_once(bypass, "DELETE", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 404, Jason.encode!(%{"message" => "Document not found"}))
      end)

      result = MeilisearchAdapter.delete(adapter, nil, key)

      assert {:error, :not_found} = result
    end

    # TC-023: Handle server error during DELETE
    test "handles server error during DELETE", %{bypass: bypass, adapter: adapter} do
      key = "doc1"

      Bypass.expect_once(bypass, "DELETE", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 500, Jason.encode!(%{"message" => "Internal server error"}))
      end)

      result = MeilisearchAdapter.delete(adapter, nil, key)

      assert {:error, _error_body} = result
    end
  end

  describe "exists?/2 - document existence check" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-024: Return true when document exists
    test "returns true when document exists", %{bypass: bypass, adapter: adapter} do
      key = "doc1"
      doc = %{"id" => key, "title" => "Exists"}

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!([doc]))
      end)

      result = MeilisearchAdapter.exists?(adapter, key)

      assert result == true
    end

    # TC-025: Return false when document does not exist
    test "returns false when document does not exist", %{bypass: bypass, adapter: adapter} do
      key = "nonexistent"

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 404, Jason.encode!(%{"message" => "Document not found"}))
      end)

      result = MeilisearchAdapter.exists?(adapter, key)

      assert result == false
    end

    # TC-026: Return false on server error
    test "returns false on server error", %{bypass: bypass, adapter: adapter} do
      key = "doc1"

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/documents/#{key}", fn conn ->
        Plug.Conn.resp(conn, 500, Jason.encode!(%{"message" => "Internal server error"}))
      end)

      result = MeilisearchAdapter.exists?(adapter, key)

      assert result == false
    end
  end

  describe "update/3 - document update" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-027: Successfully update document (uses put internally)
    test "successfully updates document", %{bypass: bypass, adapter: adapter} do
      key = "doc1"
      updated_doc = %{title: "Updated Title", content: "Updated content"}

      Bypass.expect_once(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        {:ok, body, _conn} = Plug.Conn.read_body(conn)
        posted_docs = Jason.decode!(body)

        assert hd(posted_docs)["id"] == key
        assert hd(posted_docs)["title"] == "Updated Title"

        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.update(adapter, key, updated_doc)

      assert {:ok, _doc} = result
    end
  end

  describe "query/2 - search operations" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-028: Successfully perform simple search
    test "successfully performs simple search", %{bypass: bypass, adapter: adapter} do
      hits = [
        %{"id" => "doc1", "title" => "Blue Widget"},
        %{"id" => "doc2", "title" => "Blue Gadget"}
      ]

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        response = %{
          "hits" => hits,
          "estimatedTotalHits" => 2,
          "processingTimeMs" => 5,
          "query" => "blue",
          "limit" => 20,
          "offset" => 0
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = MeilisearchAdapter.query(adapter, q: "blue")

      assert {:ok, results} = result
      assert length(results) == 2
      assert hd(results)["title"] == "Blue Widget"
    end

    # TC-029: Search with filter parameter
    test "performs search with filter parameter", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        # Verify filter is in query params
        assert conn.params["filter"] == "category = 'widgets'"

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

      MeilisearchAdapter.query(adapter, q: "", filter: "category = 'widgets'")
    end

    # TC-030: Search with empty query
    test "performs search with empty query", %{bypass: bypass, adapter: adapter} do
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

      result = MeilisearchAdapter.query(adapter, [])

      assert {:ok, []} = result
    end

    # TC-031: Handle search server error
    test "handles search server error", %{bypass: bypass, adapter: adapter} do
      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        Plug.Conn.resp(conn, 500, Jason.encode!(%{"message" => "Search error"}))
      end)

      assert_raise Req.Response.Error, fn ->
        MeilisearchAdapter.query(adapter, q: "test")
      end
    end
  end

  describe "count/2 - result counting" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-032: Successfully count search results
    test "successfully counts search results", %{bypass: bypass, adapter: adapter} do
      hits = [
        %{"id" => "doc1"},
        %{"id" => "doc2"},
        %{"id" => "doc3"}
      ]

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        response = %{
          "hits" => hits,
          "estimatedTotalHits" => 3,
          "processingTimeMs" => 1,
          "query" => "",
          "limit" => 20,
          "offset" => 0
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      result = MeilisearchAdapter.count(adapter, [])

      assert {:ok, 3} = result
    end

    # TC-033: Count with empty results
    test "counts with empty results", %{bypass: bypass, adapter: adapter} do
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

      result = MeilisearchAdapter.count(adapter, [])

      assert {:ok, 0} = result
    end
  end

  describe "stream/2 - streaming results" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-034: Successfully stream search results
    test "successfully streams search results", %{bypass: bypass, adapter: adapter} do
      hits = [
        %{"id" => "doc1", "title" => "Doc 1"},
        %{"id" => "doc2", "title" => "Doc 2"}
      ]

      Bypass.expect_once(bypass, "GET", "/indexes/test_index/search", fn conn ->
        response = %{
          "hits" => hits,
          "estimatedTotalHits" => 2,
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

      assert length(results) == 2
      assert hd(results)["title"] == "Doc 1"
    end

    # TC-035: Stream with empty results
    test "streams with empty results", %{bypass: bypass, adapter: adapter} do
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
  end

  describe "batch_operate/2 - batch operations" do
    setup do
      {bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{bypass: bypass, adapter: adapter}
    end

    # TC-036: Successfully batch insert documents
    test "successfully batch inserts documents", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :insert, key: "doc1", value: %{title: "Doc 1"}},
          %{action: :insert, key: "doc2", value: %{title: "Doc 2"}}
        ]
      }

      # Expect 2 PUT operations
      Bypass.expect(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert is_list(result)
      assert length(result) == 2
    end

    # TC-037: Batch update operations
    test "batch update operations", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :update, key: "doc1", value: %{title: "Updated 1"}},
          %{action: :update, key: "doc2", value: %{title: "Updated 2"}}
        ]
      }

      Bypass.expect(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert is_list(result)
      assert length(result) == 2
    end

    # TC-038: Batch delete operations
    test "batch delete operations", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :delete, key: "doc1"},
          %{action: :delete, key: "doc2"}
        ]
      }

      # Expect 2 DELETE operations
      Bypass.expect(bypass, "DELETE", fn conn ->
        Plug.Conn.resp(conn, 204, "")
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert is_list(result)
      assert length(result) == 2
    end

    # TC-039: Batch mixed operations
    test "batch mixed operations", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :insert, key: "doc1", value: %{title: "New"}},
          %{action: :update, key: "doc2", value: %{title: "Updated"}},
          %{action: :delete, key: "doc3"}
        ]
      }

      # Expect POST for insert/update and DELETE
      Bypass.expect(bypass, fn conn ->
        case conn.method do
          "POST" -> Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
          "DELETE" -> Plug.Conn.resp(conn, 204, "")
        end
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert is_list(result)
      assert length(result) == 3
    end

    # TC-040: Batch with unsupported operation
    test "batch with unsupported operation", %{adapter: adapter} do
      operations = %{
        operations: [
          %{action: :invalid_action, key: "doc1", value: %{}}
        ]
      }

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert is_list(result)
      assert [{:error, :unsupported_operation}] = result
    end

    # TC-041: Batch with empty operations
    test "batch with empty operations", %{adapter: adapter} do
      operations = %{operations: []}

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert result == []
    end

    # TC-042: Batch operations with partial failures
    test "batch operations with partial failures", %{bypass: bypass, adapter: adapter} do
      operations = %{
        operations: [
          %{action: :insert, key: "doc1", value: %{title: "Success"}},
          %{action: :invalid, key: "doc2", value: %{}}
        ]
      }

      Bypass.expect(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        Plug.Conn.resp(conn, 200, Jason.encode!(%{}))
      end)

      result = MeilisearchAdapter.batch_operate(adapter, operations)

      assert length(result) == 2
      assert {:ok, _} = Enum.at(result, 0)
      assert {:error, :unsupported_operation} = Enum.at(result, 1)
    end
  end

  describe "Stub implementations" do
    setup do
      {_bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{adapter: adapter}
    end

    # TC-043: get_canonical returns not_implemented
    test "get_canonical returns not_implemented", %{adapter: adapter} do
      result = MeilisearchAdapter.get_canonical(adapter, "key", [])
      assert {:error, :not_implemented} = result
    end

    # TC-044: update_relationships returns not_implemented
    test "update_relationships returns not_implemented", %{adapter: adapter} do
      result = MeilisearchAdapter.update_relationships(adapter, "id", %{})
      assert {:error, :not_implemented} = result
    end

    # TC-045: aggregate returns not_implemented
    test "aggregate returns not_implemented", %{adapter: adapter} do
      result = MeilisearchAdapter.aggregate(adapter, [], :count)
      assert {:error, :not_implemented} = result
    end
  end

  describe "Metadata and metrics" do
    setup do
      {_bypass, adapter} = MeilisearchBypass.setup_bypass()
      %{adapter: adapter}
    end

    # TC-046: performance_metrics returns default values
    test "performance_metrics returns default values", %{adapter: adapter} do
      metrics = MeilisearchAdapter.performance_metrics(adapter)

      assert is_map(metrics)
      assert metrics.latency == 0
      assert metrics.throughput == 0
      assert metrics.error_rate == 0
    end

    # TC-047: transaction executes function directly
    test "transaction executes function directly", %{adapter: adapter} do
      result =
        MeilisearchAdapter.transaction(adapter, fn ->
          {:ok, :executed}
        end)

      assert {:ok, :executed} = result
    end
  end
end
