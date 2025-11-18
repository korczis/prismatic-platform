defmodule Prismatic.WebCrawl.MicroCrawler do
  @moduledoc """
  Micro-crawler with 1-hop depth limit for gray zone OSINT operations.

  Features:
  - 1-hop depth: Crawls starting URL and all links found on that page
  - Domain constraint enforcement with configurable scope
  - Gray zone operations (no robots.txt compliance)
  - Content extraction and link discovery
  - Concurrent crawling with configurable limits
  - Result aggregation and deduplication

  Gray Zone Operations:
  - No robots.txt parsing or compliance
  - Aggressive crawling within configured limits
  - Configurable User-Agent rotation
  - SSL verification bypass for development
  - No crawl politeness delays beyond rate limiting

  ## Usage

      # Basic usage with 1-hop crawling
      {:ok, results} = MicroCrawler.crawl("https://example.com")

      # Advanced configuration
      {:ok, results} = MicroCrawler.crawl("https://example.com", [
        domain_scope: :same_domain,
        max_concurrent: 10,
        max_pages_per_domain: 50,
        include_external_links: true,
        content_extraction: :full
      ])

  ## Architecture

  The crawler operates in two phases:

  1. **Phase 1: Primary Page Crawl**
     - Fetch starting URL using WebFetch infrastructure
     - Extract content using HtmlExtractor
     - Discover all links using link extraction
     - Filter links based on domain constraints

  2. **Phase 2: Link Crawling (1-hop)**
     - Crawl all discovered links concurrently
     - Apply rate limiting and domain constraints
     - Extract content from each page
     - Aggregate results with deduplication

  Results include full content, metadata, link graph, and crawl statistics.
  """

  use GenServer
  require Logger

  alias Prismatic.WebFetch.Fetcher
  alias Prismatic.HtmlExtract.Extractor
  alias Prismatic.WebCrawl.UrlCanonicalizer

  @typedoc "Crawl configuration options"
  @type crawl_options :: [
          domain_scope: domain_scope(),
          max_concurrent: pos_integer(),
          max_pages_per_domain: pos_integer(),
          timeout_per_page: pos_integer(),
          include_external_links: boolean(),
          content_extraction: extraction_level(),
          follow_redirects: boolean(),
          respect_noindex: boolean(),
          user_agent_rotation: boolean(),
          gray_zone_ssl: boolean()
        ]

  @typedoc "Domain crawling scope"
  @type domain_scope :: :same_domain | :same_subdomain | :same_tld | :unrestricted

  @typedoc "Content extraction level"
  @type extraction_level :: :minimal | :basic | :full | :metadata_only

  @typedoc "Crawled page result"
  @type page_result :: %{
          url: String.t(),
          canonical_url: String.t(),
          status_code: integer(),
          title: String.t() | nil,
          content: String.t() | nil,
          summary: String.t() | nil,
          word_count: integer(),
          links: list(map()),
          images: list(map()),
          metadata: map(),
          language: String.t() | nil,
          crawl_timestamp: DateTime.t(),
          fetch_duration_ms: integer(),
          extraction_duration_ms: integer(),
          error: String.t() | nil
        }

  @typedoc "Complete crawl results"
  @type crawl_result :: %{
          starting_url: String.t(),
          pages_crawled: integer(),
          pages_failed: integer(),
          total_links_discovered: integer(),
          unique_domains: integer(),
          crawl_duration_ms: integer(),
          pages: list(page_result()),
          link_graph: map(),
          domain_statistics: map(),
          error_summary: map()
        }

  # Default configuration
  @default_options [
    domain_scope: :same_domain,
    max_concurrent: 5,
    max_pages_per_domain: 25,
    timeout_per_page: 30_000,
    include_external_links: false,
    content_extraction: :full,
    follow_redirects: true,
    # Gray zone: ignore noindex
    respect_noindex: false,
    user_agent_rotation: true,
    # Gray zone: bypass SSL verification
    gray_zone_ssl: true
  ]

  # State structure
  defstruct starting_url: nil,
            options: %{},
            crawled_urls: MapSet.new(),
            pending_urls: [],
            results: [],
            link_graph: %{},
            domain_stats: %{},
            error_count: 0,
            start_time: nil,
            crawl_complete: false

  ## Public API

  @doc """
  Crawls a URL with 1-hop depth limit.

  ## Parameters
    - url: Starting URL to crawl
    - options: Crawl configuration options

  ## Options
    - `:domain_scope` - How strictly to enforce domain constraints
    - `:max_concurrent` - Maximum concurrent requests (default: 5)
    - `:max_pages_per_domain` - Maximum pages per domain (default: 25)
    - `:timeout_per_page` - Request timeout per page (default: 30s)
    - `:include_external_links` - Include external links in results
    - `:content_extraction` - Level of content extraction
    - `:follow_redirects` - Follow HTTP redirects
    - `:respect_noindex` - Respect noindex meta tags (disabled for gray zone)
    - `:user_agent_rotation` - Rotate User-Agent strings
    - `:gray_zone_ssl` - Bypass SSL verification for gray zone ops

  ## Returns
    - `{:ok, crawl_result()}` - Complete crawl results
    - `{:error, reason}` - Crawl failed

  ## Examples
      # Basic crawl
      {:ok, results} = MicroCrawler.crawl("https://example.com")

      # Gray zone crawl with aggressive settings
      {:ok, results} = MicroCrawler.crawl("https://target.com", [
        domain_scope: :same_domain,
        max_concurrent: 20,
        max_pages_per_domain: 100,
        gray_zone_ssl: true,
        user_agent_rotation: true
      ])
  """
  @spec crawl(String.t(), crawl_options()) :: {:ok, crawl_result()} | {:error, term()}
  def crawl(url, options \\ []) do
    with {:ok, canonical_url} <- validate_and_canonicalize_url(url),
         {:ok, crawler_pid} <- start_crawler(canonical_url, options) do
      execute_crawl(crawler_pid)
    end
  end

  @doc """
  Crawls multiple URLs concurrently with 1-hop depth for each.

  ## Parameters
    - urls: List of starting URLs
    - options: Global crawl configuration

  ## Returns
    - `{:ok, list(crawl_result())}` - Results for each URL
    - `{:error, reason}` - Batch crawl failed

  ## Examples
      urls = ["https://example.com", "https://target.com"]
      {:ok, results} = MicroCrawler.crawl_batch(urls, max_concurrent: 3)
  """
  @spec crawl_batch(list(String.t()), crawl_options()) ::
          {:ok, list(crawl_result())} | {:error, term()}
  @spec crawl_batch(term(), term()) :: term()
  def crawl_batch(urls, options \\ []) when is_list(urls) do
    max_concurrent = Keyword.get(options, :max_concurrent, 3)

    results =
      urls
      |> Task.async_stream(
        fn url -> crawl(url, options) end,
        max_concurrency: max_concurrent,
        timeout: :infinity
      )
      |> Enum.map(fn
        {:ok, result} -> result
        {:exit, reason} -> {:error, {:task_exit, reason}}
      end)

    _success_count = Enum.count(results, &match?({:ok, _}, &1))
    error_count = Enum.count(results, &match?({:error, _}, &1))

    if error_count == 0 do
      {:ok, Enum.map(results, fn {:ok, result} -> result end)}
    else
      Logger.warning(
        "Batch crawl completed with #{error_count} errors out of #{length(urls)} URLs"
      )

      # Return mixed results for partial success
      {:ok, results}
    end
  end

  ## GenServer Implementation

  @doc false
  @spec start_link(term(), term()) :: {:ok, pid()} | {:error, term()}
  def start_link(starting_url, options) do
    GenServer.start_link(__MODULE__, {starting_url, options})
  end

  @impl GenServer
  def init({starting_url, options}) do
    merged_options = Keyword.merge(@default_options, options) |> Map.new()

    state = %__MODULE__{
      starting_url: starting_url,
      options: merged_options,
      start_time: System.monotonic_time(:millisecond)
    }

    Logger.info(
      "Starting micro-crawler for #{starting_url} with options: #{inspect(merged_options)}"
    )

    {:ok, state}
  end

  @impl GenServer
  def handle_call(:execute_crawl, _from, state) do
    try do
      # Phase 1: Crawl starting page
      {:ok, updated_state} = crawl_primary_page(state)

      # Phase 2: Discover and crawl links (1-hop)
      {:ok, final_state} = crawl_discovered_links(updated_state)

      # Generate final result
      result = generate_crawl_result(final_state)

      {:reply, {:ok, result}, final_state}
    rescue
      error ->
        Logger.error("Crawl execution failed: #{inspect(error)}")
        {:reply, {:error, {:crawl_failed, error}}, state}
    end
  end

  ## Private Functions

  @spec start_crawler(String.t(), crawl_options()) :: {:ok, pid()} | {:error, term()}
  defp start_crawler(starting_url, options) do
    case start_link(starting_url, options) do
      {:ok, pid} ->
        {:ok, pid}

      {:error, reason} ->
        Logger.error("Failed to start crawler: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @spec execute_crawl(pid()) :: {:ok, crawl_result()} | {:error, term()}
  defp execute_crawl(crawler_pid) do
    try do
      result = GenServer.call(crawler_pid, :execute_crawl, :infinity)
      GenServer.stop(crawler_pid, :normal)
      result
    catch
      :exit, {:timeout, _} ->
        GenServer.stop(crawler_pid, :kill)
        {:error, :crawl_timeout}

      :exit, reason ->
        {:error, {:crawler_exit, reason}}
    end
  end

  @spec validate_and_canonicalize_url(String.t()) :: {:ok, String.t()} | {:error, term()}
  defp validate_and_canonicalize_url(url) when is_binary(url) do
    case URI.parse(url) do
      %URI{scheme: scheme, host: host} when scheme in ["http", "https"] and not is_nil(host) ->
        canonical_url = UrlCanonicalizer.canonicalize(url)
        {:ok, canonical_url}

      _ ->
        {:error, :invalid_url}
    end
  end

  defp validate_and_canonicalize_url(_), do: {:error, :invalid_url}

  @spec crawl_primary_page(%__MODULE__{}) :: {:ok, %__MODULE__{}}
  defp crawl_primary_page(state) do
    Logger.info("Crawling primary page: #{state.starting_url}")

    case fetch_and_extract_page(state.starting_url, state.options) do
      {:ok, page_result} ->
        # Extract links for Phase 2
        discovered_links = extract_links_for_crawling(page_result, state)

        updated_state = %{
          state
          | crawled_urls: MapSet.put(state.crawled_urls, state.starting_url),
            pending_urls: discovered_links,
            results: [page_result],
            link_graph: %{state.starting_url => extract_link_urls(page_result.links)}
        }

        Logger.info(
          "Primary page crawled successfully, discovered #{length(discovered_links)} links"
        )

        {:ok, updated_state}

      {:error, reason} ->
        Logger.error("Failed to crawl primary page: #{inspect(reason)}")

        error_result = create_error_page_result(state.starting_url, reason)
        updated_state = %{state | results: [error_result], error_count: state.error_count + 1}

        {:ok, updated_state}
    end
  end

  @spec crawl_discovered_links(%__MODULE__{}) :: {:ok, %__MODULE__{}}
  defp crawl_discovered_links(state) do
    if Enum.empty?(state.pending_urls) do
      Logger.info("No links to crawl in Phase 2")
      {:ok, state}
    else
      Logger.info("Phase 2: Crawling #{length(state.pending_urls)} discovered links")

      # Crawl links concurrently with rate limiting
      link_results =
        state.pending_urls
        |> Enum.take(state.options.max_pages_per_domain)
        |> Task.async_stream(
          fn url -> fetch_and_extract_page(url, state.options) end,
          max_concurrency: state.options.max_concurrent,
          timeout: state.options.timeout_per_page,
          on_timeout: :kill_task
        )
        |> process_link_crawl_results()

      # Update state with results
      {successful_results, error_count} = separate_results(link_results)

      updated_link_graph =
        Enum.reduce(successful_results, state.link_graph, fn result, graph ->
          Map.put(graph, result.url, extract_link_urls(result.links))
        end)

      updated_state = %{
        state
        | crawled_urls:
            MapSet.union(state.crawled_urls, MapSet.new(Enum.map(successful_results, & &1.url))),
          results: state.results ++ link_results,
          link_graph: updated_link_graph,
          error_count: state.error_count + error_count
      }

      Logger.info(
        "Phase 2 complete: #{length(successful_results)} successful, #{error_count} errors"
      )

      {:ok, updated_state}
    end
  end

  @spec fetch_and_extract_page(String.t(), map()) ::
          {:ok, page_result()} | {:error, term()}
  defp fetch_and_extract_page(url, options) do
    fetch_start = System.monotonic_time(:millisecond)

    # Configure fetch options for gray zone operations
    fetch_opts = build_fetch_options(options)

    case Fetcher.fetch(url, fetch_opts) do
      {:ok, response} when response.status in 200..299 ->
        fetch_duration = System.monotonic_time(:millisecond) - fetch_start

        # Extract content
        extract_start = System.monotonic_time(:millisecond)
        extraction_result = extract_page_content(response.body, url, options)
        extract_duration = System.monotonic_time(:millisecond) - extract_start

        case extraction_result do
          {:ok, extracted_content} ->
            page_result = %{
              url: url,
              canonical_url: UrlCanonicalizer.canonicalize(url),
              status_code: response.status,
              title: extracted_content.title,
              content: extracted_content.content,
              summary: extracted_content.summary,
              word_count: extracted_content.word_count,
              links: extracted_content.links || [],
              images: extracted_content.images || [],
              metadata: extracted_content.metadata || %{},
              language: extracted_content.language,
              crawl_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
              fetch_duration_ms: fetch_duration,
              extraction_duration_ms: extract_duration,
              error: nil
            }

            emit_crawl_telemetry(url, :success, fetch_duration + extract_duration)
            {:ok, page_result}

          {:error, reason} ->
            Logger.warning("Content extraction failed for #{url}: #{inspect(reason)}")
            {:error, {:extraction_failed, reason}}
        end

      {:ok, response} ->
        Logger.warning("HTTP error #{response.status} for #{url}")
        {:error, {:http_error, response.status}}

      {:error, reason} ->
        Logger.warning("Fetch failed for #{url}: #{inspect(reason)}")
        {:error, {:fetch_failed, reason}}
    end
  end

  @spec build_fetch_options(map()) :: keyword()
  defp build_fetch_options(options) do
    base_opts = [
      timeout: options.timeout_per_page,
      follow_redirects: options.follow_redirects,
      headers: [
        {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8"},
        {"Accept-Language", "en-US,en;q=0.5"},
        {"Accept-Encoding", "gzip, deflate"},
        {"Cache-Control", "no-cache"},
        {"Connection", "keep-alive"},
        {"Upgrade-Insecure-Requests", "1"}
      ]
    ]

    # Add User-Agent (rotated if enabled)
    ua_opts =
      if options.user_agent_rotation do
        [user_agent: get_rotating_user_agent()]
      else
        [user_agent: "PrismaticCrawler/1.0 (+https://prismatic.ai)"]
      end

    # Add gray zone SSL options
    ssl_opts =
      if options.gray_zone_ssl do
        [ssl_verify: :verify_none]
      else
        []
      end

    base_opts ++ ua_opts ++ ssl_opts
  end

  @spec get_rotating_user_agent() :: String.t()
  defp get_rotating_user_agent do
    user_agents = [
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
      "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:120.0) Gecko/20100101 Firefox/120.0",
      "Mozilla/5.0 (Macintosh; Intel Mac OS X 10.15; rv:120.0) Gecko/20100101 Firefox/120.0"
    ]

    Enum.random(user_agents)
  end

  @spec extract_page_content(String.t(), String.t(), map()) ::
          {:ok, map()} | {:error, term()}
  defp extract_page_content(html, _url, options) do
    extraction_opts =
      case options.content_extraction do
        :minimal ->
          [include_metadata: false, include_links: false, include_images: false]

        :basic ->
          [include_metadata: true, include_links: true, include_images: false]

        :full ->
          [
            include_metadata: true,
            include_links: true,
            include_images: true,
            include_tables: true
          ]

        :metadata_only ->
          [include_content: false, include_metadata: true, include_links: true]

        _ ->
          []
      end

    case Extractor.extract_content(html, extraction_opts) do
      {:ok, extracted} -> {:ok, extracted}
      {:error, reason} -> {:error, reason}
    end
  end

  @spec extract_links_for_crawling(page_result(), %__MODULE__{}) :: list(String.t())
  defp extract_links_for_crawling(page_result, state) do
    page_result.links
    |> Enum.filter(&is_crawlable_link(&1, state))
    |> Enum.map(& &1["url"])
    |> Enum.reject(&MapSet.member?(state.crawled_urls, &1))
    |> Enum.uniq()
    |> apply_domain_constraints(state.starting_url, state.options.domain_scope)
    |> Enum.take(state.options.max_pages_per_domain)
  end

  @spec is_crawlable_link(map(), %__MODULE__{}) :: boolean()
  defp is_crawlable_link(link, _state) do
    url = link["url"] || ""
    type = link["type"] || ""

    # Only crawl HTTP/HTTPS links
    uri = URI.parse(url)
    # Skip anchor, email, phone, etc.
    uri.scheme in ["http", "https"] and
      not is_nil(uri.host) and
      type in ["internal", "external"]
  end

  @spec apply_domain_constraints(list(String.t()), String.t(), domain_scope()) :: list(String.t())
  defp apply_domain_constraints(urls, starting_url, domain_scope) do
    starting_uri = URI.parse(starting_url)

    Enum.filter(urls, fn url ->
      url_uri = URI.parse(url)
      check_domain_constraint(starting_uri, url_uri, domain_scope)
    end)
  end

  @spec check_domain_constraint(URI.t(), URI.t(), domain_scope()) :: boolean()
  defp check_domain_constraint(starting_uri, url_uri, :same_domain) do
    starting_uri.host == url_uri.host
  end

  defp check_domain_constraint(starting_uri, url_uri, :same_subdomain) do
    extract_root_domain(starting_uri.host) == extract_root_domain(url_uri.host)
  end

  defp check_domain_constraint(starting_uri, url_uri, :same_tld) do
    starting_tld = extract_tld(starting_uri.host)
    url_tld = extract_tld(url_uri.host)
    starting_tld == url_tld and not is_nil(starting_tld)
  end

  defp check_domain_constraint(_starting_uri, _url_uri, :unrestricted) do
    true
  end

  @spec extract_root_domain(String.t() | nil) :: String.t() | nil
  defp extract_root_domain(nil), do: nil

  defp extract_root_domain(host) do
    parts = String.split(host, ".")

    case length(parts) do
      n when n >= 2 -> Enum.take(parts, -2) |> Enum.join(".")
      _ -> host
    end
  end

  @spec extract_tld(String.t() | nil) :: String.t() | nil
  defp extract_tld(nil), do: nil

  defp extract_tld(host) do
    case String.split(host, ".") do
      parts when length(parts) >= 2 -> List.last(parts)
      _ -> nil
    end
  end

  @spec extract_link_urls(list(map())) :: list(String.t())
  defp extract_link_urls(links) when is_list(links) do
    Enum.map(links, fn link -> link["url"] end)
    |> Enum.filter(& &1)
  end

  defp extract_link_urls(_), do: []

  @spec process_link_crawl_results(Enumerable.t()) :: list(page_result())
  defp process_link_crawl_results(async_stream_results) do
    Enum.map(async_stream_results, fn
      {:ok, {:ok, page_result}} ->
        page_result

      {:ok, {:error, reason}} ->
        # Create error result for failed fetch
        %{error: "Fetch failed: #{inspect(reason)}", url: "unknown"}

      {:exit, :timeout} ->
        %{error: "Timeout", url: "unknown"}

      {:exit, reason} ->
        %{error: "Task exit: #{inspect(reason)}", url: "unknown"}
    end)
  end

  @spec separate_results(list(page_result())) :: {list(page_result()), integer()}
  defp separate_results(results) do
    successful =
      Enum.filter(results, fn result ->
        is_nil(Map.get(result, :error))
      end)

    error_count = length(results) - length(successful)
    {successful, error_count}
  end

  @spec create_error_page_result(String.t(), term()) :: page_result()
  defp create_error_page_result(url, reason) do
    %{
      url: url,
      canonical_url: UrlCanonicalizer.canonicalize(url),
      status_code: nil,
      title: nil,
      content: nil,
      summary: nil,
      word_count: 0,
      links: [],
      images: [],
      metadata: %{},
      language: nil,
      crawl_timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      fetch_duration_ms: 0,
      extraction_duration_ms: 0,
      error: "#{inspect(reason)}"
    }
  end

  @spec generate_crawl_result(%__MODULE__{}) :: crawl_result()
  defp generate_crawl_result(state) do
    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - state.start_time

    successful_pages =
      Enum.filter(state.results, fn result ->
        is_nil(Map.get(result, :error))
      end)

    unique_domains =
      state.results
      |> Enum.map(fn result -> URI.parse(result.url).host end)
      |> Enum.filter(& &1)
      |> Enum.uniq()
      |> length()

    total_links =
      state.results
      |> Enum.map(fn result -> length(result.links || []) end)
      |> Enum.sum()

    error_summary = generate_error_summary(state.results)
    domain_stats = generate_domain_statistics(state.results)

    %{
      starting_url: state.starting_url,
      pages_crawled: length(successful_pages),
      pages_failed: state.error_count,
      total_links_discovered: total_links,
      unique_domains: unique_domains,
      crawl_duration_ms: total_duration,
      pages: state.results,
      link_graph: state.link_graph,
      domain_statistics: domain_stats,
      error_summary: error_summary
    }
  end

  @spec generate_error_summary(list(page_result())) :: map()
  defp generate_error_summary(results) do
    error_results =
      Enum.filter(results, fn result ->
        not is_nil(Map.get(result, :error))
      end)

    error_types =
      error_results
      |> Enum.map(fn result -> classify_error_type(result.error) end)
      |> Enum.frequencies()

    %{
      total_errors: length(error_results),
      error_types: error_types,
      error_rate: length(error_results) / max(length(results), 1)
    }
  end

  @spec classify_error_type(String.t()) :: String.t()
  defp classify_error_type(error) when is_binary(error) do
    cond do
      String.contains?(error, "timeout") ->
        "timeout"

      String.contains?(error, "dns") or String.contains?(error, "nxdomain") ->
        "dns_failure"

      String.contains?(error, "connection") or String.contains?(error, "refused") ->
        "connection_error"

      String.contains?(error, "ssl") or String.contains?(error, "tls") ->
        "ssl_error"

      String.contains?(error, "http") ->
        "http_error"

      String.contains?(error, "extraction") ->
        "content_extraction_error"

      true ->
        "unknown_error"
    end
  end

  defp classify_error_type(_), do: "unknown_error"

  @spec generate_domain_statistics(list(page_result())) :: map()
  defp generate_domain_statistics(results) do
    results
    |> Enum.filter(fn result -> is_nil(Map.get(result, :error)) end)
    |> Enum.group_by(fn result -> URI.parse(result.url).host end)
    |> Enum.map(fn {domain, domain_results} ->
      total_words = Enum.sum(Enum.map(domain_results, & &1.word_count))

      avg_fetch_time =
        domain_results
        |> Enum.map(& &1.fetch_duration_ms)
        |> average()

      {domain,
       %{
         pages_crawled: length(domain_results),
         total_words: total_words,
         average_fetch_time_ms: avg_fetch_time,
         languages: Enum.map(domain_results, & &1.language) |> Enum.uniq() |> Enum.filter(& &1)
       }}
    end)
    |> Map.new()
  end

  @spec average(list(number())) :: float()
  defp average([]), do: 0.0

  defp average(numbers) when is_list(numbers) do
    Enum.sum(numbers) / length(numbers)
  end

  @spec emit_crawl_telemetry(String.t(), atom(), integer()) :: :ok
  defp emit_crawl_telemetry(url, status, duration_ms) do
    :telemetry.execute(
      [:prismatic, :web_crawl, :micro_crawler, :page_crawl],
      %{duration: duration_ms},
      %{url: url, status: status}
    )
  end
end
