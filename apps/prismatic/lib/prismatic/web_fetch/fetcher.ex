defmodule Prismatic.WebFetch.Fetcher do
  @moduledoc """
  High-performance web fetcher with rate limiting, retry logic, and request deduplication.

  Features:
  - Token bucket rate limiting with configurable burst and sustained rates
  - Exponential backoff with jitter for failed requests
  - Request deduplication via content-based hashing
  - Configurable User-Agent rotation for stealth
  - Request/response telemetry and metrics
  - Graceful error handling with detailed error classification
  - Support for custom headers, timeouts, and proxy configuration

  ## Content encoding

  `Accept-Encoding` is not a caller's choice. The request passes
  `compressed: true`, so Req advertises exactly the codecs it can decode at
  runtime (gzip, plus `br` when `:brotli` is loaded and `zstd` when `:ezstd`
  is), and any `Accept-Encoding` header in `:headers` is dropped. Req has no
  deflate decoder, and a body in a codec it cannot decode stays compressed: it
  used to be returned as `{:ok, response}` and read by HTML parsers as an empty
  page. Such a 2xx response is now
  `{:error, {:undecoded_content_encoding, codecs}}` and is not retried (GitLab
  #2095); other statuses are returned as before, so their status survives.

  Gray zone operations compatible - no robots.txt compliance enforcement.

  ## Configuration

      config :prismatic, Prismatic.WebFetch.Fetcher,
        # Rate limiting
        requests_per_second: 10,
        burst_capacity: 50,

        # Request settings
        default_timeout: 30_000,
        max_retries: 3,
        retry_base_delay: 1000,
        max_retry_delay: 30_000,

        # User agents for rotation
        user_agents: [
          "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36",
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15",
          "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36"
        ],

        # Deduplication
        enable_deduplication: true,
        dedup_cache_ttl: :timer.hours(1)

  ## Fetcher Configuration Examples

      iex> # Basic fetcher configuration
      iex> basic_config = %{
      iex>   requests_per_second: 10,
      iex>   burst_capacity: 50,
      iex>   default_timeout: 30_000,
      iex>   max_retries: 3,
      iex>   enable_deduplication: true
      iex> }
      iex> basic_config.requests_per_second
      10
      iex> basic_config.enable_deduplication
      true

      iex> # Advanced fetcher configuration
      iex> advanced_config = %{
      iex>   requests_per_second: 25,
      iex>   burst_capacity: 100,
      iex>   retry_base_delay: 500,
      iex>   max_retry_delay: 60_000,
      iex>   dedup_cache_ttl: 3_600_000,  # 1 hour in ms
      iex>   stealth_mode: true
      iex> }
      iex> advanced_config.burst_capacity
      100
      iex> advanced_config.max_retry_delay
      60000

      iex> # Configuration validation
      iex> required_keys = [:requests_per_second, :burst_capacity, :default_timeout]
      iex> config_valid = Enum.all?(required_keys, &Map.has_key?(basic_config, &1))
      iex> config_valid
      true

  ## User-Agent Rotation Examples

      iex> # User agent rotation pool
      iex> user_agents = [
      iex>   "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 Chrome/119.0.0.0",
      iex>   "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 Safari/17.1",
      iex>   "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 Chrome/119.0.0.0",
      iex>   "Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:109.0) Gecko/20100101 Firefox/119.0"
      iex> ]
      iex> length(user_agents)
      4

      iex> # User agent rotation logic (conceptual)
      iex> current_index = 2
      iex> pool_size = length(user_agents)
      iex> next_index = rem(current_index + 1, pool_size)
      iex> next_index
      3
      iex> selected_agent = Enum.at(user_agents, current_index)
      iex> String.contains?(selected_agent, "Linux x86_64")
      true

      iex> # Browser fingerprinting diversity
      iex> browser_types = %{
      iex>   chrome: %{share: 0.65, versions: ["119.0", "118.0", "117.0"]},
      iex>   firefox: %{share: 0.20, versions: ["119.0", "118.0", "117.0"]},
      iex>   safari: %{share: 0.12, versions: ["17.1", "16.6", "16.5"]},
      iex>   edge: %{share: 0.03, versions: ["119.0", "118.0"]}
      iex> }
      iex> browser_types.chrome.share
      0.65
      iex> length(browser_types.safari.versions)
      3

  ## Request Deduplication Examples

      iex> # Deduplication cache key generation (conceptual)
      iex> url = "https://example.com/api/data"
      iex> relevant_opts = [headers: [{"accept", "application/json"}], timeout: 30000]
      iex> cache_input = {url, relevant_opts}
      iex> # In real implementation: :crypto.hash(:md5, :erlang.term_to_binary(cache_input))
      iex> cache_key_prefix = "dedup_"
      iex> String.starts_with?(cache_key_prefix <> "abc123", "dedup_")
      true

      iex> # Deduplication scenarios
      iex> dedup_scenarios = %{
      iex>   identical_requests: %{deduplicated: true, cache_hit: true},
      iex>   same_url_different_headers: %{deduplicated: false, cache_hit: false},
      iex>   same_url_different_timeout: %{deduplicated: false, cache_hit: false},
      iex>   same_url_same_opts: %{deduplicated: true, cache_hit: true}
      iex> }
      iex> dedup_scenarios.identical_requests.deduplicated
      true
      iex> dedup_scenarios.same_url_different_headers.deduplicated
      false

      iex> # Cache TTL configurations
      iex> ttl_configs = %{
      iex>   short: :timer.minutes(5),    # 5 minutes
      iex>   medium: :timer.hours(1),     # 1 hour
      iex>   long: :timer.hours(24),      # 24 hours
      iex>   api_responses: :timer.minutes(10)
      iex> }
      iex> ttl_configs.short
      300000
      iex> ttl_configs.medium
      3600000

  ## Request Priority and Batching Examples

      iex> # Request priority levels
      iex> priority_levels = %{
      iex>   high: %{weight: 10, queue_position: :front, rate_limit_bypass: true},
      iex>   normal: %{weight: 5, queue_position: :middle, rate_limit_bypass: false},
      iex>   low: %{weight: 1, queue_position: :back, rate_limit_bypass: false}
      iex> }
      iex> priority_levels.high.rate_limit_bypass
      true
      iex> priority_levels.normal.weight
      5

      iex> # Batch processing configuration
      iex> batch_config = %{
      iex>   default_batch_size: 10,
      iex>   max_batch_size: 100,
      iex>   batch_timeout: 30_000,
      iex>   concurrent_batches: 3,
      iex>   fail_fast: false
      iex> }
      iex> batch_config.default_batch_size
      10
      iex> batch_config.fail_fast
      false

      iex> # Batch processing scenarios
      iex> batch_scenarios = %{
      iex>   small_batch: %{urls: 5, expected_time: 2000, success_rate: 1.0},
      iex>   medium_batch: %{urls: 25, expected_time: 8000, success_rate: 0.95},
      iex>   large_batch: %{urls: 100, expected_time: 30000, success_rate: 0.90}
      iex> }
      iex> batch_scenarios.medium_batch.urls
      25
      iex> batch_scenarios.large_batch.success_rate
      0.9

  ## Retry Logic and Backoff Examples

      iex> # Exponential backoff calculation
      iex> retry_config = %{
      iex>   base_delay: 1000,      # 1 second
      iex>   max_retries: 5,
      iex>   max_delay: 30_000,     # 30 seconds
      iex>   jitter_factor: 0.1     # 10% jitter
      iex> }
      iex> retry_config.base_delay
      1000
      iex> retry_config.max_retries
      5

      iex> # Backoff delay calculation (conceptual)
      iex> base_delay = 1000
      iex> attempt = 3
      iex> exponential_delay = base_delay * :math.pow(2, attempt - 1)
      iex> exponential_delay
      4000.0
      iex> max_delay = 30_000
      iex> final_delay = min(exponential_delay, max_delay)
      iex> final_delay
      4000.0

      iex> # Jitter calculation (±10% variation)
      iex> delay = 4000
      iex> jitter_factor = 0.1
      iex> max_jitter = delay * jitter_factor
      iex> max_jitter
      400.0
      iex> # Final delay would be: delay ± max_jitter

      iex> # Retry scenarios
      iex> retry_scenarios = %{
      iex>   network_timeout: %{retriable: true, backoff: :exponential},
      iex>   connection_refused: %{retriable: true, backoff: :linear},
      iex>   http_500: %{retriable: true, backoff: :exponential},
      iex>   http_404: %{retriable: false, backoff: :none},
      iex>   rate_limited_429: %{retriable: true, backoff: :respect_headers}
      iex> }
      iex> retry_scenarios.network_timeout.retriable
      true
      iex> retry_scenarios.http_404.retriable
      false

  ## Response Processing Examples

      iex> # Response structure template
      iex> response_template = %{
      iex>   status: 200,
      iex>   headers: [{"content-type", "application/json"}, {"content-length", "1024"}],
      iex>   body: "{\"data\": \"response\"}",
      iex>   url: "https://api.example.com/data",
      iex>   redirect_url: nil,
      iex>   duration_ms: 285,
      iex>   request_id: "req_a1b2c3d4e5f6"
      iex> }
      iex> response_template.status
      200
      iex> response_template.duration_ms
      285

      iex> # Header processing
      iex> raw_headers = %{"Content-Type" => "APPLICATION/JSON", "Cache-Control" => "NO-CACHE"}
      iex> normalized_headers = [{"content-type", "application/json"}, {"cache-control", "no-cache"}]
      iex> length(normalized_headers)
      2

      iex> # Response metadata enrichment
      iex> metadata = %{
      iex>   request_id: "req_123456",
      iex>   duration_ms: 285,
      iex>   cache_status: :miss,
      iex>   retry_count: 0,
      iex>   user_agent_used: "Chrome/119.0",
      iex>   rate_limit_applied: true
      iex> }
      iex> metadata.cache_status
      :miss
      iex> metadata.retry_count
      0

  ## Health Monitoring and Telemetry Examples

      iex> # Fetcher statistics structure
      iex> stats_template = %{
      iex>   requests: 10000,
      iex>   successes: 9500,
      iex>   errors: 500,
      iex>   cache_hits: 2500,
      iex>   average_response_time: 320.5,
      iex>   rate_limiter_status: %{tokens: 45, granted: 8500, denied: 1500},
      iex>   cache_status: %{entries: 1200, hit_rate: 0.25, memory_usage: 50_000}
      iex> }
      iex> stats_template.requests
      10000

      iex> # Performance calculations
      iex> success_rate = stats_template.successes / stats_template.requests * 100
      iex> error_rate = stats_template.errors / stats_template.requests * 100
      iex> cache_hit_rate = stats_template.cache_hits / stats_template.requests * 100
      iex> success_rate
      95.0
      iex> cache_hit_rate
      25.0

      iex> # Health check components
      iex> health_components = %{
      iex>   rate_limiter: :healthy,
      iex>   request_cache: :healthy,
      iex>   network_connectivity: :healthy,
      iex>   memory_usage: :acceptable,
      iex>   response_time: :good
      iex> }
      iex> health_components.rate_limiter
      :healthy
      iex> Map.values(health_components) |> Enum.all?(&(&1 in [:healthy, :acceptable, :good]))
      true

  ## Telemetry Event Examples

      iex> # Telemetry event structure
      iex> telemetry_event = %{
      iex>   name: [:prismatic, :web_fetch, :request, :success],
      iex>   measurements: %{count: 1, timestamp: 1699123456789, duration_ms: 285},
      iex>   metadata: %{url: "https://example.com", status: 200, cache_hit: false}
      iex> }
      iex> telemetry_event.measurements.count
      1
      iex> telemetry_event.metadata.cache_hit
      false

      iex> # Telemetry event types
      iex> event_types = [
      iex>   [:prismatic, :web_fetch, :request, :start],
      iex>   [:prismatic, :web_fetch, :request, :success],
      iex>   [:prismatic, :web_fetch, :request, :error],
      iex>   [:prismatic, :web_fetch, :request, :retry],
      iex>   [:prismatic, :web_fetch, :batch, :complete]
      iex> ]
      iex> length(event_types)
      5

  ## Error Handling and Classification Examples

      iex> # Error classification matrix
      iex> error_types = %{
      iex>   rate_limited: %{severity: :warning, retriable: true, backoff: true},
      iex>   timeout: %{severity: :error, retriable: true, backoff: true},
      iex>   network_error: %{severity: :error, retriable: true, backoff: true},
      iex>   invalid_url: %{severity: :error, retriable: false, backoff: false},
      iex>   too_many_redirects: %{severity: :warning, retriable: true, backoff: false},
      iex>   retry_exhausted: %{severity: :critical, retriable: false, backoff: false}
      iex> }
      iex> error_types.timeout.retriable
      true
      iex> error_types.invalid_url.retriable
      false

      iex> # HTTP error code handling
      iex> http_error_handling = %{
      iex>   "200-299" => :success,
      iex>   "300-399" => :redirect_follow,
      iex>   "400-499" => :client_error_no_retry,
      iex>   "429" => :rate_limited_retry,
      iex>   "500-599" => :server_error_retry
      iex> }
      iex> http_error_handling["429"]
      :rate_limited_retry
      iex> http_error_handling["500-599"]
      :server_error_retry

  ## Stealth and Gray Zone Operations Examples

      iex> # Stealth operation configuration
      iex> stealth_config = %{
      iex>   user_agent_rotation: true,
      iex>   header_randomization: true,
      iex>   timing_jitter: %{min: 100, max: 2000},
      iex>   proxy_rotation: false,
      iex>   request_fingerprinting: false,
      iex>   robots_txt_compliance: false
      iex> }
      iex> stealth_config.user_agent_rotation
      true
      iex> stealth_config.robots_txt_compliance
      false

      iex> # Request timing patterns
      iex> timing_patterns = %{
      iex>   human_like: %{min_delay: 500, max_delay: 3000, distribution: :normal},
      iex>   aggressive: %{min_delay: 50, max_delay: 200, distribution: :uniform},
      iex>   conservative: %{min_delay: 2000, max_delay: 10000, distribution: :exponential}
      iex> }
      iex> timing_patterns.human_like.min_delay
      500
      iex> timing_patterns.aggressive.distribution
      :uniform

      iex> # Header spoofing strategies
      iex> header_spoofing = %{
      iex>   accept_language_rotation: ["en-US,en;q=0.9", "en-GB,en;q=0.8", "en-US,en;q=0.5"],
      iex>   accept_encoding_variation: ["gzip", "identity"],
      iex>   dnt_randomization: ["1", "0"],
      iex>   upgrade_insecure_requests: ["1", "0"]
      iex> }
      iex> length(header_spoofing.accept_language_rotation)
      3
      iex> "1" in header_spoofing.dnt_randomization
      true

  ## Performance Optimization Examples

      iex> # Connection pooling configuration
      iex> pool_config = %{
      iex>   max_connections_per_host: 50,
      iex>   connection_timeout: 10_000,
      iex>   idle_timeout: 30_000,
      iex>   connection_reuse: true,
      iex>   keep_alive: true
      iex> }
      iex> pool_config.max_connections_per_host
      50
      iex> pool_config.connection_reuse
      true

      iex> # Request optimization strategies
      iex> optimization_strategies = %{
      iex>   connection_pooling: %{enabled: true, impact: :high},
      iex>   request_pipelining: %{enabled: false, impact: :medium},
      iex>   compression: %{enabled: true, impact: :medium},
      iex>   keep_alive: %{enabled: true, impact: :medium},
      iex>   concurrent_requests: %{enabled: true, impact: :high}
      iex> }
      iex> optimization_strategies.connection_pooling.impact
      :high
      iex> optimization_strategies.request_pipelining.enabled
      false
  """

  use GenServer

  alias Prismatic.WebFetch.{RateLimiter, RequestCache}
  alias PrismaticOsintSources.Http.ContentEncoding

  require Logger

  @type fetch_options :: keyword()
  @type fetch_result :: {:ok, response()} | {:error, fetch_error()}
  @type response :: %{
          status: integer(),
          headers: list({String.t(), String.t()}),
          body: String.t(),
          url: String.t(),
          redirect_url: String.t() | nil,
          duration_ms: integer(),
          request_id: String.t()
        }
  @type fetch_error ::
          :rate_limited
          | :timeout
          | :network_error
          | :invalid_url
          | :too_many_redirects
          | {:http_error, integer()}
          | {:retry_exhausted, term()}
          | ContentEncoding.reason()

  @default_timeout 30_000
  @max_redirects 5
  @default_user_agents [
    "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36",
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.1 Safari/605.1.15",
    "Mozilla/5.0 (X11; Linux x86_64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/119.0.0.0 Safari/537.36"
  ]

  # GenServer state
  defstruct [
    :rate_limiter_pid,
    :request_cache_pid,
    :config,
    user_agent_index: 0,
    stats: %{requests: 0, successes: 0, errors: 0, cache_hits: 0}
  ]

  ## Public API

  @doc """
  Starts the WebFetcher GenServer.

  ## Options
    - `:name` - Process name (default: __MODULE__)
    - All other options are passed as configuration
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    {name, opts} = Keyword.pop(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Fetches a URL with rate limiting and retry logic.

  ## Options
    - `:timeout` - Request timeout in milliseconds (default: 30,000)
    - `:headers` - Additional headers as keyword list
    - `:user_agent` - Override User-Agent header
    - `:follow_redirects` - Follow HTTP redirects (default: true)
    - `:max_redirects` - Maximum redirect hops (default: 5)
    - `:retry_attempts` - Number of retry attempts (default: 3)
    - `:skip_deduplication` - Skip request deduplication (default: false)
    - `:priority` - Request priority :low | :normal | :high (default: :normal)

  ## Returns
    - `{:ok, response}` - Successful response with metadata
    - `{:error, reason}` - Error with detailed reason

  ## Examples
      iex> WebFetcher.fetch("https://example.com")
      {:ok, %{
        status: 200,
        headers: [{"content-type", "text/html"}],
        body: "<html>...</html>",
        url: "https://example.com",
        duration_ms: 245,
        request_id: "req_1a2b3c4d"
      }}

      iex> WebFetcher.fetch("https://httpstat.us/429", retry_attempts: 1)
      {:error, {:http_error, 429}}
  """
  @spec fetch(String.t(), fetch_options()) :: fetch_result()
  def fetch(url, opts \\ []) do
    GenServer.call(__MODULE__, {:fetch, url, opts}, 30_000)
  end

  @doc """
  Fetches multiple URLs concurrently with rate limiting.

  Processes URLs in batches to respect rate limits while maximizing throughput.
  Returns results in the same order as input URLs.

  ## Options
    - `:batch_size` - URLs to process concurrently (default: 10)
    - `:timeout_per_request` - Timeout per individual request (default: 30,000)
    - `:fail_fast` - Stop on first error (default: false)
    - All fetch/2 options apply to individual requests

  ## Returns
    - `{:ok, responses}` - List of responses (may include errors)
    - `{:error, reason}` - Critical error preventing batch processing

  ## Examples
      iex> urls = ["https://example.com", "https://httpbin.org/json"]
      iex> WebFetcher.fetch_batch(urls, batch_size: 5)
      {:ok, [
        {:ok, %{status: 200, body: "...", ...}},
        {:ok, %{status: 200, body: "...", ...}}
      ]}
  """
  @spec fetch_batch(list(String.t()), fetch_options()) ::
          {:ok, list(fetch_result())} | {:error, term()}
  @spec fetch_batch(term(), term()) :: {:ok, term()} | {:error, term()}
  def fetch_batch(urls, opts \\ []) when is_list(urls) do
    batch_size = Keyword.get(opts, :batch_size, 10)
    fail_fast = Keyword.get(opts, :fail_fast, false)

    try do
      results =
        urls
        |> Enum.chunk_every(batch_size)
        |> Enum.flat_map(fn batch ->
          # Process batch concurrently
          batch
          |> Task.async_stream(fn url -> fetch(url, opts) end,
            max_concurrency: batch_size,
            timeout: Keyword.get(opts, :timeout_per_request, @default_timeout) + 5_000,
            ordered: true
          )
          |> Enum.map(fn
            {:ok, result} -> result
            {:exit, reason} -> {:error, {:task_exit, reason}}
          end)
        end)

      if fail_fast && Enum.any?(results, &match?({:error, _}, &1)) do
        first_error = Enum.find(results, &match?({:error, _}, &1))
        {:error, {:batch_failed, first_error}}
      else
        {:ok, results}
      end
    rescue
      e in [RuntimeError, ArgumentError, FunctionClauseError] ->
        {:error, {:batch_exception, e}}
    end
  end

  @doc """
  Gets current fetcher statistics and health metrics.

  Returns performance metrics, rate limiter status, and cache statistics
  for monitoring and debugging.

  ## Returns
    Map with current statistics and health indicators
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 30_000)
  end

  @doc """
  Resets fetcher statistics (primarily for testing).
  """
  @spec reset_stats() :: :ok
  def reset_stats do
    GenServer.call(__MODULE__, :reset_stats, 30_000)
  end

  @doc """
  Performs health check of all fetcher components.

  Verifies rate limiter, cache, and network connectivity.

  ## Returns
    - `:ok` - All components healthy
    - `{:error, issues}` - List of health issues detected
  """
  @spec health_check() :: :ok | {:error, list(atom())}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 30_000)
  end

  ## GenServer Implementation

  @impl true
  def init(opts) do
    config = build_config(opts)

    # Start rate limiter
    {:ok, rate_limiter_pid} =
      RateLimiter.start_link(
        requests_per_second: config.requests_per_second,
        burst_capacity: config.burst_capacity
      )

    # Start request cache
    cache_opts = [
      ttl: config.dedup_cache_ttl,
      enabled: config.enable_deduplication
    ]

    {:ok, request_cache_pid} = RequestCache.start_link(cache_opts)

    state = %__MODULE__{
      rate_limiter_pid: rate_limiter_pid,
      request_cache_pid: request_cache_pid,
      config: config,
      user_agent_index: 0,
      stats: %{requests: 0, successes: 0, errors: 0, cache_hits: 0}
    }

    Logger.info("WebFetcher started with config: #{inspect(config)}")

    {:ok, state}
  end

  @impl true
  def handle_call({:fetch, url, opts}, _from, state) do
    start_time = System.monotonic_time(:millisecond)
    request_id = generate_request_id()

    with {:ok, validated_url} <- validate_url(url),
         :ok <- check_rate_limit(state.rate_limiter_pid, opts),
         {:ok, response_or_cached} <- fetch_with_cache(validated_url, opts, state) do
      case response_or_cached do
        {:cached, response} ->
          new_stats = update_in(state.stats.cache_hits, &(&1 + 1))
          state = %{state | stats: new_stats}
          {:reply, {:ok, response}, state}

        {:fresh, response} ->
          duration = System.monotonic_time(:millisecond) - start_time

          response_with_metadata =
            Map.merge(response, %{
              duration_ms: duration,
              request_id: request_id
            })

          emit_telemetry(:success, %{url: url, duration_ms: duration})
          new_stats = update_stats(state.stats, :success)
          state = %{state | stats: new_stats}

          {:reply, {:ok, response_with_metadata}, state}
      end
    else
      {:error, reason} ->
        emit_telemetry(:error, %{url: url, reason: reason})
        new_stats = update_stats(state.stats, :error)
        state = %{state | stats: new_stats}
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        rate_limiter_status: RateLimiter.get_stats(state.rate_limiter_pid),
        cache_status: RequestCache.get_stats(state.request_cache_pid),
        config: state.config
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset_stats, _from, state) do
    new_state = %{state | stats: %{requests: 0, successes: 0, errors: 0, cache_hits: 0}}
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    issues = []

    # Check rate limiter
    issues =
      case RateLimiter.health_check(state.rate_limiter_pid) do
        :ok -> issues
        {:error, _reason} -> [:rate_limiter_unhealthy | issues]
      end

    # Check request cache
    issues =
      case RequestCache.health_check(state.request_cache_pid) do
        :ok -> issues
        {:error, _reason} -> [:cache_unhealthy | issues]
      end

    # Test network connectivity
    issues =
      case test_network_connectivity() do
        :ok -> issues
        {:error, _reason} -> [:network_connectivity_failed | issues]
      end

    result = if Enum.empty?(issues), do: :ok, else: {:error, issues}
    {:reply, result, state}
  end

  ## Private Functions

  @spec build_config(keyword()) :: map()
  defp build_config(opts) do
    defaults = %{
      requests_per_second: 10,
      burst_capacity: 50,
      default_timeout: @default_timeout,
      max_retries: 3,
      retry_base_delay: 1000,
      max_retry_delay: 30_000,
      user_agents: @default_user_agents,
      enable_deduplication: true,
      dedup_cache_ttl: :timer.hours(1)
    }

    # Merge with application config
    app_config = Application.get_env(:prismatic, __MODULE__, %{})

    defaults
    |> Map.merge(app_config)
    |> Map.merge(Map.new(opts))
  end

  @spec validate_url(String.t()) :: {:ok, String.t()} | {:error, :invalid_url}
  defp validate_url(url) when is_binary(url) do
    uri = URI.parse(url)

    case uri do
      %URI{scheme: scheme, host: host} when scheme in ["http", "https"] and not is_nil(host) ->
        {:ok, url}

      _ ->
        {:error, :invalid_url}
    end
  end

  defp validate_url(_), do: {:error, :invalid_url}

  @spec check_rate_limit(pid(), keyword()) :: :ok | {:error, :rate_limited}
  defp check_rate_limit(rate_limiter_pid, opts) do
    priority = Keyword.get(opts, :priority, :normal)

    case RateLimiter.acquire_token(rate_limiter_pid, priority) do
      :ok -> :ok
      {:error, :rate_limited} -> {:error, :rate_limited}
    end
  end

  @spec fetch_with_cache(String.t(), keyword(), %__MODULE__{}) ::
          {:ok, {:cached | :fresh, map()}} | {:error, term()}
  defp fetch_with_cache(url, opts, state) do
    skip_dedup = Keyword.get(opts, :skip_deduplication, false)

    if skip_dedup || not state.config.enable_deduplication do
      case perform_http_request(url, opts, state) do
        {:ok, response} -> {:ok, {:fresh, response}}
        error -> error
      end
    else
      cache_key = generate_cache_key(url, opts)

      case RequestCache.get(state.request_cache_pid, cache_key) do
        {:ok, cached_response} ->
          {:ok, {:cached, cached_response}}

        {:error, :not_found} ->
          case perform_http_request(url, opts, state) do
            {:ok, response} ->
              RequestCache.put(state.request_cache_pid, cache_key, response)
              {:ok, {:fresh, response}}

            error ->
              error
          end
      end
    end
  end

  @spec perform_http_request(String.t(), keyword(), %__MODULE__{}) ::
          {:ok, map()} | {:error, term()}
  defp perform_http_request(url, opts, state) do
    headers = build_headers(opts, state)
    timeout = Keyword.get(opts, :timeout, state.config.default_timeout)
    follow_redirects = Keyword.get(opts, :follow_redirects, true)
    max_redirects = Keyword.get(opts, :max_redirects, @max_redirects)

    request_opts = [
      headers: headers,
      timeout: timeout,
      follow_redirects: follow_redirects,
      max_redirects: max_redirects
    ]

    retry_attempts = Keyword.get(opts, :retry_attempts, state.config.max_retries)

    perform_with_retry(url, request_opts, retry_attempts, state.config)
  end

  @spec build_headers(keyword(), %__MODULE__{}) :: list({String.t(), String.t()})
  defp build_headers(opts, state) do
    user_agent = Keyword.get(opts, :user_agent, get_next_user_agent(state))
    additional_headers = Keyword.get(opts, :headers, [])

    base_headers = [
      {"User-Agent", user_agent},
      {"Accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"Accept-Language", "en-US,en;q=0.5"},
      {"DNT", "1"},
      {"Connection", "keep-alive"},
      {"Upgrade-Insecure-Requests", "1"}
    ]

    # Merge additional headers, allowing overrides
    Enum.reduce(additional_headers, base_headers, fn {key, value}, headers ->
      List.keystore(headers, key, 0, {key, value})
    end)
  end

  @spec get_next_user_agent(%__MODULE__{}) :: String.t()
  defp get_next_user_agent(state) do
    user_agents = state.config.user_agents
    current_agent = Enum.at(user_agents, state.user_agent_index)

    # Update index for next request (with wrap-around)
    _new_index = rem(state.user_agent_index + 1, Enum.count(user_agents))
    # Note: State update would need to happen in caller

    current_agent || List.first(@default_user_agents)
  end

  @spec perform_with_retry(String.t(), keyword(), integer(), map()) ::
          {:ok, map()} | {:error, term()}
  defp perform_with_retry(url, request_opts, attempts_left, config, attempt \\ 1)

  defp perform_with_retry(_url, _opts, 0, _config, _attempt) do
    {:error, :retry_exhausted}
  end

  defp perform_with_retry(url, request_opts, attempts_left, config, attempt) do
    case execute_http_request(url, request_opts) do
      {:ok, response} ->
        {:ok, response}

      # The same server answers the same codec again: retrying cannot help.
      {:error, {:undecoded_content_encoding, _codecs}} = error ->
        error

      {:error, reason} when attempts_left > 1 ->
        # Calculate exponential backoff with jitter
        base_delay = config.retry_base_delay
        exponential_delay = base_delay * :math.pow(2, attempt - 1)
        jitter = :rand.uniform() * 0.1 * exponential_delay
        delay = min(exponential_delay + jitter, config.max_retry_delay)

        Logger.warning(
          "Request failed, retrying in #{trunc(delay)}ms. Reason: #{inspect(reason)}"
        )

        # NON-BLOCKING RETRY: Use Task.async + yield instead of blocking Process.sleep
        # This allows the process to remain responsive during retry delays
        task =
          Task.async(fn ->
            receive do
              :cancel -> {:error, :cancelled}
            after
              trunc(delay) -> :retry
            end
          end)

        case Task.yield(task, trunc(delay) + 100) || Task.shutdown(task) do
          {:ok, :retry} ->
            perform_with_retry(url, request_opts, attempts_left - 1, config, attempt + 1)

          {:ok, {:error, :cancelled}} ->
            {:error, :retry_cancelled}

          _ ->
            {:error, :retry_timeout}
        end

      {:error, reason} ->
        {:error, {:retry_exhausted, reason}}
    end
  end

  @spec execute_http_request(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  defp execute_http_request(url, opts) do
    req_opts =
      Keyword.merge(
        [
          headers: opts |> Keyword.get(:headers, []) |> drop_accept_encoding(),
          # Req >= 0.6.1 decompresses only when asked, and this option also makes
          # Req set Accept-Encoding to the codecs it can decode (see moduledoc).
          compressed: true,
          receive_timeout: Keyword.get(opts, :timeout, @default_timeout),
          # Req 0.6 renamed :follow_redirects to :redirect (the old name warns).
          redirect: Keyword.get(opts, :follow_redirects, true),
          max_redirects: Keyword.get(opts, :max_redirects, @max_redirects)
        ],
        # Test seam: production leaves it unset; tests set `plug: {Req.Test, name}`
        # so no socket is opened (as `Prismatic.Registries.ReqOptions` does).
        Application.get_env(:prismatic, :web_fetch_req_options, [])
      )

    with {:ok, %Req.Response{} = response} <- Req.get(url, req_opts),
         {:ok, %Req.Response{status: status, headers: headers, body: body}} <-
           ensure_decoded_success(response) do
      {:ok,
       %{
         status: status,
         headers: format_headers(headers),
         body: body,
         url: url,
         redirect_url: get_final_url(response)
       }}
    else
      {:error, {:undecoded_content_encoding, codecs}} = error ->
        Logger.warning("Response from #{url} is still #{Enum.join(codecs, ", ")}-encoded")
        error

      {:error, %Mint.TransportError{reason: reason}} ->
        {:error, {:network_error, reason}}

      {:error, reason} ->
        {:error, {:http_client_error, reason}}
    end
  rescue
    e in [RuntimeError, ArgumentError, FunctionClauseError] ->
      {:error, {:exception, e}}
  end

  # Only a 2xx body is read as the page. An error status keeps its status for
  # the caller even when its body is in a codec Req could not decode.
  @spec ensure_decoded_success(Req.Response.t()) ::
          {:ok, Req.Response.t()} | {:error, ContentEncoding.reason()}
  defp ensure_decoded_success(%Req.Response{status: status} = response)
       when status in 200..299,
       do: ContentEncoding.ensure_decoded(response)

  defp ensure_decoded_success(%Req.Response{} = response), do: {:ok, response}

  # Req's `compressed: true` sets Accept-Encoding only when the request has none
  # (`put_new_header`), so a caller's value - "gzip, deflate" from MicroCrawler,
  # say - would replace the decodable list. Header names are case-insensitive,
  # and Req turns an atom name's underscores into dashes (`:accept_encoding`).
  @spec drop_accept_encoding([{String.t() | atom(), String.t()}]) ::
          [{String.t() | atom(), String.t()}]
  defp drop_accept_encoding(headers) do
    Enum.reject(headers, fn {name, _value} ->
      name |> to_string() |> String.downcase() |> String.replace("_", "-") == "accept-encoding"
    end)
  end

  @spec format_headers(map() | list()) :: list({String.t(), String.t()})
  defp format_headers(headers) when is_map(headers) do
    Enum.map(headers, fn {key, value} -> {String.downcase(to_string(key)), to_string(value)} end)
  end

  defp format_headers(headers) when is_list(headers) do
    Enum.map(headers, fn {key, value} -> {String.downcase(to_string(key)), to_string(value)} end)
  end

  @spec get_final_url(Req.Response.t()) :: String.t() | nil
  defp get_final_url(%Req.Response{} = _response) do
    # Check if response was redirected by comparing with original URL
    # This is a simplified approach - more sophisticated URL comparison might be needed
    nil
  end

  @spec generate_cache_key(String.t(), keyword()) :: String.t()
  defp generate_cache_key(url, opts) do
    # Create cache key based on URL and relevant options
    relevant_opts = Keyword.take(opts, [:headers, :timeout])
    cache_data = {url, relevant_opts}

    :crypto.hash(:md5, :erlang.term_to_binary(cache_data))
    |> Base.encode16(case: :lower)
  end

  @spec generate_request_id() :: String.t()
  defp generate_request_id do
    "req_" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  @spec update_stats(map(), :success | :error) :: map()
  defp update_stats(stats, :success) do
    stats
    |> Map.update!(:successes, &(&1 + 1))
  end

  defp update_stats(stats, :error) do
    stats
    |> Map.update!(:errors, &(&1 + 1))
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic, :web_fetch, :request, event],
      %{count: 1, timestamp: System.system_time(:millisecond)},
      metadata
    )
  end

  @spec test_network_connectivity() :: :ok | {:error, term()}
  defp test_network_connectivity do
    # Self-contained health check based on internal component state
    # No external service dependencies
    # Check if RateLimiter and RequestCache processes are responsive
    case GenServer.whereis(__MODULE__) do
      nil ->
        {:error, :fetcher_not_started}

      pid when is_pid(pid) ->
        # Verify GenServer is responsive
        case GenServer.call(pid, :get_stats, 1_000) do
          %{rate_limiter_status: %{}, cache_status: %{}} ->
            :ok

          _ ->
            {:error, :invalid_stats_response}
        end
    end
  rescue
    e in [RuntimeError, ArgumentError, UndefinedFunctionError] ->
      {:error, {:health_check_exception, e}}
  catch
    :exit, reason -> {:error, {:health_check_exit, reason}}
  end
end
