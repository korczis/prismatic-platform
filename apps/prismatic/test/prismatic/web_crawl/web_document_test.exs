defmodule Prismatic.WebCrawl.WebDocumentTest do
  doctest Prismatic.WebCrawl.WebDocument

  use Prismatic.DataCase, async: true

  alias Prismatic.Repo
  alias Prismatic.WebCrawl.WebDocument

  describe "create/1" do
    test "creates a web document with valid attributes" do
      attrs = %{
        url: "https://example.com/page",
        title: "Example Page",
        content: "This is example content",
        status_code: 200
      }

      assert {:ok, document} = WebDocument.create(attrs)
      assert document.url == "https://example.com/page"
      assert document.title == "Example Page"
      assert document.content == "This is example content"
      assert document.status_code == 200
      assert document.canonical_url != nil
      assert document.content_hash =~ "sha256:"
      assert document.domain == "example.com"
      assert document.path == "/page"
    end

    test "automatically generates canonical URL" do
      attrs = %{
        url: "https://example.com/page?utm_source=test&id=123",
        title: "Test Page",
        status_code: 200
      }

      assert {:ok, document} = WebDocument.create(attrs)
      # Canonical URL should normalize the URL
      assert document.canonical_url != nil
      assert String.starts_with?(document.canonical_url, "https://example.com/page")
    end

    test "automatically generates content hash" do
      attrs = %{
        url: "https://example.com/test",
        title: "Test",
        content: "Content",
        status_code: 200
      }

      assert {:ok, doc1} = WebDocument.create(attrs)
      assert {:ok, doc2} = WebDocument.create(Map.put(attrs, :url, "https://example.com/test2"))

      # Same title and content should produce same hash
      assert doc1.content_hash == doc2.content_hash
    end

    test "extracts domain and subdomain from URL" do
      attrs = %{
        url: "https://api.example.com/v1/test",
        title: "API Test",
        status_code: 200
      }

      assert {:ok, document} = WebDocument.create(attrs)
      assert document.domain == "example.com"
      assert document.subdomain == "api"
      assert document.path == "/v1/test"
    end

    test "parses query parameters" do
      attrs = %{
        url: "https://example.com/page?foo=bar&baz=qux",
        title: "Test",
        status_code: 200
      }

      assert {:ok, document} = WebDocument.create(attrs)
      assert document.query_params == %{"foo" => "bar", "baz" => "qux"}
    end

    test "sets crawled_at timestamp automatically" do
      attrs = %{
        url: "https://example.com/test",
        title: "Test",
        status_code: 200
      }

      assert {:ok, document} = WebDocument.create(attrs)
      assert document.crawled_at != nil

      assert DateTime.diff(DateTime.truncate(DateTime.utc_now(), :second), document.crawled_at) <
               5
    end

    test "validates URL format" do
      attrs = %{
        url: "not-a-valid-url",
        title: "Test",
        status_code: 200
      }

      assert {:error, changeset} = WebDocument.create(attrs)
      assert "invalid URL format" in errors_on(changeset).url
    end

    test "validates status code range" do
      attrs = %{
        url: "https://example.com/test",
        title: "Test",
        status_code: 999
      }

      assert {:error, changeset} = WebDocument.create(attrs)
      assert "must be a valid HTTP status code" in errors_on(changeset).status_code
    end

    test "validates word count is non-negative" do
      attrs = %{
        url: "https://example.com/test",
        title: "Test",
        status_code: 200,
        word_count: -1
      }

      assert {:error, changeset} = WebDocument.create(attrs)
      assert "must be greater than or equal to 0" in errors_on(changeset).word_count
    end

    test "rejects duplicate canonical URLs" do
      attrs = %{
        url: "https://example.com/test",
        title: "Test",
        status_code: 200
      }

      assert {:ok, _doc1} = WebDocument.create(attrs)
      assert {:error, changeset} = WebDocument.create(attrs)
      assert "has already been taken" in errors_on(changeset).canonical_url
    end
  end

  describe "update/2" do
    setup do
      {:ok, document} =
        WebDocument.create(%{
          url: "https://example.com/test",
          title: "Original Title",
          content: "Original content",
          status_code: 200
        })

      {:ok, document: document}
    end

    test "updates document fields", %{document: document} do
      attrs = %{
        title: "Updated Title",
        content: "Updated content"
      }

      assert {:ok, updated} = WebDocument.update(document, attrs)
      assert updated.title == "Updated Title"
      assert updated.content == "Updated content"
    end

    test "updates content hash when content changes", %{document: document} do
      original_hash = document.content_hash

      attrs = %{content: "New content"}
      assert {:ok, updated} = WebDocument.update(document, attrs)
      assert updated.content_hash != original_hash
    end
  end

  describe "get_by_canonical_url/1" do
    test "retrieves document by canonical URL" do
      attrs = %{
        url: "https://example.com/test",
        title: "Test",
        status_code: 200
      }

      {:ok, created} = WebDocument.create(attrs)

      assert {:ok, retrieved} = WebDocument.get_by_canonical_url(created.canonical_url)
      assert retrieved.id == created.id
    end

    test "returns error when document not found" do
      assert {:error, :not_found} = WebDocument.get_by_canonical_url("https://nonexistent.com")
    end
  end

  describe "list/1" do
    test "returns all documents" do
      Enum.each(1..3, fn i ->
        WebDocument.create(%{
          url: "https://example.com/test#{i}",
          title: "Test #{i}",
          status_code: 200
        })
      end)

      documents = WebDocument.list()
      assert length(documents) == 3
    end

    test "filters by domain" do
      WebDocument.create(%{url: "https://example.com/test1", title: "Test 1", status_code: 200})
      WebDocument.create(%{url: "https://other.com/test2", title: "Test 2", status_code: 200})

      documents = WebDocument.list(domain: "example.com")
      assert length(documents) == 1
      assert hd(documents).domain == "example.com"
    end

    test "filters by min quality score" do
      WebDocument.create(%{
        url: "https://example.com/high",
        title: "High",
        status_code: 200,
        quality_score: 0.9
      })

      WebDocument.create(%{
        url: "https://example.com/low",
        title: "Low",
        status_code: 200,
        quality_score: 0.3
      })

      documents = WebDocument.list(min_quality: 0.5)
      assert length(documents) == 1
      assert hd(documents).quality_score >= 0.5
    end

    test "filters by tags" do
      WebDocument.create(%{
        url: "https://example.com/tagged",
        title: "Tagged",
        status_code: 200,
        tags: ["test", "example"]
      })

      WebDocument.create(%{
        url: "https://example.com/untagged",
        title: "Untagged",
        status_code: 200,
        tags: []
      })

      documents = WebDocument.list(tags: ["test"])
      assert length(documents) == 1
      assert "test" in hd(documents).tags
    end

    test "paginates results" do
      Enum.each(1..10, fn i ->
        WebDocument.create(%{
          url: "https://example.com/test#{i}",
          title: "Test #{i}",
          status_code: 200
        })
      end)

      page1 = WebDocument.list(limit: 5, offset: 0)
      page2 = WebDocument.list(limit: 5, offset: 5)

      assert length(page1) == 5
      assert length(page2) == 5
      assert page1 != page2
    end
  end

  describe "search_content/2" do
    setup do
      {:ok, doc1} =
        WebDocument.create(%{
          url: "https://example.com/elixir",
          title: "Elixir Programming",
          content: "Elixir is a functional programming language",
          status_code: 200
        })

      {:ok, doc2} =
        WebDocument.create(%{
          url: "https://example.com/phoenix",
          title: "Phoenix Framework",
          content: "Phoenix is a web framework for Elixir",
          status_code: 200
        })

      {:ok, doc3} =
        WebDocument.create(%{
          url: "https://example.com/python",
          title: "Python Programming",
          content: "Python is also a programming language",
          status_code: 200
        })

      {:ok, doc1: doc1, doc2: doc2, doc3: doc3}
    end

    test "searches in title" do
      results = WebDocument.search_content("Elixir")
      assert length(results) == 2
      assert Enum.any?(results, fn r -> r.document.title == "Elixir Programming" end)
    end

    test "searches in content" do
      results = WebDocument.search_content("programming language")
      assert length(results) >= 2
    end

    test "returns relevance scores" do
      results = WebDocument.search_content("Elixir")
      assert Enum.all?(results, fn r -> is_float(r.relevance_score) end)
      assert Enum.all?(results, fn r -> r.relevance_score > 0.0 end)
    end

    test "orders by relevance" do
      results = WebDocument.search_content("Elixir")
      scores = Enum.map(results, & &1.relevance_score)
      assert scores == Enum.sort(scores, :desc)
    end

    test "includes match snippets" do
      results = WebDocument.search_content("Elixir")
      assert Enum.any?(results, fn r -> r.match_snippet != nil end)
    end

    test "limits results" do
      results = WebDocument.search_content("programming", limit: 1)
      assert length(results) == 1
    end
  end

  describe "detect_duplicates/0" do
    test "detects documents with identical content" do
      # Create two documents with same content but different URLs
      content = "This is duplicate content"

      WebDocument.create(%{
        url: "https://example.com/page1",
        title: "Page 1",
        content: content,
        status_code: 200
      })

      WebDocument.create(%{
        url: "https://example.com/page2",
        title: "Page 1",
        content: content,
        status_code: 200
      })

      assert {:ok, count} = WebDocument.detect_duplicates()
      assert count == 1

      # Verify one is marked as duplicate
      duplicates = Repo.all(from d in WebDocument, where: d.is_duplicate == true)
      assert length(duplicates) == 1
    end

    test "keeps earliest document as original" do
      content = "Duplicate content"

      {:ok, first} =
        WebDocument.create(%{
          url: "https://example.com/first",
          title: "First",
          content: content,
          status_code: 200
        })

      {:ok, second} =
        WebDocument.create(%{
          url: "https://example.com/second",
          title: "First",
          content: content,
          status_code: 200
        })

      WebDocument.detect_duplicates()

      first_reloaded = Repo.get!(WebDocument, first.id)
      second_reloaded = Repo.get!(WebDocument, second.id)

      assert first_reloaded.is_duplicate == false
      assert second_reloaded.is_duplicate == true
      assert second_reloaded.duplicate_of == first.id
    end
  end

  describe "domain_statistics/0" do
    test "returns statistics grouped by domain" do
      WebDocument.create(%{url: "https://example.com/page1", title: "P1", status_code: 200})
      WebDocument.create(%{url: "https://example.com/page2", title: "P2", status_code: 200})
      WebDocument.create(%{url: "https://other.com/page3", title: "P3", status_code: 200})

      stats = WebDocument.domain_statistics()
      assert Map.has_key?(stats, "example.com")
      assert Map.has_key?(stats, "other.com")
      assert stats["example.com"].total_documents == 2
      assert stats["other.com"].total_documents == 1
    end
  end

  describe "from_crawler_result/2" do
    test "creates document from crawler result" do
      crawler_result = %{
        url: "https://example.com/test",
        title: "Test Page",
        content: "Test content",
        status_code: 200,
        headers: %{"content-type" => "text/html"},
        links: [
          %{url: "https://example.com/link1", text: "Link 1"},
          %{url: "https://example.com/link2", text: "Link 2"}
        ],
        images: [
          %{url: "https://example.com/image.jpg", alt: "Image"}
        ]
      }

      metadata = %{
        crawl_session_id: "session-123",
        user_agent: "test-crawler/1.0"
      }

      assert {:ok, document} = WebDocument.from_crawler_result(crawler_result, metadata)
      assert document.url == "https://example.com/test"
      assert document.title == "Test Page"
      assert document.content == "Test content"
      assert document.status_code == 200
      assert length(document.links) == 2
      assert length(document.images) == 1
      assert document.metadata["crawl_session_id"] == "session-123"
    end
  end

  # Helper function to extract errors from changeset
  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {message, opts} ->
      Regex.replace(~r"%{(\w+)}", message, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
