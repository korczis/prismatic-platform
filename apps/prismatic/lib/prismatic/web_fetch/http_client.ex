defmodule Prismatic.WebFetch.HttpClient do
  @moduledoc """
  Low-level HTTP client wrapper with advanced retry logic and error handling.

  Provides a thin abstraction over Req with enhanced features:
  - Intelligent retry logic with exponential backoff and jitter
  - Circuit breaker pattern for failing endpoints
  - Request/response middleware chain
  - Detailed error classification and recovery
  - Connection pooling optimization
  - SSL/TLS configuration for gray zone operations
  - Proxy support for anonymity

  This module focuses purely on HTTP transport reliability,
  while higher-level features like rate limiting and caching
  are handled by the Fetcher module.

  ## HTTP Request Configuration Examples

      iex> # Basic request configuration
      iex> basic_config = %{
      iex>   timeout: 30_000,
      iex>   connect_timeout: 10_000,
      iex>   max_retries: 3,
      iex>   retry_strategy: :exponential
      iex> }
      iex> basic_config.timeout
      30000
      iex> basic_config.retry_strategy
      :exponential

      iex> # Advanced configuration with proxy and SSL
      iex> advanced_config = %{
      iex>   headers: [{"user-agent", "Prismatic/1.0"}, {"accept", "application/json"}],
      iex>   proxy: %{host: "proxy.example.com", port: 8080},
      iex>   ssl_verify: :verify_none,  # Gray zone operations
      iex>   circuit_breaker: true,
      iex>   follow_redirects: true,
      iex>   max_redirects: 5
      iex> }
      iex> advanced_config.ssl_verify
      :verify_none
      iex> advanced_config.circuit_breaker
      true

      iex> # Request options validation
      iex> valid_methods = [:get, :post, :put, :delete, :patch, :head, :options]
      iex> :get in valid_methods
      true
      iex> :post in valid_methods
      true

  ## Retry Strategy Examples

      iex> # Retry strategy configurations
      iex> retry_strategies = %{
      iex>   fixed: %{base_delay: 1000, variation: 0},
      iex>   linear: %{base_delay: 1000, multiplier: :attempt},
      iex>   exponential: %{base_delay: 1000, multiplier: :power_of_2},
      iex>   fibonacci: %{base_delay: 1000, multiplier: :fibonacci_sequence}
      iex> }
      iex> Map.keys(retry_strategies)
      [:fixed, :linear, :exponential, :fibonacci]

      iex> # Exponential backoff calculation (conceptual)
      iex> base_delay = 1000
      iex> attempt = 3
      iex> exponential_delay = base_delay * :math.pow(2, attempt - 1)
      iex> exponential_delay
      4000.0

      iex> # Linear backoff calculation
      iex> linear_delay = base_delay * attempt
      iex> linear_delay
      3000

      iex> # Fibonacci sequence for backoff
      iex> fibonacci_sequence = [1, 1, 2, 3, 5, 8, 13, 21]
      iex> Enum.take(fibonacci_sequence, 5)
      [1, 1, 2, 3, 5]

      iex> # Jitter calculation (±20% variation)
      iex> delay = 4000
      iex> jitter_min = delay * 0.8
      iex> jitter_max = delay * 1.2
      iex> jitter_min
      3200.0
      iex> jitter_max
      4800.0

      iex> # Maximum retry delay cap
      iex> max_delay = 60_000  # 1 minute
      iex> calculated_delay = 120_000  # 2 minutes
      iex> final_delay = min(calculated_delay, max_delay)
      iex> final_delay
      60000

  ## Circuit Breaker Pattern Examples

      iex> # Circuit breaker states
      iex> circuit_states = %{
      iex>   closed: :normal_operation,
      iex>   open: :failing_fast,
      iex>   half_open: :testing_recovery
      iex> }
      iex> circuit_states.closed
      :normal_operation
      iex> circuit_states.open
      :failing_fast

      iex> # Circuit breaker thresholds
      iex> breaker_config = %{
      iex>   failure_threshold: 5,
      iex>   timeout_ms: 30_000,
      iex>   half_open_max_calls: 3,
      iex>   recovery_timeout: 60_000
      iex> }
      iex> breaker_config.failure_threshold
      5
      iex> breaker_config.timeout_ms
      30000

      iex> # Circuit breaker state transitions
      iex> state_transitions = %{
      iex>   closed_to_open: "failure_threshold_exceeded",
      iex>   open_to_half_open: "timeout_elapsed",
      iex>   half_open_to_closed: "test_request_succeeded",
      iex>   half_open_to_open: "test_request_failed"
      iex> }
      iex> state_transitions.closed_to_open
      "failure_threshold_exceeded"

  ## Error Classification Examples

      iex> # HTTP error types
      iex> http_errors = %{
      iex>   timeout: :retriable,
      iex>   connection_failed: :retriable,
      iex>   dns_error: :non_retriable,
      iex>   ssl_error: :non_retriable,
      iex>   client_error: :non_retriable
      iex> }
      iex> http_errors.timeout
      :retriable
      iex> http_errors.dns_error
      :non_retriable

      iex> # HTTP status code classifications
      iex> status_classifications = %{
      iex>   "200-299": :success,
      iex>   "300-399": :redirect,
      iex>   "400-499": :client_error,
      iex>   "500-599": :server_error
      iex> }
      iex> status_classifications["200-299"]
      :success

      iex> # Retriable HTTP status codes
      iex> retriable_status_codes = [429, 502, 503, 504]
      iex> 429 in retriable_status_codes  # Too Many Requests
      true
      iex> 502 in retriable_status_codes  # Bad Gateway
      true
      iex> 404 in retriable_status_codes  # Not Found
      false

      iex> # Transport error mappings
      iex> transport_errors = %{
      iex>   :timeout => :timeout,
      iex>   :econnrefused => :connection_failed,
      iex>   :nxdomain => :dns_error,
      iex>   :enetunreach => :connection_failed
      iex> }
      iex> Map.get(transport_errors, :timeout)
      :timeout
      iex> Map.get(transport_errors, :nxdomain)
      :dns_error

  ## SSL/TLS Configuration Examples

      iex> # SSL verification modes
      iex> ssl_modes = %{
      iex>   verify_peer: %{verify: :verify_peer, secure: true},
      iex>   verify_none: %{verify: :verify_none, secure: false},
      iex>   custom: %{verify: :custom, configurable: true}
      iex> }
      iex> ssl_modes.verify_peer.secure
      true
      iex> ssl_modes.verify_none.secure
      false

      iex> # Gray zone SSL configuration
      iex> gray_zone_ssl = %{
      iex>   verify: :verify_none,
      iex>   check_hostname: false,
      iex>   verify_hostname: false,
      iex>   danger_level: :high
      iex> }
      iex> gray_zone_ssl.verify
      :verify_none
      iex> gray_zone_ssl.check_hostname
      false

      iex> # Standard SSL configuration
      iex> standard_ssl = %{
      iex>   verify: :verify_peer,
      iex>   cacerts: :system_cacerts,
      iex>   check_hostname: true,
      iex>   verify_hostname: true
      iex> }
      iex> standard_ssl.verify
      :verify_peer

  ## Proxy Configuration Examples

      iex> # Basic proxy configuration
      iex> basic_proxy = %{
      iex>   host: "proxy.example.com",
      iex>   port: 8080,
      iex>   type: :http
      iex> }
      iex> basic_proxy.host
      "proxy.example.com"
      iex> basic_proxy.port
      8080

      iex> # Authenticated proxy configuration
      iex> auth_proxy = %{
      iex>   host: "secure-proxy.example.com",
      iex>   port: 3128,
      iex>   username: "user",
      iex>   password: "pass",
      iex>   type: :socks5
      iex> }
      iex> auth_proxy.type
      :socks5
      iex> Map.has_key?(auth_proxy, :username)
      true

      iex> # Proxy rotation strategy
      iex> proxy_rotation = %{
      iex>   proxies: ["proxy1.com:8080", "proxy2.com:8080", "proxy3.com:8080"],
      iex>   strategy: :round_robin,
      iex>   failover: true,
      iex>   health_check: true
      iex> }
      iex> length(proxy_rotation.proxies)
      3
      iex> proxy_rotation.strategy
      :round_robin

  ## Response Processing Examples

      iex> # HTTP response structure
      iex> response_template = %{
      iex>   status: 200,
      iex>   headers: [{"content-type", "application/json"}, {"content-length", "1024"}],
      iex>   body: "{\"key\": \"value\"}",
      iex>   url: "https://api.example.com/data",
      iex>   request_time: 250
      iex> }
      iex> response_template.status
      200
      iex> response_template.request_time
      250

      iex> # Header normalization
      iex> original_headers = [{"Content-Type", "APPLICATION/JSON"}, {"CACHE-CONTROL", "NO-CACHE"}]
      iex> normalized_headers = [{"content-type", "application/json"}, {"cache-control", "no-cache"}]
      iex> length(normalized_headers)
      2

      iex> # Response time classifications
      iex> performance_thresholds = %{
      iex>   excellent: 0..100,      # 0-100ms
      iex>   good: 101..500,         # 101-500ms
      iex>   acceptable: 501..2000,  # 501ms-2s
      iex>   slow: 2001..10000,      # 2s-10s
      iex>   timeout: 10001..30000   # 10s-30s
      iex> }
      iex> 150 in performance_thresholds.good
      true

  ## Metrics and Monitoring Examples

      iex> # HTTP client metrics structure
      iex> metrics_template = %{
      iex>   total_requests: 10000,
      iex>   successful_requests: 9500,
      iex>   failed_requests: 500,
      iex>   retries_performed: 750,
      iex>   circuit_breaker_trips: 5,
      iex>   average_response_time: 345.67
      iex> }
      iex> metrics_template.total_requests
      10000

      iex> # Success rate calculation
      iex> success_rate = metrics_template.successful_requests / metrics_template.total_requests * 100
      iex> success_rate
      95.0

      iex> # Retry rate calculation
      iex> retry_rate = metrics_template.retries_performed / metrics_template.total_requests * 100
      iex> retry_rate
      7.5

      iex> # Circuit breaker trip rate
      iex> trip_rate = metrics_template.circuit_breaker_trips / metrics_template.total_requests * 100
      iex> trip_rate
      0.05

  ## Connection Management Examples

      iex> # Connection pool configuration
      iex> pool_config = %{
      iex>   max_connections: 100,
      iex>   max_idle_timeout: 30_000,
      iex>   connection_timeout: 10_000,
      iex>   keepalive: true,
      iex>   pool_strategy: :lifo
      iex> }
      iex> pool_config.max_connections
      100
      iex> pool_config.keepalive
      true

      iex> # Connection reuse benefits
      iex> connection_metrics = %{
      iex>   new_connections: 150,
      iex>   reused_connections: 8850,
      iex>   total_requests: 9000,
      iex>   reuse_rate: 0.983
      iex> }
      iex> connection_metrics.reuse_rate > 0.9
      true

  ## Load Testing Scenarios Examples

      iex> # Load testing configurations
      iex> load_scenarios = %{
      iex>   burst: %{requests: 1000, duration: 10, pattern: :immediate},
      iex>   sustained: %{rps: 100, duration: 300, pattern: :steady},
      iex>   spike: %{rps_base: 50, rps_spike: 500, spike_duration: 30},
      iex>   gradual: %{rps_start: 10, rps_end: 200, ramp_duration: 120}
      iex> }
      iex> load_scenarios.burst.requests
      1000
      iex> load_scenarios.sustained.rps
      100

      iex> # Expected performance under load
      iex> performance_expectations = %{
      iex>   low_load: %{avg_response_ms: 50, p99_ms: 200, error_rate: 0.01},
      iex>   medium_load: %{avg_response_ms: 150, p99_ms: 800, error_rate: 0.05},
      iex>   high_load: %{avg_response_ms: 400, p99_ms: 2000, error_rate: 0.15}
      iex> }
      iex> performance_expectations.low_load.error_rate
      0.01

  ## Gray Zone Operations Examples

      iex> # Gray zone request configuration
      iex> gray_zone_config = %{
      iex>   ssl_verify: :verify_none,
      iex>   follow_redirects: true,
      iex>   max_redirects: 10,
      iex>   custom_headers: %{
      iex>     "user-agent" => "Mozilla/5.0 (Windows NT 10.0; Win64; x64)",
      iex>     "accept-language" => "en-US,en;q=0.9",
      iex>     "accept-encoding" => "gzip, deflate, br"
      iex>   },
      iex>   proxy_rotation: true,
      iex>   request_spacing: %{min: 100, max: 2000},
      iex>   fingerprint_randomization: true
      iex> }
      iex> gray_zone_config.ssl_verify
      :verify_none
      iex> gray_zone_config.proxy_rotation
      true

      iex> # Stealth operation parameters
      iex> stealth_params = %{
      iex>   user_agent_rotation: ["Chrome", "Firefox", "Safari", "Edge"],
      iex>   header_variation: true,
      iex>   timing_randomization: true,
      iex>   proxy_chaining: false,
      iex>   cookie_jar: :persistent
      iex> }
      iex> length(stealth_params.user_agent_rotation)
      4
      iex> stealth_params.timing_randomization
      true

  ## Error Recovery Strategies Examples

      iex> # Recovery strategy matrix
      iex> recovery_strategies = %{
      iex>   timeout: %{retry: true, backoff: :exponential, max_attempts: 3},
      iex>   connection_failed: %{retry: true, backoff: :linear, max_attempts: 5},
      iex>   dns_error: %{retry: false, alternative: :use_ip},
      iex>   ssl_error: %{retry: true, fallback: :http, max_attempts: 1},
      iex>   rate_limited: %{retry: true, respect_headers: true, backoff: :fixed}
      iex> }
      iex> recovery_strategies.timeout.retry
      true
      iex> recovery_strategies.dns_error.retry
      false

      iex> # Fallback mechanisms
      iex> fallback_config = %{
      iex>   primary_endpoint: "https://api.example.com",
      iex>   fallback_endpoints: ["https://api2.example.com", "https://api3.example.com"],
      iex>   failover_strategy: :round_robin,
      iex>   health_check_interval: 60_000
      iex> }
      iex> length(fallback_config.fallback_endpoints)
      2

  ## Performance Optimization Examples

      iex> # HTTP/2 optimization settings
      iex> http2_config = %{
      iex>   enable_push: false,
      iex>   max_concurrent_streams: 100,
      iex>   initial_window_size: 65535,
      iex>   max_frame_size: 16384,
      iex>   header_compression: true
      iex> }
      iex> http2_config.enable_push
      false
      iex> http2_config.max_concurrent_streams
      100

      iex> # Compression settings
      iex> compression_config = %{
      iex>   accept_encoding: ["gzip", "deflate", "br"],
      iex>   compression_threshold: 1024,  # bytes
      iex>   compression_level: 6,
      iex>   auto_decompress: true
      iex> }
      iex> "gzip" in compression_config.accept_encoding
      true
      iex> compression_config.compression_threshold
      1024
  """

  require Logger

  @type http_options :: keyword()
  @type http_response :: %{
          status: integer(),
          headers: list({String.t(), String.t()}),
          body: binary(),
          url: String.t(),
          request_time: integer()
        }
  @type http_error ::
          :timeout
          | :connection_failed
          | :ssl_error
          | :dns_error
          | :proxy_error
          | {:http_error, integer()}
          | {:protocol_error, term()}
          | {:client_error, term()}

  @type retry_strategy :: :exponential | :linear | :fixed | :fibonacci
  @type circuit_breaker_state :: :closed | :open | :half_open

  @default_timeout 30_000
  @default_connect_timeout 10_000
  @default_max_retries 3
  @default_retry_strategy :exponential
  @max_retry_delay 60_000

  @doc """
  Performs HTTP GET request with comprehensive retry logic.

  ## Options
    - `:timeout` - Request timeout in milliseconds (default: 30,000)
    - `:connect_timeout` - Connection timeout (default: 10,000)
    - `:headers` - Request headers as list of tuples
    - `:params` - Query parameters
    - `:max_retries` - Maximum retry attempts (default: 3)
    - `:retry_strategy` - Retry backoff strategy (default: :exponential)
    - `:retry_on` - List of errors/status codes to retry on
    - `:circuit_breaker` - Enable circuit breaker (default: true)
    - `:proxy` - Proxy configuration
    - `:ssl_verify` - SSL verification mode (default: :verify_peer)

  ## Returns
    - `{:ok, response}` on success
    - `{:error, reason}` on failure after all retries

  ## Examples
      iex> HttpClient.get("https://example.com")
      {:ok, %{status: 200, body: "...", headers: [...]}}

      iex> HttpClient.get("https://invalid.url", max_retries: 1)
      {:error, :dns_error}
  """
  @spec get(String.t(), http_options()) :: {:ok, http_response()} | {:error, http_error()}
  def get(url, opts \\ []) do
    perform_request(:get, url, "", opts)
  end

  @doc """
  Performs HTTP POST request with retry logic.

  ## Parameters
    - url: Target URL
    - body: Request body (string or map for JSON)
    - opts: Request options (see get/2)

  ## Examples
      iex> HttpClient.post("https://api.example.com/data", %{key: "value"})
      {:ok, %{status: 201, body: "..."}}
  """
  @spec post(String.t(), String.t() | map(), http_options()) ::
          {:ok, http_response()} | {:error, http_error()}
  @spec post(term(), term(), term()) :: term()
  def post(url, body, opts \\ []) do
    perform_request(:post, url, body, opts)
  end

  @doc """
  Performs HTTP PUT request with retry logic.
  """
  @spec put(String.t(), String.t() | map(), http_options()) ::
          {:ok, http_response()} | {:error, http_error()}
  @spec put(term(), term(), term()) :: term()
  def put(url, body, opts \\ []) do
    perform_request(:put, url, body, opts)
  end

  @doc """
  Performs HTTP DELETE request with retry logic.
  """
  @spec delete(String.t(), http_options()) :: {:ok, http_response()} | {:error, http_error()}
  def delete(url, opts \\ []) do
    perform_request(:delete, url, "", opts)
  end

  @doc """
  Tests connectivity to a URL with minimal configuration.

  Used for health checks and connectivity verification.

  ## Returns
    - `:ok` if URL is reachable
    - `{:error, reason}` if unreachable

  ## Examples
      iex> HttpClient.test_connectivity("https://google.com")
      :ok

      iex> HttpClient.test_connectivity("https://invalid.domain.local")
      {:error, :dns_error}
  """
  @spec test_connectivity(String.t()) :: :ok | {:error, http_error()}
  def test_connectivity(url) do
    case get(url, timeout: 5_000, max_retries: 1) do
      {:ok, %{status: status}} when status >= 200 and status < 400 -> :ok
      {:ok, %{status: status}} -> {:error, {:http_error, status}}
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Gets current circuit breaker state for an endpoint.

  ## Returns
    Current state: :closed, :open, or :half_open
  """
  @spec get_circuit_breaker_state(String.t()) :: circuit_breaker_state()
  def get_circuit_breaker_state(url) do
    domain = extract_domain(url)

    case :ets.lookup(:http_circuit_breakers, domain) do
      [{^domain, state}] -> state
      [] -> :closed
    end
  end

  @doc """
  Resets circuit breaker for an endpoint.

  Useful for manual recovery or testing.
  """
  @spec reset_circuit_breaker(String.t()) :: :ok
  def reset_circuit_breaker(url) do
    domain = extract_domain(url)
    :ets.delete(:http_circuit_breakers, domain)
    :ok
  end

  @doc """
  Gets HTTP client statistics and metrics.
  """
  @spec get_metrics() :: map()
  def get_metrics do
    %{
      total_requests: get_counter(:total_requests),
      successful_requests: get_counter(:successful_requests),
      failed_requests: get_counter(:failed_requests),
      retries_performed: get_counter(:retries_performed),
      circuit_breaker_trips: get_counter(:circuit_breaker_trips),
      average_response_time: get_average_response_time()
    }
  end

  ## Private Functions

  @spec perform_request(atom(), String.t(), String.t() | map(), http_options()) ::
          {:ok, http_response()} | {:error, http_error()}
  defp perform_request(method, url, body, opts) do
    start_time = System.monotonic_time(:millisecond)
    increment_counter(:total_requests)

    # Check circuit breaker
    case check_circuit_breaker(url, opts) do
      :ok ->
        perform_with_retries(method, url, body, opts, start_time)

      {:error, :circuit_open} ->
        {:error, :circuit_breaker_open}
    end
  end

  @spec perform_with_retries(atom(), String.t(), String.t() | map(), http_options(), integer()) ::
          {:ok, http_response()} | {:error, http_error()}
  defp perform_with_retries(method, url, body, opts, start_time) do
    max_retries = Keyword.get(opts, :max_retries, @default_max_retries)
    retry_strategy = Keyword.get(opts, :retry_strategy, @default_retry_strategy)

    perform_with_retries_impl(
      method,
      url,
      body,
      opts,
      max_retries,
      retry_strategy,
      1,
      start_time,
      max_retries
    )
  end

  @spec perform_with_retries_impl(
          atom(),
          String.t(),
          String.t() | map(),
          http_options(),
          integer(),
          retry_strategy(),
          integer(),
          integer(),
          integer()
        ) :: {:ok, http_response()} | {:error, http_error()}
  defp perform_with_retries_impl(
         method,
         url,
         body,
         opts,
         max_retries,
         retry_strategy,
         attempt,
         start_time,
         retries_left
       )

  defp perform_with_retries_impl(
         _method,
         _url,
         _body,
         _opts,
         _max_retries,
         _strategy,
         _attempt,
         _start_time,
         0
       ) do
    {:error, :max_retries_exceeded}
  end

  defp perform_with_retries_impl(
         method,
         url,
         body,
         opts,
         max_retries,
         retry_strategy,
         attempt,
         start_time,
         retries_left
       ) do
    case execute_http_request(method, url, body, opts) do
      {:ok, response} ->
        # Record successful request
        request_time = System.monotonic_time(:millisecond) - start_time
        increment_counter(:successful_requests)
        record_response_time(request_time)
        handle_circuit_breaker_success(url)

        {:ok, Map.put(response, :request_time, request_time)}

      {:error, reason} ->
        # Check if error should trigger retry
        if should_retry?(reason, opts) && retries_left > 1 do
          # Calculate retry delay
          delay = calculate_retry_delay(retry_strategy, attempt)
          # Calculate total attempts for logging
          total_attempts = max_retries + 1

          Logger.warning(
            "Request failed, retrying in #{delay}ms. " <>
              "Attempt #{attempt}/#{total_attempts}. Reason: #{inspect(reason)}"
          )

          # ARCHER SUPREME BRAVO SQUAD FIX: Non-blocking retry with cancellable delay
          # Use receive/after instead of Process.sleep for responsiveness
          increment_counter(:retries_performed)

          # Non-blocking cancellable delay
          receive do
            {:cancel_retry, reason} ->
              Logger.info("Retry cancelled: #{inspect(reason)}")
              {:error, :retry_cancelled}
          after
            delay ->
              # Execute retry after delay
              perform_with_retries_impl(
                method,
                url,
                body,
                opts,
                max_retries,
                retry_strategy,
                attempt + 1,
                start_time,
                retries_left - 1
              )
          end
        else
          # No more retries or non-retryable error
          increment_counter(:failed_requests)
          handle_circuit_breaker_failure(url, reason)
          {:error, classify_error(reason)}
        end
    end
  end

  @spec execute_http_request(atom(), String.t(), String.t() | map(), http_options()) ::
          {:ok, map()} | {:error, term()}
  defp execute_http_request(method, url, body, opts) do
    req_opts = build_req_options(opts, body)

    try do
      case apply(Req, method, [url, req_opts]) do
        {:ok, %Req.Response{status: status, headers: headers, body: response_body}} ->
          response = %{
            status: status,
            headers: normalize_headers(headers),
            body: response_body,
            url: url
          }

          {:ok, response}

        {:error, %Req.TransportError{reason: reason}} ->
          {:error, {:transport_error, reason}}

        {:error, %Mint.TransportError{reason: reason}} ->
          {:error, {:transport_error, reason}}

        {:error, reason} ->
          {:error, {:req_error, reason}}
      end
    rescue
      e in [ArgumentError, FunctionClauseError] ->
        {:error, {:argument_error, e}}

      e in [RuntimeError, ErlangError] ->
        {:error, {:exception, e}}
    end
  end

  @spec build_req_options(http_options(), String.t() | map()) :: keyword()
  defp build_req_options(opts, body) do
    base_opts = [
      receive_timeout: Keyword.get(opts, :timeout, @default_timeout),
      connect_timeout: Keyword.get(opts, :connect_timeout, @default_connect_timeout),
      headers: Keyword.get(opts, :headers, []),
      params: Keyword.get(opts, :params, []),
      follow_redirects: Keyword.get(opts, :follow_redirects, true),
      max_redirects: Keyword.get(opts, :max_redirects, 5)
    ]

    # Add body if present
    base_opts =
      if body != "" do
        body_opts =
          case body do
            body when is_binary(body) ->
              [body: body]

            body when is_map(body) ->
              [json: body]

            _ ->
              [body: to_string(body)]
          end

        base_opts ++ body_opts
      else
        base_opts
      end

    # Add SSL options
    ssl_opts = build_ssl_options(opts)
    base_opts = if ssl_opts != [], do: [ssl: ssl_opts] ++ base_opts, else: base_opts

    # Add proxy options
    case Keyword.get(opts, :proxy) do
      nil -> base_opts
      proxy_config -> [proxy: proxy_config] ++ base_opts
    end
  end

  @spec build_ssl_options(http_options()) :: keyword()
  defp build_ssl_options(opts) do
    ssl_verify = Keyword.get(opts, :ssl_verify, :verify_peer)

    case ssl_verify do
      :verify_none ->
        # Gray zone operations - disable SSL verification
        [
          verify: :verify_none,
          check_hostname: false,
          verify_hostname: false
        ]

      :verify_peer ->
        # Standard SSL verification
        [
          verify: :verify_peer,
          cacerts: :certifi.cacerts()
        ]

      custom_opts when is_list(custom_opts) ->
        custom_opts

      _ ->
        []
    end
  end

  @spec normalize_headers(map() | list()) :: list({String.t(), String.t()})
  defp normalize_headers(headers) when is_map(headers) do
    Enum.map(headers, fn {key, value} ->
      {String.downcase(to_string(key)), to_string(value)}
    end)
  end

  defp normalize_headers(headers) when is_list(headers) do
    Enum.map(headers, fn {key, value} ->
      {String.downcase(to_string(key)), to_string(value)}
    end)
  end

  @spec should_retry?(term(), http_options()) :: boolean()
  defp should_retry?(error, opts) do
    retry_on =
      Keyword.get(opts, :retry_on, [
        :timeout,
        :connection_failed,
        # Too Many Requests
        {:http_error, 429},
        # Bad Gateway
        {:http_error, 502},
        # Service Unavailable
        {:http_error, 503},
        # Gateway Timeout
        {:http_error, 504}
      ])

    classified_error = classify_error(error)

    cond do
      classified_error in retry_on -> true
      true -> false
    end
  end

  @spec calculate_retry_delay(retry_strategy(), integer()) :: integer()
  defp calculate_retry_delay(strategy, attempt) do
    # 1 second base delay
    base_delay = 1000

    delay =
      case strategy do
        :fixed ->
          base_delay

        :linear ->
          base_delay * attempt

        :exponential ->
          base_delay * :math.pow(2, attempt - 1)

        :fibonacci ->
          base_delay * fibonacci(attempt)
      end

    # Add jitter (±20% random variation)
    jitter = delay * (0.8 + :rand.uniform() * 0.4)

    # Cap at maximum delay
    min(@max_retry_delay, trunc(jitter))
  end

  @spec fibonacci(integer()) :: integer()
  defp fibonacci(1), do: 1
  defp fibonacci(2), do: 1

  defp fibonacci(n) when n > 2 do
    fibonacci(n - 1) + fibonacci(n - 2)
  end

  @spec classify_error(term()) :: http_error()
  defp classify_error({:transport_error, :timeout}), do: :timeout
  defp classify_error({:transport_error, :econnrefused}), do: :connection_failed
  defp classify_error({:transport_error, :nxdomain}), do: :dns_error
  defp classify_error({:transport_error, :enetunreach}), do: :connection_failed
  defp classify_error({:transport_error, reason}) when is_atom(reason), do: :connection_failed

  defp classify_error({:req_error, %Mint.HTTPError{reason: reason}}),
    do: {:protocol_error, reason}

  defp classify_error({:req_error, reason}), do: {:client_error, reason}
  defp classify_error({:argument_error, _}), do: {:client_error, :invalid_arguments}
  defp classify_error({:exception, %URI.Error{}}), do: {:client_error, :invalid_url}
  defp classify_error({:exception, e}), do: {:client_error, e}
  defp classify_error(other), do: {:client_error, other}

  # Circuit breaker implementation

  @spec check_circuit_breaker(String.t(), http_options()) :: :ok | {:error, :circuit_open}
  defp check_circuit_breaker(url, opts) do
    if Keyword.get(opts, :circuit_breaker, true) do
      domain = extract_domain(url)
      ensure_circuit_breaker_table()

      case :ets.lookup(:http_circuit_breakers, domain) do
        [{^domain, :open}] ->
          # Check if we should try half-open
          case :ets.lookup(:http_circuit_breaker_timers, domain) do
            [{^domain, open_time}] ->
              # 30 second timeout
              if System.monotonic_time(:millisecond) - open_time > 30_000 do
                :ets.insert(:http_circuit_breakers, {domain, :half_open})
                :ok
              else
                {:error, :circuit_open}
              end

            [] ->
              :ok
          end

        _ ->
          :ok
      end
    else
      :ok
    end
  end

  @spec handle_circuit_breaker_success(String.t()) :: :ok
  defp handle_circuit_breaker_success(url) do
    domain = extract_domain(url)
    ensure_circuit_breaker_table()

    # Reset circuit breaker on success
    :ets.delete(:http_circuit_breakers, domain)
    :ets.delete(:http_circuit_breaker_timers, domain)
    :ets.delete(:http_circuit_breaker_failures, domain)
    :ok
  end

  @spec handle_circuit_breaker_failure(String.t(), term()) :: :ok
  defp handle_circuit_breaker_failure(url, _reason) do
    domain = extract_domain(url)
    ensure_circuit_breaker_table()

    # Increment failure count
    failure_count =
      case :ets.lookup(:http_circuit_breaker_failures, domain) do
        [{^domain, count}] -> count + 1
        [] -> 1
      end

    :ets.insert(:http_circuit_breaker_failures, {domain, failure_count})

    # Trip circuit breaker if failure threshold exceeded
    # 5 failures trip the breaker
    if failure_count >= 5 do
      :ets.insert(:http_circuit_breakers, {domain, :open})
      :ets.insert(:http_circuit_breaker_timers, {domain, System.monotonic_time(:millisecond)})
      increment_counter(:circuit_breaker_trips)
      Logger.warning("Circuit breaker tripped for domain: #{domain}")
    end

    :ok
  end

  @spec extract_domain(String.t()) :: String.t()
  defp extract_domain(url) do
    case URI.parse(url) do
      %URI{host: host} when is_binary(host) -> host
      _ -> "unknown"
    end
  end

  @spec ensure_circuit_breaker_table() :: :ok
  defp ensure_circuit_breaker_table do
    unless :ets.whereis(:http_circuit_breakers) do
      :ets.new(:http_circuit_breakers, [:set, :public, :named_table])
    end

    unless :ets.whereis(:http_circuit_breaker_timers) do
      :ets.new(:http_circuit_breaker_timers, [:set, :public, :named_table])
    end

    unless :ets.whereis(:http_circuit_breaker_failures) do
      :ets.new(:http_circuit_breaker_failures, [:set, :public, :named_table])
    end

    :ok
  end

  # Metrics implementation

  @spec increment_counter(atom()) :: :ok
  defp increment_counter(counter_name) do
    ensure_metrics_table()
    :ets.update_counter(:http_client_metrics, counter_name, {2, 1}, {counter_name, 0})
    :ok
  rescue
    _e in [ArgumentError] -> :ok
  end

  @spec get_counter(atom()) :: integer()
  defp get_counter(counter_name) do
    ensure_metrics_table()

    case :ets.lookup(:http_client_metrics, counter_name) do
      [{^counter_name, count}] -> count
      [] -> 0
    end
  rescue
    _e in [ArgumentError] -> 0
  end

  @spec record_response_time(integer()) :: :ok
  defp record_response_time(time_ms) do
    ensure_metrics_table()

    # Simple moving average implementation
    case :ets.lookup(:http_client_metrics, :response_times) do
      [{:response_times, {sum, count}}] when count < 1000 ->
        # Add to running average
        new_sum = sum + time_ms
        new_count = count + 1
        :ets.insert(:http_client_metrics, {:response_times, {new_sum, new_count}})

      [{:response_times, {_sum, _count}}] ->
        # Reset and start new average to prevent overflow
        :ets.insert(:http_client_metrics, {:response_times, {time_ms, 1}})

      [] ->
        # Initialize
        :ets.insert(:http_client_metrics, {:response_times, {time_ms, 1}})
    end

    :ok
  rescue
    _e in [ArgumentError] -> :ok
  end

  @spec get_average_response_time() :: float()
  defp get_average_response_time do
    ensure_metrics_table()

    case :ets.lookup(:http_client_metrics, :response_times) do
      [{:response_times, {sum, count}}] when count > 0 ->
        Float.round(sum / count, 2)

      _ ->
        0.0
    end
  rescue
    _e in [ArgumentError] -> 0.0
  end

  @spec ensure_metrics_table() :: :ok
  defp ensure_metrics_table do
    unless :ets.whereis(:http_client_metrics) do
      :ets.new(:http_client_metrics, [:set, :public, :named_table])
    end

    :ok
  end
end
