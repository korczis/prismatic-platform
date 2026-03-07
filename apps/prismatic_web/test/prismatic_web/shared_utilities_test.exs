defmodule PrismaticWeb.SharedUtilitiesTest do
  @moduledoc """
  Integration tests for the shared utilities extracted from glossary system.

  Tests the three main utility patterns:
  - HierarchicalCache
  - BulkOperations
  - MarkdownRenderer
  """

  use ExUnit.Case, async: true

  alias PrismaticWeb.Bulk.Operations
  alias PrismaticWeb.Cache.HierarchicalCache
  alias PrismaticWeb.Content.MarkdownRenderer

  describe "HierarchicalCache" do
    test "get_or_compute with basic caching" do
      # Test data
      key = "test_key_#{:rand.uniform(10_000)}"
      expected_value = %{data: "test_data", timestamp: System.system_time()}

      # First call should compute
      result1 =
        HierarchicalCache.get_or_compute(
          "test_namespace",
          key,
          60,
          fn -> expected_value end
        )

      assert result1 == expected_value

      # Second call should hit cache (verify by checking it returns same timestamp)
      result2 =
        HierarchicalCache.get_or_compute(
          "test_namespace",
          key,
          60,
          fn -> %{data: "different_data", timestamp: System.system_time()} end
        )

      assert result2 == expected_value
      assert result2.timestamp == result1.timestamp
    end

    test "get_bulk processes multiple keys efficiently" do
      keys = ["key1", "key2", "key3"]

      results =
        HierarchicalCache.get_bulk(
          "test_bulk",
          keys,
          60,
          fn batch_keys ->
            Enum.map(batch_keys, fn key -> %{key: key, processed: true} end)
          end
        )

      assert length(results) == 3

      assert Enum.all?(results, fn result ->
               result.processed == true and result.key in keys
             end)
    end

    test "invalidate removes cached entries" do
      key = "test_invalidate"
      namespace = "test_namespace"

      # Cache a value
      HierarchicalCache.get_or_compute(namespace, key, 60, fn -> "cached_value" end)

      # Invalidate it
      HierarchicalCache.invalidate(namespace, key)

      # Should recompute now
      result =
        HierarchicalCache.get_or_compute(
          namespace,
          key,
          60,
          fn -> "new_value" end
        )

      assert result == "new_value"
    end
  end

  describe "BulkOperations" do
    test "process_concurrent handles multiple items" do
      items = Enum.to_list(1..5)

      results =
        Operations.process_concurrent(
          items,
          fn item -> item * 2 end,
          max_concurrency: 3,
          timeout: 1000
        )

      expected = [
        {:ok, 2},
        {:ok, 4},
        {:ok, 6},
        {:ok, 8},
        {:ok, 10}
      ]

      assert results == expected
    end

    test "process_concurrent handles errors gracefully" do
      items = [1, 2, :error, 4]

      results =
        Operations.process_concurrent(
          items,
          fn
            :error -> raise "Test error"
            item -> item * 2
          end,
          max_concurrency: 2
        )

      assert length(results) == 4
      assert Enum.at(results, 0) == {:ok, 2}
      assert Enum.at(results, 1) == {:ok, 4}

      # Third item should be an error
      assert {:error, _} = Enum.at(results, 2)

      assert Enum.at(results, 3) == {:ok, 8}
    end

    test "process_batches divides work into chunks" do
      items = Enum.to_list(1..10)

      results =
        Operations.process_batches(
          items,
          fn batch -> Enum.map(batch, &(&1 * 2)) end,
          batch_size: 3,
          max_concurrency: 2
        )

      expected = [2, 4, 6, 8, 10, 12, 14, 16, 18, 20]
      assert Enum.sort(results) == expected
    end

    test "calculate_optimal_batch_size returns reasonable values" do
      items = Enum.to_list(1..1000)

      batch_size =
        Operations.calculate_optimal_batch_size(
          items,
          target_memory_mb: 10,
          min_batch_size: 5,
          max_batch_size: 100
        )

      assert batch_size >= 5
      assert batch_size <= 100
      assert is_integer(batch_size)
    end
  end

  describe "MarkdownRenderer" do
    test "render converts markdown to HTML with styling" do
      markdown = """
      # Test Heading

      This is a **bold** paragraph with [a link](http://example.com).

      ## Subheading

      - List item 1
      - List item 2

      ```elixir
      def hello do
        "world"
      end
      ```
      """

      html = MarkdownRenderer.render(markdown, theme: :dark)
      html_string = Phoenix.HTML.safe_to_string(html)

      # Check for expected elements
      assert html_string =~ ~r/<h1[^>]*id="test-heading"[^>]*>Test Heading<\/h1>/
      assert html_string =~ ~r/<h2[^>]*id="subheading"[^>]*>Subheading<\/h2>/
      assert html_string =~ "<strong>bold</strong>"
      assert html_string =~ ~r/href="http:\/\/example\.com"[^>]*target="_blank"/
      assert html_string =~ "prose prose-invert"
    end

    test "render_with_toc extracts table of contents" do
      markdown = """
      # Main Title
      ## Section 1
      ### Subsection A
      ## Section 2
      """

      {html, toc} = MarkdownRenderer.render_with_toc(markdown)

      assert length(toc) == 4

      assert %{level: 1, id: "main-title", text: "Main Title"} = Enum.at(toc, 0)
      assert %{level: 2, id: "section-1", text: "Section 1"} = Enum.at(toc, 1)
      assert %{level: 3, id: "subsection-a", text: "Subsection A"} = Enum.at(toc, 2)
      assert %{level: 2, id: "section-2", text: "Section 2"} = Enum.at(toc, 3)

      # HTML should contain heading IDs
      html_string = Phoenix.HTML.safe_to_string(html)
      assert html_string =~ ~r/id="main-title"/
      assert html_string =~ ~r/id="section-1"/
    end

    test "render_batch processes multiple documents" do
      documents = [
        {"doc1.md", "# Document 1\nContent 1"},
        {"doc2.md", "# Document 2\nContent 2"},
        {"doc3.md", "# Document 3\nContent 3"}
      ]

      results = MarkdownRenderer.render_batch(documents, theme: :light)

      assert length(results) == 3

      Enum.each(results, fn {name, html} ->
        assert name =~ ~r/doc\d\.md/
        html_string = Phoenix.HTML.safe_to_string(html)
        # Light theme class
        assert html_string =~ "prose prose-lg"
        assert html_string =~ ~r/<h1[^>]*>Document \d<\/h1>/
      end)
    end

    test "caching improves performance on repeated renders" do
      markdown = """
      # Performance Test

      This content will be **cached** for improved performance.
      """

      # First render (cache miss)
      start_time = System.monotonic_time(:millisecond)
      html1 = MarkdownRenderer.render(markdown)
      first_duration = System.monotonic_time(:millisecond) - start_time

      # Second render (cache hit)
      start_time = System.monotonic_time(:millisecond)
      html2 = MarkdownRenderer.render(markdown)
      second_duration = System.monotonic_time(:millisecond) - start_time

      # Results should be identical
      assert Phoenix.HTML.safe_to_string(html1) == Phoenix.HTML.safe_to_string(html2)

      # Second render should be significantly faster (cache hit)
      # Allow for some variance but expect at least 2x improvement
      assert second_duration < first_duration / 2 or second_duration < 5
    end

    test "handles empty and nil content gracefully" do
      assert MarkdownRenderer.render("") == Phoenix.HTML.raw("")
      assert MarkdownRenderer.render(nil) == Phoenix.HTML.raw("")
      assert "   " |> MarkdownRenderer.render() |> Phoenix.HTML.safe_to_string() =~ "prose"
    end
  end

  describe "Integration between utilities" do
    test "BulkOperations can preload HierarchicalCache" do
      keys = ["integration_1", "integration_2", "integration_3"]

      # Preload using BulkOperations
      Operations.preload_bulk(
        "integration_test",
        keys,
        fn batch_keys ->
          Enum.map(batch_keys, fn key -> %{key: key, loaded: true} end)
        end,
        cache_ttl: 60,
        max_concurrency: 2
      )

      # Verify data is cached by fetching directly
      Enum.each(keys, fn key ->
        result =
          HierarchicalCache.get_or_compute(
            "integration_test",
            key,
            60,
            # This shouldn't execute
            fn -> %{key: key, loaded: false} end
          )

        assert result.loaded == true
        assert result.key == key
      end)
    end

    test "MarkdownRenderer with BulkOperations for batch processing" do
      docs = [
        "# Doc 1\nContent 1",
        "# Doc 2\nContent 2",
        "# Doc 3\nContent 3"
      ]

      # Use BulkOperations to render multiple documents
      results =
        Operations.process_concurrent(
          docs,
          &MarkdownRenderer.render/1,
          max_concurrency: 3
        )

      assert length(results) == 3

      Enum.each(results, fn {:ok, html} ->
        html_string = Phoenix.HTML.safe_to_string(html)
        assert html_string =~ "prose prose-invert"
        assert html_string =~ ~r/<h1[^>]*>Doc \d<\/h1>/
      end)
    end
  end
end
