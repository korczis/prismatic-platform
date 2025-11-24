defmodule Prismatic.WebCrawl.MicroCrawlerTest do
  @moduledoc """
  Comprehensive tests for MicroCrawler with 1-hop depth crawling.

  Tests cover:
  - Basic 1-hop crawling functionality
  - Domain constraint enforcement (same_domain, same_subdomain, same_tld, unrestricted)
  - Gray zone operations (no robots.txt, SSL bypass, User-Agent rotation)
  - Content extraction integration
  - Error handling and recovery
  - Batch crawling operations
  - URL deduplication and canonicalization
  - Concurrent crawling with rate limiting
  - Performance metrics and statistics
  """

  # Not async due to HTTP mock server
  use ExUnit.Case, async: false

  alias Prismatic.WebCrawl.MicroCrawler
  alias Prismatic.WebFetch.Fetcher

  # Test fixtures and mock data
  defmodule TestServer do
    @moduledoc "HTTP mock server for crawler testing"

    use Plug.Router

    plug(Plug.Parsers, parsers: [:urlencoded])
    plug(:match)
    plug(:dispatch)

    # Primary test page with links for 1-hop testing
    get "/primary" do
      html = """
      <!DOCTYPE html>
      <html>
      <head>
        <title>Primary Test Page</title>
        <meta name="description" content="Test page for micro-crawler">
      </head>
      <body>
        <h1>Primary Page</h1>
        <p>This is the main content with some text for content extraction testing.</p>

        <nav>
          <a href="/page1">Internal Page 1</a>
          <a href="/page2">Internal Page 2</a>
          <a href="https://external.example.com/page">External Link</a>
          <a href="#anchor">Anchor Link</a>
          <a href="mailto:test@example.com">Email Link</a>
          <a href="/page3?param=value">Page with Parameters</a>
        </nav>

        <div class="content">
          <p>Lorem ipsum dolor sit amet, consectetur adipiscing elit.
          Sed do eiusmod tempor incididunt ut labore et dolore magna aliqua.</p>
          <img src="/image.jpg" alt="Test image">
        </div>
      </body>
      </html>
      """

      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, html)
    end

    # Internal pages for link discovery testing
    get "/page1" do
      html = """
      <html>
      <head><title>Page 1</title></head>
      <body>
        <h1>Page 1 Content</h1>
        <p>Content from page 1 with different text.</p>
        <a href="/page4">Link to Page 4</a>
        <a href="https://another-external.com">Another External</a>
      </body>
      </html>
      """

      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, html)
    end

    get "/page2" do
      html = """
      <html>
      <head><title>Page 2</title></head>
      <body>
        <h1>Page 2 Content</h1>
        <p>Content from page 2 with unique information.</p>
        <div class="metadata">
          <span class="author">Test Author</span>
          <span class="date">2025-11-14</span>
        </div>
      </body>
      </html>
      """

      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, html)
    end

    get "/page3" do
      query_string = conn.query_string

      html = """
      <html>
      <head><title>Page 3 with Params</title></head>
      <body>
        <h1>Page 3</h1>
        <p>Query parameters: #{query_string}</p>
      </body>
      </html>
      """

      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, html)
    end

    # Page that should not be crawled in 1-hop (linked from page1)
    get "/page4" do
      conn
      |> put_resp_content_type("text/html")
      |> send_resp(200, "<html><body><h1>Page 4 - Should Not Be Crawled</h1></body></html>")
    end

    # Error pages for testing error handling
    get "/error/404" do
      send_resp(conn, 404, "Not Found")
    end

    get "/error/500" do
      send_resp(conn, 500, "Internal Server Error")
    end

    get "/timeout" do
      # Simulate timeout
      # Removed: # Removed: Process.sleep(5000) - ARCHER SUPREME elimination - ARCHER SUPREME elimination
      send_resp(conn, 200, "This should timeout")
    end

    get "/redirect" do
      conn
      |> put_resp_header("location", "/page1")
      |> send_resp(302, "Redirecting")
    end

    # Subdomain testing
    get "/subdomain-test" do
      html = """
      <html>
      <body>
        <a href="https://sub.localhost:4002/subpage">Subdomain Link</a>
        <a href="https://other.example.com/page">Different Domain</a>
      </body>
      </html>
      """

      send_resp(conn, 200, html)
    end

    # Large page for performance testing
    get "/large" do
      content = String.duplicate("<p>Large content paragraph. </p>", 1000)

      html = """
      <html>
      <head><title>Large Page</title></head>
      <body>
        <h1>Large Page</h1>
        #{content}
      </body>
      </html>
      """

      send_resp(conn, 200, html)
    end

    match _ do
      send_resp(conn, 404, "Not found")
    end
  end

  setup_all do
    # Start test HTTP server
    {:ok, _} = Plug.Cowboy.http(TestServer, [], port: 4002)
    :ok
  end

  setup do
    # Start fresh fetcher for each test
    {:ok, fetcher_pid} =
      Fetcher.start_link(
        # High rate for testing
        requests_per_second: 100,
        burst_capacity: 200,
        # Disable for predictable testing
        enable_deduplication: false
      )

    on_exit(fn ->
      if Process.alive?(fetcher_pid) do
        GenServer.stop(fetcher_pid, :normal, 1000)
      end
    end)

    %{fetcher: fetcher_pid}
  end

  describe "crawl/2 - Basic 1-hop crawling" do
    test "successfully crawls primary page and discovers links" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain,
          max_concurrent: 3,
          content_extraction: :full
        )

      # Verify basic result structure
      assert result.starting_url == "http://localhost:4002/primary"
      assert result.pages_crawled > 0
      assert result.total_links_discovered > 0
      assert is_integer(result.crawl_duration_ms)

      # Should find primary page
      primary_page =
        Enum.find(result.pages, fn page ->
          page.url == "http://localhost:4002/primary"
        end)

      assert primary_page
      assert primary_page.title == "Primary Test Page"
      assert String.contains?(primary_page.content, "main content")
      assert primary_page.status_code == 200
      assert is_nil(primary_page.error)

      # Should crawl internal pages (1-hop)
      page1 =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/page1")
        end)

      assert page1
      assert page1.title == "Page 1"

      page2 =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/page2")
        end)

      assert page2
      assert page2.title == "Page 2"

      # Should NOT crawl page4 (2-hop depth)
      page4 =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/page4")
        end)

      assert is_nil(page4), "Should not crawl page4 (2-hop depth)"

      # Verify link graph structure
      assert Map.has_key?(result.link_graph, "http://localhost:4002/primary")
      primary_links = result.link_graph["http://localhost:4002/primary"]
      assert is_list(primary_links)
      assert length(primary_links) > 0
    end

    test "respects 1-hop depth limit strictly" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain,
          max_concurrent: 2
        )

      # Count pages by distance from start
      primary_pages =
        Enum.filter(result.pages, fn page ->
          page.url == "http://localhost:4002/primary"
        end)

      assert length(primary_pages) == 1

      # Should have first-level pages (linked from primary)
      first_level_pages =
        Enum.filter(result.pages, fn page ->
          page.url != "http://localhost:4002/primary" and is_nil(page.error)
        end)

      assert length(first_level_pages) >= 2

      # Verify no second-level pages (e.g., page4 linked from page1)
      second_level_urls = [
        "http://localhost:4002/page4",
        "https://another-external.com"
      ]

      second_level_found =
        Enum.any?(result.pages, fn page ->
          Enum.member?(second_level_urls, page.url)
        end)

      assert not second_level_found, "Found second-level page, violating 1-hop limit"
    end

    test "handles query parameters correctly" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain
        )

      # Should find page3 with parameters
      page3 =
        Enum.find(result.pages, fn page ->
          String.contains?(page.url, "/page3")
        end)

      assert page3
      assert String.contains?(page3.content, "param=value")
    end
  end

  describe "domain constraint enforcement" do
    test "same_domain scope restricts to exact domain" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain,
          include_external_links: true
        )

      # Should only crawl localhost:4002 pages
      crawled_domains =
        result.pages
        |> Enum.map(fn page -> URI.parse(page.url).host end)
        |> Enum.uniq()

      assert ["localhost"] == crawled_domains
      # primary, page1, page2
      assert result.pages_crawled >= 3

      # Should not crawl external.example.com
      external_page =
        Enum.find(result.pages, fn page ->
          String.contains?(page.url, "external.example.com")
        end)

      assert is_nil(external_page)
    end

    test "same_subdomain scope allows subdomains" do
      # This test would need a subdomain setup, simplified for now
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/subdomain-test",
          domain_scope: :same_subdomain
        )

      # Should crawl the test page
      assert result.pages_crawled >= 1

      # Verify primary page was crawled
      primary_page =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/subdomain-test")
        end)

      assert primary_page
    end

    test "unrestricted scope allows all domains" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :unrestricted,
          max_concurrent: 5,
          # Short timeout for external URLs
          timeout_per_page: 5000
        )

      # Should attempt to crawl external URLs (may fail due to network)
      # We mainly verify the configuration allows it
      assert result.pages_crawled >= 3
      assert result.unique_domains >= 1
    end
  end

  describe "gray zone operations" do
    test "operates without robots.txt compliance" do
      # Since we don't implement robots.txt checking, this verifies the absence
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain,
          gray_zone_ssl: true,
          user_agent_rotation: true
        )

      # Should crawl successfully without checking robots.txt
      assert result.pages_crawled > 0
      assert result.pages_failed == 0
    end

    test "uses SSL bypass for gray zone operations" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          gray_zone_ssl: true
        )

      assert result.pages_crawled > 0
      # SSL bypass doesn't affect HTTP URLs, but configuration is tested
    end

    test "rotates user agents when enabled" do
      # Difficult to test directly without server log inspection
      # Testing the configuration acceptance
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          user_agent_rotation: true
        )

      assert result.pages_crawled > 0
    end
  end

  describe "error handling and recovery" do
    test "handles 404 errors gracefully" do
      {:ok, result} = MicroCrawler.crawl("http://localhost:4002/error/404")

      assert result.pages_crawled == 0
      assert result.pages_failed == 1

      # Should have error page result
      error_page =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/error/404")
        end)

      assert error_page
      assert not is_nil(error_page.error)

      assert String.contains?(error_page.error, "404") or
               String.contains?(error_page.error, "http_error")
    end

    test "handles 500 errors gracefully" do
      {:ok, result} = MicroCrawler.crawl("http://localhost:4002/error/500")

      assert result.pages_failed > 0

      error_page = List.first(result.pages)
      assert error_page
      assert not is_nil(error_page.error)
    end

    test "handles timeouts with configured limits" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/timeout",
          # 1 second timeout
          timeout_per_page: 1000
        )

      assert result.pages_failed > 0

      timeout_page = List.first(result.pages)
      assert timeout_page
      assert not is_nil(timeout_page.error)

      assert String.contains?(timeout_page.error, "timeout") or
               String.contains?(timeout_page.error, "fetch_failed")
    end

    test "handles redirects when configured" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/redirect",
          follow_redirects: true
        )

      # Should follow redirect and get final page
      assert result.pages_crawled > 0

      # Should get the redirected-to page (page1)
      redirected_page =
        Enum.find(result.pages, fn page ->
          String.contains?(page.content || "", "Page 1 Content")
        end)

      assert redirected_page
    end

    test "generates comprehensive error summary" do
      # Create a scenario with mixed success and failures
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain,
          # May cause some timeouts
          timeout_per_page: 1000
        )

      # Verify error summary structure
      assert Map.has_key?(result, :error_summary)
      assert Map.has_key?(result.error_summary, :total_errors)
      assert Map.has_key?(result.error_summary, :error_types)
      assert Map.has_key?(result.error_summary, :error_rate)
      assert is_number(result.error_summary.error_rate)
      assert result.error_summary.error_rate >= 0.0
      assert result.error_summary.error_rate <= 1.0
    end
  end

  describe "content extraction integration" do
    test "extracts full content when configured" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          content_extraction: :full,
          domain_scope: :same_domain
        )

      primary_page =
        Enum.find(result.pages, fn page ->
          page.url == "http://localhost:4002/primary"
        end)

      assert primary_page
      assert primary_page.title == "Primary Test Page"
      assert String.contains?(primary_page.content, "main content")
      assert primary_page.word_count > 0
      assert is_list(primary_page.links)
      assert length(primary_page.links) > 0
      assert is_list(primary_page.images)
      assert is_map(primary_page.metadata)
    end

    test "extracts minimal content when configured" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          content_extraction: :minimal,
          domain_scope: :same_domain
        )

      primary_page =
        Enum.find(result.pages, fn page ->
          page.url == "http://localhost:4002/primary"
        end)

      assert primary_page
      # Minimal extraction may have limited metadata
      assert is_binary(primary_page.title) or is_nil(primary_page.title)
    end

    test "extracts metadata only when configured" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          content_extraction: :metadata_only,
          domain_scope: :same_domain
        )

      primary_page =
        Enum.find(result.pages, fn page ->
          page.url == "http://localhost:4002/primary"
        end)

      assert primary_page
      assert is_map(primary_page.metadata)
      # Content might be nil or empty for metadata-only extraction
    end
  end

  describe "batch crawling operations" do
    test "crawls multiple URLs concurrently" do
      urls = [
        "http://localhost:4002/page1",
        "http://localhost:4002/page2",
        "http://localhost:4002/primary"
      ]

      {:ok, results} =
        MicroCrawler.crawl_batch(urls,
          max_concurrent: 2,
          domain_scope: :same_domain
        )

      assert length(results) == 3

      # All should be successful results
      successful_results = Enum.filter(results, &match?({:ok, _}, &1))
      assert length(successful_results) >= 2

      # Each result should be a complete crawl result
      Enum.each(successful_results, fn {:ok, result} ->
        assert Map.has_key?(result, :starting_url)
        assert Map.has_key?(result, :pages_crawled)
        assert Map.has_key?(result, :crawl_duration_ms)
        assert is_list(result.pages)
      end)
    end

    test "handles mixed success and failure in batch" do
      urls = [
        "http://localhost:4002/page1",
        "http://localhost:4002/error/404",
        "http://localhost:4002/page2"
      ]

      {:ok, results} = MicroCrawler.crawl_batch(urls)

      assert length(results) == 3

      # Should have mix of success and failure
      successful_count = Enum.count(results, &match?({:ok, _}, &1))
      # At least some should succeed
      assert successful_count >= 1
    end

    test "respects batch concurrency limits" do
      urls = List.duplicate("http://localhost:4002/primary", 5)

      start_time = System.monotonic_time(:millisecond)
      {:ok, results} = MicroCrawler.crawl_batch(urls, max_concurrent: 2)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time

      assert length(results) == 5
      # Should take longer due to concurrency limiting
      # Should take measurable time
      assert duration > 100
    end
  end

  describe "performance and statistics" do
    test "generates comprehensive domain statistics" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain
        )

      assert Map.has_key?(result, :domain_statistics)

      # Should have statistics for localhost
      localhost_stats = Map.get(result.domain_statistics, "localhost")
      assert localhost_stats
      assert Map.has_key?(localhost_stats, :pages_crawled)
      assert Map.has_key?(localhost_stats, :total_words)
      assert Map.has_key?(localhost_stats, :average_fetch_time_ms)
      assert is_number(localhost_stats.average_fetch_time_ms)
    end

    test "tracks fetch and extraction timing" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/page1",
          content_extraction: :full
        )

      crawled_page =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/page1")
        end)

      assert crawled_page
      assert is_integer(crawled_page.fetch_duration_ms)
      assert crawled_page.fetch_duration_ms >= 0
      assert is_integer(crawled_page.extraction_duration_ms)
      assert crawled_page.extraction_duration_ms >= 0
    end

    test "handles large pages efficiently" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/large",
          content_extraction: :full
        )

      large_page =
        Enum.find(result.pages, fn page ->
          String.ends_with?(page.url, "/large")
        end)

      assert large_page
      # Should detect large content
      assert large_page.word_count > 1000
      assert String.contains?(large_page.title, "Large Page")
      # Should complete in reasonable time
      assert large_page.fetch_duration_ms < 10_000
    end

    test "calculates accurate page and link counts" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain
        )

      # Verify counts match actual data
      actual_crawled =
        Enum.count(result.pages, fn page ->
          is_nil(page.error)
        end)

      assert result.pages_crawled == actual_crawled

      actual_failed =
        Enum.count(result.pages, fn page ->
          not is_nil(page.error)
        end)

      assert result.pages_failed == actual_failed

      # Total links should be sum of all page links
      actual_total_links =
        result.pages
        |> Enum.map(fn page -> length(page.links || []) end)
        |> Enum.sum()

      assert result.total_links_discovered == actual_total_links
    end
  end

  describe "configuration options" do
    test "respects max_concurrent setting" do
      # Test with low concurrency
      {:ok, result1} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          max_concurrent: 1,
          domain_scope: :same_domain
        )

      # Test with high concurrency
      {:ok, result2} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          max_concurrent: 10,
          domain_scope: :same_domain
        )

      # Both should succeed, high concurrency might be faster
      assert result1.pages_crawled > 0
      assert result2.pages_crawled > 0
      # Same pages crawled
      assert result1.pages_crawled == result2.pages_crawled
    end

    test "respects max_pages_per_domain limit" do
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          max_pages_per_domain: 2,
          domain_scope: :same_domain
        )

      # Should not crawl more than 2 pages total (including primary)
      assert result.pages_crawled <= 2
      assert length(result.pages) <= 2
    end

    test "respects timeout_per_page setting" do
      # Short timeout should cause failures on slow pages
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          # Very short timeout
          timeout_per_page: 100,
          domain_scope: :same_domain
        )

      # Some pages might timeout and fail
      assert result.pages_crawled + result.pages_failed > 0
    end
  end

  describe "edge cases and robustness" do
    test "handles empty responses gracefully" do
      # Primary page should have content, but test error handling
      {:ok, result} = MicroCrawler.crawl("http://localhost:4002/primary")

      assert result.pages_crawled > 0
      # Should not crash on various content types
    end

    test "handles malformed URLs in discovered links" do
      # The test server provides well-formed URLs, but the crawler
      # should handle malformed URLs gracefully in real scenarios
      {:ok, result} =
        MicroCrawler.crawl("http://localhost:4002/primary",
          domain_scope: :same_domain
        )

      # Should complete crawl despite any URL parsing issues
      assert result.pages_crawled > 0
    end

    test "validates starting URL before crawling" do
      # Invalid URL should be rejected
      assert {:error, _reason} = MicroCrawler.crawl("not-a-url")
      assert {:error, _reason} = MicroCrawler.crawl("")
      assert {:error, _reason} = MicroCrawler.crawl("ftp://invalid-scheme.com")
    end

    test "handles DNS resolution failures" do
      # Non-existent domain should fail gracefully
      {:ok, result} = MicroCrawler.crawl("http://nonexistent.invalid.domain.local")

      assert result.pages_crawled == 0
      assert result.pages_failed == 1

      error_page = List.first(result.pages)
      assert error_page
      assert not is_nil(error_page.error)
    end
  end

  # Helper functions for testing

  defp count_successful_pages(result) do
    Enum.count(result.pages, fn page -> is_nil(page.error) end)
  end

  defp count_failed_pages(result) do
    Enum.count(result.pages, fn page -> not is_nil(page.error) end)
  end

  defp find_page_by_url(result, url_suffix) do
    Enum.find(result.pages, fn page ->
      String.ends_with?(page.url, url_suffix)
    end)
  end
end
