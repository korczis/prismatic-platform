defmodule PrismaticCrawlerCore.Test.CrawlerHelpers do
  @moduledoc """
  Test helpers for PrismaticCrawlerCore testing.

  Provides utilities for mocking HTTP responses, creating test crawler configs,
  and validating crawler behavior in controlled test environments.
  """

  import ExUnit.Assertions

  @doc """
  Creates a test crawler configuration with default values.
  """
  def create_test_config(overrides \\ %{}) do
    default_config = %{
      max_depth: 3,
      max_pages: 100,
      delay_ms: 100,
      user_agent: "PrismaticCrawlerCore-Test/1.0",
      timeout: 5000,
      follow_redirects: true,
      max_redirects: 5,
      respect_robots_txt: false,
      concurrent_requests: 2
    }

    Map.merge(default_config, overrides)
  end

  @doc """
  Creates mock HTTP response data for testing.
  """
  def mock_http_response(status \\ 200, body \\ "<html><body>Test</body></html>", headers \\ []) do
    default_headers = [
      {"content-type", "text/html; charset=utf-8"},
      {"content-length", to_string(byte_size(body))}
    ]

    %{
      status_code: status,
      body: body,
      headers: headers ++ default_headers,
      request_url: "http://test.example.com"
    }
  end

  @doc """
  Creates sample HTML content for crawler testing.
  """
  def sample_html(type \\ :basic) do
    case type do
      :basic ->
        """
        <html>
        <head><title>Test Page</title></head>
        <body>
          <h1>Test Content</h1>
          <a href="/page1">Link 1</a>
          <a href="/page2">Link 2</a>
        </body>
        </html>
        """

      :complex ->
        """
        <html>
        <head>
          <title>Complex Test Page</title>
          <meta name="description" content="Test description">
        </head>
        <body>
          <nav>
            <a href="/">Home</a>
            <a href="/about">About</a>
          </nav>
          <main>
            <article>
              <h1>Article Title</h1>
              <p>Article content here.</p>
              <a href="/article/1" class="internal">Read More</a>
            </article>
          </main>
          <footer>
            <a href="http://external.com" class="external">External Link</a>
          </footer>
        </body>
        </html>
        """

      :empty ->
        "<html><head><title>Empty</title></head><body></body></html>"

      _ ->
        sample_html(:basic)
    end
  end

  @doc """
  Validates that a crawler result has expected structure.
  """
  def assert_crawler_result(result, expected_keys \\ [:url, :status, :content, :links]) do
    assert is_map(result), "Crawler result should be a map"

    Enum.each(expected_keys, fn key ->
      assert Map.has_key?(result, key), "Crawler result missing key: #{inspect(key)}"
    end)

    result
  end

  @doc """
  Validates that extracted links have proper format.
  """
  def assert_valid_links(links) when is_list(links) do
    Enum.each(links, fn link ->
      assert is_map(link), "Each link should be a map, got: #{inspect(link)}"
      assert Map.has_key?(link, :url), "Link missing :url key"
      assert Map.has_key?(link, :text), "Link missing :text key"
      assert is_binary(link.url), "Link URL should be a string"
      assert is_binary(link.text), "Link text should be a string"
    end)

    links
  end

  @doc """
  Creates a test URL with optional parameters.
  """
  def test_url(path \\ "/", host \\ "test.example.com", scheme \\ "http") do
    "#{scheme}://#{host}#{path}"
  end

  @doc """
  Waits for async crawler operations to complete.
  """
  def wait_for_completion(timeout \\ 1000) do
    :timer.sleep(timeout)
  end

  @doc """
  Asserts that a crawler operation completes within timeout.
  """
  def assert_completes_within(fun, timeout_ms \\ 5000) when is_function(fun, 0) do
    task = Task.async(fun)

    case Task.yield(task, timeout_ms) do
      {:ok, result} ->
        result

      nil ->
        Task.shutdown(task)
        flunk("Crawler operation did not complete within #{timeout_ms}ms")
    end
  end

  @doc """
  Creates test extraction rules for validating parser behavior.
  """
  def test_extraction_rules do
    %{
      title: "title",
      links: "a[href]",
      content: "body",
      meta_description: "meta[name=description]"
    }
  end

  @doc """
  Validates extracted content has expected structure.
  """
  def assert_extracted_content(content, rules \\ test_extraction_rules()) do
    assert is_map(content), "Extracted content should be a map"

    Enum.each(rules, fn {key, _selector} ->
      assert Map.has_key?(content, key),
             "Extracted content missing key: #{inspect(key)}"
    end)

    content
  end

  @doc """
  Setup function for crawler tests that need clean state.
  """
  def setup_crawler_test(_context \\ %{}) do
    # Clean any existing ETS tables or processes
    # Reset any global state

    %{
      config: create_test_config(),
      base_url: test_url()
    }
  end

  @doc """
  Cleanup function for crawler tests.
  """
  def cleanup_crawler_test(_context \\ %{}) do
    # Clean up any created ETS tables
    # Stop any running processes
    # Reset global state
    :ok
  end
end
