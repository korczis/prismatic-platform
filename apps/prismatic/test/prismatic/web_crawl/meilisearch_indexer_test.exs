defmodule Prismatic.WebCrawl.MeilisearchIndexerTest do
  use Prismatic.DataCase, async: true

  alias Prismatic.WebCrawl.{MeilisearchIndexer, WebDocument}

  describe "serialize_document/1" do
    test "converts WebDocument to Meilisearch format" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          title: "Test Page",
          content: "This is test content for indexing",
          summary: "Test summary",
          status_code: 200,
          domain: "example.com",
          subdomain: "www",
          tags: ["test", "example"],
          quality_score: 0.85,
          word_count: 6,
          language: "en"
        })

      # Access private function via :erlang.apply for testing
      meilisearch_doc =
        :erlang.apply(MeilisearchIndexer, :serialize_document, [document])

      assert meilisearch_doc.id == document.id
      assert meilisearch_doc.url == "https://example.com/test"
      assert meilisearch_doc.canonical_url == document.canonical_url
      assert meilisearch_doc.title == "Test Page"
      assert meilisearch_doc.content == "This is test content for indexing"
      assert meilisearch_doc.summary == "Test summary"
      assert meilisearch_doc.domain == "example.com"
      assert meilisearch_doc.subdomain == "www"
      assert meilisearch_doc.tags == ["test", "example"]
      assert meilisearch_doc.quality_score == 0.85
      assert meilisearch_doc.word_count == 6
      assert meilisearch_doc.language == "en"
      assert meilisearch_doc.status_code == 200
      assert meilisearch_doc.is_duplicate == false
      assert is_integer(meilisearch_doc.crawled_at)
    end

    test "omits nil fields from serialized document" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      meilisearch_doc =
        :erlang.apply(MeilisearchIndexer, :serialize_document, [document])

      refute Map.has_key?(meilisearch_doc, :title)
      refute Map.has_key?(meilisearch_doc, :content)
      refute Map.has_key?(meilisearch_doc, :summary)
      refute Map.has_key?(meilisearch_doc, :subdomain)
      refute Map.has_key?(meilisearch_doc, :quality_score)
      refute Map.has_key?(meilisearch_doc, :language)
    end

    test "truncates content longer than 50,000 characters" do
      long_content = String.duplicate("a", 60_000)

      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/long",
          content: long_content,
          status_code: 200
        })

      meilisearch_doc =
        :erlang.apply(MeilisearchIndexer, :serialize_document, [document])

      # 50000 + "..."
      assert String.length(meilisearch_doc.content) == 50_003
      assert String.ends_with?(meilisearch_doc.content, "...")
    end

    test "converts crawled_at to Unix timestamp" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      meilisearch_doc =
        :erlang.apply(MeilisearchIndexer, :serialize_document, [document])

      assert is_integer(meilisearch_doc.crawled_at)
      assert meilisearch_doc.crawled_at > 0

      # Verify timestamp is reasonable (within last day)
      now = DateTime.truncate(DateTime.utc_now(), :second) |> DateTime.to_unix()
      day_ago = now - 86_400
      assert meilisearch_doc.crawled_at >= day_ago
      assert meilisearch_doc.crawled_at <= now
    end

    test "handles empty tags array" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200,
          tags: []
        })

      meilisearch_doc =
        :erlang.apply(MeilisearchIndexer, :serialize_document, [document])

      assert meilisearch_doc.tags == []
    end
  end

  describe "index_document/2" do
    # Skip until Meilisearch is available in test environment
    @tag :skip
    test "indexes a single document successfully" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          title: "Test Document",
          content: "Test content",
          status_code: 200
        })

      assert {:ok, task_uid} = MeilisearchIndexer.index_document(document)
      assert is_integer(task_uid) or is_binary(task_uid)
    end

    @tag :skip
    test "returns error for invalid document" do
      invalid_document = %{id: "invalid"}

      assert {:error, _reason} = MeilisearchIndexer.index_document(invalid_document)
    end

    @tag :skip
    test "emits telemetry events" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      ref =
        :telemetry_test.attach_event_handlers(self(), [
          [:prismatic, :meilisearch, :index, :start],
          [:prismatic, :meilisearch, :index, :stop]
        ])

      MeilisearchIndexer.index_document(document)

      assert_receive {[:prismatic, :meilisearch, :index, :start], _ref, _measurements, metadata}
      assert metadata.operation == :index_document
      assert metadata.document_id == document.id

      assert_receive {[:prismatic, :meilisearch, :index, :stop], _ref, measurements, metadata}
      assert is_integer(measurements.duration)
      assert metadata.task_uid

      :telemetry.detach(ref)
    end
  end

  describe "index_batch/2" do
    @tag :skip
    test "indexes multiple documents in batches" do
      documents =
        Enum.map(1..5, fn i ->
          {:ok, doc} =
            WebDocument.create(%{
              url: "https://example.com/test#{i}",
              title: "Test #{i}",
              status_code: 200
            })

          doc
        end)

      assert {:ok, task_uids} = MeilisearchIndexer.index_batch(documents)
      assert is_list(task_uids)
      assert length(task_uids) >= 1
    end

    @tag :skip
    test "splits large batches into chunks" do
      documents =
        Enum.map(1..250, fn i ->
          {:ok, doc} =
            WebDocument.create(%{
              url: "https://example.com/test#{i}",
              status_code: 200
            })

          doc
        end)

      assert {:ok, task_uids} = MeilisearchIndexer.index_batch(documents, batch_size: 100)
      # 100 + 100 + 50
      assert length(task_uids) == 3
    end

    @tag :skip
    test "handles empty document list" do
      assert {:ok, []} = MeilisearchIndexer.index_batch([])
    end

    @tag :skip
    test "stops processing on first batch error" do
      documents =
        Enum.map(1..5, fn i ->
          {:ok, doc} =
            WebDocument.create(%{
              url: "https://example.com/test#{i}",
              status_code: 200
            })

          doc
        end)

      # Simulate error by mocking Meilisearch call
      assert {:error, _reason} = MeilisearchIndexer.index_batch(documents)
    end

    @tag :skip
    test "respects custom batch size" do
      documents =
        Enum.map(1..10, fn i ->
          {:ok, doc} =
            WebDocument.create(%{
              url: "https://example.com/test#{i}",
              status_code: 200
            })

          doc
        end)

      assert {:ok, task_uids} = MeilisearchIndexer.index_batch(documents, batch_size: 3)
      # 3 + 3 + 3 + 1
      assert length(task_uids) == 4
    end
  end

  describe "delete_document/2" do
    @tag :skip
    test "deletes a document from index" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      MeilisearchIndexer.index_document(document)

      assert {:ok, task_uid} = MeilisearchIndexer.delete_document(document.id)
      assert is_integer(task_uid) or is_binary(task_uid)
    end

    @tag :skip
    test "returns error for non-existent document" do
      non_existent_id = Ecto.UUID.generate()

      assert {:error, _reason} = MeilisearchIndexer.delete_document(non_existent_id)
    end
  end

  describe "configure_index/1" do
    @tag :skip
    test "configures index with correct settings" do
      assert :ok = MeilisearchIndexer.configure_index()
    end

    @tag :skip
    test "returns error on configuration failure" do
      # Simulate Meilisearch unavailable
      assert {:error, _reason} = MeilisearchIndexer.configure_index()
    end

    @tag :skip
    test "sets searchable attributes correctly" do
      :ok = MeilisearchIndexer.configure_index()

      {:ok, settings} = MeilisearchIndexer.get_settings()

      assert "title" in settings["searchableAttributes"]
      assert "content" in settings["searchableAttributes"]
      assert "summary" in settings["searchableAttributes"]
      assert "url" in settings["searchableAttributes"]
      assert "domain" in settings["searchableAttributes"]
    end

    @tag :skip
    test "sets filterable attributes correctly" do
      :ok = MeilisearchIndexer.configure_index()

      {:ok, settings} = MeilisearchIndexer.get_settings()

      assert "domain" in settings["filterableAttributes"]
      assert "tags" in settings["filterableAttributes"]
      assert "language" in settings["filterableAttributes"]
      assert "quality_score" in settings["filterableAttributes"]
      assert "is_duplicate" in settings["filterableAttributes"]
    end

    @tag :skip
    test "sets sortable attributes correctly" do
      :ok = MeilisearchIndexer.configure_index()

      {:ok, settings} = MeilisearchIndexer.get_settings()

      assert "quality_score" in settings["sortableAttributes"]
      assert "crawled_at" in settings["sortableAttributes"]
      assert "word_count" in settings["sortableAttributes"]
    end

    @tag :skip
    test "enables typo tolerance" do
      :ok = MeilisearchIndexer.configure_index()

      {:ok, settings} = MeilisearchIndexer.get_settings()

      assert settings["typoTolerance"]["enabled"] == true
      assert settings["typoTolerance"]["minWordSizeForTypos"]["oneTypo"] == 4
      assert settings["typoTolerance"]["minWordSizeForTypos"]["twoTypos"] == 8
    end
  end

  describe "get_stats/1" do
    @tag :skip
    test "retrieves index statistics" do
      assert {:ok, stats} = MeilisearchIndexer.get_stats()
      assert is_integer(stats.number_of_documents)
      assert is_boolean(stats.is_indexing)
      assert is_map(stats.field_distribution)
    end

    @tag :skip
    test "includes document count" do
      # Index some documents
      Enum.each(1..5, fn i ->
        {:ok, doc} =
          WebDocument.create(%{
            url: "https://example.com/test#{i}",
            status_code: 200
          })

        MeilisearchIndexer.index_document(doc)
      end)

      {:ok, stats} = MeilisearchIndexer.get_stats()
      assert stats.number_of_documents >= 5
    end
  end

  describe "health_check/1" do
    @tag :skip
    test "returns :ok when Meilisearch is healthy" do
      assert :ok = MeilisearchIndexer.health_check()
    end

    @tag :skip
    test "returns error when Meilisearch is unhealthy" do
      # Simulate Meilisearch down
      assert {:error, _reason} = MeilisearchIndexer.health_check()
    end

    @tag :skip
    test "respects timeout parameter" do
      assert :ok = MeilisearchIndexer.health_check(timeout: 5000)
    end
  end

  describe "retry logic" do
    @tag :skip
    test "retries failed requests with exponential backoff" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      # Mock transient failures
      start_time = System.monotonic_time(:millisecond)

      MeilisearchIndexer.index_document(document, retry_attempts: 3)

      duration = System.monotonic_time(:millisecond) - start_time

      # Should have delays: ~1000ms, ~2000ms, ~4000ms = ~7000ms total
      assert duration >= 7000
      # Allow some variance
      assert duration <= 10_000
    end

    @tag :skip
    test "stops retrying after max attempts" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      assert {:error, _reason} =
               MeilisearchIndexer.index_document(document, retry_attempts: 2)
    end
  end

  describe "configuration options" do
    @tag :skip
    test "uses custom index name" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      assert {:ok, _task_uid} =
               MeilisearchIndexer.index_document(document, index_name: "custom_index")
    end

    @tag :skip
    test "respects custom timeout" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      assert {:ok, _task_uid} =
               MeilisearchIndexer.index_document(document, timeout: 60_000)
    end

    @tag :skip
    test "uses default configuration when not specified" do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          status_code: 200
        })

      # Should use defaults from config or module constants
      assert {:ok, _task_uid} = MeilisearchIndexer.index_document(document)
    end
  end
end
