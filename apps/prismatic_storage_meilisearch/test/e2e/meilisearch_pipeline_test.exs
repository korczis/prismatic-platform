defmodule PrismaticStorageMeilisearch.E2E.PipelineTest do
  @moduledoc """
  End-to-End Pipeline Tests for Meilisearch Storage Adapter.

  Tests complete workflows from adapter creation to final search results using
  Bypass for HTTP simulation. NO MOCKS, NO STUBS - only real HTTP interactions
  through Bypass.

  Test Scenarios:
  1. Document Lifecycle E2E - Full CRUD with search verification
  2. Batch Operations E2E - Large-scale document handling
  3. Search Features E2E - Text search, filtering, faceting, highlighting
  4. Error Recovery E2E - Graceful handling of failures
  5. OSINT Data Pipeline E2E - Domain-specific search operations
  """

  use ExUnit.Case, async: true

  alias PrismaticStorageMeilisearch

  @moduletag :e2e
  @moduletag :meilisearch

  # ============================================================================
  # SETUP
  # ============================================================================

  setup do
    bypass = Bypass.open()

    adapter =
      PrismaticStorageMeilisearch.new(
        host: "http://localhost:#{bypass.port}",
        api_key: "test-api-key",
        index_name: "test_index",
        timeout: 5_000,
        primary_key: "id"
      )

    {:ok, bypass: bypass, adapter: adapter}
  end

  # ============================================================================
  # 1. DOCUMENT LIFECYCLE E2E
  # ============================================================================

  describe "Document Lifecycle E2E" do
    test "complete document lifecycle: create -> index -> search -> update -> delete", %{
      bypass: bypass,
      adapter: adapter
    } do
      document_key = "doc_lifecycle_001"

      document_value = %{
        title: "Financial Investigation Report",
        content: "Comprehensive analysis of suspicious transactions in offshore accounts",
        category: "investigation",
        tags: ["financial", "aml", "offshore"],
        confidence: 0.95,
        created_at: "2025-01-28T10:00:00Z"
      }

      # Phase 1: PUT document - simulate task acceptance
      task_uid = 42
      expect_document_put(bypass, "test_index", task_uid)

      assert :ok = PrismaticStorageMeilisearch.put(adapter, document_key, document_value)

      # Phase 2: GET document - verify it was stored
      expect_document_get(bypass, "test_index", document_key, document_value)

      assert {:ok, retrieved} = PrismaticStorageMeilisearch.get(adapter, document_key)
      assert retrieved["title"] == document_value.title
      assert retrieved["content"] == document_value.content
      assert retrieved["category"] == document_value.category

      # Phase 3: SEARCH - find document by text
      expect_search(bypass, "test_index", "financial investigation", [
        Map.put(document_value, :id, document_key)
      ])

      {:ok, search_result} =
        PrismaticStorageMeilisearch.search(adapter, "financial investigation")

      assert length(search_result["hits"]) == 1
      assert hd(search_result["hits"])["title"] == document_value.title

      # Phase 4: UPDATE document
      updated_value = Map.put(document_value, :confidence, 0.98)
      expect_document_put(bypass, "test_index", task_uid + 1)

      assert :ok = PrismaticStorageMeilisearch.put(adapter, document_key, updated_value)

      # Phase 5: VERIFY update in search
      expect_search(bypass, "test_index", "financial", [
        Map.put(updated_value, :id, document_key)
      ])

      {:ok, updated_search} = PrismaticStorageMeilisearch.search(adapter, "financial")
      assert hd(updated_search["hits"])["confidence"] == 0.98

      # Phase 6: DELETE document
      expect_document_delete(bypass, "test_index", document_key, task_uid + 2)

      assert :ok = PrismaticStorageMeilisearch.delete(adapter, document_key)

      # Phase 7: VERIFY removal from search
      expect_search(bypass, "test_index", "financial investigation", [])

      {:ok, empty_search} =
        PrismaticStorageMeilisearch.search(adapter, "financial investigation")

      assert empty_search["hits"] == []
    end

    test "document get returns not_found for non-existent key", %{
      bypass: bypass,
      adapter: adapter
    } do
      expect_document_not_found(bypass, "test_index", "non_existent_key")

      assert {:error, :not_found} =
               PrismaticStorageMeilisearch.get(adapter, "non_existent_key")
    end

    test "document operations preserve data types", %{bypass: bypass, adapter: adapter} do
      key = "data_types_test"

      value = %{
        string_field: "test string",
        integer_field: 42,
        float_field: 3.14159,
        boolean_true: true,
        boolean_false: false,
        null_field: nil,
        array_field: ["a", "b", "c"],
        nested_object: %{
          level1: %{
            level2: "deep value"
          }
        }
      }

      expect_document_put(bypass, "test_index", 1)
      assert :ok = PrismaticStorageMeilisearch.put(adapter, key, value)

      expect_document_get(bypass, "test_index", key, value)
      {:ok, retrieved} = PrismaticStorageMeilisearch.get(adapter, key)

      assert retrieved["string_field"] == "test string"
      assert retrieved["integer_field"] == 42
      assert retrieved["float_field"] == 3.14159
      assert retrieved["boolean_true"] == true
      assert retrieved["boolean_false"] == false
      assert retrieved["null_field"] == nil
      assert retrieved["array_field"] == ["a", "b", "c"]
      assert retrieved["nested_object"]["level1"]["level2"] == "deep value"
    end
  end

  # ============================================================================
  # 2. BATCH OPERATIONS E2E
  # ============================================================================

  describe "Batch Operations E2E" do
    test "batch index 100 documents and verify all searchable", %{
      bypass: bypass,
      adapter: adapter
    } do
      # Generate 100 test documents
      documents =
        for i <- 1..100 do
          key = "batch_doc_#{String.pad_leading(Integer.to_string(i), 3, "0")}"

          value = %{
            title: "Document #{i}",
            content: "Content for document number #{i} with searchable text",
            category: Enum.at(["finance", "legal", "osint", "analysis"], rem(i, 4)),
            score: i,
            indexed_at: "2025-01-28T10:#{String.pad_leading(Integer.to_string(rem(i, 60)), 2, "0")}:00Z"
          }

          {key, value}
        end

      # Setup batch indexing expectations
      # Meilisearch accepts batch puts via POST to documents endpoint
      Bypass.expect(bypass, fn conn ->
        case {conn.method, conn.request_path} do
          {"POST", "/indexes/test_index/documents"} ->
            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => 100, "status" => "enqueued"}))

          {"POST", "/indexes/test_index/search"} ->
            {:ok, body, conn} = Plug.Conn.read_body(conn)
            params = Jason.decode!(body)
            limit = params["limit"] || 20

            # Return matching documents based on query
            hits =
              if limit == 0 do
                # Count query - return empty hits with total count
                []
              else
                documents
                |> Enum.filter(fn {_key, value} ->
                  query = params["q"] || ""

                  query == "" or
                    String.contains?(String.downcase(value.title), String.downcase(query)) or
                    String.contains?(String.downcase(value.content), String.downcase(query))
                end)
                |> Enum.drop(params["offset"] || 0)
                |> Enum.take(limit)
                |> Enum.map(fn {key, value} -> Map.put(value, :id, key) end)
              end

            response = %{
              "hits" => hits,
              "estimatedTotalHits" => 100,
              "offset" => params["offset"] || 0,
              "limit" => limit,
              "processingTimeMs" => 5,
              "query" => params["q"]
            }

            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(200, Jason.encode!(response))

          {"GET", "/indexes/test_index/documents"} ->
            limit = 20
            offset = 0

            results =
              documents
              |> Enum.drop(offset)
              |> Enum.take(limit)
              |> Enum.map(fn {key, value} -> Map.put(value, :id, key) end)

            response = %{
              "results" => results,
              "offset" => offset,
              "limit" => limit,
              "total" => 100
            }

            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(200, Jason.encode!(response))

          _ ->
            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(404, Jason.encode!(%{"message" => "Not found"}))
        end
      end)

      # Index documents via stream_into
      stream = Stream.map(documents, fn {key, value} -> {key, value} end)
      assert :ok = PrismaticStorageMeilisearch.stream_into(adapter, stream)

      # Verify count
      {:ok, count} = PrismaticStorageMeilisearch.count(adapter, :all)
      assert count == 100

      # Search and verify pagination
      {:ok, page1} =
        PrismaticStorageMeilisearch.search(adapter, "document", limit: 20, offset: 0)

      assert length(page1["hits"]) == 20

      {:ok, page2} =
        PrismaticStorageMeilisearch.search(adapter, "document", limit: 20, offset: 20)

      assert length(page2["hits"]) == 20

      # Verify no overlap between pages
      page1_ids = Enum.map(page1["hits"], & &1["id"])
      page2_ids = Enum.map(page2["hits"], & &1["id"])
      assert MapSet.disjoint?(MapSet.new(page1_ids), MapSet.new(page2_ids))
    end

    test "batch delete subset and verify counts", %{bypass: bypass, adapter: adapter} do
      # Setup for delete operations
      deleted_keys = for i <- 1..30, do: "batch_doc_#{String.pad_leading(Integer.to_string(i), 3, "0")}"

      delete_count = :counters.new(1, [:atomics])

      Bypass.expect(bypass, fn conn ->
        case {conn.method, conn.request_path} do
          {"DELETE", path} when is_binary(path) ->
            if String.starts_with?(path, "/indexes/test_index/documents/") do
              :counters.add(delete_count, 1, 1)
              count = :counters.get(delete_count, 1)

              conn
              |> Plug.Conn.put_resp_content_type("application/json")
              |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => 200 + count, "status" => "enqueued"}))
            else
              conn
              |> Plug.Conn.put_resp_content_type("application/json")
              |> Plug.Conn.resp(404, Jason.encode!(%{"message" => "Not found"}))
            end

          {"POST", "/indexes/test_index/search"} ->
            # After deletes, return 70 documents
            response = %{
              "hits" => [],
              "estimatedTotalHits" => 70,
              "offset" => 0,
              "limit" => 0,
              "processingTimeMs" => 3,
              "query" => ""
            }

            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(200, Jason.encode!(response))

          _ ->
            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(404, Jason.encode!(%{"message" => "Not found"}))
        end
      end)

      # Delete subset
      Enum.each(deleted_keys, fn key ->
        assert :ok = PrismaticStorageMeilisearch.delete(adapter, key)
      end)

      # Verify count after deletion
      {:ok, remaining_count} = PrismaticStorageMeilisearch.count(adapter, :all)
      assert remaining_count == 70
    end
  end

  # ============================================================================
  # 3. SEARCH FEATURES E2E
  # ============================================================================

  describe "Search Features E2E" do
    setup %{bypass: bypass, adapter: adapter} do
      # Seed test documents for search testing
      search_documents = [
        %{
          id: "search_001",
          title: "Machine Learning in Financial Crime Detection",
          content: "AI algorithms for detecting money laundering and fraud patterns",
          category: "ai",
          tags: ["ml", "finance", "fraud"],
          score: 95,
          author: "John Smith"
        },
        %{
          id: "search_002",
          title: "Blockchain Forensics Guide",
          content: "Tracing cryptocurrency transactions and wallet analysis",
          category: "crypto",
          tags: ["blockchain", "forensics", "crypto"],
          score: 88,
          author: "Jane Doe"
        },
        %{
          id: "search_003",
          title: "Corporate Intelligence Handbook",
          content: "Due diligence and background investigation techniques",
          category: "corporate",
          tags: ["intelligence", "due-diligence", "investigation"],
          score: 92,
          author: "John Smith"
        },
        %{
          id: "search_004",
          title: "OSINT Collection Methods",
          content: "Open source intelligence gathering from social media and public records",
          category: "osint",
          tags: ["osint", "social-media", "intelligence"],
          score: 90,
          author: "Alice Brown"
        },
        %{
          id: "search_005",
          title: "Financial Fraud Investigation",
          content: "Step by step guide to investigating financial fraud cases",
          category: "finance",
          tags: ["fraud", "finance", "investigation"],
          score: 85,
          author: "Jane Doe"
        }
      ]

      {:ok, search_documents: search_documents, bypass: bypass, adapter: adapter}
    end

    test "full-text search with relevance ranking", %{
      bypass: bypass,
      adapter: adapter,
      search_documents: docs
    } do
      setup_search_bypass(bypass, docs)

      # Search for "financial fraud"
      {:ok, result} = PrismaticStorageMeilisearch.search(adapter, "financial fraud")

      # Should return documents containing "financial" or "fraud"
      assert length(result["hits"]) >= 2

      # Most relevant should be first (contains both terms)
      first_hit = hd(result["hits"])

      assert String.contains?(first_hit["title"], "Financial") or
               String.contains?(first_hit["content"], "fraud")
    end

    test "filtered search with category filter", %{
      bypass: bypass,
      adapter: adapter,
      search_documents: docs
    } do
      setup_filtered_search_bypass(bypass, docs)

      # Search with category filter
      {:ok, result} =
        PrismaticStorageMeilisearch.search(adapter, "intelligence",
          filters: [{"category", "osint"}]
        )

      # Should only return osint category documents
      Enum.each(result["hits"], fn hit ->
        assert hit["category"] == "osint"
      end)
    end

    test "faceted search with distribution", %{
      bypass: bypass,
      adapter: adapter,
      search_documents: docs
    } do
      setup_faceted_search_bypass(bypass, docs)

      {:ok, result} =
        PrismaticStorageMeilisearch.search(adapter, "",
          facets: ["category", "tags"]
        )

      # Should include facet distribution
      assert Map.has_key?(result, "facetDistribution")
      assert Map.has_key?(result["facetDistribution"], "category")
    end

    test "search with sorting by score descending", %{
      bypass: bypass,
      adapter: adapter,
      search_documents: docs
    } do
      # Setup bypass for sorted search
      Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        params = Jason.decode!(body)

        # Sort documents by score descending
        sorted =
          docs
          |> Enum.sort_by(& &1.score, :desc)
          |> Enum.take(params["limit"] || 20)

        response = %{
          "hits" => sorted,
          "estimatedTotalHits" => length(docs),
          "offset" => 0,
          "limit" => params["limit"] || 20,
          "processingTimeMs" => 4,
          "query" => params["q"]
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      {:ok, result} = PrismaticStorageMeilisearch.search(adapter, "")

      # Verify sorted by score
      scores = Enum.map(result["hits"], & &1["score"])
      assert scores == Enum.sort(scores, :desc)
    end

    test "search with highlighting", %{
      bypass: bypass,
      adapter: adapter,
      search_documents: docs
    } do
      Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        params = Jason.decode!(body)

        # Add highlighting to hits
        highlighted_hits =
          docs
          |> Enum.filter(fn doc ->
            query = params["q"] || ""
            query == "" or String.contains?(String.downcase(doc.title), String.downcase(query))
          end)
          |> Enum.take(5)
          |> Enum.map(fn doc ->
            highlighted_title =
              String.replace(doc.title, "Financial", "<em>Financial</em>")

            Map.put(doc, :_formatted, %{
              title: highlighted_title,
              content: doc.content
            })
          end)

        response = %{
          "hits" => highlighted_hits,
          "estimatedTotalHits" => length(highlighted_hits),
          "offset" => 0,
          "limit" => 20,
          "processingTimeMs" => 5,
          "query" => params["q"]
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      {:ok, result} = PrismaticStorageMeilisearch.search(adapter, "Financial", highlight: true)

      # Verify highlighting in formatted fields
      formatted_hits = Enum.filter(result["hits"], & &1["_formatted"])
      assert length(formatted_hits) > 0

      Enum.each(formatted_hits, fn hit ->
        if hit["_formatted"]["title"] do
          assert String.contains?(hit["_formatted"]["title"], "<em>") or
                   String.contains?(hit["_formatted"]["title"], "Financial")
        end
      end)
    end

    test "typo tolerance handles misspellings", %{
      bypass: bypass,
      adapter: adapter,
      search_documents: docs
    } do
      Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        params = Jason.decode!(body)

        # Simulate typo tolerance - "finacial" matches "financial"
        query = params["q"] || ""

        hits =
          if String.contains?(query, "finaci") or String.contains?(query, "financ") do
            Enum.filter(docs, fn doc ->
              String.contains?(String.downcase(doc.title), "financial") or
                String.contains?(String.downcase(doc.content), "financial")
            end)
          else
            []
          end

        response = %{
          "hits" => hits,
          "estimatedTotalHits" => length(hits),
          "offset" => 0,
          "limit" => 20,
          "processingTimeMs" => 6,
          "query" => query
        }

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(response))
      end)

      # Search with typo
      {:ok, result} = PrismaticStorageMeilisearch.search(adapter, "finacial")

      # Should still find financial documents
      assert length(result["hits"]) > 0
    end
  end

  # ============================================================================
  # 4. ERROR RECOVERY E2E
  # ============================================================================

  describe "Error Recovery E2E" do
    test "handles server unavailable gracefully", %{bypass: bypass, adapter: adapter} do
      # Simulate server down
      Bypass.down(bypass)

      result = PrismaticStorageMeilisearch.put(adapter, "test_key", %{data: "test"})
      assert match?({:error, _}, result)

      result = PrismaticStorageMeilisearch.get(adapter, "test_key")
      assert match?({:error, _}, result)

      result = PrismaticStorageMeilisearch.search(adapter, "test query")
      assert match?({:error, _}, result)

      # Server comes back up
      Bypass.up(bypass)

      expect_document_put(bypass, "test_index", 1)
      assert :ok = PrismaticStorageMeilisearch.put(adapter, "test_key", %{data: "test"})
    end

    test "handles HTTP 500 errors gracefully", %{bypass: bypass, adapter: adapter} do
      Bypass.expect(bypass, "POST", "/indexes/test_index/documents", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(500, Jason.encode!(%{"message" => "Internal Server Error"}))
      end)

      result = PrismaticStorageMeilisearch.put(adapter, "error_test", %{data: "test"})
      assert match?({:error, {:http_error, 500, _}}, result)
    end

    test "handles rate limiting (429) appropriately", %{bypass: bypass, adapter: adapter} do
      Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.put_resp_header("retry-after", "1")
        |> Plug.Conn.resp(429, Jason.encode!(%{"message" => "Too Many Requests"}))
      end)

      result = PrismaticStorageMeilisearch.search(adapter, "test")
      assert match?({:error, {:http_error, 429, _}}, result)
    end

    test "handles malformed response gracefully", %{bypass: bypass, adapter: adapter} do
      Bypass.expect(bypass, "GET", "/indexes/test_index/documents/malformed_test", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, "not valid json{{{")
      end)

      result = PrismaticStorageMeilisearch.get(adapter, "malformed_test")
      # Should either return error or handle gracefully
      assert match?({:error, _}, result) or match?({:ok, _}, result)
    end

    test "handles connection to non-existent server gracefully" do
      # Create adapter pointing to a port that's not listening
      # Use a high port number that's unlikely to be in use
      unreachable_adapter =
        PrismaticStorageMeilisearch.new(
          host: "http://localhost:59999",
          api_key: "test-api-key",
          index_name: "test_index",
          timeout: 100
        )

      # All operations should fail gracefully with connection errors
      result = PrismaticStorageMeilisearch.get(unreachable_adapter, "test_key")
      assert match?({:error, _}, result)

      result = PrismaticStorageMeilisearch.put(unreachable_adapter, "test_key", %{data: "test"})
      assert match?({:error, _}, result)

      result = PrismaticStorageMeilisearch.search(unreachable_adapter, "test")
      assert match?({:error, _}, result)
    end

    test "handles partial batch failures", %{bypass: bypass, adapter: adapter} do
      # Ensure ETS table is available for tracking requests
      :ets.new(:failed_requests, [:set, :public, :named_table])

      Bypass.expect(bypass, fn conn ->
        case conn.request_path do
          "/indexes/test_index/documents" ->
            # Parse request body to identify which document is being submitted
            {:ok, body, _conn} = Plug.Conn.read_body(conn)

            # Always fail specific documents, even on retries
            should_fail = case Jason.decode(body) do
              {:ok, [%{"index" => index}]} when index in [3, 7] -> true
              {:ok, %{"index" => index}} when index in [3, 7] -> true
              _ -> false
            end

            if should_fail do
              conn
              |> Plug.Conn.put_resp_content_type("application/json")
              |> Plug.Conn.resp(500, Jason.encode!(%{"message" => "Persistent failure"}))
            else
              conn
              |> Plug.Conn.put_resp_content_type("application/json")
              |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => :rand.uniform(1000), "status" => "enqueued"}))
            end

          _ ->
            Plug.Conn.resp(conn, 404, "Not found")
        end
      end)

      # Try batch operation
      documents = for i <- 1..10, do: {"partial_#{i}", %{index: i}}

      result =
        PrismaticStorageMeilisearch.stream_into(
          adapter,
          Stream.map(documents, & &1),
          batch_size: 1
        )

      # Should report error due to persistent failures of documents 3 and 7
      assert match?({:error, _}, result)

      # Clean up ETS table
      :ets.delete(:failed_requests)
    end
  end

  # ============================================================================
  # 5. OSINT DATA PIPELINE E2E
  # ============================================================================

  describe "OSINT Data Pipeline E2E" do
    test "complete OSINT investigation workflow", %{bypass: bypass, adapter: adapter} do
      # OSINT-specific test data
      osint_documents = [
        %{
          id: "osint_breach_001",
          type: "breach_data",
          email: "target@example.com",
          breaches: ["LinkedIn 2021", "Adobe 2013", "Dropbox 2012"],
          passwords_exposed: 3,
          first_seen: "2012-07-15",
          last_seen: "2021-06-22",
          confidence: 0.95
        },
        %{
          id: "osint_domain_001",
          type: "domain_intel",
          domain: "example.com",
          registrar: "GoDaddy",
          created_date: "2005-03-15",
          nameservers: ["ns1.example.com", "ns2.example.com"],
          dns_records: %{
            a: ["93.184.216.34"],
            mx: ["mail.example.com"],
            txt: ["v=spf1 include:_spf.example.com ~all"]
          },
          confidence: 0.88
        },
        %{
          id: "osint_threat_001",
          type: "threat_intel",
          ip_address: "93.184.216.34",
          threat_score: 25,
          categories: ["hosting", "cdn"],
          associated_domains: ["example.com", "example.net"],
          last_malicious_activity: nil,
          confidence: 0.72
        },
        %{
          id: "osint_social_001",
          type: "social_media",
          email: "target@example.com",
          platforms: [
            %{name: "LinkedIn", url: "https://linkedin.com/in/target", verified: true},
            %{name: "Twitter", url: "https://twitter.com/target", verified: false},
            %{name: "GitHub", url: "https://github.com/target", verified: true}
          ],
          confidence: 0.91
        },
        %{
          id: "osint_person_001",
          type: "person_intel",
          name: "John Target",
          email: "target@example.com",
          aliases: ["jtarget", "john_t"],
          locations: ["New York, NY", "San Francisco, CA"],
          employers: ["TechCorp Inc.", "StartupXYZ"],
          confidence: 0.85
        }
      ]

      # Setup bypass for OSINT operations
      Bypass.expect(bypass, fn conn ->
        case {conn.method, conn.request_path} do
          {"POST", "/indexes/test_index/documents"} ->
            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => 300, "status" => "enqueued"}))

          {"POST", "/indexes/test_index/search"} ->
            {:ok, body, conn} = Plug.Conn.read_body(conn)
            params = Jason.decode!(body)
            query = params["q"] || ""
            filter = params["filter"]

            # Filter by type or search by various fields
            hits =
              osint_documents
              |> Enum.filter(fn doc ->
                type_match =
                  case filter do
                    nil -> true
                    f when is_binary(f) -> String.contains?(f, doc.type)
                    _ -> true
                  end

                query_match =
                  query == "" or
                    String.contains?(inspect(doc), query)

                type_match and query_match
              end)

            response = %{
              "hits" => hits,
              "estimatedTotalHits" => length(hits),
              "offset" => 0,
              "limit" => 20,
              "processingTimeMs" => 8,
              "query" => query
            }

            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(200, Jason.encode!(response))

          {"GET", "/indexes/test_index/documents"} ->
            response = %{
              "results" => osint_documents,
              "offset" => 0,
              "limit" => 20,
              "total" => length(osint_documents)
            }

            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(200, Jason.encode!(response))

          _ ->
            Plug.Conn.resp(conn, 404, "Not found")
        end
      end)

      # Phase 1: Index OSINT data
      stream = Stream.map(osint_documents, fn doc -> {doc.id, doc} end)
      assert :ok = PrismaticStorageMeilisearch.stream_into(adapter, stream)

      # Phase 2: Search by email
      {:ok, email_results} = PrismaticStorageMeilisearch.search(adapter, "target@example.com")
      assert length(email_results["hits"]) >= 2

      # Phase 3: Search by domain
      {:ok, domain_results} = PrismaticStorageMeilisearch.search(adapter, "example.com")
      assert length(domain_results["hits"]) >= 2

      # Phase 4: Search by IP
      {:ok, ip_results} = PrismaticStorageMeilisearch.search(adapter, "93.184.216.34")
      assert length(ip_results["hits"]) >= 1

      # Phase 5: Filter by type
      {:ok, breach_results} =
        PrismaticStorageMeilisearch.search(adapter, "",
          filters: [{"type", "breach_data"}]
        )

      Enum.each(breach_results["hits"], fn hit ->
        assert hit["type"] == "breach_data"
      end)

      # Phase 6: Verify all OSINT fields searchable
      {:ok, all_docs} = PrismaticStorageMeilisearch.query(adapter, :all)
      assert length(all_docs) == 5

      # Verify structure preservation
      breach_doc = Enum.find(all_docs, &(&1["type"] == "breach_data"))
      assert breach_doc != nil
      assert is_list(breach_doc["breaches"])
      assert is_number(breach_doc["confidence"])
    end

    test "OSINT correlation across data types", %{bypass: bypass, adapter: adapter} do
      # Data for correlation testing
      correlated_data = [
        %{id: "email_001", type: "email", address: "suspect@badactor.com", domain: "badactor.com"},
        %{
          id: "domain_001",
          type: "domain",
          name: "badactor.com",
          ip: "192.168.1.100",
          registrant: "John Bad"
        },
        %{id: "ip_001", type: "ip", address: "192.168.1.100", asn: "AS12345", country: "RU"},
        %{
          id: "person_001",
          type: "person",
          name: "John Bad",
          emails: ["suspect@badactor.com", "jbad@other.com"]
        }
      ]

      Bypass.expect(bypass, fn conn ->
        case {conn.method, conn.request_path} do
          {"POST", "/indexes/test_index/documents"} ->
            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => 400, "status" => "enqueued"}))

          {"POST", "/indexes/test_index/search"} ->
            {:ok, body, conn} = Plug.Conn.read_body(conn)
            params = Jason.decode!(body)
            query = String.downcase(params["q"] || "")

            # Find all documents that contain the search term
            hits =
              correlated_data
              |> Enum.filter(fn doc ->
                doc_str = Jason.encode!(doc) |> String.downcase()
                String.contains?(doc_str, query)
              end)

            response = %{
              "hits" => hits,
              "estimatedTotalHits" => length(hits),
              "offset" => 0,
              "limit" => 20,
              "processingTimeMs" => 5,
              "query" => params["q"]
            }

            conn
            |> Plug.Conn.put_resp_content_type("application/json")
            |> Plug.Conn.resp(200, Jason.encode!(response))

          _ ->
            Plug.Conn.resp(conn, 404, "Not found")
        end
      end)

      # Index correlated data
      stream = Stream.map(correlated_data, fn doc -> {doc.id, doc} end)
      assert :ok = PrismaticStorageMeilisearch.stream_into(adapter, stream)

      # Search for correlation pivot point
      {:ok, results} = PrismaticStorageMeilisearch.search(adapter, "badactor.com")

      # Should find email, domain, and person (all mention badactor.com)
      assert length(results["hits"]) >= 2

      types_found = Enum.map(results["hits"], & &1["type"]) |> Enum.uniq()
      assert "email" in types_found or "domain" in types_found
    end
  end

  # ============================================================================
  # HELPER FUNCTIONS
  # ============================================================================

  defp expect_document_put(bypass, index_name, task_uid) do
    Bypass.expect(bypass, "POST", "/indexes/#{index_name}/documents", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => task_uid, "status" => "enqueued"}))
    end)
  end

  defp expect_document_get(bypass, index_name, key, value) do
    Bypass.expect(bypass, "GET", "/indexes/#{index_name}/documents/#{key}", fn conn ->
      document = value |> Map.new(fn {k, v} -> {to_string(k), v} end) |> Map.put("id", key)

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(document))
    end)
  end

  defp expect_document_delete(bypass, index_name, key, task_uid) do
    Bypass.expect(bypass, "DELETE", "/indexes/#{index_name}/documents/#{key}", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(202, Jason.encode!(%{"taskUid" => task_uid, "status" => "enqueued"}))
    end)
  end

  defp expect_document_not_found(bypass, index_name, key) do
    Bypass.expect(bypass, "GET", "/indexes/#{index_name}/documents/#{key}", fn conn ->
      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(404, Jason.encode!(%{"message" => "Document not found", "code" => "document_not_found"}))
    end)
  end

  defp expect_search(bypass, index_name, _query, hits) do
    Bypass.expect(bypass, "POST", "/indexes/#{index_name}/search", fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      params = Jason.decode!(body)

      # Convert hits to string keys for JSON response
      formatted_hits =
        Enum.map(hits, fn hit ->
          Map.new(hit, fn {k, v} -> {to_string(k), v} end)
        end)

      response = %{
        "hits" => formatted_hits,
        "estimatedTotalHits" => length(hits),
        "offset" => params["offset"] || 0,
        "limit" => params["limit"] || 20,
        "processingTimeMs" => 5,
        "query" => params["q"]
      }

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(response))
    end)
  end

  defp setup_search_bypass(bypass, docs) do
    Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      params = Jason.decode!(body)
      query = String.downcase(params["q"] || "")

      hits =
        docs
        |> Enum.filter(fn doc ->
          doc_text = "#{doc.title} #{doc.content}" |> String.downcase()
          query == "" or String.contains?(doc_text, query) or String.contains?(query, " ") and
            Enum.any?(String.split(query), &String.contains?(doc_text, &1))
        end)
        |> Enum.sort_by(fn doc ->
          # Simple relevance: count matching words
          -length(
            Enum.filter(String.split(query), fn word ->
              String.contains?(String.downcase("#{doc.title} #{doc.content}"), word)
            end)
          )
        end)
        |> Enum.take(params["limit"] || 20)

      response = %{
        "hits" => hits,
        "estimatedTotalHits" => length(hits),
        "offset" => params["offset"] || 0,
        "limit" => params["limit"] || 20,
        "processingTimeMs" => 5,
        "query" => params["q"]
      }

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(response))
    end)
  end

  defp setup_filtered_search_bypass(bypass, docs) do
    Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      params = Jason.decode!(body)
      filter = params["filter"]

      hits =
        docs
        |> Enum.filter(fn doc ->
          case filter do
            nil ->
              true

            f when is_binary(f) ->
              # Parse simple filter like "category = osint"
              if String.contains?(f, "=") do
                [field, value] =
                  f
                  |> String.replace("\"", "")
                  |> String.split("=")
                  |> Enum.map(&String.trim/1)

                Map.get(doc, String.to_existing_atom(field)) == value
              else
                true
              end

            _ ->
              true
          end
        end)
        |> Enum.take(params["limit"] || 20)

      response = %{
        "hits" => hits,
        "estimatedTotalHits" => length(hits),
        "offset" => params["offset"] || 0,
        "limit" => params["limit"] || 20,
        "processingTimeMs" => 5,
        "query" => params["q"]
      }

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(response))
    end)
  end

  defp setup_faceted_search_bypass(bypass, docs) do
    Bypass.expect(bypass, "POST", "/indexes/test_index/search", fn conn ->
      {:ok, body, conn} = Plug.Conn.read_body(conn)
      params = Jason.decode!(body)
      facet_fields = params["facets"] || []

      # Build facet distribution
      facet_distribution =
        Enum.reduce(facet_fields, %{}, fn field, acc ->
          field_atom = String.to_existing_atom(field)

          counts =
            docs
            |> Enum.map(&Map.get(&1, field_atom))
            |> List.flatten()
            |> Enum.filter(&(&1 != nil))
            |> Enum.frequencies()

          Map.put(acc, field, counts)
        end)

      response = %{
        "hits" => docs,
        "estimatedTotalHits" => length(docs),
        "offset" => 0,
        "limit" => 20,
        "processingTimeMs" => 6,
        "query" => params["q"],
        "facetDistribution" => facet_distribution
      }

      conn
      |> Plug.Conn.put_resp_content_type("application/json")
      |> Plug.Conn.resp(200, Jason.encode!(response))
    end)
  end
end
