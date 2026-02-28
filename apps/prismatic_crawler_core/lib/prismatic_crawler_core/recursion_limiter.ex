defmodule PrismaticCrawlerCore.RecursionLimiter do
  @moduledoc """
  Prevents infinite loops and excessive recursion during crawling.

  Provides three core protections:
  - Cycle detection: Identifies when crawl returns to already-visited URL
  - Depth limiting: Enforces maximum crawl depth
  - URL deduplication: Prevents redundant crawling of same URL

  Used by Step 3 of OSINT MVP 7×7 protocol to ensure safe crawling.
  """

  require Logger

  @type url :: String.t()
  @type limiter_state :: %{
          visited_urls: MapSet.t(url()),
          url_depths: %{url() => non_neg_integer()},
          max_depth: non_neg_integer(),
          max_urls: non_neg_integer(),
          cycle_checks: non_neg_integer()
        }

  @doc """
  Initialize recursion limiter state.

  ## Parameters
  - `opts` - Options including:
    - `:max_depth` - Maximum crawl depth (default: 5)
    - `:max_urls` - Maximum total URLs to visit (default: 1000)

  ## Returns
  - Initial limiter state

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_depth: 3, max_urls: 100)
      iex> state.max_depth
      3
      iex> state.max_urls
      100
  """
  @spec init(keyword()) :: limiter_state()
  def init(opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, 5)
    max_urls = Keyword.get(opts, :max_urls, 1000)

    %{
      visited_urls: MapSet.new(),
      url_depths: %{},
      max_depth: max_depth,
      max_urls: max_urls,
      cycle_checks: 0
    }
  end

  @doc """
  Check if URL can be crawled without violating limits.

  Performs comprehensive check:
  1. URL not already visited (cycle detection)
  2. Depth limit not exceeded
  3. Total URL limit not exceeded

  ## Parameters
  - `state` - Current limiter state
  - `url` - URL to check
  - `depth` - Proposed depth for this URL

  ## Returns
  - `{:ok, state}` if URL can be crawled
  - `{:error, reason, state}` if URL should be skipped

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_depth: 2)
      iex> {:ok, _updated_state} = PrismaticCrawlerCore.RecursionLimiter.check_cycle(state, "https://example.com", 0)

      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_depth: 2)
      iex> {:error, :depth_limit_exceeded, _state} = PrismaticCrawlerCore.RecursionLimiter.check_cycle(state, "https://example.com", 5)
  """
  @spec check_cycle(limiter_state(), url(), non_neg_integer()) ::
          {:ok, limiter_state()} | {:error, atom(), limiter_state()}
  def check_cycle(state, url, depth) when is_binary(url) and is_integer(depth) do
    updated_state = %{state | cycle_checks: state.cycle_checks + 1}

    cond do
      MapSet.member?(state.visited_urls, url) ->
        Logger.debug("Cycle detected", url: url, depth: depth)
        {:error, :already_visited, updated_state}

      depth > state.max_depth ->
        Logger.debug("Depth limit exceeded", url: url, depth: depth, max: state.max_depth)
        {:error, :depth_limit_exceeded, updated_state}

      MapSet.size(state.visited_urls) >= state.max_urls ->
        Logger.debug("URL limit reached", count: MapSet.size(state.visited_urls))
        {:error, :url_limit_reached, updated_state}

      true ->
        {:ok, updated_state}
    end
  end

  @doc """
  Mark URL as visited and track its depth.

  Updates state to record that URL has been crawled at given depth.
  This enables cycle detection on future checks.

  ## Parameters
  - `state` - Current limiter state
  - `url` - URL that was visited
  - `depth` - Depth at which URL was visited

  ## Returns
  - Updated limiter state

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init()
      iex> state = PrismaticCrawlerCore.RecursionLimiter.track_visited_url(state, "https://example.com", 0)
      iex> MapSet.member?(state.visited_urls, "https://example.com")
      true
  """
  @spec track_visited_url(limiter_state(), url(), non_neg_integer()) :: limiter_state()
  def track_visited_url(state, url, depth) when is_binary(url) and is_integer(depth) do
    %{
      state
      | visited_urls: MapSet.put(state.visited_urls, url),
        url_depths: Map.put(state.url_depths, url, depth)
    }
  end

  @doc """
  Enforce maximum depth limit for URL.

  Validates that proposed depth does not exceed configured maximum.

  ## Parameters
  - `state` - Current limiter state
  - `depth` - Proposed depth to check

  ## Returns
  - `:ok` if depth is within limits
  - `{:error, :depth_limit_exceeded}` if depth exceeds maximum

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_depth: 3)
      iex> PrismaticCrawlerCore.RecursionLimiter.enforce_depth_limit(state, 2)
      :ok

      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_depth: 3)
      iex> PrismaticCrawlerCore.RecursionLimiter.enforce_depth_limit(state, 5)
      {:error, :depth_limit_exceeded}
  """
  @spec enforce_depth_limit(limiter_state(), non_neg_integer()) ::
          :ok | {:error, :depth_limit_exceeded}
  def enforce_depth_limit(state, depth) when is_integer(depth) do
    if depth <= state.max_depth do
      :ok
    else
      {:error, :depth_limit_exceeded}
    end
  end

  @doc """
  Check if URL has already been visited.

  Simple O(1) lookup in visited URL set.

  ## Parameters
  - `state` - Current limiter state
  - `url` - URL to check

  ## Returns
  - `true` if URL has been visited
  - `false` if URL is new

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init()
      iex> state = PrismaticCrawlerCore.RecursionLimiter.track_visited_url(state, "https://example.com", 0)
      iex> PrismaticCrawlerCore.RecursionLimiter.visited?(state, "https://example.com")
      true

      iex> state = PrismaticCrawlerCore.RecursionLimiter.init()
      iex> PrismaticCrawlerCore.RecursionLimiter.visited?(state, "https://other.com")
      false
  """
  @spec visited?(limiter_state(), url()) :: boolean()
  def visited?(state, url) when is_binary(url) do
    MapSet.member?(state.visited_urls, url)
  end

  @doc """
  Get depth at which URL was visited.

  Returns the depth recorded when URL was first visited.

  ## Parameters
  - `state` - Current limiter state
  - `url` - URL to look up

  ## Returns
  - `{:ok, depth}` if URL has been visited
  - `:error` if URL is unknown

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init()
      iex> state = PrismaticCrawlerCore.RecursionLimiter.track_visited_url(state, "https://example.com", 2)
      iex> PrismaticCrawlerCore.RecursionLimiter.get_url_depth(state, "https://example.com")
      {:ok, 2}
  """
  @spec get_url_depth(limiter_state(), url()) :: {:ok, non_neg_integer()} | :error
  def get_url_depth(state, url) when is_binary(url) do
    case Map.fetch(state.url_depths, url) do
      {:ok, depth} -> {:ok, depth}
      :error -> :error
    end
  end

  @doc """
  Get current statistics about limiter state.

  Provides metrics for monitoring crawl progress and limits.

  ## Parameters
  - `state` - Current limiter state

  ## Returns
  - Map with statistics including:
    - `:visited_count` - Number of URLs visited
    - `:max_urls` - Maximum URL limit
    - `:max_depth` - Maximum depth limit
    - `:cycle_checks` - Number of cycle checks performed
    - `:utilization` - Percentage of URL limit used

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_urls: 100)
      iex> state = PrismaticCrawlerCore.RecursionLimiter.track_visited_url(state, "https://example.com", 0)
      iex> stats = PrismaticCrawlerCore.RecursionLimiter.get_stats(state)
      iex> stats.visited_count
      1
  """
  @spec get_stats(limiter_state()) :: map()
  def get_stats(state) do
    visited_count = MapSet.size(state.visited_urls)
    utilization = if state.max_urls > 0, do: visited_count / state.max_urls * 100, else: 0.0

    %{
      visited_count: visited_count,
      max_urls: state.max_urls,
      max_depth: state.max_depth,
      cycle_checks: state.cycle_checks,
      utilization: Float.round(utilization, 2)
    }
  end

  @doc """
  Reset limiter state.

  Clears all visited URLs and resets counters while preserving limits.

  ## Parameters
  - `state` - Current limiter state

  ## Returns
  - Fresh limiter state with same limits

  ## Example
      iex> state = PrismaticCrawlerCore.RecursionLimiter.init(max_depth: 3)
      iex> state = PrismaticCrawlerCore.RecursionLimiter.track_visited_url(state, "https://example.com", 0)
      iex> state = PrismaticCrawlerCore.RecursionLimiter.reset(state)
      iex> MapSet.size(state.visited_urls)
      0
  """
  @spec reset(limiter_state()) :: limiter_state()
  def reset(state) do
    %{
      state
      | visited_urls: MapSet.new(),
        url_depths: %{},
        cycle_checks: 0
    }
  end

  @doc """
  Normalize URL for consistent comparison.

  Applies normalization rules:
  - Convert to lowercase
  - Remove trailing slashes
  - Remove common tracking parameters
  - Sort query parameters

  ## Parameters
  - `url` - URL to normalize

  ## Returns
  - Normalized URL string

  ## Example
      iex> PrismaticCrawlerCore.RecursionLimiter.normalize_url("https://Example.com/path/")
      "https://example.com/path"

      iex> PrismaticCrawlerCore.RecursionLimiter.normalize_url("https://example.com?b=2&a=1")
      "https://example.com?a=1&b=2"
  """
  @spec normalize_url(url()) :: url()
  def normalize_url(url) when is_binary(url) do
    normalized =
      url
      |> String.downcase()
      |> remove_tracking_params()
      |> sort_query_params()

    # Remove trailing slash but preserve query parameters
    case String.split(normalized, "?", parts: 2) do
      [path_part] -> String.trim_trailing(path_part, "/")
      [path_part, query_part] -> String.trim_trailing(path_part, "/") <> "?" <> query_part
    end
  end

  # Private functions

  defp remove_tracking_params(url) do
    # Remove common tracking parameters
    tracking_params = ["utm_source", "utm_medium", "utm_campaign", "fbclid", "gclid"]

    uri = URI.parse(url)

    if uri.query do
      cleaned_query =
        uri.query
        |> URI.decode_query()
        |> Enum.reject(fn {key, _} -> key in tracking_params end)
        |> URI.encode_query()

      updated_uri = %{uri | query: if(cleaned_query == "", do: nil, else: cleaned_query)}
      URI.to_string(updated_uri)
    else
      url
    end
  end

  defp sort_query_params(url) do
    uri = URI.parse(url)

    if uri.query do
      sorted_query =
        uri.query
        |> URI.decode_query()
        |> Enum.sort()
        |> URI.encode_query()

      updated_uri = %{uri | query: sorted_query}
      URI.to_string(updated_uri)
    else
      url
    end
  end
end
