defmodule PrismaticStorageMeilisearchPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticStorageMeilisearch.

  Uses Bypass for HTTP simulation to test actual adapter behavior.
  NO MOCKS, NO STUBS - real HTTP request/response validation.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticStorageMeilisearch

  # ============================================================================
  # Generators
  # ============================================================================

  defp valid_key do
    gen all(
          prefix <- member_of(["doc", "item", "record", "user", "product"]),
          id <- integer(1..1_000_000)
        ) do
      "#{prefix}_#{id}"
    end
  end

  defp valid_string_key do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 100)
  end

  defp valid_document do
    fixed_map(%{
      title: StreamData.string(:alphanumeric, min_length: 1, max_length: 100),
      content: StreamData.string(:alphanumeric, min_length: 0, max_length: 500),
      category: member_of(["news", "blog", "product", "review"]),
      score: float(min: 0.0, max: 1.0),
      active: boolean()
    })
  end

  defp valid_host do
    gen all(port <- integer(1024..65_535)) do
      "http://localhost:#{port}"
    end
  end

  defp valid_index_name do
    StreamData.string(:alphanumeric, min_length: 1, max_length: 50)
  end

  defp valid_adapter_opts do
    gen all(
          host <- valid_host(),
          index_name <- valid_index_name(),
          timeout <- integer(1000..30_000)
        ) do
      [host: host, index_name: index_name, timeout: timeout]
    end
  end

  # Setup Bypass for each test
  setup do
    bypass = Bypass.open()
    {:ok, bypass: bypass}
  end

  # ============================================================================
  # Adapter Creation Properties
  # ============================================================================

  @tag :property
  property "new/1 creates valid adapter struct with any valid options", %{bypass: bypass} do
    check all(
            index_name <- valid_index_name(),
            timeout <- integer(1000..30_000),
            max_runs: 50
          ) do
      opts = [
        host: "http://localhost:#{bypass.port}",
        index_name: index_name,
        timeout: timeout
      ]

      adapter = PrismaticStorageMeilisearch.new(opts)

      assert %PrismaticStorageMeilisearch{} = adapter
      assert adapter.config.index_name == index_name
      assert adapter.config.timeout == timeout
      assert is_binary(adapter.adapter_id)
    end
  end

  @tag :property
  property "new/1 generates unique adapter IDs", %{bypass: _bypass} do
    check all(_ <- constant(:ok), max_runs: 100) do
      adapter1 = PrismaticStorageMeilisearch.new([])
      adapter2 = PrismaticStorageMeilisearch.new([])

      assert adapter1.adapter_id != adapter2.adapter_id
    end
  end

  # ============================================================================
  # Key Validation Properties
  # ============================================================================

  @tag :property
  property "validate_key/1 accepts valid string keys" do
    check all(key <- valid_key(), max_runs: 100) do
      assert :ok = PrismaticStorageMeilisearch.validate_key(key)
    end
  end

  @tag :property
  property "validate_key/1 accepts alphanumeric keys up to 512 bytes" do
    check all(key <- StreamData.string(:alphanumeric, min_length: 1, max_length: 512), max_runs: 100) do
      assert :ok = PrismaticStorageMeilisearch.validate_key(key)
    end
  end

  @tag :property
  property "validate_key/1 rejects keys over 512 bytes" do
    check all(key <- StreamData.string(:alphanumeric, min_length: 513, max_length: 600), max_runs: 50) do
      assert {:error, :invalid_key} = PrismaticStorageMeilisearch.validate_key(key)
    end
  end

  @tag :property
  property "validate_key/1 rejects empty string" do
    check all(_ <- constant(:ok), max_runs: 10) do
      assert {:error, :invalid_key} = PrismaticStorageMeilisearch.validate_key("")
    end
  end

  # ============================================================================
  # Key Normalization Properties
  # ============================================================================

  @tag :property
  property "normalize_key/1 converts strings to lowercase" do
    check all(key <- valid_string_key(), max_runs: 100) do
      normalized = PrismaticStorageMeilisearch.normalize_key(key)
      assert normalized == String.downcase(key)
    end
  end

  @tag :property
  property "normalize_key/1 is idempotent" do
    check all(key <- valid_string_key(), max_runs: 100) do
      once = PrismaticStorageMeilisearch.normalize_key(key)
      twice = PrismaticStorageMeilisearch.normalize_key(once)
      assert once == twice
    end
  end

  # ============================================================================
  # Document Operations with Bypass
  # ============================================================================

  @tag :property
  property "get/3 parses successful response correctly", %{bypass: bypass} do
    check all(
            key <- valid_key(),
            doc <- valid_document(),
            max_runs: 30
          ) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      Bypass.expect(bypass, "GET", "/indexes/test/documents/#{key}", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(doc))
      end)

      {:ok, result} = PrismaticStorageMeilisearch.get(adapter, key)
      assert is_map(result)
    end
  end

  @tag :property
  property "get/3 returns not_found for 404 response", %{bypass: bypass} do
    check all(key <- valid_key(), max_runs: 30) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      Bypass.expect(bypass, "GET", "/indexes/test/documents/#{key}", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(404, Jason.encode!(%{message: "Document not found"}))
      end)

      assert {:error, :not_found} = PrismaticStorageMeilisearch.get(adapter, key)
    end
  end

  @tag :property
  property "put/4 sends document to correct endpoint", %{bypass: bypass} do
    check all(
            key <- valid_key(),
            doc <- valid_document(),
            max_runs: 30
          ) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      doc_received = :ets.new(:doc_received, [:set, :public])

      Bypass.expect(bypass, "POST", "/indexes/test/documents", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        :ets.insert(doc_received, {:body, body})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(202, Jason.encode!(%{taskUid: 1, status: "enqueued"}))
      end)

      assert :ok = PrismaticStorageMeilisearch.put(adapter, key, doc)

      # Verify document was sent
      [{:body, sent_body}] = :ets.lookup(doc_received, :body)
      assert is_binary(sent_body)
      assert {:ok, [sent_doc]} = Jason.decode(sent_body)
      assert sent_doc["id"] == key

      :ets.delete(doc_received)
    end
  end

  @tag :property
  property "delete/3 returns :ok for successful deletion", %{bypass: bypass} do
    check all(key <- valid_key(), max_runs: 30) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      Bypass.expect(bypass, "DELETE", "/indexes/test/documents/#{key}", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(202, Jason.encode!(%{taskUid: 1, status: "enqueued"}))
      end)

      assert :ok = PrismaticStorageMeilisearch.delete(adapter, key)
    end
  end

  # ============================================================================
  # Search Properties with Bypass
  # ============================================================================

  @tag :property
  property "search/3 sends query to correct endpoint", %{bypass: bypass} do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1, max_length: 50),
            max_runs: 30
          ) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      query_received = :ets.new(:query_received, [:set, :public])

      Bypass.expect(bypass, "POST", "/indexes/test/search", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        :ets.insert(query_received, {:body, body})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{
          hits: [],
          estimatedTotalHits: 0,
          processingTimeMs: 1,
          query: query
        }))
      end)

      {:ok, _result} = PrismaticStorageMeilisearch.search(adapter, query)

      # Verify query was sent
      [{:body, sent_body}] = :ets.lookup(query_received, :body)
      {:ok, params} = Jason.decode(sent_body)
      assert params["q"] == query

      :ets.delete(query_received)
    end
  end

  @tag :property
  property "search/3 respects limit option", %{bypass: bypass} do
    check all(
            query <- StreamData.string(:alphanumeric, min_length: 1, max_length: 20),
            limit <- integer(1..100),
            max_runs: 30
          ) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      limit_received = :ets.new(:limit_received, [:set, :public])

      Bypass.expect(bypass, "POST", "/indexes/test/search", fn conn ->
        {:ok, body, conn} = Plug.Conn.read_body(conn)
        params = Jason.decode!(body)
        :ets.insert(limit_received, {:limit, params["limit"]})

        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{
          hits: [],
          estimatedTotalHits: 0,
          processingTimeMs: 1,
          query: query
        }))
      end)

      {:ok, _result} = PrismaticStorageMeilisearch.search(adapter, query, limit: limit)

      [{:limit, sent_limit}] = :ets.lookup(limit_received, :limit)
      assert sent_limit == limit

      :ets.delete(limit_received)
    end
  end

  # ============================================================================
  # Count Properties with Bypass
  # ============================================================================

  @tag :property
  property "count/2 returns integer for :all query", %{bypass: bypass} do
    check all(count <- integer(0..10_000), max_runs: 30) do
      adapter = PrismaticStorageMeilisearch.new(host: "http://localhost:#{bypass.port}", index_name: "test")

      Bypass.expect(bypass, "POST", "/indexes/test/search", fn conn ->
        conn
        |> Plug.Conn.put_resp_content_type("application/json")
        |> Plug.Conn.resp(200, Jason.encode!(%{
          hits: [],
          estimatedTotalHits: count,
          processingTimeMs: 1,
          query: ""
        }))
      end)

      {:ok, result} = PrismaticStorageMeilisearch.count(adapter, :all)
      assert result == count
    end
  end

  # ============================================================================
  # Health Check Properties
  # ============================================================================

  # Note: health_check/1 makes multiple requests with dynamic paths (health_check_<timestamp>)
  # and has retry logic. Full health_check testing is done in the unit tests.
  # Property tests focus on adapter behavior that doesn't involve retry timeouts.

  @tag :property
  property "adapter config is preserved correctly" do
    check all(
            index_name <- valid_index_name(),
            timeout <- integer(1000..30_000),
            max_runs: 50
          ) do
      adapter = PrismaticStorageMeilisearch.new(
        host: "http://localhost:7700",
        index_name: index_name,
        timeout: timeout
      )

      assert adapter.config.index_name == index_name
      assert adapter.config.timeout == timeout
    end
  end
end
